# Revival integration check (2026-12-11)

`scripts/checks/revival_all_check.gd`, run with `--only=revival_all` (about four minutes, 54 checks). It turns all five revival modules on (`main._add_revival_modules` already did for `revival_all`) and plays the revival through using their real rows and functions, no stubs.

Stages, each printing a `REVIVAL_ALL <stage>: ...` line:
1. **Arrival** (Act 1, `act1_toured`, no `act1_done`): town_rundown, nothing fixed, no pitch, no rows even with 5,000c, litter backlog and the chip, every business looking run down.
2. **Act 1 done**: pitch opens, the bakery fixed up through Giorgio's row, the stall through the ground ring, the next morning's income equal to the expected shares and on the card.
3. **Act skip** from her bed (Act 1's goals marked done as journey_check does): restored businesses unchanged, no charter or vote yet, no snow lies before the first snow (weather waits), and with Saga2 on the snow waits for `a2_morning`.
4. **First snow**: starts by itself at 10:00 once `seen_a2_morning` is set (set by hand; Saga2 is on but its a2_morning scene is not played), eight hiders in the café held against the town events, Barbara and Lars free, the Objectives lead with the café line, a sweater each through the real `fs_give` row, `first_snow_done` and `winter_storm_seen` set.
5. **Charter, lights, tourists**: charter called, first vote 7 days on; lights bought on the bakery (ground ring) and a tree (ground ring); Theo arrives next day, a sweater sold to him, the others every two days (S+3, S+5, S+7); tourism rises with each.
6. **First vote**: nothing held while `a2_truth_told` is unset; set it and the vote is held and lost (Nora 3 to Wren 22 with the real `revival.count()` and reputation level); next vote 28 days on.
7. **Fix up the rest** through their rows, hearts raised, count 15 of 25; Barbara's early-vote row is live (a lost vote does not delay an early vote: only an early vote waits 7 days), the vote is won, the Act 3 contract flags set, the Mayor's Office restored free (count stays 7), the vote leaves Barbara's menu and the Objectives.
8. **The morning with everything**: 909c against 99c on the first morning (tourism 1.50 against 1.04), card block, a JSON round trip of `Game.to_dict()` giving the same flags.

Screenshots: `99_revival_all_rundown.png`, `_cafe.png`, `_vote.png`, `_lights.png`, all looked at (the rundown look is subtle from the overhead camera; litter and boards show; the café shows the eight hiders; the lights glow at night).

## Bugs found in the modules

None. The play-through passed on its third run; the first two runs' failures were wrong assumptions in the check itself (an early vote has no wait after a lost normal vote; a float/int JSON comparison).

## Not covered

Saga2's own a2_morning scene (marked seen by hand), the real tutorial, Act 3 after the vote, a lost vote's "concession" scene lines (the scene plays under `story.auto`, only its flags are read), and the tourists walking in from the bus stop (placed by `place_all()`).

## Regression runs with the modules off

See the report returned with this task.

### Regression results (modules off, 2026-12-11)
act1 78 PASS 0 FAIL; saga2 41/0; saga3 50/0; townsfolk 34/0; goals 27/0; objectives 22/0; journey 97 PASS 1 FAIL: "journey act4_after: a first main objective ('')". Not caused by the revival (its modules are off in journey): after Act 4's ending there is no main objective, since the UI polish of e6aa7f1 made the coach and pinned goals quiet then. journey_check's `_stage` still demands one; relax it for `act4_after` (or give the ending a main line). Left for the lead.
