#!/usr/bin/env bash
#
# Check: .github/dependabot.yml keeps the actions current (SEC-actions-pinned-to-sha).
#
# The actions are pinned to a full commit SHA, and Dependabot's github-actions ecosystem moves
# the pins. `nuc sense action-refs` reads only the `uses:` references, so it passes where the
# entry is gone, and the pins would then freeze. The check fails where no entry of `updates:` has
# `package-ecosystem: github-actions` with `directory: /`, from which Dependabot reads
# .github/workflows/. An `open-pull-requests-limit: 0` turns the version updates off, and the
# pins would freeze too, so such an entry does not count. A `directories:` list is not read: an
# entry that uses one fails, and the check is to learn it then. Comments are ignored. It stands
# in the host's adapter since it reads the host's files (NUC-host-is-an-adapter §2).
#
# Usage:
#     .github/scripts/check-dependabot.sh [--root <dir>]
# Exit code 0 when an entry keeps the actions current, 1 otherwise, 2 on an argument it does not read or a root
# that is no directory.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/root.sh"

usage=".github/scripts/check-dependabot.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

CONFIG=".github/dependabot.yml"

# entry_keeps_actions <entry> — whether one entry of `updates:` is the github-actions ecosystem
# for the root directory, and does not turn its version updates off by an
# `open-pull-requests-limit` of 0. A value may stand in quotes.
entry_keeps_actions() {
  local q="[\"']?"
  grep -Eq "^[[:space:]-]*package-ecosystem:[[:space:]]*${q}github-actions${q}[[:space:]]*$" <<< "$1" \
    || return 1
  grep -Eq "^[[:space:]-]*directory:[[:space:]]*${q}/${q}[[:space:]]*$" <<< "$1" || return 1
  ! grep -Eq "^[[:space:]-]*open-pull-requests-limit:[[:space:]]*${q}0+${q}[[:space:]]*$" <<< "$1"
}

if [[ ! -f "$ROOT/$CONFIG" ]]; then
  echo "Dependabot check FAILED: $CONFIG: not found, so nothing moves the pinned actions" >&2
  exit 1
fi

# The entries of `updates:`: each starts at a list item at the indentation of the first one.
# Comment lines and trailing comments are dropped first.
missing=1
entry=""
indent=""
in_updates=0
while IFS= read -r line; do
  line="${line%%[[:space:]]#*}"
  [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
  if [[ "$line" =~ ^[^[:space:]-] ]]; then
    [[ -n "$entry" ]] && entry_keeps_actions "$entry" && missing=0
    entry=""
    [[ "$line" =~ ^updates:[[:space:]]*$ ]] && in_updates=1 || in_updates=0
    continue
  fi
  ((in_updates)) || continue
  if [[ "$line" =~ ^([[:space:]]*)-[[:space:]] ]] && [[ -z "$indent" || "${BASH_REMATCH[1]}" == "$indent" ]]; then
    indent="${BASH_REMATCH[1]}"
    [[ -n "$entry" ]] && entry_keeps_actions "$entry" && missing=0
    entry=""
  fi
  entry+="$line"$'\n'
done < "$ROOT/$CONFIG"
[[ -n "$entry" ]] && entry_keeps_actions "$entry" && missing=0

if ((missing)); then
  echo "Dependabot check FAILED: $CONFIG: no entry of updates: has package-ecosystem: github-actions with directory: / and its version updates on (no open-pull-requests-limit: 0), so nothing moves the pinned actions" >&2
  exit 1
fi
echo "Dependabot check passed: $CONFIG keeps the actions of .github/workflows/ current."
