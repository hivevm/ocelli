#!/usr/bin/env bash
#
# Self-test of scripts/measure-memory.sh.
#
# A stand-in for the desktop application reports the commits of the repository it is given, as
# the application reports its loaded graph, holds 128 MB of its own and about 40 MB more with a
# repository than without (a 20 MB string, and the buffer bash read it through), starts a child
# process, and keeps running; the script measures it, with no repository and on a small
# generated one, without a display. What it holds alone is large enough that the pages it shares
# with the machine's other processes, whose share load moves, cannot set its two runs 10 percent
# apart, and a case holds it so. What the stand-in adds, its child included, holds a generous
# limit and misses a limit of 10 MB, below the 40 MB it adds, which fails the run. A stand-in
# that exits at once, one that never reports a loaded graph, and one whose two runs differ by
# far more than 10 percent each fail the run instead of giving a verdict. The verdict alone is
# tried at its boundaries: one kB less added than the limit, exactly the limit, which of the runs make the added memory, and a spread of exactly 10 percent in either pair.
#
# The script it tests reads /proc and is Linux-only by design (Q-3), so off Linux the self-test
# skips with a notice, and CI runs it on Linux.
#
# Usage:
#     scripts/test-measure-memory.sh
# Exit code 0 when every case passes or the host is not Linux, 1 otherwise.

set -uo pipefail

if [[ "$(uname -s)" != Linux ]]; then
  echo "Memory measurement self-test: $(uname -s) is not Linux, which the measurement needs — skipped (CI runs it on Linux)."
  exit 0
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/scripts/measure-memory.sh"
export OCELLI_MEASURE_ALL=1

work="$(mktemp -d)"
# The stand-in the bound below is read from, and its child, while they run.
probe=()
# The cases run side by side, each in a process group of its own, which the exit stops with every
# measurement and stand-in in it.
cases=()
trap 'kill "${probe[@]}" 2>/dev/null; for pid in "${cases[@]}"; do kill -- "-$pid" 2>/dev/null; done; rm -rf "$work"' EXIT
trap 'exit 1' INT TERM
# The stand-ins' child sleeps for a time this run alone uses, so that the check for one left
# running sees this run's and no other session's.
pause="301.${$}"

# The stand-ins' own "$1" and "$(...)" are theirs, not this script's. They take their 128 MB
# with printf -v, which takes about a sixth of the time that reading it through head and tr took.
# shellcheck disable=SC2016
{
  printf '#!/usr/bin/env bash\nprintf -v held "%%*s" 128000000 ""\n'
  printf 'if [[ -n "${1:-}" ]]; then\n  [[ -d "$1" ]] || exit 3\n'
  printf '  big=$(head -c 20000000 /dev/zero | tr "\\0" a)\n'
  printf '  echo "$(git -C "$1" rev-list --count --all) commits" >&2\nfi\nsleep %s &\nwait\n' "$pause"
} > "$work/runs"
printf '#!/usr/bin/env bash\nexit 0\n' > "$work/exits"
# The silent one holds the same 128 MB, so that its empty runs settle on a busy machine as the
# others' do, and never reports a loaded graph.
# shellcheck disable=SC2016
{
  printf '#!/usr/bin/env bash\nprintf -v held "%%*s" 128000000 ""\n'
  printf 'sleep %s &\nwait\n' "$pause"
} > "$work/silent"
# shellcheck disable=SC2016
{
  printf '#!/usr/bin/env bash\necho "1 commits" >&2\n'
  printf 'if [[ -e "%s/ran" ]]; then big=$(head -c 30000000 /dev/zero | tr "\\\\0" a); fi\n' "$work"
  printf 'touch "%s/ran"\nsleep %s &\nwait\n' "$work" "$pause"
} > "$work/grows"
# The light one holds nothing of its own, so that a run of it settles on the first samples that
# may count, and the samples its first run takes are the settle.
# shellcheck disable=SC2016
printf '#!/usr/bin/env bash\necho "1 commits" >&2\nsleep %s &\nwait\n' "$pause" > "$work/light"
# The measurement waits between samples through sleep, which bash does not build in. This one,
# first on PATH, writes down each wait it is asked for, with the run that asks, and waits a
# hundredth of a second; the stand-ins' own sleep passes through unchanged.
mkdir "$work/bin"
# shellcheck disable=SC2016
printf '#!/usr/bin/env bash\n[[ "$1" == %s ]] && exec -a sleep %s "$1"\necho "$PPID $1" >> %s\nexec %s 0.01\n' \
  "$pause" "$(type -P sleep)" "$work/waits" "$(type -P sleep)" > "$work/bin/sleep"
chmod +x "$work/runs" "$work/exits" "$work/silent" "$work/grows" "$work/light" "$work/bin/sleep"

export OCELLI_MEMORY_COMMITS=120 OCELLI_MEMORY_WRAPPER="" OCELLI_MEMORY_INTERVAL=0.1 OCELLI_MEMORY_SETTLE=3
# A time limit of the caller's would hold every case, and cut the defaults case's runs short: each
# case runs at the measurement's own limit unless it names one.
unset OCELLI_MEMORY_TIMEOUT

failed=0
passed=0

# expect <name> <exit> <needle> <variable=value>... — run the measurement and fail when its exit or
# output is not the one wanted. Its cases run side by side, so it reports through its own exit.
expect() {
  local name="$1" want_rc="$2" needle="$3"
  shift 3
  local out rc
  out="$(env "$@" bash "$SCRIPT" 2>&1)"; rc=$?
  [[ $rc -eq $want_rc && "$out" == *"$needle"* ]] && return 0
  {
    echo "FAIL: $name (expected exit $want_rc with \"$needle\", exit $rc)"
    while IFS= read -r l; do printf '    %s\n' "$l"; done <<< "$out"
  } >&2
  return 1
}

# The stand-in's PSS lies between its private dirty pages, which no other process can come to
# share, and its RSS. The rest, bash's and libc's pages, is divided among every process on the
# machine that maps them, a number load moves. Its two runs therefore stay less than 10 percent
# apart at any load when nine times the rest is less than the private part. What the bound leaves
# open is the private part itself: the kernel could reclaim or swap some of those 128 MB between
# two runs, which a machine with memory to spare does not do within the seconds they take.
"$work/runs" &
standin=$!
probe=("$standin")
child=""
for ((i = 0; i < 300; i++)); do
  for p in $(ps -o pid= --ppid "$standin"); do
    [[ "$(cat "/proc/$p/comm" 2>/dev/null)" == sleep ]] && child="$p"
  done
  [[ -n "$child" ]] && break
  sleep 0.1
done
[[ -n "$child" ]] && probe+=("$child")
read -r rss fixed < <(awk '/^Rss:/ { r += $2 } /^Private_Dirty:/ { d += $2 } END { print r + 0, d + 0 }' \
  "/proc/$standin/smaps_rollup" ${child:+"/proc/$child/smaps_rollup"} 2>/dev/null)
kill "${probe[@]}" 2>/dev/null
wait "$standin" 2>/dev/null
probe=()
if [[ -z "$child" ]]; then
  failed=$((failed + 1))
  echo "FAIL: the stand-in started no child process within 30 seconds, so its memory could not be read" >&2
elif (((rss - fixed) * 9 < fixed)); then
  passed=$((passed + 1))
else
  failed=$((failed + 1))
  echo "FAIL: the stand-in's memory that load can move, $((rss - fixed)) kB, is a ninth or more of the $fixed kB it holds alone" >&2
fi

# The cases that start a stand-in run side by side, each with its own work directory, so that the
# self-test takes as long as its slowest case. Job control gives each its own process group.
set -m
expect "a generated repository of 120 commits, all laid out, holds a generous limit" 0 \
  "| 120 | 120 |" OCELLI_DESKTOP="$work/runs" OCELLI_MEMORY_LIMIT_MB=1000 &
cases+=("$!")
expect "less than the stand-in adds is missed and fails the run" 1 \
  "| 10 MB | missed |" OCELLI_DESKTOP="$work/runs" OCELLI_MEMORY_LIMIT_MB=10 &
cases+=("$!")
expect "an application that exits fails the run" 1 "the application exited" \
  OCELLI_DESKTOP="$work/exits" &
cases+=("$!")
# The time limit holds the empty runs too, which settle within it first.
expect "an application that never reports a loaded graph fails the run" 1 \
  "never reported a loaded graph" OCELLI_DESKTOP="$work/silent" OCELLI_MEMORY_COMMITS=10 \
  OCELLI_MEMORY_TIMEOUT=5 &
cases+=("$!")
expect "two runs far apart give no verdict and fail the run" 1 "no verdict" \
  OCELLI_DESKTOP="$work/grows" OCELLI_MEMORY_LIMIT_MB=1000 &
cases+=("$!")
# Without OCELLI_MEMORY_INTERVAL and OCELLI_MEMORY_SETTLE, as the weekly workflow runs it, the
# measurement waits a second between samples and takes 10 before a sum may count as settled. The
# first run takes at least 10, not exactly 10: the light one's sum is so small that the pages it
# shares with the other cases' processes can move it past the settle, and a run then takes a
# sample or two more, as about a quarter of them did on a loaded machine.
defaults() {
  env -u OCELLI_MEMORY_INTERVAL -u OCELLI_MEMORY_SETTLE PATH="$work/bin:$PATH" \
    OCELLI_DESKTOP="$work/light" bash "$SCRIPT" >/dev/null 2>&1
  local first waits others
  first="$(awk 'NR == 1 { print $1 }' "$work/waits" 2>/dev/null)"
  waits="$(awk -v run="$first" '$1 == run' "$work/waits" 2>/dev/null | wc -l)"
  others="$(awk '$2 != "1"' "$work/waits" 2>/dev/null | wc -l)"
  [[ -n "$first" ]] && ((waits >= 10 && others == 0)) && return 0
  {
    echo "FAIL: without the variables the measurement waits 1 s between samples and settles on 10 (first run $waits samples, $others other waits):"
    sed 's/^/    /' "$work/waits" 2>/dev/null
  } >&2
  return 1
}
defaults &
cases+=("$!")
set +m
for pid in "${cases[@]}"; do
  if wait "$pid"; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
  fi
done
cases=()

# verdict <name> <empty> <empty> <loaded> <loaded> <exit> <verdict> — the verdict alone, in kB,
# at its boundaries, against a limit of 150 MB added (153600 kB).
verdict() {
  local out rc
  out="$(OCELLI_MEMORY_LIMIT_MB=150 bash "$SCRIPT" --verdict "$2" "$3" "$4" "$5")"; rc=$?
  if [[ $rc -eq $6 && "$out" == "$7"* ]]; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
    echo "FAIL: $1 (expected exit $6 with \"$7\", exit $rc: $out)" >&2
  fi
}
verdict "one kB less added than the limit holds Q-3" 400000 400100 553599 553500 0 "holds"
verdict "exactly the limit added misses Q-3 and fails the run" 400000 400100 553600 553500 1 "missed"
verdict "the smaller empty and the larger loaded run make the added memory" \
  400100 400000 553599 553500 0 "holds"
verdict "empty runs exactly 10 percent apart give no verdict" 1000 900 1050 1050 1 "no verdict"
verdict "loaded runs exactly 10 percent apart give no verdict" 1000 1000 2000 1800 1 "no verdict"
verdict "runs just under 10 percent apart give a verdict" 1000 901 1050 1050 0 "holds"

# Another session's stand-in, running beside this one, is none of this run's.
sleep 301 &
foreign=$!
if pgrep -f "^sleep ${pause}\$" >/dev/null; then
  failed=$((failed + 1))
  echo "FAIL: a stand-in's child process was left running" >&2
else
  passed=$((passed + 1))
fi
kill "$foreign" 2>/dev/null
wait "$foreign" 2>/dev/null

# Without OCELLI_MEASURE_ALL the measurement skips itself, as in nuc gate, and
# measures nothing.
out="$(env -u OCELLI_MEASURE_ALL OCELLI_MEASURE=/nonexistent bash "$SCRIPT" 2>&1)"; rc=$?
if ((rc == 0)) && [[ "$out" == "Desktop memory (Q-3): skipped"* ]]; then
  passed=$((passed + 1))
else
  failed=$((failed + 1)); echo "FAIL: without OCELLI_MEASURE_ALL the measurement skips itself (exit $rc)" >&2
fi

if ((failed)); then
  echo "Memory measurement self-test FAILED ($failed of $((passed + failed)) cases)." >&2
  exit 1
fi
echo "Memory measurement self-test passed ($passed cases)."
