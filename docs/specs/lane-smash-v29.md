# Revision 29 — upper-half bomb targets and a one-time score reset

## Scope and rule

Use the centre of the **upper half** of each Pedal Speed band for bomb escape pace: minimum + 0.75 × (maximum − minimum). This is the 75th percentile of the band, replacing revision 28's midpoint. All 100 named tracks and seeded random tracks use the shared rule. Kid scales the adult requirement by exactly 50%, without rounding it to a whole rpm.

| Player lanes | Adult Pedal Speed | Bomb average | Kid bomb average | Adult / Kid clearance distance |
| --- | --- | --- | --- | --- |
| 3–4 | 70–90 rpm | **85 rpm** | **42.5 rpm** | 111.310 / 55.655 rules-metres |
| 5–6 | 55–75 rpm | **70 rpm** | **35 rpm** | 91.667 / 45.833 rules-metres |

Pass by travelling strictly beyond that distance from shot lock within the existing **11 seconds** (two charging, nine flight). Lanes 5–6 require about 17.65% less cadence/distance. Entry speed does not alter the target; actual integrated travel decides the result. The helper defines 100 rpm for work lanes 1–2, but incoming bombs are only scheduled in lanes 3–6. Recommended pace still adds 10 rpm adult / 5 Kid headroom, rounded up; the meter shows the actual average requirement from the locked shot. Passing awards 3,600 immediately once, holding back awards zero, and hits cost up to 1,800. Blast dimensions, timing, resistance, recovery, approach allowances and layouts are unchanged.

## Versions and implementation

New rides: **course 17 / generator 14 / scoring 16 / envelope 1**. `LaneSmashBarrage.pass_cadence` derives the requirement from `LaneSmashCatalog.WORK_CADENCE` and `CADENCE_RANGE_RPM`. Scoring 15 retains its midpoint 80/65 rpm targets; scoring 14 retains 90/75; Kid halves each. Older adaptive shots remain replayable. The original saved snapshot/fingerprint is not rewritten. Kotlin records accept scoring 1–16 and reject unknown future rules. Bridge payload shape is unchanged. No rendering or per-frame allocation change.

## One-time reset

Signed build **36 / 1.2.0-lane-smash.29** upgrades Android Room **9→10**. `MIGRATION_9_10` removes all Lane Smash `neon_attempts` (last/best scores, history, checkpoints and ghost traces) and `game_results` rows whose `gameId` is `neon_vector`.

The reset runs once on first database open after this update. Room commits both deletions and the database-version marker in its upgrade transaction. A failure rolls back the upgrade. Later app starts and in-place installs at schema 10 do not run it again; new scores accumulate normally and completed rides create new best ghosts. Fresh installs have an empty version-10 database. Desktop JSON records are unaffected.

Profiles, physical workout history in `rides`/`ride_samples`, audio/graphics preferences, and unrelated game results are retained. The schema-10 exported table definitions are identical to schema 9; this is a data migration. Retained profiles prevent the empty-database auto-restore from resurrecting cleared records during this update. The ordinary backup observer then rewrites its backup with the cleared state. Deliberately restoring an old backup can restore its old scores; restoration is not a trigger for another wipe. Installation uses `adb install -r`, with no uninstall or clear-data command.

## Validation

- The new gameplay regression first failed against midpoint targets; the database regression first failed because old attempts were still present.
- **51 Godot cases passed** across revisions 29/28/27, incoming bombs, workout flow and personal benchmarks. The new cases cover 100 named +16 random courses, adult/Kid targets, all difficulties' actual pass/hit outcomes, fixed targets at different entry speeds, gauge labels and preserved historical rules.
- **43 Android tests passed**: 11 migration, 14 records, 7 automatic backup and 11 backup/restore. The new migration test upgrades an actual schema-9 SQLite file through Room, verifies old attempts/ghosts and last/best queries are empty, preserves profile/ride/sample/unrelated result data, writes a new completed score and verifies it survives two independent database reopens. The full historical migration chain also opens and validates as schema 10.
- **232 complete rides / 72.5 simulated hours passed**: 100 named +16 random courses at adult and Kid paces. Eight extra 30-minute speed traces cover 0/60/140/200 rpm. Zero audit failures, including section consistency, approach allowances, maximum lane jumps, recovery preservation, mine clearance and ghost coverage. Adult/Kid Nightfall longest empty approaches remain 19.35 /38.2 actual seconds in these traces.
- Signed real-sensor APK build and Android lint passed: no lint errors, 79 warnings. Fresh exported `games.pck` byte-matches the APK asset. A headless run of the extracted pack verified current course/rules/targets, 3,600 bomb rewards, committed preview, 100 ms settling, tabular font/license, ghost endpoint behavior, Lane Smash as the only selectable game and Auto graphics default.

## Signed artifact

- Package: `dev.digitalducktape.openride.neon`
- Version: `36` / `1.2.0-lane-smash.29`
- APK: `work/openride-neon-36.apk` (outside Git), 204,449,933 bytes
- APK SHA-256: `68053f7fbcf935aa5bc0eb82453b2f92db1003182c81c271a762b63319ea2ff2`
- Embedded/exported PCK SHA-256: `ada5fc52540bcedbcd0d81d87cf83fab288d0b863a4a612b20fb7cb574f8b7cc`
- Signing certificate SHA-256: `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773` (same durable signing identity as prior installed builds)

## Device installation

Installed successfully in place over paired Wi-Fi ADB on **December 8, 2026** on the Original Bike (`PLTN-RB1VQ`). Before installation, the rider was on a completed-ride result screen; returning to the track selector confirmed there was no active ride to interrupt. `adb install -r` returned Success. Android reports code 36 / `1.2.0-lane-smash.29`; the package UID and original install timestamp are unchanged.

First launch completed the reset. Private before/after automatic-backup snapshots verified **27→0** Lane Smash attempts (including score and ghost payloads) and **22→0** corresponding visit results. The profile, 20 workout records and 15,701 telemetry samples compare identically before and after. The rewritten backup contains the cleared state. These snapshots remain outside Git.

The restarted selector displayed **No previous ride at this difficulty** and **Bike connected · ready**. Music and Sound effects are On; the existing Best-ride ghost preference is Off and was left unchanged. The app is left on the track selector. No test ride was added. Captured startup logs contain no fatal exception, ANR, script or parse error. Existing platform/JDWP/ION/XR warnings remain; this startup check does not establish long-session GPU/thermal stability. One-time persistence of newly earned scores is covered by the real-database regression above, without adding artificial scores on the owner's Bike.
