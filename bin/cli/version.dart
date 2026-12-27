// The version `zrf version` reports, read from this package's own pubspec so a
// release can never leave the CLI reporting a stale hand-copied constant
// (one source of truth, issue #310).
part of '../zfa_agent.dart';

/// The package version reported by `zrf version`.
///
/// One source of truth (issue #310): the version is read from this package's
/// own `pubspec.yaml`, so a release can never leave the CLI reporting a stale
/// hand-copied constant.
Future<String> resolveZfaAgentVersion() async {
  try {
    final entrypoint = await Isolate.resolvePackageUri(
      Uri.parse('package:zuraffa_agent/zuraffa_agent.dart'),
    );
    if (entrypoint != null) {
      final version = await versionFromPubspec(
        File.fromUri(entrypoint.resolve('../pubspec.yaml')),
      );
      if (version != null) return version;
    }
    // `dart test` may run the CLI under a synthetic script path: the checkout
    // root is the working directory, and its pubspec is the same source.
    return await versionFromPubspec(File('pubspec.yaml')) ?? 'unknown';
  } on Object {
    // A version lookup must never take the CLI down: an unreadable pubspec
    // degrades to 'unknown' instead of an uncaught FileSystemException.
    return 'unknown';
  }
}

/// Matches a pubspec that belongs to this package.
final RegExp _pubspecNamePattern = RegExp(
  r'^name:\s*zuraffa_agent\s*$',
  multiLine: true,
);

/// Matches the `version:` line of a pubspec.
final RegExp _pubspecVersionPattern = RegExp(
  r'^version:\s*(\S+)\s*$',
  multiLine: true,
);

/// The `version:` [pubspec] declares, or null when it is missing or belongs
/// to another package (a stray pubspec in the working directory).
Future<String?> versionFromPubspec(File pubspec) async {
  if (!await pubspec.exists()) return null;
  final contents = await pubspec.readAsString();
  if (!_pubspecNamePattern.hasMatch(contents)) return null;
  return _pubspecVersionPattern.firstMatch(contents)?.group(1);
}
