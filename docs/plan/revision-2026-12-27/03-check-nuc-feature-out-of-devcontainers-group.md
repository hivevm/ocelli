# Ticket: The Dependabot check fails where the devcontainers group takes in the nuc Feature

## What to build

#68 grouped Dependabot's minor and patch updates per ecosystem. Its first commit, `4eccf99`, put
the nuc Feature into the `devcontainers` group. That Feature's pull request fails
`.github/scripts/check-nuc-release.sh` until `.github/nuc/VERSION` and `.github/nuc/SHA256SUMS`
are moved by hand, so the group would have held up every other Feature. Review found it, and
`6292ec3` and `eb82127` reworked it. No check would have caught it.

`.github/scripts/check-dependabot.sh` also fails where a group of the `devcontainers` entry would
take in `ghcr.io/hivevm/features/nuc`: a group whose `patterns` match it and whose
`exclude-patterns` do not name it. Its self-test holds a case for each outcome.

## Acceptance criteria

- [ ] Given a `devcontainers` entry whose group has `patterns: ["*"]` and no `exclude-patterns`,
  when the check runs, then it exits 1 with a reason that names the nuc Feature.
- [ ] Given the group with `exclude-patterns: ["ghcr.io/hivevm/features/nuc"]`, when the check
  runs, then it passes.
- [ ] Given a `devcontainers` entry with no group, when the check runs, then it passes.
- [ ] Given the change, when `nuc gate` runs, then the check and its self-test pass on this tree.

## Read first

- Touches: `.github/scripts/check-dependabot.sh`, `.github/scripts/test-check-dependabot.sh`,
  `.github/dependabot.yml`
- `.github/scripts/check-nuc-release.sh`, for what the nuc Feature's pull request needs.
- The convention *A self-test asserts what it builds* of `docs/CONVENTIONS.md`; a check's
  cases are a table, as the rule `docs/check-tables` holds.

## Blocked by

- docs/plan/revision-2026-12-27/01-dependabot-rules-stated-once.md

## Mode

unattended: the check and its self-test decide it, and `nuc gate` runs both. The session stops
after two rounds of review that still ask for a change, and leaves its state here.
