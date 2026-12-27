# SEC-bun-lock-audited-weekly: bun.lock is audited weekly by bun audit, and Dependabot keeps it current

- **Status:** 🟢 accepted
- **Date:** 2026-12-26
- **Deciders:** Markus Brigl
- **Applies to:** `.github/workflows/audit.yml`, the `bun` entry of `.github/dependabot.yml`, `.github/scripts/check-bun-audit.sh` and its self-test, the `bun` part of `.github/scripts/check-dependabot.sh` and of its self-test, and their entries in `nuc.toml`

## Context

The web interface's packages are locked in `bun.lock`
([ARCH-rust-typescript-by-nuc-gate](ARCH-rust-typescript-by-nuc-gate.md)). GitHub's dependency
graph does not read `bun.lock`. It reads the two `package.json` files, which hold ranges and no
transitive package. So Dependabot alerts name no package of `bun.lock`, and Dependabot offers no
security updates for Bun. On 2026-12-26, `bun audit` found 11 advisories in `bun.lock`, 2 of them
critical, while GitHub showed none. `Cargo.lock` and the workflows have no such gap: the
dependency graph reads them, and Dependabot reports and moves them.

`bun audit` asks the npm registry for the advisories of every package `bun.lock` locks, and it
needs no install. With `--audit-level=high` it exits 1 on an advisory of high or critical
severity, and 0 otherwise. It needs the network. A check of `nuc gate` that needs the network
would refuse work for a reason the work does not have
([NUC-checks-run-by-nuc §5](NUC-checks-run-by-nuc.md)). A workflow that is no gate runs on its own
schedule, as `measure.yml` does.

No goal of the specification names the advisories of a dependency. The decision closes a gap
beside [SEC-actions-pinned-to-sha](SEC-actions-pinned-to-sha.md), which keeps the actions current.

## Decision

We will run `bun audit --audit-level=high` on `bun.lock` every week, in a workflow that is no
gate, and let Dependabot's `bun` ecosystem move `bun.lock` every month.

1. **Workflow.** `.github/workflows/audit.yml` runs weekly and on demand.
   - It runs `bun audit --audit-level=high` on the checkout, without an install.
   - It fails where the audit finds an advisory of high or critical severity.
   - Its token may only read the contents.
   - `nuc.toml` names it under `not_gates`.
2. **Dependabot.** `.github/dependabot.yml` has an entry with `package-ecosystem: bun` and
   `directory: /`, on a monthly schedule.
   - The entry updates the main branch, so it names no `target-branch`.
   - It keeps its version updates on, so it sets no `open-pull-requests-limit` of 0.
3. **A red run.** A maintainer who reads a red run moves the package to a fixed release, by
   `bun audit fix` where the ranges allow one. Where no range allows one, the maintainer records
   the advisory in the backlog.

**Out of scope:** the advisories below high severity; `Cargo.lock` and the workflows, which
Dependabot covers; a gate on advisories.

## Latitude

None.

## Alternatives considered

- **A check of `nuc gate`** — it would fail a change for an advisory the change did not bring,
  and on every outage of the registry.
- **A job of `measure.yml`** — that workflow measures the quality goals; an audit is another
  concern, and its failure would read as a missed goal.
- **The threshold moderate** — the run would be red from its first day, on two advisories of
  minimatch whose fix the ranges of eslint exclude.
- **The threshold critical** — it misses advisories of high severity, such as those of
  cross-spawn that `bun audit` found on 2026-12-26.
- **`cargo audit` beside it** — a second source for `Cargo.lock`, which Dependabot covers
  already, at the cost of one more tool in CI.
- **The dependency submission API** — a workflow could submit `bun.lock` to the dependency graph,
  so that Dependabot alerts name its packages. It needs a tool that reads `bun.lock` and a token
  that may write, and still gives no security updates.

## Sources / Prior art

- GitHub, *Dependabot supported ecosystems and repositories* —
  <https://docs.github.com/en/code-security/reference/supply-chain-security/supported-ecosystems-and-repositories>:
  Bun, `bun`, version updates supported, security updates not supported.
- GitHub, *Dependency graph supported package ecosystems* —
  <https://docs.github.com/en/code-security/reference/supply-chain-security/dependency-graph-supported-package-ecosystems>:
  no entry for Bun.
- GitHub changelog, *Dependabot version updates now support the Bun package manager (GA)* —
  <https://github.blog/changelog/2025-02-13-dependabot-version-updates-now-support-the-bun-package-manager-ga>.
- `bun audit --help` of Bun 1.4.1, and its runs on `bun.lock` before and after the fix of
  2026-12-26: exit 1 and 0 at `--audit-level=high`.

## Consequences

- Positive: an advisory of high severity in a package of `bun.lock` shows within a week; the
  lockfile moves every month without a hand.
- Negative / trade-offs: an advisory can stand for up to a week before the run shows it; a red
  run blocks nothing, so it holds only as long as a maintainer reads it; one more Dependabot pull
  request every month; GitHub turns a scheduled workflow off after 60 days without activity in a
  public repository, so a quiet repository loses the weekly run until someone turns it on again.
- Follow-ups: the advisories below high, should one of them come to matter; the dependency
  submission API, should GitHub's alerts be wanted for `bun.lock` too.

## Enforcement

`nuc gate` runs these checks locally and in the `checks` job of `checks.yml`:

- `.github/scripts/check-bun-audit.sh`, a `[[check]]` of `nuc.toml`, fails where
  `.github/workflows/audit.yml` is missing, has no weekly schedule, or runs no
  `bun audit --audit-level=high`.
- `.github/scripts/check-dependabot.sh`, a `[[check]]` of `nuc.toml`, fails where
  `.github/dependabot.yml` has no `bun` entry for `directory: /` that updates the main branch.
- The rule `github/check-lists` of `nuc check` fails where `nuc.toml` does not name
  `.github/workflows/audit.yml` under `not_gates`.

A comment beside each `[[check]]` cites this ADR with a `Verifies:` marker. The self-tests of both
scripts are `[[check]]`s too.

**Not mechanically decidable:** review and the human hold the rest:

- that a maintainer reads a red run, and does what point 3 of the *Decision* asks;
- that the workflow runs the audit without an install;
- that a failed audit fails the job;
- that the workflow's token may only read the contents.
