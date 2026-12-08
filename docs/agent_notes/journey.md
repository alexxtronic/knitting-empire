# journey: every 2026-12-08 module played together (agent `journey`, 2026-12-08)

## For AGENTS.md

## The later game played through: `scripts/checks/journey_check.gd` (2026-12-08)

- One check with everything a real game has on at once (`Objectives.on`, `EmpireGoals.on`, `Reputation.on`, `Quests.on`, `Saga2.on`, `Saga3.on`, `Finale.on`; `Tutorial.on` off so it doesn't lead), from a save at the end of Act 1 to a morning after Act 4's ending: three days of Act 1's free play (Rowan's bell from his row, litter lying and the chip shown, the first coloured-animal hunt pointed at, no bell while she plays the dog), the skip to Act 2 from her bed's "next_chapter" row through acts.scene, Act 2's spine by talking (Rebecca, Barbara, Giorgio's photograph row, Lily, Rebecca, Barbara's letter, Lars, the cornerstone, Rebecca, Wren twice, the fountain at 21:00, Rosa twice with the knits counted, Gary and the giant), Act 2's goals (the grind goals marked done, the story ones met by play) and act_ready, the skip to Act 3 (its story is another agent's: its goals are marked done through `goals.state()["done"]`), the skip to Act 4, the finale (Barbara's row, the floorboard, the vale, the bell rung by `quests.ring()` at dawn bringing the Everlamb, combing, the God Sweater, the porch choice "fold", the card with "Keep playing"), and a morning after.
- At every stage (`_stage()`): no scene or card left open, the reputation chip, coin chip, minimap, Menu button and Objectives box not overlapping and on screen, a first main objective, quests and reputation at most one side line each and at most four side lines besides objectives.gd's own "talk to" list, a JSON save and load of `Game.to_dict()` giving the same flags (play_secs aside), a screenshot. It prints `JOURNEY objectives <stage>: ...` (the top three mains and every side line), `JOURNEY story main <stage>: at N of M mains` (where the act's own story step sits) and `JOURNEY talk <who> -> [scenes]`, for a human to read the pacing.
- `--only=journey`, about four minutes, 69 checks. Saves `99_journey_<stage>.png` (act1_day0, act1_day3, act2_start, act2_clues, act2_wren, act2_truth, act3_start, act4_start, act4_fleece, act4_after), `99_journey_litter.png`, `99_journey_lamb.png`, `99_journey_card.png`. Leaves flags, act, day, coins and the modules' switches as it found them.
- Not covered: Act 3's story (another agent's, still being written), a real knit at the chair in Act 2 (Rosa's test is passed by raising `knit_xp`), the townsfolk (off in the autotest: Lily is a stand-in object as in saga2_check), the grabber in first person.

## What it found, and what I changed (files I may edit)

1. **Quests flooded nothing, but a hunt was invisible**: an offered hunt shows nowhere until the player happens to open the asker's menu. `quests.objectives()` now points at the asker ("<name> has something on their mind", `lines.obj_offer` in data/quests.json) while a hunt waits to be offered, and returns at most one line (`out.slice(0, 1)`). `reputation._objectives()` also returns at most one.
2. **Act 2's talks leaked into Acts 3 and 4**: `saga2.live()` was `Game.act >= 2`, and `a2_on` stayed set, so an unplayed Act 2 scene ("Fifty. I keep saying it out loud") would play at 75 or 100. `live()` is now Act 2 only and `update()` clears `a2_on` once the act is over (40 of 44 act2 scenes need it; the other four are played from saga2's own rows, also behind `live()`). Act 4's letter setting `a2_gran_letter`/`a3_gran_letter` is now harmless: nothing of Act 2's is live then. Barbara's Act 2 letter is a talk scene (a2_barbara_2) and Act 4's a row (`a4_letter`, Act 4 only), so the two can't both show; checked at the Act 4 stage (one letter row).
3. **The coloured animals lost their texture**: quests.gd's Curio set a flat emission colour over the tint. The emission now goes through the coat's own albedo map (`emission_texture`), so fur and face keep their detail and still read as the red one. The Snow Lynx (`flat`) still drops its map: a pale tint can't lighten a tan coat. Not looked at on screen (no curio in the journey; `--only=quests` saves `99_quests_curio.png`).
4. **Litter was a speck**: from the game's camera a can was a red dot (`99_journey_litter.png` before). Each piece is now scaled as a whole (2.6, so its parts stay on the ground together) and its glint ring is wider (0.30 to 0.37 m) and additive.
5. **The Everlamb was dim and tiny**: model_scale 0.5 -> 0.7, and its coat glows faintly through its own map (`lamb.glow` 0.45 in data/finale.json); finale_check closes the camera in (cam_dist 9) for `99_finale_lamb.png`, and so does the journey's.
6. **The bell and the grabber as the dog**: `ring_problem()` refuses while the dog is played ("Paws can't ring a bell…", `bell.dog`), and the grabber click does nothing then. In first person N still rings (fine); the grabber's click in first person is untested.
7. **The finale's card was a check bug, not a game bug**: finale_check called `m._shot()` without `await` and closed the card in the same frame, so the picture was taken a frame later with the card gone. Every `_shot` there is awaited now, the card is held for wear, fold and give (`99_finale_card.png` for wear, `99_finale_card_fold.png`, `99_finale_card_give.png`), and the check waits 0.3 s after closing it so "Keep playing" has run before the day is read. I also moved the card into `hud.root` (as acts.gd's card is) and bring it to the front a frame after it shows; the CanvasLayer it had worked too. Seen: the wear card "And she lived." over the dimmed porch. Small text bug for the finale's author: the card says "1 days on the farm" (no plural).
8. Keepers' names in the dialogue box: already handled (`story_player.gd` `SPEAKER_NAMES`: Thistle, Brannoch, The Spirit of Winter). Nothing to do.

## For the lead (files I may not edit)

- **objectives.gd, the story spine is never in the box.** `extra_objectives` items of kind "main" are appended in the side section, after the coach's Next line, the act's goals and the pinned goals, so Act 2's spine sat at 6th of 7 mains and Act 4's at 7th of 8: the top-left box (first three mains) never shows it. Fix in `build_list()`, right after the tutorial block (the `if main.get("tutorial") != null:` block, before `var ns: Array = Coach.next_step(main)`):
  ```gdscript
  		for cb in main.extra_objectives: # the acts' story spines lead the main objectives
  			for xo in cb.call():
  				if str(xo.get("kind", "side")) == "main":
  					out.append(_o(str(xo["id"]), "main", str(xo["text"]), xo.get("target", null), str(xo.get("detail", ""))))
  ```
  and in the side loop (`for cb in main.extra_objectives: # the 2026-12-08 modules`) skip them: `if str(xo.get("kind", "side")) == "main": continue` before the append. Also the coach's "Next: Knit a sweater" leads every stage of every act in the check (it leads once it has held 300 s); consider letting a story main come before it.
- **objectives.gd, side flood**: the "Talk to X: they have something to tell you" list (`MAX_TALKS`, 4 after Act 1) plus Marcus's favour, litter, a quest and saga3's line reach 7 at Act 4's start. Suggest `MAX_TALKS` 2.
- **saga3.gd (Act 3's agent)**: in Act 4 its objective "Barbara has a letter for you" (`saga3:gran`) still shows beside the finale's own letter step; it should stop after Act 3 (same leak as saga2's, fixed there with `live()` = act 3 only).
- **hud.gd, coin pop over the chip**: the "+N" coin pop rises left of the coin chip, which is where reputation's chip now sits (seen in `99_journey_card.png`: "+3000" over "Renowned"). Move the pop below the coin chip, or have reputation offset its chip down while `hud.coin_pops` animates.
- Toasts: there is one toast label (`hud.show_toast`), so they never stack; they overwrite. On the morning after a skip several modules toast in the same second (level-up, quests, saga2); only the last is read. A queue in hud.gd would fix it.
- Still open from the reputation notes: `town_growth.gd commission_for()` and `sweater_sale.gd reserve()` don't read `reputation.mult()` yet.

## Pacing (from the data's gates)

Act 1 after the story (day 0 = the day `act1_done` is first seen):

| day | what comes |
|---|---|
| 0 | Rowan's bell row; litter starts (9 pieces); the chip |
| 1 | first hunt offered (Crimson Fox), now pointed at |
| 2 | Brenda (Giorgio) |
| 4 | Barbara's parcel |
| 6 | Lars's quiz |
| +3 after each hunt | the next hunt of the act (Act 1 has only the fox) |

Act 2 (day = days since the skip; spine needs only days 1 to 4):

| day | scenes that open |
|---|---|
| 1 | a2_morning (by itself); Rebecca 1; every villager's first talk |
| 2 | Giorgio's photograph row, Lars's radio row, Sabrina 1 |
| 3 | Barbara 2 (Gran's letter, the bell), Steve 1 |
| 4 | Gary 2 (the giant), Rowan 2, a fiancé's first "nearly tells her" |
| 5 | nothing (quests: second hunt from about here) |
| 6 | Giorgio 2, Sabrina 2, Rosa 2 |
| 7 | nothing |
| 8 | Lars 3, Steve 2, Wren 2 |
| 9 | nothing |
| 10 | Barbara 3, Rowan 3, fiancé's second |
| 11 | nothing |
| 12 | Giorgio 3, Sabrina 3, Gary 3 |
| 13 to 14 | nothing |
| 15 | Steve 3 |

The spine can end (truth, needles) by day 4 to 5, while the side talks run to day 15, so the act's tail is talks after the climax. The dead odd days are covered by the hunts (every 3 days, two in Act 2). I made no gate changes: the obvious one (pull Rosa 2 and Wren 2 earlier so the spine doesn't outrun them) would change the story's order, which is the saga2 author's call.

Act 4: the spine is one or two days (letter, floorboard, the vale at the next dawn, the knit, the porch at dusk); nine closing talks are one a day after `a4_started`, and they keep coming after the ending beside the epilogues. Nothing is gated by day, so a fast player reaches the choice before most of the closing talks: suggest the porch scene wait until at least five closing talks are seen (a flag count in finale.gd) if Alex wants the send-off before the choice.

## Models still needed
- None new.

## Results (2026-12-08, through the lock script, 1280x800)

| check | PASS | FAIL |
|---|---|---|
| `--only=journey` | 69 | 0 |
| `--only=finale` | 52 | 0 |
| `--only=quests` | 69 | 0 |
| `--only=reputation` | 17 | 0 |
| `--only=saga2` | 37 | 0 |
| `--only=objectives` | 22 | 0 |
| `--only=hud` | 44 | 0 |

The journey passes with the story spine out of the box's top three: it prints where the story step sits (`JOURNEY story main`) rather than failing on it, since the fix is objectives.gd's (above). Not verified: Act 3's story, a played knit in Act 2, the townsfolk, the grabber in first person, the Snow Lynx's look, toasts colliding on screen (one label), SCRIPT ERRORs beyond what the lock script counts (0 in every run).
