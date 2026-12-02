# Research Questions

## Context
Focus on `scripts/appstore-screenshots.sh` (a ~931-line fish/bash screenshot
harness), the folder-naming and size-verification conventions it implements,
the iPhone Duo capture path (outer/inner, portrait/landscape displays), the
watch capture path, and the prior VAR-1172 artifacts that established the
current conventions. Also consider `scripts/run-devices.sh` and any
documentation of the screenshot output layout.

## Questions
1. How is the screenshot output directory tree currently constructed — how do
   `language_folder`, `class_folder`, and `duo_folder_for_pose` interact, what
   names/numbers do they produce, and how does the run loop consume them?

2. What does the iPhone Duo capture path do end to end — how do `capture_duo`,
   `duo_six_shots`, and the display/pose mapping work, how many screenshots per
   language result, and into which folders do portrait vs landscape and outer vs
   inner shots land?

3. How does the watch capture path work end to end — device-type resolution,
   boot/install/launch, language setting, and shot loop — and what conditions
   would cause it to produce no screenshots or fail?

4. How does the accepted pixel-pair allowlist verification work, where is it
   enforced, and which device/display captures map to which pixel pairs?

5. What conventions did the prior VAR-1172 work establish for screenshot
   folders, output naming, and the size gate, and what do its design/conventions
   artifacts record?

6. How are device types resolved to UDIDs — `DEVICE_TYPES`, `WATCH_DEVICE_TYPE`,
   `resolve_udid`, and runtime-family filtering — and what naming/regex
   assumptions do they encode?
