# Ticket: A check fails where a comment cites a feature spec or a pull request by its number

## What to build

#73 found comments in `scripts/`, the workflows, `crates/measure`, and a self-test that cited
feature specs #11 and #27, which had closed. `0073590` answered the review of #73, which found
the citations `98793ce` had missed. A spec closes, so its number stops meaning anything to a
reader, while a goal or an ADR stays. No check would have caught it.

A check fails where a comment line of a tracked file outside `docs/` cites a feature spec, or an
issue or pull request of this repository by a bare `#<n>`. A citation of another repository, such
as `hivevm/nuc#78`, passes. The check is a `[[check]]` of `nuc.toml` with a self-test whose cases
are a table.

## Acceptance criteria

- [ ] Given a comment `# Measures Q-3 (feature spec #11)` in a script, when the check runs, then
  it exits 1 and names the file and the line.
- [ ] Given a comment `// see #27` in a Rust file, when the check runs, then it exits 1.
- [ ] Given a comment citing `hivevm/nuc#78`, a Rust attribute `#[test]`, or a colour `#1e1e2e`,
  when the check runs, then it passes.
- [ ] Given this tree, when `nuc gate` runs, then the check and its self-test pass.

## Read first

- Touches: a new script under `scripts/`, its self-test, `nuc.toml`
- `docs/adr/NUC-checks-run-by-nuc.md`; the convention *A comment says why, and cites the ADR where
  the shape follows a decision* of `docs/CONVENTIONS.md`.
- `scripts/check-devcontainer-toolchain.sh` and its self-test, the pattern of a small check.

## Blocked by

- None (can start immediately)

## Mode

with the human: whether a citation of an issue that stays open, such as a backlog issue, passes
is the human's choice before the check is written.
