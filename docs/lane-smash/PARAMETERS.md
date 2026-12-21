# Current gameplay and presentation parameters

[Revision 35](../specs/lane-smash-v35.md) retains [revision 34](../specs/lane-smash-v34.md) gameplay tuning. See [Rules](RULES.md) for behavior, [Presentation](PRESENTATION.md) for controls and [Architecture](ARCHITECTURE.md) for persistence.

## Units and release state

- Player-facing lanes are **1–6**; stored `laneIndex` values are **0–5**.
- **Active seconds** are the ride clock. Stopping pedalling consumes them; a sensor interruption freezes them.
- **Road seconds** are distance divided by the maximum rules speed, 60 km/h. One road-second is 16⅔ rules-metres, drawn as 50 world metres. At positive cadence, actual seconds = road seconds × 140 / min(140, rpm × travel scale). Travel scale is 1.25 for Kid v3 and 1 otherwise. At zero cadence the road stops. Section lengths and mine spacing use road time. Attack timers and the final-minute cooldown use active time.
- The model uses design units, multiplied by `LaneSmashBike.SCALE = 1.3`. These dimensions describe game geometry, not a real motorcycle specification.
- Current source rules: course **20**, generator **16**, scoring **18 for new Kid rides / 17 for adults**, envelope **1**. Bomb clearance uses the centre of the upper half of the adult Pedal Speed band (75% through it), halved for Kid. Course 16 retains scoring 15 and midpoint targets. Course 17 keeps its generator-14 layout. Build 37 performs a second explicitly requested one-time Android score/ghost reset via Room 10→11; later updates keep new records. Course 15 retains scoring 14 and 90/75 rpm fixed paces. Course 14 retains scoring 13 and adaptive shots. Course 13 retains scoring 12. Course 12 retains scoring 11 and mine-free gaps; course 11 retains scoring 10; older saved snapshots and histories remain readable. New Kid snapshots carry `kidModeVersion: 2`; old Kid snapshots and all adult resistance bands remain unchanged.
- Signed APK **42 / 1.2.0-lane-smash.35**. See [validation and installation](../specs/lane-smash-v35.md).

## Course generation and pacing

Source: [LaneSmashCatalog.gd](../../games/games/neon_vector/LaneSmashCatalog.gd), [NeonRules.gd](../../games/games/neon_vector/NeonRules.gd).

| Parameter | Current value / behavior |
| --- | --- |
| Durations and catalog | 10 / 15 / 20 / 30 minutes; 25 named courses per duration, plus seeded random courses |
| Random selections | Seed determines layout, palette, background and fixed route; eight palettes and four backgrounds |
| Warm-up | Lane 1 Collect, then lane 2 Pedal speed; 10 road-seconds each; initial approaches 3 and 6 road-seconds; total 29 road-seconds |
| Work lanes | Lanes 3–6, each visited once per complete shuffled four-block wave; no consecutive identical work lane at a wave boundary |
| Maximum required lane jump | Three, including attack preparation, return and cooldown |
| Collect / Pedal speed length | 10 road-seconds each; at least 10 actual seconds at the speed cap |
| Power Burst count | 10/15/20/30 min: Standard 6/10/13/20; Boosted 12/20/26/40; Supercharged 24/40/52/80. Counts describe the full authored road; [section totals and percentages](../specs/lane-smash-v31.md#request-and-behavior) |
| Power Burst separation | At least 2 road-seconds inside one same-lane work group, at most 1/2/4 bursts for Standard/Boosted/Supercharged; at least 30 road-seconds between groups, including a full easier recovery. Saved course ≤17 keeps 30 seconds between every burst |
| Power Burst length | 5–7 road-seconds. Standard uses the original rotation, Boosted adds 5-second bursts; Supercharged distributes spare duration across three-burst groups and keeps four-burst groups at 5 seconds each |
| Ordinary block approach | 9 road-seconds before changing lanes |
| Same-lane inter-section gap | 2 road-seconds |
| Return after Incoming Fire | 6 / 7.5 / 9 road-seconds for a change of at most one / two / three lanes |
| Work / recovery rotation | Standard 2/2/3 sections; Boosted 2/3/3; Supercharged 4–5 (one regular + 3–4 bursts). Every group retains a full lower-lane recovery |
| Recovery | One 15-road-second Collect in lane 2 or 3 after each group, strictly below both neighboring work groups; no cadence requirement, gunfire or burst. 26.25 actual seconds at 80 rpm, 52.5 at 40 rpm, plus approach |
| Work / recovery budgets | Group approach 9 s, intra-group gaps 2 s; then 9 s approach +15 s recovery. Up to 128 seeded valid lane orders balance both resistance exposure and Pedal Speed demand; early exit targets 1% and 1.5% respectively, otherwise the best candidate is retained |
| Partial final authored cycle | Never emits a shortened or incomplete work/recovery cycle; runtime cooldown supplies the tail |
| Cooldown | Requested at 60 active seconds remaining; finish an active section before changing lanes. An already-announced approach keeps its exact section type, cadence limits and full length before stepping down by at most three lanes. Then descend toward lane 1 with Collect-only cooldown sections and no mines or gunfire |
| Boundary exception | The fixed ride finish can end a section; attack and cooldown handoffs no longer shorten an active section. Very slow/stopped riding can reduce the available cooldown time |
| Road length | `minutes × 1,000 + 300` rules-metres; sufficient for the 140-rpm speed cap |
| Previous adult/Kid full-course audit | Revision 32: 232 full rides / 72.5 simulated hours across all three densities, every named track and 16 random seeds at adult/Kid paces; eight extra speed traces; all six mappings. Zero failures or target-following mine hits. Nightfall longest empty approach 19.4 s adult /38.2 s Kid. Encountered 1,352 adult /538 Kid bursts. Lane-visit caps remain 80/160 actual seconds in these traces, not guarantees while stopped |

Revision 34 re-audited all 116 Kid tracks (36.25 simulated hours), four extra speed traces and all six resistance mappings: zero failures. The traces encountered 590 bursts, 778 recoveries and 435 replacement attacks; Nightfall’s longest empty approach was 31.55 seconds at the simulated Kid pace. Adult layouts and targets are unchanged.

## Resistance, cadence and guidance

Source: [NeonRules.gd](../../games/games/neon_vector/NeonRules.gd) (`lane_step`, `band`, `lane_for`, `clamped_lane_for`), [LaneSmashSteering.gd](../../games/games/neon_vector/LaneSmashSteering.gd), [NeonSpace.gd](../../games/games/neon_vector/NeonSpace.gd).

| Parameter | Current value |
| --- | --- |
| Difficulty ranges | **Kid 7–27**; Light 15–56; Moderate 20–61; Hard 25–66; Challenging 30–71; Extreme 35–76 |
| Default difficulty | Challenging |
| Adult lane resistance | Seven inclusive integer values each; lane `n` begins at tier minimum + `7 × (n−1)` |
| Kid lane step | **3.5**, exactly 50% of the ordinary 7; starts at sensor resistance 7 |
| Kid lanes 1–6 | **7–10 / 11–13 / 14–17 / 18–20 / 21–24 / 25–27**; alternating four/three integer readings, no gaps or overlaps |
| Kid interval formula | Lane `n`: `ceil(7 + (n−1) × 3.5)` through `ceil(7 + n × 3.5) − 1`; values outside 7–27 do not score |
| Kid scope | New snapshots use `kidModeVersion: 3`, resistance 7–27 and explicit cadence bands. Charge uses 15 W / 45 rpm. Scoring 18 pays adult points per percentage with Kid star weights. Bomb distance and clearance both scale with travel. V2 keeps the same bands at 1× speed. V1 retains 0–20 and its earlier targets and rewards. |
| Kid cadence | Warm-up **40–50 rpm**; work lanes 1–2 **50–60**, lanes 3–4 **45–55**, lanes 5–6 **40–50**. Sweet spot remains midpoint ±3 rpm. Saved older rides keep their original bands. |
| Selector order | First row Kid / Light / Moderate; second row Hard / Challenging / Extreme; same existing button style, 34 px type, 120 px minimum height, 24 px gaps |
| Lane settling | 100 ms before scoring in a new lane; saved course ≤13 retains 150 ms |
| Work cadence, lanes 1–2 | 85–105 rpm |
| Work cadence, lanes 3–4 | 70–90 rpm |
| Work cadence, lanes 5–6 | 55–75 rpm |
| Warm-up cadence | 75–95 rpm; current generator's warm-up cadence section is in lane 2 |
| Cadence sweet spot | Band midpoint ±3 rpm inclusive, +20% cadence score; no change to stars |
| Minimum cadence for section points | 20 rpm |
| Speed cap | 112 rpm for Kid v3 or 140 rpm otherwise → 60 km/h in rules. Visual stretch 3×, approximately 112 mph on the HUD |
| Lane width | 4.2 world metres |
| Within-lane travel | Centre ±28% of a lane (±1.176 world metres) |
| Steering follow rate | **24/s**; **40/s** for 0.18 s after crossing a lane threshold. 90% response in about 96 ms / 58 ms after a received change; frame-rate independent, no prediction |
| Fallback / diagnostics | 100 ms polling only when no push path wins; IO dispatcher; actual delivery statistics logged every 10 seconds over the recent 5-second buffer |
| Sensor reporting request | Original Bike V1 path: **100 ms / 10 Hz requested** in build 31 onward (previous build 30 requested 200 ms / 5 Hz). Firmware can limit/ignore this. Build 34 measurement on the Original Bike: V1 callbacks, 50 frames per five-second window, mean 100.16–100.29 ms, min/max 91–107 ms. Stationary delivery was measured; physical knob-to-screen latency was not |
| Resistance readout | Checks current input every rendered frame; changes the cached label only when the rounded resistance changes. RPM, watts and heart-rate readouts retain the one-second text interval |
| Target highlight fade | 0.32 s; color `#c6ecff` |
| Target selection | Active attack lane, else current/next event lane, else last target; stays present through approaches and interruptions |
| Direction prompts | MOVE LEFT / LESS RESISTANCE; MOVE RIGHT / MORE RESISTANCE |
| Inner-edge warning | Outer 25% of a resistance band near an internal seam; smoothstep strength, 0.3 s fade. Five internal seams only; no exterior-edge warning or steering/scoring change |
| Warning color / extent | Brighter coral-red RGB (0.95, 0.34, 0.38), mixed at up to 92%; local road window −18 to +65 world metres, fully present −4 to +18; fades at ends |
| Cadence preview | Shared 1,200 active-ms estimate at current speed; current approached section only, no look-ahead across another section; none while stopped ahead of it |
| Cadence start | Active meter, section and gunfire agree on event ID; first active rendered frame fires, even after a skipped preview; ordinary two-second damage grace remains |
| Prompt state | UP NEXT with distance during approach; NOW at section start. Section boundaries and each changed resistance reading bypass the one-second text timer. STAY IN THIS LANE appears immediately inside the target band, independent of scoring’s 100 ms settling |

Cadence bands are Lane Smash tuning choices informed by [video research](../research/lanebreak/09-cadence-and-section-flow.md), not a claimed universal Peloton table. The five adult resistance ranges were not changed by either the cadence update or Kid addition. Kid is a custom Lane Smash option, not a published Lanebreak difficulty. Kid uses the same lane-index schedule and lower physical resistance. Current work targets use lanes 3–6; the lane-1/2 work band remains defined for consistency.

## Static off-lane mines

Source: [LaneSmashHazards.gd](../../games/games/neon_vector/LaneSmashHazards.gd), [LaneSmashBombs.gd](../../games/games/neon_vector/LaneSmashBombs.gd).

| Parameter | Current value / behavior |
| --- | --- |
| Eligible sections | Collect (`cruise`), Pedal speed (`hold`), Power Burst (`burst`) |
| Section row coverage | Five mines: every lane except the section's target, even if the rider is elsewhere |
| First row | Section start +1,800 road-ms |
| Row spacing | 3,000 road-ms |
| End clearance | Last row no later than section end −1,800 road-ms |
| Example 10-second section | Rows at +1.8, +4.8 and +7.8 road-seconds; 15 mines total |
| Gap rows | Start 1,000 road-ms after the previous section ends, repeat every 3,000 road-ms; stop at least 500 road-ms before the next section starts. No mines before the first section |
| Lane-change allowance | At least 4 / 5 / 6 road-seconds for a 1 / 2 / 3-lane change. The old lane, intervening lanes and target form a clear corridor until that deadline; the first row at/after it guards every non-target lane |
| Same-lane gap | Five mines in the other lanes, including the midpoint of the ordinary two-second gap; no adjustment is needed |
| Clear areas | Target lane always; adjustment corridor during the allowance; initial approach; Incoming Fire; cooldown |
| Penalty | Base 100 × score scale 18 = up to 1,800 points; zero score floor |
| Avoidance reward | None |
| Contact | Resolved once by rules in the crossed mine's lane; existing explosion, loss popup and sound |
| Pool / authored validation limit | 40 visible mines / 4,096 authored hazards |
| Render window | Look ahead 16,000 road-ms; retain up to 1,500 road-ms behind for contact clearance; inspect ten prior hazard slots for simultaneous-row fades |
| Post-attack rebuild | Future mines follow shifted event copies. First gap starts from the actual attack exit lane and road position, rounded up to the 10-ms grid; the same adjustment allowance applies. Resolved states remain; IDs include the return index. Course ≤12 retains its former mine-free gaps |

These are fixed road objects, not projectiles that follow the rider. At 96 rpm, three road-seconds between rows takes approximately 4.38 active seconds.

## Incoming Fire and immediate rewards

Source: [LaneSmashBarrage.gd](../../games/games/neon_vector/LaneSmashBarrage.gd), [LaneSmashBarrageSpace.gd](../../games/games/neon_vector/LaneSmashBarrageSpace.gd), [LaneSmashSound.gd](../../games/games/neon_vector/LaneSmashSound.gd).

| Parameter | Current value / behavior |
| --- | --- |
| Authored start | 75 active seconds + seeded offset from −8 to +8 seconds; then 180-second intervals |
| Window / shots | 35-second authored window; two shots; returns after the last impact +1.2 seconds |
| Preparation | 9 active seconds, with the target lane highlighted |
| Target lanes | The next unannounced work group’s lane (3–6); reachable from its preceding recovery within three lanes |
| Charge / fire | Charge 2 s; first charge at zone start −2 s, fire at entry; second charge at +16 s, fire at +18 s |
| Normal flight | 9 s after firing, 11 s after lock |
| Fixed clearance requirement | From each shot lock, cover more than 111.310 rules-metres in lanes 3–4 or 91.667 in lanes 5–6 within 11 s. Equivalent average 85 / 70 rpm, centred in the upper half of Pedal Speed; never derived from incoming speed |
| Kid fixed clearance | Kid v3 requires 69.568 / 57.292 rules-metres in lanes 3–4 / 5–6. Earlier tuning requires 55.655 / 45.833. Both use 42.5 / 35 rpm over 11 s |
| Pace recommendation | Fixed average +10 rpm adult / +5 Kid for headroom. Actual integrated distance determines the result. Saved scoring 15 retains 80/65 rpm (Kid 40/32.5); scoring 14 retains 90/75 rpm (Kid 45/37.5); scoring ≤13 retains the prior two-second rolling cadence target |
| Wrong-lane drop | At firing or entry into an unresolved blast footprint: strike within 450 ms, or earlier if the original impact is sooner; cannot be cancelled by steering afterward |
| Full-width footprint | Half-length in rules-metres is 20 for adults, 12.875 for Kid v3 and 10 for earlier Kid. Add a 1.5 m rider margin. Center is lock distance + required distance − clearance margin |
| Successful pass | After launch, nonrapid shot, rider distance strictly greater than `targetMeters + clearance_margin(shot)`; +3,600 immediately, once (saved course ≤13: +1,800) |
| Holding behind | Safe at impact: zero points and full avoidance star credit |
| Hit | Up to −1,800 points, zero floor; no avoidance star credit |
| Reward versus impact | Popup/pass cue at resolution; projectile/explosion at impact. Separate state prevents early explosions or duplicate rewards/cues. |
| Committed-section handoff | Wait for full warm-up/recovery and its 700 ms recap/fade. Replace the next unannounced work group with two shots, freeze the ordinary cursor, then reflow its full recovery ahead. Never consume recovery during an attack |
| Fade window | Normal road fades from prepare −700 ms to prepare +300 ms, returns from attack end −400 ms to end +300 ms |
| Cooldown protection | Postpone later attacks together; cancel all remaining attacks if they no longer fit before the final minute, including future pending rows |

Older course snapshots keep their original impact-time reward and other versioned rules. Runtime event, hazard and attack schedules are copies; handoffs never rewrite the stored snapshot.

## Beside-bike bomb gauge

Source: [LaneSmashBarrageGauge.gd](../../games/games/neon_vector/LaneSmashBarrageGauge.gd), [LaneSmashBikeGaugeAnchor.gd](../../games/games/neon_vector/LaneSmashBikeGaugeAnchor.gd).

| Parameter | Value |
| --- | --- |
| Panel | 244 × 400 stage pixels, same dimensions/anchor as cadence; at least 132 px horizontal clearance from projected bike anchor |
| Placement | Chooses outward side with hysteresis, moves inward at screen edges, clamped between top cues and lane dock; no top bomb bar |
| Fade / follow | 0.2 s fade; marker exponential follow 10/s; position follows at 7/s |
| Vertical scale | Projected landing-time offset −60 to +60 rules-metres; ±21.5 m adult / ±11.5 m Kid red blast interval |
| Colors | Above: green `#70efb4`; middle: red `#ff5268`; below: dark slate `#293b50`; white position marker |
| Meaning | Green: predicted safe pass; red: predicted overlap; slate: predicted safe hold-back. Only resolved outcomes claim PASSED / AVOIDED / BOMB HIT |
| Preparation / outcome | No projected marker before a shot locks; countdown and pace prompt during flight; actual points/outcome afterward; sensor interruption fades the meter out |

## Score display and scoring constants

Source: [PointRollup.gd](../../games/framework/ui/PointRollup.gd), [Hud.gd](../../games/framework/hud/Hud.gd), [NeonStatus.gd](../../games/games/neon_vector/NeonStatus.gd), [NeonRules.gd](../../games/games/neon_vector/NeonRules.gd).

| Parameter | Current value / behavior |
| --- | --- |
| Rules tick / subpoints | 10 ms / 100,000 subpoints per displayed point |
| Point scale | 18×; average-ride design target around 150k for 20 minutes, not enforced normalization |
| Collect / cadence | 180 points per valid road-second; cadence sweet spot adds 20% |
| Power Burst | Accumulate valid power × cadence × distance; below 100% earns zero. At/above 100%, points = 100%-base points × percentage /100; no ceiling |
| Full-pass charge at constant input | `100 × (watts / reference watts) × (min(rpm, 140) / reference rpm)`; assumes every part of the section is ridden in the settled target lane at ≥20 rpm |
| Burst baseline | Adult 150 W at 90 rpm; Kid 15 W at 45 rpm. Internal fixed defaults, not a user FTP setting |
| Burst goal / precision | Integer W × milli-rpm × micrometres; goal uses exact rounded start/end positions. Each boundary tick is clipped before cooldown or attack handoffs |
| Burst points / stars | Adults and saved Kid rides retain 18 points per five speed-weighted joules above threshold. New Kid pays the same points as Challenging at the same percentage: a six-road-second section pays 5,040 /10,080 /15,120 at 100% /200% /300%, 20× its old Kid payout. Star weights stay at the original Kid baseline. Below threshold zero star credit; once unlocked, star credit reflects valid target-lane distance, capped at the 100% base. Surplus output cannot replace missed lane credit |
| Burst percentage HUD | Number-only display, 280 ×180 stage-pixel placement bounds; rounded translucent dark backing (76% opacity, 28 px corners, 1 px tinted border); no bar, ticks or secondary text; same bounded beside-bike anchor as cadence/bombs, 132 px bike clearance. Preview ≤900 active ms; rise follows at 14/s; final settles in 0.18 s; result held 1.35 s, then fades |
| Burst colors / finish | Cyan `#69d8ff` at 0 → mint `#7aefc5` at 100 → amber `#ffd479` at 200 → violet `#ed91ff` at 300 → periwinkle `#c1b8ff` at 450 → ice `#e2f8ff` at 600 → white at 900+. Numbers/points remain uncapped. Success zoom grows from 8% to 18%, plus expanding arc. Under 100 ends red with no success pop; Reduced motion disables zoom/arc |
| Representative 20-minute calibration | Revision 26 mean 163,872.4; range 147,649–178,043 across 25 Challenging tracks with the documented simulated rider; no fixed score normalization |
| Stars on completed rides | 25% / 60% / 90% base target completion → 1 / 2 / 3 stars; ended/interrupted attempts get zero |
| Counter animation | Analytic critically damped follower; target retaken every render frame |
| Gain / loss rates | 12/s / 18/s |
| Retargeting | Preserve velocity for continuing gains; clear opposing velocity when the target reverses; clamp overshoot |
| Final settling | Snap internally only when error <0.01 point and speed <0.05 point/s; visible result is rounded to a whole point |
| Other UI values | Ride metrics, speed and ghost gap keep one-second snapshots; section instructions change at boundaries |
| Completion popup | Exact section total at its final marker, a recap rather than an added award |
| Persistence | Save exact rules totals, never the animated display value |

## Superbike rear tyre

Source: [LaneSmashBike.gd](../../games/games/neon_vector/LaneSmashBike.gd). Implemented in `7b56a12`, after APK 27 was prepared. Separate cached front/rear meshes are shared by the rider and best-ride ghost. No added per-frame mesh generation or wheel draw calls.

| Geometry parameter | Front | Rear |
| --- | --- | --- |
| Rubber width, design units | 0.16 | **0.64 (4×)** |
| Rubber width after 1.3× model scale | 0.208 | **0.832 world units** |
| Torus inner / outer radius | 0.51 / 0.67 | 0.43 / 0.67 |
| Tyre axial stretch | 1× | `0.64 / (0.67 − 0.43)` = 2⅔×, after rotating the axle onto X |
| Tyre mesh rings / segments | 28 / 8 | 32 / 12 |
| Rim radius / width | 0.52 / 0.11 | 0.485 / 0.40 |
| Rim light face offset | ±0.060 | ±0.205 |
| Rim light inner / outer radius | 0.465 / 0.510 | 0.430 / 0.475 |
| Axle width / radius | 0.30 / 0.10 | 0.76 / 0.10 |
| Wheel centre Z | −1.05 | +1.50 |
| Wheel centre Y | 0.67 | 0.67 |

Rear swingarms run from `(±0.38, 0.67, 1.50)` at the axle to `(±0.40, 0.82, 0.52)` at the chassis, clearing the wider rubber. Both wheels retain three lit spokes per side and fourteen centre-tread dashes; each dash is 0.075 × 0.03 × 0.15 design units, centred at radius 0.666. The rolling radius stays **0.871 world units**, front axle distance **1.365**, axle-height constant **0.921**, and front contact reach **2.236**. These collision constants, front silhouette, cadence-driven rotation and lane-change lean were not changed.

Visual verification: native riding view and rear three-quarter close-up rendered without script errors. The rendered wheel assembly bounds are 0.30 wide front and 0.76 wide rear in design units (including axle), with identical Y/Z bounds. This verifies appearance and dimensions, not physical-tablet performance. Graphics remains **Auto** by default.

## Personal best preview and ghost (revisions 25 and 35)

| Parameter | Value / behavior |
| --- | --- |
| Previous best | Highest completed compatible score for this rider, track, duration and difficulty |
| Score to beat | Displayed whole-number best + 1 point |
| Version boundary | Same point scale, envelope, reference power, six resistance bands, Kid cadence percentage and Kid mode version; an older comparison key is explicitly labeled |
| Countdown | Existing countdown starts advancing only after benchmark/trace loading completes |
| Preview block | 1120 × 174 logical px; 36 px previous score, 52 px goal, 30 px explanation |
| Ghost samples | Existing 100 ms recording; interpolate distance/lane and derive cadence between samples |
| Nearby ghost | Visible from −5 to +85 rules-metres, with far/portal fades; distant gap remains in HUD |
| Overlap fade | Longitudinal fade 1.4–4.5 rules-metres; lateral clearance fade 0.15–0.65 lanes, using the larger visibility |
| Earlier-version HUD | PRIOR BEST for compatible older scores and BEST RIDE for the same version. The score gap refreshes at 1 Hz even with the motorcycle hidden. |
| Offscreen marker | 162 × 42 logical px, centered 42 px above the recorded lane cell. Fades in as the 3D projection fades out or crosses the last 60 px of the camera view above the dock. Requires a valid recorded lane. |
| Settings reset | Android defaults revision 1. Ghost, music and effects on, full background motion, automatic graphics with a fresh performance estimate. No reset after later preference changes. |
| First ride / unavailable trace | Explicit first-high-score or missing-recording message; no invented ghost |
| Replay coverage (source follow-up) | Contiguous sample spans have no interval over 100 ms; complete coverage begins by 100 ms and reaches the final expected 100 ms tick |
| Missing-data fade | 500 ms smooth fade before an early span end; 500 ms fade in at a delayed start or after a gap |
| Missing-data HUD | GHOST RECORDING UNAVAILABLE during gaps and GHOST RECORDING ENDED after an early endpoint. Changes in coverage refresh immediately. |
| Recorded stops | Full recordings retain their stationary tail and zero measured cadence; no fade triggered by zero speed |
| Coverage and score | Incomplete replay leaves the saved best score and score-to-beat intact; preview says Ghost recording is incomplete |

The playback hardening is included in signed build 34; see the [revision-26 installation record](../specs/lane-smash-v26.md#device-installation-and-measured-delivery).
