#!/usr/bin/env sh
# check_coverage.sh — the line-coverage gate, through zuraffa_ci.
#
# The engine (`zci coverage`) measures only this package's own `lib/`, closes
# the completeness hole with a throwaway bootstrap test importing every
# non-generated source, and names every uncovered line. A red suite is not a
# verdict (exit 3).
#
# The committed floor is `coverage-floor.txt`, and it only ever moves up:
# `test/coverage_floor_ratchet_test.dart` fails a lowered floor.
#
# Usage:
#   bash scripts/check_coverage.sh [--min <percent>] [--lcov <path>]
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

MIN="$(cat coverage-floor.txt)"
LCOV="coverage/lcov.info"
while [ $# -gt 0 ]; do
    case "$1" in
        --min|--lcov)
            [ $# -ge 2 ] || { echo "check_coverage: $1 needs a value" >&2; exit 2; }
            if [ "$1" = --min ]; then MIN="$2"; else LCOV="$2"; fi
            shift 2 ;;
        *) echo "check_coverage: unknown argument: $1" >&2; exit 2 ;;
    esac
done

exec dart run zuraffa_ci:zci coverage --min "$MIN" --lcov "$LCOV"
