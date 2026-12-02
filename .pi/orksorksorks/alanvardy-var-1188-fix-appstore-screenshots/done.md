# Done

- **Branch / head SHA**: `alanvardy-var-1188-fix-appstore-screenshots` — review
  fixes at `c99c5061` ("fix(screenshots): correct stale Duo-skip comment and
  guard unset screens"), pushed to origin with `--force-with-lease`. The
  `done.md` commit itself is the head after this file.

- **Mechanical checks**:
  - `bash -n scripts/appstore-screenshots.sh` — clean.
  - `shellcheck -x scripts/appstore-screenshots.sh` — exit 0.
  - `scripts/appstore-screenshots.sh --help` — prints the full header through
    line 168 with no code bleed (`set -euo pipefail` is line 170, so
    `sed -n '2,168p'` is correct).
  - The full `./scripts/test.sh` gate was **not** run: it does not exercise
    `appstore-screenshots.sh` and is unaffected by this shell-only change
    (confirmed against `scripts/test.sh`, `Makefile`, `.github/workflows/ci.yml`).
  - No rebase conflicts; working tree clean.

- **Review outcome**:
  - Single bounded reviewer (fresh context), diff against `main` inlined.
    **No blockers.** One implementation fix and one robustness nit applied:
    1. Corrected the stale `capture_duo` comment (`:784-787`) that claimed a bare
       run "survives" a missing Duo sim — the new count gate now fails the run
       for the missing `2-duo` shots (design decisions 6/8).
    2. Added the unreachable `*) screens=(); return 1 ;;` arm in
       `capture_duo`'s `case "$DUO_POSE"` so `screens` can never be read unset.
  - Optional improvements declined: existence-only count gate (content is not
    verifiable here), stale landscape allowlist pairs (design decision 10 keeps
    them), per-language duplicate `book`-first note, and the `assert_screens`
    global `fail` contract.
  - Accepted known risk (design decision 8, not fixed): `capture_watch`'s
    `|| true` on `simctl install`/`launch` can let a missing/unbuilt watch app
    yield 416×496 home-screen shots that still pass both gates silently.

- **Remaining manual items** (from `plan.md`, need real simulators + DeviceHub):
  - Full default run `scripts/appstore-screenshots.sh` (hinge folded): exit 0,
    no `!!` lines, per language `1-iphone`=6, `2-duo`=6, `3-ipad`=6, `4-watch`=4.
  - Then `scripts/appstore-screenshots.sh --duo-pose book iphone-duo`: every
    `*/2-duo`=10, other classes untouched.
  - Watch shots are 416×496 (`sips -g pixelWidth -g pixelHeight`); absent-sim
    run warns, captures the other classes, and exits non-zero at the count gate.
  - Book-before-folded run exits 0 with the 4 inner shots plus the
    "no outer portrait shots" note.
