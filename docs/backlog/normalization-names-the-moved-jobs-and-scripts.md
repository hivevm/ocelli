# The next normalization names the jobs and scripts where they are

Observed by the design revision of 2026-12-19, in `docs/adr/`, and again by the take-up of NUC
v0.15.0, which removed `scripts/check-all.sh` and the template's scripts.

Accepted ADRs name jobs and scripts that moved with NUC v0.13.3 and v0.15.0. Their decisions hold.
Outside a normalization nobody may correct their text, so this entry keeps the list until one
runs:

- SEC-actions-pinned-to-sha, *Enforcement*: the sensor's old path and the `sensors` job. It is
  the `[[check]]` "Action references (SEC-actions-pinned-to-sha)" of `nuc.toml`,
  `nuc sense action-refs --require sha`, which the `checks` job runs through `nuc gate`.
- OPS-tag-builds-draft-release, *Enforcement*: the sensor's old path, the same check.
- OPS-openssl-vendored-on-macos, *Applies to* and *Enforcement*: the `build` job of `checks.yml`. It
  is the `build` job of `platforms.yml`.
- DEV-container-from-dockerfile, *Out of scope* and *Enforcement*: the `build` job of `checks.yml`.
  It is the `build` job of `platforms.yml`, and the `checks` job on Linux.
- GIT-remotes-through-libgit2-transports, *Enforcement*: it names no test against a real SSH server.
  `crates/git/tests/revoked_host_key.rs` is one, for a revoked host key.
- The two superseded ADRs of the toolchain before ARCH-rust-typescript-by-nuc-gate. The
  normalization deletes them and moves their choices into it, under *Alternatives considered*.

This is no reason to normalize now. The normalization that corrects them deletes this entry.
