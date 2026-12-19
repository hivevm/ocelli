#!/usr/bin/env bash
#
# Check: the text of an accepted ADR stays as it was accepted
# (NUC-decisions-are-proposed-then-accepted §6).
#
# Outside a normalization, an accepted ADR is changed only by superseding it, and a human makes
# the one edit the rule permits: the flip of its Status line, to superseded. Its Date line moves
# with the flip. Its Deciders line is its text like any other. Every commit between a base and a
# head is read, a merge by what its resolution changed beyond the merge git would make itself
# (--remerge-diff), an octopus merge, which git does not remerge, against its first parent as any
# commit. One that deletes an ADR accepted or superseded before it, or changes a line of one other
# than those two lines of its header, fails the check, naming the commit,
# the ADR, and the line. Whether an ADR is held to this is read before each commit: a proposed one
# is still developed with the human and changes freely, until a commit accepts it. Since every
# commit is read, an edit a later commit undoes still fails until the history is rewritten.
#
# The two exceptions the rule names pass. A normalization rewrites the whole record, and the
# migration to category identifiers renames every ADR; both are normalizations, and
# each of their commits that changes such an ADR has a line 'ADR map:' alone in its body, above the
# map, as docs/adr/README.md (Normalization, References) says; a merge whose resolution itself deletes or
# rewrites such an ADR, as one resolving a normalization against a main that changed the record
# does, has it too. Any commit can have it, so each commit
# that passes by it is listed, for the human who reads the run. The normalize skill tells an agent
# to write the line. The template's skill asks for it in its sections 6 and 7 only, and a take-up
# replaces the skill, so the check also fails where step 5 of section 2, whose commit can move a
# criterion in an accepted ADR, does not name the line. The template repository, which
# still carries TEMPLATE-SETUP.md, corrects its own ADRs in place
# (NUC-decisions-are-proposed-then-accepted §6), so there the check passes whole. The 'NUC-' base is
# not read: a take-up replaces it, and the rule docs/base-blobs of check-docs.sh holds it.
#
# Pure bash + git (2.36 or later, for --remerge-diff). Usage:
#     scripts/check-adr-text.sh [--root <dir>] [base [head]]
# It reads the repository it lives in, as the checks do; --root names another, as its self-test
# does with each fixture. The head defaults to HEAD. Without a base, the merge base of head with
# origin/main (else main) is used: the commits of the branch not yet on main. On a push to main that
# range is empty, so the base is then read from ADR_TEXT_BASE, where checks.yml puts the previous
# tip, empty after a force push; scripts/check-all.sh hands this check no range. A base of zeros,
# which a push reports where there was no previous tip, counts as none.
# Exit code 0 when no commit changes an accepted ADR's text, 1 when one does or the skill does not
# name the line, 2 on a base or head
# that does not resolve.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=lib/git.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/git.sh"
# shellcheck source-path=SCRIPTDIR source=lib/adr.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/adr.sh"
# shellcheck source-path=SCRIPTDIR source=lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/root.sh"

usage="scripts/check-adr-text.sh [--root <dir>] [<base> [<head>]]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
# An empty list expanded so that bash 3.2 reads it under set -u, as in the scripts macOS runs.
set -- ${ARGS[@]+"${ARGS[@]}"}
rest_args "${BASH_SOURCE[0]}" "$usage" 2 "$@"

base="${1:-${ADR_TEXT_BASE:-}}"
head="${2:-HEAD}"

if [[ -f TEMPLATE-SETUP.md ]]; then
  echo "Accepted ADR text: the template repository corrects its own ADRs in place (NUC-decisions-are-proposed-then-accepted §6)."
  exit 0
fi

# step <section> <step> — the text of one numbered step of the skill's section, on one line.
step() {
  awk -v section="## $1." -v step="$2." '
    /^## / { within = index($0, section) == 1; on = 0 }
    within && /^[0-9]+\. / { on = $1 == step }
    on { $1 = $1; printf "%s ", $0 }
  ' "$skill"
}

skill=.agents/skills/normalize/SKILL.md
# shellcheck disable=SC2016 # Markdown, no expansion
if [[ -f "$skill" && "$(step 2 5)" != *'`ADR map:`'* ]]; then
  echo "Accepted ADR text: step 5 of section 2 of $skill does not name the line 'ADR map:', by" \
    "which this check knows a normalization's commit." >&2
  exit 1
fi

[[ "$base" =~ ^0+$ ]] && base=""
[[ -n "$base" ]] || base="$(main_merge_base "$head")"
if [[ -z "$base" ]]; then
  echo "Accepted ADR text: nothing to compare — no base given and no main to compare with."
  exit 0
fi
for ref in "$base" "$head"; do
  git rev-parse --verify -q "$ref^{commit}" >/dev/null \
    || { echo "Accepted ADR text: '$ref' does not resolve to a commit." >&2; exit 2; }
done

# bound <commit> <path> — whether the ADR at the path is accepted or superseded at the commit.
bound() {
  git cat-file -e "$1:$2" 2>/dev/null || return 1
  [[ "$(git show "$1:$2" | adr_field_line - Status)" =~ (accepted|superseded) ]]
}

# header_end <commit> <path> — the number of the ADR's first '## ' line at the commit; the lines
# above it are its header.
header_end() {
  git show "$1:$2" | awk '/^## / { print NR; found = 1; exit } END { if (!found) print NR + 1 }'
}

# remerged <commit> — whether the commit is a merge git remerges: one of two parents. Git makes
# no remerge of an octopus merge, so one is read against its first parent, as a commit is.
remerged() {
  git rev-parse -q --verify "$1^2" >/dev/null && ! git rev-parse -q --verify "$1^3" >/dev/null
}

# changed <before> <commit> <path> — the lines of the ADR the commit changes beyond those it may,
# as '<number of lines>\t<line number>: <the first of them>', or nothing. A line is the old
# version's where removed and the new one's where added; a line of the header may be its Date
# line or its Status line flipped to superseded.
changed() {
  local before="$1" c="$2" path="$3" diff
  if remerged "$c"; then
    diff="$(git show --remerge-diff --format= -p -U0 --no-color --no-renames "$c" -- "$path")"
  else
    diff="$(git diff -p -U0 --no-color --no-renames "$before" "$c" -- "$path")"
  fi
  awk -v old_end="$(header_end "$before" "$path")" -v new_end="$(header_end "$c" "$path")" '
    /^diff --git / { hunk = 0; next }
    /^@@ / {
      hunk = 1
      split($2, o, ","); split($3, n, ",")
      old = substr(o[1], 2) + 0; new = substr(n[1], 2) + 0
      # A hunk that removes no line, or adds none, names the line before it.
      if (o[2] == "0") old++
      if (n[2] == "0") new++
      next
    }
    !hunk { next }
    /^-/ {
      line = substr($0, 2)
      if (old < old_end && line ~ /^- \*\*(Date|Status):\*\*/) { old++; next }
      report(old, $0); old++; next
    }
    /^\+/ {
      line = substr($0, 2)
      if (new < new_end && line ~ /^- \*\*Date:\*\*/) { new++; next }
      if (new < new_end && line ~ /^- \*\*Status:\*\* .*superseded/) { new++; next }
      report(new, $0); new++; next
    }
    function report(at, text) { if (!count++) first = at ": " text }
    END { if (count) printf "%d\t%s\n", count, first }
  ' <<< "$diff"
}

# touched <before> <commit> — the ADR files the commit adds, changes, or deletes, as '<status>\0
# <path>\0' pairs. A merge git remerges is read, as changed() reads it, by what its resolution
# changed beyond the merge git would make itself: a file the merged branch deleted is the merge
# git makes, and only one the resolution deletes is the merge's own. An octopus merge is read
# against its first parent: every file it brings in counts as its own.
touched() {
  if remerged "$2"; then
    git -c core.quotePath=false show --remerge-diff --format= -z --no-renames --name-status \
      "$2" -- docs/adr/
  else
    git -c core.quotePath=false diff-tree -r -z --no-commit-id --no-renames --name-status \
      "$1" "$2" -- docs/adr/
  fi
}

findings=()
mapped=()
while IFS= read -r c; do
  short="$(git rev-parse --short "$c")"
  before="$(git rev-parse -q --verify "$c^1" 2>/dev/null)" || before=""
  [[ -n "$before" ]] || continue
  hits=()
  while IFS= read -r -d '' status && IFS= read -r -d '' path; do
    [[ "$path" =~ ^docs/adr/[^/]*$ ]] || continue
    adr_is_file "$path" || continue
    [[ "${path##*/}" == NUC-* ]] && continue
    bound "$before" "$path" || continue
    adr="$(adr_id "$path")"
    if [[ "$status" == D ]]; then
      hits+=("$short deletes $adr ($path), which is accepted")
      continue
    fi
    found="$(changed "$before" "$c" "$path")"
    [[ -n "$found" ]] || continue
    n="${found%%$'\t'*}"
    hits+=("$short changes $n line$( ((n == 1)) || echo s) of $adr ($path), which is accepted, the first at line ${found#*$'\t'}")
  done < <(touched "$before" "$c")
  ((${#hits[@]})) || continue
  if grep -qx 'ADR map:' <<< "$(git log -1 --format=%b "$c")"; then
    mapped+=("$short $(git log -1 --format=%s "$c")")
  else
    findings+=("${hits[@]}")
  fi
done < <(git rev-list --reverse "$base..$head")

if ((${#mapped[@]})); then
  echo "Accepted ADR text: these commits rewrite accepted ADRs as a normalization, by their line 'ADR map:':"
  printf '  - %s\n' "${mapped[@]}"
fi
if ((${#findings[@]})); then
  echo "Accepted ADR text: an accepted ADR is changed only by superseding it, outside a" \
    "normalization (NUC-decisions-are-proposed-then-accepted §6):" >&2
  printf '  - %s\n' "${findings[@]}" >&2
  exit 1
fi
echo "Accepted ADR text: no accepted ADR's text changed since $(git rev-parse --short "$base")."
exit 0
