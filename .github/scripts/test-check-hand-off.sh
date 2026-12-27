#!/usr/bin/env bash
#
# Self-test of .github/scripts/check-hand-off.sh.
#
# Each case builds a throwaway git repository whose main holds one commit, the merge base, and
# whose branch work holds two commits on it, the second the one a review saw. It writes on work
# what a session or GitHub's buttons would, a hand-off commit as
# .agents/skills/review/after-review.md makes it among them, and runs the check with the
# environment the gate step of .github/workflows/checks.yml sets, asserting the exit code and,
# where it fails, the reason the message gives. The cases are those the Enforcement of
# DEV-hand-off-binds-pull-requests lists: a head that changes the tree, a missing trailer, a base
# that differs from its trailer, a tree of no commit of the branch and a commit after it the
# hand-off does not name, a merge above the hand-off, a binding hand-off, a pull request
# dependabot[bot] opened, and a run that names no pull request into main.
#
# Verifies: DEV-hand-off-binds-pull-requests NUC-checks-run-by-nuc
# Inputs: .github/scripts/check-hand-off.sh .agents/lib/
#
# Usage:
#     .github/scripts/test-check-hand-off.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/selftest.sh"
CHECK="$ROOT/.github/scripts/check-hand-off.sh"
# CI sets them for the pull request it checks; a fixture knows none of its commits.
unset HAND_OFF_INTO HAND_OFF_AUTHOR HAND_OFF_HEAD HAND_OFF_BASE

# g <dir> <git args...> — git in the fixture with a fixed identity and no hooks.
g() {
  fixture "$1"
  local dir="$1"
  shift
  git -C "${dir:?}" -c user.name=fixture -c user.email=fixture@example.invalid \
    -c core.hooksPath=/dev/null -c commit.gpgsign=false "$@"
}

# edit <dir> <file> <text> — commit a change of one file on the branch checked out.
edit() {
  printf '%s\n' "$3" >> "$1/$2"
  g "$1" add -A
  g "$1" commit -q -m "change $2: $3"
}

# repo <name> — a repository whose main holds the merge base and whose branch work, checked out,
# holds two commits on it, printed as its path.
repo() {
  local dir="$work/$1"
  mkdir -p "$dir"
  git -C "${dir:?}" init -q -b main
  edit "$dir" base.txt base
  g "$dir" switch -q -c work
  edit "$dir" a.txt one
  edit "$dir" b.txt two
  echo "$dir"
}

# hand_off <dir> <reviewed> [<message>] [<git commit args>...] — an empty commit at the head whose
# trailers name the tree of the reviewed commit and its merge base with main.
hand_off() {
  local dir="$1" reviewed="$2" message="${3:-docs(handoff): the change}"
  shift 3 2> /dev/null || shift $#
  g "$dir" commit -q --allow-empty --cleanup=whitespace -m "$message" \
    --trailer "Reviewed-tree: $(g "$dir" rev-parse "$reviewed^{tree}")" \
    --trailer "Reviewed-base: $(g "$dir" merge-base "$reviewed" main)" "$@"
}

# id <dir> <rev> — the full id of a commit; short <dir> <rev> — its short id.
id() { g "$1" rev-parse "$2"; }
short() { g "$1" rev-parse --short "$2"; }

# expect <exit code> <name> <reason> <dir> [<into> [<author> [<head> [<base>]]]] — run the check on
# the fixture as on a pull request into <into>, main by default, by <author>, from <head>, HEAD by
# default, onto the tip <base>, main by default; assert the exit code and that a failure names the
# reason.
expect() {
  local want="$1" name="$2" reason="$3" dir="$4" out rc
  local into="${5-main}" author="${6-someone}" head="${7-HEAD}" base="${8-main}"
  [[ -z "$head" ]] || head="$(id "$dir" "$head")"
  [[ -z "$base" ]] || base="$(id "$dir" "$base")"
  out="$(HAND_OFF_INTO="$into" HAND_OFF_AUTHOR="$author" HAND_OFF_HEAD="$head" \
    HAND_OFF_BASE="$base" bash "$CHECK" --root "$dir" 2>&1)"; rc=$?
  [[ "$rc" -eq "$want" && ( "$reason" == - || "$out" == *"$reason"* ) ]]
  check "$name (expected exit $want with '$reason', exit $rc: $out)" test $? -eq 0
}

# A binding hand-off passes, and so does one with exempt fixes it names.
dir="$(repo binds)"
hand_off "$dir" HEAD
expect 0 "a binding hand-off passes" "binds the pull request into main" "$dir"

dir="$(repo main-moved)"
hand_off "$dir" HEAD
g "$dir" switch -q main
edit "$dir" main.txt later
g "$dir" switch -q work
expect 0 "a main that moved on beside the branch passes, its merge base the same" "binds" "$dir"

dir="$(repo fix-named)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
hand_off "$dir" "$reviewed" "docs(handoff): the change

The fix $(short "$dir" HEAD) takes the reviewer's wording."
expect 0 "a fix after the review named by its short id passes" "reviewed at" "$dir"

dir="$(repo fix-named-full)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
hand_off "$dir" "$reviewed" "docs(handoff): the change

- Fix: $(id "$dir" HEAD), seen to fail first."
expect 0 "a fix after the review named by its full id passes" "binds" "$dir"

dir="$(repo earlier-hand-off)"
hand_off "$dir" HEAD
edit "$dir" b.txt fix
hand_off "$dir" HEAD~1 "docs(handoff): the change, fix $(short "$dir" HEAD)"
expect 0 "an earlier hand-off is the latest commit with the reviewed tree" "binds" "$dir"

dir="$(repo reverted)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
g "$dir" revert --no-edit HEAD > /dev/null
hand_off "$dir" "$reviewed"
expect 0 "a fix and its revert leave the reviewed tree at the head" "binds" "$dir"

# A head with a changed diff fails.
dir="$(repo changed)"
hand_off "$dir" HEAD
edit "$dir" b.txt after
expect 1 "a commit above the hand-off fails" "changes the tree of its parent" "$dir"

dir="$(repo not-empty)"
printf 'more\n' >> "$dir/b.txt"
g "$dir" add -A
hand_off "$dir" HEAD
expect 1 "a hand-off commit that changes the tree itself fails" "changes the tree" "$dir"

dir="$(repo rebased)"
hand_off "$dir" HEAD
g "$dir" switch -q main
edit "$dir" main.txt later
g "$dir" switch -q work
g "$dir" rebase -q --empty=drop --no-keep-empty main 2> /dev/null
expect 1 "an update with rebase that drops the hand-off fails" "changes the tree" "$dir"

dir="$(repo no-hand-off)"
expect 1 "a branch without a hand-off fails" "changes the tree" "$dir"

# A head that lacks one of the trailers fails.
dir="$(repo no-tree)"
g "$dir" commit -q --allow-empty -m "docs(handoff): the change" \
  --trailer "Reviewed-base: $(g "$dir" merge-base HEAD main)"
expect 1 "a hand-off without Reviewed-tree: fails" "lacks the trailer Reviewed-tree:" "$dir"

dir="$(repo no-base)"
g "$dir" commit -q --allow-empty -m "docs(handoff): the change" \
  --trailer "Reviewed-tree: $(g "$dir" rev-parse 'HEAD^{tree}')"
expect 1 "a hand-off without Reviewed-base: fails" "lacks the trailer Reviewed-base:" "$dir"

dir="$(repo empty-commit)"
g "$dir" commit -q --allow-empty -m "chore: an empty commit"
expect 1 "an empty commit without trailers fails" "lacks the trailer" "$dir"

dir="$(repo not-last)"
g "$dir" commit -q --allow-empty -m "docs(handoff): the change

Reviewed-tree: $(g "$dir" rev-parse 'HEAD^{tree}')
Reviewed-base: $(g "$dir" merge-base HEAD main)

Trailers above the last paragraph are text."
expect 1 "trailers that are not in the last paragraph fail" "lacks the trailer" "$dir"

dir="$(repo twice)"
hand_off "$dir" HEAD "docs(handoff): the change" --trailer "Reviewed-tree: $(id "$dir" main)"
expect 1 "a trailer given twice fails" "carries the trailer Reviewed-tree: 2 times" "$dir"

# A base that differs from its trailer fails.
dir="$(repo base-moved)"
old_base="$(id "$dir" main)"
g "$dir" switch -q main
edit "$dir" main.txt later
g "$dir" switch -q work
g "$dir" rebase -q main 2> /dev/null
g "$dir" commit -q --allow-empty -m "docs(handoff): the change" \
  --trailer "Reviewed-tree: $(g "$dir" rev-parse 'HEAD^{tree}')" \
  --trailer "Reviewed-base: $old_base"
expect 1 "a branch rebased onto a newer main under its old base fails" "the base changed" "$dir"

dir="$(repo short-base)"
g "$dir" commit -q --allow-empty -m "docs(handoff): the change" \
  --trailer "Reviewed-tree: $(g "$dir" rev-parse 'HEAD^{tree}')" \
  --trailer "Reviewed-base: $(short "$dir" main)"
expect 1 "a short id as Reviewed-base: fails" "names Reviewed-base:" "$dir"

dir="$(repo base-inside)"
hand_off "$dir" HEAD
expect 1 "a tip of main that moves the merge base fails" "the base changed" "$dir" \
  main someone HEAD "$(id "$dir" work~1)"

# A Reviewed-tree: that matches no commit of the branch fails, and so does one with a commit
# after it the hand-off does not name.
dir="$(repo base-tree)"
g "$dir" commit -q --allow-empty -m "docs(handoff): the change" \
  --trailer "Reviewed-tree: $(g "$dir" rev-parse 'main^{tree}')" \
  --trailer "Reviewed-base: $(g "$dir" merge-base HEAD main)"
expect 1 "the tree of the merge base, which the branch does not hold, fails" \
  "the tree of no commit between the merge base" "$dir"

dir="$(repo other-tree)"
g "$dir" commit -q --allow-empty -m "docs(handoff): the change" \
  --trailer "Reviewed-tree: $(printf 'other\n' | g "$dir" hash-object -t blob --stdin)" \
  --trailer "Reviewed-base: $(g "$dir" merge-base HEAD main)"
expect 1 "an id of no tree of the branch fails" "the tree of no commit" "$dir"

dir="$(repo fix-unnamed)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
hand_off "$dir" "$reviewed"
expect 1 "a fix after the review the hand-off does not name fails" \
  "$(short "$dir" HEAD~1) change b.txt: fix" "$dir"

dir="$(repo one-of-two)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
named="$(short "$dir" HEAD)"
edit "$dir" a.txt second
hand_off "$dir" "$reviewed" "docs(handoff): the change, fix $named"
expect 1 "the second of two fixes unnamed fails" "$(short "$dir" HEAD~1) change a.txt: second" "$dir"

dir="$(repo too-short)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
hand_off "$dir" "$reviewed" "docs(handoff): the change, fix $(id "$dir" HEAD | cut -c1-6)"
expect 1 "an id of six digits names nothing" "does not name these commits" "$dir"

dir="$(repo in-a-word)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
hand_off "$dir" "$reviewed" "docs(handoff): the change, fix x$(short "$dir" HEAD)"
expect 1 "an id inside a word names nothing" "does not name these commits" "$dir"

dir="$(repo rebased-fix)"
reviewed="$(id "$dir" HEAD)"
edit "$dir" b.txt fix
fix="$(short "$dir" HEAD)"
g "$dir" commit -q --amend --no-edit --date=2001-01-01T00:00:00
hand_off "$dir" "$reviewed" "docs(handoff): the change, fix $fix"
expect 1 "a fix rebased after its hand-off was written fails" "does not name these commits" "$dir"

# A merge commit above the hand-off fails.
dir="$(repo merged)"
hand_off "$dir" HEAD
g "$dir" switch -q main
edit "$dir" main.txt later
g "$dir" switch -q work
g "$dir" merge -q --no-ff --no-edit main
expect 1 "a merge of main above the hand-off fails" "is a merge commit" "$dir"

dir="$(repo merge-like-hand-off)"
hand_off "$dir" HEAD
merge="$(g "$dir" log -1 --format=%B HEAD | g "$dir" commit-tree 'HEAD^{tree}' -p HEAD -p main)"
g "$dir" reset -q --hard "$merge"
expect 1 "a merge that keeps the tree and the trailers fails" "is a merge commit" "$dir"

dir="$(repo orphan)"
g "$dir" switch -q --orphan lone
edit "$dir" lone.txt lone
expect 1 "a head without a parent fails" "has no parent" "$dir"

# A pull request that dependabot[bot] opened passes; one by another author does not.
dir="$(repo dependabot)"
expect 0 "a pull request dependabot[bot] opened passes" "dependabot[bot] opened" "$dir" \
  main "dependabot[bot]"
expect 1 "a pull request by an author named dependabot fails" "changes the tree" "$dir" \
  main dependabot

# A run that names no pull request into main passes.
dir="$(repo no-pull-request)"
expect 0 "a run without a pull request passes" "names no pull request" "$dir" "" "" "" ""
expect 0 "a pull request into a feat/ branch passes" "goes into feat/topic, not main" "$dir" \
  feat/topic
out="$(bash "$CHECK" --root "$dir" 2>&1)"; rc=$?
check "the check without its environment passes (exit $rc: $out)" \
  test "$rc" -eq 0 -a -n "$out"

# An input that names no commit, or an argument it does not read, exits 2.
dir="$(repo inputs)"
out="$(HAND_OFF_INTO=main HAND_OFF_HEAD="" HAND_OFF_BASE="$(id "$dir" main)" \
  bash "$CHECK" --root "$dir" 2>&1)"; rc=$?
check "a pull request into main without its head exits 2 (exit $rc: $out)" \
  test "$rc" -eq 2
out="$(HAND_OFF_INTO=main HAND_OFF_HEAD="$(id "$dir" HEAD)" HAND_OFF_BASE=0123456789abcdef \
  bash "$CHECK" --root "$dir" 2>&1)"; rc=$?
check "a base the clone lacks exits 2 (exit $rc: $out)" test "$rc" -eq 2
out="$(bash "$CHECK" --root "$dir" --unknown 2>&1)"; rc=$?
check "an argument it does not read exits 2 (exit $rc: $out)" test "$rc" -eq 2

summary "Hand-off check self-test"
