# Ticket: Drop the TEMPLATE-SETUP.md branch of the accepted ADR text check

## What to build

`scripts/check-adr-text.sh` passes whole where the tree holds `TEMPLATE-SETUP.md`, the case of
the template's own repository, which corrects its `NUC-` ADRs in place. This repository is a
derived project. The setup deleted that file, and no commit since has restored it. The branch,
its comment, and its case in `scripts/test-check-adr-text.sh` prevented nothing since the last
revision. The design revision of 2026-12-27 proposes to drop them
([NUC-design-is-revised §7](../../adr/NUC-design-is-revised.md)).

## Acceptance criteria

- [ ] Given the change, when a reader reads `scripts/check-adr-text.sh`, then it names
  `TEMPLATE-SETUP.md` nowhere.
- [ ] Given the self-test, when it runs, then it passes, with the case of `TEMPLATE-SETUP.md`
  removed and its reason in the hand-off.
- [ ] Given the change, when `nuc gate` runs, then it passes.

## Read first

- Touches: `scripts/check-adr-text.sh`, `scripts/test-check-adr-text.sh`
- `docs/adr/NUC-decisions-are-proposed-then-accepted.md`, its point 6.

## Blocked by

- None (can start immediately)

## Mode

with the human: the human decides whether a rule that prevented nothing goes
([NUC-design-is-revised §7](../../adr/NUC-design-is-revised.md)).
