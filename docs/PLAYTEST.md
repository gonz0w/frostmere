# Playtest a Frostmere source candidate

Use this guide for the [RC1 preparation record](https://github.com/gonz0w/frostmere/issues/89).
Copy the full **source revision** from that issue. The older Windows download
predates the new expeditions. It cannot verify this candidate.

## Start a separate adventure

Use a fresh Git checkout with Python 3.11+ and the [pinned Godot setup](PLATFORMS.md#pinned-dependencies).
Run these commands from the checkout, replacing `REVISION` with the supplied commit.
On Windows use `python` if needed.

```sh
git switch --detach REVISION
python3 tools/playtest.py warrior --check
python3 tools/playtest.py warrior
```

The first command selects the candidate in your fresh checkout. The check imports
committed game files into a temporary directory and asks Godot to verify its QA
save location. The play command repeats those checks before launching. Allow time
for import on every launch. Use `--godot "path to executable"` for an existing
pinned editor. A failed check stops play. Look in `build/playtest/` for the log.

- Compare the printed source hash with the requested revision. The launcher reads
  the committed runtime and ignores local edits. Ordinary launchers use your
  normal adventure. Use **playtest.py** each time for these campaigns.
- Replace `warrior` with `ranger` or `mage` for separate saves. Each label selects
  a folder. After the opening, press **C**, choose **Starting playstyle** and
  equip owned starter pieces. Earn any missing gear through normal play.
- Resume by repeating the same command at the same revision. Close one game
  before starting another. A different revision uses fresh folders. This route
  bypasses legacy profile migration and grants no gear or progress.
- Before testing recovery, quit the game and back up the complete printed
  `Frostmere-QA-<12-character revision>-<route>` folder. Look under
  `~/Library/Application Support/` on macOS, `%APPDATA%` on Windows, or
  `$XDG_DATA_HOME/` (usually `~/.local/share/`) on Linux. Restore only the
  matching QA folder with the game closed. Keep normal saves separate.
  Test [migration](SAVE_MIGRATION.md) and [packaged builds](PACKAGING.md)
  separately in a dedicated test account with disposable profiles.

## First session

1. Start a timer at the opening. Check lantern interaction, subtitles and audio.
   Reach Edda, accept Oldwatch and check the journal with **M**.
2. Walk, sprint and jump on stairs, landings, bridges and doorways. Approach
   walls from both directions. Switch cameras with **V**. Check shops,
   workstations and quest prompts. Distinguish a camera passing through a
   wall from your character crossing it.
3. Fight a group. Dodge the shrike's ground ring or the hart's antlers.
   Try a finisher with **X** on a weakened enemy. Check warning readability
   with reduced effects. Loot once and upgrade something at the forge.
4. Save and quit mid-objective. Relaunch and check location, equipment,
   quest progress and whether a harvested creature stays harvested.
   If progress disappears or saving is disabled, stop and preserve the QA folder.

## Campaign and expedition coverage

Time a fresh [campaign](README.md#main-chapters) for each build through homecoming
with earned resources. Record active minutes separately from breaks, deaths,
resupply trips, ammunition, healing, mana waits and any point where progress stalls.
Include your equipment and faction choices. Report which routes you skipped.

| Optional trip | Entry and detour | Check on return |
| --- | --- | --- |
| Cold Hold | Restore life support, talk to Rook, climb east from the Specimen Gallery | Pressure-Seal and Coilbreaker design |
| Unmoored Observatory | Find Ione on the west-side south bridge, climb east from the Lens Garden | Skyglass Ward and Prism Lance |
| Debt Furnace | Find Venn on the east-side south bridge, climb west from the Slag Gallery | Soulbound Temper and Cinderburst design |

Record first-visit time separately for each [expedition](WORLD_DESIGN.md#optional-expeditions).
Try leaving and returning, saving on the raised floor and reloading after
the guardian falls. Verify each relic and reward can be collected only once.

## Desktop checks and reports

On the M1 with 32 GB, Windows x64 and Linux x64, record graphics settings,
resolution, display scaling, GPU and driver. For Linux record separate X11 and
Wayland results, distribution, audio stack and any VM or GPU passthrough.
Check keyboard layouts, remapping, focus after switching apps, mouse capture,
fullscreen, audio device changes and [accessibility](ACCESSIBILITY.md) at
100% and 150%. Include HiDPI and ultrawide where available.

Use **F3** during travel, crowded combat and the first and repeat Rimefang
encounters. Record any freeze, approximate time, focus state, recent save or
area change and whether the audio continued. Include session length and
hardware limits. A brief smooth run cannot qualify long-session performance.

Record results on the linked GitHub issue or [report a reproducible defect](https://github.com/gonz0w/frostmere/issues/new?template=bug_report.md).
Remove account names and private paths from logs. Keep saves and raw profiler
traces private. Copy this template once per run.

```text
Revision / package checksum if applicable
OS / hardware / GPU driver / display / session type
QA route / actual playstyle / camera / active minutes
Location or landmark / approach direction / quest step
Steps / expected / observed / repeats / recovery
Supplies and upgrades / deaths / time lost / blockers
Save and restart result / checks skipped / sanitized evidence
```
