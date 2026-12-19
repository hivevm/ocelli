# Ticket: A check holds the Dev Container and CI to one release of nuc

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

Three files name the release of `nuc`: `.devcontainer/devcontainer-lock.json` for the Dev Container,
`.github/nuc/VERSION` for CI, and `.githooks/nuc.blobs` for the hooks. Dependabot moves the first
alone. Then the local hooks and CI run different binaries, and nothing says so.

Evidence: the review of the take-up of NUC v0.13.3 found that nothing keeps the three together. The
answer there was prose, in `CONTRIBUTING.md` and the header of `checks.yml` (aea5f21, 1e800cd). A
check can decide it, so the check replaces it.

The Dev Container and CI must name one release. The hooks may come from an older one, since the
`minimum` of `nuc.toml` is at least theirs, and never from a newer one.

Compare the three in `scripts/check-devcontainer-toolchain.sh`, the project's own check of the Dev
Container's tools.

## Acceptance criteria

- [ ] Given the Dev Container and CI on one release and the hooks on the same or an older one, when
      the check runs, then it passes.
- [ ] Given the Dev Container and CI on two releases, when the check runs, then it fails and names
      both files and both releases.
- [ ] Given the hooks on a newer release than the other two, when the check runs, then it fails.
- [ ] Given one of the three without a release that can be read, when the check runs, then it fails.
- [ ] Given `CONTRIBUTING.md` and `checks.yml`, when they speak of the release, then they name the
      check in place of the manual step alone.
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: `scripts/check-devcontainer-toolchain.sh`,
  `scripts/test-check-devcontainer-toolchain.sh`, `CONTRIBUTING.md`, `.github/workflows/checks.yml`
- docs/adr/NUC-hooks-run-nuc.md, clauses 2 to 4; docs/adr/DEV-container-from-dockerfile.md

## Blocked by

- None (can start immediately)

## Mode

with the human — it changes what Dependabot's pull requests have to carry to be merged.
