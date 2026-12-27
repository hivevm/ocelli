# The template has moved past v0.15.0, and the hooks' shims past v0.11.0

Observed on 2026-12-27, in a review of the repository's shell scripts against nuc 0.15.0.

The project carries template release v0.15.0 (README.md, *Template release*), and hivevm/nuc
has tagged v0.16.0 and v0.17.0 since. Two comments the project carries from v0.15.0 name what no
longer exists, and v0.16.0 rewrites both: `.agents/skills/normalize/remap.sh:31` names
`check-docs.sh`, and `.github/scripts/sensor-repo-settings.sh:24` names the check runner. The git
hooks under `.githooks/` come from the shims of nuc-tools v0.11.0, as `.githooks/nuc.blobs` pins
them, and their comments name `scripts/check-all.sh` and `scripts/check-docs.sh`, which no tree
of v0.15.0 has; the shims of nuc-tools v0.15.0 rewrite them, and `nuc.blobs:1` names
`scripts/check-hooks.sh`, which the built-in `hooks/` rules have replaced. A proposal: take up the
newer template release with the `normalize` skill, and the shims of nuc 0.15.0 with it, which
raises `minimum` in `nuc.toml` to 0.15.0 by the release notes of nuc 0.15.0.
