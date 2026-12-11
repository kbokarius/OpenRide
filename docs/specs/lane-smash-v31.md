# Lane Smash revision 31 — staggered Power Burst density

## Request and behavior

Every duration has 25 named tracks staggered through **Standard 1×**, **Boosted 2×**, and **Supercharged 4×**, relative to generator 14's original burst counts. Named track index modulo three assigns 9 Standard, 8 Boosted and 8 Supercharged tracks in each duration. A random course uses its stored seed modulo three, independently of the theme/background selections. Reopening the same ID reproduces the same density, layout and scoring fingerprint.

| Duration | Standard: bursts / sections (%) | Boosted: bursts / sections (%) | Supercharged: bursts / sections (%) |
| --- | --- | --- | --- |
| 10 min | 6 / 35 (17.1%) | 12 / 38 (31.6%) | 24 / 42 (57.1%) |
| 15 min | 10 / 52 (19.2%) | 20 / 57 (35.1%) | 40 / 68 (58.8%) |
| 20 min | 13 / 68 (19.1%) | 26 / 75 (34.7%) | 52 / 88 (59.1%) |
| 30 min | 20 / 105 (19.0%) | 40 / 115 (34.8%) | 80 / 134 (59.7%) |

These are **authored full-course section counts, not time percentages or guaranteed encounters**. Totals include warm-up and easier Collect recovery sections. Incoming Fire dynamically replaces work groups; its 3/5/6/10 scheduled zones are not added to these denominators. Cadence, attack handoffs and the active-time cooldown determine how much road is reached.

For 20 minutes, Standard has 34 Collect / 21 Pedal Speed / 13 burst sections; Boosted has 34 / 15 / 26; Supercharged has 26 / 10 / 52. Collect totals include warm-up/recovery.

## Authoring contract

`LaneSmashCatalog._work_plan` builds section kinds and lengths once; generation and the lane-order balancer consume that same plan. Standard retains generator-14 counts and the 2/2/3 section rotation. Boosted retains generator-15 counts and its 2/3/3 rotation. Supercharged uses 8/13/17/26 complete work/recovery groups for 10/15/20/30 minutes. Each has one full Collect or Pedal Speed section plus three or four bursts, followed by a complete lower-lane recovery.

- Warm-up remains ten road-seconds of Collect in lane 1 and ten of Pedal Speed in lane 2, with the existing approaches.
- All work stays in lanes 3–6. Every recovery is a full 15-road-second Collect in lane 2 or 3, below both neighboring work groups.
- Collect/Pedal Speed stay at least ten road-seconds. Bursts stay five to seven road-seconds. Same-lane separators stay two road-seconds; lane-change approaches stay nine, with no jump over three lanes.
- Supercharged groups with four bursts use five seconds per burst. Extra duration is distributed across the three-burst groups, keeping the longest start-to-next-lane interval below 50 road-seconds and leaving a 20-road-second authored tail. Runtime cooldown still begins near the final active minute after honoring committed content.
- All density levels preserve full-section previews, meters, scoring completions and bomb replacement/recovery behavior.
- Effort budgets are balanced **within a duration and density**. Density levels deliberately have different exercise mixes and scoring opportunities; no cross-level point normalization was added.

Course validation requires integer `powerBurstLevel` (0–2), an accurate integer `powerBurstCount`, matching per-duration counts, and the appropriate group limits: Standard at most one burst/three work sections; Boosted two/three; Supercharged four/five. Every group includes a regular section and a full recovery. Close bursts are permitted only inside the same work group/lane, with at least two road-seconds between them.

## Menu

Each animated track card has a dedicated line, e.g. **26 Power Bursts · Boosted 2×**, above its existing last/best score line. Cards are 1040×232 design pixels, preserving 34 px minimum labels and the existing text scrim, palette and animated backdrop. The selected-track panel shows the same information, including random selections. Saved historical tracks count their own snapshot events and say “saved track,” without assigning a new density.

The right panel retains 120 px touch targets and 24 px gaps between buttons. Noninteractive vertical spacing is reduced to accommodate the extra line. Only the track library scrolls; scrollbar visibility is unchanged. No new shader or per-frame work was added. Local visual-review captures force music off in isolated test settings and mute output.

## Versions and persistence

New layouts: **course 19 / generator 16 / scoring 16 / envelope 1**. Bomb targets, points, resistance ranges, sensor responsiveness, ghosts and speed-weighted burst scoring are unchanged. Saved generator-14 and generator-15 fixtures validate historical layouts separately. The existing Room 10→11 score reset was applied on the owner's Bike with build 38 on December 10, 2026; this change adds no further reset or database migration.

## Validation and delivery

- **81 Godot cases passed**: catalog/count validation, all four durations and three densities, 100 named + 260 random layouts, stable fingerprints, malformed metadata, historical generator-15 behavior, section spacing, effort budgets within each density, incoming bombs, section flow, menu/card bounds, saved benchmarks, course validation and burst scoring. Reports 337 (65) and 338 (16).
- Real GL Compatibility menu review passed for all 100 cards, visible/offscreen/reduced-motion animation, named/random selection and settings. Captures at 1280×720 and 1920×1080 were inspected; no new overflow or scrollbar. The preview displayed Music off and used the Dummy audio driver. The capture harness logged one object still alive at shutdown; gameplay tests reported no orphans.
- **232 full-ride simulations passed** (72.5 simulated hours): every named track and 16 random seeds per duration at adult and Kid paces, plus eight stopped/slow/capped/over-cap traces. Both audits reported zero failures, target-following mine hits or incomplete rides. Adult traces encountered 1,352 bursts; Kid traces 538. Full-section commitments, no empty lane visits, lane-change clearance, max three-lane jumps, 80/160-second cadence-adjusted lane-visit caps, recovery, cadence meters/gunfire and ghost coverage all passed. Nightfall longest empty approach remained 19.4 s adult / 38.2 s Kid.
- Android `assembleNeonReal` and `lintNeonReal` passed (0 lint errors, 79 existing warnings).
- APK's embedded Godot pack matches the freshly exported pack byte for byte. An extracted-pack smoke check verified all 12 duration/density combinations, count labels, scoring 16, unchanged bomb targets/rewards, committed previews, 100 ms settling, tabular numerals/license, ghost endpoint behavior, the Lane Smash-only registry and Auto graphics.

Signed **build 38 / 1.2.0-lane-smash.31**, package `dev.digitalducktape.openride.neon`, real sensors, nondebuggable; APK size 204,454,077 bytes. Artifact is `openride-neon-38.apk` in the workspace's sibling `work` directory, outside Git.

- APK SHA-256: `4fca94330a750bb8b8788b8a96fa083cedfbac1c9ebeea515742541be07eba6f`
- PCK SHA-256: `d11babc17e8c95aa5d29fa7e74f116db849a964f665433380ed4533ac49e2757`
- Signing certificate SHA-256: `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773` (matches installed app).

## Device installation — December 10, 2026

Installed signed build **38 / 1.2.0-lane-smash.31** in place over Wi-Fi on the owner's Original Bike (PLTN_RB1VQ), upgrading directly from build 36. The previous debugging-certificate rejection was resolved by user-provided Android Wireless debugging pairing; no pairing code is retained in this repository. `adb install -r` returned Success, and MainActivity cold-started successfully. The same package UID (10005) and original first-install timestamp (November 13, 2026) were preserved.

The physical selector displayed **Bike connected · ready**, with 20-minute counts **13 Standard /26 Boosted /52 Supercharged** and no previous records after the requested reset. Lane Smash was left open at the selector. No live ride was interrupted: the pre-install app showed the selector with “Nothing to save.” No app crash dialog was observed; the process remained alive and the captured startup logs contained no fatal exception, ANR, script or parse error.

A private backup was copied before installation and the refreshed backup compared afterward. The single Lane Smash attempt/ghost and single legacy Lane Smash game result were cleared. **1 profile, 21 rides and 16,612 telemetry samples were byte-for-byte equivalent as decoded JSON objects** before/after. Room 10→11 performed the previously requested one-time reset; future updates retain newly earned scores. Existing audio and graphics preferences were not changed during installation. APK hash and signing certificate are the values above.

Device screenshots, package receipts, startup logs and before/after backups are stored under the workspace's private artifact directory, outside Git. No new gameplay build was produced for this installation.
