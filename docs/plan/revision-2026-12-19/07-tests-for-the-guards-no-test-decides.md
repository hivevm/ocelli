# Ticket: A test decides each guard the mutants showed undecided

<!-- Filed by the design revision of 2026-12-19. -->

## What to build

The weekly `mutants` job changes one guard of the git adapter at a time and expects the suites to
fail. Its run of 2026-12-07 (Measure, run 47863335244) let 26 of 286 changes through. 15 of them
stand in code under `cfg(windows)`, which ticket 08 takes out. These 11 are guards no test decides:

- `Transfer::check_host_key` of `remote.rs`: its whole body can go. It refuses an SSH host key that
  `known_hosts` lists as revoked. A test decides the lookup, and none that a transfer asks for it.
- `remote_within_root` of `confine.rs`, the last condition: an absolute path below the server
  root with a `%` in it, which libgit2 would decode. One outside the root is refused all the same.
- `stashes` of `guard.rs`, the match on a missing `refs/stash`: three changes.
- `named_exactly` of `guard.rs`, which refuses a path shown lossily: two changes.
- `remove_stale_scratch` of `remote.rs`, which deletes old scratch references: four changes.

Evidence: the measure named above. The first two guard the developer's credentials (Q-6) and the
server root, so they come first. Write the tests through the adapter's interface. Where no test can
decide a change, exclude it in `scripts/measure-mutants.sh` with its reason, as the others there.

## Acceptance criteria

- [ ] Given a revoked SSH host key in `known_hosts`, when a transfer reaches its host, then it is
      refused as revoked, and the test fails with the body of `check_host_key` taken out.
- [ ] Given a confined adapter, when a remote's absolute path lies below the root and holds a `%`,
      then it is refused.
- [ ] Given the five functions above, when `scripts/measure-mutants.sh` changes them, then every
      change is caught, or excluded there with a reason.
- [ ] `scripts/check-all.sh` passes.

## Read first

- Touches: `crates/git/tests/`, `crates/git/src/remote.rs`, `crates/git/src/confine.rs`,
  `crates/git/src/guard.rs`, `scripts/measure-mutants.sh`
- docs/CONVENTIONS.md, the entries on refusals and on tests that cannot fail

## Blocked by

- None (can start immediately)

## Mode

with the human — whether a test can present an SSH host key without a server of its own is open, and
a seam for it in the adapter would be a decision.
