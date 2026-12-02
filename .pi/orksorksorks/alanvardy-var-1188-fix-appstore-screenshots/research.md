# Research Findings

Scope: `scripts/appstore-screenshots.sh` (bash, `set -euo pipefail`), its
folder-naming / size-verification conventions, the iPhone Duo capture path,
the watch capture path, and the prior VAR-1172 artifacts.

> Line-number note: the script is ~931 lines on this branch. Researcher
> citations below are from direct reads and are mutually consistent on the
> load-bearing lines (allowlist `:918`, `class_folder` `:264`, `SCREENS`
> `:307`); a few citations disagree with the earlier locator pass (`:122` vs
> `:186` for `OUT`) — treat the ranges as approximate anchors.

## Q1: How is the output directory tree constructed, and how do `language_folder`, `class_folder`, and `duo_folder_for_pose` interact?

### Findings
- Root `OUT=build/appstore-screenshots`, cleared at run start with
  `rm -rf "$OUT"; mkdir -p "$OUT"` (`scripts/appstore-screenshots.sh:865-866`).
- Layout is `<OUT>/<language_folder>/<class-folder>/<name>.png`
  (script header `:121-131`).
- `language_folder` (`:246-256`) maps raw language → numbered dir, driven by
  `LANGUAGES=(en zh-Hans fr de ja es)` (`:258`): `1-en`, `2-zh-Hans`, `3-fr`,
  `4-de`, `5-ja`, `6-es`.
- `class_folder` (`:264-274`) maps three static device labels → numbered dirs:
  `iphone-6.3 → 1-iphone`, `ipad-13 → 2-ipad`,
  `watch-series11-46mm → 3-watch`.
  It deliberately has **no `iphone-duo` arm** (`:273` returns failure);
  Duo folder naming is handled separately (`:267-269` comment).
- `duo_folder_for_pose` (`:288-300`), keyed on `DUO_POSE`
  (default `folded`, `:198`): `folded → 4-duo-outer-portrait`,
  `book → 6-duo-inner-portrait`, `open → 7-duo-inner-landscape`.
  `duo_display_for_pose` (`:277-286`) supplies the same mapping to a
  `simctl --display` id (`folded → 1`, `book|open → 3`).
- `folded` runs additionally write `5-duo-outer-landscape`, hard-coded at the
  `capture_duo` call site (`:789-791`), with **no `duo_folder_for_pose` arm**.
- Full folder-name set produced per language: `1-iphone`, `2-ipad`,
  `3-watch`, `4-duo-outer-portrait`, `5-duo-outer-landscape` (folded only),
  `6-duo-inner-portrait` (book), `7-duo-inner-landscape` (open).
- Run loop (`:895-903`) iterates `DEVICE_TYPES` (`:317-329`) × `CLASSES`
  (default all, `:858-860`) → `capture_class`; the watch is dispatched
  separately (`:904-908`).
- Size-verification glob is exactly three components:
  `for shot in "$OUT"/*/*/*.png` (`:914`).

## Q2: What does the iPhone Duo capture path do end to end?

### Findings
- Routing: `iphone-duo` is in the default class list (`:872`); `capture_class`
  short-circuits it to `capture_duo` (`:681-686`). Device pattern
  `"iphone-duo:iPhone Duo$"` (`:328`); the `$` excludes per-worktree
  `sim-…-iphone-duo` clones (`:325-327`).
- `DUO_POSE` defaults to `folded` (`:198`), set from `--duo-pose`, validated to
  `folded|book|open` (`:368-378`). Hinge posture must be set in DeviceHub.app
  before the run (`:191-197`).
- `capture_duo` (`:746-793`): resolve UDID (empty → warn + `return 0`, does not
  abort, `:749-759`); compute display/folder (`:760-761`); boot/install/
  `grant_reminder_access`/`prepare_wallpaper` (`:767-773`).
- `force_args=(--ui-testing-force-duo-outer)` injected **only when pose is
  `folded`** (`:776-779`) — the inner panel is regular/regular and keeps the
  standard layout.
- Per language: `duo_six_shots "$OUT/$(language_folder "$language")/$folder"
  "$display" "${force_args[@]}"` (`:785-786`); if `folded`, a second
  `duo_six_shots …/5-duo-outer-landscape 1 --ui-testing-force-duo-outer
  --ui-testing-orientation landscape` (`:789-791`). Simulator shut down after
  (`:792`).
- `duo_six_shots` (`:632-664`) `mkdir -p "$dir"` and emits six shots, each
  `shoot "$dir/<n>.png" --display "$screen_id" …`:
  1. `1-main-dark.png` (dark, `--seed "$demo_seed"`)
  2. `2-empty-dark.png` (dark, `--seed "$ALL_DONE_SEED"`)
  3. `3-options-light.png` (light, `--ui-testing-open-settings`)
  4. `4-options-reminder-dark.png` (dark, `--ui-testing-open-settings-reminder`)
  5. `5-main-light.png` (light, `--seed "$demo_seed"`)
  6. `6-no-reminders-dark.png` (dark, `--no-reminders`)
- `shoot` (`:614-630`) consumes an optional `--display <id>`, launches the app
  with extra args, sleeps `$SETTLE`, then
  `simctl io "$UDID" screenshot --mask ignored --display <id> <out>` (`:626-627`).
- All six shots in one `duo_six_shots` invocation share the same `--display`
  target. Counts per language: **folded = 12** (6 outer-portrait + 6
  outer-landscape), **book = 6** (inner-portrait), **open = 6**
  (inner-landscape).
- `--ui-testing-force-duo-outer` is declared at
  `SingleThread/LaunchArgument.swift:32`; `--ui-testing-orientation landscape`
  is a separate seam.

## Q3: How does the watch capture path work, and what would make it produce nothing?

### Findings
- Constants: `WATCH_BUNDLE=app.alanvardy.SingleThread.watchkitapp` (`:178`),
  `WATCH_APP=DerivedData/Build/Products/Debug-watchsimulator/SingleThreadWatch.app`
  (`:179`), `WATCH_CLASS=watch-series11-46mm` (`:184`),
  `WATCH_DEVICE_TYPE='Apple Watch Series 11 \(46mm\)'` (`:185`). Comment
  `:181-183` says 416×496 is the only watch class this app can fill; no size
  fallback.
- Build gating: `watch_requested()` (`:873-881`) checks `WATCH_CLASS` is in
  `CLASSES`; `:889-893` runs `xcodebuild -scheme SingleThreadWatch …`
  (`:890-892`). Dispatch `:904-908` calls `capture_watch "$WATCH_DEVICE_TYPE"`.
- `capture_watch` (`:824-853`): resolve UDID via
  `resolve_udid "$pattern" watchOS` (`:827`); empty → warn + `return 1`
  (`:828-831`); `simctl boot` (`|| true`, `:835`); `simctl bootstatus -b`
  (**unguarded**, `:836`); `simctl install "$WATCH_APP"` (**unconditional**,
  `:837`); per-language `watch_set_language` (`:843`) then four `watch_shot`
  calls (`:844-850`): `1-main.png`, `2-more.png`
  (`--ui-testing-open-action-menu`), `3-all-done.png`
  (`--ui-testing-excluded-list Errands`), `4-no-reminders.png`
  (`--ui-testing-empty`); shutdown (`:852`).
- Output dir per language: `$OUT/$(language_folder "$language")/$(class_folder
  "$WATCH_CLASS")` → `build/appstore-screenshots/<1-en…6-es>/3-watch`
  (`:840`, `class_folder` watch→`3-watch` `:290`).
- `watch_set_language` (`:800-811`): watchOS follows *device* language, so it
  writes `AppleLanguages` / `AppleLocale` via `simctl spawn … defaults write`,
  then `shutdown` (`|| true`), `sleep 2`, `boot` (`|| true`), and an
  **unguarded** `bootstatus -b` (`:810`).
- `watch_shot` (`:813-822`): `terminate … || true` (`:816`), `sleep 1`,
  `launch` (**unguarded**, `:818`), `sleep "$SETTLE"`,
  `simctl io … screenshot --mask ignored "$out"` (`:820`).
- `watch_locale()` (`:231-240`) maps each language to
  `"<AppleLanguages> <AppleLocale>"`; unknown → `return 1`.
- Conditions that yield no watch shots / failure:
  1. Empty UDID — `resolve_udid` prints `""` when no `watchOS` runtime has a
     device whose name matches `Apple Watch Series 11 \(46mm\)` with
     left-anchored `re.match` (`:404-409`); `capture_watch` warns + `return 1`
     (`:828-831`). The bare call at `:907` is not in a condition, so under
     `set -euo pipefail` this terminates the script.
  2. Unguarded `bootstatus -b` after boot (`:836`) or reboot (`:810`).
  3. Unconditional `simctl install` (`:837`) — with `--no-build` and no built
     `WATCH_APP`, the path is missing.
  4. Unguarded `simctl launch` in `watch_shot` (`:818`).
  5. Unknown language → `watch_locale` returns 1, empty `pair` (only if
     `LANGUAGES` extended).
  6. Wrong output size — final gate requires `416x496` (`:911-927`).
  7. Pairing: the script **never** calls `simctl pair`; the header comment
     (`:27-28`) states the watch boots unpaired (pairing would route the app
     through a phone clone).

## Q4: How does the accepted pixel-pair allowlist verification work and what maps to what?

### Findings
- Runs as the final stage, banner `==> verifying sizes` (`:911`), after all
  capture loops; no flag skips it.
- Mechanism (`:913-922`): glob `"$OUT"/*/*/*.png`; per file read dimensions
  with `sips -g pixelWidth -g pixelHeight` piped through
  `tail -2 | tr -dc '0-9\n' | paste -sd x -` → `WIDTHxHEIGHT`; a `case`
  pass-through allowlist accepts, everything else prints
  `!! <path> is <dims>` and sets `fail=1`.
- After the loop, `fail != 0` → `exit 1` (`:924-927`); success prints
  `${count} screenshots, every size accepted` (`:928`).
- Nine accepted pairs (`:918`): `1206x2622`, `1179x2556`, `1320x2868`,
  `2064x2752`, `416x496`, `1398x2034`, `2034x1398`, `2007x2853`, `2853x2007`.
- Producing sources:

  | Pair | Source |
  |---|---|
  | `1206x2622` | iphone-6.3 (iPhone 17, portrait) |
  | `2064x2752` | ipad-13 (iPad Pro 13-inch M5) |
  | `416x496` | watch-series11-46mm (4 watch shots) |
  | `1398x2034` | Duo outer portrait (`folded`, `4-duo-outer-portrait`, display 1) |
  | `2034x1398` | Duo outer landscape (`folded`, `5-duo-outer-landscape`, display 1 + orientation) |
  | `2007x2853` | Duo inner portrait (`book`, `6-duo-inner-portrait`, display 3) |
  | `2853x2007` | Duo inner landscape (`open`, `7-duo-inner-landscape`, display 3) |
  | `1179x2556` | **no producing capture path** in the current `DEVICE_TYPES` — legacy entry |
  | `1320x2868` | **no producing capture path** in the current `DEVICE_TYPES` — legacy entry |
- Watch has a single accepted pair with no fallback (`:151-152`).

## Q5: What conventions did VAR-1172 establish?

### Findings
- Four numbered Duo class folders, each with the same six stems
  (`1-main-dark` … `6-no-reminders-dark`) per language:
  `4-duo-outer-portrait` (folded, display 1), `5-duo-outer-landscape`
  (folded run, display 1), `6-duo-inner-portrait` (book, display 3),
  `7-duo-inner-landscape` (open, display 3) — design.md:60-64, plan.md:27-34.
- Spec pixel pairs: outer portrait `1398×2034`, outer landscape `2034×1398`,
  inner portrait `2007×2853`, inner landscape `2853×2007`
  (design.md:44-50; task.md:9-12). Points: outer `466×678`, inner `669×951`.
- Allowlist was extended incrementally: Phase 1 `1398x2034`, Phase 2
  `2034x1398`, Phase 3 `2007x2853 | 2853x2007`; pre-existing entries were
  `1206x2622 | 1179x2556 | 1320x2868 | 2064x2752 | 416x496`.
- Duo reuses five shared `iphone-duo-<screen>` wallpaper slots
  (`main-dark`, `empty`, `options`, `main-light`, `no-reminders`) — five, not
  six, because `SCREENS` lists `options` twice (plan.md Deviations #2).
- `class_folder` could not emit the two folders a single `folded` run produces,
  so `duo_folder_for_pose` + `duo_display_for_pose` + `duo_six_shots` were
  introduced (plan.md "Deviations" #1).
- Launch-arg seams: `--ui-testing-force-duo-outer`
  (`LaunchArgument.swift` case), `--ui-testing-orientation landscape`
  (`LaunchArgument.orientation` + `orientationValue(in:)`, applied via
  `AppDelegate.applyForcedOrientationIfNeeded()` from
  `applicationDidBecomeActive`).
- VAR-1172 artifacts record line ranges for the *then-730-line* script; current
  line numbers differ (script is ~931 lines now).
- Post-VAR-1172 `done.md` reversals: `iphone-duo` joined the default `CLASSES`;
  `DUO_POSE` defaults to `folded`; `capture_duo`'s missing-sim path warns +
  `return 0`. Two later fixes: reminders TCC prompt
  (`grant_reminder_access`) and landscape shots coming out portrait
  (`AppDelegate.supportedOrientations(...)`).

## Q6: How are device types resolved to UDIDs?

### Findings
- `DEVICE_TYPES` (`:317-329`): `iphone-6.3:iPhone 17$`,
  `ipad-13:iPad Pro 13-inch \(M5\)`, `iphone-duo:iPhone Duo$`; `$` anchors
  exclude Pro/Pro Max/17e and per-worktree clones.
- `WATCH_DEVICE_TYPE='Apple Watch Series 11 \(46mm\)'` (`:185`, single-quoted
  so escapes reach the regex); `WATCH_CLASS=watch-series11-46mm` (`:184`).
- `resolve_udid <devicetype-regex> <runtime-family>` (`:396-415`) pipes
  `xcrun simctl list devices available --json` into `python3`:
  - `pattern.match(device["name"])` — left-anchored `re.match`; end anchoring
    comes only from `$` in the table.
  - Runtime-family filter is a raw **substring**: `if family not in runtime`.
    Callers pass `iOS` (`:687`, `:749`) and `watchOS` (`:827`); `"iOS"` does
    not occur inside `watchOS`, so the families are disjoint by accident.
  - Version = tuple of digit runs from the last dot-segment of the runtime key
    (e.g. `iOS-18-0` → `(18, 0)`); newest wins; prints `""` if none.
- No-match behavior differs by caller: `capture_class` warn + `return 1`
  (`:687-690`); `capture_duo` warn + `return 0` (survives, `:749-756`);
  `capture_watch` warn + `return 1` (`:827-830`).
- Dispatch: main loop splits `label=${entry%%:*}` / `pattern=${entry#*:}`
  (`:895-899`); watch dispatched separately by matching `CLASSES` against
  `WATCH_CLASS` (`:905-909`). Default `CLASSES` when no args:
  `iphone-6.3 ipad-13 watch-series11-46mm iphone-duo` (`:869-871`).

## Cross-Cutting Observations
- The script encodes two independent numbering schemes: a **language** axis
  (`language_folder`, 1-6, App Store localization order) and a **device**
  axis (`class_folder` 1-3 + `duo_folder_for_pose`/hard-coded 4-7). Device
  numbering is fragmented across three functions plus one literal.
- Duo folder numbering (4/5/6/7) is a VAR-1172 addition layered on top of the
  original 1-iphone / 2-ipad / 3-watch triple; the numeric prefix is the sort
  key.
- The size gate glob (`*/*/*.png`) is depth-locked to exactly
  `<language>/<class>/<file>.png` — any change to tree depth silently bypasses
  verification.
- `set -euo pipefail` makes several "`|| true`"-less `simctl` calls latent
  aborts; only the Duo missing-sim path is deliberately non-fatal.
- `--display` ids (`1` outer, `3` inner) are a Simulator multi-display concept
  for the iPhone Duo; device-name regexes are anchored with `$` to dodge
  per-worktree clones.

## Open Areas
- `scripts/run-devices.sh` (device discovery / Duo) was cited by the locator but
  not read in depth; it uses `SIM_WATCH="Apple Watch Series 11 (46mm)"`
  (`:84`) and comments citing `appstore-screenshots.sh:29-31` (`:65`, `:451`).
- No automated test exercises `appstore-screenshots.sh`; only comment
  references exist. Verification is the runtime `sips` size allowlist.
- The exact `iPhone Duo` devicetype name and its `--display` id assignment are
  external Simulator facts, not derivable from the repo.
- Whether `1179x2556` / `1320x2868` should remain in the allowlist has no
  codebase answer.
