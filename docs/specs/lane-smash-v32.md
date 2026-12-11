# Lane Smash revision 32 — Power Burst percentage

Date: 2026-12-11. Release: signed build **39 / 1.2.0-lane-smash.32**, package `dev.digitalducktape.openride.neon`.

## Requested behavior

- An accumulating percentage beside the motorcycle for every current Power Burst.
- Less than 100% earns nothing; 100% unlocks points. Around 300% represents a strong effort. Points are proportional to the final percentage, uncapped.
- Smooth rising numbers and a continuous color progression. At the last gate, a successful percentage pops; a failed percentage turns red without that pop.
- Keep all tracks coherent, document the mechanics, commit/push, then install and launch on the owner's Peloton.

## Calibration and scoring

This is Lane Smash tuning, not a reproduction of an unpublished Peloton formula. Peloton describes Breakers as output-based goals and encourages pushing through the finish for a reward: [official Lanebreak page](https://www.onepeloton.com/bike/lanebreak), [official introduction](https://www.onepeloton.com/en-CA/blog/lanebreak). Those sources do not establish a universal numerical 100%/300% calibration.

Charge begins at zero. Over each eligible piece of road:

```text
work += rounded measured watts × round(clamp(rpm, 0, 140) × 1000) × distance in micrometres
whole-section goal = reference watts × reference rpm × 1000 × full section distance
percentage = 100 × work / goal
unlocked = work >= goal                  # integer comparison
points = 0                              # below 100%
points = points_at_100 × work / goal     # at or above 100%, retained in subpoints
```

Eligibility requires the settled target lane and at least 20 rpm. No power, no forward movement or the wrong lane cannot earn charge. The goal is fixed before entry and never shrinks when the rider misses part of a section. Each 10-ms tick clips its actual travel to the exact start/end positions. The final contact is scored before cooldown or attack handoffs can advance the section cursor.

| Mode | 100% reference over the full section | Example near 300% |
| --- | --- | --- |
| All adult difficulties | 150 W at 90 rpm | 450 W at 90 rpm; approximately 368 W at 110 rpm |
| Kid | 15 W at 45 rpm | Approximately 34 W at 60 rpm |

At a steady input for a full valid pass, `percentage = 100 × W/referenceW × rpm/referenceRPM`. These fixed references do not measure an individual's fitness. Kid uses 10% of the internal adult power reference and half the reference cadence so the new threshold remains attainable at Kid resistance. No FTP/reference-power setting is added; resistance bands and Pedal Speed/bomb targets stay as before.

Once unlocked, the 100%-base reward preserves the earlier 18 points per five speed-weighted joules. Equivalently, existing `W × (rpm/90)²` time integration remains the reward scale, with exact spatial clipping replacing rounded weighted tick accumulation. Faster pedalling still increases a complete burst's reward at the same watts. No limit applies above 300%.

| Six-road-second burst | Adult whole points | Kid whole points |
| --- | ---: | ---: |
| 99% | 0 | 0 |
| 100% | 5,040 | 252 |
| 200% | 10,080 | 504 |
| 300% | 15,120 | 756 |

This table compares the same section within each mode. Longer bursts have proportionally larger base rewards and goals. Variable input is integrated over valid distance, not sampled only at entry or averaged over an arbitrary moving window.

Star opportunity accumulates only on encountered distance, at the section's 100% base. Below threshold there is no earned burst star credit. Once unlocked, earned star credit reflects valid target-lane distance, capped at full base. Extra output can recover points but cannot compensate for missing lane credit or other sections. End-of-ride star thresholds remain 25% /60% /90%.

## Presentation and animation

`LaneSmashBurstGauge` is a presentation-only helper drawn in the existing track HUD; it shares the bounded bike anchor with the cadence and bomb gauges. No extra viewport, mesh pool, shader pass or asynchronous scoring loop is added. This follows the existing local-gauge pattern. A separately estimated UI percentage was rejected because it could disagree with the reward at 100%.

| Property | Value |
| --- | --- |
| Panel / placement | 280 ×300 stage pixels; 132 px bike clearance; bounded between top instructions and lane dock |
| Preview | Only the committed section, within 900 estimated active ms; no preview while stopped ahead of it |
| Rising digits | Exponential follow at 14/s; tabular HUD font; floor the visible integer so 99.9% never claims 100% |
| Color progression | 0 cyan `#69d8ff`, 100 mint `#7aefc5`, 200 amber `#ffd479`, 300 violet `#ed91ff`, 500+ pale `#fff1ff`; interpolate continuously |
| Progress strip | Three segments marked 100/200/300; fills at 300, but number and score remain uncapped |
| Before unlock | REACH 100% /0 POINTS; FOLLOW THE LANE when misplaced |
| After unlock | KEEP PUSHING and the authoritative earned points |
| Successful finish | Settle digits to the final value over 0.18 s, then 0.45 s number pop; 8% scale at 100%, up to 18% at 300%; restrained expanding arc and existing road celebration |
| Failed finish | Final digits and panel turn red, UNDER 100% /0 POINTS; no successful zoom, arc or celebration |
| Hold / fade | Keep final result for 1.35 s, then fade at 6/s |
| Reduced motion | Counting/color remain; zoom and expanding arc disabled |

The last gate triggers the recap, including zero-point failures. The recap never adds a second reward. The floor charge, finish strength and gauge read `NeonRules.burst_percentage`; the score display/persistence read authoritative units. Priority is bomb, burst, cadence while outgoing panels fade. Local visual testing uses Dummy audio and isolated preferences with music/SFX off; Peloton preferences are preserved.

## Tracks and compatibility

Current identity: **course 20 / generator 16 / scoring 17 / envelope 1**. All 100 named layouts and seeded random layouts retain their generator-16 geometry, timings, lane schedules and Standard/Boosted/Supercharged counts. The full-section goal scales by length, so 5-, 6- and 7-road-second bursts need the same average relative effort. No layout regeneration is necessary.

Courses 17–19 explicitly retain scoring 16; all earlier snapshots retain their original mapping. Both native and Godot record validators accept scoring 17. Room remains schema 11. This build introduces **no new score or ghost reset**. Existing compatible prior-version benchmarks remain labeled; replays use their immutable saved snapshot. The old one-time resets only apply to an installation still upgrading from their older database versions.

## Verification

- Regression-first checks reproduced the old below-threshold reward, then verified the new zero/100/200/300% boundaries.
- A separate regression reproduced 99.988095% on a nominal 100% burst at cooldown handoff; final contact is now scored before the cursor changes.
- **93 Godot cases passed**, 11 suites: new charge/animation tests, catalog, flow, workout, barrage, local gauges, course validation, records, benchmarks, historical burst speed and density metadata. XML report `games/reports/report_343/results.xml` is generated locally and not committed.
- Coverage includes integer threshold, proportional rewards, no upper cap, wrong lane, stopping, Kid calibration, section-length independence, 10/20/50/100-ms caller-step determinism, cooldown final contact, color progression, smooth growth, failure without pop, success pop, Reduced motion and all-lane panel bounds.
- Final audits passed **232 full rides /72.5 simulated hours**: all 100 named tracks plus 16 random seeds per adult/Kid audit, eight additional 0/60/140/200-rpm traces, all six resistance mappings. Zero failures. Adult/Kid totals encountered 1,352/538 bursts, 1,335/754 recoveries and 464/435 replacement attacks. Layout rules remain valid with scoring 17.
- **14 native record tests passed**. `assembleNeonReal` and `lintNeonReal` succeeded; lint reports 79 warnings and zero errors.
- The APK's extracted `games.pck` exactly matches the freshly generated pack. Running that extracted pack verified course 20/scoring 17, all density counts, the exact integer 100% gate, failed-result/no-pop behavior, 3,600-point bomb rewards, upper-half bomb paces, complete recovery, committed previews, 100-ms lane settling, equal-width numerals, ghost endpoint handling, Lane Smash-only registration and Auto graphics.
- Silent real-render capture script: `games/tests/capture_lane_smash_burst_percent.gd`; actual input produces 60%/0 points and 300%/15,120 points. It also captures intermediate color/count states with the production road/HUD. Desktop captures verify appearance, not physical tablet frame rate.

## Build and device installation

Implementation commit `25bd34890f075036520ce842804079c4be960b4d` was pushed to `kbokarius/OpenRide`, branch `feat/lane-smash-visual-makeover`, before installing. Build 39 is signed, verified and installed.

| Artifact | Verification |
| --- | --- |
| APK | `openride-neon-39.apk`, 204,463,065 bytes |
| APK SHA-256 | `f10ccad2267886be12d7430cb9fec93cad54393f412bf253d2364258054b772f` |
| Packed game SHA-256 | `9c5a1b66b714054b19908608784d5adfef4645fe3f0e6a64e2b36b3145a7e2f7` |
| Signing certificate SHA-256 | `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773` |
| Runtime | Real Peloton sensors, nondebuggable release, Auto graphics; existing package/signing identity |

Installed in place over paired wireless ADB on **2026-12-11 at 08:31:44 Pacific**. The Original Bike (`PLTN_RB1VQ`) reported **39 /1.2.0-lane-smash.32** after `adb install -r` returned Success. Package UID 10005 and first-install time 2026-11-13 20:08:17 were unchanged.

Before installation, the screen showed a completed ride. Returned to Choose track and saved a private backup; no active ride was interrupted. A fresh post-launch backup (exported 16:32:11 UTC, after the update) exactly matched all prior data arrays: **1 profile, 21 rides, 16,612 samples, 0 legacy game-result rows and 1 completed Lane Smash attempt**, including its saved course, score and ghost data. No score reset ran.

Launched MainActivity normally and verified GameHostActivity resumed. Lane Smash was left open at the selector with **Bike connected · ready**. Startup logs contained no fatal exception, native crash, ANR, script or parse error; the process remained alive. Existing preferences were retained and no new ride was started for testing. Silent desktop simulations cover the new burst animations; installation/startup checks do not establish physical-bike frame-rate or rider effort calibration.

APK, screenshots, device backups and raw logs remain local/private outside Git. The repository contains the implementation, structured documentation and reproducible tests/capture script.
