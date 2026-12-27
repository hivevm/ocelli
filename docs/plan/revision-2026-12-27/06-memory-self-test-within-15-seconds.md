# Ticket: The memory measurement's self-test ends within 15 seconds

## What to build

`nuc gate` runs its checks side by side, and `scripts/test-measure-memory.sh` is among the slowest
of them: with the build cached, as before most pushes, the self-test took 61 to 63 s against the
build's 51 s on 2026-12-27, and 71 s beside an uncached build of 86 s. No commit in scope changed
what the measurement samples or when it settles. The self-test runs stand-ins of the desktop
application through `scripts/measure-memory.sh`, which samples once a second and needs
`OCELLI_MEMORY_SETTLE` samples, 10 by default, before a sum counts as settled.

The self-test takes its time from a shorter settle and a shorter sampling interval that the
measurement reads from its environment, so that it decides the same cases in a fraction of the
time. The weekly measurement keeps its defaults.

## Acceptance criteria

- [ ] Given the self-test, when `nuc gate` runs, then it takes under 15 s.
- [ ] Given the self-test, when it runs, then it passes the same cases it passes today, and none
  of them decides by the clock (*A self-test decides by what it sees, never by the clock* of
  `docs/CONVENTIONS.md`).
- [ ] Given `scripts/measure-memory.sh` without the new variables, when the weekly workflow runs
  it, then it samples once a second with a settle of 10, as today.

## Read first

- Touches: `scripts/measure-memory.sh`, `scripts/test-measure-memory.sh`
- `docs/adr/ARCH-rust-typescript-by-nuc-gate.md`, for where the measurements run.
- The *Measurement* block of `docs/ARCHITECTURE.md`.

## Blocked by

- None (can start immediately)

## Mode

unattended: the self-test and the times `nuc gate` prints decide it. The session stops when the
self-test cannot pass its cases under 15 s in three attempts, and leaves its state
here.
