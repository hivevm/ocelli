# Accepted ADRs name the runner, template scripts, and jobs that the take-up of NUC v0.15.0 moved

**Observed:** The take-up of NUC v0.15.0 removed `scripts/check-all.sh` and the template's
scripts, and moved the build on macOS and Windows from the `build` job of `checks.yml` to the
`build` job of `.github/workflows/platforms.yml`. The decisions stand, each held by `nuc gate`
or by `platforms.yml`, but the text of four accepted ADRs still names the old places:

- SEC-actions-pinned-to-sha, Enforcement: `scripts/sensor-action-refs.sh --require sha` in
  `scripts/check-all.sh` and the `sensors` job. Now the `[[check]]` "Action references" of
  `nuc.toml` runs `nuc sense action-refs --require sha`, with the `Verifies:` marker beside it.
- OPS-tag-builds-draft-release, Enforcement: `scripts/sensor-action-refs.sh --require sha`, the
  same check.
- OPS-openssl-vendored-on-macos, *Applies to* and Enforcement: the macOS linkage check of the
  `build` job in `checks.yml`, now in `platforms.yml`. The binding ADRs sensor does not match the
  ADR to a change of `platforms.yml`.
- DEV-container-from-dockerfile, Context and Enforcement: the `build` job of `checks.yml` for
  macOS and Windows, now in `platforms.yml`.

The successor ARCH-rust-core-typescript-on-bun restates ARCH-rust-core-typescript-web,
whose link to `scripts/check-docs.sh` broke.

**Where:** `docs/adr/SEC-actions-pinned-to-sha.md`, `docs/adr/OPS-tag-builds-draft-release.md`,
`docs/adr/OPS-openssl-vendored-on-macos.md`, `docs/adr/DEV-container-from-dockerfile.md`. A
successor for each, or the next normalization, restates them.
