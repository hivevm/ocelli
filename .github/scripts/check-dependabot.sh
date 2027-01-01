#!/usr/bin/env bash
#
# Check: .github/dependabot.yml keeps the actions current (SEC-actions-pinned-and-kept-current), and
# bun.lock (SEC-bun-lock-audited-weekly).
#
# The actions are pinned to a full commit SHA, and Dependabot's github-actions ecosystem moves
# the pins. `nuc sense action-refs` reads only the `uses:` references, so it passes where the
# entry is gone, and the pins would then freeze. The check fails where no entry of `updates:` has
# `package-ecosystem: github-actions` with `directory: /`, from which Dependabot reads
# .github/workflows/. Two kinds of such an entry do not count, since the pins of the main
# branch would freeze if one were the only entry:
#   - one with `open-pull-requests-limit: 0`, which turns its version updates off;
#   - one with a `target-branch`, which moves the pins of that branch instead of the main
#     branch. The check does not ask the host which branch is the main branch, so an entry
#     with any `target-branch` does not count.
# The same holds for `package-ecosystem: bun`, which moves bun.lock. GitHub offers no security
# updates for Bun, so its monthly version updates are what move the packages of bun.lock between
# the weekly audits of .github/workflows/audit.yml.
# A `directories:` list is not read: an entry that uses one fails, and the check is to learn it
# then. Comments are ignored. It stands in the host's adapter since it reads the host's files
# (NUC-host-is-an-adapter §2).
#
# Usage:
#     .github/scripts/check-dependabot.sh [--root <dir>]
# Exit code 0 when an entry keeps the actions current and one keeps bun.lock current, 1 otherwise,
# 2 on an argument it does not read or a root that is no directory.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../scripts/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../scripts/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/root.sh"

usage=".github/scripts/check-dependabot.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

CONFIG=".github/dependabot.yml"

# entry_keeps <ecosystem> <entry> — whether one entry of `updates:` is that ecosystem for the root
# directory and updates the main branch: no `open-pull-requests-limit` of 0 and no
# `target-branch`. A value may stand in quotes.
entry_keeps() {
  local q="[\"']?"
  grep -Eq "^[[:space:]-]*package-ecosystem:[[:space:]]*${q}$1${q}[[:space:]]*$" <<< "$2" \
    || return 1
  grep -Eq "^[[:space:]-]*directory:[[:space:]]*${q}/${q}[[:space:]]*$" <<< "$2" || return 1
  grep -Eq "^[[:space:]-]*open-pull-requests-limit:[[:space:]]*${q}0+${q}[[:space:]]*$" <<< "$2" \
    && return 1
  ! grep -Eq "^[[:space:]-]*target-branch:" <<< "$2"
}

if [[ ! -f "$ROOT/$CONFIG" ]]; then
  echo "Dependabot check FAILED: $CONFIG: not found, so nothing moves the pinned actions or bun.lock" >&2
  exit 1
fi

# The entries of `updates:`: each starts at a list item at the indentation of the first one.
# Comment lines and trailing comments are dropped first.
entries=()
entry=""
indent=""
in_updates=0
while IFS= read -r line; do
  line="${line%%[[:space:]]#*}"
  [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
  if [[ "$line" =~ ^[^[:space:]-] ]]; then
    [[ -n "$entry" ]] && entries+=("$entry")
    entry=""
    [[ "$line" =~ ^updates:[[:space:]]*$ ]] && in_updates=1 || in_updates=0
    continue
  fi
  ((in_updates)) || continue
  if [[ "$line" =~ ^([[:space:]]*)-[[:space:]] ]] && [[ -z "$indent" || "${BASH_REMATCH[1]}" == "$indent" ]]; then
    indent="${BASH_REMATCH[1]}"
    [[ -n "$entry" ]] && entries+=("$entry")
    entry=""
  fi
  entry+="$line"$'\n'
done < "$ROOT/$CONFIG"
[[ -n "$entry" ]] && entries+=("$entry")

# The ecosystems the check asks for, each with what nothing would move without it.
errors=()
for wanted in "github-actions:the pinned actions" "bun:bun.lock"; do
  ecosystem="${wanted%%:*}" moves="${wanted#*:}" kept=0
  for entry in "${entries[@]}"; do entry_keeps "$ecosystem" "$entry" && kept=1; done
  ((kept)) || errors+=("$CONFIG: no entry of updates: has package-ecosystem: $ecosystem with directory: / and its version updates on the main branch (no open-pull-requests-limit: 0, no target-branch), so nothing moves $moves")
done

if ((${#errors[@]})); then
  echo "Dependabot check FAILED:" >&2
  printf '  - %s\n' "${errors[@]}" >&2
  exit 1
fi
echo "Dependabot check passed: $CONFIG keeps the actions of .github/workflows/ and bun.lock current."
