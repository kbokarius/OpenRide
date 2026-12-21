# Lane Smash revision 36 · Build 43

## Player experience

| Mode | Collect | Incoming attack | Road speed |
| --- | --- | --- | --- |
| Kid, new rides | Knock robots off the gold pads | Robot Chase | 1.25× before the shared cap |
| Light through Extreme | Same robots and knockouts | Existing shooter and bomb | 1× |
| Imported Kid v1 and v2 snapshots | Same robots and knockouts | Robot Chase | Original 1× |

## Travel and scoring

New Kid snapshots carry `kidModeVersion: 3`. Versions 2 and 3 use the same six resistance bands from 7 through 27, cadence requirements, burst goals and scoring version 18. Adult course hashes and scoring version 17 are unchanged. A v3 best and ghost require the same Kid tuning.

- Use `clamp(measured_rpm × travel_scale / 140, 0, 1) × 60` km/h for rules travel. At 54 rpm, a Kid rider covers the same distance as an adult at 67.5 rpm. The cap is 112 measured rpm for Kid v3 and 140 otherwise. Zero cadence still means zero travel.
- Integrate in 10 ms ticks. Use measured cadence for the crank, HUD, Pedal Speed, gunfire and burst work per metre. Wheels, scenery, distance and the recorded ghost follow actual game travel. Ghost crank cadence removes the travel scale once.
- The catalog remains course 20 / generator 16. Every course already covers the full speed limit. Neither active duration nor the final-minute cooldown changes.

## Collect contact

The gold pad is the contact plane. A valid front-wheel crossing removes that pad and launches its robot with the existing sparks and sound. The event, choice and tick identify the contact, including the last pad at section completion. Repeated frames do not duplicate the hit. Missing a robot leaves it on the road until it passes behind the bike. Speed targets, Power Burst gates, other-lane mines and a ghost never generate knockouts.

The visual hit leaves the existing settled-lane and distance scoring intact. A robot carries no independent point award. Robot placement uses the same road basis as the pad. Only nearby robots render, fading in between 65 and 42 rules-metres. Reduced motion shortens the knockout and limits the spin.

| Robot | Primary reaction | Alternate reaction | Flight |
| --- | --- | --- | --- |
| Beetle scout with mint eyes | 2.4-turn cartwheel, 11 m sideways and 7.5 m of lift | Wobbling helicopter spin, 3 turns and 8.8 m of lift | 680 ms |
| Pink-visored brawler | 0.8-turn low tumble, 4.5 m sideways and 2.6 m of lift | Backflip, squash on landing at 36% of flight, then a second higher bounce | 950 ms |
| Twin-fin scavenger with violet jets | 3-turn corkscrew, 7 m sideways and 5 m of lift | Compress for 9% of flight, then rocket up 11 m with 4 turns | 800 ms |

Travel and lift describe the base motion in rendered world metres at top speed. Both scale from 60% to 100% with road speed. The marker number is 37 × event index + tick. Its remainder modulo three selects the model. Its parity selects the side. Groups of three markers follow a primary, alternate, alternate, primary cycle. All six reactions can launch both ways in twelve consecutive markers.

The first 15% of flight releases the impact compression. The last 30% shrinks and fades the model. Reduced motion uses a 360 ms lift with 0.12 turns and a softer flash. The pool holds up to four simultaneous knockouts.

## Robot Chase

Kid uses the two existing incoming attacks. Each robot appears during the 2-second warning and has up to 9 seconds of pursuit. The target lane, locked strip, beside-bike indicator, strikes, score feedback and timing are driven by the original attack record. Other-lane red mines remain distinct.

The robot flies in opposite the announced lane, then banks and lunges alongside the bike. A normal dive takes 850 ms. A successful pass sends the robot tumbling away for 900 ms. The second pursuer has a different silhouette. Reduced motion removes the lunges and corkscrew.

| Result | Feedback | Score |
| --- | --- | --- |
| Clear the far edge | Robot falls behind. Award immediately. | +3,600 |
| Stay safely behind the strip | Robot dives ahead. Avoidance counts toward stars. | 0 |
| Inside the danger strip at impact | Caught | −1,800, floored at zero |
| Wrong lane at launch or inside the strip | Dive at the locked lane in at most 450 ms | Same hit penalty |

The travel scale applies equally to the required distance and the total collision margin including the rider radius. For Kid v3, the normal margin is 11.5 × 1.25 = 14.375 rules-metres per side. This preserves the physical escape cadence and safe slowdown thresholds. The gauge and header count down to the same absolute deadline.

## One-time Android reset

Room 11→12 drops only previous Kid attempts and their embedded ghosts, including pending checkpoints, plus Kid segment results for Lane Smash. It reads the saved result difficulty. A segment missing its nested difficulty can use the Kid plan ID. A title containing “kid” alone never qualifies. The upgrade leaves adult records, other game records, profiles, rides and sensor samples intact. No preference migration runs again. The schema version guards subsequent starts and updates. A fresh installation starts at version 12.

## Verification

- `lane_smash_revision36_test.gd` covers pacing, travel limits, versioned comparisons, contact and misses across six tiers, both attacks, the four chase outcomes, late redirects, countdowns and bounded rendering.
- `lane_smash_revision34_test.gd` checks the current Kid profile on named and generated courses, legacy replay, adult hashes and burst rewards.
- `DatabaseMigrationTest` upgrades a populated version 11 database, checks all five adult difficulties, profiles and telemetry, then inserts a new Kid best and reopens the database.
