# Ticket: The credentials callback returns who refused, instead of setting a flag

## What to build

`Tried::credentials` in `crates/git/src/remote.rs` tells Ocelli's refusal from the remote's by
the flag `refused_here`, which `Tried::refuse` sets as a side effect and `Transfer::refusal` reads
later. Two of its four final arms refuse through `refuse`, and two build the error themselves.
#53 needed three rounds of review, two of them repeats, and both fixes were about which arm sets
the flag: `959e143` and `a41ac39`. The design revision of 2026-12-27 found the smell of one more
flag where a narrower interface was due.

The callback keeps its behaviour and its messages. Who refused is decided where the reason is
made, in one place, so that an arm cannot give a reason without saying whose it is. One shape: a
reason type with an `Ocelli` and a `Server` kind, which the callback turns into `git2::Error` and
the transfer reads back. The session chooses the shape and states it in its hand-off.

## Acceptance criteria

- [ ] Given the unit tests of `Tried::credentials` and
  `a_refusal_of_credentials_says_whether_ocelli_or_the_remote_refused`, when they run against
  the new shape, then each passes, with its assertions on the messages unchanged and its
  assertions on `refused_here` turned into assertions on whose refusal it is.
- [ ] Given each final arm of `Tried::credentials`, when a reader reads it, then the arm names its
  reason and whose the refusal is in one expression.
- [ ] Given the integration tests of the git adapter that refuse credentials, when
  `cargo test -p ocelli-git` runs, then they pass unchanged.
- [ ] Given the change, when `nuc gate` runs, then it passes.

## Read first

- Touches: `crates/git/src/remote.rs`
- `docs/adr/GIT-remotes-through-libgit2-transports.md`, its *Credentials* point.
- The conventions *A failure is reported, never dropped or read as a value* and *A test's input
  is one its producer can make, and each outcome gets a case* of `docs/CONVENTIONS.md`.

## Blocked by

- None (can start immediately)

## Mode

with the human: the refactor keeps the suite as its contract, but the shape of the reason is a
judgement the human may want to see before the review.
