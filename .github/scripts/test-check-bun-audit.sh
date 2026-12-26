#!/usr/bin/env bash
#
# Self-test of .github/scripts/check-bun-audit.sh.
#
# Each case writes the three files the check reads, the audit workflow, nuc.toml, and the
# Dependabot config, as this repository has them, breaks one thing, runs the check, and asserts
# the exit code and, where it fails, the file and the reason the message names. The baseline
# passes.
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
DEPENDABOT=.github/dependabot.yml

# tree <name> — a tree whose three files hold what the check asks for, printed as its path.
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
  cat > "$dir/nuc.toml" <<'TOML'
minimum = "0.13.0"
not_gates = [
  ".github/workflows/audit.yml",
  ".github/workflows/measure.yml",
]
TOML
  cat > "$dir/$DEPENDABOT" <<'YML'
version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
  - package-ecosystem: bun
    directory: /
    schedule:
      interval: monthly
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

d="$(tree gate)"
edit "$d/nuc.toml" '/audit.yml/d'
expect 1 "a workflow missing from not_gates fails" "$d" "nuc.toml: not_gates does not name $WORKFLOW"

d="$(tree elsewhere-in-nuc)"
edit "$d/nuc.toml" '/audit.yml/d'
printf '# .github/workflows/audit.yml is named here only\n"x" = ".github/workflows/audit.yml"\n' >> "$d/nuc.toml"
expect 1 "the workflow named outside not_gates fails" "$d" "nuc.toml: not_gates does not name $WORKFLOW"

d="$(tree no-bun)"
edit "$d/$DEPENDABOT" 's/package-ecosystem: bun/package-ecosystem: npm/'
expect 1 "a Dependabot config without bun fails" "$d" "$DEPENDABOT: has no entry with package-ecosystem: bun"

d="$(tree bun-elsewhere)"
edit "$d/$DEPENDABOT" '/package-ecosystem: bun/{n;s|directory: /|directory: /src-web|;}'
expect 1 "a bun entry for another directory fails" "$d" "$DEPENDABOT: has no entry with package-ecosystem: bun"

d="$(tree quoted)"
edit "$d/$DEPENDABOT" 's/package-ecosystem: bun/package-ecosystem: "bun"/; s|directory: /$|directory: "/"|'
expect 0 "quoted values pass" "$d"

out="$(bash "$ROOT/.github/scripts/check-bun-audit.sh" --root "$work" --unknown 2>&1)"; rc=$?
check "an argument it does not read exits 2 (exit $rc: $out)" test "$rc" -eq 2

summary "bun audit check self-test"
