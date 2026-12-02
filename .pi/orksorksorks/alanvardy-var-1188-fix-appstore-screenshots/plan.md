# Implementation Plan

## Overview

Repair `scripts/appstore-screenshots.sh` in place (no Swift, no new files) so the
output tree is `1-iphone / 2-duo / 3-ipad / 4-watch`, the iPhone Duo contributes
one `2-duo` folder per language holding exactly 10 shots (outer portrait 6 +
inner portrait 4, no landscape), and the watch class resolves an available
Series 11/12 46 mm simulator and emits four 416×496 shots — or skips loudly.

**Only file changed**: `scripts/appstore-screenshots.sh`.

**No automated test exists** for this script (`conventions.md` "Test-suite
inventory": no suite runs `appstore-screenshots.sh`; `make check`/`./scripts/test.sh`
do not touch it). Verification is therefore a targeted manual run per phase plus
the harness's built-in `sips` size gate and the new stem-count gate.

**Baseline**: all line citations are from the ~931-line branch state
(`wc -l scripts/appstore-screenshots.sh` = 931). Editing shifts line numbers;
the only line-number dependency in the code is the `--help` `sed` range, fixed
in Phase 4.

---

## Phase 1: Walking skeleton — one numbering home + Duo `folded` outer 6

A bare `scripts/appstore-screenshots.sh iphone-duo` with the hinge folded writes
exactly the six outer stems into `<language>/2-duo/`, all at accepted sizes, and
the new stem assertion passes. Folder numbering is unified and the two
`*-landscape` Duo folders are gone.

### Changes

#### 1. `class_folder` — add the Duo arm, renumber the rest

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

Current body:

```bash
class_folder () { # $1 = class label → numbered output directory name
  case "$1" in
    iphone-6.3) echo "1-iphone" ;;
    ipad-13) echo "2-ipad" ;;
    watch-series11-46mm) echo "3-watch" ;;
    *) return 1 ;;
  esac
}
```

Replace with:

```bash
class_folder () { # $1 = class label → numbered output directory name
  case "$1" in
    iphone-6.3) echo "1-iphone" ;;
    iphone-duo) echo "2-duo" ;;
    ipad-13) echo "3-ipad" ;;
    watch-series11-46mm) echo "4-watch" ;;
    *) return 1 ;;
  esac
}
```

Leave the comment above it intact (it already says only the directory name is
remapped).

#### 2. `duo_display_for_pose` — drop `open`, fix its comment

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

Current block (comment + function):

```bash
# iPhone Duo pose → simctl screenID and numbered output directory. The inner
# panel is regular/regular, so it renders the standard layout with no app seam.
# The four variants reuse the same six screens; `folded` emits two folders
# (portrait and forced-landscape), which is why this is not `class_folder`.
duo_display_for_pose () { # $DUO_POSE → simctl --display id
  case "$DUO_POSE" in
    folded) echo 1 ;;
    book | open) echo 3 ;;
    *)
      echo "!! --duo-pose must be folded|book|open (got '$DUO_POSE')" >&2
      return 1
      ;;
  esac
}
```

Replace with (and **delete the whole `duo_folder_for_pose` function** that
follows it — the folder now comes from `class_folder iphone-duo`):

```bash
# iPhone Duo pose → simctl screenID. The inner panel is regular/regular, so it
# renders the standard layout with no app seam. Both poses write into the single
# `2-duo` directory via `class_folder`, so there is no per-pose folder mapping.
duo_display_for_pose () { # $DUO_POSE → simctl --display id
  case "$DUO_POSE" in
    folded) echo 1 ;;
    book) echo 3 ;;
    *)
      echo "!! --duo-pose must be folded|book (got '$DUO_POSE')" >&2
      return 1
      ;;
  esac
}
```

#### 3. Add `DUO_OUTER_SCREENS` beside `SCREENS`

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

After the `SCREENS=( … )` array definition, add:

```bash
# The iPhone Duo's two poses write into the same `2-duo` folder in one numeric
# order: the outer panel's six (`1…6`) then the inner panel's four (`7…10`). The
# entries use the same `<wallpaper slot>:<output file stem>` shape as SCREENS,
# and `duo_shots` derives the per-shot launch arguments from the stem's name
# (the digits are dropped).
DUO_OUTER_SCREENS=(
  "main-dark:1-main-dark"
  "empty:2-empty-dark"
  "options:3-options-light"
  "options:4-options-reminder-dark"
  "main-light:5-main-light"
  "no-reminders:6-no-reminders-dark"
)
```

(`DUO_INNER_SCREENS` is added in Phase 3.)

#### 4. Generalize `duo_six_shots` → `duo_shots`

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (rename + rewrite)

Delete the whole current `duo_six_shots` function (`:632-664`) and replace it
with:

```bash
duo_shots () { # $1 = output dir, $2 = display id, rest = `<wallpaper slot>:<stem>`
  local dir=$1
  local screen_id=$2
  shift 2
  local entry slot stem name out force
  mkdir -p "$dir"

  for entry in "$@"; do
    slot=${entry%%:*}
    stem=${entry#*:}
    # Drop the numeric prefix: `1-main-dark` and `7-main-dark` both dispatch on
    # `main-dark`, so the inner four reuse the outer set's launch arguments.
    name=${stem#*-}
    out="$dir/$stem.png"
    force=("${DUO_FORCE_ARGS[@]+"${DUO_FORCE_ARGS[@]}"}")
    stage_slot iphone-duo "$slot"
    case "$name" in
      main-dark)
        xcrun simctl ui "$UDID" appearance dark
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --seed "$demo_seed" --ui-testing-noop-settle -showSwipePrompt NO
        ;;
      empty-dark)
        xcrun simctl ui "$UDID" appearance dark
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --seed "$ALL_DONE_SEED"
        ;;
      options-light)
        xcrun simctl ui "$UDID" appearance light
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --ui-testing --ui-testing-noop-settle --ui-testing-app-language "$language" \
          --ui-testing-open-settings
        ;;
      options-reminder-dark)
        xcrun simctl ui "$UDID" appearance dark
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --ui-testing --ui-testing-noop-settle --ui-testing-app-language "$language" \
          --ui-testing-open-settings-reminder
        ;;
      main-light)
        xcrun simctl ui "$UDID" appearance light
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --seed "$demo_seed" --ui-testing-noop-settle -showSwipePrompt NO
        ;;
      no-reminders-dark)
        xcrun simctl ui "$UDID" appearance dark
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --no-reminders
        ;;
      *)
        echo "!! unknown Duo screen '$name' (stem '$stem')" >&2
        return 1
        ;;
    esac
  done
}
```

`DUO_FORCE_ARGS`, `$language`, `$demo_seed` and `$UDID` are set by the caller
(`capture_duo`), exactly as the old `duo_six_shots` relied on them.

#### 5. `capture_duo` — resolve folder from `class_folder`, drive `duo_shots`, delete the landscape call

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

Replace the body from `display=$(duo_display_for_pose)` through the end of the
function. Final Phase-1 shape:

```bash
capture_duo () { # $1 = device type regex; pose taken from $DUO_POSE
  local pattern=$1
  local udid display folder screens
  udid=$(resolve_udid "$pattern" iOS)
  if [ -z "$udid" ]; then
    # iphone-duo is in the default class list, so a bare run must survive its
    # absence: warn and skip rather than abort the whole capture (the iPhone19,4
    # runtime is not on every machine).
    echo "!! no iPhone Duo simulator found matching '$pattern' — skipping iphone-duo." >&2
    echo "   The Duo device type needs the iPhone19,4 runtime. Check:" >&2
    echo "     xcrun simctl list runtimes | grep iPhone19,4" >&2
    echo "     xcrun simctl list devicetypes | grep 'iPhone Duo'" >&2
    return 0
  fi
  display=$(duo_display_for_pose)
  folder=$(class_folder iphone-duo)

  echo "==> iphone-duo ($pattern, pose '$DUO_POSE', display $display)"
  UDID=$udid
  LABEL=iphone-duo
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  if [ "$INSTALL" -eq 1 ]; then
    xcrun simctl install "$UDID" "$APP"
  fi
  grant_reminder_access "$UDID"
  prepare_wallpaper

  # The force seam is for the outer panel only; the inner panel is
  # regular/regular and must keep the standard layout.
  DUO_FORCE_ARGS=()
  if [ "$DUO_POSE" = folded ]; then
    DUO_FORCE_ARGS=(--ui-testing-force-duo-outer)
  fi
  # Phase 3 selects the inner list for `book`; Phase 1 only knows the outer set.
  screens=("${DUO_OUTER_SCREENS[@]}")

  for language in "${LANGUAGES[@]}"; do
    echo "  -> $language"
    demo_seed=$(demo_reminder_seed "$language")
    prime_language "$language"
    duo_shots "$OUT/$(language_folder "$language")/$folder" "$display" "${screens[@]}"
  done

  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
}
```

The entire `if [ "$DUO_POSE" = folded ]; then duo_six_shots …/5-duo-outer-landscape …`
block (the landscape second call) is **deleted**.

#### 6. Narrow `--duo-pose` validation

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

In the CLI `while` loop:

```bash
    --duo-pose)
      DUO_POSE=$2
      case "$DUO_POSE" in
        folded | book) ;;
        *)
          echo "!! --duo-pose must be folded|book (got '$DUO_POSE')" >&2
          exit 2
          ;;
      esac
      shift 2
      ;;
```

#### 7. Stem-count gate — `assert_screens` + Duo assertion

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (run section)

Immediately before `echo "==> verifying sizes"`, add the helper:

```bash
assert_screens () { # $1 = dir, rest = `<wallpaper slot>:<stem>` entries
  local dir=$1 entry stem
  shift
  for entry in "$@"; do
    stem=${entry#*:}
    if [ ! -f "$dir/$stem.png" ]; then
      echo "!! missing $dir/$stem.png" >&2
      fail=1
    fi
  done
}
```

After the existing size loop's `fail` check (`exit 1` on size failure) and
before the final `echo "    ${count} screenshots, every size accepted"`, insert:

```bash
echo "==> verifying counts"
for language in "${LANGUAGES[@]}"; do
  language_dir="$OUT/$(language_folder "$language")"
  for wanted in "${CLASSES[@]}"; do
    case "$wanted" in
      iphone-6.3 | ipad-13)
        assert_screens "$language_dir/$(class_folder "$wanted")" "${SCREENS[@]}"
        ;;
      iphone-duo)
        assert_screens "$language_dir/$(class_folder iphone-duo)" "${DUO_OUTER_SCREENS[@]}"
        ;;
    esac
  done
done
if [ "$fail" -ne 0 ]; then
  echo "!! the output tree is missing expected screenshots" >&2
  exit 1
fi
```

> **Deviation from structure.md**: structure names the helper `assert_duo_stems`.
> It is named `assert_screens` because it is shared by the standard classes
> (already asserted here), the Duo, and the watch (Phase 2). The contract — "a
> missing listed stem sets `fail=1`" — is unchanged.

### Verification

#### Automated

- [x] `bash -n scripts/appstore-screenshots.sh` exits 0 (syntax).
- [x] `rg -n 'duo_six_shots|duo_folder_for_pose|5-duo-outer-landscape|duo-inner-landscape' scripts/appstore-screenshots.sh` returns nothing (all removed).

#### Manual

- [ ] `scripts/appstore-screenshots.sh --no-build --no-install iphone-duo`
      (hinge folded in DeviceHub.app) exits 0 and prints
      `N screenshots, every size accepted` with no `!!` lines.
- [ ] `ls build/appstore-screenshots/*/2-duo/*.png | wc -l` → 6 per language dir;
      `ls build/appstore-screenshots/*/2-duo/` shows exactly
      `1-main-dark.png … 6-no-reminders-dark.png`.
- [ ] No `*-duo-*-landscape*` directory exists:
      `find build/appstore-screenshots -type d -name '*landscape*'` → empty.
- [ ] `sips -g pixelWidth -g pixelHeight` on one `2-duo` shot reports
      `1398 x 2034`.

---

## Phase 2: Watch class repaired and emitted end to end (`4-watch`)

`scripts/appstore-screenshots.sh watch-series11-46mm` resolves an available
watch simulator (Series 11 **or** 12, 46 mm), captures four 416×496 shots per
language into `<language>/4-watch/`, and — when no matching sim exists — warns
and skips without discarding the iPhone/iPad/Duo captures.

### Changes

#### 1. Broaden the watch device regex and its comment

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

Current:

```bash
# App Store Connect's only Apple Watch class this app can fill: 416 x 496 is
# Series 11 on watchOS 11+, and the deployment target is watchOS 11.0. One size
# serves every localization — the Watch section has no size fallback.
WATCH_CLASS=watch-series11-46mm
WATCH_DEVICE_TYPE='Apple Watch Series 11 \(46mm\)'
```

Replace with:

```bash
# App Store Connect's only Apple Watch class this app can fill: 416 x 496 is the
# 46 mm size, and the deployment target is watchOS 11.0. Series 11 and 12 are
# both 416 x 496, so accept either and let `resolve_udid` pick the newest
# runtime. One size serves every localization — no size fallback.
WATCH_CLASS=watch-series11-46mm
WATCH_DEVICE_TYPE='Apple Watch Series 1[12] \(46mm\)'
```

`WATCH_CLASS` stays the internal key, CLI name, default-list entry, and
`class_folder` lookup key; only its folder arm (`4-watch`) changed in Phase 1.

#### 2. Add `WATCH_SCREENS` for the gate

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

Beside the watch constants, add:

```bash
# The watch class's four output stems, asserted by the run gate.
WATCH_SCREENS=(1-main 2-more 3-all-done 4-no-reminders)
```

(`assert_screens` treats a colon-less entry as its own stem.)

#### 3. `capture_watch` — non-fatal missing sim + guard the latent `set -e` aborts

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

Missing-UDID path — `return 1` → `return 0`:

```bash
  if [ -z "$udid" ]; then
    echo "!! no available simulator for '$pattern' — skipping $WATCH_CLASS" >&2
    return 0
  fi
```

Boot / install guards:

```bash
  echo "==> $WATCH_CLASS ($pattern)"
  UDID=$udid
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null || true
  xcrun simctl install "$UDID" "$WATCH_APP" || true
```

#### 4. `watch_set_language` / `watch_shot` — guard the remaining aborts

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

```bash
# watch_set_language, after `xcrun simctl boot`:
  xcrun simctl bootstatus "$UDID" -b >/dev/null || true
```

```bash
# watch_shot, the launch line:
  xcrun simctl launch "$UDID" "$WATCH_BUNDLE" "$@" >/dev/null || true
```

These match the design's "guard the ones the repair touches" — the size/stem
gate remains the loud net.

#### 5. Extend the run gate with the watch stems

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (run section)

Add to the `case "$wanted" in` in the count gate:

```bash
      watch-series11-46mm)
        assert_screens "$language_dir/$(class_folder watch-series11-46mm)" "${WATCH_SCREENS[@]}"
        ;;
```

### Verification

#### Automated

- [x] `bash -n scripts/appstore-screenshots.sh` exits 0.
- [x] `xcrun simctl list devices available | grep -E 'Apple Watch Series 1[12] \(46mm\)'`
      shows at least one device (the run needs one to pass the gate).

#### Manual

- [ ] `scripts/appstore-screenshots.sh --no-build --no-install watch-series11-46mm`
      exits 0; each `*/4-watch/` holds exactly `1-main.png`, `2-more.png`,
      `3-all-done.png`, `4-no-reminders.png`.
- [ ] `sips -g pixelWidth -g pixelHeight build/appstore-screenshots/1-en/4-watch/1-main.png`
      reports `416 x 496`; gate prints `every size accepted`, no `!!` lines.
- [ ] Absent-sim path: run `scripts/appstore-screenshots.sh --no-build --no-install
      --duo-pose folded iphone-duo watch-series11-46mm` with no Series 11/12
      46 mm sim available. Expect: the watch warns and skips, every `*/2-duo`
      still holds its 6 shots, and the run **exits non-zero at the count gate**
      (watch stems missing) — the loud-skip contract from design decision 8.

---

## Phase 3: Duo inner portrait appends into the same `2-duo` (10 total)

`scripts/appstore-screenshots.sh --duo-pose book iphone-duo` appends
`7-main-dark, 8-options-light, 9-main-light, 10-no-reminders-dark` into every
`<language>/2-duo` without touching the outer 6, so a folded-then-book pass
yields one 10-shot folder per language.

### Changes

#### 1. Add `DUO_INNER_SCREENS`

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

After `DUO_OUTER_SCREENS`:

```bash
DUO_INNER_SCREENS=(
  "main-dark:7-main-dark"
  "options:8-options-light"
  "main-light:9-main-light"
  "no-reminders:10-no-reminders-dark"
)
```

The inner set deliberately drops the outer's two empty states
(`2-empty-dark`, `6-no-reminders-dark` is kept as `10-no-reminders-dark`) and
the Settings Reminder subscreen; slots are the existing
`iphone-duo-main-dark / -options / -main-light / -no-reminders` (design
decision 7 — no new wallpaper slots).

#### 2. `capture_duo` — pose selects the screen list

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

Replace the Phase-1 `screens=("${DUO_OUTER_SCREENS[@]}")` + force block with:

```bash
  # The force seam is for the outer panel only; the inner panel is
  # regular/regular and must keep the standard layout.
  DUO_FORCE_ARGS=()
  case "$DUO_POSE" in
    folded)
      DUO_FORCE_ARGS=(--ui-testing-force-duo-outer)
      screens=("${DUO_OUTER_SCREENS[@]}")
      ;;
    book)
      screens=("${DUO_INNER_SCREENS[@]}")
      ;;
  esac
```

#### 3. Run-start wipe rule: `folded` clears, `book` appends

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (run section)

Current:

```bash
# Clear the output tree: the language-major layout replaced an older
# device-major one, and stale PNGs would otherwise sit beside (or be swept into
# the size check with) the fresh captures.
rm -rf "$OUT"
mkdir -p "$OUT"
```

Replace with:

```bash
# A `folded` run is a fresh pass: clear the tree so stale PNGs cannot sit beside
# (or be swept into the size check with) the fresh captures. A `book` run is the
# second half of a two-pose Duo pass and appends into the existing `2-duo`
# folders, so it clears nothing.
if [ "$DUO_POSE" = folded ]; then
  rm -rf "$OUT"
fi
mkdir -p "$OUT"
```

#### 4. Gate: `folded` requires the outer 6, `book` requires the inner 4

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (run section)

Replace the Phase-1 `iphone-duo` arm of the count gate with:

```bash
      iphone-duo)
        duo_dir="$language_dir/$(class_folder iphone-duo)"
        if [ "$DUO_POSE" = folded ]; then
          assert_screens "$duo_dir" "${DUO_OUTER_SCREENS[@]}"
        else
          assert_screens "$duo_dir" "${DUO_INNER_SCREENS[@]}"
          # book-before-folded is legal but the folder is then only 4 shots;
          # warn rather than fail (design decision 5).
          for entry in "${DUO_OUTER_SCREENS[@]}"; do
            stem=${entry#*:}
            if [ ! -f "$duo_dir/$stem.png" ]; then
              echo "   note: $duo_dir has no outer portrait shots — run --duo-pose folded first" >&2
              break
            fi
          done
        fi
        ;;
```

### Verification

#### Automated

- [x] `bash -n scripts/appstore-screenshots.sh` exits 0.
- [x] `rg -n 'DUO_INNER_SCREENS' scripts/appstore-screenshots.sh` shows the
      array definition, the `capture_duo` use, and the gate use.

#### Manual

- [ ] `scripts/appstore-screenshots.sh --no-build --no-install iphone-duo`
      (hinge folded), then set the hinge to book in DeviceHub.app and run
      `scripts/appstore-screenshots.sh --no-build --no-install --duo-pose book iphone-duo`.
- [ ] Both runs exit 0; `ls build/appstore-screenshots/*/2-duo/*.png | wc -l`
      → 10 per language; the stems are `1-main-dark … 10-no-reminders-dark`.
- [ ] Book-first run: `rm -rf build/appstore-screenshots` then
      `scripts/appstore-screenshots.sh --no-build --no-install --duo-pose book iphone-duo`
      exits 0 with the 4 inner shots and prints the "no outer portrait shots"
      note (does not fail).

---

## Phase 4: Hardening — docs/`--help` truth + full spec gate

The script's header and `--help` describe the real four-class tree and the
10-shot Duo with no `open`/landscape references, and a full default run asserts
the whole output tree at once.

### Changes

#### 1. Header top line + output-tree paragraph

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (header comment)

```bash
# App Store Connect screenshots — iPhone 6.3" and iPad 13" display classes.
```

→

```bash
# App Store Connect screenshots — iPhone 6.3", iPhone Duo, iPad 13" and Apple
# Watch display classes.
```

Output-tree paragraph:

```bash
# device directory inside it is numbered the same way (`class_folder` below) so
# the three display classes sort as
# 1-iphone, 2-ipad, 3-watch. The output tree is cleared at the start of every
# run, so a stale layout can never linger beside the new one.
```

→

```bash
# device directory inside it is numbered the same way (`class_folder` below) so
# the four display classes sort as
# 1-iphone, 2-duo, 3-ipad, 4-watch. A `folded` Duo run clears the output tree
# first (a fresh pass); a `book` run appends into the existing `2-duo` folders.
```

#### 2. Rewrite the `── iPhone Duo ──` header section

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (header comment)

Replace the whole current Duo section (from `# ── iPhone Duo ──` through the
`# `iphone-duo` reuses five shared wallpaper slots…` paragraph) with:

```bash
# ── iPhone Duo ──────────────────────────────────────────────────────────────
#
# The Duo is in the default class list (its upload slot is not live in App
# Store Connect yet, so these are local assets and uploads will be rejected
# until Apple opens the slot). One `2-duo` folder per language holds all ten
# shots: the outer portrait panel's six (`1-main-dark` … `6-no-reminders-dark`)
# then the inner portrait panel's four (`7-main-dark` … `10-no-reminders-dark`).
# A single run captures one physical hinge posture, which is set in DeviceHub.app
# before the run — there is no headless hinge API — so the two poses are
# separate runs that write into the same folder:
#
#   pose    panel            --display   shots        pixels
#   folded  outer portrait   1           1-6 (six)    1398 x 2034
#   book    inner portrait   3           7-10 (four)  2007 x 2853
#
#   scripts/appstore-screenshots.sh --duo-pose folded iphone-duo
#   scripts/appstore-screenshots.sh --duo-pose book iphone-duo
#
# A `folded` run clears the output tree first; a `book` run appends to whatever
# is already there, so run folded first. Panel sizes are 466 x 678 points (outer)
# and 669 x 951 points (inner). One pose change covers all six languages.
#
# Pose → --display id: `folded` → 1, `book` → 3.
#
# One launch-arg seam drives the outer panel: `--ui-testing-force-duo-outer`
# fires the widened Duo outer layout (`--duo-pose folded` only — the inner panel
# is regular/regular and keeps the standard 40-inset layout).
#
# `iphone-duo` reuses five shared wallpaper slots named `iphone-duo-<screen>`;
# fetched once with `--fetch-wallpapers`.
```

#### 3. Usage block

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify (header comment)

```bash
#        (default: every class — both iOS classes, the watch, and iphone-duo at
#         --duo-pose folded; pass book/open for the inner panel)
```

→

```bash
#        (default: every class — both iOS classes, the watch, and iphone-duo at
#         --duo-pose folded; pass --duo-pose book for the inner panel)
```

#### 4. `--help` `sed` range

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

The `-h | --help` case currently prints `sed -n '2,169p' "$0"`. After the header
rewrite the last header line moves, so recompute it:

```bash
grep -n '^set -euo pipefail' scripts/appstore-screenshots.sh
```

Set the range end to `(that line number) - 2` (the current 171 → 169 holds this
relationship). Example if `set -euo pipefail` is now at line 178:

```bash
      sed -n '2,176p' "$0" | sed 's/^# \{0,1\}//'
```

#### 5. Stale `open` / four-variant comments elsewhere

**File**: `scripts/appstore-screenshots.sh`
**Action**: modify

- `DUO_POSE` comment (`# `folded` shoots the outer panel (display 1), # `book`/`open` the inner panel …pass book/open`): change to
  `` # `folded` shoots the outer panel (display 1), `book` the inner panel # (display 3) …pass book for the inner panel``.
- `DEVICE_TYPES` Duo entry comment (`# The Duo's two integrated displays are
  pixel-identical to four App Store spec pairs … the inner panel needs an
  explicit book/open pose`): change "four App Store spec pairs" → "two App Store
  spec pairs" and "book/open" → "book".

Leave the size allowlist `case` (including the legacy `1179x2556` / `1320x2868`)
**untouched**.

### Verification

#### Automated

- [x] `bash -n scripts/appstore-screenshots.sh` exits 0.
- [x] `scripts/appstore-screenshots.sh --help` prints the full header (first
      line `# App Store Connect screenshots — iPhone 6.3"…`) with no trailing
      code, and contains `2-duo`, `4-watch`, `folded`, `book`.
- [x] `rg -n 'open|landscape|4-duo|5-duo|6-duo|7-duo' scripts/appstore-screenshots.sh`
      returns only intentional matches (none for `--duo-pose open` /
      `duo-*-landscape`).

#### Manual

- [ ] Full default run: `scripts/appstore-screenshots.sh` (hinge folded) exits 0
      with no `!!` lines and prints `every size accepted`.
- [ ] Per language: `1-iphone`=6, `2-duo`=6 (folded only), `3-ipad`=6,
      `4-watch`=4.
- [ ] Then `scripts/appstore-screenshots.sh --duo-pose book iphone-duo` exits 0;
      every `*/2-duo` = 10, `1-iphone`/`3-ipad`/`4-watch` untouched.
- [ ] `--help` output matches the produced tree (`1-iphone / 2-duo / 3-ipad /
      4-watch`, 10-shot Duo).

---

## Testing Checkpoints

- **After Phase 1**: `bash -n` clean; folded Duo run → `*/2-duo`=6, no landscape
  folders, gate green.
- **After Phase 2**: watch run → `*/4-watch`=4 at 416×496; absent-sim run warns
  but still exits with the other classes captured; gate green.
- **After Phase 3**: folded-then-book → `*/2-duo`=10 per language; gate green.
- **After Phase 4**: full default run → all four classes correct, 0 `!!`, exit 0.

No step of `scripts/test.sh` (`make check`) runs this script (`conventions.md`);
the harness's own size + stem gate is the only regression net, so each checkpoint
is the manual run above.

## Notes for the implementer

- This is a **bash** script run under `set -euo pipefail`; `"${arr[@]+"${arr[@]}"}"`
  is the set-`u`-safe empty-array idiom already used in the file — keep it.
- Phase ordering is vertical: each phase is one end-to-end harness run producing
  a spec-correct slice. Do not reorder or flatten.
- The size allowlist is unchanged; do not add or remove pixel pairs.
- No Swift, no new files, no new test target.
