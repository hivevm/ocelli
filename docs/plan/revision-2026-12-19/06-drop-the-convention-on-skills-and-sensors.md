# Ticket: Drop the convention on how a skill reads a sensor

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

The rule this revision proposes to drop
([NUC-design-is-revised §7](../../adr/NUC-design-is-revised.md)) is the entry "A skill points at the
runner's sensor line" of `docs/CONVENTIONS.md`.

It came with a take-up and speaks to whoever writes skills. Every skill here is the template's, and
Ocelli writes none. So it prevented nothing since the last revision, while the reviewer of every
change reads it. No ADR, criterion, or script cites it.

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
