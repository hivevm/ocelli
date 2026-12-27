#!/usr/bin/env bash
#
# Check: bun.lock is audited weekly (SEC-bun-lock-audited-weekly).
#
# GitHub's dependency graph does not read bun.lock, so a weekly workflow audits it. The check
# fails on each of these:
#   1. .github/workflows/audit.yml is missing, or has no weekly schedule, a cron whose
#      day-of-week field names a day;
#   2. it runs no `bun audit --audit-level=high`.
# The rest of the decision is held elsewhere:
#   - check-dependabot.sh beside it checks the bun entry of .github/dependabot.yml, and its
#     header states what it fails on;
#   - the rule github/check-lists of nuc check fails where nuc.toml does not name the workflow
#     under not_gates.
# Comment lines are ignored. It stands in the host's adapter since it reads the host's files
# (NUC-host-is-an-adapter §2).
#
# Usage:
#     .github/scripts/check-bun-audit.sh [--root <dir>]
# Exit code 0 when both hold, 1 otherwise, 2 on an argument it does not read or a root that
# is no directory.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/root.sh"

usage=".github/scripts/check-bun-audit.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

WORKFLOW=".github/workflows/audit.yml"
q="[\"']?"
errors=()

# uncommented <file> — the file without its comment lines.
uncommented() { grep -v '^[[:space:]]*#' "$ROOT/$1" 2> /dev/null; }

if [[ ! -f "$ROOT/$WORKFLOW" ]]; then
  errors+=("$WORKFLOW: not found")
else
  workflow="$(uncommented "$WORKFLOW")"
  grep -Eq "^[[:space:]-]*cron:[[:space:]]*${q}[^[:space:]\"']+ [^[:space:]\"']+ [^[:space:]\"']+ [^[:space:]\"']+ [0-6]${q}[[:space:]]*$" <<< "$workflow" \
    || errors+=("$WORKFLOW: has no weekly schedule, a cron whose day-of-week names a day")
  grep -Eq "^[[:space:]]*run:[[:space:]]*bun audit --audit-level=high[[:space:]]*$" <<< "$workflow" \
    || errors+=("$WORKFLOW: runs no 'bun audit --audit-level=high'")
fi

if ((${#errors[@]})); then
  echo "bun audit check FAILED:" >&2
  printf '  - %s\n' "${errors[@]}" >&2
  exit 1
fi
echo "bun audit check passed: $WORKFLOW audits bun.lock weekly."
