#!/usr/bin/env bash
#
# Measures Q-1 of docs/SPECIFICATION.md on the corpus below: for each repository, the edge
# crossings in Ocelli's layout, by ocelli-measure, against the count recorded for its fixed commit.
# Verifies: Q-1, GRAPH-main-line-leftmost-lane
#
# Each repository is fetched at a fixed commit as a single ref, history only and no file contents,
# so the measurement sees the same commits every week; the ref is checked out, as in a clone, so the
# layout measured carries its main line in the leftmost lane, as the front ends draw it. Q-1 holds
# when Ocelli's layout draws no more edge crossings than recorded; git's count over the same
# commits, which the straight-branch layout trades crossings against, is reported beside it and
# decides nothing. The script reports a table, and appends it to the job summary when
# GITHUB_STEP_SUMMARY is set. It fails when Q-1 is missed on any repository, or a repository cannot
# be fetched or measured.
#
# Usage:
#     scripts/measure-crossings.sh [--root <dir>] [CORPUS]
# CORPUS is a file of lines '<name> <url> <commit> <recorded crossings>' and defaults to the corpus
# below; a recorded count changes only with a decision about the layout. The binary
# is OCELLI_MEASURE, or built here with cargo when that is unset.
# Exit code 0 when every repository was measured and Q-1 holds on each, 1 otherwise.

set -uo pipefail

# A corpus file named relative is read from where the script was started.
here="$PWD"
# shellcheck source-path=SCRIPTDIR source=../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/root.sh"
usage="scripts/measure-crossings.sh [--root <dir>] [<corpus>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
set -- "${ARGS[@]}"
rest_args "${BASH_SOURCE[0]}" "$usage" 1 "$@"
[[ $# -eq 0 || "$1" == /* ]] || set -- "$here/$1"

# A measurement takes minutes, and nuc gate runs every script a workflow runs, so it
# skips itself unless OCELLI_MEASURE_ALL=1, which .github/workflows/measure.yml sets.
if [[ "${OCELLI_MEASURE_ALL:-}" != 1 ]]; then
  echo "Edge crossings (Q-1): skipped — measured weekly by the Measure workflow; OCELLI_MEASURE_ALL=1 measures here."
  exit 0
fi

DEFAULT_CORPUS="git https://github.com/git/git.git 8103b446517e0c44e67561b9d0ccce56efa60a71 45086
cargo https://github.com/rust-lang/cargo.git bb2126cffae48394a37db8728dc50a17bbfe54d4 1627
svelte https://github.com/sveltejs/svelte.git 7c2fcdae6a29fb3b36855dc8e86eb7ce4c56b93a 0
nuc https://github.com/hivevm/nuc.git 8322f679e7b9b61579aaf1a8d99774b6d8a79e51 0"

if [[ $# -gt 0 ]]; then
  corpus="$(cat "$1")" || exit 1
else
  corpus="$DEFAULT_CORPUS"
fi

measure="${OCELLI_MEASURE:-}"
if [[ -z "$measure" ]]; then
  cargo build --release --locked --quiet --manifest-path "$ROOT/Cargo.toml" -p ocelli-measure \
    || { echo "measure: cannot build ocelli-measure" >&2; exit 1; }
  measure="$ROOT/target/release/ocelli-measure"
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

table="| Repository | Commit | Commits | Ocelli crossings | Recorded | git crossings | Q-1 |
|---|---|---|---|---|---|---|"
failed=()
missed=()

while read -r name url commit recorded; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  repo="$work/$name.git"
  if ! git init --quiet --bare "$repo" \
    || ! git -C "$repo" fetch --quiet --no-tags --filter=tree:0 "$url" "$commit:refs/heads/measured" 2>"$work/$name.err" \
    || ! git -C "$repo" symbolic-ref HEAD refs/heads/measured 2>>"$work/$name.err"; then
    echo "measure: cannot fetch $name at $commit:" >&2
    sed 's/^/    /' "$work/$name.err" >&2
    failed+=("$name")
    continue
  fi
  if ! out="$("$measure" crossings "$repo" 2>&1)"; then
    echo "measure: cannot measure $name:" >&2
    printf '    %s\n' "$out" >&2
    failed+=("$name")
    continue
  fi
  commits="$(sed -n 's/^commits: //p' <<< "$out")"
  ocelli="$(sed -n 's/^ocelli crossings: //p' <<< "$out")"
  git_count="$(sed -n 's/^git crossings: //p' <<< "$out")"
  main_line="$(sed -n 's/^main line: //p' <<< "$out")"
  if ! [[ "${recorded:-}" =~ ^[0-9]+$ ]]; then
    echo "measure: the corpus records no crossing count for $name" >&2
    failed+=("$name")
    continue
  fi
  if ! [[ "$commits" =~ ^[0-9]+$ && "$ocelli" =~ ^[0-9]+$ && "$git_count" =~ ^[0-9]+$ ]]; then
    echo "measure: cannot read the counts of $name from:" >&2
    printf '    %s\n' "$out" >&2
    failed+=("$name")
    continue
  fi
  # A layout without the main line is one no front end shows (GRAPH-main-line-leftmost-lane):
  # no measurement at all.
  if [[ -z "$main_line" || "$main_line" == none ]]; then
    echo "measure: $name has no main line to lay out, so its layout is not the one the front ends show" >&2
    failed+=("$name")
    continue
  fi
  if ((ocelli <= recorded)); then
    verdict="holds"
  else
    verdict="missed"
    missed+=("$name")
  fi
  table+=$'\n'"| $name | ${commit:0:7} | $commits | $ocelli | $recorded | $git_count | $verdict |"
done <<< "$corpus"

echo "$table"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo "## Q-1: edge crossings, Ocelli against git log --graph"; echo; echo "$table"; } \
    >> "$GITHUB_STEP_SUMMARY"
fi

if ((${#failed[@]})); then
  echo "Measurement FAILED for: ${failed[*]}" >&2
  exit 1
fi
if ((${#missed[@]})); then
  echo "Q-1 MISSED on: ${missed[*]} (more edge crossings than recorded)" >&2
  exit 1
fi
echo "Measured every repository of the corpus; Q-1 holds on each."
