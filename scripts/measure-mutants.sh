#!/usr/bin/env bash
#
# Runs cargo-mutants over the git adapter's guards, the checks every write makes before it changes
# anything (crates/git/src/guard.rs), the checks of a remote's address and its credentials
# (crates/git/src/remote.rs), the confinement to a server root (crates/git/src/confine.rs), and
# the two reads the remote server's turns key and compare a repository by (common_dir and
# refs_digest in crates/git/src/refs.rs), which the remote server's tests decide too, so the web
# interface must be built first: each mutant changes one guard, and the suites of the git adapter
# and the server must fail on it. A mutant the suite lets through is a guard no test decides
# (ARCH-rust-typescript-gated-by-nuc). The surviving mutants are listed, and so are those whose
# suite ran into its time limit, which decides nothing. Both lists are appended to the job summary
# when GITHUB_STEP_SUMMARY is set.
#
# Usage:
#     scripts/measure-mutants.sh [--root <dir>]
# Environment, optional: OCELLI_MUTANTS_JOBS, the mutants built and tested at once (2);
# OCELLI_MUTANTS_SHARD, the part of the mutants to run as <n>/<parts> from 0/<parts> on (all), every
# <parts>-th one from the <n>-th on, so that each part gets its share of every function.
# Exit code 0 when every mutant is caught, 1 when one survives or runs into its time limit, or the
# run cannot be made.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/root.sh"
usage="scripts/measure-mutants.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

# A measurement takes minutes, and nuc gate runs every script a workflow runs, so it
# skips itself unless OCELLI_MEASURE_ALL=1, which .github/workflows/measure.yml sets.
if [[ "${OCELLI_MEASURE_ALL:-}" != 1 ]]; then
  echo "Mutants of the git adapter's guards: skipped — measured weekly by the Measure workflow; OCELLI_MEASURE_ALL=1 measures here."
  exit 0
fi
VERSION="27.1.0"
jobs="${OCELLI_MUTANTS_JOBS:-2}"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

if ! grep -qx "cargo-mutants $VERSION" <<< "$(cargo mutants --version 2>/dev/null)"; then
  cargo install cargo-mutants --locked --version "$VERSION" || {
    echo "Mutants: cargo-mutants $VERSION cannot be installed." >&2
    exit 1
  }
fi

# Mutants no test can decide, each for its reason: which words a failed transfer's refusal takes,
# not whether it is refused; the server timeouts and the local user name, which hold for a whole
# process, so that only a test in a process of its own could decide them; code under cfg(windows),
# which the Linux job does not compile, submodule_paths_are_utf8 and the condition in submodules
# that calls it; and changes that leave a function as it was,
# a bit or-ed into zeros, a port that never reaches the check because the address does not parse,
# and a comment or a marker line whose first field is never a host. The other reads of refs.rs,
# beside the turns' two, are no guard: their tests decide what they read, not what they let in.
exclude=(
  --exclude-re 'Transfer.*::refusal'
  --exclude-re 'set_server_timeouts|local_user'
  --exclude-re 'guard\.rs:.* (in submodule_paths_are_utf8|submodule_paths_are_utf8 ->|delete ! in submodules$)'
  --exclude-re 'replace \| with \^ in decode_base64'
  --exclude-re 'match guard port\.chars\(\)\.all.* in helper_may_answer_for'
  --exclude-re 'remote\.rs:[0-9]+:61: replace && with \|\| in vouched_elsewhere'
  --exclude-re 'refs\.rs:.* (replace|in) (load_[a-z_]+|default_remote|short|remote_names|split_remote_branch|merged|head_of|main_repo|dir_name|same_dir|submodule_state|find_parent|operation_of|stopped|conflicts_of)\b'
)
shard=()
[[ -z "${OCELLI_MUTANTS_SHARD:-}" ]] || shard=(--shard "$OCELLI_MUTANTS_SHARD" --sharding round-robin)

cargo mutants --package ocelli-git --file crates/git/src/guard.rs --file crates/git/src/remote.rs \
  --file crates/git/src/confine.rs --file crates/git/src/refs.rs \
  --test-package ocelli-git --test-package ocelli-server \
  "${exclude[@]}" "${shard[@]}" --jobs "$jobs" --output "$out"
status=$?
# listed <title> <file> — the mutants of one of cargo-mutants' lists, where it holds any.
listed() {
  [[ -s "$2" ]] || return 0
  echo "$1:"
  cat "$2"
  [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] || return 0
  # shellcheck disable=SC2016 # Markdown, no expansion
  printf '### %s\n```\n%s\n```\n' "$1" "$(cat "$2")" >> "$GITHUB_STEP_SUMMARY"
}
listed "Mutants the suite lets through" "$out/mutants.out/missed.txt"
listed "Mutants whose suite ran into its time limit" "$out/mutants.out/timeout.txt"
if ((status != 0)); then
  echo "Mutants: the suite lets a guard change go unnoticed or does not end on one, or the run failed (exit $status)." >&2
  exit 1
fi
echo "Mutants: every guard change fails the suite."
