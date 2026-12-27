# glib 0.18 keeps an unsound VariantStrIter until Tauri moves to gtk-rs 0.20

Observed on 2026-12-27 in `Cargo.lock`, through Dependabot alert 1 of the repository, a
medium-severity advisory against `glib`.

`VariantStrIter` of `glib` before 0.20.0 passes an out-argument as an immutable reference, so an
optimized build dereferences a null pointer. `Cargo.lock` holds `glib` 0.18.5, which comes in
through `gtk` 0.18 and `webkit2gtk` 2.0, the Linux webview of Tauri 2. The unsound code is reached
only through `Variant::array_iter_str`, and neither the crates of the workspace nor any other
crate of `Cargo.lock` calls it, so the alert was dismissed as code that is not used. The fix needs
`glib` 0.20, which arrives only once Tauri moves to gtk-rs 0.20. A proposal: when an update of
Tauri moves `gtk` past 0.18, check that `Cargo.lock` holds `glib` 0.20.0 or later, and delete this
entry; until then, a new call of `array_iter_str` reopens the risk.
