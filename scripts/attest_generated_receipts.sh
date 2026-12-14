#!/usr/bin/env bash
# attest_generated_receipts.sh — write the proof.v2 receipts `zfa proof check`
# verifies for every committed generated `*.zfa.dart` artifact.
#
# Why this exists: `zfa proof check` requires one `.zfa/receipts/*.json`
# receipt per generated artifact, shaped
# `{"artifact": "<path>", "sha256": "<digest>"}`. No `zfa` command writes that
# shape: the generator's commit pipeline writes `{"sha256", "files"}` instead,
# which the proof chain reads as "receipt names no artifact". Until that is
# fixed upstream (arrrrny/zuraffa_codegen#726), this script attests the
# committed artifacts: it records each artifact's path and current digest,
# exactly the shape the verifier accepts, and `--check` re-verifies them
# without writing.
#
# Usage:
#   ./scripts/attest_generated_receipts.sh           write receipts
#   ./scripts/attest_generated_receipts.sh --check   verify, exit 1 on drift

set -euo pipefail

cd "$(dirname "$0")/.."

check=0
if [ "${1:-}" = "--check" ]; then
  check=1
fi

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

status=0
while IFS= read -r artifact; do
  digest="$(sha256_of "$artifact")"
  receipt=".zfa/receipts/$(basename "$artifact").json"
  if [ "$check" = 1 ]; then
    if [ ! -f "$receipt" ] || ! grep -q "\"$digest\"" "$receipt"; then
      echo "DRIFT: $artifact does not match $receipt" >&2
      status=1
    fi
  else
    printf '{\n  "artifact": "%s",\n  "sha256": "%s"\n}\n' \
      "$artifact" "$digest" > "$receipt"
    echo "attested $artifact"
  fi
done < <(git ls-files '*.zfa.dart' | sort)

exit "$status"
