# Task

Fix `scripts/appstore-screenshots.sh` so its output tree and watch captures are
correct: renumber the device folders to `1-iphone, 2-duo, 3-ipad, 4-watch`,
consolidate all iPhone Duo screenshots (portrait and landscape, outer and inner)
into a single numbered folder per language holding 10 shots total, and repair the
watch class so its screenshots actually generate.

The captured assets are the App Store Connect listing images, so folder
names/ordering and accepted pixel pairs must stay spec-correct.
