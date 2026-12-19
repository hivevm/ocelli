# Ticket: The ADR text check reads the mark the template's skill writes

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

`scripts/check-adr-text.sh` is the project's own. It knows a normalization's commit by the trailer
`Normalization: <date>`. The template's `normalize` skill marks the same commit by a line that reads
`ADR map:` alone, above the map. So the project rewords the skill, and a take-up replaces the skill.

Evidence: two take-ups lost the rewording, and a review found it each time. Commit 44d17ea put it
back after v0.9.1, and 7d43bbe after v0.13.3. Until then the skill led to commits the check refuses.

Let the check read the `ADR map:` line in place of the trailer. Then take sections 6 and 7 of the
skill back to the release's text. One rewording stays: step 5 of section 2 commits the restated
specification, which can move a criterion's identifier in an accepted ADR, and the release asks for
no mark there. So the step names the line here, and a check fails where a take-up loses it.
The commits on `main` that carry the trailer are not read again, since the check starts at the merge
base or at the previous tip.

## Acceptance criteria

- [ ] Given an accepted ADR, when a commit rewrites it with a line `ADR map:` alone in its body,
      then the check passes and lists the commit.
- [ ] Given an accepted ADR, when a commit rewrites it and names `ADR map:` only within a sentence,
      then the check fails.
- [ ] Given the finished change, when `.agents/skills/normalize/SKILL.md` is compared with the
      release the README names, then they differ in step 5 of section 2 alone.
- [ ] Given step 5 of section 2 without the `ADR map:` line, when the checks run, then one fails and
      names the skill.
- [ ] Given `docs/adr/README.md`, when it describes a normalization's commit, then it names the same
      mark.
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: `scripts/check-adr-text.sh`, `scripts/test-check-adr-text.sh`, `docs/adr/README.md`,
  `.agents/skills/normalize/SKILL.md`, `scripts/budget.txt`
- docs/adr/NUC-decisions-are-proposed-then-accepted.md, clauses 6 and 8

## Blocked by

- None (can start immediately)

## Mode

with the human — the mark decides which commits may rewrite an accepted ADR.
