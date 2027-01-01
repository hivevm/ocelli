#!/usr/bin/env bash
#
# Self-test of .github/scripts/check-dependabot.sh.
#
# Each case writes a .github/dependabot.yml, runs the check on it, and asserts the exit code and,
# where it fails, the reason the message gives after the file's name. The baseline is this
# repository's own form: the github-actions and bun entries beside a devcontainers entry, with
# comments around them. Each github-actions case carries a bun entry that passes, and each bun
# case a github-actions entry that passes, so that a case drops or bends one entry only.
#
# Verifies: SEC-actions-pinned-and-kept-current SEC-bun-lock-audited-weekly
# Inputs: .github/scripts/check-dependabot.sh scripts/lib/
#
# Usage:
#     .github/scripts/test-check-dependabot.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../scripts/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib/selftest.sh"

CONFIG=.github/dependabot.yml

NONE="no entry of updates: has package-ecosystem: github-actions"
NOBUN="no entry of updates: has package-ecosystem: bun"

# expect <exit code> <name> <reason> [<file text>] — run the check on a tree whose config holds
# the text, without one on a tree that has no config, and assert that a failure names the reason.
expect() {
  local want="$1" name="$2" reason="$3" dir out rc
  dir="$(mktemp -d "$work/case.XXXXXX")"
  mkdir -p "$dir/.github"
  (($# < 4)) || printf '%s' "$4" > "$dir/$CONFIG"
  out="$(bash "$ROOT/.github/scripts/check-dependabot.sh" --root "$dir" 2>&1)"; rc=$?
  [[ "$rc" -eq "$want" && ( "$want" -eq 0 || "$out" == *"$CONFIG: $reason"* ) ]]
  check "$name (expected exit $want, exit $rc: $out)" test $? -eq 0
}

expect 0 "the github-actions entry beside another passes" - '# Keeps the actions current.
version: 2
updates:
  - package-ecosystem: bun
    directory: /
  # The actions of .github/workflows/.
  - package-ecosystem: github-actions # moves the pins
    directory: /
    schedule:
      interval: monthly
  - package-ecosystem: devcontainers
    directory: /
    schedule:
      interval: monthly
'
expect 0 "quoted values, the entry second, pass" - 'version: 2
updates:
- package-ecosystem: bun
  directory: /
- package-ecosystem: "devcontainers"
  directory: "/"
- directory: "/"
  package-ecosystem: "github-actions"
'
expect 1 "a tree without the file fails" "not found"
expect 1 "no github-actions entry fails" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: devcontainers
    directory: /
'
expect 1 "the entry commented out fails" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  # - package-ecosystem: github-actions
  #   directory: /
  - package-ecosystem: devcontainers
    directory: /
'
expect 0 "a limit above 0 passes" - 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: github-actions
    directory: /
    open-pull-requests-limit: 10
'
expect 1 "the entry with its version updates turned off fails" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: github-actions
    directory: /
    open-pull-requests-limit: 0
  - package-ecosystem: devcontainers
    directory: /
'
expect 1 "the limit 0 in quotes fails" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: "github-actions"
    open-pull-requests-limit: "0"
    directory: "/"
'
expect 0 "an entry for another branch beside one for the default branch passes" - 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: github-actions
    directory: /
    target-branch: dev
  - package-ecosystem: github-actions
    directory: /
'
expect 1 "the entry for another branch fails" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: github-actions
    directory: /
    target-branch: dev
'
expect 1 "an entry for another branch does not make up for one turned off" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: github-actions
    directory: /
    open-pull-requests-limit: 0
  - package-ecosystem: github-actions
    directory: /
    target-branch: dev
'
expect 1 "the entry for another directory fails" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: github-actions
    directory: /src
'
expect 1 "the ecosystem and the root split across two entries fail" "$NONE" 'version: 2
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: github-actions
    directory: /src
  - package-ecosystem: devcontainers
    directory: /
'
expect 1 "the entry outside updates fails" "$NONE" 'version: 2
registries:
  - package-ecosystem: github-actions
    directory: /
updates:
  - package-ecosystem: bun
    directory: /
  - package-ecosystem: devcontainers
    directory: /
'

out="$(bash "$ROOT/.github/scripts/check-dependabot.sh" --root "$work" --unknown 2>&1)"; rc=$?
check "an argument it does not read exits 2 (exit $rc: $out)" test "$rc" -eq 2

expect 1 "no bun entry fails" "$NOBUN" 'version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
'
expect 1 "a bun entry for another directory fails" "$NOBUN" 'version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
  - package-ecosystem: bun
    directory: /src-web
'
expect 1 "a bun entry with its version updates turned off fails" "$NOBUN" 'version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
  - package-ecosystem: bun
    directory: /
    open-pull-requests-limit: 0
'
expect 1 "a bun entry for another branch fails" "$NOBUN" 'version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
  - package-ecosystem: bun
    directory: /
    target-branch: dev
'
expect 1 "both entries missing name both" "$NONE" 'version: 2
updates:
  - package-ecosystem: devcontainers
    directory: /
'
expect 1 "both entries missing name bun too" "$NOBUN" 'version: 2
updates:
  - package-ecosystem: devcontainers
    directory: /
'

summary "Dependabot check self-test"
