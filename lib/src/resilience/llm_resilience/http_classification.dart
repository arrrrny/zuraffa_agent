// The HTTP-status classification seam: the 429/401/403/408/5xx mapping, the
// Retry-After parsing and clamping, the IMF-fixdate parser, and the
// context-window marker scan.
part of '../llm_resilience.dart';

// ---------------------------------------------------------------------------
// HTTP status classification
// ---------------------------------------------------------------------------

AppFailure? _classifyHttp(Object error, StackTrace? stackTrace) {
  if (error is! LlmHttpStatusError) return null;
  final status = error.statusCode;
  if (status == 429) {
    return AppFailure.rateLimit(
      message: error.message,
      scope: 'llm',
      code: error.vendorCode,
      retryAfter: _retryAfter(error.retryAfterHeader),
    );
  }
  if (_isContextWindow(error)) {
    return AppFailure.policyDenied(
      message: error.message,
      code: error.vendorCode ?? 'context_window_exceeded',
    );
  }
  if (status == 401) {
    return AppFailure.unauthenticated(
      message: error.message,
      code: error.vendorCode,
    );
  }
  if (status == 403) {
    return AppFailure.policyDenied(
      message: error.message,
      code: error.vendorCode,
    );
  }
  if (status == 408) {
    // The kernel has no `timeout` network reason; `connect` is documented as
    // "timed out before a response", which is exactly a 408.
    return AppFailure.network(
      message: error.message,
      statusCode: status,
      reason: NetworkFailureReason.connect,
      vendorCode: error.vendorCode,
    );
  }
  if (status >= 500) {
    return AppFailure.network(
      message: error.message,
      statusCode: status,
      reason: NetworkFailureReason.unknown,
      vendorCode: error.vendorCode,
    );
  }
  return null;
}

/// The longest `Retry-After` wait honored.
///
/// A hint beyond this is a server mistake (or clock skew) that would stall the
/// caller for no benefit, and an unbounded value could sleep for days.
const Duration _maxRetryAfter = Duration(hours: 1);

/// Parses `Retry-After` as seconds or as an HTTP date, or answers `null`.
///
/// The result is clamped to `[Duration.zero, _maxRetryAfter]`: a negative
/// header waits zero and an absurd one waits at most the ceiling.
Duration? _retryAfter(String? header) {
  if (header == null) return null;
  final trimmed = header.trim();
  final seconds = int.tryParse(trimmed);
  if (seconds != null) {
    // Clamp before scaling: seconds * 1e6 can overflow the microsecond int.
    return Duration(seconds: seconds.clamp(0, _maxRetryAfter.inSeconds));
  }
  final at = _parseHttpDate(trimmed);
  if (at == null) return null;
  return _clampRetryAfter(at.difference(DateTime.now()));
}

Duration _clampRetryAfter(Duration wait) {
  if (wait.isNegative) return Duration.zero;
  return wait > _maxRetryAfter ? _maxRetryAfter : wait;
}

/// Parses an HTTP-date (`Retry-After` allows one), or answers `null`.
///
/// IMF-fixdate (`Sun, 06 Nov 1994 08:49:37 GMT`) is the format RFC 9110
/// requires senders to use; the obsolete RFC 850 and asctime forms are not
/// worth carrying for a retry hint, and an unreadable header degrades to
/// "no wait" exactly like a malformed one does.
DateTime? _parseHttpDate(String value) {
  final match = _httpDatePattern.firstMatch(value);
  if (match == null) return null;
  final month = _httpMonths[match.group(2)!.toLowerCase()];
  if (month == null) return null;
  final day = int.parse(match.group(1)!);
  final year = int.parse(match.group(3)!);
  final hour = int.parse(match.group(4)!);
  final minute = int.parse(match.group(5)!);
  final second = int.parse(match.group(6)!);
  if (day < 1 || day > 31 || hour > 23 || minute > 59 || second > 60) {
    return null;
  }
  final at = DateTime.utc(year, month, day, hour, minute, second);
  // DateTime normalizes overflow (31 Feb becomes 3 Mar); reject it instead.
  if (at.day != day || at.month != month) return null;
  return at;
}

final RegExp _httpDatePattern = RegExp(
  r'^[A-Za-z]{3}, (\d{2}) ([A-Za-z]{3}) (\d{4}) '
  r'(\d{2}):(\d{2}):(\d{2}) GMT$',
);

const Map<String, int> _httpMonths = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

/// Whether the provider named a context-window overflow.
bool _isContextWindow(LlmHttpStatusError error) {
  final text = '${error.vendorCode ?? ''} ${error.message} ${error.body ?? ''}'
      .toLowerCase();
  return _contextWindowMarkers.any(text.contains);
}

const List<String> _contextWindowMarkers = [
  'context_length_exceeded',
  'context length',
  'context window',
  'maximum context',
  'too many tokens',
  'prompt is too long',
  'input is too long',
  'exceeds the maximum',
];
