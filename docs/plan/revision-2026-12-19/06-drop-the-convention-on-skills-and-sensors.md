# Ticket: Drop the convention on how a skill reads a sensor

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

The rule this revision proposes to drop
([NUC-design-is-revised §7](../../adr/NUC-design-is-revised.md)) is the entry "A skill points at the
runner's sensor line" of `docs/CONVENTIONS.md`.

It came with the take-up of NUC v0.13.3 (e12100b), on the day of this revision, so it had no time to
prevent anything. It speaks to whoever writes skills. Every skill here is the template's, and Ocelli
writes none, while the reviewer of every change reads the entry. No ADR, criterion, or script cites
it. The release carries it, so a later take-up must leave it out again.

## Acceptance criteria

- [ ] Given `docs/CONVENTIONS.md`, when it is searched for "sensor line", then nothing is found.
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: `docs/CONVENTIONS.md`
- docs/adr/NUC-design-is-revised.md, clause 7

## Blocked by

- None (can start immediately)

## Mode

with the human — a drop is the human's decision.
