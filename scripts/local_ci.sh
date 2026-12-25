#!/usr/bin/env sh
# local_ci.sh — run this repo's CI locally through the fleet engine.
#
# zuraffa_ci (arrrrny/zuraffa_ci, a dev_dependency) parses .github/workflows/*
# at run time and executes the same steps GitHub Actions would, so a local run
# cannot drift from CI. This adapter exists so every repo invokes it the same
# way; all arguments are forwarded unchanged.
#
#   ./scripts/local_ci.sh              # the pull_request gate
#   ./scripts/local_ci.sh --plan       # print the plan, run nothing
#   ./scripts/local_ci.sh --list       # workflows and job ids
#   ./scripts/local_ci.sh --job test   # one job
#   ./scripts/local_ci.sh --diff-only  # grade only the pushed range
#
# It sources the engine contract (scripts/zci_engine.sh) and pins this repo's
# zuraffa_ci version (ZURAFFA_CI_VERSION) before guarding, so the gate never
# runs a stranger engine; the guard activates the pin when the activated engine
# does not satisfy it (issue #397).
#
# Exit codes: 0 pass, 1 a step failed, 2 usage or the engine guard refusing to
# run, 3 inconclusive (off-platform only), 4 a step was killed by the idle
# watchdog.
set -eu

# This repo's engine pin (issue #397). The contract's generic default is
# ^1.0.0; the adapter pins the repo to the version pubspec.yaml allows.
ZURAFFA_CI_VERSION="${ZURAFFA_CI_VERSION:-^1.5.7}"
export ZURAFFA_CI_VERSION

. "$(dirname "$0")/zci_engine.sh"
zci_engine_guard || exit 2
exec dart run zuraffa_ci:local_ci "$@"
