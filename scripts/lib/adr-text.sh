# shellcheck shell=bash disable=SC2034 # the variables are the sourcing script's
# What scripts/check-adr-text.sh reads of an ADR and of git: the functions it took from the library
# of NUC v0.14.5, which NUC v0.15.0 ships no longer.

# A header field is the list item '- **<Name>:** …' that docs/adr/template.md writes
# (NUC-adrs-are-named-by-category).
ADR_ITEM_RE='^- [*][*]'

# adr_field_line <file, or - for stdin> <name> — the first line of the header field, or nothing.
adr_field_line() { grep -m1 -E "$ADR_ITEM_RE$2:[*][*]" "$1"; }

# An ADR file: a category, a hyphen, and the rest of the name.
ADR_FILE_RE="[A-Za-z]+-[^/]*\\.md"

# adr_is_file <name> — true when it names an ADR file.
adr_is_file() { [[ "${1##*/}" =~ ^$ADR_FILE_RE$ ]]; }

# adr_key_of <file> — sets ADR_ID to the identifier of the ADR file, its name without '.md'.
# adr_id prints it.
adr_key_of() { ADR_ID="${1##*/}" ADR_ID="${ADR_ID%.md}"; }
adr_id() { adr_key_of "$1"; printf '%s\n' "$ADR_ID"; }

# main_merge_base <head> — the merge base of head with origin/main, else with main, in the
# repository of the current directory; prints nothing and returns 1 when neither exists. The
# remote's main comes first: it is what a pull request merges into, and a local main may lag.
main_merge_base() {
  local candidate base
  for candidate in origin/main main; do
    git rev-parse -q --verify "$candidate^{commit}" >/dev/null || continue
    base="$(git merge-base "$candidate" "$1" 2>/dev/null)" && { echo "$base"; return 0; }
  done
  return 1
}
