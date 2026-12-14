# Lane Smash revision 35 · Build 42

## Settings on the first Android launch

| Preference | Default | Scope |
| --- | --- | --- |
| Best-ride ghost | On | Each rider |
| Background motion | Full | Each rider |
| Graphics | Auto | Each rider, with a fresh device performance estimate |
| Music | On | Device |
| Sound effects | On | Device |

Android restores these defaults once, including on upgrades with the ghost disabled.
Later changes survive restarts and future app updates. Desktop preferences, system
volume, the launcher, profiles, ride history, scores and ghost recordings are unchanged.
See [the startup sequence](../lane-smash/ARCHITECTURE.md#android-settings-and-ghost-visibility-in-build-42).

## Comparing rides

- The countdown and the ride use the same rider's best compatible completed attempt.
  The target remains one whole point higher than the displayed best.
- The footer keeps the saved final score. It compares the two whole scores at the
  same elapsed time and labels the difference from the current rider's perspective.
  A tie displays **TIED ON POINTS**. A distance lead can coexist with a points deficit.
- The ghost switch lives under **Settings & history → Ride** and in the in-ride
  **Settings** panel. Changing it never pauses or restarts the ride. With **GHOST OFF**,
  the footer still compares scores when a recorded sample exists.
- The motorcycle follows recorded travel. A small badge above the recorded lane
  fades in as the motorcycle goes out of view or overlaps the rider. It never changes
  the target lane. Missing or ended coverage clears the marker and live comparison,
  keeps the best score and explains the gap. Numerical updates remain at 1 Hz.
- Course 20, generator 16, scoring 17 for adults and 18 for new Kid rides, the
  bridge and Room schema 11 are unchanged.

## Validation and installation

- 92 Godot tests across 12 focused suites passed, including a fresh install,
  an existing disabled ghost, multiple riders, changes after the reset,
  offscreen positions, recording gaps, score ties, the menu and the countdown.
- 62 Android tests passed across the settings, record, timeline, backup and
  database migration suites. Android lint reported 0 errors and 79 warnings.
  The older multi-game menu tests are outside this set. Four of them previously
  failed because their games are absent from this fork.
- The desktop render check used synthetic rides with music disabled. The game
  pack extracted from the signed APK passed separate settings, ghost, score,
  catalog and Kid compatibility checks.
- Installed **1.2.0-lane-smash.35** over build 41 via Wi-Fi on December 14, 2026.
  The ARM64 package and signing certificate matched the preceding release.
  Android kept the original installation timestamp. The app launched, displayed
  the defaults above and reported the bike connected and ready. No ride was
  started for this check.
- The fresh automatic backup matched the previous backup except for the export
  timestamp. The five completed attempts retained all 45,000 ghost samples.

APK SHA-256 is `9346617d1a5c6122aede1d845d594e4e3f44a30f11bc1c2d4a686b25de395da2`.
