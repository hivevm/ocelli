#!/usr/bin/env bash
#
# Check: the head of a pull request into main is a hand-off commit that binds it
# (DEV-hand-off-binds-pull-requests, which extends NUC-main-only-via-pr §8). The review binding
# sensor, `nuc sense review-binding`, reports the same and fails nothing; this check fails.
#
# It reads the pull request from the environment, which the gate step of
# .github/workflows/checks.yml sets from the event:
#   HAND_OFF_INTO    the branch the pull request goes into, github.event.pull_request.base.ref;
#   HAND_OFF_AUTHOR  the login of its author, github.event.pull_request.user.login;
#   HAND_OFF_HEAD    its own head, github.event.pull_request.head.sha, not the merge GitHub checks
#                    out;
#   HAND_OFF_BASE    the tip of main the run reads, github.event.pull_request.base.sha, the base
#                    nuc gate --ci gets.
#
# It passes, with a line that says why, where HAND_OFF_INTO is empty or names a branch other than
# main: a push, the weekly run, a run started by hand, a run of nuc gate on a clone, and a pull
# request into a feat/ branch. It passes a pull request whose author is dependabot[bot].
#
# On any other pull request into main it fails where:
#   - the head is a merge commit, such as a merge of main above the hand-off, or has no parent;
#   - the head changes the tree of its parent, so it is no hand-off commit;
#   - the head's message lacks the trailer Reviewed-tree: or Reviewed-base:, or carries either
#     more than once. Git's own trailer parser reads them, from the message's last paragraph;
#   - Reviewed-base: is not the full id of the merge base of HAND_OFF_HEAD with HAND_OFF_BASE;
#   - Reviewed-tree: is not the full id of the tree of a commit between that merge base and the
#     head, the head included;
#   - a commit after the latest commit with that tree, the hand-off itself excluded, is not named
#     in the hand-off's message. The latest is the first of those commits in topological order,
#     newest first; "after" are the commits the head reaches and it does not. A commit counts as
#     named where the message holds a word of 7 to 64 lowercase hexadecimal digits that its full
#     id starts with, so the short ids `git log --oneline` prints count. A word is bounded by
#     characters that are no letter, digit, or underscore.
# Whether each named commit is a fix NUC-main-only-via-pr §8 exempts is the review's to hold, not
# this check's. It stands in the host's adapter, since it reads the host's event
# (NUC-host-is-an-adapter §2).
#
# Usage:
#     .github/scripts/check-hand-off.sh [--root <dir>]
# Exit code 0 when the head binds or the run names no pull request into main, or the author is
# dependabot[bot]; 1 when the head does not bind; 2 on an argument it does not read, a root that
# is no directory, or a pull request into main whose HAND_OFF_HEAD or HAND_OFF_BASE names no
# commit of the clone.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/root.sh"

usage=".github/scripts/check-hand-off.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

into="${HAND_OFF_INTO:-}"
author="${HAND_OFF_AUTHOR:-}"
head="${HAND_OFF_HEAD:-}"
base="${HAND_OFF_BASE:-}"

if [[ -z "$into" ]]; then
  echo "Hand-off check passed: the run names no pull request (HAND_OFF_INTO is empty), so no hand-off is read."
  exit 0
fi
if [[ "$into" != main ]]; then
  echo "Hand-off check passed: the pull request goes into $into, not main, so no hand-off is read."
  exit 0
fi
if [[ "$author" == "dependabot[bot]" ]]; then
  echo "Hand-off check passed: dependabot[bot] opened the pull request, which no session reviews."
  exit 0
fi

for input in HAND_OFF_HEAD HAND_OFF_BASE; do
  if ! git rev-parse -q --verify "${!input}^{commit}" > /dev/null 2>&1; then
    echo "check-hand-off.sh: $input '${!input}' names no commit of the clone at $ROOT" >&2
    exit 2
  fi
done
head="$(git rev-parse "$head^{commit}")"
base="$(git rev-parse "$base^{commit}")"
short="$(git rev-parse --short "$head")"

fail() {
  echo "Hand-off check FAILED: the head $short of the pull request into main $1." >&2
  echo "  A hand-off commit binds it (DEV-hand-off-binds-pull-requests), made as" >&2
  echo "  .agents/skills/review/after-review.md says, after a review of the whole branch." >&2
  exit 1
}

read -ra parents <<< "$(git rev-list --parents -n 1 "$head")"
((${#parents[@]} < 3)) || fail "is a merge commit, so no hand-off commit binds it; rebase the branch onto main instead of merging main into it"
((${#parents[@]} == 2)) || fail "has no parent, so it is no hand-off commit"
[[ "$(git rev-parse "$head^{tree}")" == "$(git rev-parse "$head^^{tree}")" ]] \
  || fail "changes the tree of its parent, so it is no hand-off commit with an empty diff"

# trailer <key> — the one value of the trailer in the head's message; fails on none or several.
trailer() {
  local -a values
  mapfile -t values < <(git log -1 --format="%(trailers:key=$1,valueonly,separator=%x0A)" "$head" \
    | sed '/^[[:space:]]*$/d')
  ((${#values[@]})) || fail "lacks the trailer $1:"
  ((${#values[@]} == 1)) || fail "carries the trailer $1: ${#values[@]} times"
  TRAILER="${values[0]//[[:space:]]/}"
}
trailer Reviewed-tree; reviewed_tree="$TRAILER"
trailer Reviewed-base; reviewed_base="$TRAILER"

merge_base="$(git merge-base "$head" "$base")" \
  || fail "shares no history with the tip of main $base"
[[ "$reviewed_base" == "$merge_base" ]] \
  || fail "names Reviewed-base: $reviewed_base, but its merge base with the tip of main $base is $merge_base; the base changed since the review, so the whole branch needs a review and a new hand-off"

# The latest commit of the branch with the reviewed tree: the first in topological order.
reviewed=""
while read -r commit tree; do
  [[ "$tree" == "$reviewed_tree" ]] && { reviewed="$commit"; break; }
done < <(git log --topo-order --format='%H %T' "$merge_base..$head")
[[ -n "$reviewed" ]] \
  || fail "names Reviewed-tree: $reviewed_tree, the tree of no commit between the merge base $merge_base and the head"

# The ids the message names: its words of 7 to 64 lowercase hexadecimal digits.
named=()
while read -r word; do
  [[ "$word" =~ ^[0-9a-f]{7,64}$ ]] && named+=("$word")
done < <(git log -1 --format=%B "$head" | grep -oE '[0-9A-Za-z_]+')

unnamed=()
while read -r commit; do
  [[ "$commit" == "$head" ]] && continue
  found=0
  for word in "${named[@]}"; do [[ "$commit" == "$word"* ]] && { found=1; break; }; done
  ((found)) || unnamed+=("$(git log -1 --format='%h %s' "$commit")")
done < <(git rev-list "$reviewed..$head")
if ((${#unnamed[@]})); then
  echo "Hand-off check FAILED: the head $short of the pull request into main names Reviewed-tree: of $(git rev-parse --short "$reviewed"), and its message does not name these commits after it by their ids:" >&2
  printf '  - %s\n' "${unnamed[@]}" >&2
  echo "  Name each as a fix NUC-main-only-via-pr §8 exempts, or review again and make a new hand-off commit." >&2
  exit 1
fi

echo "Hand-off check passed: the head $short is a hand-off commit that binds the pull request into main, reviewed at $(git rev-parse --short "$reviewed") on the merge base $(git rev-parse --short "$merge_base")."
