# No check reads the `github-actions` entry of Dependabot

Observed by the normalization of 2026-12-26, in
[SEC-actions-pinned-to-sha](../adr/SEC-actions-pinned-to-sha.md), *Enforcement*.

The decision has Dependabot's `github-actions` ecosystem keep the pins current. The sensor that
once failed on a missing entry in `.github/dependabot.yml` was replaced by
`nuc sense action-refs`, which reads only the `uses:` references: it passes with the file
deleted. A `[[check]]` of `nuc.toml` could fail where the entry is missing, and the ADR would name
it in its *Enforcement*.
