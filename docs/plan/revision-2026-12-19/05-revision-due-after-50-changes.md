# Ticket: The design revision is due after 50 changes

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

`docs/ARCHITECTURE.md` sets the count at 20, and the template ships it as 50. At 20 the count came
due by changes that are no work on the product.

Evidence: of the 27 changes this revision counted, one changed the behaviour of the product,
4eb197f. The rest are take-ups of template releases, moved identifiers, lockfiles, and the checks.
The guards of ticket 07 were found by the weekly measurement, not by the count.

Raise the number to 50. The revision that closes a feature spec is not touched by it, and that is
the one that follows work on the product.

## Acceptance criteria

- [ ] Given the `Last design revision` line, when the sensor reads it, then it reports "of 50
      changes".
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: `docs/ARCHITECTURE.md`
- docs/adr/NUC-design-is-revised.md, clause 4

## Blocked by

- None (can start immediately)

## Mode

with the human — the number is the project's to set, and so the human's.
