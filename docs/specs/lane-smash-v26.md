# Revision 26 — bomb rewards, committed sections and responsive numbers

Date: November 22, 2026. Signed build 34 / `1.2.0-lane-smash.26`.

## Bomb rewards

New course 14 / generator 11 selects scoring 13. Passing an incoming bomb awards **3,600** points (200 × 18), immediately on clearance, once. Hits still cost up to **1,800** and hanging back still earns **zero**. A full ten-road-second Collect section is 1,800 points; a perfect cadence section with the sweet-spot bonus is 2,160. A pass is therefore more rewarding than either, while strong bursts can still exceed it.

Avoidance star credit remains 1,800 per shot for either safe dodge, including slowing down. Reward potential tracks the additional pass bonus separately so subsequent ordinary scoring does not erase it. Saved course 13 maps explicitly to scoring 12 and keeps its prior reward and settling behavior. Compatible previous bests/ghosts remain available with the existing earlier-version label.

## Short/disappearing sections

The catalog already authors ten-road-second Collect/Pedal speed sections and variable 5/6/7-second bursts. Two runtime presentation issues were identified:

1. Cooldown preserved an announced lane but replaced its pending cadence/power section with Collect. It now retains that exact event, cadence targets, score state, start and finish, then descends through the cooldown lanes.
2. Renderers previewed multiple future sections, including events a scheduled attack would skip or move. Ordinary geometry could also reappear during the final fade of a bomb zone before the return was reflowed. New rides show only the current committed section and its immediately preceding completion; ordinary geometry is suppressed throughout active incoming fire. Full reflow happens before the next section becomes visible.

The same rules feed marker meshes and floor zones. No per-track patches or random-generator exceptions are needed. Existing protected lane-change gaps, maximum three-lane changes, warm-up, work-lane distribution and full section lengths remain. The timed ride can naturally finish during its final section; minimum lengths describe complete sections, not an extension of the selected workout duration.

## Resistance delivery

- Keep the Original Bike's existing **100 ms requested callback interval**. The request alone is not a measurement.
- Change the no-callback fallback from 1,000 ms to **100 ms**, performing synchronous Binder reads on `Dispatchers.IO`. A working push source is never routinely polled; the five-second initial push grace remains.
- Add a diagnostic line every ten seconds containing the adopted interface, callback/poll mode, actual frame intervals, sample age and count of resistance changes in the recent five-second buffer. Unchanged delivered values count as fresh frames; UI reads do not count as delivery.
- Reduce scoring lane settling from 150 to **100 ms** for scoring 13. Older snapshots retain 150 ms. Immediate raw-resistance text, direct sample-batch integration and the existing ~96 ms in-lane/~58 ms crossing visual response remain; no predicted resistance is introduced.

## Tabular numerals

The bundled Rajdhani font has proportional digit widths (327–533 units) and no `tnum` OpenType feature, so the previous feature flag had no effect. `LaneSmashNumbers-SemiBold.ttf` is a renamed SIL-OFL derivative with the original numeral outlines centred in equal **533-unit** advances. The reproducible fontTools script and attribution are in the repository; font license text is included in the exported pack.

The shared numeric face drives cadence, power, resistance, heart-rate values, timers, score rollups, gauge numbers, speed/distance, lane readouts and numeric status text. Text retains the existing design and controls. Native captures verified panel spacing and a successful **PASSED +3,600** effect.

## Validation

- **74 Godot cases passed**, including reward/penalty/legacy behavior, cooldown identity, committed preview bounds, settling, actual digit widths, existing scoring/flow/steering/gauges, ghost hardening and intro layout.
- **39 Android cases passed**: 9 sensor arbitration/polling, 6 input-buffer/diagnostics, 14 records, 6 timeline and 4 settings. Lint: 0 errors, 79 existing warnings.
- **116 full rides / 36.25 simulated hours**: every named track in all four durations, plus four random seeds per duration; six difficulty mappings and rotating full difficulty traces. The expanded audit checks promised event identity/geometry, complete section traversal, actual nonburst durations ≥9,990 ms (10 ms tick tolerance), no ordinary previews during bombs, lane-change allowance, mines, scoring, stars and full ghost coverage. Zero failures. Four additional 30-minute speed traces passed.
- **28 additional Nightfall rides / 8.75 simulated hours**, covering target-following and 20/45/60/80/100/140 RPM, passed lane handoff/content checks.
- **25-track 20-minute calibration:** mean 163,872.4 points; range 147,649–178,043 with the existing simulated rider. No artificial normalization was added.
- Native GL Compatibility rendering passed; screenshots were visually inspected. The touch-adjacent-marker test was pinned to course 13 because it intentionally exercises a historical layout that previews both touching sections; new committed-only behavior has separate coverage.
- Signed APK verified with the existing certificate; fresh exported PCK is byte-identical to the APK's uncompressed `assets/games.pck`. A separate run of that embedded pack verified versions, rewards, preview bounds, lane settling, numeric font/license, ghost endpoints, Lane Smash-only registration and Auto graphics.

## Artifact

- APK: `openride-neon-34.apk`, 204,443,369 bytes.
- SHA-256: `5f48c0965e61f42735217e80b810421da7dab4b63c5120f76ffb55b7de8c8b9b`.
- PCK SHA-256: `6352433dd151d1e169a4ac887e1a91be418f5f77d8f93efd7d99f5e260fac4fd`.
- Signing certificate SHA-256: `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773`.
- Includes the previously committed ghost endpoint hardening. Graphics remains Auto; Lane Smash is the only registered game.

## Device installation and measured delivery

Installed in place over Wi-Fi on the Original Bike (Android 11) on November 22, 2026. The owner's ride finished normally before installation; no ride was interrupted. `adb install -r` returned Success. Android reports code 34 / `1.2.0-lane-smash.26`; the package UID and original installation timestamp are unchanged. The selector displayed **Bike connected · ready** and retained saved records. Music, sound effects and best-ride ghost remain On; no settings were changed for verification. No test ride was added to personal history.

Actual delivery, measured from the adopted V1 buffer while stationary:

| Window | Frames | Mean interval | Min / max | Latest sample age |
| --- | --- | --- | --- | --- |
| 1 | 50 | 100.163 ms | 91 / 107 ms | 56 ms |
| 2 | 50 | 100.245 ms | 97 / 102 ms | 40 ms |
| 3 | 50 | 100.286 ms | 99 / 102 ms | 24 ms |
| 4 | 50 | 100.184 ms | 98 / 103 ms | 1 ms |

Each window covers the recent five seconds and is sampled ten seconds apart. The adopted path is **IV1Interface, callback mode**: approximately **10 delivered frames per second**, with no fallback polling. All four windows contain zero resistance changes, so this establishes callback delivery cadence, not physical knob-to-screen latency. The remaining physical sensor/firmware latency cannot be inferred from idle callbacks.

The tablet globally suppresses Info logs; the two sensor tags were temporarily enabled for measurement and restored to their original empty overrides afterward. No network endpoint, personal record values, screenshots or private signing material are committed. Startup/selector verification showed no fatal, parse or script errors; existing platform warnings include the unsupported Vulkan capability (OpenGL is used), XR property warning and Room cursor-window retries.
