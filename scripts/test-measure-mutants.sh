#!/usr/bin/env bash
#
# Self-test of scripts/measure-mutants.sh.
#
# A stand-in for cargo writes the lists cargo-mutants would and exits with its code, so the cases
# show the verdict and take no minutes: every mutant caught passes; one let through, one whose
# suite ran into its time limit, and a run that fails without a list fail, and a mutant is named in
# the output and in the job summary. A part of the mutants is asked for as OCELLI_MUTANTS_SHARD
# names it, and without it none is. Which mutants the real cargo-mutants makes is not tried here.
#
# Usage:
#     scripts/test-measure-mutants.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../.agents/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/selftest.sh"

mkdir "$work/bin"
cat > "$work/bin/cargo" <<'STUB'
#!/usr/bin/env bash
[[ "$*" == "mutants --version" ]] && { echo "cargo-mutants 27.1.0"; exit 0; }
echo "ASKED $*"
while (($#)); do [[ "$1" == --output ]] && out="$2"; shift; done
mkdir "$out/mutants.out"
printf '%s' "${STUB_MISSED:-}" > "$out/mutants.out/missed.txt"
printf '%s' "${STUB_TIMEOUT:-}" > "$out/mutants.out/timeout.txt"
exit "${STUB_EXIT:-0}"
STUB
chmod +x "$work/bin/cargo"

# measure <exit code> <name> [<variable>=<value>...] — run the script with the stand-in and the
# variables; sets out to what it printed and summed to the job summary.
measure() {
  local want="$1" name="$2" rc
  shift 2
  : > "$work/summary"
  out="$(env -u OCELLI_MUTANTS_SHARD PATH="$work/bin:$PATH" OCELLI_MEASURE_ALL=1 \
    GITHUB_STEP_SUMMARY="$work/summary" "$@" bash "$ROOT/scripts/measure-mutants.sh" 2>&1)"; rc=$?
  summed="$(cat "$work/summary")"
  check "$name exits $want" test "$rc" -eq "$want"
}
# shellcheck disable=SC2317,SC2329 # run by check
has() { [[ "$1" == *"$2"* ]]; }
# shellcheck disable=SC2317,SC2329 # run by check
lacks() { ! has "$@"; }

measure 0 "every mutant caught"
check "a run that names no part asks for every mutant" lacks "$out" "--shard"
check "a run with every mutant caught leaves the summary empty" test -z "$summed"

measure 1 "a mutant let through" STUB_EXIT=2 STUB_MISSED="a.rs:1:2: replace f with ()"
check "a mutant let through is named" \
  has "$out" "lets through:"$'\n'"a.rs:1:2: replace f with ()"
check "a mutant let through is named in the summary" has "$summed" "a.rs:1:2: replace f with ()"

measure 1 "a mutant in its time limit" STUB_EXIT=3 STUB_TIMEOUT="b.rs:3:4: delete ! in g"
check "a mutant in its time limit is named" has "$out" "time limit:"$'\n'"b.rs:3:4: delete ! in g"
check "a mutant in its time limit is named in the summary" has "$summed" "b.rs:3:4: delete ! in g"

measure 1 "a run that fails without a list" STUB_EXIT=4
check "a run that fails says with which code" has "$out" "(exit 4)"

measure 0 "a part of the mutants" OCELLI_MUTANTS_SHARD=1/4
check "a part is asked for, spread over the functions" has "$out" "--shard 1/4 --sharding round-robin"

measure 0 "a run without OCELLI_MEASURE_ALL" OCELLI_MEASURE_ALL=
check "a run without OCELLI_MEASURE_ALL skips itself" has "$out" "skipped"

summary "Mutants measurement self-test"
