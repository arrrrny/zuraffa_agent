#!/usr/bin/env bash
# rewrite_generated_core_imports.sh — point committed generated `.zfa.dart`
# artifacts at the Layer-1 kernel import this package depends on.
#
# Why this exists: zuraffa_codegen's controller/state plugins emit the Layer-3
# `package:zuraffa/zuraffa.dart` import even though the emitted code only names
# Layer-1 symbols, and even when the target package depends on `zuraffa_core`
# alone (arrrrny/zuraffa_codegen#775). `zuraffa` cannot simply stay a dev
# dependency of this package: pub refuses a lib/ import of a dev dependency
# ("Packages used in lib/ must be declared in the dependencies section"), and
# adding it back as a real dependency would drag the presentation stack into
# every consumer (issue #278). So the generated artifact is post-processed to
# the kernel import, the same way scripts/attest_generated_receipts.sh
# post-processes the proof chain for its own upstream gap.
#
# Run this after every `zfa` generation, then re-attest the receipts:
#   ./scripts/rewrite_generated_core_imports.sh
#   ./scripts/attest_generated_receipts.sh
#
# Usage:
#   ./scripts/rewrite_generated_core_imports.sh           write
#   ./scripts/rewrite_generated_core_imports.sh --check   exit 1 on drift

set -euo pipefail

cd "$(dirname "$0")/.."

check=0
if [ "${1:-}" = "--check" ]; then
  check=1
fi

umbrella="import 'package:zuraffa/zuraffa.dart';"
kernel="import 'package:zuraffa_core/zuraffa_core.dart';"

# Capture the artifact list before the loop: inside a process substitution a
# `git ls-files` failure is invisible to `set -e`, and the script would exit 0
# having checked nothing. As an assignment, its exit status is the script's.
artifacts="$(git ls-files '*.zfa.dart' | sort)"

status=0
while IFS= read -r artifact; do
  [ -n "$artifact" ] || continue
  grep -qF "$umbrella" "$artifact" || continue
  if [ "$check" = 1 ]; then
    echo "drift: $artifact imports the Layer-3 umbrella"
    status=1
    continue
  fi
  # Rewrite only the exact directive line; the rest of the artifact is
  # untouched.
  tmp="$(mktemp)"
  sed "s|^${umbrella}\$|${kernel}|" "$artifact" > "$tmp"
  cat "$tmp" > "$artifact"
  rm -f "$tmp"
  echo "rewrote: $artifact"
done <<< "$artifacts"

if [ "$check" = 1 ]; then
  exit "$status"
fi
echo "generated core imports: in sync"
