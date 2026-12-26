#!/usr/bin/env bash
#
# Self-test of .github/scripts/check-bun-audit.sh.
#
# Each case writes the audit workflow as this repository has it, breaks one thing, runs the check,
# and asserts the exit code and, where it fails, the file and the reason the message names. The
# baseline passes.
#
# Verifies: SEC-bun-lock-audited-weekly
# Inputs: .github/scripts/check-bun-audit.sh .agents/lib/
#
# Usage:
#     .github/scripts/test-check-bun-audit.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/selftest.sh"

WORKFLOW=.github/workflows/audit.yml

# tree <name> — a tree whose workflow holds what the check asks for, printed as its path.
tree() {
  local dir="$work/$1"
  mkdir -p "$dir/.github/workflows"
  cat > "$dir/$WORKFLOW" <<'YML'
name: Audit
# Weekly (SEC-bun-lock-audited-weekly).
on:
  schedule:
    - cron: "17 5 * * 1"
  workflow_dispatch:
jobs:
  bun-audit:
    runs-on: ubuntu-latest
    steps:
      - name: Audit bun.lock
        run: bun audit --audit-level=high
YML
  echo "$dir"
}

# edit <file> <sed script> — edit a fixture file in place, the same way on GNU and BSD sed.
edit() { sed "$2" "$1" > "$1.tmp" && mv "$1.tmp" "$1"; }

# expect <exit code> <name> <dir> [<text>] — run the check on the tree; a failure must name the
# text.
expect() {
  local want="$1" name="$2" dir="$3" text="${4:-}" out rc
  out="$(bash "$ROOT/.github/scripts/check-bun-audit.sh" --root "$dir" 2>&1)"; rc=$?
  [[ "$rc" -eq "$want" && ( -z "$text" || "$out" == *"$text"* ) ]]
  check "$name (expected exit $want with \"$text\", exit $rc: $out)" test $? -eq 0
}

d="$(tree baseline)"
expect 0 "the files as this repository has them pass" "$d"

d="$(tree no-workflow)"
rm "$d/$WORKFLOW"
expect 1 "a missing workflow fails" "$d" "$WORKFLOW: not found"

d="$(tree daily)"
edit "$d/$WORKFLOW" 's/"17 5 \* \* 1"/"17 5 * * *"/'
expect 1 "a daily schedule fails" "$d" "$WORKFLOW: has no weekly schedule"

d="$(tree no-schedule)"
edit "$d/$WORKFLOW" '/schedule:/d; /cron:/d'
expect 1 "no schedule fails" "$d" "$WORKFLOW: has no weekly schedule"

d="$(tree cron-commented)"
edit "$d/$WORKFLOW" 's/^    - cron:/    # - cron:/'
expect 1 "a commented-out cron fails" "$d" "$WORKFLOW: has no weekly schedule"

d="$(tree level-moderate)"
edit "$d/$WORKFLOW" 's/--audit-level=high/--audit-level=moderate/'
expect 1 "another audit level fails" "$d" "$WORKFLOW: runs no 'bun audit --audit-level=high'"

d="$(tree no-audit)"
edit "$d/$WORKFLOW" 's/run: bun audit --audit-level=high/run: bun install --frozen-lockfile/'
expect 1 "a workflow without the audit fails" "$d" "$WORKFLOW: runs no 'bun audit --audit-level=high'"

d="$(tree single-quoted)"
edit "$d/$WORKFLOW" "s/\"17 5 \\* \\* 1\"/'17 5 * * 1'/"
expect 0 "a cron in single quotes passes" "$d"

out="$(bash "$ROOT/.github/scripts/check-bun-audit.sh" --root "$work" --unknown 2>&1)"; rc=$?
check "an argument it does not read exits 2 (exit $rc: $out)" test "$rc" -eq 2

summary "bun audit check self-test"
