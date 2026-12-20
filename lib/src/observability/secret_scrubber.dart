/// Default secret patterns + opt-in labeling (FR-005, SC-006,
/// contracts/observability.md).
///
/// Pure Dart; no pi dependency. [SecretScrubber.defaults] starts from spec
/// 109's `ToolResultSanitizer` regex set (awsKey, githubPat, jwt,
/// privateKeyHeader, slackToken, stripeLiveKey) and also carries the full PEM
/// private-key block rule, Anthropic/OpenAI/Google API-key rules and
/// `Authorization`/`Bearer` header rules, plus email/phone for general PII. A
/// pattern that fails to compile or a scrub that throws surfaces as a
/// [SecretScrubberError] so the caller can fail closed (FR-003, SC-002).
///
/// [SecretScrubber.structuredIdentifiersSafe] is the variant a host that
/// handles structured identifiers (a merchant agent, a receipt pipeline, a
/// healthcare or enterprise SaaS payload, a browser agent) uses: it keeps the
/// same secret rules but its PII rules are shaped so a barcode, a SKU or an
/// order id is never mistaken for a phone or a card, while real card numbers,
/// IBANs, session cookies and `Authorization` headers are still redacted
/// (issue #279). [SecretScrubber.commerceSafe] remains as its alias (issue
/// #332).
library;

import '../governance/entities/redaction_rule.dart';

/// Thrown when a [RedactionRule] pattern is invalid or a scrub fails. The
/// caller turns this into a typed fail-closed outcome (FR-003).
class SecretScrubberError implements Exception {
  final String message;
  final Object? cause;

  const SecretScrubberError(this.message, {this.cause});

  @override
  String toString() => 'SecretScrubberError: $message';
}

/// Decides whether one regex match is really the PII/secret the rule names.
///
/// A regex alone cannot express "a digit run that passes Luhn" or "a phone
/// number, not an EAN-13 barcode"; the validator gets the whole [input] and the
/// [match] so it can inspect both the matched text and its surroundings (the
/// word before an order id, for example).
typedef _SecretMatchValidator = bool Function(String input, Match match);

/// Scrubs secret-like substrings out of a payload before it is persisted or
/// sent to a model/provider (FR-005).
class SecretScrubber {
  final List<RedactionRule> rules;

  /// Compiled patterns, paired with their rule and optional validator. Built
  /// once at construction so a bad pattern fails at construction rather than
  /// mid-scrub.
  final List<(RedactionRule, RegExp, _SecretMatchValidator?)> _compiled;

  SecretScrubber({required this.rules})
    : _compiled = _compile(rules, const <String, _SecretMatchValidator>{});

  SecretScrubber._({
    required this.rules,
    required Map<String, _SecretMatchValidator> validators,
  }) : _compiled = _compile(rules, validators);

  /// The default rule set: the shared secret/PII rules ([_baseRules]).
  ///
  /// [policyRules] are the rules a host's governance policy declares. They are
  /// applied BEFORE the defaults, and a policy rule shadows a PII default of
  /// the same name ([_shadowableDefaults]) so the policy replacement is the
  /// one that wins on text both would match (#309). A policy rule named after
  /// a secret detector never disables it: redaction only ever widens.
  factory SecretScrubber.defaults({
    List<RedactionRule> policyRules = const [],
  }) {
    final policyNames = {for (final rule in policyRules) rule.name};
    return SecretScrubber._(
      rules: [
        ...policyRules,
        ..._baseRules().where(
          (rule) =>
              !(_shadowableDefaults.contains(rule.name) &&
                  policyNames.contains(rule.name)),
        ),
      ],
      validators: <String, _SecretMatchValidator>{
        // The phone validator belongs to the DEFAULT phone rule. A policy rule
        // that reuses the name is not a phone, and inheriting the heuristics
        // would silently reject its own matches (a date-shaped policy pattern
        // is exactly what _plausiblePhone throws away).
        if (!policyNames.contains('phone')) 'phone': _plausiblePhone,
      },
    );
  }

  /// The default rule names a policy rule may shadow.
  ///
  /// Only the PII defaults: their replacement token is a labeling choice. A
  /// shadowed secret detector would silently weaken redaction, so secret
  /// rules always keep running — the policy rule is first in the list and
  /// still wins on the text it matches.
  static const Set<String> _shadowableDefaults = {'email', 'phone'};

  /// The domain-neutral rule set for structured identifiers (issue #332).
  ///
  /// It starts from the default rules and adds boundary-aware rules for the
  /// values any payload carries: payment cards (Luhn-checked), CVVs, IBANs
  /// (mod-97 checked) and session cookies. Its phone rule only matches
  /// structured numbers, so an EAN-13/UPC barcode, a numeric SKU or an order
  /// id survives untouched.
  factory SecretScrubber.structuredIdentifiersSafe() => SecretScrubber._(
    rules: [
      ..._baseRules(),
      RedactionRule.fromTrusted(
        name: 'payment-card',
        pattern: r'(?<![\dA-Za-z])(?:\d[ -]?){12,18}\d(?![\dA-Za-z])',
        replacement: '[REDACTED:payment-card]',
      ),
      RedactionRule.fromTrusted(
        name: 'cvv',
        pattern: r'(?i)\b(cvv2?|cvc2?|csc|security code|card verification (?:code|value))\s*[:=#-]?\s*\d{3,4}\b',
        replacement: r'$1: [REDACTED:cvv]',
      ),
      RedactionRule.fromTrusted(
        name: 'iban',
        pattern: r'(?<![\w])[A-Z]{2}\d{2}(?:[ ]?[A-Z0-9]{4}){2,7}(?:[ ]?[A-Z0-9]{1,4})?(?![\w])',
        replacement: '[REDACTED:iban]',
      ),
      RedactionRule.fromTrusted(
        name: 'session-cookie',
        pattern: r'(?i)\b(session(?:_?id)?|jsessionid|phpsessid|connect\.sid|sid|auth(?:_token)?|csrf(?:_token)?)\s*=\s*[^;\s,]{8,}',
        replacement: r'$1=[REDACTED:session-cookie]',
      ),
    ],
    validators: <String, _SecretMatchValidator>{
      'phone': _plausiblePhone,
      'payment-card': _validPaymentCard,
      'iban': _validIban,
    },
  );

  /// The commerce-safe alias of [SecretScrubber.structuredIdentifiersSafe]
  /// (issue #279).
  ///
  /// Kept so existing commerce hosts keep working without a rename; the
  /// generic validation it applies was never commerce-specific (issue #332),
  /// so new callers should use the domain-neutral name.
  factory SecretScrubber.commerceSafe() =>
      SecretScrubber.structuredIdentifiersSafe();

  /// The shared secret/PII rules both factories start from.
  ///
  /// The phone pattern is boundary-aware (issue #279): a bare digit run with
  /// no phone structure is never a match, so an EAN-13/UPC barcode, a numeric
  /// SKU or an order id is preserved. Only a `+`-prefixed international
  /// number, a parenthesized area code, or a separator-grouped number is
  /// considered, and [_plausiblePhone] then rejects the ones whose surrounding
  /// label says they are an identifier.
  static List<RedactionRule> _baseRules() => [
    // Headers first: a credential inside `Authorization: Bearer …` is
    // redacted as one header instead of being half-matched by a key rule.
    RedactionRule.fromTrusted(
      name: 'authorization-header',
      pattern: r'(?i)\b(authorization|proxy-authorization)\s*[:=]\s*(?:bearer|basic|token|digest)?\s*[A-Za-z0-9._~+/=-]{8,}',
      replacement: r'$1: [REDACTED:authorization]',
    ),
    RedactionRule.fromTrusted(
      name: 'bearer-token',
      pattern: r'(?i)\bbearer\s+[A-Za-z0-9._~+/=-]{8,}',
      replacement: '[REDACTED:authorization]',
    ),
    // Provider API keys. The specific prefixes run before the generic
    // OpenAI shape so `sk-ant-…` is never labelled as an OpenAI key; the
    // leading boundary keeps a hyphenated word (`disk-usage-…`) intact.
    RedactionRule.fromTrusted(
      name: 'anthropic-api-key',
      pattern: r'\bsk-ant-[A-Za-z0-9_-]{16,}',
      replacement: '[REDACTED:anthropic-api-key]',
    ),
    RedactionRule.fromTrusted(
      name: 'openai-api-key',
      pattern: r'\bsk-(?!ant-)[A-Za-z0-9_-]{20,}',
      replacement: '[REDACTED:openai-api-key]',
    ),
    RedactionRule.fromTrusted(
      name: 'google-api-key',
      pattern: r'\bAIza[0-9A-Za-z_-]{35}',
      replacement: '[REDACTED:google-api-key]',
    ),
    RedactionRule.fromTrusted(
      name: 'aws-access-key-id',
      pattern: r'AKIA[0-9A-Z]{16}',
      replacement: '[REDACTED:aws-access-key-id]',
    ),
    RedactionRule.fromTrusted(
      name: 'github-pat',
      pattern: r'gh[pousr]_[A-Za-z0-9]{36,}',
      replacement: '[REDACTED:github-pat]',
    ),
    RedactionRule.fromTrusted(
      name: 'jwt',
      pattern: r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
      replacement: '[REDACTED:jwt]',
    ),
    // The whole armor first: header, base64 body and footer. The fallback
    // below then covers a key truncated without its footer, where every
    // trailing line is still key material (fail closed).
    RedactionRule.fromTrusted(
      name: 'private-key',
      pattern: r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----[\s\S]*?-----END [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----',
      replacement: '[REDACTED:private-key]',
    ),
    RedactionRule.fromTrusted(
      name: 'private-key-header',
      pattern: r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----[\s\S]*',
      replacement: '[REDACTED:private-key-header]',
    ),
    RedactionRule.fromTrusted(
      name: 'slack-token',
      pattern: r'xox[abprs]-[A-Za-z0-9-]{10,}',
      replacement: '[REDACTED:slack-token]',
    ),
    RedactionRule.fromTrusted(
      name: 'stripe-live-key',
      pattern: r'[sr]k_live_[A-Za-z0-9]{20,}',
      replacement: '[REDACTED:stripe-live-key]',
    ),
    RedactionRule.fromTrusted(
      name: 'email',
      pattern: r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
      replacement: '[REDACTED:email]',
    ),
    // Boundary-aware: `+` international, a parenthesized area code, or a
    // separator-grouped number. A plain digit run (barcode, SKU, order id)
    // never matches, and the validator below rejects identifier contexts.
    RedactionRule.fromTrusted(
      name: 'phone',
      pattern: r'(?<![\w+])(?:\+\d[\d\s().-]{5,18}\d|\(?\d{1,4}\)?[\s.-]\d[\d\s.-]{4,13}\d)(?![\w])',
      replacement: '[REDACTED:phone]',
    ),
  ];

  static List<(RedactionRule, RegExp, _SecretMatchValidator?)> _compile(
    List<RedactionRule> rules,
    Map<String, _SecretMatchValidator> validators,
  ) {
    final compiled = <(RedactionRule, RegExp, _SecretMatchValidator?)>[];
    for (final rule in rules) {
      try {
        // ECMAScript has no inline flag group; `(?i)` at the start is this
        // scrubber's spelling for a case-insensitive rule (issue #279).
        final inlineCaseInsensitive = rule.pattern.startsWith('(?i)');
        final source = inlineCaseInsensitive
            ? rule.pattern.substring(4)
            : rule.pattern;
        compiled.add((
          rule,
          RegExp(source, caseSensitive: !inlineCaseInsensitive),
          validators[rule.name],
        ));
      } on FormatException catch (e) {
        throw SecretScrubberError(
          'invalid pattern for rule "${rule.name}"',
          cause: e,
        );
      }
    }
    return compiled;
  }

  /// Whether [payload] contains any secret-like substring.
  bool matches(String payload) {
    for (final (_, pattern, validator) in _compiled) {
      if (validator == null) {
        if (pattern.hasMatch(payload)) return true;
      } else if (pattern
          .allMatches(payload)
          .any((match) => validator(payload, match))) {
        return true;
      }
    }
    return false;
  }

  /// Returns [payload] with every secret-like substring replaced by its rule's
  /// replacement token. Throws [SecretScrubberError] on failure so the caller
  /// fails closed (FR-003).
  String scrub(String payload) {
    try {
      var out = payload;
      for (final (rule, pattern, validator) in _compiled) {
        out = out.replaceAllMapped(pattern, (match) {
          if (validator != null && !validator(out, match)) {
            return match.group(0)!;
          }
          return _expand(rule.replacement, match);
        });
      }
      return out;
    } on Object catch (e) {
      throw SecretScrubberError('scrub failed', cause: e);
    }
  }

  /// Expands `$1`-style group references in a replacement against [match].
  ///
  /// Rules that redact only part of a match (a `CVV:` label, a cookie name)
  /// keep the label by referencing its group; a rule without references is
  /// unchanged.
  static String _expand(String template, Match match) {
    if (!template.contains(r'$')) return template;
    return template.replaceAllMapped(_groupReference, (reference) {
      final index = int.parse(reference.group(1)!);
      if (index > match.groupCount) return reference.group(0)!;
      return match.group(index) ?? '';
    });
  }

  /// Rejects a phone-shaped match that is really an identifier.
  ///
  /// The digit count must be a real phone length (7–15) and the label before
  /// the match must not name an order, SKU, barcode or other identifier: an
  /// order id like `ORDER-2024-000123456` matches the separator-grouped shape,
  /// but its `ORDER` label says what it is.
  static bool _plausiblePhone(String input, Match match) {
    final raw = match.group(0)!;
    final digits = _digitsOf(raw);
    if (digits.length < 7 || digits.length > 15) return false;
    // A date or a decimal amount has phone-like separators but is not a phone.
    if (_dateLike.hasMatch(raw.trim()) || _decimalLike.hasMatch(raw.trim())) {
      return false;
    }
    final before = _precedingWord(input, match.start);
    return !_identifierLabel.hasMatch(before);
  }

  /// A `$1`-style group reference in a replacement template.
  static final RegExp _groupReference = RegExp(r'\$(\d+)');

  /// A calendar-shaped run (`2024-06-01`, `01/06/2024`).
  static final RegExp _dateLike = RegExp(
    r'^(?:\d{4}[-/.]\d{1,2}[-/.]\d{1,2}|\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4})$',
  );

  /// A decimal amount (`1234567.89`): separated digit groups, tiny tail.
  static final RegExp _decimalLike = RegExp(r'^\d+[.]\d{1,2}$');

  /// The labels that mark a number as an identifier, never a phone.
  ///
  /// The label must be a whole word: an unanchored alternation matches the
  /// tail of ordinary words (`valid ` ends in `id `, `piano ` in `no `) and
  /// would leave real phone numbers unredacted.
  static final RegExp _identifierLabel = RegExp(
    r'(?:^|[^\w])(order|sku|upc|ean|isbn|gtin|ref|invoice|batch|lot|serial|'
    r'tracking|id|code|no|number|#)\s*[:#-]?\s*$',
    caseSensitive: false,
  );

  /// Accepts a payment card: 13–19 digits passing Luhn.
  ///
  /// A bare 13-digit run is only treated as a card when it carries card
  /// context or separators, because an EAN-13 barcode is exactly that shape
  /// and ~1 in 10 barcodes passes Luhn by chance. Longer bare runs (15/16/19
  /// digits) are card-shaped enough to check on Luhn alone.
  static bool _validPaymentCard(String input, Match match) {
    final raw = match.group(0)!;
    final digits = _digitsOf(raw);
    if (digits.length < 13 || digits.length > 19) return false;
    final structured = raw.contains(' ') || raw.contains('-');
    final context = _precedingWord(input, match.start);
    final cardContext = _cardContext.hasMatch(context);
    if (!structured && !cardContext && digits.length < 15) return false;
    return _luhn(digits);
  }

  /// The labels that give a bare digit run card context.
  static final RegExp _cardContext = RegExp(
    r'(card|pan|cc|visa|mastercard|amex|discover|jcb|unionpay|credit)',
    caseSensitive: false,
  );

  /// Accepts an IBAN: 15–34 chars whose mod-97 remainder is 1.
  static bool _validIban(String input, Match match) {
    final iban = match.group(0)!.replaceAll(' ', '');
    if (iban.length < 15 || iban.length > 34) return false;
    // Move the first four chars to the end, then fold each code unit into
    // the mod-97 remainder directly: a digit contributes one decimal digit,
    // a letter its 10..35 value contributes two.
    final rearranged = iban.substring(4) + iban.substring(0, 4);
    var remainder = 0;
    for (final unit in rearranged.codeUnits) {
      final value = unit >= 0x30 && unit <= 0x39 ? unit - 0x30 : unit - 55;
      remainder = value >= 10
          ? (remainder * 100 + value) % 97
          : (remainder * 10 + value) % 97;
    }
    return remainder == 1;
  }

  /// Everything that is not a decimal digit.
  static final RegExp _nonDigit = RegExp(r'\D');

  static String _digitsOf(String value) => value.replaceAll(_nonDigit, '');

  /// The word (and separator) immediately before [offset], lower-cased.
  static String _precedingWord(String input, int offset) {
    final start = offset > 24 ? offset - 24 : 0;
    return input.substring(start, offset);
  }

  /// The Luhn checksum over a digit-only string.
  static bool _luhn(String digits) {
    var sum = 0;
    var double = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var value = digits.codeUnitAt(i) - 48;
      if (double) {
        value *= 2;
        if (value > 9) value -= 9;
      }
      sum += value;
      double = !double;
    }
    return digits.isNotEmpty && sum % 10 == 0;
  }
}
