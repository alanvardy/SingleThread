# Design Discussion

## Current State

`scripts/appstore-screenshots.sh` (~931 lines, bash, `set -euo pipefail`) is the
manual, local App Store asset generator. There is no CI job and no test that
exercises it (conventions.md "Test-suite inventory"); its only automated check
is the runtime `sips` size allowlist.

- **Output tree** is `<OUT>/<language_folder>/<class-folder>/<name>.png`, with
  `OUT=build/appstore-screenshots` cleared by `rm -rf "$OUT"; mkdir -p "$OUT"`
  (`:865-866`). Language dirs are `1-en … 6-es` (`language_folder`, `:246-256`).
- **Device numbering is fragmented across three functions plus one literal.**
  `class_folder` (`:264-274`) maps `iphone-6.3→1-iphone`, `ipad-13→2-ipad`,
  `watch-series11-46mm→3-watch`, and deliberately has **no `iphone-duo` arm**
  (`:273` returns failure). The Duo's four folder names come from
  `duo_folder_for_pose` (`:288-300`, `folded→4-duo-outer-portrait`,
  `book→6-duo-inner-portrait`, `open→7-duo-inner-landscape`) plus a hard-coded
  `5-duo-outer-landscape` string at the call site (`:789-791`).
- **Duo capture** is one hinge posture per invocation (`DUO_POSE`, default
  `folded`, `:198`); there is no headless hinge API (`:191-197`). `capture_duo`
  resolves display+folder, then per language calls `duo_six_shots` (`:632-664`)
  → 6 shots; `folded` calls it a second time for landscape (`:789-791`). The
  six stems are `1-main-dark … 6-no-reminders-dark` (`:307-313`).
- **Watch capture** resolves `WATCH_DEVICE_TYPE='Apple Watch Series 11 \(46mm\)'`
  (`:185`) via `resolve_udid … watchOS` (`:396-415`). On this machine the only
  watchOS runtime is 27.0, which has **no Series 11 (46mm) device** — only
  `Apple Watch Series 12 (46mm)` and `Series 11 (42mm)`. Resolution returns `""`,
  `capture_watch` warns and `return 1` (`:828-831`), and the bare dispatch at
  `:907` aborts the whole script. The watch slot is 416×496 with no fallback
  (`:151-152`); a Series 12 (46mm) screenshot was measured at **416×496**, so the
  contract survives a device swap.
- **Size gate** (`:913-927`) globs `"$OUT"/*/*/*.png` and accepts nine pixel
  pairs (`:918`); it verifies sizes only, not that a class produced anything.

## Desired End State

Running the harness produces a spec-correct tree whose device numbering is
`1-iphone, 2-duo, 3-ipad, 4-watch`, and the iPhone Duo contributes **one folder
per language holding exactly 10 shots** — outer-portrait and inner-portrait — in
a single `2-duo` directory. The watch class captures four 416×496 shots per
language again.

Verification (there is no automated test):

1. `scripts/appstore-screenshots.sh` (default: all four classes, Duo `folded`)
   produces `1-iphone`, `2-duo` (6 shots), `3-ipad`, `4-watch` per language.
2. `scripts/appstore-screenshots.sh --duo-pose book iphone-duo` appends 4 more
   shots into the same `2-duo` folders without disturbing anything else.
3. A full pass leaves every `*/2-duo` at 10 PNGs and every `*/4-watch` at 4.
4. The final size gate passes with no `!!` lines.

## Patterns to Follow

- **Numeric-prefix-as-sort-key**: the `class_folder` mapping style (`:264-274`)
  is the right home for the new numbering; folder names are the drag-over order
  (header `:6-16`, `:121-131`).
- **`resolve_udid` newest-runtime-wins** (`:396-415`): the broadened watch
  regex leans on it to prefer the newest runtime; keep the `$`-anchored device
  patterns (`:317-329`) so per-worktree clones are excluded.
- **Non-fatal missing-device path**: the Duo warns and `return 0`
  (`:749-759`); the watch should match it so a missing class does not discard the
  other classes' captures.
- **Single source of truth for shifted numbers**: `EntitlementStore.unlockProductID`
  is the repo's named example; the failing literal here is `5-duo-outer-landscape`
  (`:789-791`), which drifted away from `duo_folder_for_pose`.
- **Test/verify commands** (conventions.md): `make check` / `./scripts/test.sh` is
  the gate, but it does **not** run this script — so the design's checks are
  manual runs plus the built-in `sips` gate. Any Swift touched (none planned)
  would need Swift Testing coverage, not XCTest.

### Patterns NOT to follow

- Fragmented folder numbering across `class_folder` + `duo_folder_for_pose` +
  a call-site literal — collapse it.
- Unguarded `simctl` calls under `set -e` (`:836`, `:837`, `:810`, `:818`):
  latent aborts. The watch path should not acquire more of them; guard the ones
  the repair touches.
- Silent no-op classes (a `return 0`/empty glob that still exits 0) are exactly
  why the dead watch class went unnoticed; the new assertion closes that hole.

## Design Decisions

1. **Device folder renumbering**: `class_folder` becomes
   `iphone-6.3→1-iphone`, `iphone-duo→2-duo`, `ipad-13→3-ipad`,
   `watch-series11-46mm→4-watch`; `duo_folder_for_pose` is deleted. The Duo path
   resolves its folder through `class_folder iphone-duo` like every other class.
2. **Duo consolidation = outer portrait 6 + inner portrait 4**: one `2-duo`
   folder per language, 10 shots total, no landscape. Outer keeps all six stems
   (`:307-313`); order is outer first.
3. **Inner stems and numbering**: inner portrait uses
   `main-dark, options-light, main-light, no-reminders-dark`, written as
   `7-main-dark.png, 8-options-light.png, 9-main-light.png,
   10-no-reminders-dark.png` so 1-10 is one contiguous drag-over order and the
   inner set skips the outer's two empty states and Settings subscreen.
4. **No landscape / no `open` pose**: remove `open` from the accepted poses
   (`:368-378`), remove the `open` arm of `duo_display_for_pose` (`:277-286`),
   delete the hard-coded landscape call (`:789-791`), and rewrite the header and
   `--help` Duo section (header `:110-160`; `--help` prints `sed -n '2,169p'`).
   Poses become `folded|book` only.
5. **Wipe semantics for two poses**: a `folded` run clears the folders it owns
   (including every `*/2-duo`), preserving today's reproducible fresh-run
   behaviour; a `book` run clears nothing and only appends the inner 4. A
   `book`-before-`folded` run is legal but the assertion warns that the outer 6
   are missing.
6. **Per-run assertion (replaces size-only gate)**: after the size check, a
   `folded` run requires the 6 outer stems present in every `*/2-duo`; a `book`
   run requires the 4 inner stems and warns if the outer 6 are absent; the watch
   requires its 4 shots in every `*/4-watch`. Failures set `fail=1` → `exit 1`.
7. **Watch device regex**: `WATCH_DEVICE_TYPE='Apple Watch Series 1[12] \(46mm\)'`
   (no env override). `WATCH_CLASS=watch-series11-46mm` stays the internal key,
   CLI name, default-list entry, and `class_folder` lookup key; only its folder
   arm changes to `4-watch`. No new wallpaper slots: the inner 4 reuse the
   existing `iphone-duo-<screen>` slots.
8. **Missing watch sim is non-fatal**: `capture_watch` warns and `return 0` like
   the Duo (`:749-759`); the Decision-6 assertion still fails the run, so the
   skip is loud but the phone/iPad/Duo captures complete.
9. **Shot-list structure**: generalize `duo_six_shots` to
   `duo_shots <dir> <display> <stems…>` driven by per-pose arrays
   (`DUO_OUTER_SCREENS`, `DUO_INNER_SCREENS`), so the stems written, printed, and
   asserted come from one list.
10. **Size allowlist unchanged**: all seven producing pairs (`1206x2622`,
    `2064x2752`, `416x496`, `1398x2034`, `2034x1398`, `2007x2853`, `2853x2007`)
    stay; the legacy `1179x2556` / `1320x2868` entries stay too (out of scope).

## What We're NOT Doing

- **No landscape Duo capture** (outer or inner): the `open` pose and both
  `*-landscape` folders are removed, not re-homed.
- **No headless hinge automation / no `--duo-pose all` orchestration**: the
  user still sets the hinge in DeviceHub.app and runs the pose commands
  separately.
- **No `WATCH_CLASS` rename or alias** — the internal label is left stale.
- **No auto-creation of a missing watch device** (`simctl create`).
- **No pruning of the allowlist's legacy pixel pairs.**
- **No new automated shell test for the harness** (the Open Risks note below).
- No Swift/app-source changes; this is a script-only change.

## Open Risks

- **Dropping the two "empty" states and the Settings subscreen from the inner
  set is a listing judgement**, not a technical one; the user may later want a
  different 4 of the 6 stems re-numbered.
- **`book`-before-`folded` yields a 4-shot `2-duo`** that is warned about but
  not failed; if the workflow proves error-prone, the assertion may need a
  stateful marker.
- **Decision 5's "clear the folders this run owns" needs care** with `set -u`
  and unquoted globs (`"$OUT"/*/*/…`); a wrong rule can silently delete a prior
  pose or leave stale PNGs to be swept into the size check.
- **No regression net**: `scripts/test.sh` never runs this script, so the size
  and count gates are the only safety net. A future ticket could add a
  `--dry-run`/fixture harness.
- **Line numbers move**: all citations are from the ~931-line branch state; the
  rewrite shifts the header/`--help` range, so the `sed` line range in `--help`
  must be re-checked after editing.
