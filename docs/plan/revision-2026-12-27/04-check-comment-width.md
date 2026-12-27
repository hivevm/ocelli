# Ticket: A check holds comment lines to 100 columns, or the habit goes

## What to build

Review asks for comment lines of at most 100 columns, and branches rework them: `6f6e04f` and
`fa505d1` on #52, the re-wrap in #68 (`98ffaf5` names it), and the review finding of #73
(`0073590`). No document states the width for comments; the rule `docs/prose-width` holds only
Markdown. On 2026-12-27, 287 comment lines in 97 tracked files are wider than 100 columns.

The human chooses one of two ends:

- a check: a rule of `nuc` for comment width, where the release the project takes up carries
  one, or a `[[check]]` of the project's own, with the lines over the width rewrapped or exempted
  first, so that `nuc gate` stays green;
- no width for comments: reviewers stop asking for it, and the hand-off of this ticket says so.

## Acceptance criteria

- [ ] Given the choice of the check, when a commit adds a comment line over 100 columns to a
  file the check reads, then `nuc gate` fails and names the file and the line.
- [ ] Given the choice of the check, when `nuc gate` runs on the tree of the change, then it
  passes.
- [ ] Given the choice of no width, when a reader reads `docs/CONVENTIONS.md`, then it says that
  comments have no width beyond the formatters'.

## Read first

- Touches: `nuc.toml`, the files with comment lines over 100 columns
- `docs/backlog/template-take-up-after-v0-15-0.md`: a newer `nuc` may carry the rule.
- `docs/adr/NUC-checks-are-bash.md`, for a check of the project's own.

## Blocked by

- None (can start immediately)

## Mode

with the human: whether comments get a width at all is the human's choice, and a check of the
project's own may wait for the take-up of a newer release of `nuc`.
