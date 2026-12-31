#!/usr/bin/env bash
#
# Sensor: the Dependabot settings of the repository.
#
# CONTRIBUTING.md lists under 'Repository settings' two settings that no file of the repository
# holds: Dependabot alerts, which report a dependency with a known vulnerability, and Dependabot
# security updates, which raise a pull request that moves it to a fixed release. This sensor reads
# both through the GitHub CLI and reports each one that is off, paused, or that it cannot read
# (NUC-checks-run-by-nuc §5). The template's sensor, 'nuc sense repo-settings' since template
# release v0.19.0, reads the other settings of that list; this one is the project's own, so that
# a take-up of a template release leaves it in place.
#
# On instruction, as 'nuc sense repo-settings' is: it needs the network and a token that may read
# the settings, so neither nuc gate nor CI runs it. It reports and never fails. Its self-test,
# test-sensor-dependabot-settings.sh beside it, runs it on fixture answers: GH names the command
# that stands in for gh.
#
# Bash + coreutils, plus the GitHub CLI, authenticated through its web flow
# (NUC-main-only-via-pr §3). Usage:
#     .github/scripts/sensor-dependabot-settings.sh [--root <dir>]
# The repository is the one gh resolves from the root's git remote. Exit code 0 always, except
# 2 when the root does not exist, gh is missing, or gh cannot resolve the repository.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/root.sh"
usage=".github/scripts/sensor-dependabot-settings.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"
GH="${GH:-gh}"
NAME="Dependabot settings sensor"

command -v "$GH" >/dev/null 2>&1 \
  || { echo "$NAME: the GitHub CLI ($GH) is not installed." >&2; exit 2; }
repo="$(cd "$ROOT" && "$GH" repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null)"
[[ -n "$repo" ]] \
  || { echo "$NAME: gh cannot resolve the repository of $ROOT — authenticate with 'gh auth login', or add the remote." >&2; exit 2; }

findings=()

# Dependabot alerts: GitHub answers 204 where they are on, and 404 where they are off or the token
# may not read them; gh exits 0 on the first only.
"$GH" api "repos/$repo/vulnerability-alerts" --silent >/dev/null 2>&1 \
  || findings+=("Dependabot alerts are off, or could not be read")

# Dependabot security updates: whether they are on, and whether GitHub paused them.
updates="$("$GH" api "repos/$repo/automated-security-fixes" --jq '"\(.enabled) \(.paused)"' 2>/dev/null)"
case "$updates" in
  "true false") ;;
  "true true") findings+=("Dependabot security updates are paused") ;;
  "false "*) findings+=("Dependabot security updates are off") ;;
  *) findings+=("Dependabot security updates could not be read") ;;
esac

if ((${#findings[@]} == 0)); then
  echo "$NAME: $repo has Dependabot alerts and security updates on — nothing to report."
  exit 0
fi
echo "$NAME: $repo differs from CONTRIBUTING.md → Repository settings in ${#findings[@]} point(s):"
printf '  - %s\n' "${findings[@]}"
exit 0
