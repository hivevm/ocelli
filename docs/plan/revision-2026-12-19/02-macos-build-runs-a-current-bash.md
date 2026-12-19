# Ticket: The macOS build runs the scripts with a current bash

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

`platforms.yml` runs the project's scripts on macOS with bash 3.2. There an empty array expanded
whole is unbound under `set -u`. So seven scripts of the project write
`${ARGS[@]+"${ARGS[@]}"}` where the template's scripts write `"${ARGS[@]}"`.

Evidence: CI was red on it and the fix was reworked. b70cab5 fixed two scripts and its run failed,
and 2cc3867 fixed the rest. No local check sees the next case, since the Dev Container has a
current bash.

Install a current bash in the macOS job and run its scripts with it, one of the two ways
`scripts/lib/bash.sh` names for a macOS job. Then drop the special form and its comments, and let
the scripts keep the bash floor of NUC-checks-are-bash §1.

## Acceptance criteria

- [ ] Given the macOS job, when it runs a script, then bash is 4.4 or later, and the job fails where
      it is older.
- [ ] Given the project's scripts, when they are searched for the form `[@]+"`, then only a script
      of the template has it.
- [ ] Given a pull request with the change, when `build (macos-latest)` runs, then it is green.
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: `.github/workflows/platforms.yml`, `scripts/check-build.sh`,
  `scripts/check-devcontainer-toolchain.sh`, `scripts/check-adr-text.sh`, `scripts/measure-*.sh`
- docs/adr/NUC-checks-are-bash.md, clause 1; docs/adr/ARCH-one-check-job-rust-typescript.md,
  clause 4; the header of `scripts/lib/bash.sh`

## Blocked by

- None (can start immediately)

## Mode

with the human — only a CI run proves it, and a push needs an instruction. The job gains a download
from Homebrew, which the human weighs against the special form.
