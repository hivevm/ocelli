#!/usr/bin/env bash
#
# Self-test of the Dependabot settings sensor, .github/scripts/sensor-dependabot-settings.sh.
#
# The sensor reads GitHub through gh; here a stand-in named by GH answers instead, with what gh
# prints for each endpoint, kept in a fixture directory, and fails where an endpoint has no
# answer, as gh does on an error status. Each case writes those answers, runs the sensor, and
# asserts the exit code and a line the reviewer would read. Both settings on report nothing; every
# other case is one setting that differs. What the --jq expression makes of GitHub's JSON is not
# run here, since it needs gh; that is review.
#
# Verifies: NUC-checks-run-by-nuc
# Inputs: .github/scripts/sensor-dependabot-settings.sh .agents/lib/
#
# Usage:
#     .github/scripts/test-sensor-dependabot-settings.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../../.agents/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../.agents/lib/selftest.sh"
SENSOR="$ROOT/.github/scripts/sensor-dependabot-settings.sh"

# The stand-in for gh: 'repo view' prints the repository, 'api <path>' the fixture file of that
# path, and fails where there is none.
fake="$work/gh"
cat > "$fake" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  repo) [[ -f "$FIX/repo" ]] && cat "$FIX/repo" ;;
  api) f="$FIX/${2//\//_}"; [[ -f "$f" ]] && cat "$f" ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$fake"

ALERTS=repos/owner/name/vulnerability-alerts
UPDATES=repos/owner/name/automated-security-fixes

# repo <name> — a fixture whose answers have both settings on. Printed as its path; a case edits
# the answers under <path>/fix.
repo() {
  local dir="$work/$1"
  mkdir -p "$dir/fix"
  echo "owner/name" > "$dir/fix/repo"
  : > "$dir/fix/${ALERTS//\//_}"
  echo "true false" > "$dir/fix/${UPDATES//\//_}"
  echo "$dir"
}

# answer <dir> <path> [text] — the answer of one endpoint; without text the endpoint fails.
answer() {
  local f="$1/fix/${2//\//_}"
  if (($# > 2)); then printf '%s\n' "$3" > "$f"; else rm -f "$f"; fi
}

# expect <name> <dir> <rc> <needle> [absent] — run the sensor; it must exit <rc> and its output
# contain the needle, and not the second needle when one is given.
expect() {
  local name="$1" dir="$2" want="$3" needle="$4" absent="${5:-}" out rc
  out="$(GH="${GH_CMD:-$fake}" FIX="$dir/fix" bash "$SENSOR" --root "$dir" 2>&1)"; rc=$?
  ((rc == want)) && [[ "$out" == *"$needle"* ]] && [[ -z "$absent" || "$out" != *"$absent"* ]]
  check "$name (expected exit $want with \"$needle\", exit $rc: $out)" test $? -eq 0
}

d="$(repo on)"
expect "both settings on report nothing" "$d" 0 "nothing to report" "differs"

d="$(repo alerts-off)"
answer "$d" "$ALERTS"
expect "alerts off are reported" "$d" 0 "Dependabot alerts are off" "security updates"

d="$(repo updates-off)"
answer "$d" "$UPDATES" "false false"
expect "security updates off are reported" "$d" 0 "Dependabot security updates are off" "alerts are off"

d="$(repo updates-paused)"
answer "$d" "$UPDATES" "true true"
expect "paused security updates are reported" "$d" 0 "Dependabot security updates are paused"

d="$(repo updates-unreadable)"
answer "$d" "$UPDATES"
expect "unreadable security updates are reported" "$d" 0 "security updates could not be read"

d="$(repo both-off)"
answer "$d" "$ALERTS"
answer "$d" "$UPDATES" "false false"
expect "both off are two points" "$d" 0 "in 2 point(s)"
expect "both off name the alerts" "$d" 0 "Dependabot alerts are off"
expect "both off name the security updates" "$d" 0 "Dependabot security updates are off"

d="$(repo no-repo)"
answer "$d" repo
expect "a repository gh cannot resolve exits 2" "$d" 2 "gh cannot resolve the repository"

d="$(repo no-gh)"
GH_CMD="$work/missing-gh" expect "a missing gh exits 2" "$d" 2 "is not installed"

summary "Dependabot settings sensor self-test"
