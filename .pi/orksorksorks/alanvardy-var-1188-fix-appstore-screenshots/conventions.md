# Project Conventions (research appendix)

Shared factual appendix for Design / Structure / Plan. Dense anchors, not prose.
Repo: `SingleThread` (git worktree `alanvardy-var-1188-fix-appstore-screenshots`).

## Canonical commands

| Command | What it does | Source |
|---|---|---|
| `make build` | `xcodebuild -scheme SingleThread … build-for-testing` | `Makefile:37-38` |
| `make test` | `./scripts/test.sh --unit-only` | `Makefile:98-99` |
| `make ui-test` | `./scripts/test.sh --ui-only` | `Makefile:101-102` |
| `make watch-build` | watch app build (`WATCH_SIM=generic/platform=watchOS Simulator`) | `Makefile:40-41` |
| `make watch-test` | watch unit tests (`SingleThreadWatchTests`) | `Makefile:115-121` |
| `make watch-ui-test` | watch UI tests (`SingleThreadWatchUITests`) | `Makefile:107-113` |
| `make mac-build` / `make mac-test` | macOS build / `SingleThreadTests` on macOS | `Makefile:43-47` |
| `make lint` | `swiftformat --lint …` + `swiftlint lint --strict` | `Makefile:129-131` |
| `make format` | `swiftformat …` + `swiftlint --fix` | `Makefile:133-135` |
| `make periphery` | `periphery scan --strict -- -destination "$SIM"` | `Makefile:137-138` |
| `make check` | `./scripts/test.sh` (full pipeline) | `Makefile:123-124` |
| `./scripts/test.sh` | full CI-identical gate | `scripts/test.sh:80-83` |
| `./scripts/test.sh --unit-only` | format, lint, warning-check, build, Periphery, macOS unit tests | `scripts/test.sh:222-349` |
| `./scripts/test.sh --ui-only` | iOS UI build + UI tests only | `scripts/test.sh:357-371` |
| `scripts/test-one.sh <Target/Suite/case> [timeout]` | bounded single test; exits non-zero on zero-match | `scripts/test-one.sh:10-73` |
| `make simverify` | boots iPhone 17, cold-launch UI regression | `Makefile:104-105` |

### Destination pinning
- Precedence: explicit `SIM=` > this worktree's `.simulator_id` >
  `platform=iOS Simulator,name=iPhone 17` (`Makefile:1-5`,
  `scripts/test.sh:54-74`, `scripts/test-one.sh:17-24`).
- Worktree sim id file: `.simulator_id` = `8EFFF211-680C-4D61-AD21-7ED60CCA1F9E`
  (this checkout).
- Watch UI tests need a concrete **unpaired** watch pinned by UDID:
  `WATCH_TEST_SIM='platform=watchOS Simulator,id=<udid>'` (`Makefile:11-22`,
  `scripts/test.sh:255-265`).

## Test-suite inventory

All unit tests use **Swift Testing** (`import Testing`, `@Test`); UI tests use
XCTest. **Unit-test names must not start with `test`** (SwiftFormat strips the
prefix).

| Target / path | Platform | Covers |
|---|---|---|
| `SingleThreadTests/` (Swift Testing) | macOS + iOS simulator | app domain/model. Notable: `DuoDisplayTests.swift`, `DuoOuterPortraitTests.swift`, `AppDelegateTests.swift`, `LaunchArgumentTests.swift`, `OrientationPreferenceTests.swift`, `UITestingSeedTests.swift`, `LocalizationTests.swift`, `AppGroupTests.swift` |
| `SingleThreadUITests/SingleThreadUITests.swift` | iOS simulator (XCTest) | end-to-end flows + `performAccessibilityAudit` |
| `SingleThreadWatchTests/` (Swift Testing) | watchOS | watch view models, sync, demo reminders, skip button |
| `SingleThreadWatchUITests/SingleThreadWatchUITests.swift` | watchOS (XCTest) | watch accessibility audit |
| `scripts/tests/warning-check/` | shell | the warning-checker's own fixtures; runs early in `test.sh` (`scripts/test.sh:236-237`) |

- Relevant seams for screenshot work: `--ui-testing-force-duo-outer`,
  `--ui-testing-orientation landscape`, `--ui-testing`, `--ui-testing-empty`,
  `--ui-testing-open-settings[-reminder]`, `--ui-testing-excluded-list`,
  `--seed '<json>'`, `--no-reminders` (used by `duo_six_shots`/`watch_shot`).
- **No test exercises `scripts/appstore-screenshots.sh`** — verification is the
  runtime `sips` size allowlist only (`research.md` Q4). `scripts/test-run-devices.sh`
  covers `run-devices.sh` only.

## Build / verify gotchas
- **Warning gate**: any source-located compiler warning (`<path>:<line>:<col>: warning:`)
  fails the gate; allowlist in `scripts/xcodebuild-warnings.allow`; checker in
  `scripts/check-warnings.sh` (`scripts/test.sh:237`). `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES`.
- **Every `xcodebuild` must be wrapped** through `run_xcodebuild <log> …`
  (`scripts/test.sh:126-138` self-check).
- **One xcodebuild test process at a time**; on `Busy`/`RequestDenied` shut down
  sims and kill orphaned `xcodebuild`/`xctest` (AGENTS.md; `simulator-pairing` skill).
- **Periphery** reads a stale build index after branch switches — clean
  `DerivedData/` first; `make periphery` uses `--skip-build --index-store-path`
  in the gate (`scripts/test.sh:279`).
- **Formatting exclusions**: `SingleThreadUITests` is excluded from SwiftFormat;
  watch UI tests are not (AGENTS.md).
- **CI** (`xcode-27` image, GitHub): jobs `unit-tests` (matrix of devices),
  `ui-tests-smoke`, `mac-tests`, `lint`, watch build, `watch-ui-tests`,
  `secret-scan` (`.github/workflows/ci.yml:15-362`).

## App Store screenshot harness facts (this ticket's surface)
- Script: `scripts/appstore-screenshots.sh` (~931 lines, bash,
  `set -euo pipefail`). Root output `build/appstore-screenshots`.
- Tree: `<language_folder>/<class-folder>/<name>.png`, language dirs
  `1-en … 6-es`, class dirs `1-iphone / 2-ipad / 3-watch` + Duo dirs
  `4-duo-outer-portrait`, `5-duo-outer-landscape`, `6-duo-inner-portrait`,
  `7-duo-inner-landscape`.
- Size gate: `for shot in "$OUT"/*/*/*.png` (`:914`); `sips` dims; allowlist
  `case` at `:918`; mismatch → `exit 1` (`:924-927`).
- No CI job runs this script; it is a manual/local asset generator.
