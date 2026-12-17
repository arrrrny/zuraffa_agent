// The pure-Dart mirrors of the platform-channel error shapes.
//
// The kernel's ZfaPlatformFailureMapper classifies platform errors by EXACT
// runtime type name - it cannot import Flutter either - so the taxonomy is
// proven by shape, not by the Flutter SDK class. These mirrors carry the names
// the mapper matches, and the Flutter OS packages exercise the real
// PlatformException / MissingPluginException through the same mapper.

/// Mirror of Flutter's `PlatformException`: the OS side answered an error.
final class PlatformException implements Exception {
  /// Creates the mirror with the OS-side [code] and [message].
  const PlatformException({required this.code, this.message});

  /// The OS-side error code.
  final String code;

  /// The OS-side error message.
  final String? message;

  @override
  String toString() => 'PlatformException($code, $message)';
}

/// Mirror of Flutter's `MissingPluginException`: no implementation is
/// registered for this OS.
final class MissingPluginException implements Exception {
  /// Creates the mirror with the registration error [message].
  const MissingPluginException([this.message]);

  /// The registration error detail.
  final String? message;

  @override
  String toString() => 'MissingPluginException($message)';
}

/// Mirror of a host's `PlatformError` spelling: the OS side answered an
/// error. Same defect as [PlatformException], newer name.
final class PlatformError implements Exception {
  /// Creates the mirror with the OS-side [code] and [message].
  const PlatformError({required this.code, this.message});

  /// The OS-side error code.
  final String code;

  /// The OS-side error message.
  final String? message;

  @override
  String toString() => 'PlatformError($code, $message)';
}

/// Mirror of a host's `MissingPluginError` spelling: no implementation is
/// registered for this OS. Same defect as [MissingPluginException], newer
/// name.
final class MissingPluginError implements Exception {
  /// Creates the mirror with the registration error [message].
  const MissingPluginError([this.message]);

  /// The registration error detail.
  final String? message;

  @override
  String toString() => 'MissingPluginError($message)';
}
