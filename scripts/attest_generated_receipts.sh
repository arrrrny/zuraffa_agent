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

receipts_dir=".zfa/receipts"

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

# The receipt is named after the FULL artifact path ('/' -> '_'), so two
# artifacts sharing a basename in different directories cannot clobber each
# other's attestation.
receipt_of() {
  printf '%s/%s.json' "$receipts_dir" "${1//\//_}"
}

# Capture the artifact list before the loop: inside a process substitution a
# `git ls-files` failure is invisible to `set -e`, and the script would exit 0
# having verified nothing. As an assignment, its exit status is the script's.
artifacts="$(git ls-files '*.zfa.dart' | sort)"

if [ "$check" = 1 ]; then
  status=0
  while IFS= read -r artifact; do
    [ -n "$artifact" ] || continue
    digest="$(sha256_of "$artifact")"
    receipt="$(receipt_of "$artifact")"
    # Both fields must match exactly: the digest appearing anywhere in the
    # file proves nothing about which artifact the receipt attests.
    if [ ! -f "$receipt" ] \
      || ! grep -qF "\"artifact\": \"$artifact\"" "$receipt" \
      || ! grep -qF "\"sha256\": \"$digest\"" "$receipt"; then
      echo "DRIFT: $artifact does not match $receipt" >&2
      status=1
    fi
  done <<< "$artifacts"

  # Orphan receipts: a receipt attesting an artifact that is no longer a
  # committed generated artifact is stale attestation, not proof.
  while IFS= read -r receipt; do
    [ -n "$receipt" ] || continue
    artifact="$(sed -n 's/.*"artifact": "\([^"]*\)".*/\1/p' "$receipt")"
    if [ -z "$artifact" ] || ! printf '%s\n' "$artifacts" | grep -qxF "$artifact"; then
      echo "ORPHAN: $receipt attests '${artifact:-<no artifact field>}', which is not a generated artifact" >&2
      status=1
    fi
  done < <(find "$receipts_dir" -maxdepth 1 -name '*.json' | sort)

  exit "$status"
fi

mkdir -p "$receipts_dir"
while IFS= read -r artifact; do
  [ -n "$artifact" ] || continue
  digest="$(sha256_of "$artifact")"
  receipt="$(receipt_of "$artifact")"
  printf '{\n  "artifact": "%s",\n  "sha256": "%s"\n}\n' \
    "$artifact" "$digest" > "$receipt"
  echo "attested $artifact"
done <<< "$artifacts"
