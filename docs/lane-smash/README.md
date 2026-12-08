# Lane Smash — living technical reference

Current source: revision 29, with bomb escape averages at the centre of the upper half of Pedal Speed bands: **85 / 70 rpm adult; 42.5 / 35 Kid** in lanes 3–4 / 5–6. Course 17 / generator 14 / scoring 16 preserves older saved rules. Build 36 upgrades Room from 9 to 10, clearing Lane Smash scores/history/ghosts once; subsequent opens and in-place updates keep new records. Profiles, settings and ride telemetry are preserved.

Signed build **36 / 1.2.0-lane-smash.29** was installed over Wi-Fi on December 8, 2026 and restarted to the sensor-ready selector. Old scores/ghosts are cleared; profile and workout telemetry are verified unchanged. See the [revision-29 installation record](../specs/lane-smash-v29.md#device-installation). The prior build-34 measurement found V1 callbacks averaging about 100.2 ms without fallback polling; this tuning does not alter the sensor path.

This directory describes the current game. Versioned files under `docs/specs/` preserve past decisions and validation; they are historical when they disagree with this reference.

| Document | Purpose |
| --- | --- |
| [Architecture](ARCHITECTURE.md) | Components, data ownership, lifecycle, persistence and compatibility |
| [Parameters](PARAMETERS.md) | Exact timings, distances, cadence/resistance bands, bomb spacing, score animation and motorcycle geometry |
| [Rules and courses](RULES.md) | Steering, speed, course generation, points, bombs and stars |
| [Presentation and audio](PRESENTATION.md) | Visual contacts, score animation, sound mapping and shared settings |
| [Player and installation guide](../LANE_SMASH.md) | Visible controls and installation |
| [Ghost finish assessment](GHOST_FINISH_ASSESSMENT.md) | Recorded late-ride stop, complete trace verification, and separate replay endpoint hardening opportunities |
| [Ghost playback hardening](../specs/lane-smash-ghost-hardening.md) | Coverage checks, half-second fades, honest endpoint messages and regression coverage |
| [Revision 29](../specs/lane-smash-v29.md) | Upper-half bomb targets, one-time score reset, build 36 and installation verification |
| [Revision 28](../specs/lane-smash-v28.md) | Bomb requirements scaled to Pedal Speed, saved-ride compatibility and source-only verification |
| [Revision 27](../specs/lane-smash-v27.md) | Fixed bomb distance/deadline, protected recovery, balanced seeded workouts and expanded validation |
| [Revision 26](../specs/lane-smash-v26.md) | Bomb rewards, section continuity, actual sensor diagnostics, tabular digits, tests and signed build 34 |
| [Revision 25](../specs/lane-smash-v25.md) | Pre-ride score target, cross-version personal benchmarks, ghost visibility and validation; signed build 33 and verified Wi-Fi installation |
| [Revision 24](../specs/lane-smash-v24.md) | Between-section mines, lane-change allowance, compatibility and validation; signed build 32 and verified Wi-Fi installation |
| [Revision 23](../specs/lane-smash-v23.md) | Resistance latency audit, faster reporting request, live steering feedback and brighter edge warning; signed build 31 and verified Wi-Fi installation |
| [Revision 22](../specs/lane-smash-v22.md) | Half-cadence Kid targets, unchanged adult records, signed build 30 and Wi-Fi installation |
| [Revision 21](../specs/lane-smash-v21.md) | Handoff/cadence audit, beside-bike bomb meter, edge warning and speed-weighted burst scoring |
| [Revision 21 installation](../specs/lane-smash-v21-installation.md) | Signed build 29, Wi-Fi update and verified sensor-ready selector |
| [Revision 20](../specs/lane-smash-v20.md) | Signed build 28, Kid/rear-tyre packaging, Wi-Fi installation and physical startup checks |
| [Kid difficulty](../specs/lane-smash-kid-mode.md) | Zero-based resistance, half-size lane steps, shared steering/bomb mapping and six-button selector |
| [Revision 19](../specs/lane-smash-v19.md) | Immediate pass rewards, smooth counters, sustained sections, continuous lane guidance and dense off-lane mines |
| [Revision 18](../specs/lane-smash-v18.md) | Auto graphics restored by default and on the Peloton |
| [Revision 17](../specs/lane-smash-v17.md) | High graphics by default; signed build and physical installation |
| [Revision 16 and validation](../specs/lane-smash-v16.md) | Slimmer motorcycle, visible jets, lane-checked bombs, work-lane progression and timed cooldown |
| [Revision 15 and validation](../specs/lane-smash-v15.md) | Visible bomb shooter, forward launch, signed Peloton build and checks |
| [Revision 14](../specs/lane-smash-v14.md) | Wider lanes, resistance steering, lane guidance and brighter power zones |
| [Revision 14 validation](../specs/lane-smash-v14-validation.md) | Steering update checks and limits |
| [Revision 13](../specs/lane-smash-v13.md) | Cadence gauge, section spacing and tablet rendering work |
| [Revision 12](../specs/lane-smash-v12.md) | The faster road, music on the track and the workout pass |
| [Revision 11](../specs/lane-smash-v11.md) | The visual makeover, soundtrack and machine-gun rule this builds on |

The product name is **Lane Smash**. Internal `neon_vector` names and the package `dev.digitalducktape.openride.neon` remain for compatibility. Only Lane Smash is registered/exported as a selectable game. The internal power reference is 150 W; there is no FTP or reference-power control. No Pause button, cosmetic unlocks or other games are available. The rider's machine is a motorcycle; `LaneSmashBike` replaces the earlier bicycle model.

Original research, including upstream stability and published Lanebreak difficulty ranges, remains under [research/lanebreak](../research/lanebreak/README.md). This fork uses original code, art and sound effects. Its soundtrack is three long-form mixes supplied by the fork's owner, with the original Night Drive loop as the fallback (see [Presentation and audio](PRESENTATION.md)).
