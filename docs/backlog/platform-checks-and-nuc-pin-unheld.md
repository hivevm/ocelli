# The required checks of the Platforms workflow and the nuc pin of CI are held by no rule

**Observed:** Two things the take-up of NUC v0.15.0 left to prose:

- The jobs of `.github/workflows/platforms.yml` are required checks, `build (macos-latest)` and
  `build (windows-latest)`, but `nuc.toml` names the workflow under `not_gates`, since the gate
  does not run on Windows. The rule `github/check-lists` holds only the jobs of `checks.yml` to
  the list of CONTRIBUTING.md. The repository settings sensor reports both checks as required
  checks the list does not name. NUC and nuc have no form for a required check of a workflow that
  is no gate; that is a finding for the template.
- The `checks` job downloads nuc by `NUC_VERSION` and `NUC_SHA256`, because an action pinned by
  its SHA installs nothing. Dependabot moves the nuc Feature in the Dev Container's lock, but not
  these two values, and no check compares them with the lock or the `minimum` of `nuc.toml`.

**Where:** `.github/workflows/platforms.yml`, `.github/workflows/checks.yml` (the step that
installs nuc), `nuc.toml`, `.devcontainer/devcontainer-lock.json`, and the Repository settings of
`CONTRIBUTING.md`.
