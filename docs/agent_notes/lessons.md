# Lessons for tonight's systems (tutorial.gd, data/tutorial.json), 2026-12-08

## For AGENTS.md (after "Tutorial lessons" in the 2026-12-05 notes)

- **Lessons and cards for the 2026-12-08 systems** (`scripts/tutorial.gd`, `data/tutorial.json`): the reputation, the bell and her towns could only be found through side lines, so each is now taught once. Every line is a draft.
  - **"A tidy town"** (`tidy`, Officer Bekka; `when` `litter`: `Reputation.on` and a piece lying in town): pick a piece up by hand (`rep_pick`, `reputation.st()["picked"]` against its baseline), buy Steve's grabber (`rep_grabber`, `Game.flags["rep_grabber"]`), bin `bin_n` (5) pieces, or every piece there was (`rep_bin`, `"binned"`), open the chip's panel or gain a level (`rep_panel`). The closing card says what reputation does and what raises it. `skip_if` `rep_level_at_least` 2.
  - **"The bell"** (`bell`, Shepherd Rowan; `when` `bell`: `Quests.on` and a coloured-animal hunt can be asked for or is under way, so no step sits for days): take Rowan's bell (`q_bell`, `has_bell`), ring it out of doors (`q_ring`, `quests` `"rings"`), ask the hunt's asker (`q_ask`, any hunt with a stage). The closing card explains the clues, the near-miss lines and that the animal only comes to the bell; the hunt itself is left to the player. `skip_if` `curio_found` (a curio in `curios`, or a hunt found or done).
  - **One-off cards** (data `"cards"`: no objective and no lesson slot, recorded as `"card:<id>"` in `told`): Rosa's winding (`near_rosa_wind`: within `near` 9 m of Rosa with a play left today), and Gary's four town cards (`town_plot` roads, `town_first` the hall, `town_hall` commission and naming, `town_named` ranks and the Towns panel), which ride on `town_growth.objectives()`' own side lines instead of duplicating them. On the first look at all (`cards_seen`) a card whose `veteran` already holds (`wound`: she has wound wool before; `hall`: a town hall stands) is marked told unseen. A card waits for the box to be free and leaves `gap_secs` after it.
  - **`"yield": true`**: while any `main.extra_objectives` callable returns a `"main"` item (saga2, saga3, finale: near constant in Acts 2 to 4), the lesson's step is not the first main objective but a side line (`tutorial.side_objectives()`, registered into `main.extra_objectives` on the first tick, id `tutorial_side`). Its steps still complete by state. Worked out once a tick (`yielding`).
  - **`"wait_quiet": true`**: the lesson's cards and closing card (`pending_outro`) wait until the dialogue box is free, so Rowan's lend line or the hunt's first clue isn't covered. Lesson cards now also wait for `gap`.
  - The new `when`, `skip_if` and card triggers read only with their module on (`main.reputation.on`, `main.quests.on`, `main.towngrowth.on`), and the steps read the modules' flags with `Game.flags.get` (their `st()` would write defaults into the save).
  - `--only=tutorial` now also runs `_new_lessons()`: each module switched on for its part and off again, each lesson started by its condition, each step by the real action (Steve's row, Rowan's rows, `ring()`, picking and binning), each card once with its speaker, the lesson yielding to a fake story step and leading again, the closing card waiting behind the hunt's line, each veteran skip, the town cards from a real company and hall on Eastfield Acres. Saves `99_tutorial_card_tidy.png`, `99_tutorial_tidy_done.png`, `99_tutorial_card_bell.png`, `99_tutorial_bell_done.png`, `99_tutorial_card_wind.png`, `99_tutorial_card_town.png`.
  - Not built: a lesson card replayable from the Objectives list; the minigames other than Rosa's (Lars's counting is named in her card); a lesson for jobs found for townsfolk (the tidy outro names it).

## Models still needed

None.

## Worked round / suspect

- A lesson target that is a litter piece is given as its position, not the node: `objectives.gd point_of()` tested a freed piece with `is` and logged "previously freed instance" (objectives.gd's own bug, untouched: anything else that targets a node freed between refreshes will hit it).
- Lessons still run one at a time: a yielded tidy or bell lesson keeps the slot (as a side line) until its steps are done, so "helpers" waits behind it. Parking was considered and not done.
- In the check the camera doesn't follow Nora to Eastfield Acres, so the town card's screenshot shows Bretton Oaks' roofs; the card itself is right.
- Not played by hand: the timing of cards against real story scenes, and how the wind card feels arriving as she walks past Rosa's stall.
