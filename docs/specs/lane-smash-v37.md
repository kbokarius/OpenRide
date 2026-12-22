# Lane Smash revision 37 · Build 44

## Ride behavior

| Section | Rider action | Visual response |
| --- | --- | --- |
| Collect | Ride through the gold pads | The robot flies off or flattens beneath both wheels |
| Pedal Speed | Hold the highlighted lane and the displayed RPM range | A mint blade extends at the front wheel and slices charging robots |
| Pedal Speed sweet spot | Stay within 3 rpm of the midpoint | The blade glows brighter while the usual 20% bonus applies |
| Pedal Speed miss | Too slow, too fast or still changing lanes | The robot escapes intact. The normal cadence and gunfire rules apply |

Both features apply to Kid and all five adult difficulties, on named and generated tracks. Power Burst, ordinary mines, Robot Chase and Incoming Fire retain their own contact logic.

## One contact per marker

`NeonSpace` identifies markers by event, choice and tick. The front wheel triggers one contact sound and the existing spark burst. A repeated render, the rear wheel and a passing ghost cannot trigger a second contact. Rewinding clears temporary reactions. Skipped, closed or uncommitted sections cannot spawn new encounters in current courses.

**Collect.** The local visual random generator mixes roughly 60% knockaways and 40% squishes. Only a live contact consumes a draw. All six airborne reactions remain available. Squishes stay attached to the road through loops and banked turns. The [presentation notes](../lane-smash/PRESENTATION.md#collect-reactions) list the timing, streak limits and three compression profiles.

**Pedal Speed.** Arrows occur at 600 ms road-time intervals. Starting at the finishing arrow and counting back every two markers selects eight chargers in a standard ten-road-second section. The entry arrow remains clear. During the last 18 road metres each robot rushes forward an extra six metres along the track. Its position depends on distance, so stopping cannot send a new robot through the bike.

The blade uses the settled lane, rendered wheel position and actual cadence, including both endpoints. The blade fades when the rider leaves the band. A sensor interruption hides it immediately. The final arrow retains the cadence limits of its own section even after the course cursor advances. Steering back after an enemy passes cannot retroactively slice it.

## Rendering

`LaneSmashBlade` reuses a baked mesh at the front tire. The blade and the mint suit share a cut height of 1.55 world metres. At contact, two instances of the same robot share a cut plane in `rival.gdshader`. The upper and lower halves follow independent paths over 640 ms and fade over the final 30%.

| Robot | Upper half | Lower half |
| --- | --- | --- |
| Beetle | Shell flips end over end | Wheels hop and skid sideways |
| Brawler | Heavy torso tips over | Legs buckle to the other side |
| Scavenger | Jets lift the spinning fins | Belly rolls outward |

The pool allows three simultaneous exits. Reduced motion shortens the extra approach to 1.5 metres and replaces the spins with a gentle 300 ms separation. A missed robot veers up intact. Splitting or escaping adds no independent award or damage.

## Save compatibility and verification

Updating build 43 in place keeps Room 12, bridge envelope 1, course 20, generator 16 and the existing score versions of 17 for adults and 18 for Kid. There is no new reset, migration, hash input or preference change. The historical 11→12 migration already ran on build 43.

- `lane_smash_collect_test.gd` checks repeated frames, missed pads, ghost overlap, sensor loss, streaks, the stopped and maximum speed cases, inversion, cleanup and reduced motion.
- `lane_smash_blade_test.gd` checks boundary cadence, lane settling, final contacts, interruptions, attack transitions, missed enemies, split poses, bounded pools and identical ride results and ghost traces with and without rendering.
- The course audit checked 100 named and 16 generated tracks across six difficulties. It checked all authored Collect and Pedal Speed sections and exercised the final marker of one work section of each type in every configuration.
