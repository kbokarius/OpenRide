# Revision 30 — double Power Bursts across the catalog

## Request and authored counts

Rebuild every track with twice as many Power Burst sections, reinstall on the Peloton, commit and push. The owner additionally requested another score reset, superseding the earlier instruction to preserve the newly earned scores for this update.

| Duration | Generator 14 bursts | Generator 15 bursts | Complete work/recovery cycles |
| --- | --- | --- | --- |
| 10 minutes | 6 | **12** | 10 |
| 15 minutes | 10 | **20** | 15 |
| 20 minutes | 13 | **26** | 20 |
| 30 minutes | 20 | **40** | 31 |

Each of the 25 named tracks per duration and every seeded random track follows these counts. Counts describe the complete authored road; actual encounters depend on cadence, timed incoming attacks and the active-time cooldown/finish. The names, durations, palettes, backgrounds and seeded paths remain available.

## Work and recovery layout

The generator repeats a three-group wave:

1. Collect + Pedal Speed, in seeded order.
2. Pedal Speed + added Power Burst + original Power Burst; the first two may swap.
3. Added Power Burst + Collect + original Power Burst; the first two may swap.

Every group stays in one work lane (3–6) and finishes with a full **15-road-second Collect recovery** in a lower lane (2 or 3). There are at most three work sections and two bursts before recovery. The added burst is **5 road-seconds**; the original retains the existing **5/6/7-second** deterministic variation. Collect and Pedal Speed stay at least **10 road-seconds**. Same-lane sections have a clear **2-second minimum gap**. Ordinary lane changes keep nine road-seconds of approach and never jump more than three lanes. The first two warm-up sections are unchanged; active-time cooldown/attack handoffs keep their full-section commitments.

Across a complete three-group wave, ten seconds of ordinary work become two five-second bursts, with one extra two-second gap. All previous complete cycle counts still fit the selected duration. The same work-section helpers drive both generation and resistance-exposure balancing, avoiding timing drift. Seeded ordering preserves distinct named tracks. Up to 128 lane-order candidates jointly balance resistance exposure and Pedal Speed demand (early-exit tolerances 1% / 1.5%; best candidate retained otherwise). Authored resistance-exposure spread is checked across all 25 tracks per duration (max/min below 1.025).

`NeonCourse.validate` permits close burst pairs only for new course ≥18, inside the same work cycle and lane. New bursts must be 5–7 seconds. Between groups, the prior 30-second burst separation still applies, including the full easier recovery. Workout validation rejects more than two bursts or three work sections before recovery. Old snapshots retain the older 30-second separation between every burst.

## Versions, scoring and compatibility

New catalog: **course 18 / generator 15 / scoring 16 / envelope 1**. Layout fingerprints change; the scoring formulas do not. Bomb averages remain **85 / 70 rpm** in adult lanes 3–4 / 5–6, with Kid at **42.5 / 35**. Blast pass reward stays 3,600; holds score zero; hits cost up to 1,800. Speed-weighted burst points and star rules are unchanged. More burst opportunities can raise total points; no score normalization or stealth penalty was added.

The frozen `catalog_v14.gd` test fixture preserves the previous generator independently, allowing exact old/new count comparison and saved-layout compatibility tests. Historical tests now use real historical layouts instead of assigning old version numbers to new paired-burst roads. Kotlin/Godot record validators still accept scoring versions 1–16. No bridge payload change or new per-frame rendering code.

## Second one-time score reset

Build **37 / 1.2.0-lane-smash.30** adds `MIGRATION_10_11`, separate from build 36's `MIGRATION_9_10`. On the first database open after this update it removes Lane Smash attempts (scores, last/best records, history, pending checkpoints and ghosts) and `game_results` rows with `gameId = 'neon_vector'`.

Room commits the deletion and schema version 11 atomically. Subsequent starts/in-place updates preserve newly earned records. Profiles, workout telemetry (`rides`/`ride_samples`), audio/graphics settings and unrelated game results remain. Retained profiles prevent automatic empty-database restoration from bringing cleared scores back. The normal backup observer rewrites the cleared state. Table definitions are unchanged; schema 11 is the durable completion marker. Desktop JSON records are unaffected. Installing uses `adb install -r`, with no uninstall or clear-data command.

## Validation

- New regression failed against the previous burst counts; the new schema-10 migration regression failed before the second reset was implemented.
- **92 Godot cases passed** across the new catalog regression, revisions 29/28/27, incoming fire, workout flow, benchmarks, catalog/render geometry, section flow, speed-weighted burst scoring and course validation. The final catalog suite rerun passed all 20 cases after updating historical assumptions about burst length and consecutive burst pairs; the other 72 cases passed in the final combined run.
- Exact doubling and full section/transition checks cover **100 named +260 seeded random courses**. All 100 named event layouts are distinct. Repeated seeds are deterministic; legacy snapshots keep their original fingerprints/rules. Malformed pairs (short gap, third burst, old version) are rejected.
- **44 Android cases passed**: 12 migration, 14 records, 7 automatic backup and 11 backup/restore. Actual SQLite upgrades from both schema 9 and schema 10 clear scores once, retain unrelated data, and preserve a newly inserted completed score through two database reopens. The full historical migration chain validates schema 11; exported table definitions match schema 10.
- **232 full rides /72.5 simulated hours passed** on the final layout: 100 named +16 random courses each at adult and Kid paces, plus eight 30-minute traces at stopped/60/140/200 rpm. Zero failures for section commitment/full lengths, no empty lane visits, transitions, recovery, mine clearance, incoming shots and ghost coverage. These traces encountered 880 adult and 446 Kid bursts in total. Nightfall encountered 4/6/8/13 adult and 2/3/4/7 Kid bursts across 10/15/20/30 minutes; this illustrates why authored counts and encountered counts differ.
- The final 25-track, 20-minute Challenging simulation averages **178,333.84 points** (160,998–216,506). Simulated mechanical work averages 258,611.49 J (253,093.50–263,365.40), a 4.06% max/min spread. These are controlled traces with prescribed cadence/watts and occasional misses, not a guaranteed real score or physiological measurement.
- Signed real-sensor build and Android lint passed (no errors, 79 warnings). The fresh exported PCK byte-matches the APK asset. Running the extracted pack verified all four doubled burst counts, course 18/generator 15/scoring 16, unchanged bomb targets/rewards, committed sections, 100 ms settling, tabular font/license, ghost endpoint behavior, Lane Smash-only registry and Auto graphics default.
- Code review checked deterministic bounded generation, shared timing calculations, version-gated validation, frozen legacy fixtures and transactional reset registration. There is no new render loop, signal/timer lifecycle or per-frame allocation path.

## Signed artifact

- Package: `dev.digitalducktape.openride.neon`
- Version: **37 / 1.2.0-lane-smash.30**
- APK: `work/openride-neon-37.apk` (outside Git), **204,451,597 bytes**
- APK SHA-256: `ea4b7f2705e645ddc74e0a3428d178312478a684fd686dcef8a698837345d608`
- Embedded/exported PCK SHA-256: `be9dc609420dcdf6f57b5bef7950ca7b4f4521120a3cde2f0904eeacf8e8302a`
- Signing certificate SHA-256: `45820456eab35d1a56adbc29d2ef7f09369b94d41f101868f5bb354ac3903773` (same signing identity as prior installed builds)

## Device installation

**Installation is pending; the Bike still has build 36.** The initial Wi-Fi connection worked and showed a completed Nightfall result screen, then the track selector with Bike connected · ready. No active ride was interrupted. Before-update package details, screenshots and the automatic backup were saved privately for later comparison.

The Godot export restarted the laptop's ADB server. Reconnecting afterward reaches the Bike's TLS port but fails with `SSLV3_ALERT_CERTIFICATE_UNKNOWN`: the Bike rejects the saved debugging identity. The user has been asked to open **Wireless debugging → Pair device with pairing code** and supply its code plus pairing IP/port. Do not mark build 37 installed or its score reset applied until pairing, `adb install -r`, restart and backup comparison succeed. Signing and build verification are already complete.
