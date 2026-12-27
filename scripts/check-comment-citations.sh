#!/usr/bin/env bash
#
# Check: no comment cites a feature spec, an issue, or a pull request of this repository by a bare
# '#<n>' (the rule is this header; docs/CONVENTIONS.md, "A comment says why", gives the reason). A
# spec closes, and so do an issue and a pull request, and then the number stops meaning anything to
# a reader, while a goal or an ADR stays. An issue still open, such as one of the backlog, fails
# too: it closes in its turn, and the check needs no host to tell which is open.
#
# It reads the comment lines of each file git lists outside docs/, tracked or new and not ignored.
# It skips a file a blob list pins, which this project may not edit, as the rule comments/width
# of nuc does: a hook .githooks/nuc.blobs names, and AGENTS.md, which docs/adr/NUC.blobs names.
# The comment lines it reads:
#   - '#' after the indentation in .sh, .bash, .yml, .yaml, .toml, Dockerfile, CODEOWNERS,
#     .gitignore, .gitattributes, .editorconfig, and the files of .githooks/, a shebang on line 1
#     excepted;
#   - '//' after the indentation, or a block from a line that starts with '/*' to its '*/', in .rs,
#     .ts, .tsx, .js, .jsx, .mjs, .cjs, .json, .jsonc, and .css;
#   - both of those, and a block from a line that starts with '<!--' to its '-->', in .svelte and
#     .html;
#   - such a '<!--' block in .md, outside fenced code. Markdown prose is no comment.
# A file whose name matches none of these, such as crates/git/tests/git2_unwraps.txt and
# crates/git/tests/developer-config/git/config, is not read. A line of a heredoc body or of a YAML
# block scalar that starts with '#' after its indentation is read as a comment, since the check
# parses no file. A comment after code on its line is not read, as the rule comments/width of nuc
# reads none: a '#' or a '//' in a string would read as one.
#
# A bare '#<n>' is a '#' and a number not starting with 0, with no letter, digit, '_', or '-' after
# it, alone or in brackets. These pass: a citation of another repository, 'owner/repo#<n>'; a '#'
# after a word with a slash, such as a link's fragment; a colour with a letter in it, such as
# '#1e1e2e', or one of digits that starts with 0; a Markdown anchor, '#<n>-<slug>'; an HTML entity,
# '&#<n>;'. A colour of digits alone that starts with 1 to 9 fails, as it is a bare '#<n>' to the
# check, and so does a repository named without its owner, 'repo#<n>', since a reader cannot tell
# which one it is.
#
# Usage:
#     scripts/check-comment-citations.sh [--root <dir>]   (the root defaults to the repository)
# Exit code 0 when no comment cites so, 1 when one does, 2 on an argument it does not read or a
# root that is no git repository.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../.agents/lib/bash.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/bash.sh"
# shellcheck source-path=SCRIPTDIR source=../.agents/lib/root.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/root.sh"
usage="scripts/check-comment-citations.sh [--root <dir>]"
enter_root "${BASH_SOURCE[0]}" "$usage" "$@"
rest_args "${BASH_SOURCE[0]}" "$usage" 0 "${ARGS[@]}"

git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
  || { echo "Comment citations: '$ROOT' is no git repository." >&2; exit 2; }

# The files the blob lists pin, which this project may not edit: a hook of .githooks/nuc.blobs, and
# a file of docs/adr/NUC.blobs, AGENTS.md at the root and each other one under docs/adr/. A line of
# a list that is no '<blob> <name>' pins nothing.
declare -A pinned=()
while read -r blob name _; do
  [[ "$blob" =~ ^[0-9a-f]{40}$ && -n "$name" ]] && pinned[".githooks/$name"]=1
done < <(cat .githooks/nuc.blobs 2>/dev/null)
while read -r blob name _; do
  [[ "$blob" =~ ^[0-9a-f]{40}$ && -n "$name" ]] || continue
  if [[ "$name" == AGENTS.md ]]; then pinned[AGENTS.md]=1; else pinned["docs/adr/$name"]=1; fi
done < <(cat docs/adr/NUC.blobs 2>/dev/null)

# The files of each kind of comment: hash, slash, markup (slash and '<!--'), markdown ('<!--').
hash=() slash=() markup=() markdown=()
while IFS= read -r -d '' f; do
  [[ "$f" == docs/* || -n "${pinned[$f]-}" || -L "$f" || ! -f "$f" ]] && continue
  case "$f" in
    *.sh | *.bash | *.yml | *.yaml | *.toml | Dockerfile | */Dockerfile | CODEOWNERS | */CODEOWNERS \
      | .gitignore | */.gitignore | .gitattributes | */.gitattributes | .editorconfig | .githooks/*)
      hash+=("$f") ;;
    *.rs | *.ts | *.tsx | *.js | *.jsx | *.mjs | *.cjs | *.json | *.jsonc | *.css) slash+=("$f") ;;
    *.svelte | *.html) markup+=("$f") ;;
    *.md) markdown+=("$f") ;;
  esac
done < <(git -c core.quotePath=false ls-files -z --cached --others --exclude-standard)

# cited <kind> <file>... — each comment line of the files that cites a bare '#<n>', as
# '<file>:<line>: <the line>'.
cited() {
  local kind="$1"
  shift
  (($#)) || return 0
  awk -v kind="$kind" '
    FNR == 1 { block = ""; fence = 0 }
    # bare(text) — whether the text holds a bare #<n>.
    function bare(text,    rest, at, before, after) {
      rest = text
      while (match(rest, /#[1-9][0-9]*/)) {
        before = substr(rest, 1, RSTART - 1)
        after = substr(rest, RSTART + RLENGTH, 1)
        rest = substr(rest, RSTART + RLENGTH)
        if (after ~ /[A-Za-z0-9_-]/) continue
        if (before ~ /&$/) continue
        match(before, /[^[:space:]([{<"'"'"'`,;]*$/)
        if (substr(before, RSTART) ~ /\//) continue
        return 1
      }
      return 0
    }
    function report() {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      printf "%s:%d: %s\n", FILENAME, FNR, line
    }
    {
      text = ""
      if (block != "") {
        text = $0
        if (index($0, block)) { text = substr($0, 1, index($0, block) - 1); block = "" }
      } else if (kind == "markdown" && $0 ~ /^[[:space:]]*(```|~~~)/) {
        fence = !fence
        next
      } else if (kind == "markdown" && fence) {
        next
      } else if (kind == "hash") {
        if ($0 ~ /^[[:space:]]*#/ && !(FNR == 1 && $0 ~ /^#!/)) text = $0
      } else if (kind != "markdown" && $0 ~ /^[[:space:]]*\/\//) {
        text = $0
      } else if (kind != "markdown" && $0 ~ /^[[:space:]]*\/\*/) {
        text = substr($0, index($0, "/*") + 2)
        if (index(text, "*/")) text = substr(text, 1, index(text, "*/") - 1)
        else block = "*/"
      } else if ((kind == "markup" || kind == "markdown") && $0 ~ /^[[:space:]]*<!--/) {
        text = substr($0, index($0, "<!--") + 4)
        if (index(text, "-->")) text = substr(text, 1, index(text, "-->") - 1)
        else block = "-->"
      }
      if (text != "" && bare(text)) report()
    }
  ' "$@"
}

findings="$(
  cited hash "${hash[@]}"
  cited slash "${slash[@]}"
  cited markup "${markup[@]}"
  cited markdown "${markdown[@]}"
)"

if [[ -n "$findings" ]]; then
  echo "Comment citations: a comment cites a feature spec, an issue, or a pull request of this" \
    "repository by a bare '#<n>', which means nothing once it closes; cite the goal or the ADR" \
    "instead, or another repository as 'owner/repo#<n>':" >&2
  while IFS= read -r l; do printf '  - %s\n' "$l"; done <<< "$findings" >&2
  exit 1
fi
echo "Comment citations: no comment outside docs/ cites a bare '#<n>'."
