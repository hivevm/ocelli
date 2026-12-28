# CI installs nuc by a copied installer where the pinned Action would do

Observed on 2026-12-28 in the take-up of NUC v0.18.0, in `.github/workflows/checks.yml` and
`.github/nuc/`.

CI installs `nuc` by `.github/nuc/install-nuc.sh`, a copy of the installer of `hivevm/nuc-tools`,
with the `VERSION` and `SHA256SUMS` of a release committed beside it. The reason was
[SEC-actions-pinned-to-sha](../adr/SEC-actions-pinned-to-sha.md): a pin of the Action of
`hivevm/nuc-tools` by commit SHA moved to a source commit, which installed nothing. From nuc 0.16.1
on, the Action may be pinned by commit SHA, as the release notes of NUC v0.18.0 say. The copy, its
three files, `.github/scripts/check-nuc-release.sh`, and its self-test would then go, and
Dependabot would move the Action's pin and the Feature's lock in pull requests of their own.

A proposal: install `nuc` in CI by the Action, pinned by commit SHA at the release the `minimum` of
`nuc.toml` names, delete `.github/nuc/` and the release check, and update `CONTRIBUTING.md`, the
header of `checks.yml`, and the comment of `.github/dependabot.yml`.

Drafted: 2026-12-28
