#!/usr/bin/env bash
#
# Self-test of scripts/host/github/check-action-refs.sh.
#
# The check runs the action references sensor with the decided form; what each form is, the sensor's
# own self-test holds. Here a workflow pinned by commit SHA passes, and one action on a major or a
# full version tag fails, so a check that no longer requires the SHA is seen.
#
# Verifies: SEC-actions-pinned-to-sha
# Inputs: scripts/host/github/check-action-refs.sh scripts/host/github/sensor-action-refs.sh scripts/lib/
#
# Usage:
#     scripts/host/github/test-check-action-refs.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/selftest.sh"

# expect <exit code> <name> <ref> — run the check on a fixture whose one workflow uses an action at
# the ref.
expect() {
  local want="$1" name="$2" dir="$work/$3" rc
  mkdir -p "$dir/.github/workflows"
  printf 'jobs:\n  a:\n    steps:\n      - uses: owner/action@%s\n' "$3" > "$dir/.github/workflows/checks.yml"
  bash "$ROOT/scripts/host/github/check-action-refs.sh" --root "$dir" >/dev/null 2>&1; rc=$?
  check "$name (expected exit $want, exit $rc)" test "$rc" -eq "$want"
}

expect 0 "an action pinned to a commit SHA passes" 0123456789abcdef0123456789abcdef01234567
expect 1 "an action on a major tag fails" v7
expect 1 "an action on a full version tag fails" v7.0.1

summary "Action references check self-test"
