# Ticket: The weekly mutants job ends in its time and can pass

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

The `mutants` job of `measure.yml` was never green. Of its ten runs from 2026-10-12 to 2026-12-14
six failed and four were cut off at the limit of 120 minutes. The other three jobs of the workflow
passed each time, and the workflow was red all the same. So a new undecided guard would not show.

Three causes lie in the job itself:

- It changes code under `cfg(windows)` on Linux, where the code is not compiled:
  `submodule_paths_are_utf8` of `guard.rs` and the condition in `submodules` that calls it. 15 of
  the 26 changes the run of 2026-12-07 let through are these, and no test on Linux can catch them.
- 286 changes, two at a time, take 93 to 120 minutes, so in some weeks the run ends without a list.

- Three changes in `remote.rs`, one in `push` and two in `read_back`, run into the time limit of a
  single change. cargo-mutants then ends with another code than 0, so the script fails, and it lists
  only the changes that were missed, not these.

Exclude the Windows code with its reason, and split the rest over parallel jobs with the `--shard`
option of cargo-mutants. Find out why the three run so long, and let the script list such changes
beside the missed ones. The tests for what is left landed with ticket 07.

## Acceptance criteria

- [ ] Given the list of changes, when `scripts/measure-mutants.sh` makes it, then none stands in
      code under `cfg(windows)`.
- [ ] Given a run of the workflow by hand, when each shard ends, then it took under 60 minutes.
- [ ] Given a shard that lets a change through, when it ends, then the job is red and names it.
- [ ] Given a change that runs into its time limit, when the shard ends, then the job names it.
- [ ] Given the three changes above, when the job runs, then each is caught in its time, or excluded
      with a reason.
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: `scripts/measure-mutants.sh`, `.github/workflows/measure.yml`
- docs/adr/ARCH-one-check-job-rust-typescript.md, clause 6; docs/adr/NUC-checks-are-bash.md

## Blocked by

- None (can start immediately)

## Mode

with the human — only a run on GitHub proves it. The human also says who looks at the weekly run,
since nothing in the repository reports that it is red.
