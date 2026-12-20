// SecretScrubber tests (FR-005, SC-006, contracts/observability.md).
//
// The scrubber redacts secret-like payloads by default: the shared base rules
// (awsKey, githubPat, jwt, full PEM private keys, provider API keys,
// slackToken, stripeLiveKey, Authorization/Bearer) plus general PII
// (email, phone). A scrubber failure fails closed (FR-003) — the caller
// turns a thrown [SecretScrubberError] into a typed fail-closed outcome.
import 'package:test/test.dart';
import 'package:zuraffa_agent/zuraffa_agent.dart';

void main() {
  group('SecretScrubber.defaults', () {
    final scrubber = SecretScrubber.defaults();

    test('redacts an AWS access key id', () {
      // Built by concatenation so the literal key shape never sits in source
      // (GitHub push protection would otherwise flag the fixture).
      final key =
          'AK'
          'IA'
          'ABCDEFGHIJKLMNOP';
      final out = scrubber.scrub('key $key here');
      expect(out, contains('[REDACTED:aws-access-key-id]'));
      expect(out, isNot(contains(key)));
    });

    test('redacts a github PAT', () {
      final key =
          'gh'
          'p_'
          'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
      final out = scrubber.scrub('token $key');
      expect(out, contains('[REDACTED:github-pat]'));
      expect(out, isNot(contains(key)));
    });

    test('redacts a JWT', () {
      final out = scrubber.scrub(
        'auth eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcdefghijklmnop',
      );
      expect(out, contains('[REDACTED:jwt]'));
    });

    test('redacts a private key header', () {
      final out = scrubber.scrub('-----BEGIN RSA PRIVATE KEY-----');
      expect(out, contains('[REDACTED:private-key-header]'));
    });

    test('redacts a slack token', () {
      final key =
          'xox'
          'b-1234567890-abcdefghij';
      final out = scrubber.scrub('slack $key');
      expect(out, contains('[REDACTED:slack-token]'));
      expect(out, isNot(contains(key)));
    });

    test('redacts a stripe live key', () {
      final key =
          'sk'
          '_live_'
          'ABCDEFGHIJKLMNOPQRSTUVWX';
      final out = scrubber.scrub('stripe $key');
      expect(out, contains('[REDACTED:stripe-live-key]'));
      expect(out, isNot(contains(key)));
    });

    test('redacts an email address', () {
      final out = scrubber.scrub('contact me at jane.doe@example.com now');
      expect(out, contains('[REDACTED:email]'));
      expect(out, isNot(contains('jane.doe@example.com')));
    });

    test('leaves a benign payload unchanged', () {
      const benign = 'the quick brown fox jumps over the lazy dog 12345';
      expect(scrubber.scrub(benign), benign);
      expect(scrubber.matches(benign), isFalse);
    });

    test('matches reports true for a secret-bearing payload', () {
      final key =
          'AK'
          'IA'
          'ABCDEFGHIJKLMNOP';
      expect(scrubber.matches(key), isTrue);
    });

    test('leaves an EAN-13 barcode untouched (boundary-aware phone rule)', () {
      const ean13 = '4006381333931';
      expect(scrubber.scrub(ean13), ean13);
      expect(scrubber.matches(ean13), isFalse);
    });

    test('leaves a UPC-A barcode untouched', () {
      const upc = '036000291452';
      expect(scrubber.scrub(upc), upc);
    });

    test('leaves an epoch timestamp untouched', () {
      const epoch = '1734567890';
      expect(scrubber.scrub(epoch), epoch);
    });

    test('still redacts a structured phone number', () {
      final out = scrubber.scrub('call +1 (415) 555-2671 now');
      expect(out, contains('[REDACTED:phone]'));
      expect(out, isNot(contains('555-2671')));
    });
  });

  group('SecretScrubber.defaults with policy rules', () {
    test('a policy rule named phone does not inherit the phone validator', () {
      // The validator is keyed by rule name, so before #309's follow-up a
      // policy rule that reused `phone` had _plausiblePhone applied and its
      // date-shaped matches were silently rejected.
      final scrubber = SecretScrubber.defaults(
        policyRules: [
          RedactionRule.fromTrusted(
            name: 'phone',
            pattern: r'\d{4}-\d{2}-\d{2}',
            replacement: '[POLICY:date]',
          ),
        ],
      );
      expect(
        scrubber.scrub('released 2024-06-01 today'),
        'released [POLICY:date] today',
      );
    });

    test('a policy rule named after a secret detector does not disable it', () {
      final scrubber = SecretScrubber.defaults(
        policyRules: [
          RedactionRule.fromTrusted(
            name: 'jwt',
            pattern: 'ONLY-THIS-JWT-SHAPE',
            replacement: '[POLICY:jwt]',
          ),
        ],
      );
      final out = scrubber.scrub(
        'auth eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcdefghijklmnop',
      );
      expect(out, contains('[REDACTED:jwt]'));
      expect(out, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      // The policy rule still redacts its own shape.
      expect(
        scrubber.scrub('x ONLY-THIS-JWT-SHAPE y'),
        contains('[POLICY:jwt]'),
      );
    });

    test('a policy rule shadows a PII default of the same name', () {
      final scrubber = SecretScrubber.defaults(
        policyRules: [
          RedactionRule.fromTrusted(
            name: 'email',
            pattern: r'\S+@\S+\.\S+',
            replacement: '[POLICY:email]',
          ),
        ],
      );
      final out = scrubber.scrub('mail a@b.com now');
      expect(out, contains('[POLICY:email]'));
      expect(out, isNot(contains('[REDACTED:email]')));
    });
  });

  group('SecretScrubber.commerceSafe', () {
    final scrubber = SecretScrubber.commerceSafe();

    test('preserves EAN-13 and UPC-A barcodes', () {
      for (final barcode in ['4006381333931', '036000291452']) {
        expect(scrubber.scrub(barcode), barcode, reason: barcode);
      }
    });

    test('preserves numeric SKUs and order ids', () {
      for (final id in [
        'SKU-12345678',
        '98765432',
        'ORDER-2024-000123456',
        'order 2024-000123456',
      ]) {
        expect(scrubber.scrub(id), id, reason: id);
      }
    });

    test('preserves a date and an epoch timestamp', () {
      for (final value in ['2024-06-01', '1734567890']) {
        expect(scrubber.scrub(value), value, reason: value);
      }
    });

    test('redacts a Luhn-valid card number', () {
      final out = scrubber.scrub('paid with 4111 1111 1111 1111');
      expect(out, contains('[REDACTED:payment-card]'));
      expect(out, isNot(contains('4111 1111 1111 1111')));
    });

    test('leaves a Luhn-invalid card-shaped number alone', () {
      const invalid = '4111 1111 1111 1112';
      expect(scrubber.scrub(invalid), invalid);
    });

    test('redacts a phone number', () {
      final out = scrubber.scrub('ring +90 532 123 45 67');
      expect(out, contains('[REDACTED:phone]'));
    });

    test('redacts a phone number after an ordinary word', () {
      // The identifier-label guard must not fire on the tail of a word
      // (`valid ` ends in `id `, `paid ` too): those are phones, not ids.
      for (final payload in [
        'call +1 415 555 2671',
        'valid +1 415 555 2671',
        'paid 415-555-2671',
        'piano 415-555-2671',
      ]) {
        expect(
          scrubber.scrub(payload),
          contains('[REDACTED:phone]'),
          reason: payload,
        );
      }
    });

    test('redacts an IBAN', () {
      final out = scrubber.scrub('iban DE89 3704 0044 0532 0130 00');
      expect(out, contains('[REDACTED:iban]'));
      expect(out, isNot(contains('DE89 3704')));
    });

    test('leaves an IBAN-shaped string with a bad checksum alone', () {
      const bad = 'DE00 3704 0044 0532 0130 00';
      expect(scrubber.scrub(bad), bad);
    });

    test('redacts a CVV with its label', () {
      final out = scrubber.scrub('CVV: 123');
      expect(out, contains('[REDACTED:cvv]'));
      expect(out, isNot(contains('123')));
    });

    test('redacts a session cookie value', () {
      final out = scrubber.scrub('session=abc123def456; path=/');
      expect(out, contains('[REDACTED:session-cookie]'));
      expect(out, isNot(contains('abc123def456')));
    });

    test('redacts an Authorization header and a bare bearer token', () {
      final header = scrubber.scrub('Authorization: Bearer abcdef1234567890');
      expect(header, contains('[REDACTED:authorization]'));
      expect(header, isNot(contains('abcdef1234567890')));

      final bare = scrubber.scrub('Bearer abcdef1234567890');
      expect(bare, contains('[REDACTED:authorization]'));
    });
  });

  group('SecretScrubber.structuredIdentifiersSafe', () {
    final scrubber = SecretScrubber.structuredIdentifiersSafe();

    test('is the canonical factory and commerceSafe is its alias', () {
      final commerce = SecretScrubber.commerceSafe();
      const corpus = [
        'paid with 4111 1111 1111 1111',
        'iban DE89 3704 0044 0532 0130 00',
        'session=abc123def456; path=/',
        'Authorization: Bearer abcdef1234567890',
        'CVV: 123',
        'call +1 (415) 555-2671 now',
        'barcode 4006381333931',
        'SKU-12345678',
        'ORDER-2024-000123456',
        'plain text with no identifiers',
      ];
      for (final payload in corpus) {
        expect(
          scrubber.scrub(payload),
          commerce.scrub(payload),
          reason: payload,
        );
        expect(
          scrubber.matches(payload),
          commerce.matches(payload),
          reason: payload,
        );
      }
    });

    test('redacts structured financial and session identifiers', () {
      final out = scrubber.scrub(
        'card 4111 1111 1111 1111 iban DE89 3704 0044 0532 0130 00 '
        'session=abc123def456 Authorization: Bearer abcdef1234567890',
      );
      expect(out, contains('[REDACTED:payment-card]'));
      expect(out, contains('[REDACTED:iban]'));
      expect(out, contains('[REDACTED:session-cookie]'));
      expect(out, contains('[REDACTED:authorization]'));
      expect(out, isNot(contains('4111 1111 1111 1111')));
      expect(out, isNot(contains('DE89 3704')));
      expect(out, isNot(contains('abcdef1234567890')));
    });

    test(
      'preserves opaque numeric identifiers (barcodes, SKUs, order ids)',
      () {
        for (final id in [
          '4006381333931',
          '036000291452',
          'SKU-12345678',
          'ORDER-2024-000123456',
          '1734567890',
        ]) {
          expect(scrubber.scrub(id), id, reason: id);
        }
      },
    );
  });

  group('SecretScrubber custom + failure', () {
    test('a custom rule set is applied', () {
      final scrubber = SecretScrubber(
        rules: [
          RedactionRule.fromTrusted(
            name: 'ticket',
            pattern: r'TICKET-\d+',
            replacement: '[REDACTED:ticket]',
          ),
        ],
      );
      expect(
        scrubber.scrub('see TICKET-42 for details'),
        'see [REDACTED:ticket] for details',
      );
    });

    test('SecretScrubberError names itself and keeps its cause', () {
      final error = SecretScrubberError('bad', cause: StateError('why'));
      expect(error.toString(), 'SecretScrubberError: bad');
      expect(error.cause, isA<StateError>());
    });

    test('an invalid pattern fails closed with SecretScrubberError', () {
      expect(
        () => SecretScrubber(
          rules: [
            RedactionRule.fromTrusted(
              name: 'broken',
              pattern: r'(',
              replacement: 'x',
            ),
          ],
        ),
        throwsA(isA<SecretScrubberError>()),
      );
    });
  });

  group('SecretScrubber.defaults secret coverage (issue #343)', () {
    final scrubber = SecretScrubber.defaults();

    test('redacts a complete PEM private key block', () {
      final body1 = 'MIIEowIBAAKCAQEA1234567890abcdefghij';
      final body2 = 'QWERTYUIOPASDFGHJKLZXCVBNM0987654321';
      final pem = [
        '-----BEGIN RSA PRIVATE KEY-----',
        body1,
        body2,
        '-----END RSA PRIVATE KEY-----',
      ].join('\n');
      final out = scrubber.scrub(pem);
      expect(out, contains('[REDACTED:private-key]'));
      expect(out, isNot(contains(body1)));
      expect(out, isNot(contains(body2)));
      expect(out, isNot(contains('END RSA PRIVATE KEY')));
    });

    test('redacts a truncated PEM key body with no footer', () {
      final body1 = 'b3BlbnNzaC1rZXktdjEAAAAABG5vbmU';
      final body2 = 'AAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtz';
      final pem = [
        '-----BEGIN OPENSSH PRIVATE KEY-----',
        body1,
        body2,
      ].join('\n');
      final out = scrubber.scrub(pem);
      expect(out, contains('[REDACTED:private-key-header]'));
      expect(out, isNot(contains(body1)));
      expect(out, isNot(contains(body2)));
    });

    test('redacts a complete PGP armored private key block', () {
      final body1 = 'kQOYBF8xYzABCdEfGhIjKlMnOpQrStUvWxYz012345';
      final body2 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmn';
      final pgp = [
        '-----BEGIN PGP PRIVATE KEY BLOCK-----',
        body1,
        body2,
        '-----END PGP PRIVATE KEY BLOCK-----',
      ].join('\n');
      final out = scrubber.scrub(pgp);
      expect(out, contains('[REDACTED:private-key]'));
      expect(out, isNot(contains(body1)));
      expect(out, isNot(contains(body2)));
      expect(out, isNot(contains('END PGP PRIVATE KEY BLOCK')));
    });

    test('redacts a truncated PGP private key block with no footer', () {
      final body1 = 'kQOYBF8xYzABCdEfGhIjKlMnOpQrStUvWxYz012345';
      final body2 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmn';
      final pgp = [
        '-----BEGIN PGP PRIVATE KEY BLOCK-----',
        body1,
        body2,
      ].join('\n');
      final out = scrubber.scrub(pgp);
      expect(out, contains('[REDACTED:private-key-header]'));
      expect(out, isNot(contains(body1)));
      expect(out, isNot(contains(body2)));
    });

    test('redacts provider API keys', () {
      final openai =
          'sk'
          '-proj-'
          'A1b2C3d4E5f6G7h8I9j0K1l2M3n4';
      final openaiLegacy =
          'sk'
          '-'
          'A1b2C3d4E5f6G7h8I9j0K1l2M3n4';
      final anthropic =
          'sk'
          '-ant-'
          'api03-A1b2C3d4E5f6G7h8I9j0';
      final google =
          'AI'
          'za'
          'A1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6Q7r';
      final out = scrubber.scrub(
        'openai $openai legacy $openaiLegacy '
        'anthropic $anthropic google $google',
      );
      expect(out, contains('[REDACTED:openai-api-key]'));
      expect(out, contains('[REDACTED:anthropic-api-key]'));
      expect(out, contains('[REDACTED:google-api-key]'));
      for (final key in [openai, openaiLegacy, anthropic, google]) {
        expect(out, isNot(contains(key)), reason: key);
      }
    });

    test('redacts Authorization and Bearer headers by default', () {
      final out = scrubber.scrub(
        'Authorization: Bearer abcdef1234567890 and Bearer fedcba0987654321',
      );
      expect(out, isNot(contains('abcdef1234567890')));
      expect(out, isNot(contains('fedcba0987654321')));
      expect('[REDACTED:authorization]'.allMatches(out).length, 2);
    });

    test('preserves barcodes, SKUs and order ids', () {
      for (final id in [
        '4006381333931',
        '036000291452',
        'SKU-12345678',
        'ORDER-2024-000123456',
        '98765432',
        '1734567890',
      ]) {
        expect(scrubber.scrub(id), id, reason: id);
      }
    });

    test('does not mistake a hyphenated word for an OpenAI key', () {
      const text = 'disk-usage-reporting-in-the-dashboard';
      expect(scrubber.scrub(text), text);
    });
  });
}
