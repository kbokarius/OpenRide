# Revision 27 — fixed bomb challenges and work/recovery cycles

Date: December 7, 2026. Build 35 / `1.2.0-lane-smash.27`; artifact and installation status are recorded below.

## Confirmed prior behavior

Build 34's bomb landing point used the rolling average of the last 200 ten-millisecond cadence samples. This is the two seconds before **each shot locks**, not just the start of the whole bomb run. The locked point stayed fixed afterward, but slower preparation made the next shot easier. Its faster/slower suggestion also depended on that average.

## New bomb contract

New course 15 / generator 12 / scoring 14 uses a fixed distance from the rider's position at each shot lock and a fixed 11-second deadline (two seconds charging, nine in flight). The previous cadence is never used to choose either. In lanes 3–4 the clearance distance equals 90 rpm held for those 11 seconds; in lanes 5–6 it equals 75 rpm. The entire rider must pass the far edge, so equality is not a pass. Recommended pace includes 10 rpm of headroom; actual integrated distance decides the outcome, including acceleration, stops and speed changes.

Kid halves the clearance cadence/distance and blast depth; the reaction window remains 11 seconds. Adult physical resistance bands are unchanged. Passing awards 3,600 immediately; hanging back awards zero; a hit costs up to 1,800. Wrong-lane rapid strikes remain the existing separate penalty rule. Sensor interruptions freeze the clock and distance. Existing snapshots keep their adaptive targets and scoring.

The gauge marks the actual blast footprint and labels the fixed required average. A safe projected pass says KEEP THIS PACE. A safe hold-back remains possible but is not presented as a point-earning pass.

## Every named/random course

- Preserve the lane-1/2 warm-up and active-time final-minute cooldown.
- Repeat two or three work sections, then **one 15-road-second Collect recovery** with no cadence range, gunfire or Power Burst. At 80 rpm the recovery itself takes 26.25 seconds; at 40 rpm it takes 52.5 seconds. Approaches add further easy transition time.
- Work groups use lanes 3–6. Recovery uses lane 2 or 3, strictly lower than the preceding work group. A lane-6 group drops to lane 3. The following work group is also reachable within three lanes.
- Seeded work-lane waves visit all four work lanes, excluding adjacent lane-3/lane-6 groups so their shared recovery can be lower than both. Every seed uses the same repeating section-count/duration budget; lane and section order vary. At generation time, a bounded search of at most 64 valid orders selects a resistance-weighted budget close to the shared target. Across the 100 named tracks, weighted lane exposure max/min stays within 1.71% per duration; cadence exposure within 1.29%.
- Work groups follow a 2 / 2 / 3 section rotation: Collect+Pedal speed, Pedal speed+Power Burst, then Collect+Pedal speed+Power Burst. Collect/Pedal speed remain 10 road-seconds; bursts retain the 5/6/7-second range. Changed-lane approaches use nine road-seconds; same-lane gaps use two.
- No incomplete authored work/recovery cycles or tiny final sections. The fixed ride timer may still finish during a final active section; it never extends the selected duration.

## Bomb/recovery integration

An attack waits for the full current recovery (or complete warm-up), including its final marker. It replaces the next **unannounced** work group with its two shots, in that group's lane. The event cursor does not consume ordinary road sections during the attack. On exit, the original full recovery is repositioned ahead with the normal lane-change allowance. Promised content is not withdrawn, recovery is never skipped, and a bomb cannot add a fourth/fifth effort to an already-hard group.

All later attacks are postponed together when waiting for a safe boundary. This avoids catch-up attacks for slow riders. Attacks that no longer fit before the final minute are cancelled. Guarded mine corridors are regenerated for the resumed section; saved course data/fingerprints are not mutated.

## Exercise rationale

See [cycling/recovery research](../research/lanebreak/10-work-recovery-and-fixed-bombs.md). The exact game parameters are design choices, not a medically individualized workout prescription. Recovery means lower resistance and an unconstrained comfortable cadence, not another high-cadence target. Resistance, measured power and fitness all affect actual effort; identical lane schedules cannot guarantee identical physiological intensity or joules across riders.

## Verification and release

- **93 Godot tests passed** across ten suites, with zero failures/errors/skips/orphans: fixed targets independent of entry cadence, every adult tier and Kid, pass/hit/hold-back outcomes, immediate single rewards, sensor interruption, frame partitioning, wrong-lane rapid strikes, legacy snapshot compatibility, gauge/status agreement, invalid workout metadata, late cancellation, section handoffs, steering and ghost boundaries.
- **232 full rides / 72.5 simulated hours passed:** all 100 named courses plus 16 random seeds at adult and Kid paces. Eight extra 30-minute traces cover stopped/60/140/200 rpm. The audit verifies complete promised sections, no speculative geometry during attacks, full lower recovery after 2–3 work sections, no skipped recovery, lane jumps/allowance, target-following mine avoidance, cadence gauge/fire consistency, stars and ghost coverage. Zero failures.
- **28 Nightfall handoff runs / 8.75 simulated hours passed**, covering target following and 20/45/60/80/100/140 rpm across four durations. No empty lane visits.
- **14 Android records tests passed**, including scoring 14 acceptance and rejection of unsupported future versions.
- **25-track 20-minute calibration:** mean 161,943.36 points, range 143,256–182,619. Simulated mechanical work mean 251,605.954 J; range 248,884.15–253,718.50 J (1.94% max/min spread). No artificial score normalization.
- Native GL Compatibility captures at 1280×720 visually verified full recovery targets, readable recovery guidance, fixed bomb average, footprint and beside-bike gauge. No parse/script errors in capture logs. Timing warnings in accelerated headless audits reflect synchronous simulations blocking rendering, not measured tablet frame times.
- The initial audit found delayed attacks left pending beyond cooldown; cancellation now handles future postponed rows too. The regression tests also pin frozen generator-11 fixtures where historical geometry is deliberately tested.

- Signed ARM64 build and Android lint passed: zero errors, 79 existing warnings. The signing certificate matches previous installs. The exported pack is byte-identical to the APK’s embedded pack, and an isolated run of that embedded pack passed course/scoring/recovery/bomb checks, numeric font/license, ghost endpoints, Lane Smash-only registration and Auto graphics.

## Artifact and installation status

- APK: `openride-neon-35.apk`, 204,448,957 bytes; package `dev.digitalducktape.openride.neon`, code 35 / `1.2.0-lane-smash.27`.
- APK SHA-256: `d206438bb9c515b234f28b56e0b7fd15992f42e3e86bbc2f351b82f352f1725e`.
- Embedded PCK SHA-256: `29dc0e6bd20cadc35b0b96bde55e5c72adfe3cb20165089550d1237c60401719`.
- Signing certificate SHA-256: `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773`.

## Device installation

Installed in place over Wi-Fi on December 7, 2026, on the Original Bike (`PLTN-RB1VQ`, Android 11, build `RQ.260424.C`). The prior legacy debugging endpoint refused connections; after the user restored Wireless debugging, discovery exposed a working TLS connection endpoint. Existing laptop authorization worked without re-pairing or USB.

The existing Lane Smash selector showed “Nothing to save” before installation; no ride was active. `adb install -r` returned Success. Android reports code **35** / `1.2.0-lane-smash.27`; package UID and original installation timestamp are unchanged. The signed APK checksum matched the artifact above. The application was restarted as requested and left on the track selector with **Bike connected · ready**. Previously visible saved history remained visible. No test ride was created.

A pre-existing Peloton subscription notice over the app was dismissed using its close button. No Peloton application, launcher or system settings were disabled or changed. Startup logs contained no fatal, script, parse or ANR entries; existing JDWP/ION/XR platform messages remain. This is startup/selector verification, not a sustained graphics or physical sensor-latency measurement. The APK, private device endpoint, screenshots, logs and signing details are not committed.
