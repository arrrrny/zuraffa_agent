/// Assertion helpers shared by every requirement check.
///
/// A `check()` function is used instead of `assert` so the example keeps
/// verifying its own output when compiled without asserts (AOT).
library;

import 'dart:io';

/// Thrown by [check] when a condition does not hold; the runner reports it.
final class CheckFailure implements Exception {
  const CheckFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Whether `assert` statements run in this invocation (`--enable-asserts`).
///
/// `dart run` keeps asserts off, so a package whose constructor validation is
/// assert-based cannot be probed without the flag; checks that depend on it
/// branch on this and say so.
bool get assertsEnabled {
  var enabled = false;
  assert(enabled = true);
  return enabled;
}

/// Prints a visible note from inside a requirement check.
void note(String message) => stdout.writeln('[NOTE] $message');

/// Reports a tracked workaround in the plan's output contract
/// (`[WORKAROUND <owner>/<repo>#<n>]`), so a reader of the run sees every
/// workaround a requirement leans on. Non-failing, like [note].
void workaround(String issue, String what) =>
    stdout.writeln('[WORKAROUND $issue] $what');

/// Fails with [message] unless [condition] is true.
void check(bool condition, String message) {
  if (!condition) throw CheckFailure(message);
}

/// Fails with `"<what>: expected <expected>, got <actual>"` style text.
///
/// Compares structurally: lists, sets and maps are equal when their elements
/// are equal, since Dart's `==` on collections is identity.
void checkEquals(Object? expected, Object? actual, String what) {
  if (!deepEquals(expected, actual)) {
    throw CheckFailure('$what: expected <$expected>, got <$actual>');
  }
}

/// Structural equality over null, primitives, [Iterable]s and [Map]s.
bool deepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!deepEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is Set && b is Set) {
    if (a.length != b.length) return false;
    for (final value in a) {
      if (!b.any((other) => deepEquals(value, other))) return false;
    }
    return true;
  }
  if (a is Iterable && b is Iterable) {
    final left = a.toList(growable: false);
    final right = b.toList(growable: false);
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (!deepEquals(left[i], right[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Runs [body], asserting it throws an [T] whose `toString()` contains
/// [textContains] (when given). Returns the thrown error.
Future<T> expectThrows<T>(
  Future<void> Function() body, {
  String? textContains,
  String? because,
}) async {
  Object? thrown;
  try {
    await body();
  } on Object catch (error) {
    thrown = error;
  }
  final reason = because == null ? '' : ' ($because)';
  check(
    thrown != null,
    'expected a ${_typeName(T)} to be thrown$reason, nothing was thrown',
  );
  check(
    thrown is T,
    'expected a ${_typeName(T)}$reason, got ${thrown.runtimeType}: $thrown',
  );
  if (textContains != null) {
    check(
      thrown.toString().contains(textContains),
      'expected the ${_typeName(T)} text to contain '
      '"$textContains"$reason, got: $thrown',
    );
  }
  return thrown as T;
}

/// Synchronous variant of [expectThrows].
T expectThrowsSync<T>(
  void Function() body, {
  String? textContains,
  String? because,
}) {
  Object? thrown;
  try {
    body();
  } on Object catch (error) {
    thrown = error;
  }
  final reason = because == null ? '' : ' ($because)';
  check(
    thrown != null,
    'expected a ${_typeName(T)} to be thrown$reason, nothing was thrown',
  );
  check(
    thrown is T,
    'expected a ${_typeName(T)}$reason, got ${thrown.runtimeType}: $thrown',
  );
  if (textContains != null) {
    check(
      thrown.toString().contains(textContains),
      'expected the ${_typeName(T)} text to contain '
      '"$textContains"$reason, got: $thrown',
    );
  }
  return thrown as T;
}

String _typeName(Type type) {
  final text = type.toString();
  return text.startsWith('_') ? 'private type' : text;
}

/// The clearing value for a nullable `copyWith` field.
///
/// Generated `copyWith` methods default optional fields to an opaque
/// sentinel, so an explicit `null` is what clears a field. Passing that
/// `null` through a call keeps `avoid_redundant_argument_values` quiet: the
/// lint misreads the sentinel default as `null` and flags a literal.
T? cleared<T>() => null;

/// Creates a unique temp directory, runs [body] with it, then deletes it.
Future<void> withTempDir(
  String prefix,
  Future<void> Function(Directory dir) body,
) async {
  final dir = await Directory.systemTemp.createTemp(prefix);
  try {
    await body(dir);
  } finally {
    if (dir.existsSync()) await dir.delete(recursive: true);
  }
}
