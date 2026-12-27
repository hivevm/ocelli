# DEV-hand-off-binds-pull-requests: A pull request into main fails its checks unless its head is a hand-off commit that binds it

- **Status:** 🟡 proposed
- **Date:** 2026-12-27
- **Deciders:** Markus Brigl
- **Applies to:** every pull request into `main`, `.github/scripts/check-hand-off.sh` and its self-test, their `[[check]]` tables in `nuc.toml`, and the gate step of `.github/workflows/checks.yml`
- **Extends:** NUC-main-only-via-pr §8

## Context

NUC-main-only-via-pr §8 makes the hand-off of a branch a commit with an empty diff at its head.
Its trailers `Reviewed-tree:` and `Reviewed-base:` name the tree and the merge base the last
review saw. The review binds only while the head keeps both, and a change of the base needs a
review of the whole branch. DEV-agent-implements-session-reviews has a fresh session review every
change, and the maintainer reads each pull request against that hand-off.

Nothing fails a pull request whose hand-off is missing or stale. `nuc sense review-binding`
reports it and never fails, and `CONTRIBUTING.md` tells a reader not to use GitHub's "Update
branch". On 2026-12-27 three pull requests reached `main` without a hand-off that bound their
head:

- #72 and #73 lost their hand-off commits. GitHub's update with rebase drops a commit with an
  empty diff. `CONTRIBUTING.md` calls it the linear way for a pull request into a `feat/` branch,
  and on #72 and #73 it removed the hand-off.
- #71 gained a merge of `main` above its hand-off.

The design revision of that day found it, after the merges. The ruleset of `main` asks for a
branch up to date with `main`, so every merge into `main` sends each other open branch back
behind it, and the button that updates it is one click away.

A Dependabot pull request has no hand-off: no session reviews it, and the maintainer reads its
update and its checks at the merge. DEV-agent-implements-session-reviews has every change reviewed
in a fresh session and names no exception, so this ADR records the one that practice already
makes.

## Decision

We will fail the checks of a pull request into `main` unless its head is a hand-off commit that
binds it.

A hand-off commit binds the head when its diff is empty and both trailers match:

- its `Reviewed-base:` names the merge base of the head with the tip of `main` the run reads;
- its `Reviewed-tree:` names what `git rev-parse <commit>^{tree}` prints for a commit between
  the merge base and the head, the head or an earlier one. The hand-off names each commit after
  the latest commit with that content as a fix NUC-main-only-via-pr §8 exempts.

The hand-off names each commit after that one by its id in its message, so a rebase of those
commits needs a new hand-off. A fold that takes in an exempt fix needs a new review round and
hand-off.

A pull request that `dependabot[bot]` opened passes.

**Out of scope:**

- what the review reads and how it reports, which
  [`AGENTS.md` §5](../../AGENTS.md#5-quality-bar--definition-of-done) and the `review` skill
  decide;
- whether each fix the hand-off names is one of the two cases of NUC-main-only-via-pr §8 that need
  no further review. The check holds that each is named, and the review holds the case;
- pushes to `main` and pull requests into a `feat/` branch.

## Latitude

None.

## Alternatives considered

- **The sensor, as now** — `nuc sense review-binding` reports a hand-off that does not bind, and
  nobody has to read it. Three merges in one day passed it.
- **A check of the tree alone** — it would let a branch rebased onto a newer `main` merge on its
  old review. NUC-main-only-via-pr §8 asks for a review of the whole branch after a change of the
  base, and this ADR extends that clause; it does not narrow it.
- **The ruleset's own rules** — GitHub's rulesets can require a linear history or signed commits,
  but none reads a commit's trailers, and a rule on the head branches can refuse at most the update
  by merge, not the update by rebase that dropped the hand-offs.
- **No up-to-date requirement on `main`** — it would leave fewer branches behind, and fewer
  updates. It is a setting of the template's catalogue, and the checks would no longer see what
  the merge produces.
- **A Dependabot pull request treated like any other** — each would need a session to review it
  and write a hand-off, for an update the maintainer reads whole at the merge.

## Sources / Prior art

- NUC-main-only-via-pr §8 and its *Enforcement*, which names the sensor and no check.
- What GitHub's update with rebase did, seen on #72 and #73: the rebased branches lack their
  hand-off commits, `b098c58` and `ed397c6`, which were pushed before.
- The pull requests #71, #72, and #73 of hivevm/ocelli, and the design revision of 2026-12-27,
  which found them.

## Consequences

- Positive: a hand-off that is missing or stale fails before the merge, and the maintainer reads
  each pull request against the review that saw it.
- Positive: an update of a branch by GitHub's buttons fails at once, since either button changes
  the head's base or drops the hand-off.
- Negative / trade-offs: every branch that falls behind `main` needs a rebase onto it, a review of
  the whole branch, and a new hand-off commit before it merges. Parallel branches pay that once
  per merge before them.
- Negative / trade-offs: a pull request a human writes by hand needs a hand-off commit too.
- Negative / trade-offs: a commit pushed onto a Dependabot pull request passes unreviewed.
- Follow-ups: `CONTRIBUTING.md` recommends GitHub's update with rebase for a pull request into a
  `feat/` branch, which drops the hand-off there too.
- Follow-ups: the up-to-date requirement of `main` and the cost it puts on parallel branches are a
  finding about the template's settings.

## Enforcement

`.github/scripts/check-hand-off.sh` decides the sentence on a pull request into `main`, and
`.github/scripts/test-check-hand-off.sh` will cite this ADR with a `Verifies:` marker. Its cases:

- a head with a changed diff fails;
- a head that lacks one of the trailers fails;
- a base that differs from its trailer fails;
- a `Reviewed-tree:` that matches no commit of the branch fails, and so does one with a commit
  after it the hand-off does not name;
- a merge commit above the hand-off fails;
- a binding hand-off passes;
- a pull request that `dependabot[bot]` opened passes;
- a run that names no pull request into `main` passes.

The gate step of `.github/workflows/checks.yml` hands the check the pull request's base branch,
its author, and its head. The rule `checks/declared` holds that the step runs the check.
