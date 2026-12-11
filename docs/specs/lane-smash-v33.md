# Lane Smash revision 33 — number-only Power Burst display

Date: 2026-12-11. Signed release: **40 /1.2.0-lane-smash.33**.

## Change

The motorcycle's Power Burst display is now **only the animated percentage**. The bounded 300% bar, scale ticks, title, instructions and duplicate point total are removed. A compact rounded translucent backing remains behind the number for readability. Top-of-screen guidance and the existing completion score effect remain.

The display has **no cap at 300%, 600% or 900%**. It reads the same uncapped authoritative percentage and proportional score introduced in [revision 32](lane-smash-v32.md). Colors now progress from cyan at 0 through mint at 100, amber at 200, violet at 300, periwinkle at 450, ice at 600 and white at 900+. Reaching the final color does not limit the number or points.

## Presentation

- Reuse the existing score-effects pattern: tabular digits, a subtle colored halo, dark outline and smooth count-up, with the bounded beside-bike anchor. Add a rounded `#07121e` backing at 76% opacity, 28-px corner radii, a 1-px border tinted to the number and a restrained shadow.
- Reject simply extending the old bar to 600%, because a full bar would still suggest a maximum that does not exist.
- Placement bounds are 280 ×180 stage pixels. Text begins at 100 px and shrinks to fit large values, reserving width for the maximum finish pop and outline. The rounded backing stays steady during the number pop.
- Keep the existing 14/s rise easing, 0.18 s final settle, success-only 8–18% pop/arc, 1.35 s result hold and fade.
- Under-100% finishes turn red and do not play a success pop. Reduced motion still disables pop/arc.
- No added viewport, mesh, shader pass or per-frame scene nodes. Removing the bar also removes its fill-segment drawing.

## Compatibility

Course **20**, generator **16**, scoring **17**, envelope **1**, Room **11**. No track or scoring changes and no new reset. Percentage/points above 600% already worked in the rules; this change makes the display match that behavior. Existing snapshots, scores, ghosts, preferences and sensor handling remain unchanged.

## Verification

- **11 focused Godot tests passed**, covering burst boundaries, proportional uncapped rewards, 900% number completion, failure/success animation, Reduced motion, placement and existing beside-bike gauges.
- Silent production-render capture uses actual 90-rpm input at 90/450/900/1350 W: final **60% /0 points**, **300% /15,120**, **600% /30,240**, **900% /45,360** for the six-road-second fixture. These high-wattage values are display stress-test inputs, not recommended exercise targets. Captures include live intermediate colors and final success/failure frames.
- The previous revision's 232 complete-track audits continue to cover the unchanged generator/rules; this visual-only change does not rerun them or claim new full-course coverage.
- Signed `assembleNeonReal` and `lintNeonReal` passed (zero lint errors). The extracted APK game pack matches the generated pack byte-for-byte; its smoke check confirms the compact number display, rounded backing, extended color range and unchanged course/scoring contracts.

## Build and installation

Signed **40 /1.2.0-lane-smash.33**, package `dev.digitalducktape.openride.neon`, real sensors, Auto graphics. Implementation commit `ec3126717026e9e165c07e866656b46cb7a0780a` was pushed to `kbokarius/OpenRide`, branch `feat/lane-smash-visual-makeover`, before installation.

| Artifact | Verification |
| --- | --- |
| APK | `openride-neon-40.apk`, 204,462,025 bytes |
| APK SHA-256 | `8bd7cacbe1882916b0847c225b430dcb2aa4183521c3554f735721eec244baaf` |
| Game pack SHA-256 | `0ddd6323d5e3ad4f40bcbc281bb693623a4b7dd4ee8d6171c5941af24a29a992` |
| Signing certificate SHA-256 | `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773` |

Pre-install check: Peloton was at its idle track selector, with no active ride. A private backup was saved. Installed over paired Wi-Fi with `adb install -r` on **2026-12-11 at 09:12:30 Pacific**. Device reports build **40 /1.2.0-lane-smash.33**. UID 10005 and the original first-install time are unchanged.

A fresh post-launch backup exported at 17:12:47 UTC exactly preserves all pre-install arrays: 1 profile, 21 rides, 16,612 samples, 0 legacy game-result rows and 1 completed Lane Smash attempt with its score/ghost. No reset ran. Startup logs show no fatal exception, native crash, ANR, script or parse error. Lane Smash was restarted and left open with **Bike connected · ready**; no ride was started for verification. Screenshots, backups, APK and logs remain local/private outside Git.
