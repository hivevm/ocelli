#!/usr/bin/env bash
#
# Self-test of scripts/check-comment-citations.sh.
#
# Each case of the table below builds a throwaway git repository under a temporary directory with
# one file and the two blob lists, which pin .githooks/pre-push and AGENTS.md, added to the index,
# runs the check against it, and asserts the exit code and, for a failing case, the file and line
# the check names. A row reads
#     <pass or fail> | <path> | <the file's text, its lines joined by \n> | <file:line or ->
# The table writes a '#' and a number as '#{n}', which the case writes with a number, so that the
# check run on this repository reads no citation in this file. Beside the table: a file new and
# not ignored is read, an ignored one is not, a root that is no git repository and an argument the
# check does not read exit 2.
#
# Inputs: scripts/check-comment-citations.sh .agents/lib/bash.sh .agents/lib/root.sh
#
# Usage:
#     scripts/test-check-comment-citations.sh
# Exit code 0 when every case passes, 1 otherwise.

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=../.agents/lib/selftest.sh
source "$(dirname "${BASH_SOURCE[0]}")/../.agents/lib/selftest.sh"
CHECK="$ROOT/scripts/check-comment-citations.sh"
TABLE="$ROOT/scripts/test-check-comment-citations.sh"

read -r -d '' cases <<'TABLE'
fail | scripts/m.sh | # Measures Q-3 (feature spec #{11}) | scripts/m.sh:1
fail | crates/a/src/lib.rs | fn f() {}\n// see #{27} | crates/a/src/lib.rs:2
fail | crates/a/src/lib.rs | /// Answers the bug of #{5}.\nfn f() {} | crates/a/src/lib.rs:1
fail | crates/a/src/lib.rs | //! The crate of #{11}. | crates/a/src/lib.rs:1
fail | crates/a/src/lib.rs | /*\n * as #{4} found\n */\nfn f() {} | crates/a/src/lib.rs:2
fail | crates/a/src/lib.rs | /* as #{4} found */ | crates/a/src/lib.rs:1
fail | src-web/src/a.ts | export const a = 1;\n  // #{3} | src-web/src/a.ts:2
fail | src-web/tsconfig.json | {\n  // see #{3}\n  "strict": true\n} | src-web/tsconfig.json:2
fail | src-web/src/A.svelte | <!-- the layout of #{9} --> | src-web/src/A.svelte:1
fail | src-web/src/A.svelte | <script>\n  // see #{9}\n</script> | src-web/src/A.svelte:2
fail | src-web/src/A.svelte | <style>\n  /* the gap of #{9} */\n</style> | src-web/src/A.svelte:2
fail | src-web/src/A.svelte | <!--\n  the layout of #{9}\n--> | src-web/src/A.svelte:2
fail | .github/workflows/m.yml | jobs:\n  m:\n    # tried on two repositories (#{11}) | .github/workflows/m.yml:3
fail | nuc.toml | # see #{12}\nminimum = "0.15.0" | nuc.toml:1
fail | .devcontainer/Dockerfile | FROM debian\n# see #{12} | .devcontainer/Dockerfile:2
fail | .githooks/m | #!/bin/sh\n# see #{12} | .githooks/m:2
fail | scripts/m.sh | # see #{1}. | scripts/m.sh:1
fail | scripts/m.sh | # the pull request PR#{12} | scripts/m.sh:1
fail | scripts/m.sh | # as nuc#{78} decides | scripts/m.sh:1
fail | scripts/m.sh | # an open backlog issue, #{70} | scripts/m.sh:1
fail | src-web/src/a.css | /* the grey #{333} */ | src-web/src/a.css:1
fail | README.md | Prose.\n<!-- Clause 9, from #{40}. --> | README.md:2
pass | scripts/m.sh | # Measures Q-3 of docs/SPECIFICATION.md. | -
pass | crates/a/src/lib.rs | // as hivevm/nuc#{78} decides | -
pass | crates/a/src/lib.rs | #[test]\nfn t() {} | -
pass | crates/a/src/lib.rs | #![allow(dead_code)]\n#[cfg(test)]\nmod t {} | -
pass | crates/a/tests/h.rs | fn t() {\n    assert!(s.contains("#{123} was the issue"));\n} | -
pass | crates/a/src/lib.rs | let g = "src/**/*.rs";\nlet n = "#{3}";\nlet e = "*/"; | -
pass | src-web/src/a.css | /* the accent #1e1e2e, the shadow #00000070 */ | -
pass | src-web/src/a.ts | // the accent #1e1e2e, the text #000000 | -
pass | src-web/src/a.ts | export const c = '#1e1e2e'; | -
pass | scripts/m.sh | echo done # see #{12} | -
pass | scripts/m.sh | # see https://example.com/notes#{12} | -
pass | scripts/m.sh | # see CONTRIBUTING.md (#{7}-take-up) | -
pass | scripts/m.sh | # the entity &#{35}; | -
pass | scripts/m.sh | #!/bin/sh #{1}\ntrue | -
pass | docs/m.sh | # see #{11} | -
pass | README.md | See [the take-up](#{7}-take-up), as #{73} did. | -
pass | README.md | ```\n<!-- see #{40} -->\n``` | -
pass | LICENSE | Copyright #{1} | -
pass | .githooks/pre-push | #!/bin/sh\n# see #{12} | -
pass | AGENTS.md | Prose.\n<!-- Clause 9, from #{40}. --> | -
TABLE

# repo <name> — a fresh fixture repository under $work, printed as its path.
repo() {
  local dir="$work/$1"
  mkdir -p "$dir"
  git -C "$dir" init -q -b main
  echo "$dir"
}

# pins <dir> — the two blob lists of a fixture: .githooks/nuc.blobs pins the hook pre-push, and
# docs/adr/NUC.blobs pins AGENTS.md, each by a blob the check does not compare.
pins() {
  mkdir -p "$1/.githooks" "$1/docs/adr"
  printf 'release v0.15.0\n%s pre-push\nrule hook/push-checks\n' "$(printf '0%.0s' {1..40})" \
    > "$1/.githooks/nuc.blobs"
  printf '%s AGENTS.md\n' "$(printf '1%.0s' {1..40})" > "$1/docs/adr/NUC.blobs"
}

# run_check <dir> [args...] — the check against the fixture; sets out and rc.
run_check() {
  local dir="$1"
  shift
  out="$(bash "$CHECK" --root "$dir" "$@" 2>&1)"; rc=$?
}

# expect <name> <pass or fail> <file:line or -> — count one case by the last run.
expect() {
  local want=0
  [[ "$2" == pass ]] || want=1
  if [[ $rc -eq $want && ( "$3" == - || "$out" == *"  - $3: "* ) ]]; then
    passed=$((passed + 1))
    return
  fi
  failed=$((failed + 1))
  echo "FAIL: $1 (expected $2 with '$3', exit $rc)" >&2
  while IFS= read -r l; do printf '    %s\n' "$l"; done <<< "$out" >&2
}

row='^(pass|fail) \| [^|]+ \| .+ \| [^|]+$'
n=0
while IFS= read -r line; do
  table_row "$line" "$row" || continue
  n=$((n + 1))
  IFS='|' read -r verdict path text at <<< "$line"
  verdict="${verdict% }" path="${path# }" path="${path% }" text="${text# }" text="${text% }"
  at="${at# }"
  text="$(sed -E 's/#\{([0-9]+)\}/#\1/g' <<< "$text")"
  d="$(repo "case-$n")"
  fixture "$d"
  pins "$d"
  mkdir -p "$d/$(dirname "$path")"
  printf '%b\n' "$text" > "$d/$path"
  git -C "$d" add -A
  run_check "$d"
  expect "row $n: $verdict $path: $text" "$verdict" "$at"
done <<< "$cases"
check "the table holds its cases" test "$n" -ge 42

d="$(repo untracked)"
printf '# see #%s\n' 12 > "$d/new.sh"
run_check "$d"
expect "a new file git does not ignore" fail "new.sh:1"
printf 'ignored.sh\n' > "$d/.gitignore"
mv "$d/new.sh" "$d/ignored.sh"
run_check "$d"
expect "a file git ignores" pass -

mkdir -p "$work/plain"
run_check "$work/plain"
check "a root that is no git repository exits 2" test "$rc" -eq 2
run_check "$(repo args)" --strict
check "an argument the check does not read exits 2" test "$rc" -eq 2

summary "Comment citations self-test"
