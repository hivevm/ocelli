# Ticket: The next normalization names the jobs and scripts where they are

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

Accepted ADRs name jobs and scripts that moved with NUC v0.13.3 and
ARCH-one-check-job-rust-typescript. Their decisions hold. Outside a normalization nobody may
correct their text, so this ticket keeps the list until one runs:

- SEC-actions-pinned-to-sha, *Enforcement*: the sensor's old path and the `sensors` job. It is
  `scripts/host/github/check-action-refs.sh`, which the `checks` job runs through the runner.
- OPS-tag-builds-draft-release, *Enforcement*: the sensor's old path.
- OPS-openssl-vendored-on-macos, *Applies to* and *Enforcement*: the `build` job of `checks.yml`. It
  is the `build` job of `platforms.yml`.
- DEV-container-from-dockerfile, *Out of scope*: the build job, now that of `platforms.yml`.
- ARCH-rust-core-typescript-web, superseded by ARCH-one-check-job-rust-typescript. The
  normalization deletes it and moves its choice into the successor's *Alternatives considered*.

Evidence: findings 4 and 9 of the review of pull request #37.

This is no reason to normalize now. A normalization starts with no ticket under `docs/plan/`, so it
takes this ticket up and deletes it in its first commit.

## Acceptance criteria

- [ ] Given the normalized record, when a project ADR names a job or a script, then it exists where
      the ADR says.
- [ ] Given the clause table of the normalization, when the five ADRs are read against it, then no
      decision moved.
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: the five ADRs above, `docs/adr/README.md`
- docs/adr/NUC-decisions-are-proposed-then-accepted.md, clauses 6 and 8; the `normalize` skill

## Blocked by

- None (can start immediately)

## Mode

with the human — a normalization runs only on the human's instruction.
