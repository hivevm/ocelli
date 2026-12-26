#!/usr/bin/env bash
#
# Self-test of .github/scripts/check-dependabot.sh.
#
# Each case writes a .github/dependabot.yml, runs the check on it, and asserts the exit code and,
# where it fails, that the message names the file. The baseline is this repository's own form: the
# github-actions entry beside a devcontainers entry, with comments around them. Every other case
# drops or bends the one entry the check looks for.
#
# Verifies: SEC-actions-pinned-to-sha
# Inputs: .github/scripts/check-dependabot.sh .agents/lib/
#
# Usage:
#     .github/scripts/test-check-dependabot.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/selftest.sh"

CONFIG=.github/dependabot.yml

# expect <exit code> <name> [<file text>] — run the check on a tree whose config holds the text;
# without one, the tree has no config.
expect() {
  local want="$1" name="$2" dir out rc
  dir="$(mktemp -d "$work/case.XXXXXX")"
  mkdir -p "$dir/.github"
  (($# < 3)) || printf '%s' "$3" > "$dir/$CONFIG"
  out="$(bash "$ROOT/.github/scripts/check-dependabot.sh" --root "$dir" 2>&1)"; rc=$?
  [[ "$rc" -eq "$want" && ( "$want" -eq 0 || "$out" == *"$CONFIG"* ) ]]
  check "$name (expected exit $want, exit $rc: $out)" test $? -eq 0
}

expect 0 "the github-actions entry beside another passes" '# Keeps the actions current.
version: 2
updates:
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
expect 0 "quoted values, the entry second, pass" 'version: 2
updates:
- package-ecosystem: "devcontainers"
  directory: "/"
- directory: "/"
  package-ecosystem: "github-actions"
'
expect 1 "a tree without the file fails"
expect 1 "no github-actions entry fails" 'version: 2
updates:
  - package-ecosystem: devcontainers
    directory: /
'
expect 1 "the entry commented out fails" 'version: 2
updates:
  # - package-ecosystem: github-actions
  #   directory: /
  - package-ecosystem: devcontainers
    directory: /
'
expect 1 "the entry for another directory fails" 'version: 2
updates:
  - package-ecosystem: github-actions
    directory: /src
'
expect 1 "the ecosystem and the root split across two entries fail" 'version: 2
updates:
  - package-ecosystem: github-actions
    directory: /src
  - package-ecosystem: devcontainers
    directory: /
'
expect 1 "the entry outside updates fails" 'version: 2
registries:
  - package-ecosystem: github-actions
    directory: /
updates:
  - package-ecosystem: devcontainers
    directory: /
'

summary "Dependabot check self-test"
