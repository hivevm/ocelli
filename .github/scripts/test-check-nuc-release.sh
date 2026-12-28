#!/usr/bin/env bash
#
# Self-test of .github/scripts/check-nuc-release.sh.
#
# Each case writes the three files that name a release of nuc, runs the check on them, and asserts
# the exit code and, where it fails, the files and releases the message names. The lock holds a
# Feature with a version of its own on either side of nuc's, so a check that reads another entry is
# seen. 0.10.0 beside 0.9.0 shows that releases compare by number.
#
# Verifies: NUC-hooks-and-index-run-nuc
# Inputs: .github/scripts/check-nuc-release.sh .agents/lib/
#
# Usage:
#     .github/scripts/test-check-nuc-release.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/selftest.sh"

LOCK=.devcontainer/devcontainer-lock.json
CI=.github/nuc/VERSION
HOOKS=.githooks/nuc.blobs

# holds <exit code> <output> <wanted exit code> <text...> — whether the run ended as wanted and its
# output holds each text.
holds() {
  local rc="$1" out="$2" want="$3" text
  shift 3
  [[ "$rc" -eq "$want" ]] || return 1
  for text in "$@"; do [[ "$out" == *"$text"* ]] || return 1; done
}

# expect <exit code> <name> <lock> <ci> <hooks> [<text>...] — run the check where the Dev Container,
# CI, and the hooks name these releases; '-' leaves a file without one.
expect() {
  local want="$1" name="$2" lock="$3" ci="$4" hooks="$5" dir out rc
  shift 5
  dir="$(mktemp -d "$work/case.XXXXXX")"
  mkdir -p "$dir/.devcontainer" "$dir/.github/nuc" "$dir/.githooks"
  {
    printf '{\n  "features": {\n    "ghcr.io/hivevm/features/first:1": {\n      "version": "7.7.7"\n    },\n'
    printf '    "ghcr.io/hivevm/features/nuc:0": {\n'
    [[ "$lock" == - ]] || printf '      "version": "%s",\n' "$lock"
    printf '      "resolved": "ghcr.io/hivevm/features/nuc@sha256:00"\n    },\n'
    printf '    "ghcr.io/hivevm/features/last:1": {\n      "version": "8.8.8"\n    }\n  }\n}\n'
  } > "$dir/$LOCK"
  if [[ "$ci" == - ]]; then : > "$dir/$CI"; else echo "$ci" > "$dir/$CI"; fi
  echo '# The pin of the git hooks.' > "$dir/$HOOKS"
  [[ "$hooks" == - ]] || echo "release v$hooks" >> "$dir/$HOOKS"
  echo 'rule hook/merge-docs' >> "$dir/$HOOKS"
  out="$(bash "$ROOT/.github/scripts/check-nuc-release.sh" --root "$dir" 2>&1)"; rc=$?
  holds "$rc" "$out" "$want" "$@"
  check "$name (expected exit $want, exit $rc: $out)" test $? -eq 0
}

expect 0 "one release everywhere passes" 0.10.0 0.10.0 0.10.0
expect 0 "hooks of an older release pass" 0.10.0 0.10.0 0.9.0
expect 1 "the Dev Container ahead of CI fails" 0.10.0 0.9.0 0.9.0 "$LOCK names nuc 0.10.0" "$CI names 0.9.0"
expect 1 "CI ahead of the Dev Container fails" 0.9.0 0.10.0 0.9.0 "$LOCK names nuc 0.9.0" "$CI names 0.10.0"
expect 1 "hooks of a newer release fail" 0.9.0 0.9.0 0.10.0 "$HOOKS: the hooks come from nuc 0.10.0"
expect 1 "a lock without a version of nuc fails" - 0.10.0 0.10.0 "$LOCK: names no release"
expect 1 "a CI pin without a release fails" 0.10.0 - 0.10.0 "$CI: names no release"
expect 1 "a pin of the hooks without a release fails" 0.10.0 0.10.0 - "$HOOKS: names no release"

out="$(bash "$ROOT/.github/scripts/check-nuc-release.sh" --root "$work" 2>&1)"; rc=$?
holds "$rc" "$out" 1 "$LOCK: names" "$CI: names" "$HOOKS: names"
check "a tree without the three files fails (exit $rc: $out)" test $? -eq 0

summary "nuc release check self-test"
