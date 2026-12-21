# Rules, courses and scoring

For exact constants, source locations and the distinction between active time and road time, see [Parameters](PARAMETERS.md).

## Personal records

The pre-ride target is one displayed point above the rider’s highest completed compatible score for the selected track, duration and difficulty. A rules update retains that personal benchmark and its ghost when point units, reference power, lane bands, envelope, Kid cadence mode and Kid tuning version still match. Earlier-version benchmarks are labeled; saved exact-version comparisons and replays remain unchanged. Random seeds, riders and difficulties never mix. Partial rides can be the last result but cannot replace a best. See [benchmark selection](ARCHITECTURE.md#personal-benchmarks-and-pre-ride-loading-revision-25).

## Course selection

Each 10/15/20/30-minute duration has the same 25 names with duration-specific seeded courses. Random generation chooses its layout, theme, environment and fixed 3D route from a stored seed. Saved replays load the snapshot, not a newly generated replacement.

Names: Nightfall, Vector Run, Cold Circuit, Apex Protocol, Iron Horizon, Deep Current, Solar Array, Black Meridian, Velocity, Carbon Ridge, Arc Reactor, Zero Gravity, Afterburn, Steel Pulse, Blue Shift, Outer Ring, Ion Storm, Altitude, Dark Matter, Redline, Titan, Slipstream, Overdrive, Summit Relay, Event Horizon.

Only one lane has scoring targets at a time. Generator 16 opens with ten road-seconds of Collect in lane 1, then ten of Pedal speed in lane 2. The approaches are three and six road-seconds. Work visits lanes 3–6 in seeded four-group waves. After two to five work sections (density-dependent), one full 15-road-second Collect recovery drops to lane 2 or 3, lower than both neighboring work groups. Recovery has no cadence target, gunfire or burst. No required jump exceeds three lanes, including attacks, recovery, returns and cooldown.

Collect and Pedal speed sections each span **ten road-seconds minimum**, measured at the 140-rpm speed cap; a slower rider takes longer. Power Bursts rotate through **five, six and seven road-seconds**. Standard repeats a 2/2/3 work-section rotation; Boosted uses 2/3/3; Supercharged uses one full regular section plus three or four bursts per work group. Each duration staggers its 25 named tracks through these levels (9/8/8); random seeds choose the same three levels. Full-course counts, totals and percentages appear in [revision 31](../specs/lane-smash-v31.md#request-and-behavior). Each group and recovery has a nine-road-second approach; gaps within a lane are two seconds. Seeded lane/section order varies while duration budgets stay equal. A bounded search among valid lane orders also balances total resistance exposure. Partial final cycles are omitted rather than shortening a section or losing its recovery.

| Lane change | Empty approach at maximum speed | Gap within the same-lane block |
| --- | --- | --- |
| One lane | 9 s authored / 6 s after an attack | 2 s |
| Two lanes | 9 s authored / 7.5 s after an attack | 2 s |
| Three lanes | 9 s | 2 s |

Guidance always highlights the current or next target, including approaches and interruptions. Incoming Fire honors announced content and waits for the full warm-up or recovery. Its two shots replace the next unannounced work group; its original recovery remains intact. The finished lane stays highlighted during the 700 ms recap/fade; a later ordinary lane is never flashed in between. After the final explosion fades (1.2 seconds), ordinary play returns without the old eight-second idle tail. The next full, unplayed section starts after its resistance-change approach; its successors and off-lane mines are rebased together in runtime copies. A short fragment is never presented as a new section. The fixed route geometry itself is unchanged.

Adult work cadence steps down every two lanes:

| Section | Lanes 1–2 | Lanes 3–4 | Lanes 5–6 |
| --- | --- | --- | --- |
| Work | 85–105 rpm | 70–90 rpm | 55–75 rpm |
| Warm-up | 75–95 rpm | — | — |

These are Lane Smash's chosen bands, informed by Lanebreak footage rather than a claimed universal Peloton table. See [cadence research](../research/lanebreak/09-cadence-and-section-flow.md). Adult difficulty resistance ranges are unchanged; current Kid targets are listed below.

**Cooldown follows active time without cutting sections short.** At one minute remaining, finish any section already underway before entering the runtime-only Collect tail. If an approach has already asked for another lane, finish that exact full section, preserving its type and cadence targets, before stepping left by at most three lanes, then down toward lane 1. The remaining approach is preserved. No bursts, gunfire or road mines occur in the tail. The ride still ends at its selected duration, so a slow/stopped rider can have less time to descend. Saved course-11 snapshots retain the exact-minute cutover; the original course snapshot is never rewritten.

Named and random tracks use the same rules. Authored time, lane-exposure and cadence budgets stay within 4% within each duration and density's tested layouts; actual joules and points depend on inputs, attack timing and distance covered. Older snapshots retain their authored four-minute waves and old cooldown behavior.

## Steering and speed

| Difficulty | Lowest–highest resistance |
| --- | --- |
| Kid | 7–27 |
| Light | 15–56 |
| Moderate | 20–61 |
| Hard | 25–66 |
| Challenging, default | 30–71 |
| Extreme | 35–76 |

The five adult ranges have six equal seven-value lanes. Lane `n` (1–6) starts at `difficulty minimum + 7 × (n−1)` and ends six values later. The five adult ranges are Lanebreak's published Bike levels, and the seven-value lanes agree with every individual Lanebreak lane found (six, five of them read from the game's own display in review footage) (see [the range research](../research/lanebreak/06-difficulty-ranges.md)); `lane_smash_catalog_test.gd` pins the whole table. The displayed endpoints are inclusive. Out-of-range, fractional or invalid resistance does not select a scoring lane. A new lane must settle for 100 ms (saved scoring ≤12 retains 150 ms). Difficulty does not alter the course, visual grade or physical knob automatically.

**Kid** starts at sensor value 7, with a **3.5-point lane step**, half the adult step: **7–10, 11–13, 14–17, 18–20, 21–24, 25–27**. Values outside 7–27 and fractional values do not score. One snapshot-aware mapping drives the lane dock, steering, prompts, contacts, rapid-bomb placement and scenery. New Kid snapshots use `kidModeVersion: 3`. V2 uses the same resistance bands. V1 retains 0–20. Kid keeps the same route, cooldown, 15 W /45 rpm charge baseline and physical bomb pace. Scoring 18 pays the same burst points as Challenging at the same percentage, without changing Kid star weights. Room 11→12 resets prior Kid scores and ghosts once. See [revision 36](../specs/lane-smash-v36.md). Challenging remains the default. See [revision 34](../specs/lane-smash-v34.md).

Rules speed = `clamp(cadence × travel_scale / 140, 0, 1) × 60 km/h`. Kid v3 uses 1.25 and all other rides use 1.0. Position advances from that speed; faster riders encounter more sections during the same active duration. Roads are `minutes × 1,000 + 300` rules-metres long, exceeding the maximum reachable distance. Higher cadence cannot overrun the road.

The picture draws every rules-metre as **three** world metres (`NeonSpace.STRETCH`), so the road, scenery and sky pass three times faster than before for the same pedalling, and the HUD shows the speed and distance the picture has. For adults that is approximately `cadence × 0.8` mph, about **48 mph at 60 rpm, 77 mph at 96 rpm and 112 mph at 140 rpm**, and zero when stopped. Kid v3 displays about 1 mph per rpm up to the same limit. Sections, scoring, ghosts and saved rides use rules-metres. This is a game-speed scale, not an estimate of physical road cycling speed.

## Current point scale

Scoring version 18 gives new Kid rides adult-equivalent burst points per percentage while retaining their easier charge goal and original star weights. Adults keep scoring 17 (course 20 / generator 16), which adds thresholded Power Burst percentages, detailed below. Layouts and other section rewards are unchanged. Scoring version 16 (course 17 / generator 14) uses the centre of the upper half of each Pedal Speed band: 85 / 70 rpm in lanes 3–4 / 5–6, halved for Kid. Scoring version 15 (course 16 / generator 13) ties bomb pace to the Pedal Speed midpoint: 80 / 65 rpm across work lane pairs, halved for Kid. Scoring version 14 (course 15 / generator 12) adds fixed bomb distances and protected work/recovery cycles. Scoring version 13 (course 14 / generator 11) doubles incoming-bomb pass rewards to 3,600, reduces settling to 100 ms, preserves the exact announced cooldown section and limits geometry to committed content. Scoring version 12 (course 13 / generator 10) adds guarded gaps between sections, with unchanged point values. Scoring version 11 (course 12 / generator 9) added committed lane handoffs and speed-weighted burst rewards. Scoring version 10 (course version 11) added immediate pass rewards, full-section handoffs and dense off-lane mines. It preserves the scoring-8 cadence sweet spot, **18×** point scale and machine-gun fire. Scoring 9 added lane-checked rapid bomb drops and the timed cooldown. Version 7 added machine-gun fire to cadence sections; version 6 multiplied the previous base scoring by 18. The calibration target is a typical **20-minute ride** around 150,000 points, not a fixed score for every duration or rider. The measured 25-track Challenging trace on generator 6 is in the [validation notes](../specs/lane-smash-v13-validation.md); generator 5 measured 173,216.08 and generator 4 147,760.88 with the same simulated rider. The scale has not changed between them: what changes is how much road carries sections, and from scoring 8 the sweet-spot bonus the simulated rider earns by holding the middle of every band. It uses 90 rpm cruise, cadence-band midpoint, 110 rpm bursts, resistance-dependent simulated watts, modest misses and gradual attack responses. Real sensor power and performance determine actual scores. Longer/shorter rides scale naturally.

| Section | Conditions | Points |
| --- | --- | --- |
| Gold pads and robot knockouts / Collect | Settled in the marked lane; cadence at least 20 rpm | 180 points per valid road-second, proportional to distance traversed (10.8 points/metre) |
| Mint arrows / Pedal speed | Same lane/cadence floor, plus inclusive minimum–maximum rpm band | Same distance rate as Collect, only while inside the band |
| Violet Power Burst | Same target lane; cadence at least 20 rpm; measured power and speed | **Zero below 100% charge**; at/above 100%, the section’s 100% base points × percentage /100. No percentage or reward cap. This retains 18 points per five speed-weighted joules once unlocked |
| Machine-gun fire | During a cadence section, cadence outside the section's inclusive rpm band, in any lane | Lose up to **60** per round that lands; at most 15 rounds a section; zero floor; holding the band has no extra bonus |
| Red road bomb | Front-wheel position crosses bomb in its lane, outside Incoming Fire | Lose up to **1,800**; zero floor; avoiding a static road bomb has no bonus |
| Incoming blast: hit | At impact the rider overlaps its fixed full-width blast footprint | Lose up to **1,800**; zero floor |
| Incoming blast: passed | As soon as the whole rider clears the far edge of the marked blast after launch | **+3,600** (saved course ≤13: +1,800) |
| Incoming blast: held back | At impact the rider is safely behind the blast | **0**; no penalty |

A burst starts at 0%. Its fixed goal scales with its full spatial length, not the rider's entry speed or time spent there. Valid charge integrates measured watts × clamped cadence × actual distance in the settled target lane, at ≥20 rpm. Stopping, coasting with no power or riding in another lane cannot build it. For a full pass with constant input, adult percentage is `100 × (W /150) × (rpm /90)`. Kid uses 15 W /45 rpm. These are game calibration defaults, not an FTP assessment or a claim about Peloton's private scoring formula.

**Below 100%: zero points and zero burst star credit. At 100%: the entire accumulated charge unlocks its proportional reward.** At 200% and 300%, the same section pays exactly twice and three times its 100% reward, within integer subpoint precision. There is no cap above 300%. A six-road-second adult burst pays 5,040 points at 100%, 10,080 at 200% and 15,120 at 300%. At 150 W, 45/60 rpm finish below threshold and earn zero; 90 rpm reaches 100%; 120 rpm reaches about 133% and 6,720 points. At 110 rpm, about 368 W reaches 300%; 450 W at 90 rpm also reaches 300%. Effort varies by rider; this is a fixed gameplay reference.

Star opportunity grows only with the encountered part of the burst, using its 100% base. Once unlocked, earned star credit covers only valid target-lane distance. Higher output can recover points after a missed portion but cannot recover that missed portion's star credit. Exact spatial boundary integration includes the final contact before cooldown/handoffs. Saved courses 17–19 retain scoring 16 and their earlier no-threshold rewards; older courses keep their respective formulas. No score reset is added. Earlier-version benchmarks remain labeled. The historical revision-30 25-track score calibration remains documented in its specification; it is not a guarantee for this thresholded update.

The final target shows the section's earned total where that section ends. This popup is a recap, not a second bonus. Fractional points are retained internally (`100,000` subpoints per point), while display/results use whole points. Visual shattering itself does not bypass eligibility.

Distance-credit multiplication uses double precision before flooring for new scoring, preventing int64 overflow on long sections after the scale increase. Results remain deterministic across render rates. Old scoring retains its original arithmetic/scale. Gross earnings and accumulated penalties remain monotonic even when the net total falls.

## The cadence sweet spot

From course version 9 / scoring version 8, the middle of a cadence section's range pays a little more. The sweet spot is the middle of the band plus and minus 3 rpm (`NeonRules.SWEET_HALF_RPM`): 82–88 in a 75–95 section, 92–98 in an 85–105 one. Road covered in the target lane with cadence inside it earns the section's ordinary distance credit and a **20% bonus** on that credit (`SWEET_BONUS_PERCENT`); road covered elsewhere in the band earns the ordinary credit only. Both edges of the sweet spot count.

- The bonus is score only. Stars rate base credit, which is the same anywhere in the band, so the sweet spot can never cost a star and is never needed for one.
- It is computed from the same integer distance as the section's credit, so the result is identical at any frame rate.
- A ride saved under scoring 7 or earlier has no sweet spot and replays exactly as it was.
- The result carries `sweetSpot: {bonusUnits}`, the ride's total bonus; each cadence section's state carries `sweetTravelUnits` and `bonusUnits`.

Lanebreak's footage shows the gauge this is built around (a range with a marker for the rider's cadence; see [the range research](../research/lanebreak/06-difficulty-ranges.md)). Whether Lanebreak itself pays more for the middle could not be confirmed from footage or reviews; the bonus here is this game's rule.

## Machine-gun fire (cadence sections)

From course version 8 / scoring version 7, a raider on a hover sled strafes the road for the whole of every cadence ("Pedal speed") section. Two lines of fire rake the road, one ahead of the front wheel and one behind the tail; the gap between them is the section's cadence band made visible. Pedal toward the top of the band and the leading line closes on the bike; toward the bottom and the trailing line does. Outside the band a line reaches the bike and rounds land. Both band endpoints are safe.

| Rule | Value |
| --- | --- |
| Warning at the start of the section | **2.0 s** of active time: the fire lands wide and walks in; nothing can hit |
| First round | after **0.6 s** outside the band |
| Further rounds | one every **0.5 s** while still outside |
| Cost | up to **60 points** a round (whole points; the score never goes below zero) |
| Limit | **15 rounds** per section (900 points), so stopping to rest cannot drain a ride |
| Forgiveness | time back inside the band drains exposure twice as fast as it built; brushing the edge costs nothing |

Lane does not matter: the fire covers the whole road, so only cadence keeps the rider in the gap. The lane and cadence rules for earning the section's own points are unchanged, as is everything below 20 rpm (no section points; the fire still lands). The rules tick decides every round at 10 ms resolution from the same sensor samples as everything else, so 30/60/120 fps give identical outcomes; a sensor interruption freezes it with the rest of the ride. Rounds add to the result's penalties and are also reported separately (`gunfire.hits`, `gunfire.penaltyUnits`). Like road bombs they lower points but do not subtract star credit. There is no gunfire during Incoming Fire, and none in older snapshots.

A rider who holds every band is never hit, so the representative calibration trace (band midpoint) is unchanged.

## Off-lane mines

Each Collect, Pedal speed and Power Burst section has rows of five mines: one in every lane except its authored target. The first row sits 1.8 road-seconds after the start; rows repeat every three road-seconds, with at least 1.8 road-seconds clear before the end. Course 13 also guards the gaps between sections. Gap rows begin one road-second after the previous section ends, repeat every three road-seconds and stop at least half a road-second before the next section. Before the first section there are no mines. For a required lane change, the old lane, all intervening lanes and the next target form a clear corridor for at least four/five/six road-seconds for one/two/three lanes. After that allowance, the next row guards every lane except the target. Unrelated lanes can have bombs throughout the gap. A same-lane gap guards all five other lanes immediately at its first row. The target stays clear even if the rider is elsewhere; mines never chase the bike. Incoming Fire and cooldown suppress road mines. After Incoming Fire, the new approach uses the actual attack exit lane/position and the same adjustment allowance. Saved course-12 and earlier rides retain mine-free gaps.

Each crossed mine uses the existing up-to-1,800-point penalty, zero floor, negative popup, explosion and sound. Avoidance earns no extra points. Simultaneous mines in different lanes never multiply a single contact penalty. Authoring is bounded to 4,096 hazards; only forty pooled mines can be rendered at once. Mine schedules and section reflow are deterministic and saved-course fingerprints remain immutable.

## Incoming Fire

Attacks become eligible around 75 seconds and nominally every three minutes, but wait for a full recovery (or warm-up). Two shots replace the next unannounced work group, using its lane. A nine-second preparation precedes firing. Later attacks are postponed together to prevent catch-up attacks; remaining attacks that cannot fit before the final minute are cancelled. Ordinary targets and road mines are suppressed during preparation and attack. The ordinary cursor is frozen; the replaced group’s full recovery resumes after the final impact fades.

The first shot charges during the final two preparation seconds and fires at zone entry; the second charges at +16 seconds and fires at +18. Correct-lane shots have a fixed 11-second lock-to-impact deadline. Clearance distance equals 85 rpm for those 11 seconds in lanes 3–4, or 70 rpm in lanes 5–6: the centre of the upper half (75th percentile) of the 70–90 and 55–75 Pedal Speed ranges. The harder pair requires about 17.65% less cadence/distance. Kid uses half the unrounded adult cadence requirement (42.5 / 35 rpm). Version 3 multiplies both required travel and the full collision margin by 1.25 to preserve the physical thresholds. Requirements step down every two lanes, just like Pedal Speed; bombs are only scheduled in lanes 3–6. Previous/entry cadence never changes the target. Recommended pace adds 10 rpm of headroom (5 for Kid); integrated distance determines success, including acceleration and stops. Saved scoring 15 retains midpoint 80/65 rpm targets (Kid 40/32.5); scoring 14 retains fixed 90/75 rpm targets (Kid 45/37.5); scoring ≤13 retains adaptive two-second-average targets. Changing lanes alone does not evade a normal full-width blast.

**Wrong lane:** at either firing boundary, or when crossing into a pending blast's marked footprint, being outside the highlighted lane triggers a drop within 450 ms, without postponing an earlier scheduled impact. It locks one short strike at the rider's projected position and lane, smoothly redirects the existing projectile, and incurs one ordinary bomb penalty (up to 1,800 points). Steering afterward does not cancel that already-triggered strike. The highlight and left/right cues remain visible for the next shot. The close-range effect uses a compact lane-sized blast rather than three overlapping full-road explosions.

A normal safe pass earns 3,600 points immediately (saved course ≤13: 1,800) on crossing `targetMeters + blast half-length + 1.5 m rider margin` (half-length 20 m adult / 12.875 m Kid v3 / 10 m earlier Kid), without waiting for impact. Its popup and pass sound happen then; the projectile and distant explosion keep their scheduled impact time. Resolution is locked, so neither the later explosion nor a slowdown can award again. Course 10 and earlier retain impact-time settlement. Holding behind earns zero points; either earns avoidance star credit. Rapid strikes count as hits. Sensor interruptions freeze the preparation, flight and drop timers. Per-shot records include the rapid trigger and original target where applicable. Old course snapshots retain the lane-1, two-second-charge/nine-second-flight behavior, and old dodge scoring remains versioned.

Power Burst percentage uses Peloton-reported watts and measured cadence while in the required lane. Resistance influences adult rewards through measured watts; there is no separate lane or resistance multiplier. New Kid scoring 18 retains its easier 15 W /45 rpm charge threshold but uses the adult payout per percentage. For a six-road-second burst, 100% /200% /300% pays 5,040 /10,080 /15,120 points. Below 100% still earns zero, and there is no percentage cap. Kid star-credit weights remain unchanged.

## Stars

Finish the full selected duration to receive stars: **25% = one, 60% = two, 90% = three**. Ended/interrupted attempts receive zero stars.

The percentage is earned base target credit divided by available target credit for the sections actually encountered. Gold and cadence credit reflect valid distance; a current burst must reach 100% charge to unlock star credit, then earns its 100%-base credit in proportion to valid lane distance. Available burst credit follows only the portion actually encountered. Saved scoring ≤16 retains its original reference-power rule. Extra burst output raises points but cannot compensate for missed target credit elsewhere.

Every incoming shot adds 1,800 available target-credit points. Either safe dodge earns that credit, including a zero-point held-back dodge; a hit earns none. Following Pedal Slower therefore does not damage the star rating. Static road-bomb penalties reduce net points without directly subtracting star credit. Scaling both sides by 18 does not change thresholds.

Stars measure target completion, not medical fitness, FTP or comparison with other riders.

## Kid cadence targets (revision 34)

New Kid warm-up targets are **40–50 rpm**. Work targets are **50–60** in lanes 1–2, **45–55** in lanes 3–4 and **40–50** in lanes 5–6; current work sections occupy lanes 3–6. The sweet spot remains midpoint ±3 rpm. The saved event endpoints drive scoring, prompts, the local meter and gunfire together, for named and random tracks.

Saved `kidCadencePercent: 50` snapshots retain their original half-cadence targets: warm-up 38–48, then 43–53 /35–45 /28–38. Bomb pass requirements are unchanged at 42.5 /35 rpm for work lane pairs. Measured sensors, road-speed mapping, section lengths, attack deadlines and adult targets are unchanged.


Revision 26 shows only committed ordinary sections, suppresses speculative geometry throughout Incoming Fire, and preserves a pending cooldown section’s exact type/targets/length. Hits remain −1,800 at most and hanging back earns zero; avoidance star credit remains 1,800. See [revision 26](../specs/lane-smash-v26.md).

## One-time Android score reset (revision 29)

The first upgrade from Room schema 9 to 10 clears all Lane Smash attempts, scores, last/best comparisons and their ghosts, plus the corresponding `neon_vector` visit results. Profiles, ride telemetry and preferences remain. Room commits the reset and database version atomically. It does not run on later launches or in-place updates, so new scores accumulate normally. New completed rides create new best ghosts. See [reset validation](../specs/lane-smash-v29.md#one-time-reset).

## Doubled burst catalog (revision 30)

Historical revision 30 (course 18 / generator 15) retained scoring 16 while rebuilding every named and random track. Revision 31 supersedes this fixed density with the three levels documented above. The 10/15/20/30-minute authored burst counts are 12/20/26/40, exactly twice generator 14's 6/10/13/20. Three work-group patterns repeat: Collect+Pedal speed (seeded order), Pedal speed+Burst+Burst, then Burst+Collect+Burst; the first two sections in each group may swap by seed. Every group stays in one work lane and ends with a full 15-road-second easier Collect recovery. At most three work sections and two bursts occur before recovery. The added burst is five road-seconds; the original burst keeps its 5/6/7 variation. There are at least two road-seconds between same-lane sections, nine before ordinary lane changes and no jump above three lanes. Collect/Pedal speed remain at least ten road-seconds. Burst groups retain at least thirty road-seconds between them; saved older courses retain the thirty-second rule between every burst.

Authored counts describe the full distance-based road. The number actually reached depends on cadence, timed incoming attacks and the final active-time cooldown. Attack handoffs and the fixed finish retain their existing rules. Point formulas and bomb targets are unchanged; more burst opportunities can increase a ride's score. New fingerprints separate exact-version comparisons. A second explicit one-time Android reset in build 37 (Room 10→11) clears scores/ghosts again for this catalog, preserving profiles/preferences/workout telemetry and future newly earned scores.
