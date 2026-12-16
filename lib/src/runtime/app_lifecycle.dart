/// The app-lifecycle vocabulary a host forwards into the runtime (issue #279).
///
/// The member names mirror Flutter's `AppLifecycleState`, so an
/// `AppLifecycleListener`'s `onStateChange` maps one-to-one without the pure
/// Dart package importing Flutter. `resumed` is foreground; `inactive`,
/// `hidden`, `paused` and `detached` all mean the app is leaving the
/// foreground (or dying) and the runtime must checkpoint.
library;

/// One app-lifecycle state, mirroring Flutter's `AppLifecycleState` names.
enum ZfaAppLifecycleState {
  /// The app is visible and responding to input.
  resumed,

  /// The app is visible but not focused (a call, the app switcher).
  inactive,

  /// The app is hidden (just before [paused] on mobile).
  hidden,

  /// The app is in the background; no frames run.
  paused,

  /// The app's engine is being torn down.
  detached;

  /// Whether this state still allows the runtime to start new work.
  bool get isForeground => this == resumed;

  /// Parses Flutter's state name (`AppLifecycleState.paused` → `paused`).
  static ZfaAppLifecycleState? tryParse(Object? value) {
    if (value == null) return null;
    final name = value.toString().split('.').last;
    for (final state in values) {
      if (state.name == name) return state;
    }
    return null;
  }
}
