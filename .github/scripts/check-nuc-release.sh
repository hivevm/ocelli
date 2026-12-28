#!/usr/bin/env bash
#
# Check: the Dev Container and CI install one release of nuc, and the git hooks come from it or from
# an older one.
#
# Three files name a release: .devcontainer/devcontainer-lock.json for the Dev Container,
# .github/nuc/VERSION for CI, and .githooks/nuc.blobs for the hooks
# (NUC-hooks-and-index-run-nuc §2, §4). Dependabot moves the first alone, and the local hooks and
# CI would then run different binaries.
# The check also fails where one of the three names no release X.Y.Z. It stands in the host's
# adapter since it reads the host's files (NUC-host-is-an-adapter §2).
#
# Usage:
#     .github/scripts/check-nuc-release.sh [--root <dir>]
# Exit code 0 when the releases agree, 1 otherwise, 2 on an argument it does not read or a root that
# is no directory.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/root.sh"

# The form of a release of nuc, and version_older, as NUC v0.14.5's library scripts/lib/pin.sh had
# them, which NUC v0.15.0 ships no longer.
NUC_VERSION_RE='^([0-9]+)\.([0-9]+)\.([0-9]+)$'

# version_older <a> <b> — whether the version a is older than b, both X.Y.Z, compared by number
# part by part, so that 0.10.0 is newer than 0.9.0.
version_older() {
  local -a x y
  local i
  [[ "$1" =~ $NUC_VERSION_RE ]] && x=("${BASH_REMATCH[@]:1}")
  [[ "$2" =~ $NUC_VERSION_RE ]] && y=("${BASH_REMATCH[@]:1}")
  for i in 0 1 2; do
    ((10#${x[i]} < 10#${y[i]})) && return 0
    ((10#${x[i]} > 10#${y[i]})) && return 1
  done
  return 1
}

usage=".github/scripts/check-nuc-release.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

LOCK=".devcontainer/devcontainer-lock.json"
CI=".github/nuc/VERSION"
HOOKS=".githooks/nuc.blobs"

# An entry of the lock holds no object of its own, so its first closing brace ends it.
container="$(tr -d '\n' 2> /dev/null < "$ROOT/$LOCK" \
  | sed -nE 's/.*"ghcr\.io\/hivevm\/features\/nuc(:[^"]*)?"[[:space:]]*:[[:space:]]*\{([^}]*)\}.*/\2/p' \
  | sed -nE 's/.*"version"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p')"
ci="$(tr -d '[:space:]' 2> /dev/null < "$ROOT/$CI")"
hooks="$(sed -nE 's/^release v([^[:space:]]+)[[:space:]]*$/\1/p' "$ROOT/$HOOKS" 2> /dev/null)"

errors=()
[[ "$container" =~ $NUC_VERSION_RE ]] || errors+=("$LOCK: names no release of nuc, X.Y.Z")
[[ "$ci" =~ $NUC_VERSION_RE ]] || errors+=("$CI: names no release of nuc, X.Y.Z")
[[ "$hooks" =~ $NUC_VERSION_RE ]] || errors+=("$HOOKS: names no release of nuc, X.Y.Z")
if ((${#errors[@]} == 0)); then
  if [[ "$container" != "$ci" ]]; then
    errors+=("$LOCK names nuc $container, and $CI names $ci — move $CI and the SHA256SUMS beside it to the release of the lock")
  elif version_older "$ci" "$hooks"; then
    errors+=("$HOOKS: the hooks come from nuc $hooks, newer than the $ci the Dev Container and CI install")
  fi
fi

if ((${#errors[@]})); then
  echo "nuc release check FAILED:" >&2
  printf '  - %s\n' "${errors[@]}" >&2
  exit 1
fi
echo "nuc release check passed: the Dev Container and CI on $ci, the hooks from $hooks."
