#!/usr/bin/env bash
#
# Check: .github/dependabot.yml keeps the actions current (SEC-actions-pinned-to-sha), and
# bun.lock (SEC-bun-lock-audited-weekly), and gives the nuc Feature a pull request of its own.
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
# The check also fails where a group of an entry with `package-ecosystem: devcontainers` takes in
# the nuc Feature, ghcr.io/hivevm/features/nuc: the group has no `patterns` or one that matches
# it, and no `exclude-patterns` that matches it. A pattern's `*` stands for any run of characters,
# case ignored. A group's `update-types` and `applies-to` are not read. The nuc Feature's pull
# request fails .github/scripts/check-nuc-release.sh until .github/nuc/VERSION and
# .github/nuc/SHA256SUMS are moved by hand, so the group would hold up every other Feature.
# A `directories:` list is not read: an entry that uses one fails, and the check is to learn it
# then. Comments are ignored. It stands in the host's adapter since it reads the host's files
# (NUC-host-is-an-adapter §2).
#
# Usage:
#     .github/scripts/check-dependabot.sh [--root <dir>]
# Exit code 0 when an entry keeps the actions current, one keeps bun.lock current, and no
# devcontainers group takes in the nuc Feature, 1 otherwise, 2 on an argument it does not read or a
# root that is no directory.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/root.sh"

usage=".github/scripts/check-dependabot.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

CONFIG=".github/dependabot.yml"
NUC_FEATURE="ghcr.io/hivevm/features/nuc"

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

# pattern_matches <pattern> <name> — whether a Dependabot pattern matches the whole name, its `*`
# standing for any run of characters, case ignored. A value may stand in quotes.
pattern_matches() {
  local pattern="$1" re="^" i c rc
  pattern="${pattern#[\"\']}" pattern="${pattern%[\"\']}"
  # The pattern as an extended regular expression: `*` is `.*`, each other character but a letter
  # or a digit is escaped.
  for ((i = 0; i < ${#pattern}; i++)); do
    c="${pattern:i:1}"
    if [[ "$c" == "*" ]]; then re+=".*"; elif [[ "$c" == [[:alnum:]] ]]; then re+="$c"
    else re+="\\$c"; fi
  done
  re+="$"
  shopt -s nocasematch
  [[ "$2" =~ $re ]]; rc=$?
  shopt -u nocasematch
  return "$rc"
}

# groups_taking <entry> <name> — the groups of one entry that take in the dependency: one of their
# `patterns` matches it, or they have none, and none of their `exclude-patterns` matches it. A list
# may stand in brackets or as items below its key, and `groups:` may open the entry's list item.
groups_taking() {
  local line lead text groups=-1 keys=-1 group="" list="" has=0 match=0 exclude=0 value item
  local -a items
  while IFS= read -r line; do
    text="${line#"${line%%[![:space:]]*}"}"
    lead=$((${#line} - ${#text}))
    if ((groups < 0)); then
      # A key that opens its list item, `- groups:`, stands at the indentation past the dash.
      [[ "$text" =~ ^(-[[:space:]]+)?groups:[[:space:]]*$ ]] \
        && groups=$((lead + ${#BASH_REMATCH[1]}))
      continue
    fi
    ((lead > groups)) || break
    ((keys >= 0)) || keys=$lead
    if ((lead == keys)) && [[ "$text" != -* ]]; then
      [[ -n "$group" ]] && ((!exclude && (match || !has))) && echo "$group"
      group="${text%%:*}" group="${group#[\"\']}" group="${group%[\"\']}"
      list="" has=0 match=0 exclude=0
      continue
    fi
    items=()
    if [[ "$text" =~ ^(patterns|exclude-patterns):[[:space:]]*(.*)$ ]]; then
      list="${BASH_REMATCH[1]}" value="${BASH_REMATCH[2]}"
      [[ "$list" == patterns ]] && has=1
      value="${value#[}" value="${value%]}"
      [[ -n "$value" ]] && IFS=, read -ra items <<< "$value"
    elif [[ "$text" =~ ^-[[:space:]]*(.*)$ ]]; then
      items=("${BASH_REMATCH[1]}")
    else
      list=""
    fi
    for item in "${items[@]}"; do
      item="${item#"${item%%[![:space:]]*}"}" item="${item%"${item##*[![:space:]]}"}"
      pattern_matches "$item" "$2" || continue
      [[ "$list" == patterns ]] && match=1
      [[ "$list" == exclude-patterns ]] && exclude=1
    done
  done <<< "$1"
  [[ -n "$group" ]] && ((!exclude && (match || !has))) && echo "$group"
  return 0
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

# The groups of the devcontainers entries that would take in the nuc Feature.
for entry in "${entries[@]}"; do
  grep -Eq "^[[:space:]-]*package-ecosystem:[[:space:]]*[\"']?devcontainers[\"']?[[:space:]]*$" \
    <<< "$entry" || continue
  while IFS= read -r group; do
    [[ -n "$group" ]] || continue
    errors+=("$CONFIG: the group $group of the devcontainers entry takes in $NUC_FEATURE, whose pull request fails .github/scripts/check-nuc-release.sh until .github/nuc/VERSION and .github/nuc/SHA256SUMS are moved by hand, so it would hold up every other Feature of the group; name $NUC_FEATURE in the group's exclude-patterns")
  done < <(groups_taking "$entry" "$NUC_FEATURE")
done

if ((${#errors[@]})); then
  echo "Dependabot check FAILED:" >&2
  printf '  - %s\n' "${errors[@]}" >&2
  exit 1
fi
echo "Dependabot check passed: $CONFIG keeps the actions of .github/workflows/ and bun.lock current, and the nuc Feature out of the devcontainers groups."
