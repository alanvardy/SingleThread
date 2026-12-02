# Implementation Summary

Repair of `scripts/appstore-screenshots.sh` in place (no Swift, no new files).
Four phases, one commit each. All four commits pushed to
`origin/alanvardy-var-1188-fix-appstore-screenshots`.

## Commits

| Phase | Commit | Description |
|-------|--------|-------------|
| 1 | `04492f89` | Walking skeleton — one numbering home + Duo `folded` outer 6 |
| 2 | `330ae4af` | Watch class repaired and emitted end to end (`4-watch`) |
| 3 | `7fe720c6` | Duo inner portrait appends into the same `2-duo` (10 total) |
| 4 | `129a2111` | Hardening — docs/`--help` truth + full spec gate |

Each commit touches only `scripts/appstore-screenshots.sh`; `plan.md` and the
`.pi/orksorksorks/` artifacts were never staged.

## Automated Checks

- [x] `bash -n scripts/appstore-screenshots.sh` exits 0 (after every phase).
- [x] Phase 1: `duo_six_shots`, `duo_folder_for_pose`, and the
      `5-duo-outer-landscape` landscape call are all gone from executable code.
- [x] Phase 2: an available `Apple Watch Series 12 (46mm)` simulator resolves
      against the broadened `Apple Watch Series 1[12] \(46mm\)` regex.
- [x] Phase 3: `DUO_INNER_SCREENS` appears in the array definition, the
      `capture_duo` use, and the run gate.
- [x] Phase 4: `--help` prints the full header (first line
      `# App Store Connect screenshots — iPhone 6.3"…`) with no trailing code and
      contains `2-duo`, `4-watch`, `folded`, `book`; the `sed` range is
      `2,168p` (`set -euo pipefail` at 170).
- [x] Phase 4: `rg -n 'open|landscape|4-duo|5-duo|6-duo|7-duo'` returns only
      intentional matches (`--ui-testing-open-*` seams, python `open()`,
      "Apple opens the slot") — no `--duo-pose open`, no `duo-*-landscape`.
- [x] `rg -n 'duo_six_shots|duo_folder_for_pose|5-duo-outer-landscape|duo-inner-landscape'`
      returns nothing after Phase 4.

## Manual Verification Items (from the plan)

- [ ] Phase 1: `scripts/appstore-screenshots.sh --no-build --no-install iphone-duo`
      (hinge folded in DeviceHub.app) exits 0 and prints
      `N screenshots, every size accepted` with no `!!` lines.
- [ ] Phase 1: `ls build/appstore-screenshots/*/2-duo/*.png | wc -l` → 6 per
      language dir; the listing shows exactly
      `1-main-dark.png … 6-no-reminders-dark.png`.
- [ ] Phase 1: no `*-duo-*-landscape*` directory exists
      (`find build/appstore-screenshots -type d -name '*landscape*'` → empty).
- [ ] Phase 1: `sips -g pixelWidth -g pixelHeight` on one `2-duo` shot reports
      `1398 x 2034`.
- [ ] Phase 2: `scripts/appstore-screenshots.sh --no-build --no-install
      watch-series11-46mm` exits 0; each `*/4-watch/` holds exactly
      `1-main.png`, `2-more.png`, `3-all-done.png`, `4-no-reminders.png`.
- [ ] Phase 2: `sips -g pixelWidth -g pixelHeight
      build/appstore-screenshots/1-en/4-watch/1-main.png` reports `416 x 496`;
      the gate prints `every size accepted`, no `!!` lines.
- [ ] Phase 2: absent-sim path — run `scripts/appstore-screenshots.sh
      --no-build --no-install --duo-pose folded iphone-duo
      watch-series11-46mm` with no Series 11/12 46 mm sim available. Expect the
      watch to warn and skip, every `*/2-duo` still holds its 6 shots, and the
      run **exits non-zero at the count gate** (watch stems missing).
- [ ] Phase 3: run `scripts/appstore-screenshots.sh --no-build --no-install
      iphone-duo` (hinge folded), then set the hinge to book and run
      `scripts/appstore-screenshots.sh --no-build --no-install --duo-pose book
      iphone-duo`. Both exit 0; `ls build/appstore-screenshots/*/2-duo/*.png |
      wc -l` → 10 per language; stems are
      `1-main-dark … 10-no-reminders-dark`.
- [ ] Phase 3: book-first run — `rm -rf build/appstore-screenshots` then
      `scripts/appstore-screenshots.sh --no-build --no-install --duo-pose book
      iphone-duo` exits 0 with the 4 inner shots and prints the
      "no outer portrait shots" note (does not fail).
- [ ] Phase 4: full default run `scripts/appstore-screenshots.sh` (hinge
      folded) exits 0 with no `!!` lines and prints `every size accepted`.
- [ ] Phase 4: per language `1-iphone`=6, `2-duo`=6 (folded only), `3-ipad`=6,
      `4-watch`=4.
- [ ] Phase 4: then `scripts/appstore-screenshots.sh --duo-pose book iphone-duo`
      exits 0; every `*/2-duo` = 10, `1-iphone`/`3-ipad`/`4-watch` untouched.
- [ ] Phase 4: `--help` output matches the produced tree
      (`1-iphone / 2-duo / 3-ipad / 4-watch`, 10-shot Duo).

## Observations

- **Phase 1 deviation (resolved in Phase 4):** the Phase 1 automated grep
  `…|5-duo-outer-landscape|duo-inner-landscape` could not return nothing because
  the `── iPhone Duo ──` header table still held the two landscape rows. Those
  rows are Phase 4 Change 2 scope, so Phase 1 was committed with the two
  header-comment matches noted; after Phase 4 the grep is clean. No executable
  code referenced the removed symbols.
- The pre-existing unstaged `DELETEME` deletion was left untouched by every
  phase (it is not part of this plan and must be removed via `git rm DELETEME`
  before the branch merges).
