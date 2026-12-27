# Ticket: State the rules of the Dependabot check once, and point at them elsewhere

## What to build

The design revision of 2026-12-27 found the rules of `.github/scripts/check-dependabot.sh` stated
in five places: the check's header and its failure message, the header of
`.github/dependabot.yml`, `SECURITY.md`, and the comment of its `[[check]]` in `nuc.toml`. Each rule
the branch of #52 added to the check had to be repeated in each place, and review found the places
it missed: `5868dc6`, `523c2a4`, `cb9c2d7`, and on #55 `4145e29` and `5c15fd0`. The branches took
2 to 7 rounds of review.

The check's header stays the one full statement of what it fails on. The header of
`.github/dependabot.yml` and `SECURITY.md` say what Dependabot keeps current and why, and name the
check for what it fails on, without restating its conditions.

## Acceptance criteria

- [ ] Given the tree after the change, when a reader greps for `open-pull-requests-limit` and
  `target-branch` outside `.github/scripts/` and `docs/adr/`, then neither appears as a condition
  of the check.
- [ ] Given `SECURITY.md` and the header of `.github/dependabot.yml`, when a reader looks for what
  the check fails on, then each names `.github/scripts/check-dependabot.sh` for it.
- [ ] Given the change, when `nuc gate` runs, then it passes, and the self-test of the check is
  unchanged.

## Read first

- Touches: `.github/dependabot.yml`, `SECURITY.md`, `nuc.toml`
- The convention *A rule changes everywhere it is stated* of `docs/CONVENTIONS.md`.
- The *Enforcement* of `docs/adr/SEC-bun-lock-audited-weekly.md`, which names the check.

## Blocked by

- None (can start immediately)

## Mode

unattended: the change moves comments and prose and no behaviour; `nuc gate` decides it. The
session stops after two rounds of review that still ask for a change, and leaves its state here.
