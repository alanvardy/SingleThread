# Task

Fix `scripts/appstore-screenshots.sh` so the output tree and watch captures are
correct: renumber the device folders to `1-iphone, 2-duo, 3-ipad, 4-watch`,
consolidate all iPhone Duo screenshots (portrait and landscape, outer and inner)
into a single numbered folder per language holding 10 shots total, and repair the
watch class so its screenshots actually generate. The captured assets are the App
Store Connect listing images, so folder names/ordering and Accepted pixel pairs
must stay spec-correct.

## Why LARGE

Matched triggers: UNKNOWNS + DESIGN_SIGN-OFF (+ CONVENTION_RISK) — the watch
screenshots' failure has no diagnosed cause and the consolidated Duo set has
several viable interpretations (which of the current 6-per-variant shots survive
a 10-shot cap, and the single folder's numbering), and the change reworks the
shared output-naming/size-allowlist convention that prior Duo work (VAR-1172, a
LARGE ticket) established.
