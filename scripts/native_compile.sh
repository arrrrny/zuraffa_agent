#!/usr/bin/env bash
# native_compile.sh — compile the federated native plugin implementations
# against the real Flutter embedding.
#
# `flutter test` never builds native code: a Swift or Kotlin compile error in
# packages/zuraffa_agent_{android,ios,macos} ships silently without this gate.
# It generates a throwaway Flutter app that depends on the three plugins
# through the packages/ workspace members and builds it for the requested
# platform family. The workspace members are wired in by path because their
# v8 versions are unpublished; zuraffa_core still resolves from pub.dev
# through the platform interface's own constraint.
#
#   scripts/native_compile.sh android   # Kotlin plugin, Android APK
#   scripts/native_compile.sh apple     # Swift plugins, iOS simulator + macOS
#
# Requires the platform toolchains: Android SDK + JDK for `android`,
# Xcode + CocoaPods for `apple` (macOS only).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-}"
case "$TARGET" in
  android) PLATFORMS=android ;;
  apple) PLATFORMS=ios,macos ;;
  *)
    echo "usage: $0 android|apple" >&2
    exit 2
    ;;
esac

WORK="$(mktemp -d "${TMPDIR:-/tmp}/zuraffa-native-XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

flutter create --no-pub --platforms="$PLATFORMS" --org dev.zuraffa \
  --project-name native_harness "$WORK/harness"
cd "$WORK/harness"

python3 - "$ROOT" <<'PY'
import sys

root = sys.argv[1]
path = 'pubspec.yaml'
text = open(path).read()
anchor = 'dependencies:\n  flutter:\n    sdk: flutter\n'
if anchor not in text:
    raise SystemExit(f'unexpected generated pubspec: no {anchor!r} block')
plugins = ('zuraffa_agent_android', 'zuraffa_agent_ios', 'zuraffa_agent_macos')
text = text.replace(anchor, anchor + ''.join(f'  {p}: any\n' for p in plugins))
text += '\ndependency_overrides:\n' + ''.join(
    f'  {p}:\n    path: {root}/packages/{p}\n'
    for p in plugins + ('zuraffa_agent_platform_interface',)
)
open(path, 'w').write(text)
PY

flutter pub get

case "$TARGET" in
  android)
    flutter build apk --debug
    ;;
  apple)
    flutter build ios --debug --simulator
    flutter build macos --debug
    ;;
esac
