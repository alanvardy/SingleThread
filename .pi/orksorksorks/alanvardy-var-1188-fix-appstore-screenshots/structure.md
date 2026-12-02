# Structure Outline

## Approach

Repair `scripts/appstore-screenshots.sh` in place (no Swift, no new files): collapse
the two fragmented folder-numbering helpers into `class_folder` as the single
source of truth for `1-iphone / 2-duo / 3-ipad / 4-watch`, drive the Duo's two
poses through one generalized `duo_shots` shot-list, and make the watch capture
resolve an available device and skip loudly instead of aborting. Each slice is
one end-to-end run of the harness that produces a spec-correct, demoable slice
of the output tree, with the run's own size/count gate as its verification.

> Note: `task.md` says the Duo folder holds "portrait and landscape, outer and
> inner". `design.md` Decision 2/4 supersedes this — landscape (both `4-duo-*`
> and `5-duo-*`, and the `open` pose) is **removed**, and `2-duo` holds
> **outer portrait 6 + inner portrait 4 = 10**. This outline follows the design.

The only "layer" this work has is the harness itself; its stack is
CLI/arg-parsing → folder-naming contract → pose/device dispatch → `simctl`
capture orchestration → run-time gate. Every slice below cuts through all of
those for one outcome. There is **no automated test for this script**
(`conventions.md` "Test-suite inventory"); each slice's verification is a
targeted manual run plus the harness's built-in `sips` gate.

---

## Phase 1: Walking skeleton — one numbering home + Duo `folded` outer 6

A bare `scripts/appstore-screenshots.sh iphone-duo` with the hinge folded writes
exactly the six outer stems into `<language>/2-duo/`, all at accepted sizes, and
the new stem assertion passes. Folder numbering is unified and the two
`*-landscape` Duo folders are gone.

**Files**: `scripts/appstore-screenshots.sh` (constants/CLI, folder helpers,
`capture_duo`, `duo_shots`, run gate).

**Key changes**:
- `class_folder(label)` — add `iphone-duo→2-duo`, renumber `ipad-13→3-ipad`,
  `watch-series11-46mm→4-watch`. **Deleted**: `duo_folder_for_pose`.
- `capture_duo` resolves `folder=$(class_folder iphone-duo)`.
- `duo_display_for_pose` — `folded→1`, `book→3`; drop the `open` arm.
- `duo_six_shots` → `duo_shots <dir> <display> <screens…>`, where each screen is
  `<wallpaper-slot>:<stem>`; new `DUO_OUTER_SCREENS` array carries the six.
- Remove the folded second call that wrote `5-duo-outer-landscape` (`:789-791`).
- `assert_duo_stems <dir> <stem…>` — require every listed stem; `fail=1` otherwise.
- `--duo-pose` validation narrowed to `folded|book` (`:368-378`).

**Contract**: `class_folder` is the only numbering source (`1-iphone / 2-duo /
3-ipad / 4-watch`); `duo_display_for_pose` answers only `folded|book`;
`duo_shots dir display screen…` with `<slot>:<stem>` entries is the shared
Duo write path; the outer stems are `1-main-dark … 6-no-reminders-dark`.

**Tests**: none automatable — `conventions.md` confirms no suite runs this
script.
**Verify**: `scripts/appstore-screenshots.sh --no-build --no-install iphone-duo`
then assert `build/appstore-screenshots/*/2-duo` = 6 PNGs each, no
`*-duo-*-landscape*` dir exists, gate prints `every size accepted` (0 `!!`);
`bash -n scripts/appstore-screenshots.sh` clean.

---

## Phase 2: Watch class repaired and emitted end to end (`4-watch`)

`scripts/appstore-screenshots.sh watch-series11-46mm` resolves an available watch
simulator (Series 11 **or** 12, 46 mm), captures four 416×496 shots per language
into `<language>/4-watch/`, and — when no matching sim exists — warns and skips
without discarding the iPhone/iPad/Duo captures.

**Files**: `scripts/appstore-screenshots.sh` (watch constants, `capture_watch`,
`watch_set_language`/`watch_shot` guards, run gate, `watch_requested`).

**Key changes**:
- `WATCH_DEVICE_TYPE='Apple Watch Series 1[12] \(46mm\)'` (`:185`).
- `capture_watch` missing-UDID path → warn + `return 0` (matches Duo, `:828-831`).
- Guard the latent `set -e` aborts the repair touches:
  `simctl bootstatus -b` (`:836`, `:810`), `simctl install` (`:837`),
  `simctl launch` in `watch_shot` (`:818`) → `|| true` where a skip is right.
- Extend the run gate: every `*/4-watch` must hold the 4 watch stems.
- `WATCH_CLASS` label unchanged (internal key + `class_folder` lookup).

**Contract**: the watch class emits `1-main, 2-more, 3-all-done,
4-no-reminders` into `4-watch`; an unresolvable device is a loud non-fatal skip
that still fails the run via the count assertion.

**Tests**: none automatable.
**Verify**: `scripts/appstore-screenshots.sh --no-build --no-install
watch-series11-46mm` → 4 PNGs per `*/4-watch`, all `416x496`, gate green; then
run with `--duo-pose folded iphone-duo watch-series11-46mm` to confirm the
phone/Duo captures complete even if the watch sim is absent.

---

## Phase 3: Duo inner portrait appends into the same `2-duo` (10 total)

`scripts/appstore-screenshots.sh --duo-pose book iphone-duo` appends
`7-main-dark, 8-options-light, 9-main-light, 10-no-reminders-dark` into every
`<language>/2-duo` without touching the outer 6, so a folded-then-book pass
yields one 10-shot folder per language.

**Files**: `scripts/appstore-screenshots.sh` (`DUO_INNER_SCREENS`, `capture_duo`
pose branch/wipe rule, `duo_shots`, run gate).

**Key changes**:
- `DUO_INNER_SCREENS` array (`main-dark:7-main-dark`, `options:8-options-light`,
  `main-light:9-main-light`, `no-reminders:10-no-reminders-dark`).
- `capture_duo` selects the array + `force_args` by pose; `book` uses display 3
  and no `--ui-testing-force-duo-outer`.
- Wipe rule: `folded` clears the `*/2-duo` folders (fresh run); `book` clears
  nothing and only appends.
- Gate: `folded` requires the outer 6; `book` requires the inner 4 and warns if
  the outer 6 are missing.

**Contract**: the 10 contiguous stems (`1…6` outer, `7…10` inner) in one
`2-duo`; `DUO_INNER_SCREENS` is the inner shot list; per-pose wipe semantics.

**Tests**: none automatable.
**Verify**: `--no-build --no-install iphone-duo` (folded) then
`--no-build --no-install --duo-pose book iphone-duo` → every `*/2-duo` = 10
PNGs, gate prints `every size accepted`; a book-first run warns about the missing
outer 6.

---

## Phase 4: Hardening — docs/`--help` truth + full spec gate

The script's header and `--help` describe the real four-class tree and the
10-shot Duo with no `open`/landscape references, and a full default run asserts
the whole output tree at once.

**Files**: `scripts/appstore-screenshots.sh` (header/comment `:6-16`,
`:110-160`; `--help` `sed` range; gate messages).

**Key changes**:
- Rewrite the header and `--help` Duo section: `folded|book`, `2-duo`, 6+4, no
  landscape; correct the `sed -n '2,<N>p'` range after the header shifts.
- Drop stale `4-duo-* / 5-duo-* / 6-duo-* / 7-duo-*` and `open` comments.
- Keep the size allowlist untouched (incl. legacy `1179x2556` / `1320x2868`).

**Contract**: `--help` text and the accepted pixel-pair `case` are the harness's
public surface; the allowlist is unchanged.

**Tests**: none automatable.
**Verify**: `scripts/appstore-screenshots.sh` (full default run) → per language
`1-iphone`=6, `2-duo`=10, `3-ipad`=6, `4-watch`=4, no `!!` lines, exit 0;
`--help` matches the produced tree.

---

## Testing Checkpoints

- **After Phase 1**: `bash -n` clean; folded Duo run → `*/2-duo`=6, no landscape
  folders, gate green.
- **After Phase 2**: watch run → `*/4-watch`=4 at 416×496; absent-sim run warns
  but still exits with the other classes captured; gate green.
- **After Phase 3**: folded-then-book → `*/2-duo`=10 per language; gate green.
- **After Phase 4**: full default run → all four classes correct, 0 `!!`, exit 0.

No step of `scripts/test.sh` (`make check`) runs this script
(`conventions.md`); the harness's own gate is the only regression net, so each
checkpoint is the manual run above.

---

## Next

Run `!1` to plan.
