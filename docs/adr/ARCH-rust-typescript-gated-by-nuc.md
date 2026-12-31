# ARCH-rust-typescript-gated-by-nuc: Rust for the core, the terminal application, and the servers, TypeScript on Bun for the one web interface, built on Linux by nuc gate in the one check job and on macOS and Windows beside it

- **Status:** 🟢 accepted
- **Date:** 2026-12-31
- **Deciders:** Markus Brigl
- **Applies to:** the workspace manifests, `rust-toolchain.toml`, `package.json` and `bun.lock`, `scripts/check-build.sh`, its `[[check]]` in `nuc.toml`, the job of `.github/workflows/checks.yml`, `.github/workflows/platforms.yml`, and the Build, Test & Run section of `README.md`
- **Supersedes:** [ARCH-rust-typescript-by-nuc-gate](ARCH-rust-typescript-by-nuc-gate.md)
- **Narrows:** NUC-host-is-an-adapter §4
- **Role:** toolchain

## Context

The specification asks for a commit graph that stays usable at one million commits (Q-2), for a
desktop application far lighter than an Electron one (Q-3), and for the same commit graph and
operations in three front ends: the desktop application, the web interface served by a remote
server, and the terminal application (G-18), on Linux, macOS, and Windows.

GitGraph, the viewer this repository built before Ocelli, ran on Rust with a TypeScript
interface in Tauri, on Bun, with a terminal front end on ratatui sharing the Rust layout. It
showed that the layout runs in Rust and that one Rust core serves two front ends, and its code
was carried onto Ocelli's architecture, where its layout is the core's today.

Two front ends draw in a browser engine: the desktop application in the system's WebView, the
web interface in the developer's browser. One web interface can serve both; a second one is the
duplication G-18 would have to keep in step.

`nuc gate` runs the checks, locally and in CI. It runs the project's own checks as the
`[[check]]` tables of `nuc.toml` declare them. Its CI step is `nuc gate --ci`, and its job needs a
POSIX shell, so the gate does not run on Windows. Code gated to macOS or Windows still has to
compile where it runs, so a workflow beside the one check job builds there, which narrows
[NUC-host-is-an-adapter §4](NUC-host-is-an-adapter.md).

This ADR restates [ARCH-rust-typescript-by-nuc-gate](ARCH-rust-typescript-by-nuc-gate.md) of
2026-12-25, whose decision stands. Template release v0.19.0 of NUC deleted the script its
Enforcement named for reading the ruleset, and `nuc sense repo-settings` took its place. Only that
sentence changes.

## Decision

We will write Ocelli in **Rust**, and its one web interface in **TypeScript** on **Bun**.

The core, the terminal application, the remote server, and the desktop host are Rust. Rust is
stable, pinned by `rust-toolchain.toml`, and one `Cargo.toml` at the root holds every crate. The
desktop application and the remote server share the web interface. Bun is its package manager and
task runner.

1. **Commands.** Build: `cargo build --workspace --locked` and `bun run --cwd src-web build`.
   Test: `cargo test --workspace --locked` and `bun test src-web`. Lint: `cargo fmt --all --check`,
   `cargo clippy --workspace --all-targets --locked -- -D warnings`, and `bun run --cwd src-web
   lint`, which runs svelte-check and ESLint. `bun install --frozen-lockfile` installs; `bun.lock`
   and `Cargo.lock` are committed.
2. **One script.** `scripts/check-build.sh` runs them. A `[[check]]` of `nuc.toml` declares it.
3. **Linux.** The one job of `checks.yml` sets up the toolchain and then runs `nuc gate --ci`,
   which builds, tests, and lints on Linux.
4. **macOS and Windows.** The `build` job of `platforms.yml` runs `scripts/check-build.sh` on both,
   so that code gated to one platform is compiled where it runs. `nuc.toml` names `platforms.yml`
   under `not_gates`. The job must run no script that no `[[check]]` of `nuc.toml` declares.
5. **Required.** The ruleset on `main` must require `checks`, `build (macos-latest)`, and
   `build (windows-latest)`.
6. **Sensors**, the linters' own rules first:

   | Kind | Tool | Where |
   |---|---|---|
   | Behaviour | `cargo test`, `bun test`, the `Verifies:` markers ([NUC-decisions-cite-tests §2](NUC-decisions-cite-tests.md)) | every push |
   | Size and complexity | ESLint `complexity`, `max-lines-per-function`; none for Rust | every push |
   | Duplication | none yet: the design revision adds jscpd when it finds logic written twice | — |
   | Dead code | rustc `dead_code` as an error through `-D warnings` | every push |
   | Skipped tests | `nuc sense tests-kept` (`#[ignore]`, `.skip`), a sensor of `nuc gate` | every push |
   | Dependency direction | the structural test of the shape's ADR | every push |
   | Mutation testing | cargo-mutants over the git adapter's guards, `scripts/measure-mutants.sh` | weekly |

**Out of scope:**

- the desktop host, which is [ARCH-tauri-desktop-host](ARCH-tauri-desktop-host.md);
- the web interface's framework, which is
  [ARCH-svelte-web-interface](ARCH-svelte-web-interface.md);
- the terminal library, which is
  [ARCH-ratatui-terminal-application](ARCH-ratatui-terminal-application.md);
- the Git library, which is [GIT-git2-reads-repositories](GIT-git2-reads-repositories.md);
- the remote server's protocol, which is [API-websocket-per-tab](API-websocket-per-tab.md);
- a second package manager, which there is none of.

## Latitude

None.

## Alternatives considered

- **Rust only** — the interface in egui, or in Leptos or Dioxus compiled to WebAssembly. One
  language, but the interface frameworks are younger, and of GitGraph only the core would have
  carried over.
- **TypeScript only** — Node or Bun for the core as well. Fails Q-2 and Q-3 on its face: the
  layout of a million commits wants native code and memory control.
- **Go, C++, or Kotlin for the core** — viable natively, but none carries GitGraph's layout, and
  none is as close to Tauri as Rust.
- **One job as a matrix of three systems** — follows the template without a narrowing, but runs
  every check of the template three times, and needs a newer bash, ShellCheck, and `nuc` on macOS
  and Windows first.
- **A `build` job of `checks.yml` on three systems** — the first form of this decision:
  `scripts/check-all.sh` invoked `scripts/check-build.sh`, and a `build` job of `checks.yml` ran it
  on Linux, macOS, and Windows. CI stayed in one workflow. The template's check of the workflows
  then needed an exception of the project's own, merged again at every take-up, and the rule
  `github/check-lists` of nuc now refuses a job of `checks.yml` that runs a script itself.
- **A runner script in the one check job** — the second form: the one job of `checks.yml` called
  `scripts/check-all.sh`, and `platforms.yml` built on macOS and Windows beside it. It stood until
  NUC v0.15.0 removed that runner and the template's scripts, whose checks `nuc gate` runs now.
- **npm or pnpm instead of Bun** — equally workable; Bun is what GitGraph ran on, one tool for
  install, scripts, and tests.

## Sources / Prior art

- GitGraph's ADRs on the Rust + Tauri base, on Bun, and on the terminal front end sharing the
  layout crate; they did not come into this repository's history, its code did, in the commit
  that carried GitGraph onto Ocelli's architecture.
- Tauri, *Process model and WebView* — <https://v2.tauri.app/concept/architecture/>: the system's
  WebView instead of a bundled browser.
- Bun — <https://bun.sh/docs>: package manager, script runner, and test runner in one.
- Clippy lints — <https://rust-lang.github.io/rust-clippy/master/>; rustc lints —
  <https://doc.rust-lang.org/rustc/lints/listing/warn-by-default.html>.
- Birgitta Böckeler, *Sensors for coding agents* —
  <https://martinfowler.com/articles/sensors-for-coding-agents.html>.
- NUC v0.15.0 and nuc 0.13.0, the release notes and the README of hivevm/nuc-tools: the
  `[[check]]` tables, `not_gates`, the rule `checks/declared`, and the gate's POSIX shell.
- GitHub, *Available rules for rulesets* —
  <https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets>:
  a ruleset requires a status check by its name, whichever workflow reports it.

## Consequences

- Positive: one Rust core behind every front end, measured once for Q-2; one web interface for
  two front ends, which halves what G-18 keeps in step; GitGraph's layout code is the core's.
- Negative / trade-offs: two languages and two lockfiles; builds on three platforms cost CI
  minutes on every push; whether a system WebView meets Q-3 is measured on Linux only, by
  `scripts/measure-memory.sh`.
- Negative: no check compares the two required check runs of `platforms.yml` with the ruleset, so
  a ruleset without them lets a change through that breaks macOS or Windows.

## Enforcement

The golden path's tests cite this ADR with a `Verifies:` marker. The rule `github/check-lists` of
`nuc check` holds the one job of `checks.yml` to its `nuc gate --ci` step. The rule
`checks/declared` of `nuc gate` fails the `[[check]]` of `scripts/check-build.sh` where no step of
`checks.yml` runs it.

**Not mechanically decidable:** clause 5 and the last sentence of clause 4. The ruleset is a
setting of the host, and `github/check-lists` holds no job of a workflow under `not_gates`. A
maintainer reads the ruleset with `nuc sense repo-settings`, on instruction. It reports the two
check runs of `platforms.yml` as not among those `CONTRIBUTING.md` names, and that report is
expected. The reviewer reads each `run:` of `platforms.yml` against `nuc.toml`.
