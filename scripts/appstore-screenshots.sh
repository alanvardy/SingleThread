#!/usr/bin/env bash
#
# App Store Connect screenshots — iPhone 6.3", iPhone Duo, iPad 13" and Apple
# Watch display classes.
#
# Per language, per display class, this captures (the numeric prefixes put the
# files in the drag-over order the App Store listing wants):
#
#   1-main-dark.png              main reminder card, dark appearance
#   2-empty-dark.png             "All Done" empty state, dark appearance
#   3-options-light.png          root Settings sheet, light appearance
#   4-options-reminder-dark.png  Settings' Reminder subscreen, dark appearance
#   5-main-light.png             main reminder card, light appearance
#   6-no-reminders-dark.png      "No Reminders" empty state, dark appearance
#
# The watch class captures a third, separate set — the watch app has no
# wallpaper, no settings screen, and no `--seed`, so its demo copy comes from the
# watch's own seams in `WatchDemoReminder`:
#
#   1-main.png          reminder card
#   2-more.png          three-action menu — Skip / Reschedule / Delete
#   3-all-done.png      "All Done" (`--ui-testing-excluded-list`)
#   4-no-reminders.png  "No Reminders" (`--ui-testing-empty`)
#
# The menu and the empty states exist only behind seams: the menu needs a tap on
# the Skip button (`--ui-testing-open-action-menu` presents it at launch), and
# `--ui-testing` always seeds a card, so nothing else reaches the empty store.
#
# watchOS follows the *device* language rather than an in-app preference, so
# each language pass writes AppleLanguages/AppleLocale into the watch simulator
# and reboots it — a relaunch alone does not pick the change up. The watch boots
# unpaired; pairing only routes the app through a phone clone.
#
# The options screen is presented by the `--ui-testing-open-settings` launch
# seam (`LaunchArgument.openSettings`), which replays the gear button's action
# at launch — the sheet has no URL scheme or menu command, and `simctl` cannot
# tap, so no other route reaches it. Its Reminder subscreen is reached the same
# way through `--ui-testing-open-settings-reminder`
# (`LaunchArgument.openSettingsReminder`), which seeds the Settings navigation
# path with the Reminder row's destination. Capturing either needs an app build
# that carries the seam; the script rebuilds by default rather than reusing a
# possibly stale .app (pass --no-build to skip).
#
# The main card shows one localized demo reminder — "Teach the cat how to do my
# taxes" and its five translations, in `demo_reminder_seed` below. It travels in
# a --seed payload rather than the app's string catalog: reminder text is user
# content, and cataloging marketing copy would ship it inside the binary and
# put it in front of translators. Two consequences:
#
#   * `-showSwipePrompt NO` is required. A seeded launch resets the first-launch
#     swipe guide back on (UITestingSeed.persistedKeys) and it draws over the
#     card; the argument domain sits above the persistent one, so the flag wins.
#   * The app language is primed by a throwaway --ui-testing launch per language
#     before the seeded captures, because --ui-testing-app-language is read only
#     on the --ui-testing path.
#
# Output: build/appstore-screenshots/<lang>/<device>/<name>.png
#
# Folders are language-major, so every localization of one device sits in a
# single directory, and each language directory carries the App Store's own
# ordering as a numeric prefix (`language_folder` below): 1-en, 2-zh-Hans,
# 3-fr, 4-de, 5-ja, 6-es. The device directory inside it is numbered the same
# way (`class_folder` below) so
# the four display classes sort as
# 1-iphone, 2-duo, 3-ipad, 4-watch. A `folded` Duo run clears the output tree
# first (a fresh pass); a `book` run appends into the existing `2-duo` folders.
#
# The captures are the simulator's native pixels — 1206 x 2622 (6.3") and
# 2064 x 2752 (13") — which are App Store Connect's accepted pairs for those
# slots, so no resize or pad is needed. `--mask ignored` drops the rounded
# device mask that the store does not want.
#
# Language: `--ui-testing-app-language <raw>` persists the app-language
# preference into the App Group, and `AppLocaleState` reads it on the next cold
# launch. Launching with the flag per language (rather than only once) is what
# makes every later capture in that language follow — the preference is not
# cleared by the `--seed` reset (`appLanguage` is absent from
# `UITestingSeed.persistedKeys`).
#
# ── Wallpaper ────────────────────────────────────────────────────────────────
#
# The background photo is not bundled. `backgroundEnabled` defaults to true at a
# 50% fade, and `BackgroundImageStore` shows whatever photo sits at
#
#   <app data container>/Library/Application Support/SingleThread/background.jpg
#
# with a `background.json` sidecar (`photographer`, `fetchedAt`). A `fetchedAt`
# inside 24h makes `refreshIfNeeded()` return early, so a staged photo is never
# overwritten — that is how wallpapers are pinned here.
#
# Wallpapers are keyed by "slot" = <device class>-<screen>, NOT by language, so
# each device/screen pair keeps one fixed photo across all six languages:
#
#   iphone-6.3-main-light    ipad-13-main-light      (own photo: the light
#   iphone-6.3-main-dark     ipad-13-main-dark        appearance composites the
#                                                     photo over white, not black)
#   iphone-6.3-options       ipad-13-options
#   iphone-6.3-empty         ipad-13-empty           ("All Done")
#   iphone-6.3-no-reminders  ipad-13-no-reminders
#
# `iphone-duo` reuses those same five screens under its own `iphone-duo-<screen>`
# slots (see the iPhone Duo section below).
#
# `4-options-reminder-dark` is the same Settings sheet pushed one level in, so
# it stages the `options` photo rather than adding a slot of its own.
#
# The set is COMMITTED — scripts/fixtures/appstore-wallpapers/ holds the fifteen
# photos and manifest.json — so a clone captures the same wallpapers with no
# network and nothing to draw. Override the directory with WALLPAPER_DIR to use
# your own art (the slot file names and manifest shape are all that matter).
#
# To change the set, draw new photos from the API
# (https://vardy.cc/unsplash/random), which keeps any slot already on disk:
#
#   scripts/appstore-screenshots.sh --fetch-wallpapers          # random
#   scripts/appstore-screenshots.sh --wallpaper-url <url>       # one URL, all slots
#   scripts/appstore-screenshots.sh --wallpaper-url ipad-13-main=<url>
#
# Rotate deliberately with --refetch-wallpapers; re-runs are byte-identical
# otherwise. A missing manifest is a hard error, not a cue to fetch: silently
# drawing fresh photos would change the capture set, and the old fallback —
# letting the app download its own single photo — gave every screen the same
# wallpaper while each `stage_slot` threw a FileNotFoundError at the reader.
#
# These are Unsplash photos (the licence permits redistribution; the manifest
# carries each photographer's attribution). Replace them with your own art for a
# permanent store listing.
#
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
#
# Options: --fetch-wallpapers, --refetch-wallpapers, --wallpaper-url,
# --duo-pose, and --no-build / --no-install to reuse an already-built .app and
# an app already installed on the simulator. REPO_ROOT overrides the root
# captures land under.
#
# Usage: scripts/appstore-screenshots.sh [options] [class ...]
#        class: iphone-6.3 | ipad-13 | watch-series11-46mm | iphone-duo
#        (default: every class — both iOS classes, the watch, and iphone-duo at
#         --duo-pose folded; pass --duo-pose book for the inner panel)

set -euo pipefail

cd "${REPO_ROOT:-$(dirname "$0")/..}"

BUNDLE=app.alanvardy.SingleThread
APP=DerivedData/Build/Products/Debug-iphonesimulator/SingleThread.app
DESTINATION='generic/platform=iOS Simulator'
WATCH_BUNDLE=app.alanvardy.SingleThread.watchkitapp
WATCH_APP=DerivedData/Build/Products/Debug-watchsimulator/SingleThreadWatch.app
WATCH_DESTINATION='generic/platform=watchOS Simulator'
# App Store Connect's only Apple Watch class this app can fill: 416 x 496 is the
# 46 mm size, and the deployment target is watchOS 11.0. Series 11 and 12 are
# both 416 x 496, so accept either and let `resolve_udid` pick the newest
# runtime. One size serves every localization — no size fallback.
WATCH_CLASS=watch-series11-46mm
WATCH_DEVICE_TYPE='Apple Watch Series 1[12] \(46mm\)'
# The watch class's four output stems, asserted by the run gate.
WATCH_SCREENS=(1-main 2-more 3-all-done 4-no-reminders)
OUT=build/appstore-screenshots
# Committed, not under build/: a clone gets the same fifteen photos and re-runs
# are reproducible with no network.
WALLPAPER_DIR=${WALLPAPER_DIR:-scripts/fixtures/appstore-wallpapers}
WALLPAPER_API=${WALLPAPER_API:-https://vardy.cc/unsplash/random}
SETTLE=${SETTLE:-6}

# The iPhone Duo's hinge posture. Set it in DeviceHub.app *before* the run, then
# pass the matching --duo-pose: no headless hinge API exists. One pose change
# covers all six languages. `folded` shoots the outer panel (display 1),
# `book` the inner panel (display 3). Defaults to `folded` so a bare run
# includes the Duo's outer variants; pass book for the inner panel.
DUO_POSE=${DUO_POSE:-folded}


# Optional path to one local photo to stage into every slot. Overrides the
# manifest; useful for a marketing photo you hold the rights to.
BACKGROUND_IMAGE=${BACKGROUND_IMAGE:-}

# "All Done" is `listContent == .allDone` — reminders loaded but every one
# filtered out, which an excluded list reaches deterministically.
ALL_DONE_SEED='{"reminders":[{"title":"Buy groceries","notes":"milk","priority":5}],"calendars":["Errands"],"excludedLists":["Errands"]}'

demo_reminder_title () { # $1 = language → localized demo reminder title
  case "$1" in
    en) echo "Teach the cat how to do my taxes" ;;
    de) echo "Der Katze beibringen, meine Steuererklärung zu machen" ;;
    es) echo "Enseñarle al gato a hacer mi declaración de la renta" ;;
    fr) echo "Apprendre au chat à faire ma déclaration d'impôts" ;;
    ja) echo "猫に確定申告のやり方を教える" ;;
    zh-Hans) echo "教猫帮我报税" ;;
    *)
      echo "!! no demo reminder for language '$1'" >&2
      return 1
      ;;
  esac
}

demo_reminder_seed () { # $1 = language → seed JSON holding the localized demo reminder
  # python rather than printf: the French copy carries an apostrophe and every
  # language carries non-ASCII, so the JSON needs real escaping.
  python3 -c 'import json, sys
print(json.dumps({"reminders": [{"title": sys.argv[1], "priority": 5}], "calendars": ["Errands"]}, ensure_ascii=False))' "$(demo_reminder_title "$1")"
}

watch_locale () { # $1 = language → "<AppleLanguages value> <AppleLocale>"
  case "$1" in
    en) echo "en en_US" ;;
    de) echo "de de_DE" ;;
    es) echo "es es_ES" ;;
    fr) echo "fr fr_FR" ;;
    ja) echo "ja ja_JP" ;;
    zh-Hans) echo "zh-Hans zh_CN" ;;
    *) return 1 ;;
  esac
}

# App Store Connect's localization order, with the folder label each language
# writes into: language-major output, ordered exactly as the store lists them.
# `es` ships as "6-es", matching the raw-code style of the other five.
language_folder () { # $1 = language → numbered output directory name
  case "$1" in
    en) echo "1-en" ;;
    zh-Hans) echo "2-zh-Hans" ;;
    fr) echo "3-fr" ;;
    de) echo "4-de" ;;
    ja) echo "5-ja" ;;
    es) echo "6-es" ;;
    *) return 1 ;;
  esac
}

LANGUAGES=(en zh-Hans fr de ja es)

# App Store Connect's device order, mirrored onto the output directory inside
# each language folder. The class labels stay the internal keys (they key the
# committed wallpaper slots, e.g. `iphone-6.3-main-light`), so only the
# directory name is remapped here.
class_folder () { # $1 = class label → numbered output directory name
  case "$1" in
    iphone-6.3) echo "1-iphone" ;;
    iphone-duo) echo "2-duo" ;;
    ipad-13) echo "3-ipad" ;;
    watch-series11-46mm) echo "4-watch" ;;
    *) return 1 ;;
  esac
}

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

# Capture order per device class, as `<wallpaper slot>:<output file stem>`. The
# stems carry a numeric prefix so the listing's drag-over order is the file
# name's sort order; slots stay unprefixed because they key the committed
# wallpaper set (see the wallpaper section above), not the output names.
#
# `options` is staged twice on purpose: `4-options-reminder-dark` is the Reminder
# subscreen of the same sheet, so it shares the sheet's photo.
SCREENS=(
  "main-dark:1-main-dark"
  "empty:2-empty-dark"
  "options:3-options-light"
  "options:4-options-reminder-dark"
  "main-light:5-main-light"
  "no-reminders:6-no-reminders-dark"
)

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

DUO_INNER_SCREENS=(
  "main-dark:7-main-dark"
  "options:8-options-light"
  "main-light:9-main-light"
  "no-reminders:10-no-reminders-dark"
)

# class:simctl devicetype name regex
DEVICE_TYPES=(
  # `iPhone 17` is 6.3" (1206 x 2622) — an accepted App Store iPhone slot. The
  # `$` keeps the pattern off `iPhone 17 Pro` / `iPhone 17 Pro Max` / `iPhone 17e`.
  "iphone-6.3:iPhone 17$"
  "ipad-13:iPad Pro 13-inch \\(M5\\)"
  # The Duo's two integrated displays are pixel-identical to two App Store
  # spec pairs, but the Duo slot is not live in App Store Connect yet, so these
  # are local assets only. The class is in the default list, but a bare run
  # captures just the outer panel (`--duo-pose folded`); the inner panel needs
  # an explicit book pose. `$` keeps the pattern off the per-worktree
  # `sim-…-iphone-duo` clones.
  "iphone-duo:iPhone Duo$"
)

# ── CLI ──────────────────────────────────────────────────────────────────────

FETCH_WALLPAPERS=0
REFETCH_WALLPAPERS=0
BUILD=1
INSTALL=1
WALLPAPER_URLS=()
CLASSES=()

while [ $# -gt 0 ]; do
  case "$1" in
    --fetch-wallpapers)
      FETCH_WALLPAPERS=1
      shift
      ;;
    --refetch-wallpapers)
      FETCH_WALLPAPERS=1
      REFETCH_WALLPAPERS=1
      shift
      ;;
    --wallpaper-url)
      FETCH_WALLPAPERS=1
      WALLPAPER_URLS+=("$2")
      shift 2
      ;;
    --wallpaper-dir)
      WALLPAPER_DIR=$2
      shift 2
      ;;
    --no-build)
      BUILD=0
      shift
      ;;
    --no-install)
      INSTALL=0
      shift
      ;;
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
    -h | --help)
      sed -n '2,168p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    -*)
      echo "!! unknown option: $1" >&2
      exit 2
      ;;
    *)
      CLASSES+=("$1")
      shift
      ;;
  esac
done

MANIFEST=$WALLPAPER_DIR/manifest.json

resolve_udid () { # $1 = device type name regex, $2 = runtime family; newest runtime wins
  xcrun simctl list devices available --json | python3 -c '
import json, re, sys

pattern = re.compile(sys.argv[1])
family = sys.argv[2]
best = None
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if family not in runtime:
        continue
    version = tuple(int(n) for n in re.findall(r"[0-9]+", runtime.rsplit(".", 1)[-1]))
    for device in devices:
        if pattern.match(device["name"]) and (best is None or version > best[0]):
            best = (version, device["udid"])
print(best[1] if best else "")
' "$1" "$2"
}

# ── Wallpapers ───────────────────────────────────────────────────────────────

wallpaper_dir () { # app-private cache directory for the background photo
  local container
  container=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)
  echo "$container/Library/Application Support/SingleThread"
}

slot_names () { # every slot for the device classes in play, as <class>-<screen>
  local entry label screen
  for entry in "${DEVICE_TYPES[@]}"; do
    label=${entry%%:*}
    for screen in "${SCREENS[@]}"; do
      echo "$label-${screen%%:*}"
    done
  done
}

fetch_wallpapers () { # one photo per slot, kept once fetched
  local slots=()
  local slot
  while IFS= read -r slot; do slots+=("$slot"); done < <(slot_names)
  mkdir -p "$WALLPAPER_DIR"
  [ -f "$MANIFEST" ] || echo '{}' >"$MANIFEST"
  python3 - "$MANIFEST" "$WALLPAPER_API" "$REFETCH_WALLPAPERS" "${WALLPAPER_URLS[@]+"${WALLPAPER_URLS[@]}"}" "${slots[@]}" <<'PY'
import datetime, hashlib, json, os, sys, urllib.request

manifest_path, api, refetch, *rest = sys.argv[1:]
slots = [item for item in rest if "=" not in item]
overrides = dict(item.split("=", 1) for item in rest if "=" in item)
directory = os.path.dirname(manifest_path)
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}

# One photo per slot is the whole point, and the random endpoint does repeat
# itself (it served the same John Lee photo to two slots on the first run), so
# every draw is checked against the photos already in play.
REDRAWS = 5


def digest(payload):
    return hashlib.sha256(payload).hexdigest()


def download(url):
    request = urllib.request.Request(url, headers={"User-Agent": "appstore-screenshots"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def draw(url):
    """One photo: the default endpoint is JSON describing it, while an
    explicit --wallpaper-url may already be the image itself."""
    payload = download(url)
    photographer, photographer_url = "SingleThread", None
    try:
        described = json.loads(payload)
        photographer = described.get("photographer", "Unknown")
        photographer_url = described.get("photographer_url")
        payload = download(described["url"])
    except (ValueError, KeyError, TypeError):
        pass
    return payload, photographer, photographer_url


in_play = {}
for other, entry in manifest.items():
    path = os.path.join(directory, entry["file"])
    if os.path.isfile(path):
        in_play[digest(open(path, "rb").read())] = other

for slot in slots:
    target = os.path.join(directory, slot + ".jpg")
    if os.path.exists(target) and slot in manifest and not int(refetch):
        print("    kept {} ({})".format(slot, manifest[slot]["photographer"]))
        continue
    url = overrides.get(slot, overrides.get("*", api))
    pinned = slot in overrides or "*" in overrides
    payload, photographer, photographer_url = draw(url)
    redraws = 0
    while not pinned and in_play.get(digest(payload), slot) != slot and redraws < REDRAWS:
        redraws += 1
        payload, photographer, photographer_url = draw(url)
    clash = in_play.get(digest(payload))
    if clash and clash != slot:
        print("    !! {} still duplicates {} after {} redraws".format(slot, clash, redraws))
    with open(target, "wb") as handle:
        handle.write(payload)
    in_play[digest(payload)] = slot
    if redraws:
        print("    redrew {} {}x to avoid a duplicate".format(slot, redraws))
    manifest[slot] = {
        "file": os.path.basename(target),
        "source": url,
        "photographer": photographer,
        "photographerURL": photographer_url,
        "fetchedAt": datetime.datetime.now(datetime.timezone.utc).strftime(
            "%Y-%m-%dT%H:%M:%SZ"
        ),
    }
    print("    fetched {} -> {} ({} bytes)".format(slot, photographer, len(payload)))

json.dump(manifest, open(manifest_path, "w"), indent=2, sort_keys=True)
PY
  echo "    manifest: $MANIFEST"
}

stage_slot () { # $1 = class, $2 = screen — pin that slot's photo into the app
  local slot="$1-$2" dir
  # Guarded in bash: the python below opens the manifest directly, so a missing
  # one surfaces as a FileNotFoundError traceback instead of a useful message.
  if [ ! -f "$MANIFEST" ]; then
    echo "!! no wallpaper manifest at $MANIFEST — every screen would keep one photo" >&2
    return 1
  fi
  dir=$(wallpaper_dir)
  mkdir -p "$dir"
  python3 - "$MANIFEST" "$slot" "$dir" <<'PY'
import datetime, json, os, shutil, sys

manifest_path, slot, target_dir = sys.argv[1:4]
entry = json.load(open(manifest_path)).get(slot)
if not entry:
    sys.exit(3)
source = os.path.join(os.path.dirname(manifest_path), entry["file"])
if not os.path.isfile(source):
    sys.exit(4)
shutil.copyfile(source, os.path.join(target_dir, "background.jpg"))
metadata = {
    "photographer": entry["photographer"],
    "fetchedAt": datetime.datetime.now(datetime.timezone.utc).strftime(
        "%Y-%m-%dT%H:%M:%SZ"
    ),
}
if entry.get("photographerURL"):
    metadata["photographerURL"] = entry["photographerURL"]
json.dump(metadata, open(os.path.join(target_dir, "background.json"), "w"))
PY
  echo "    wallpaper: $slot"
}

stage_single_wallpaper () { # BACKGROUND_IMAGE into every slot
  local dir
  dir=$(wallpaper_dir)
  mkdir -p "$dir"
  cp "$BACKGROUND_IMAGE" "$dir/background.jpg"
  python3 - "$dir/background.json" <<'PY'
import datetime, json, sys

now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
json.dump({"photographer": "SingleThread", "fetchedAt": now}, open(sys.argv[1], "w"))
PY
  echo "    staged $(basename "$BACKGROUND_IMAGE")"
}

prepare_wallpaper () { # never capture before a fresh photo is on disk
  local slot missing=0
  if [ -n "$BACKGROUND_IMAGE" ]; then
    stage_single_wallpaper
    return
  fi
  # The manifest is committed, so its absence means a broken checkout or a
  # WALLPAPER_DIR pointed somewhere else — never a cue to draw fresh photos,
  # which would silently change the capture set.
  if [ ! -f "$MANIFEST" ]; then
    echo "!! no wallpaper manifest at $MANIFEST" >&2
    echo "   restore it (git checkout -- $(dirname "$MANIFEST")) or draw a new set with --fetch-wallpapers" >&2
    return 1
  fi

  {
    for screen in "${SCREENS[@]}"; do
      slot="$LABEL-${screen%%:*}"
      if ! python3 -c '
import json, os, sys

manifest_path, slot = sys.argv[1:3]
try:
    entry = json.load(open(manifest_path))[slot]
except Exception:
    sys.exit(1)
sys.exit(0 if os.path.isfile(os.path.join(os.path.dirname(manifest_path), entry["file"])) else 1)
' "$MANIFEST" "$slot"; then
        missing=1
      fi
    done
  }
  if [ "$missing" -eq 1 ]; then
    echo "!! some $LABEL wallpaper slots are missing — rerun --fetch-wallpapers" >&2
    return 1
  fi
}

# ── Capture ──────────────────────────────────────────────────────────────────

prime_language () { # $1 = language — --ui-testing-app-language lands only on the --ui-testing path
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" "$BUNDLE" --ui-testing --ui-testing-noop-settle \
    --ui-testing-app-language "$1" >/dev/null
  sleep 2
}

shoot () { # $1 = output path, then optional `--display <id>`, rest = launch arguments
  local out=$1
  shift
  local display=()
  if [ "${1:-}" = "--display" ]; then
    display=(--display "$2")
    shift 2
  fi
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  sleep 1
  xcrun simctl launch "$UDID" "$BUNDLE" "$@" >/dev/null
  sleep "$SETTLE"
  xcrun simctl io "$UDID" screenshot --mask ignored \
    "${display[@]+"${display[@]}"}" "$out" >/dev/null
  echo "    $(basename "$(dirname "$out")")/$(basename "$out")"
}

# Pins the simulator's appearance and waits for the read-back to agree.
#
# A freshly booted simulator can drop the first `simctl ui appearance` switch
# while SpringBoard settles: the app then launches into the stale style and the
# run's very first capture comes out light (`1-en/1-iphone/1-main-dark`), while
# every later shot is correct because the switch is no longer the first after
# boot. Setting the appearance once after boot — before any app launch — absorbs
# that first switch so each per-shot switch lands deterministically.
set_appearance () { # $1 = light|dark
  local wanted=$1 current tries=0
  while :; do
    xcrun simctl ui "$UDID" appearance "$wanted" >/dev/null
    current=$(xcrun simctl ui "$UDID" appearance 2>/dev/null || echo unknown)
    if [ "$current" = "$wanted" ]; then
      return 0
    fi
    tries=$((tries + 1))
    if [ "$tries" -ge 5 ]; then
      echo "!! appearance is '$current', wanted '$wanted' on $UDID" >&2
      return 1
    fi
    sleep 1
  done
}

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
        set_appearance dark
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --seed "$demo_seed" --ui-testing-noop-settle -showSwipePrompt NO
        ;;
      empty-dark)
        set_appearance dark
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --seed "$ALL_DONE_SEED"
        ;;
      options-light)
        set_appearance light
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --ui-testing --ui-testing-noop-settle --ui-testing-app-language "$language" \
          --ui-testing-open-settings
        ;;
      options-reminder-dark)
        set_appearance dark
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --ui-testing --ui-testing-noop-settle --ui-testing-app-language "$language" \
          --ui-testing-open-settings-reminder
        ;;
      main-light)
        set_appearance light
        shoot "$out" --display "$screen_id" "${force[@]+"${force[@]}"}" \
          --seed "$demo_seed" --ui-testing-noop-settle -showSwipePrompt NO
        ;;
      no-reminders-dark)
        set_appearance dark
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

# EventKit's reminder prompt is a one-shot system alert: left unanswered it stays
# on SpringBoard and bleeds into every later shot, and the harness has no tap
# command to dismiss it. Grant access up front so the prompt is never raised.
# Idempotent; harmless for the `--seed` shots that run on an in-memory store.
grant_reminder_access () { # $1 = simulator UDID
  xcrun simctl privacy "$1" grant reminders "$BUNDLE" >/dev/null 2>&1 || true
}

capture_class () { # $1 = class label, $2 = device type regex
  local label=$1
  local pattern=$2
  if [ "$label" = iphone-duo ]; then
    capture_duo "$pattern"
    return
  fi
  local udid dir
  udid=$(resolve_udid "$pattern" iOS)
  if [ -z "$udid" ]; then
    echo "!! no available simulator for '$pattern' — skipping $label" >&2
    return 1
  fi

  echo "==> $label ($pattern)"
  UDID=$udid
  LABEL=$label
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  if [ "$INSTALL" -eq 1 ]; then
    xcrun simctl install "$UDID" "$APP"
  fi
  grant_reminder_access "$UDID"
  prepare_wallpaper

  # Absorb the first appearance switch after boot before any app launch; a
  # dropped switch here is what left `1-main-dark` light (see set_appearance).
  set_appearance dark

  for language in "${LANGUAGES[@]}"; do
    dir="$OUT/$(language_folder "$language")/$(class_folder "$label")"
    mkdir -p "$dir"
    echo "  -> $language"
    demo_seed=$(demo_reminder_seed "$language")
    prime_language "$language"

    # Capture order follows the file-name prefixes in SCREENS, so appearance is
    # set explicitly before each shot rather than once per language.
    set_appearance dark
    stage_slot "$label" main-dark
    shoot "$dir/1-main-dark.png" \
      --seed "$demo_seed" --ui-testing-noop-settle -showSwipePrompt NO

    stage_slot "$label" empty
    shoot "$dir/2-empty-dark.png" --seed "$ALL_DONE_SEED"

    set_appearance light
    stage_slot "$label" options
    shoot "$dir/3-options-light.png" \
      --ui-testing --ui-testing-noop-settle --ui-testing-app-language "$language" \
      --ui-testing-open-settings

    set_appearance dark
    stage_slot "$label" options
    shoot "$dir/4-options-reminder-dark.png" \
      --ui-testing --ui-testing-noop-settle --ui-testing-app-language "$language" \
      --ui-testing-open-settings-reminder

    set_appearance light
    stage_slot "$label" main-light
    shoot "$dir/5-main-light.png" \
      --seed "$demo_seed" --ui-testing-noop-settle -showSwipePrompt NO

    set_appearance dark
    stage_slot "$label" no-reminders
    shoot "$dir/6-no-reminders-dark.png" --no-reminders
  done

  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
}

capture_duo () { # $1 = device type regex; pose taken from $DUO_POSE
  local pattern=$1
  local udid display folder screens
  udid=$(resolve_udid "$pattern" iOS)
  if [ -z "$udid" ]; then
    # iphone-duo is in the default class list, so a bare run warns and skips the
    # Duo rather than aborting mid-capture (the iPhone19,4 runtime is not on
    # every machine). The phone/iPad/watch captures still complete, but the count
    # gate then fails the run for the missing `2-duo` shots.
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

  # Absorb the first appearance switch after boot before any app launch (see
  # set_appearance) — the Duo shares the same first-shot exposure as the phone.
  set_appearance dark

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
    *)
      # Unreachable: `duo_display_for_pose` rejects any other pose first. Keeps
      # `screens` from being read unset if that ever changes.
      screens=()
      return 1
      ;;
  esac

  for language in "${LANGUAGES[@]}"; do
    echo "  -> $language"
    demo_seed=$(demo_reminder_seed "$language")
    prime_language "$language"
    duo_shots "$OUT/$(language_folder "$language")/$folder" "$display" "${screens[@]}"
  done

  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
}

# ── Watch ────────────────────────────────────────────────────────────────────

watch_set_language () { # watchOS reads the device language, so a reboot applies it
  local pair languages locale
  pair=$(watch_locale "$1")
  languages=${pair%% *}
  locale=${pair##* }
  xcrun simctl spawn "$UDID" defaults write -g AppleLanguages -array "$languages"
  xcrun simctl spawn "$UDID" defaults write -g AppleLocale -string "$locale"
  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
  sleep 2
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null || true
}

watch_shot () { # $1 = output path, rest = watch launch arguments
  local out=$1
  shift
  xcrun simctl terminate "$UDID" "$WATCH_BUNDLE" >/dev/null 2>&1 || true
  sleep 1
  xcrun simctl launch "$UDID" "$WATCH_BUNDLE" "$@" >/dev/null || true
  sleep "$SETTLE"
  xcrun simctl io "$UDID" screenshot --mask ignored "$out" >/dev/null
  echo "    $(basename "$(dirname "$out")")/$(basename "$out")"
}

capture_watch () { # $1 = device type regex
  local pattern=$1
  local udid dir language
  udid=$(resolve_udid "$pattern" watchOS)
  if [ -z "$udid" ]; then
    echo "!! no available simulator for '$pattern' — skipping $WATCH_CLASS" >&2
    return 0
  fi

  echo "==> $WATCH_CLASS ($pattern)"
  UDID=$udid
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null || true
  xcrun simctl install "$UDID" "$WATCH_APP" || true

  for language in "${LANGUAGES[@]}"; do
    dir="$OUT/$(language_folder "$language")/$(class_folder "$WATCH_CLASS")"
    mkdir -p "$dir"
    echo "  -> $language"
    watch_set_language "$language"
    watch_shot "$dir/1-main.png" --ui-testing \
      --ui-testing-title "$(demo_reminder_title "$language")" --ui-testing-notes ""
    watch_shot "$dir/2-more.png" --ui-testing \
      --ui-testing-title "$(demo_reminder_title "$language")" --ui-testing-notes "" \
      --ui-testing-open-action-menu
    watch_shot "$dir/3-all-done.png" --ui-testing --ui-testing-excluded-list Errands
    watch_shot "$dir/4-no-reminders.png" --ui-testing --ui-testing-empty
  done

  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
}

# ── Run ──────────────────────────────────────────────────────────────────────

if [ ${#CLASSES[@]} -eq 0 ]; then
  CLASSES=(iphone-6.3 ipad-13 watch-series11-46mm iphone-duo)
fi

# A `folded` run is a fresh pass: clear the tree so stale PNGs cannot sit beside
# (or be swept into the size check with) the fresh captures. A `book` run is the
# second half of a two-pose Duo pass and appends into the existing `2-duo`
# folders, so it clears nothing.
if [ "$DUO_POSE" = folded ]; then
  rm -rf "$OUT"
fi
mkdir -p "$OUT"

if [ "$FETCH_WALLPAPERS" -eq 1 ]; then
  echo "==> wallpapers"
  fetch_wallpapers
fi

watch_requested () {
  local wanted
  for wanted in "${CLASSES[@]}"; do
    if [ "$wanted" = "$WATCH_CLASS" ]; then
      return 0
    fi
  done
  return 1
}

if [ "$BUILD" -eq 1 ] && [ "$INSTALL" -eq 1 ]; then
  echo "==> building $APP"
  xcodebuild -scheme SingleThread -configuration Debug \
    -destination "$DESTINATION" -derivedDataPath DerivedData build >/dev/null
fi

if [ "$BUILD" -eq 1 ] && watch_requested; then
  echo "==> building $WATCH_APP"
  xcodebuild -scheme SingleThreadWatch -configuration Debug \
    -destination "$WATCH_DESTINATION" -derivedDataPath DerivedData build >/dev/null
fi

for entry in "${DEVICE_TYPES[@]}"; do
  label=${entry%%:*}
  pattern=${entry#*:}
  for wanted in "${CLASSES[@]}"; do
    if [ "$wanted" = "$label" ]; then
      capture_class "$label" "$pattern"
    fi
  done
done

for wanted in "${CLASSES[@]}"; do
  if [ "$wanted" = "$WATCH_CLASS" ]; then
    capture_watch "$WATCH_DEVICE_TYPE"
  fi
done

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

echo "==> verifying sizes"
fail=0
count=0
for shot in "$OUT"/*/*/*.png; do
  count=$((count + 1))
  dims=$(sips -g pixelWidth -g pixelHeight "$shot" | tail -2 | tr -dc '0-9\n' | paste -sd x -)
  case "$dims" in
    1206x2622 | 1179x2556 | 1320x2868 | 2064x2752 | 416x496 | 1398x2034 | 2034x1398 | 2007x2853 | 2853x2007) ;;
    *)
      echo "!! ${shot} is ${dims}" >&2
      fail=1
      ;;
  esac
done
if [ "$fail" -ne 0 ]; then
  echo "!! some screenshots are not an App Store Connect-accepted size" >&2
  exit 1
fi

echo "==> verifying counts"
for language in "${LANGUAGES[@]}"; do
  language_dir="$OUT/$(language_folder "$language")"
  for wanted in "${CLASSES[@]}"; do
    case "$wanted" in
      iphone-6.3 | ipad-13)
        assert_screens "$language_dir/$(class_folder "$wanted")" "${SCREENS[@]}"
        ;;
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
      watch-series11-46mm)
        assert_screens "$language_dir/$(class_folder watch-series11-46mm)" "${WATCH_SCREENS[@]}"
        ;;
    esac
  done
done
if [ "$fail" -ne 0 ]; then
  echo "!! the output tree is missing expected screenshots" >&2
  exit 1
fi

echo "    ${count} screenshots, every size accepted"

echo "==> done: $OUT"
