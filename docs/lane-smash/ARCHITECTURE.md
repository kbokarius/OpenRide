# Architecture

## Ownership

| Component | Responsibility |
| --- | --- |
| Android `NeonSettings`, `NeonRecords` and game bridge | Validate plans/records; deliver ordered sensor batches and active clock; persist attempts in Room |
| `NeonSetup` | Sole landing screen, track/duration/difficulty selection, settings and ride history |
| `LaneSmashCatalog`, `NeonCourse` | Generate seeded content, validate snapshots and calculate comparison fingerprints |
| `NeonRules` | Authoritative 10 ms scoring, distance, lane settling, sensor validation, machine-gun fire over cadence sections and star credit |
| `LaneSmashBarrage` | Fixed incoming-shot targets, impact timing, hit/pass/held-back outcomes |
| `NeonBenchmark`, `LaneSmashBenchmarkCard` | Select compatible personal best/last metadata across versions and present the pre-ride target; exact comparison keys stay unchanged |
| `NeonVector` | Coordinate input, rules, render state, HUD, sound, ghost, saves and the automatic graphics tier |
| `NeonTrack` | The 3D view's SubViewport and its tier (resolution, MSAA, bloom), the lens pass, and the drawn HUD pieces: lane dock, track chip, progress line, floating numbers |
| `LaneSmashSteering` | Smooth within-lane resistance position, fast threshold shifts, target-lane fade weights and left/right HUD cues; presentation only |
| `NeonSpace` | The 3D scene: fixed road chunks, chase camera, marker pools, shards and shockwaves; owns the components below |
| `LaneSmashBike` | The rider's motorcycle and the ghost's projection of it; cadence-driven rotors, wheels, thrusters and lean |
| `LaneSmashScenery`, `LaneSmashEnvironment` | Gantries and light streaks fixed along the route; the music-reactive sky |
| `LaneSmashSections`, `LaneSmashBombs`, `LaneSmashBarrageSpace`, `LaneSmashGunfire`, `LaneSmashAttacker` | Section floors and gates, road mines, Incoming Fire, machine-gun fire, and the raider model both attacks share |
| `LaneSmashFx` | Bounded pools of sparks, energy blasts and beams |
| `LaneSmashCadenceGauge`, `LaneSmashBarrageGauge`, `LaneSmashBikeGaugeAnchor`, `LaneSmashCelebration` | Cadence/bomb gauges beside the bike share bounded placement; state/drawing only, fed by rules projections and cadence targets. The gunner uses the same cadence preview signal |
| `LaneSmashGovernor`, `LaneSmashDragScroll` | When the automatic graphics tier steps down; finger scrolling for lists of buttons |
| `LaneSmashLook`, `LaneSmashMenuTheme`, `LaneSmashSpectrum` | Art direction (meaning colours, palette lift, shared materials, the eased music levels and the colour pulse the interface uses), the one interface theme, and the eight-bar music meter |
| `Hud`, `NeonStatus`, `PointRollup` | Display metrics/instructions and animate counters without changing authoritative points |
| `Jukebox` (autoload), `LaneSmashMusicPanel` | The persistent soundtrack, its live spectrum analysis, and the track picker and seek slider |
| `GameOptions`, `LaneSmashAudioControls`, `AudioDirector`, `LaneSmashSound` | Persist shared switches and the automatic graphics tier; route music/effects; play event cues and the power, engine, charge and gun beds |

Rules contain no scene nodes or wall clocks. Renderers cannot award points. The machine-gun view reads `NeonRules.gunfire()` and `gun_hits`; the jukebox's analysis values reach only shaders and effects. Contact signals drive effects/sounds; the rules independently apply lane, cadence, power and collision eligibility. The game synchronizes the exact **net** rules total to `Effort`, including decreases after bombs. Only positive deltas emit its award signal.

## Input and timing

The native/local bridge supplies ordered samples with delivery sequence, received timestamp, cadence, watts and resistance. Repeated values still need fresh delivery timestamps. Input batches also carry active elapsed time, epoch and overflow/freshness flags.

**What pauses a ride.** Sensor silence of more than 1.5 s, a sample-buffer overflow, or a display stall: more than `STALL_MS` between two polls of the ride clock (`NeonTimeline` in the app, `NeonLocalInput` on a desktop, and the same limit on the game's own frame time). `STALL_MS` is **1,000 ms**. Until revision 13 it was 250 ms, which on the bike's tablet treated ordinary long frames (a shader compiling the first time an attacker or a blast is drawn, a track loading, the graphics tier changing) as interruptions: the recovery card, with End Ride on it, flashed up and the ride resumed by itself a few seconds later. A shorter hitch loses nothing: every sensor delivery during it is still in the five-second sample buffer with its own timestamp and is replayed in order. Every pause is logged (`OPENRIDE_GAMES lane_smash pause reason=… at_ms=… sample_age_ms=…`) so an interruption on the bike can be explained from `adb logcat`. The bridge contract and JNI details are in [GAMES.md](../GAMES.md).

Rules advance in 10 ms steps, integrate distance with fractional carry and record a ghost sample every 100 ms. There is a one-second power smoothing window for presentation; power points integrate measured input, not the animated meter. Rendering at 30/60/120 fps must not change outcomes.

The user finishes the selected duration or ends early. Stopping pedalling consumes time; no rider-controlled pause exists. Ride settings and End Ride confirmation do not pause. Sensor loss, invalid/overflowed batches or a display stall freeze rules and native time. Fresh stable input triggers automatic recovery and an unscored countdown. See the player guide for visible prompts.

## Storage and replay

An attempt saves before play, every five active seconds, on interruption and before results. Pending attempts recovered after a process exit become interrupted. Final saves are idempotent; a late checkpoint cannot rewrite a finished attempt. Storage failure exposes Retry save. Android uses Room schema 11; desktop uses isolated JSON records through the same request protocol.

Records contain the exact course snapshot, scoring/envelope versions, difficulty, result, penalties and ghost trace. Summary history omits detailed event/shot traces. The latest 50 attempts are shown; per-track last/best queries are independent of that list limit. Only completed eligible rides replace the best ghost. Partial rides remain visible in history.

Comparison identity includes rider, course fingerprint, difficulty, scoring version, envelope version and reference power. Visual `presentation` data is excluded from the scoring fingerprint. New courses use **course 20 / generator 16 / envelope 1**, with scoring **18 for new Kid mode v2 / 17 for adults and saved Kid v1**. Course 17 keeps its original generator-14 layout. Course 16 retains midpoint bomb targets (15); course 15 retains original fixed bomb targets (14); course 14 retains scoring 13. Saved course 13 retains scoring 12. Course 12 explicitly retains scoring 11 and its original mine-free gaps. Course 10 introduces lane-checked rapid drops and an active-time cooldown. `NeonRules.events`, `NeonRules.hazards` and the barrage schedule are runtime copies used by scoring, visuals, sound and recaps; reflowing a full-section attack handoff or creating the cooldown tail never modifies the stored `course.events` or its fingerprint. Course 9 selects the cadence sweet spot (scoring 8) and generator 6 separates the sections with empty road (revision 13); both storage implementations accept scoring versions 1–18. Course 8 selects machine-gun fire (scoring 7); generator 5 (revision 12) changed the layout itself (cadence targets, section lengths, burst placement, the recovery lanes), so every track generated now has a new fingerprint and separate last/best records, and rides saved on generator 4 keep replaying their own snapshot. The world's three-to-one stretch is presentation only and is not part of any fingerprint. Course 7 snapshots keep scoring 6 (no gunfire); older ones keep their original point scale and dodge rules. Existing bests are never multiplied or reinterpreted. The explicit build-36 and build-37 migrations below each remove Android bests once at their respective database upgrade. Exact-version records remain separate; revision 25 also exposes compatible earlier-version rides as labeled personal benchmarks. The result adds `gunfire: {hits, penaltyUnits}` and `sweetSpot: {bonusUnits}` inside the existing versioned JSON payload; those fields do not require a schema change. Revision 29 adds the separate one-time data reset below.

### Personal benchmarks and pre-ride loading (revision 25)

`state.trackStats` retains its exact-key totals and adds compact `last`/`best` summaries: attempt/rider/key/course identity, duration, status, score, update time, difficulty, reference power, score scale, envelope, lane bands, Kid cadence percentage and `kidModeVersion` (absent means 1). Room selects last/best attempt IDs without changing the schema, then parses snapshots one at a time on its existing IO worker. Desktop derives the same summaries before discarding courses/traces. Neither the 50-row history limit nor a course fingerprint change hides these summaries. Only the selected ghost is fetched in full through the existing owner-bound `get` request.

`NeonBenchmark` selects the highest completed compatible score and the latest final attempt for the same rider, course ID (including duration/random seed), difficulty, reference power, point scale, envelope, resistance bands, Kid cadence mode and Kid tuning version. JSON lane-band numbers are compared numerically. Ties use oldest achievement time, then attempt ID. Exact-key historical records remain supported. A different comparison key is labeled **Different track version**; these are personal targets, not claims that changed rules are identical. New higher scores naturally replace older benchmarks; partial attempts never do.

`NeonVector` loads any saved replay, summaries and selected trace during prepare. Its intro visual updates once when ready; `Game.intro_ready()` keeps the existing countdown from advancing while storage is pending. The attempt and independent ride clock still begin through the existing pending-save/start path. Failures use the existing retry/error flow. The selector caches score text per track/difficulty/reference and invalidates it after reloading records. There is no per-frame storage query.

### Ghost playback coverage (revision-25 follow-up)

`LaneSmashGhostPlayback` owns the replay cursor and indexes contiguous 100 ms sample spans once at load time. It updates distance/lane interpolation, measured cadence, opacity and availability without storage IO or per-frame trace copies. It fades over 500 ms at incomplete span boundaries, hides missing time, resumes only where samples exist, and clears stale output at an exhausted trace. A complete stationary tail remains visible; zero recorded speed is valid. The final sample of a full ride derives cadence from its preceding sample, including when playback jumps directly to the finish.

`NeonVector` configures playback when assigning the loaded trace, passes opacity through `NeonTrack` to `NeonSpace`, and supplies the preview's coverage message. The existing once-per-second HUD replaces missing comparison values with `GHOST RECORDING UNAVAILABLE` or `GHOST RECORDING ENDED`. Coverage does not reject or rewrite a completed score: existing record validators, best selection, bridge payloads and Room schema remain unchanged. See [hardening details](../specs/lane-smash-ghost-hardening.md).

### Android settings and ghost visibility in build 42

On Android, `AudioDirector._ready` calls `GameOptions.restore_lane_smash_defaults_once` before applying the user's audio choices. The first run removes Lane Smash overrides for each rider, legacy rider audio keys, shared audio choices and the cached automatic graphics tier. It saves the settings and `shared/lane_smash_settings.defaults_revision = 1` together via a temporary file and rename. A load or write failure leaves the old file in place for a retry on next startup. The marker is independent of the APK version and applies on a fresh install too. Subsequent launches and updates preserve user changes. Room data and desktop settings are outside this reset.

`NeonVector` binds the countdown and the in-ride switch to the rider who started the ride. `NeonTrack.set_benchmark` retains the final best score independently of replay coverage. The signed difference compares whole points at equal active times, using the last 100 ms sample and the current unanimated score. Numerical updates run at 1 Hz. A rider switch, coverage boundary or visibility change refreshes the label immediately. The ghost preference affects only the motorcycle, its marker and distance text.

`NeonSpace.ghost_view_alpha` captures the distance, overlap and horizon fades independently of recording coverage. `NeonTrack.ghost_marker_alpha` also accounts for the camera edges and the lane dock. It fades a 2D motorcycle badge into the recorded lane as the 3D projection disappears. The marker uses the same coverage fade as the motorcycle. It requires a valid lane and adds no viewport, replay simulation or storage request.

## Difficulty mapping

`NeonRules` owns adult seven-point lanes and Kid 3.5-point lanes. Kid modes v2 and v3 start at 7; legacy mode v1 starts at 0. Static `band`, `lane_for`, `clamped_lane_for` and `band_center` accept an optional Kid mode version, defaulting to the v2/v3 bands. Runtime consumers use `rules.lane_band` / `rules.lane_center` or explicitly forward `rules.kid_mode_version`, so saved rides never inherit new bands by accident. The selector, HUD, steering, scenery, rapid strikes and scoring all use this mapping. Android carries the `kid` difficulty unchanged into the plan.

`NeonCourse.for_difficulty` prepares new current Kid snapshots with `kidModeVersion: 3` and explicit cadence endpoints. It is idempotent and never retunes saved `kidCadencePercent: 50` snapshots or existing mode metadata. Current adult snapshots are returned unchanged. Kid fingerprints normalize JSON numeric representation; saved adult fingerprints and comparison keys remain unchanged.

Scoring 18 separates `burst_point_units` from `burst_base_units`: new Kid pays adult points at an equivalent charge percentage, while its charge goal and star-credit weight remain at the easier Kid baseline. Native and desktop record validators accept 1–18; benchmark summaries include the Kid mode version and both selection paths enforce it. Room 11→12 separately resets Kid scores and ghosts at the first upgrade to v3. See [revision 36](../specs/lane-smash-v36.md), [revision 34](../specs/lane-smash-v34.md) and [parameters](PARAMETERS.md#resistance-cadence-and-guidance).

## Settings

Music and sound effects use `shared/lane_smash_audio` in `user://game_options.cfg`, shared across screens and riders. Existing per-rider music is migrated once when read. Ghost, motion and the Graphics choice (Auto / High / Performance; Auto by default from revision 18) remain per-rider; the tier Auto last settled on is stored per device under `shared/lane_smash_graphics`. A failed write rolls back the cached choice and presents an error. These local preferences are separate from ride backups.

AudioDirector applies persistent mute gates independently of host/segment volume refreshes. Sound effects gates both SFX and spoken countdown cues; music uses its own bus. Re-enabling a switch resumes future effects/current power charge rather than replaying missed events.

## Resource boundaries and validation

Motorcycle geometry is built once into cached body, front-wheel, rear-wheel, rotor, flame and underglow meshes. Rider and ghost share the meshes but own their materials; widening the rear tyre changes no scoring/collision constants or comparison keys. Exact dimensions and performance limits are in [Parameters](PARAMETERS.md).

The renderer retains bounded target/effect pools and reuses meshes: 112 markers per kind, 192 shards, 12 shockwaves, 192 sparks, 8 blasts, 8 beams, 40 mines, 36 tracers, 8 gantries and 96 light streaks. Scenery slots are rewritten only when a piece enters the window. Every surface is unshaded and lit in its shader; the scene has no engine lights or fog. Audio uses pre-rendered short WAVs, the existing effect player pool and one player per bed (power, engine, charge, gun); it does not synthesize or allocate a new player per contact. The jukebox streams one track at a time, loaded on a worker thread. Score counters reuse two small interpolation objects. In-ride audio controls are removed when the game exits.

Use the focused gdUnit4 suites, `play_neon_vector.gd`, `audit_lane_smash_tracks.gd`, `calibrate_lane_smash_scores.gd`, `soak_lane_smash.gd`, Android unit tests and signed export verification. For the look, `capture_lane_smash_look.gd` renders stills of any moment of any track with simulated sensors (optionally with synthetic music), and `capture_lane_smash_models.gd` renders the models on a turntable. Tests/captures use isolated storage. Signed revision 20/code 28 includes the revision-19 gameplay, rear-tyre follow-up and Kid difficulty, and was installed over Wi-Fi on the owner's Original Bike tablet. The selector, sensor connectivity and initial ride rendering were checked with no fatal/script error entries in the captured log (see the [revision-20 record](../specs/lane-smash-v20.md)). Startup warnings remain; this check does not establish sustained device GPU performance, thermals or crash-free operation.


Revision 19 separates the pass-resolution timestamp from the physical impact timestamp. The rules tick awards once at clearance, while the view and sound observe resolution/impact separately. Generator 8 changes section lengths, paired cadence bands and mine coverage; therefore last/best/ghost comparisons are intentionally separate from older layouts. History remains readable, and the test-only generator-7 fixture exercises old snapshot rules without regenerating them with new content. No Room or Drizzle schema change is involved.


## Revision 21: lane commitments and local feedback

Committed-lane handoffs and speed-weighted burst scoring are versioned as course 12 / generator 9 / scoring 11. Course 11 maps explicitly to scoring 10 and preserves the prior attack/cooldown and energy rules. Kotlin record validation accepts the new version; the database schema is unchanged. Raw burst joules remain separate from integer weighted microjoules; rendered charge and counters read the weighted reward, never set it.

`completing_section` retains the finished event cursor for the 700 ms final-marker fade before a deferred attack. No scoring runs during that fade, but the view can show its completion effect. Cooldown finishes an active section or honors an announced approach before descending. Every renderer/prompt sees the runtime event list; the stored course hash is unchanged during a ride.

The edge-warning shader uses five scalar weights and a bounded near-bike distance window on the existing deck. Gauges reuse their anchor/style objects and render a fixed number of primitives. Revision 21 was subsequently packaged as signed build 29 and installed in place over Wi-Fi at the owner's request. The selector displayed Bike connected · ready; no ride was started for this installation. See the [build and device record](../specs/lane-smash-v21-installation.md).

## Resistance delivery and feedback (revision 23 / build 31)

The Original Bike V1 service pushes timestamped frames into `BikeSampleBuffer`; `InputBus` and `NeonVector` read available input each rendered frame. `NeonRules` consumes those timestamps in 10 ms ticks without smoothing resistance. The separate 100 ms lane-settling rule (150 ms for saved scoring ≤12) only gates scoring; steering reads the latest resistance directly.

The V1 callback request is now 100 ms (previously 200 ms), reapplied on reconnect and logged with the firmware’s return value. Failure to set the rate does not disable the existing callback. Other interfaces and the fallback poll remain unchanged; this is not a claim that firmware measurements or pushes arrive at the requested rate. `RideMetrics` exempts only resistance from its text timer. `NeonStatus` invalidates its text cache on resistance changes and uses actual band membership for steering copy, not scoring eligibility. Course, scoring, resistance mapping and comparison identities are unchanged.


## Gap-mine scheduling (revision 24 / build 32)

`LaneSmashHazards.generate_guarded` adds deterministic gap rows around the unchanged `generate_dense` section schedule. Placement follows authored lanes, not the rider's current resistance. Saved course 13 validates gaps against the previous event, the adjustment allowance and the next target. Earlier course versions use the existing validator and generator unchanged.

After Incoming Fire, `NeonRules._restart_after_barrage` rebuilds the future schedule with the actual exit lane and upward-quantized road position as context for the first gap. New hazards are appended after resolved entries with unique return IDs. The same `hazards` array drives contact, visual placement and feedback. The 40-instance renderer, 4,096-hazard input bound, collision code, penalty formula and database schema are unchanged. Hazard generation is outside frame/tick hot paths; no per-frame gap queries or extra scene nodes were added.


## Revision 26: committed sections and delivery diagnostics

`NeonRules.render_event_limit()` bounds both floor-zone and marker previews to the current committed event (plus its preceding completion), and suppresses ordinary geometry during incoming fire. Cooldown retains a pending event and its state rather than replacing its type. New pass bonuses are separate from unchanged avoidance star credit. `BikeSampleBuffer.statistics()` measures actual delivery timestamps without refreshing sensor state; the source logs summaries every ten seconds. Fallback Binder polls run on IO at 100 ms. No Room schema or bridge payload changes. See [validation and device measurements](../specs/lane-smash-v26.md).


## Revision 27: fixed attacks and recovery ownership

Course 15 / generator 12 maps to scoring 14. `LaneSmashCatalog` authors explicit `role` and `cycleIndex` metadata, complete 2/2/3-section work groups and one lower Collect recovery each. A maximum of 64 seeded candidate lane orders balances resistance exposure during generation, outside render/tick paths. `NeonCourse.validate` independently validates that contract.

`LaneSmashBarrage` owns the fixed per-lane clearance distance, lock timestamp, 11-second deadline and per-shot blast depth. New shots never collect/use the rolling cadence buffer; old snapshots retain it. At a complete warm-up/recovery boundary, `resumeEventIndex` identifies the preserved recovery after the replaced work group. `NeonRules` freezes the ordinary cursor during fire, then skips only the replaced work group and rebases the intact recovery/tail/hazards. Stored snapshots remain immutable. Late attacks are cancelled together, even when their postponed timestamps lie beyond the ride.

Gauge, blast geometry and collision share per-shot clearance dimensions. Records accept scoring 1–14; Room stays at schema 9 and bridge payload shape is unchanged. See [revision-27 tests and research](../specs/lane-smash-v27.md).


## Revision 28: shared cadence proportions

Course 16 / generator 13 selects scoring 15. `LaneSmashCatalog.WORK_CADENCE` and `CADENCE_RANGE_RPM` supply both authored Pedal Speed bounds and the bomb clearance midpoint. `LaneSmashBarrage.pass_cadence` receives the ride’s scoring version, preserving scoring-14 fixed 90/75 rpm targets and older adaptive shots. Kid scales the adult midpoint by exactly 0.5 without whole-rpm rounding. The resulting locked shot already drives distance, collision, gauge and prompts. No render loop, allocation pool, timer or bridge payload change is needed. Kotlin records now accept scoring 1–15; Room stays at schema 9. See [revision 28](../specs/lane-smash-v28.md).

## Revision 29: upper-half targets and one-time reset

`pass_cadence` selects band minimum + 0.75 × shared range for scoring 16, then halves for Kid. Scoring 15 still uses 0.5; scoring 14 keeps its original constants. New comparisons carry course 17 / generator 14. Gauge, physics and collision still consume one locked shot.

`MIGRATION_9_10` deletes `neon_attempts` and `game_results WHERE gameId = 'neon_vector'`. The exported schema-10 tables are identical to schema 9; the new database version is the durable completion marker. Room's upgrade transaction covers both deletions and the version update, so later opens/in-place APK updates do not reset new scores. Profiles, `rides`, `ride_samples`, settings files and unrelated game results are untouched. Retained profiles prevent empty-database automatic restoration; the normal backup observer writes the cleared score state. An explicitly restored old backup is a deliberate restoration, not another reset. Desktop JSON stores are unaffected.

The migration regression opens a real schema-9 SQLite database through Room, verifies old scores/ghosts and comparison summaries are gone while ride data remains, writes a new completed score, and verifies it survives two independent database reopens. Existing backup/restore and records tests cover the unchanged persistence paths. See [revision 29](../specs/lane-smash-v29.md).

## Revision 30: paired bursts and a second requested reset

In historical revision 30, `LaneSmashCatalog._work_kinds`, `_section_length` and `_work_length` defined the shared 2/3/3 work rotation used by both section generation and the lane-exposure balancer. This avoids separate timing formulas drifting. Up to 128 deterministic lane-order candidates are scored jointly on resistance exposure and cadence demand; seed-based swaps of the first two sections preserve catalog variation. The second and third groups each carry two bursts. Across a complete three-group wave, ten seconds of ordinary work become two five-second bursts, with one extra two-second gap; full cycle counts still fit each selected duration. Only setup-time deterministic generation changes; render pools and per-frame work are unchanged.

`NeonCourse.validate` permits close burst pairs only for course ≥18 inside the same work cycle/lane, with at least two seconds between bursts. Between groups it retains thirty seconds; `validate_workout` requires a full easier recovery and caps work at three sections/two bursts. Old snapshots keep the prior burst-spacing contract. A frozen generator-14 fixture independently checks exact doubling and replay compatibility.

`MIGRATION_10_11` is a separate, owner-requested reset for the new layout, not a change to or rerun of `MIGRATION_9_10`. It removes Lane Smash attempts/ghosts and corresponding visit results inside Room's upgrade transaction. Profiles, ride telemetry and settings remain. The version-11 marker makes subsequent starts/in-place updates preserve new scores. Migration regressions cover both schema-9 and schema-10 sources, plus saving and reopening new scores. The exported table definitions stay identical. See [revision 30](../specs/lane-smash-v30.md).

## Revision 31: per-track burst density

`LaneSmashCatalog._work_plan(minutes, level)` replaces the earlier timing helpers with a single kind/length plan shared by generation and lane balancing. Named index modulo three and random seed modulo three select 1×/2×/4× densities. Metadata `powerBurstLevel` / `powerBurstCount` travels in the immutable course snapshot and is validated against actual events. Supercharged extends same-lane work groups to five full sections; the ordinary cursor and complete-group attack replacement already support arbitrary group sizes. Historical course ≤18 keeps its original validation limits. The menu uses one shared summary formatter, with event-count fallback for historical replays. No per-frame generation, new render pool or database change. See [revision 31](../specs/lane-smash-v31.md).

## Revision 32: one authoritative burst charge

`NeonRules._apply_burst_travel` clips the previous/current distance segment to exact burst boundaries before cooldown or attack handoffs can change the cursor. `burstWorkUnits` is integer watts × milli-rpm × micrometres. `burst_goal_work` normalizes by the whole section length and the fixed adult/Kid references. The integer comparison unlocks scoring at 100%; point credit and star credit are separate. `burst_percentage`, `burst_readout` and `burst_target` are read-only views used by the floor, completion and beside-bike gauge.

`LaneSmashBurstGauge` owns only easing, colors, layout and result animation. Its count is floored so 99.9% never reads 100%; successful completions settle to the authoritative final value before popping. `NeonTrack` forwards completed zero-point bursts too, enabling the red failed result without a success celebration. Bomb/burst/cadence panels share bounded placement and exclusive drawing. No additional viewport, render pass or mesh pool is added.

Course 20 maps to scoring 17; courses 17–19 explicitly retain scoring 16. Generator 16, density metadata, Room 11 and bridge envelope 1 are unchanged. Kotlin/Godot validators accept scoring 17. Old snapshots, scores and compatible labeled ghosts remain readable; this build adds no reset. See [formula and verification](../specs/lane-smash-v32.md).
