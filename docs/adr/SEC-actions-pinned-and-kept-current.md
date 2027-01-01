# SEC-actions-pinned-and-kept-current: GitHub Actions are pinned to a full commit SHA and kept current by Dependabot

- **Status:** 🟢 accepted
- **Date:** 2027-01-01
- **Deciders:** Markus Brigl
- **Applies to:** every `uses:` reference in `.github/workflows/`, `.github/dependabot.yml`, and `.github/scripts/check-dependabot.sh` with its `[[check]]` in `nuc.toml`
- **Supersedes:** [SEC-actions-pinned-to-sha](SEC-actions-pinned-to-sha.md)

## Context

The template references actions by major version tag. Ocelli runs third-party actions (a Bun
setup, a desktop bundler, a Flatpak builder, as GitGraph did before it), and runs them in a
release pipeline whose token can write releases
([OPS-tag-builds-draft-release](OPS-tag-builds-draft-release.md)). A
tag can be repointed; a repointed tag runs in CI before anyone sees a diff, as with
`tj-actions/changed-files` in 2025. The catalogue's entry fits a full SHA to third-party actions,
a release pipeline, or a token with write access, and Ocelli has all three.

This ADR restates [SEC-actions-pinned-to-sha](SEC-actions-pinned-to-sha.md) of 2026-10-04, whose
decision stands. Its Enforcement says that no check reads the `github-actions` entry of
`.github/dependabot.yml`. Since `.github/scripts/check-dependabot.sh` became a `[[check]]` of
`nuc.toml`, that entry is checked. That paragraph changes, and the Applies to adds the script and
its `[[check]]`. The sentence of the Decision is split and names the `uses:` reference, which
the Applies to names, so the proposed ADR keeps to the plain rules; what it decides is the same.

## Decision

We will pin every `uses:` reference to a **full commit SHA with the version as a comment**, and
keep the pin current with Dependabot. Its `github-actions` ecosystem updates the pin and its
comment.

**Out of scope:** local actions (`./…`), which are exempt; which actions the workflows use.

## Alternatives considered

- **Major version tag with Dependabot** — the template's default; fixes within a major arrive
  without a pull request, and so would a repointed tag.
- **Tags for `actions/*`, SHAs for the rest** — a third form; its check needs a list of trusted
  owners, and the release token is reachable from either.
- **SHA pins without an updater** — freezes security fixes out.

## Sources / Prior art

- GitHub, *Security hardening for GitHub Actions* —
  <https://docs.github.com/en/actions/security-for-github-actions/security-guides/security-hardening-for-github-actions>:
  a full SHA is the only immutable reference.
- GitHub Advisory GHSA-mrrh-fwg8-r2c3 / CVE-2025-30066 —
  <https://github.com/advisories/GHSA-mrrh-fwg8-r2c3>.
- GitHub, *Keeping your actions up to date with Dependabot* —
  <https://docs.github.com/en/code-security/dependabot/working-with-dependabot/keeping-your-actions-up-to-date-with-dependabot>.

## Consequences

- Positive: every change of the code CI runs is a reviewed diff.
- Negative / trade-offs: a Dependabot pull request for every release of every action; an SHA is
  unreadable without its comment.
- Follow-ups: zizmor's workflow audits, if the workflows grow.

## Enforcement

`nuc sense action-refs --require sha` is a `[[check]]` of `nuc.toml`, which `nuc gate` runs
locally and in the `checks` job of `checks.yml`. A comment beside it cites this ADR with a
`Verifies:` marker. It fails on a `uses:` reference in any other form.

`.github/scripts/check-dependabot.sh` is a `[[check]]` of `nuc.toml` as well, and a comment beside
it cites this ADR with a `Verifies:` marker. It fails where no entry of `.github/dependabot.yml`
keeps the pins of the main branch current. Its header states which entries do not count.
