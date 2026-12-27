# SEC-actions-pinned-to-sha says the github-actions entry of dependabot.yml is not checked

Observed on 2026-12-27 while the read places of the Dependabot check were cut down to name it.

The *Enforcement* of the accepted SEC-actions-pinned-to-sha ends with "Not checked: the
`github-actions` entry of `.github/dependabot.yml`", and says that review reads every change to
that file. Since `.github/scripts/check-dependabot.sh` became a `[[check]]` of `nuc.toml`, that
entry is checked, and its header states what the check fails on. An accepted ADR is not edited,
so the sentence stays until an ADR supersedes it. A proposal: an ADR that supersedes the Dependabot
part of SEC-actions-pinned-to-sha names `.github/scripts/check-dependabot.sh` in its *Enforcement*,
and its acceptance deletes this entry.
