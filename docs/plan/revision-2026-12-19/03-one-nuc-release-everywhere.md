# Ticket: A check holds the Dev Container and CI to one release of nuc

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

Three files name the release of `nuc`: `.devcontainer/devcontainer-lock.json` for the Dev Container,
`.github/nuc/VERSION` for CI, and `.githooks/nuc.blobs` for the hooks. Dependabot moves the first
alone. Then the local hooks and CI run different binaries, and nothing says so.

Evidence: finding 7 of the review of pull request #37. The answer there was prose, in
`CONTRIBUTING.md` and the header of `checks.yml`. A check can decide it, so the check replaces it.

Compare the three in `scripts/check-devcontainer-toolchain.sh`, the project's own check of the Dev
Container's tools.

## Acceptance criteria

- [ ] Given three files that name one release, when the check runs, then it passes.
- [ ] Given one of the three on another release, when the check runs, then it fails and names the
      file and both releases.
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

with the human — a hook may come from an older release than the binary, since `nuc.toml` sets a
minimum. The human decides whether `.githooks/nuc.blobs` must be equal or only not newer.
