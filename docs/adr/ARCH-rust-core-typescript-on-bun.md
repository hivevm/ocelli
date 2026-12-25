# ARCH-rust-core-typescript-on-bun: Rust for the core, the terminal application, and the servers, TypeScript on Bun for the one web interface, built by a check of nuc

- **Status:** 🟢 accepted
- **Date:** 2026-12-25
- **Deciders:** Markus Brigl
- **Applies to:** the workspace manifests, `rust-toolchain.toml`, `package.json` and `bun.lock`, `scripts/check-build.sh`, its `[[check]]` in `nuc.toml`, the `checks` job of `.github/workflows/checks.yml`, the build job of `.github/workflows/platforms.yml`, and the Build, Test & Run section of `README.md`
- **Supersedes:** [ARCH-rust-core-typescript-web](ARCH-rust-core-typescript-web.md)
- **Role:** toolchain

## Context

The specification asks for a commit graph that stays usable at one million commits (Q-2), for a
desktop application far lighter than an Electron one (Q-3), and for the same commit graph and
operations in three front ends: the desktop application, the web interface served by a remote
server, and the terminal application (G-18), on Linux, macOS, and Windows.

The choice of languages and tools is that of ARCH-rust-core-typescript-web, and this ADR keeps
it. GitGraph, the viewer this repository built before Ocelli, ran on Rust with a TypeScript
interface in Tauri, on Bun, with a terminal front end on ratatui sharing the Rust layout. Two
front ends draw in a browser engine, so one web interface serves both.

What changed is how the build runs. NUC v0.15.0 removes the runner `scripts/check-all.sh` and the
template's scripts. `nuc gate` runs the checks instead, locally and in CI, and runs the project's
own checks as the `[[check]]` tables of `nuc.toml` declare them. The gate runs on Linux alone: its
job needs a POSIX shell, and a gate step on Windows stands for no check. Every job of
`checks.yml` must run the gate and no script of its own.

## Decision

We will write the core, the terminal application, the servers, and the desktop host in **Rust**,
and the one web interface in **TypeScript** on **Bun**.

- **Rust.** It is stable, pinned by `rust-toolchain.toml`, with every crate in one Cargo
  manifest.
- **TypeScript.** The desktop application and the remote server share the web interface. Bun is
  its package manager and task runner.

- **Commands.** Build: `cargo build --workspace --locked` and `bun run --cwd src-web build`.
  Test: `cargo test --workspace --locked` and `bun test src-web`. Lint: `cargo fmt --all --check`,
  `cargo clippy --workspace --all-targets --locked -- -D warnings`, and `bun run --cwd src-web
  lint`, which runs svelte-check and ESLint. `bun install --frozen-lockfile` installs; `bun.lock`
  and `Cargo.lock` are committed.
- **One script.** `scripts/check-build.sh` runs them.
  - A `[[check]]` of `nuc.toml` declares it, so `nuc gate` runs it locally.
  - The `checks` job of `checks.yml` sets up the toolchain and runs it through `nuc gate`, on
    Linux.
  - The build job of `platforms.yml` sets up the toolchain and runs it on macOS and Windows.
  - Code gated to one platform is so compiled where it runs.
- **Sensors**, the linters' own rules first:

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

- the desktop host, [ARCH-tauri-desktop-host](ARCH-tauri-desktop-host.md);
- the web interface's framework, [ARCH-svelte-web-interface](ARCH-svelte-web-interface.md);
- the terminal library,
  [ARCH-ratatui-terminal-application](ARCH-ratatui-terminal-application.md);
- the Git library, [GIT-git2-reads-repositories](GIT-git2-reads-repositories.md);
- the remote server's protocol, [API-websocket-per-tab](API-websocket-per-tab.md);
- a second package manager, which there is none of.

## Alternatives considered

- **Rust only** — the interface in egui, or in Leptos or Dioxus compiled to WebAssembly. One
  language, but the interface frameworks are younger, and of GitGraph only the core would have
  carried over.
- **TypeScript only** — Node or Bun for the core as well. Fails Q-2 and Q-3 on its face: the
  layout of a million commits wants native code and memory control.
- **Go, C++, or Kotlin for the core** — viable natively, but none carries GitGraph's layout, and
  none is as close to Tauri as Rust.
- **npm or pnpm instead of Bun** — equally workable; Bun is what GitGraph ran on, one tool for
  install, scripts, and tests.
- **The gate on all three platforms, as a matrix of the `checks` job** — one workflow. The gate
  does not run on Windows. On macOS it would run every self-test of the scripts, which only Linux
  has run so far.
- **Linux alone** — the cross lint through cargo-xwin covers the Windows code's compilation, not
  its tests, and nothing would build on macOS.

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
  `[[check]]` tables, the rule `checks/declared`, `not_gates`, and the gate's POSIX shell.

## Consequences

- Positive: one Rust core behind every front end, measured once for Q-2; one web interface for
  two front ends, which halves what G-18 keeps in step; GitGraph's layout code is the core's.
- Positive: the local gate and the Linux job of CI run the build by one declaration.
- Negative / trade-offs: two languages and two lockfiles; a three-platform build costs CI minutes
  on every push; whether a system WebView meets Q-3 is measured on Linux only, by
  `scripts/measure-memory.sh`.
- Negative / trade-offs: the jobs of `platforms.yml` are required checks of a workflow that
  `nuc.toml` names as no gate. No rule of nuc holds them to the required checks.
- Follow-ups: none.

## Enforcement

The golden path's tests cite this ADR with a `Verifies:` marker. The rule `checks/declared` of
`nuc gate` fails the `[[check]]` of `scripts/check-build.sh` where no step of `checks.yml` runs it.
The rule `github/check-lists` holds the `checks` job to the required checks of CONTRIBUTING.md.
