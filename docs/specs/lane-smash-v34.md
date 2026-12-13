# Lane Smash revision 34 — Kid tuning

## Scope and release state

The Kid changes were first prepared and tested without updating the app. The owner
then requested installation. Signed build **41 / 1.2.0-lane-smash.34** packages this
revision using the existing app identity and signing key. No Room migration or score
reset. Adult difficulties and all authored track layouts remain unchanged. See the
build and installation record below.

## Resistance

Kid starts at **7–10**, preserving the **3.5-point step** (half the adult step).
Whole-number resistance readings produce alternating four/three-value lanes:

| Lane | Minimum | Maximum |
| --- | --- | --- |
| 1 | 7 | 10 |
| 2 | 11 | 13 |
| 3 | 14 | 17 |
| 4 | 18 | 20 |
| 5 | 21 | 24 |
| 6 | 25 | 27 |

The endpoints are inclusive. Values outside 7–27, fractional readings and invalid
readings do not earn section points. Lane settling remains 100 ms. Scoring, steering,
lane-edge warnings, HUD, selector, scenery and rapid-strike placement share the saved
ride's mapping. Adult ranges remain Light 15–56, Moderate 20–61, Hard 25–66,
Challenging 30–71 and Extreme 35–76.

## Pedal Speed

| Kid section | Cadence |
| --- | --- |
| Warm-up | 40–50 rpm |
| Work, lanes 1–2 | 50–60 rpm |
| Work, lanes 3–4 | 45–55 rpm |
| Work, lanes 5–6 | 40–50 rpm |

Current work groups use lanes 3–6; the lane-1/2 work band is defined for consistency.
Each saved event holds its actual endpoints. Scoring, prompts, meter and gunfire read
those same endpoints. Sweet spot remains midpoint ±3 rpm. Named and random courses
use the same transformation.

Bomb pass requirements are unchanged at 42.5 /35 rpm for work lane pairs 3–4 /5–6.
Their deadlines, distances and blast depth are unchanged. Section lengths, road speed,
layout, warm-up/work/recovery pattern and cooldown are unchanged.

## Power Burst rewards

Kid's charge reference remains **15 W at 45 rpm** at the internal 150 W reference
setting. A complete, valid pass at those inputs reaches 100%. A pass below 100%
still earns zero; percentages remain uncapped.

New Kid rides pay the **same points as Challenging at the same percentage and section
length**. For a six-road-second burst:

| Charge | New Kid / Challenging points | Saved old Kid points |
| --- | --- | --- |
| Below 100% | 0 | 0 |
| 100% | 5,040 | 252 |
| 200% | 10,080 | 504 |
| 300% | 15,120 | 756 |

The new Kid payout is 20× its old payout at equal percentage. The easier charge
goal and original Kid star-credit weighting are retained: larger displayed rewards
do not make burst sections dominate star calculation. Other section rewards are
unchanged. The rounded translucent number display, count-up, colors, successful
finish pop and red unsuccessful finish are unchanged.

### How adult resistance affects burst points

`GameBridge.kt` sends the bike's reported `sample.metrics.powerWatts`; `InputFrame.kt`
also serializes reported watts. `NeonRules._apply_burst_travel` accumulates watts ×
cadence × valid distance. Thus increased resistance can increase rewards through
the measured watt output; there is no independent resistance or higher-lane bonus.
The rider must still be in the required lane. At equal reported watts, cadence and
valid coverage, all adult difficulties award equal burst points.

## Saved rides and versioning

| Snapshot | Course / generator | Scoring | Kid mode |
| --- | --- | --- | --- |
| Current adult | 20 /16 | 17 | Not applied |
| Current Kid | 20 /16 | 18 | `kidModeVersion: 2` |
| Saved Kid from build 40 | Stored snapshot | 17 | Absent metadata means v1 |
| Earlier saved rides | Stored versions | Original mapping | Original targets |

`NeonCourse.for_difficulty` opts only fresh current Kid courses into mode 2. It does
not change adult JSON, rescale existing mode-2 snapshots, or retune saved
`kidCadencePercent: 50` snapshots. Legacy Kid keeps 0–20, its old cadence endpoints
and its original rewards. JSON round-trips preserve comparison keys.

`NeonRules` separates `burst_point_units` from `burst_base_units`. Runtime band
consumers use `rules.lane_band` / `rules.lane_center`, or explicitly pass the saved
mode to static helpers. Both record validators accept scoring versions 1–18.
Native and desktop benchmark summaries include `kidModeVersion`, defaulting to 1;
matching requires the same mode, bands and cadence metadata. Old Kid history is
retained, but its bests and ghosts do not compete against the changed Kid rules.
Adult comparisons remain compatible. Envelope 1 and Room 11 are unchanged.

## Verification

- Baseline replay of the new behavior tests against pre-change source failed as
  expected (30 assertions), before restoring the implementation.
- **107 Godot cases across 13 focused suites pass** across the regression run and
  focused reruns. The six new cases cover bands, exact rewards, zero below 100%,
  unchanged star weights, every named/representative random Kid course, unchanged
  adults, legacy replay, guidance, benchmark isolation and invalid mode metadata.
- Two historical test fixtures were corrected to use their historical course
  contracts: the collision-only fixture predates full workout validation, and the
  revision-27 layout suite now uses its frozen catalog rather than today's denser
  burst catalog. Production catalog generation was not changed.
- **15 native `NeonRecordsTest` cases pass**, including scoring 18 acceptance,
  unknown-version rejection and legacy/current Kid benchmark metadata.
- **116 complete Kid rides /36.25 simulated hours** pass the offline audit, covering
  all 100 named tracks and 16 seeded random tracks. Four additional speed traces and
  all six difficulty mappings pass. Observed: 1,865 guidance changes, 222,349 cadence
  ticks, 778 recoveries, 590 bursts and 435 replacement attacks; zero audit failures.
  Nightfall's longest empty approach was 31.55 actual seconds at the simulated Kid
  pace. Slower/stopped riding is not guaranteed to meet that bound.
- Gameplay tests ran headless with the Dummy audio driver. The later signed build
  and physical startup verification are recorded separately below; offline tests
  do not establish sustained device GPU performance.

Local evidence: `work/revision34-regression.log`, `revision34-final-tests.log`,
`revision34-legacy-tests.log`, `revision34-native-tests.log` and
`revision34-kid-audit.log`. Godot XML reports 347–349 contain the regression and
focused rerun results. These generated logs/reports are not committed artifacts.

## Main source and tests

- [Course preparation](../../games/games/neon_vector/NeonCourse.gd)
- [Mapping, charge, points and stars](../../games/games/neon_vector/NeonRules.gd)
- [Benchmark selection](../../games/games/neon_vector/NeonBenchmark.gd)
- [Native records](../../app/src/main/java/dev/digitalducktape/openride/games/bridge/NeonRecords.kt)
- [Revision-34 cases](../../games/tests/unit/lane_smash_revision34_test.gd)
- [Full-track audit](../../games/tests/audit_lane_smash_tracks.gd)

## Signed build and installation

Signed `assembleNeonReal` and `lintNeonReal` passed with zero lint errors. The APK
contains only ARM64, uses real Peloton sensors, and retains Auto graphics. Its
embedded game pack matches the generated pack byte-for-byte. A silent smoke check
of the extracted pack passed the new Kid bands, cadence, scoring 18, adult scoring
17, adult-equivalent payout, legacy Kid bands, three burst densities, bomb targets,
100 ms settling, number display, ghost endpoint and Lane Smash-only registry.

| Artifact | Verification |
| --- | --- |
| APK | `openride-neon-41.apk`, 204,463,449 bytes |
| APK SHA-256 | `fab6a8c84dcb73e900cae8f61e3a665e50bd149412569b6c8f0a555707f172f6` |
| Game pack SHA-256 | `86ceeb47e976f7b0842491faef4f295bbd5cea11f971bb8c7f399c39c58acf66` |
| Signing certificate SHA-256 | `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773` |

Pre-installation: the screen showed a completed Vector Run Kid ride. Returned to
the sensor-ready track selector and saved a private backup: 1 profile, 23 rides,
19,332 samples, 3 legacy game-result rows and 4 Lane Smash attempts. No active game
was ended. `adb install -r` returned Success on **2026-12-13 at 10:11:56 Pacific**.
The device reports **41 /1.2.0-lane-smash.34**, with UID 10005 and its original
first-install time unchanged. Lane Smash restarted successfully and showed
**Bike connected · ready**. A fresh post-launch backup exported at 18:12:21 UTC
exactly preserves every pre-install data array, including all four attempts and
their scores/ghosts. No reset ran. The Kid selector visibly shows **7–27 across six lanes**; the original
Challenging selection was then restored. Captured startup logs contain no fatal
exception, native crash, ANR, script or parse error. No ride was started for verification.

APK, screenshots, backups and raw logs remain private/local outside Git.
