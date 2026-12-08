# Revision 28 — bomb escape pace follows Pedal Speed

## Request and release state

Reduce the required bomb escape pace in higher-resistance lanes in the same proportions as Pedal Speed. Apply the rule to every named track and the random generator. Commit/push, without reinstalling. This is a source-only update: the installed signed APK remains build 35 / revision 27. No Android version bump, APK export, device operation or installation is part of this revision.

## Pace contract

Bombs are scheduled in work lanes 3–6. Requirements decrease every two lanes, matching Pedal Speed’s existing paired bands:

| Player lanes | Adult Pedal Speed range | Prior bomb average | New bomb average | Kid bomb average | Adult / Kid clearance distance |
| --- | --- | --- | --- | --- | --- |
| 3–4 | 70–90 rpm | 90 rpm | **80 rpm** | **40 rpm** | 104.762 / 52.381 rules-metres |
| 5–6 | 55–75 rpm | 75 rpm | **65 rpm** | **32.5 rpm** | 85.119 / 42.560 rules-metres |

The requirement is the midpoint of the adult Pedal Speed band, derived from the same shared minimum table and range-width constant. Lanes 5–6 require 18.75% less cadence and distance than lanes 3–4. Kid halves the unrounded adult value; this is intentionally 32.5 rpm even though Kid Pedal Speed endpoints are rounded to whole rpm. The underlying helper also defines the corresponding 95 rpm midpoint for lanes 1–2, but incoming bombs are not scheduled there.

From each shot lock, travel strictly beyond that distance within the unchanged **11 seconds** (two charging plus nine flying). Previous/entry speed never affects it. Recommended pace retains 10 rpm headroom adult / 5 Kid, rounded upward; actual integrated distance decides the outcome. Passing still awards 3,600 immediately once; safe hold-back earns zero; a hit costs at most 1,800. Wrong-lane strikes, blast depth, work/recovery layout, approach allowances and resistance bands are unchanged.

## Implementation and compatibility

`LaneSmashCatalog.WORK_CADENCE` plus `CADENCE_RANGE_RPM / 2` determines the new average. `LaneSmashBarrage` selects it using the ride’s scoring version and locks the resulting distance in the shot. Gauge, geometry and collision read that same shot. The change adds no per-frame allocations or new scene nodes.

New course 16 / generator 13 selects scoring 15, giving changed rides separate exact comparison keys. Saved course 15 / scoring 14 keeps its fixed 90/75 rpm targets (Kid 45/37.5); older courses retain adaptive behavior. Previous scores/history remain readable and compatible earlier ghosts stay labeled benchmarks. Kotlin records accept versions 1–15 without changing the bridge payload or Room schema. Course layouts and seeds otherwise remain unchanged.

## Validation

- New regression failed against the old implementation, then passed with the shared pace calculation.
- 46 Godot cases passed across the new regression, revision-27 compatibility, barrage, workout and personal-benchmark suites. Coverage includes all 100 named tracks plus 16 random seeds, both adult/Kid requirements, every adult difficulty’s actual pass/hit outcomes, fixed targets at different entry speeds, gauge text and saved-build-35 behavior.
- 14 Android records cases passed, including scoring 15 acceptance and future-version rejection.
- **232 complete adult/Kid rides / 72.5 simulated hours passed**: all 100 named tracks plus 16 representative random seeds in each mode. Eight additional 30-minute speed traces cover stopped, 60, 140 and over-cap 200 rpm. Zero failures, including section commitment/full length, approach allowance, three-lane maximum jumps, recovery preservation, mine avoidance, stars and complete ghost traces.
- Godot resource import completed without parse/script errors. No new APK was exported and no Peloton connection or installation was attempted.
