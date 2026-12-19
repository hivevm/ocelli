# The next normalization names the jobs and scripts where they are

Observed by the design revision of 2026-12-19, in `docs/adr/`.

Accepted ADRs name jobs and scripts that moved with NUC v0.13.3 and
ARCH-one-check-job-rust-typescript. Their decisions hold. Outside a normalization nobody may
correct their text, so this entry keeps the list until one runs:

- SEC-actions-pinned-to-sha, *Enforcement*: the sensor's old path and the `sensors` job. It is
  `scripts/host/github/check-action-refs.sh`, which the `checks` job runs through the runner.
- OPS-tag-builds-draft-release, *Enforcement*: the sensor's old path.
- OPS-openssl-vendored-on-macos, *Applies to* and *Enforcement*: the `build` job of `checks.yml`. It
  is the `build` job of `platforms.yml`.
- DEV-container-from-dockerfile, *Out of scope* and *Enforcement*: the `build` job of `checks.yml`.
  It is the `build` job of `platforms.yml`, and the `checks` job on Linux.
- GIT-remotes-through-libgit2-transports, *Enforcement*: it names no test against a real SSH server.
  `crates/git/tests/revoked_host_key.rs` is one, for a revoked host key.
- ARCH-rust-core-typescript-web, superseded by ARCH-one-check-job-rust-typescript. The normalization
  deletes it and moves its choice into the successor's *Alternatives considered*.

This is no reason to normalize now. The normalization that corrects them deletes this entry.
