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
# Exit codes: 0 pass, 1 a step failed, 2 usage, 3 inconclusive (off-platform
# only), 4 a step was killed by the idle watchdog.
set -eu
exec dart run zuraffa_ci:local_ci "$@"
