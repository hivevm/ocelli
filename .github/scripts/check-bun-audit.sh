#!/usr/bin/env bash
#
# Check: bun.lock is audited weekly and kept current (SEC-bun-lock-audited-weekly).
#
# GitHub's dependency graph does not read bun.lock, so a weekly workflow audits it, and
# Dependabot's bun ecosystem moves it. The check fails on each of these:
#   1. .github/workflows/audit.yml is missing, or has no weekly schedule, a cron whose
#      day-of-week field names a day;
#   2. it runs no `bun audit --audit-level=high`;
#   3. nuc.toml does not name it under not_gates;
#   4. .github/dependabot.yml has no entry with `package-ecosystem: bun` and `directory: /`.
# Comment lines are ignored. It stands in the host's adapter since it reads the host's files
# (NUC-host-is-an-adapter §2).
#
# Usage:
#     .github/scripts/check-bun-audit.sh [--root <dir>]
# Exit code 0 when all four hold, 1 otherwise, 2 on an argument it does not read or a root that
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
DEPENDABOT=".github/dependabot.yml"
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

# The not_gates list of nuc.toml, from its key to the closing bracket.
not_gates="$(sed -n '/^not_gates[[:space:]]*=/,/\]/p' "$ROOT/nuc.toml" 2> /dev/null)"
grep -q "\"$WORKFLOW\"" <<< "$not_gates" \
  || errors+=("nuc.toml: not_gates does not name $WORKFLOW")

# The entries of the Dependabot config, each from its list item to the next.
bun_entry="$(uncommented "$DEPENDABOT" | awk '/^[[:space:]]*-[[:space:]]/ { n++ } { print n "\t" $0 }' \
  | awk -F'\t' -v q="$q" '
      $2 ~ "package-ecosystem:[[:space:]]*" q "bun" q "[[:space:]]*$" { eco[$1] = 1 }
      $2 ~ "directory:[[:space:]]*" q "/" q "[[:space:]]*$" { root[$1] = 1 }
      END { for (e in eco) if (root[e]) { print "found"; exit } }')"
[[ "$bun_entry" == found ]] \
  || errors+=("$DEPENDABOT: has no entry with package-ecosystem: bun and directory: /")

if ((${#errors[@]})); then
  echo "bun audit check FAILED:" >&2
  printf '  - %s\n' "${errors[@]}" >&2
  exit 1
fi
echo "bun audit check passed: $WORKFLOW audits bun.lock weekly, and Dependabot moves it."
