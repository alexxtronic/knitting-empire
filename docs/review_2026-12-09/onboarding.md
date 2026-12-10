# Onboarding review: the first two hours and how the game teaches itself

Reviewer: `onboarding`, 2026-12-09. Read only; Godot was not run. Paths are relative to the repo unless they start with `/tmp`.
Tags: [measured] a tool printed it, [arithmetic] computed from data (sum shown), [read] read in code, data or a screenshot, [opinion] judgement.
Nobody has watched a stranger play the first hour yet (asked for in REVIEW_2026-11-30 section 6 item 1 and STEAM_READINESS step 19). Everything about how it *feels* below is [opinion].

## 0. Verdict: the three biggest problems of the first hour, ranked

1. **The teaching is words that vanish, not steps that wait.** Act 1's hardest instructions are toasts of 46 and 47 words that stay 3.2 seconds (`act1.scene:416`, `:427`; `hud.gd` `show_toast`: 2.6 s hold + 0.6 s fade) [arithmetic: about 14 s to read at 200 words a minute]. After Act 1, lesson cards of 38 to 65 words close on the first click anywhere, and a click is also how she walks (`main.gd:2283` calls `hud.hide_dialogue()` on every left click in the world), and each shows once (`tutorial.gd:566-571`). Nothing stays until the player has done the thing. This is exactly what Alex asked to change.
2. **Too many teachers, and they disagree.** Seven separate systems speak: story lines, the goal banner, toasts, keycap hints, one-time tips, lesson cards, the Objectives box with the coach's "Next" line. None checks the others (`main.gd` `_update_tips` 5180-5190, `_update_hints` 5229-5258, `tutorial.gd:562-575` cards). The same key is given two ways on one screen (gate: banner says G, toast and bar say T, `/tmp/ke_lead/26_act1_building.png`), and the dog is introduced three times with three different instructions (section 3).
3. **The core verb is never taught.** The game's loop is "play the dog, bark, fill the Fright bar, lead it home". Act 1 teaches a different herding (strays shy from the dog; a bark does nothing to them: `main.gd:2746-2756` sends barks only to `wildlife` and `wolves`). There is no lesson for catching in `data/tutorial.json` (its lessons are crops, knits, bonfire, build, harvest, helpers, tidy, bell). Barking, the Fright meter, the herd limit of 2 and the catch limit of 3 a day are first met unguided, by a 41-word "Next" line and 3-second toasts.

## 1. Red flags (fix before any tutorial work; all size S)

| # | Finding | Evidence | Fix |
|---|---|---|---|
| R1 | **RED FLAG. The knit menu opens far wider than the screen on every knit made from lamb wool alone, which is every knit in Act 1, the first included.** The title, the yarn cards, the "Common" bar (the one with 75% in it), the stars line and the close button are off screen. The three slots and both buttons stay on screen and Enter still knits, so it is not a blocker, but it is the first menu of the game's main verb. [read + arithmetic] | `/tmp/ke_lead/97_knit_menu_act1.png` and `97_knit_menu_two.png` (both wool only) against `97_knit_menu.png` (fox fluff in the bag: fine). Cause, in the working tree as of today (another session has uncommitted edits in this file; the mechanism is unchanged): `knit_craft.gd` `open()` (351-364) calls `_autofill()` (339-346), which makes three `add_unit()` calls, each calling `refresh()` (434), then `refresh()` again (360); `refresh()` (468 on) adds three 170-unit slot buttons each time and only `queue_free()`s the old ones (472, 490), so the row holds 12 buttons in that frame; `open()` then calls `_panel.reset_size()` (363) in the same frame. 12 x 170 + 11 x 10 = 2,150 units; the picture `97_knit_menu_two.png` has its bars 287 px apart at the test's 0.8 scale = 359 units x 6 = 2,150. The Act 1 picture has 14 buttons (two left from the check's scarf step): 2,510 units, bars 335 px apart = 418 x 6 = 2,510. The viewport is 1,600 units wide (`project.godot` 24-27). The check passes because it counts slots, not layout. | `remove_child()` before `queue_free()` in `refresh()` for `_cards` and `_slot_box` (the fix `hud.set_colors` got on 2026-12-06), or defer `reset_size`. Add a check that the panel's rect is inside the viewport. **Lead: please confirm with one live knit; I could not run the game.** |
| R2 | **RED FLAG (wrong key in the first building task).** The Act 1 banner says "set a gate in it (G)". The gate is T. G is the horse key and does nothing without a horse. The same "(G)" is in the full-pens tip and the coach's pen line. [read] | `data/scenes/act1.scene:417`; `main.gd:5162` (tip "pen"); `coach.gd:71`. Truth: `homestead.gd:760` (T cycles fence, gate, take up), `play_ui.gd:36,135` (a Gate button and "T:" on the bar), `main.gd:2460` with `horse.gd:284-286` (G returns at once when no horse is owned). Seen together in `/tmp/ke_lead/26_act1_building.png`. | Replace "(G)" with "(T, or the Gate button)" in the three places. |
| R3 | SHOULD FIX. Rent is announced in a toast nobody can see: `act1.scene:210` ("... Rent: 90c a week, into her tin on the table.") is overwritten in the same frame by line 213's toast. `show_toast()` replaces at once; only `announce()` queues (`hud.gd:1837-1852`). [read] | as cited | Make `@toast` use `announce()`, or merge the two lines. |
| R4 | SHOULD FIX. "There. Supper, in a few hours." (`act1.scene:305`). Turnips take 24 game hours (`data/crops.json` turnip `hours` 24 = 20 real minutes) and grow only while watered (`plot.gd:139,175`). Watering is told once, by "Planted turnips. Don't forget to water them!" (`main.gd:4240`), a 3.2 s toast fired as the `act1_planted` scene begins. [read] | as cited | Line: "Supper, tomorrow, if I water them." and teach watering as a step (Part B, lesson 6). |
| R5 | SHOULD FIX. A step can still be lost. `knit_done` is not in `KEPT_EVENTS` (`story_player.gd:43`). Wren names Steve and Rosa in one breath (`act1.scene:268-269`); a player who buys yarn first and knits before planting fires `knit_done` while `act1_knit2` still waits for `act1_yarn`. Later the story says "Knit another sweater" and she has no lamb wool. [read] | as cited | Add `knit_done` to `KEPT_EVENTS`, or let `act1_knit2` also fire from `act1_yarn` when a sweater is already in her bag. |
| R6 | SHOULD FIX. One purchase can stall the story for a day. Wren pays 75c at the opening price (`first_sale_min` 75; the panel opens at the bottom of her range, `sweater_sale.gd:348-349`). Seeds 25c + lamb wool 36c (`wool_pack_price`) = 61c, leaving 14c. Steve's hello says "Hoes are cheap" (25c): 75 - 25 - 25 = 25c, 11c short of Rosa's wool, with no sweater and no wool to make one. [arithmetic] | `data/economy.json` `story.first_sale_min` 75, `wool_pack_price` 36, `store.tools.hoe` 25, `store.seeds.turnip` [5, 25] | Open Wren's panel at the top of her range, or raise `first_sale_min` to 100, or let Rosa give the first pack on credit when she is short (the `rosa_credit` flag exists). |

Note on line numbers: another session edited `scripts/main.gd` while I read it (its lines moved by about 40). `main.gd` numbers here were re-read at the end; I name the function as well so they can be found again.

---

# Part A. What a new player meets today

## 2. Step by step, from New Game to the first lessons

Existing teaching items get an ID (T1...) so Part B can say what replaces what.

**The teachers.** T1-T9 keycap hints, bottom left, 9 s each with a 9 s gap, once per save (`main.gd` `_hints()` 5210-5222: T1 walk, T2 talk/gold star, T3 camera Q/E, T4 run, T5 dog, T6 minimap, T7 bag, T8 first person and T9 photo camera after `act1_done`). T10-T24 scene toasts, 3.2 s each. T25a-j one-time tips, bottom centre, 11 s, at most one every 20 s (`_tips()` 5153-5167; all but "build" wait for `act1_done`). T26 the coach's "Next" line (`coach.gd`, after `act1_done`). T27 lesson cards (`data/tutorial.json`, after `act1_done`). T28 the story's goal line in the banner with a gold light at its spot. T29 Empire goal lines (`data/goals.json`). T30 the key guide, bottom right (`hud.gd:944-958`). T31 Wren's spoken range in the sale panel. T32 Gran's note in the bag.

| # | Step (scene) | What she is told, by whom, in what form | What she must do | How she knows it worked | If she does something else |
|---|---|---|---|---|---|
| 1 | Arrival (`act1_arrival`, 29 lines, 339 words, one choice) | Story lines; Wren names five shops in five camera cuts | Click or Space through | Banner "Go to Gran's house" (T28), gold light | Nothing else is possible |
| 2 | Free in town | T1, then T3, T4, **T5 "Tab: Play as the dog"**, T6 in the first two minutes; T2 near a starred person | Walk 25 m west (click, or hold) | The note scene starts at the door | Shopkeepers' hellos are optional. Giorgio's gives a pastry and T10. **Pressing Tab here makes her the dog; area triggers only look at Nora (`main.gd:13896`), so the dog at Gran's door starts nothing** |
| 3 | Gran's note (`act1_note`, 11 lines, 227 words) | Story; T11 (lost, R3); T12 "Click the rocking chair and choose Knit." | Click the chair, "Knit…" | The knit menu opens | - |
| 4 | First knit | **Nobody.** The menu shows three filled slots, six rarity bars and two buttons, with no word on what autopilot or the game is (and R1). The game's only help is "Keys D F G H, or the arrows" on the song list (`knit_game.gd:797`) | Press one button. Autopilot: a 6 s bar (`data/knit.json` `skip_seconds[0]`). Game: pick a song, play | The reveal: the sweater turning, "Wear it" / "Put it in storage" (neither explained) | Esc cancels and gives the energy back |
| 5 | Wren at the door (`act1_knit`, 18 lines, 240 words) | Story; T13 wardrobe toast in mid-scene; Wren: "Anywhere from Xc to Yc and it's a deal" (T31) in the panel | Set a price with -20 -5 +5 +20, press Offer | Coin pop, Wren's next scene | Shut the panel: Wren's menu has "Name your price". Sell to someone else: `act1_sold_elsewhere` carries on. **This is the one step that is properly guided today** |
| 6 | Seeds (`act1_sold`) | Banner "Buy turnip seeds from Steve at Builder's Delight", gold light | Walk 42 m, click Steve, "Buy from Steve…", Seeds tab, the card | Item reveal, then Nora's line | Yarn first is kept (`KEPT_EVENTS`). A hoe first: R6. The shop menu and its tabs are not explained |
| 7 | Planting (`act1_seeds`) | Banner + T14 "Click one of Gran's beds and choose Plant turnips." | Click a bed, "Plant turnips" | T15 "Don't forget to water them!" as the next scene starts | Not watering: nothing grows; a drop floats over the bed (`plot.gd:182`) |
| 8 | Yarn (`act1_planted`) | Banner "Buy more yarn from Rosa at the Yarn Barn" | Buy 3 lamb wool (36c) | Nora's line | - |
| 9 | Second knit (`act1_yarn`, `act1_knit2`) | Banner | Knit, then walk to the market stall | Rosa's scene starts inside a 3.4 x 2.6 m rectangle (`data/areas.json` "market") | Sold elsewhere first: `act1_knit2_sold` covers it. Knitted before planting: R5 |
| 10 | Market (`act1_market`, 15 lines) | Story; +60c, 5 lamb wool on credit; banner "Find where that bleating is coming from" | Walk 36 m to the pond | Rowan's scene | - |
| 11 | Rowan and the strays (`act1_strays`, 26 lines, 313 words, two choices) | Story; T16 toast; banner "Rowan 1/4. Get wood..." (27 words) | Buy 10 wood (30c) or fell a tree | `act1_wood`: Nora's line | Wood bought earlier is kept |
| 12 | The pen (`act1_wood`) | **T17, 46 words, 3.2 s**; banner, 31 words, with the wrong key (R2) | B, F, click panels round a patch, T, click a gap, close it (7 panels + a gate = 9 wood) | Toast "The pen is closed, with a gate." and `act1_pen` | On B, tip T25j pops about furniture ("R and T turn it", `main.gd:5166`, the one tip that does not wait for Act 1's end) just as T starts to mean "gate". The builder's own bar (`play_ui.gd:135`) is the best teacher here: it stays |
| 13 | Herding (`act1_pen`) | **T19, 47 words, 3.2 s**; banner "Rowan 2/4..." | Tab, walk the dog behind each stray, push it through the gate | "One's in! (n in the pen)" | On Tab the game says **"Bark (right-click) at a wild animal until its Fright bar fills"** (T20, `main.gd:2673`). Barking does nothing to strays |
| 14 | Shearing (`act1_flock`) | T21; banner "Rowan 3/4. Shear your sheep: click a woolly one and choose Shear" | One left click on a woolly sheep (since 2026-12-05 there is no menu to choose from: `main.gd` `shear_click` 2836) | +2 lamb wool, Nora's line | Sheared before penning: kept |
| 15 | Third knit, sale (`act1_knit3`, `act1_rowan_done`) | T22; banner "Rowan 4/4. Sell your sweater to someone in Maple Grove" | Knit; click anyone, "Offer them a sweater", haggle (unguided this time) | T23; the clock jumps to 18:30; banner "Head home" | - |
| 16 | Porch (`act1_porch`, 18 lines) | Story; she sleeps; T24 "Act 1 complete" | - | Morning | - |
| 17 | The first free morning | Everything at once: section 4, case (a) | - | - | - |
| 18 | Lessons (`tutorial.gd`) | One at a time as the first main objective: Crops (Steve), Knitting (Rosa), Building (Steve), Bonfires (Rowan, from 18:00), Harvest (Steve, when a crop is ripe) | Each step by doing it | "Lesson done: X" toast and a closing card | The card dies on her first click. **Building holds the only lesson slot** (section 6, item 4) |

## 3. Mechanics needed in the first two hours that are never taught, or only by a toast that vanishes

Two hours of play is about six game days (a day is 20 real minutes: `game_state.gd:19` `DAY_SECONDS` 840 s for the 14 daytime hours, plus 360 s of night), so sleep, food and catching all come up.

| Mechanic | How it is taught today | Verdict |
|---|---|---|
| Barking, the Fright meter | T20 toast (3.2 s), tip T25g when a wild animal is within 12 m (11 s), goal line "Catch a wild animal with the dog (Tab, then bark)", Next line of 41 words (`coach.gd:77`) | **No step-by-step teaching of the game's main verb.** [read] |
| Herd limit (2 per dog), daily catch limit (3 in Act 1) | Only at the moment of refusal: the meter reads "Enough for today: 3 of 3 caught" (`data/wildlife.json` `herd_per_dog` 2, `catch_per_day` [3,5,8,12]) | Never taught |
| Leading a herd home, H to send the dog home | The dog's banner while she plays him (`/tmp/ke_lead/82_coach_dog_banner.png`); Next line "Lead it home" | Banner is good; nothing explains penning |
| Shearing by one click, the shears cursor | T21 and the banner still say "choose Shear" | Works anyway; text is stale |
| Pen builder keys, gates | T17 (3.2 s), the builder's bar (stays), wrong G in the banner | Bar good, rest poor. Closing a gate by clicking it: never taught (harmless) |
| The six need bars | Icons with tooltips; "You're too tired" toast (`game_state.gd:666`) | Never explained |
| Eating | T10 only if she talks to Giorgio: "Click it in the hotbar". The goal line says "right-click it in your bag"; the tooltip says "click it again in your hand (or press its key again)" (`hud.gd:772`). Three wordings | A full bar lasts about three game days (`game_state.gd:16,206`), so she is hungry around the end of the first hour [arithmetic: 3 x 20 min] |
| Sleeping, the midnight collapse | Tip T25h at 21:00, only after Act 1. In Act 1: nothing. Free play from 9:10 to midnight is 650 s + 4 x 36 s = 794 s, about 13 minutes [arithmetic]; scenes and knitting stop the clock. A first-timer reaches night during the pen or the herding and gets "You stayed up too late and fell asleep where you stood!" (`main.gd:2038`). `/tmp/ke_lead/26_act1_building.png` is already on Day 2 | Untaught where it first happens |
| Warmth and sweaters | T13 says the wardrobe is "to choose what to wear". Nothing says a sweater keeps her warm | Never taught |
| Knit menu: slots, rarity, stars, autopilot or game | Nothing at the first three knits. After Act 1: three cards of 54, 65 and 55 words | Taught late, in walls of text |
| Wardrobe full blocks knitting | A toast and a note in the menu when it happens | Fine |
| Haggling | Wren's guided sale (good). After it: tip T25d (55 words), Next line (48 words) | Second sale unguided |
| Red pin, gold star | Gold star: T2. Red pin: inside T25d and the Next line | Red pin buried |
| The market stall | Inside T25d and the Next line; goal 14 of 24 | No steps |
| Shop menu and tabs | Nothing | Never taught (it is simple) |
| Wood bag cap (20) | The greyed row when full | Fine |
| Build & Buy and its tabs | T25j (42 words, fires in the middle of the pen task); the Building lesson teaches walls only, not furniture | Furniture never taught |
| First person (V), world map (M), Objectives (O) | V: T8. M and O: only the key guide, 11 px text at 55% white (`hud.gd:945-946`), barely legible in every screenshot. T6 teaches the minimap, not M | M and O never taught |
| The blue route | One line inside the Objectives panel: "Click one to show the way with a blue line" (`/tmp/ke_lead/83_objectives_panel.png`). Off by default (`objectives.gd:282-298`) | Hidden |
| Saving | Autosave every 60 s with no sign (`main.gd:2041`); "Game saved." only from the menu (`:809`); T25h says sleeping saves | Never shown. Open since REVIEW_2026-11-30 U17 |
| Rent (90c a week) | T11, never seen (R3) | Lost |
| The horse | Pinned goal line with its key | Fine |

## 4. Two or more teachers at once, or teachers that disagree

a. **The first free morning** [read]. Within about ten seconds of `act1_done`: the toast "Act 1 complete..." (T24); the toast "Goal done: Plant a seed..." (+15c), because that goal counts her Act 1 planting (seen in `/tmp/ke_lead/82_coach_next.png`); the Objectives box, new, with a lesson row, a Next row and goals; the banner switching to "Crops 1/3 · ..."; Steve's card, 63 words once its crop list is filled in (`/tmp/ke_lead/99_tutorial_box.png`); tip T25a "Click anything...", drawn at the same anchor as the card (`hud.gd` `_place(dlg_panel, 0.5, 1.0, (0, 96))` and `_place(tip_panel, 0.5, 1.0, (0, 98))`), neither checking the other; keycap T8 (V), then T9 (P); then a new tip every 20 s (shear, knit, sell).
b. **Building the pen**: banner (G) + toast (T) + bar + tip T25j (T turns furniture). `/tmp/ke_lead/26_act1_building.png`.
c. **The dog, three ways**: T5 in minute one ("Play as the dog", nothing to do with him yet); T19 ("come round behind them and steer them in"); T20 ("Bark... until its Fright bar fills"), shown at the very moment she presses Tab to do what T19 said.
d. **Wren's sale**: the panel, the banner and keycap T7 "I: Look in your bag" together (`/tmp/ke_lead/27_act1_wren_sale.png`); `_update_hints` does not look at `panel_open()`.
e. **Lesson hand-over**: "Lesson done: Crops" toast + Rosa's 54-word card + banner + box in one frame (`/tmp/ke_lead/99_tutorial_card_rarity.png`).
f. **Steve's voice** [opinion]: Wren says "No small talk"; his hello is "Tools. Seeds. Furniture. Hoes are cheap." / "That's two." His lesson cards run to 63 words. The Building and Crops lessons break his character.
g. **Eating**: three wordings (table above). **Shearing**: "choose Shear" against one click.

## 5. Text walls in the first two hours

Of the 17 cards in the five early lessons, 15 are over 35 words (crops 38/39/49, knits 54/65/55/47, bonfire 48/29, build 41/50/46/46/57/31/48, harvest 42) [arithmetic, word counts by script over `data/tutorial.json`]. The worst five things a player can meet:

1. Gran's note in the bag, **214 words** on one card (`homestead.gd:29`, T32; open since REVIEW_2026-11-30 U7, which counted 180).
2. "A sweater takes two or three yarns, one in each slot. The rarest yarn on the needles sets the rarity: with three of the same rarity there's a 75% chance of that rarity and a 25% chance of one better; with two it's certain; one rare yarn among plain ones gives it 70% of the time. Stars are separate: 1 to 5, the knit's quality." (65 words, `knits:menu`)
3. Steve: "Seeds come from me at Builder's Delight. Not every crop grows at the same speed. Days to ripen: turnips 1, carrots 2, potatoes 3, cabbages 4, pumpkins 5, tomatoes 6, corn 7, strawberries 8, ember peppers 9 and honey melons 10. The slower ones sell for a lot more, but the rarest seeds aren't in stock every day, so buy what you see." (63 words filled, `crops:seeds`)
4. "A closed room has no way in until you cut one, and the Door tool is already in your hand. Click one of the walls the room shares with your house, or any wall of the room. The first door is free, and clicking it again takes it out. Windows and sliding doors work the same way." (57 words, `build:door`)
5. Tip: "Offer a sweater to anyone: click them and choose Offer them a sweater. A red pin means they want one today and pay well; the rest pay a little less. Rosa always buys at her price. After noon you can rent the market stall in the square: buyers come to you there and offer more." (55 words, 11 s, `main.gd` `_tips()` "sell")

By words per second the worst are still T17 and T19: 46 and 47 words in 3.2 s.

## 6. Where a player can get stuck or break the order

`KEPT_EVENTS` (`story_player.gd:36-82`) fixed the 25 November stalls: seeds, planting, yarn, wood, pen, penning and shearing can now come early or during a scene. Still open:

1. `knit_done` is not kept (R5).
2. A 25c purchase between the first sale and the yarn (R6).
3. **The dog does not trigger scenes** (`main.gd:13896` tests `player.position` only). Open since REVIEW_2026-11-25 section 3 ("Areas only notice Nora"). It matters more now that T5 invites her to become the dog in minute one. [read]
4. **The Building lesson blocks the others.** Lessons run one at a time (`tutorial.gd` `tick()`, 384 on; the builder's own note in `docs/agent_notes/lessons.md`: "Parking was considered and not done"). Building needs a closed room: four walls at 80c or 10 wood each (`data/economy.json` `building.wall`, `wall_wood`) = 320c or 40 wood, and her wood bag holds 20 (`story.wood_bag.caps[0]`). She ends Act 1 with roughly 75 + 60 + one more sale, less 25 + 36 + 30, so about 150 to 230c [arithmetic]. Until she has 320c the slot is taken, so Bonfires cannot start at dusk and Harvest cannot start when the turnips ripen. [read + arithmetic]
5. The market scene and three goal lights use fixed coordinates (`data/areas.json` "market" [46.8, -7.0, 3.4, 2.6]; `act1.scene:276, 307, 326`) while the scene itself stands people "by market_stall". If the stall or a shop is moved in the world editor, the light and the trigger stay behind. [read; I did not check today's layout]
6. Night falls on the pen task (section 3, sleeping). Not a stall, but a first-timer builds and herds in the dark with no lantern and no word about bed.

## 7. Minutes to each core verb [arithmetic]

Method, used once for all rows: reading at 200 words a minute plus 1 s a line (Act 1's path is 1,821 words in 139 lines, about 12.6 minutes with its waits and scripted walks); walking 463 m in all at `walk_speed` 1.5 m/s (5.1 minutes; half that running); 6.5 minutes of menus and doing. That is a brisk player who reads everything once and never gets lost: **about 24 minutes to the porch**. A first-timer at 1.5 to 2 times that: 35 to 50 minutes.

| Verb | Brisk player | First-timer (x1.5 to x2) |
|---|---|---|
| First knit finished | 5 min (6 if she plays the song) | 8 to 10 |
| First sale (Wren) | 7 min | 10 to 14 |
| First seed in the ground | 8.5 min | 13 to 17 |
| Pen built | 17.5 min | 26 to 35 |
| First time as the dog | 18 min | 27 to 36 |
| Strays penned | 20 min | 30 to 40 |
| First shear | 20.5 min | 31 to 41 |
| First bark-and-catch of a wild animal | after the porch: 26 min at the very earliest, and only if she finds the verb by herself | 40 min to never |

The opening itself is 2.7 minutes of reading before the player controls anything, then 4.4 minutes to the first thing she does with her hands. [opinion] That is acceptable for a story game; the long gap is between the first sale (minute 7) and the first new verb (the pen, minute 17), which is ten minutes of errands between shops.

---

# Part B. A step-by-step tutorial with popups and an NPC guide per topic

Every line of text below is a DRAFT for Alex. Step texts are at most 20 words.

## 8. The popup (call it the guide card)

| Question | Answer |
|---|---|
| What it looks like | A small card: the guide's portrait (56 px, `assets/portraits/<id>_warm.png`; all ten guides have the eight moods), their name, "Step 2 of 5" with pips, one line of at most 20 words, and the key as a keycap (`hud._keycap()` already draws them). Two small buttons: "?" and "Skip". |
| Where it sits | The left edge, under the Objectives box (the box is 280 wide, `objectives.gd:60`). That column is the one place nothing else uses: toasts and the banner are top centre; the dialogue card, tips, the pen builder's bar and the hotbar are bottom centre; the minimap, Build & Buy and the shop menu are on the right; need bars and keycap hints are bottom left. The knit menu is 780 of 1,600 units in the middle and the sale panel is narrower, so the card clears both. In Build & Buy the Objectives box hides (`objectives.gd` `_show_box`) and the card moves up into its place. |
| When it hides | In a story scene, on the title, asleep, in the cinematic camera, on the full-screen map, and during the knitting game (the game's own left panel is there; the one line it needs is drawn on that panel). While the sweater reveal or the item reveal is up it waits behind them (`main.reveal.visible`; `item_reveal.gd` near line 280 already waits the same way). |
| How it goes away | Only by doing the step. It ticks, chimes (the journal sound) and the next step slides in. No "Next" buttons, no timers, and a click in the world does not close it. |
| Pointing at the world | The blue route and badge that `objectives.gd` already draws. While a lesson runs and she has tracked nothing herself, the lesson's target is tracked for her (set `Game.flags["objective"]` to `"main"`). In Act 1 the story's gold light already stands on the spot. |
| Pointing at the HUD | New: a pulsing gold ring and a small bouncing arrow round one Control, drawn on a layer above the HUD from the Control's `get_global_rect()` each frame. Steps name the Control (`"point": "ui:dog_btn"`). The card must never overlap the ringed Control: the check in section 12 tests it. |
| "Show me again" ("?") | Replays the ring or route pulse and opens a second line under the step, the "why" (at most 35 words), where the detail in today's cards goes. `tutorial.repeat()` (`tutorial.gd:579`) becomes this. |
| "Skip" | First press: "Skip this lesson" or "Turn tutorials off". The second calls `tutorial.skip_all()` (`tutorial.gd:67`). Settings gets a "Tutorial popups" switch that sets and clears the same `off` flag, and the Objectives panel gets a "Lessons" foot row listing finished lessons to replay. Neither control exists today (only `tutorial_check.gd` calls `skip_all`). |
| Reload in the middle of a step | Nothing to build beyond drawing the card from state. The lesson, the step number and the baselines are already in the save (`Game.flags["tutorial"]`: `lesson`, `step`, `base`), and steps are judged from real state, so a step done before the save ticks over after the load. The card is shown whenever its step is current, not once (today's `told` list is what makes a closed card gone for good). |

## 9. Build it on `scripts/tutorial.gd`: yes. What the engine lacks

Keep the engine. Its model is right: lessons, steps that complete on real state against baselines, `when`, `skip_if`, `after`, `yield`, `wait_quiet`, state in the save. Seven gaps:

| Gap | Where | Change |
|---|---|---|
| Silent during Act 1 | `active()` needs `act1_done` (`tutorial.gd:73-74`); the guided branch of `objectives.gd` `build_list()` (367-373) never asks the tutorial | Lessons get a story window: `"from": "act1_note", "until": "act1_knit"`. In Act 1 the story's `@goal` stays the main objective and the source of truth (`Game.flags["goal"]`); the guide card adds the how. A lesson whose `until` flag is set ends quietly, so the story can never wait on a lesson |
| Cards are timed and shown once | `_speak()` 562-575, `hud.show_dialogue(..., 28.0)`, `main.gd:2283` | The guide card of section 8 |
| Targets are world points only | `target_for()` 714-765 returns a Node3D or Vector3 | `"point"` also takes `ui:<name>`; a small registry maps names to Controls (`hud.dog_btn`, the hotbar slot holding an item, `hud.needs_panel`, `objectives.box`, the knit menu's two buttons, the sale panel's Offer button, a shop tab or card, `play_ui`'s Gate button) |
| No one-teacher rule | `_update_tips` 5180, `_update_hints` 5229, `coach.gd`, scene `@toast` | `tutorial.busy()` is true while a guide card is up. Tips and keycap hints return early when it is. The Objectives box drops the "Next:" row while a lesson on the same subject runs. Order of voices: story scene, then a modal reveal, then the guide card, then hints, then tips. Toasts are only for feedback on what she just did |
| One lesson slot, no parking | `tick()` (`tutorial.gd:384` on) | A lesson whose current step cannot be done now (not enough coins or wood, wrong hour) parks, and the next whose `when` holds takes the slot. This alone fixes section 6 item 4 |
| Conditions are a hard-coded `match` | `step_done()` 232-305 | Keep it for the odd ones; add data conditions for the common ones: `{"flag": x}`, `{"count": [item, n]}`, `{"stat_up": name}` (an `EmpireGoals.stat` above its baseline), `{"ui": name}` (a named panel is open) |
| A lesson cannot survive a scene | `tick()` returns while `story.is_playing()` (line 390) and that is fine, but a lesson's `until` must be allowed to be its own last step | Planting needs this: `act1_planted` plays between "plant" and "water" |

Scene toasts: add one scene op, `@tip`, that shows today's toast only when `Tutorial.on` is false, and change the instruction toasts in `act1.scene` (T12, T14, T16, T17, T19, T21, T22) from `@toast` to `@tip`. The lines stay in the file; the autotest (Tutorial off) sees exactly what it sees now.

## 10. The lessons for the first two hours, in order

"Done when" names only state I have seen in code; where it does not exist yet I say "needs ...". `base` is the lesson's snapshot (`tutorial.gd` `snapshot()`).

### During Act 1 (the story's goal line stays in the banner)

**A1. Finding your feet. Guide: Wren.** From `act1_toured` until `act1_note`. Replaces T1, T3, T4.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Click the ground to walk there. Hold the button down to keep walking." | walk 8 m | `main._hint_walked > 8.0` (T1's own test) | the gold light |
| 2 | "Hold Shift to hurry." | run | `player.running and not player.path.is_empty()` (T4's test) | keycap |
| 3 | "Q and E turn the camera. The mouse wheel zooms." | turn or zoom | `absf(cam_dist - _hint_cam) > 2.0` (T3's test); for turning, needs a baseline of `cam_yaw_goal` | keycaps |
| 4 | "Follow the gold light west to Gran's house. Her door is open." | arrive | flag `act1_note` | route |

**A2. Saying hello. Guide: whoever wears the star (their own portrait).** A one-step card when `_new_talker_near(9.0)` is true and no `met_` flag is set. Replaces T2.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "A gold star means someone has something to say. Click them." | click them | any `met_<id>` flag (T2's test, `main.gd` `_hints()`) | badge over that villager |

**A3. Your first sweater. Guide: Rosa** (or Gran's note with no face: Alex to choose). From `act1_note` until `act1_knit`. Replaces T12, and for new players the Knitting lesson's `menu`, `knit` and `reveal` cards.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Click Gran's rocking chair and choose Knit." | open the menu | `main.knit_menu.visible` (`tutorial.gd` `_knit_menu_open()`) | the chair (`objectives._chair()`) |
| 2 | "Your three lamb wool are on the needles. Autopilot is quick. The knitting game can earn more stars." | press either button | `main.knit.active` or `Game.knit_xp > base.knit` | `ui:knit_auto`, `ui:knit_play` |
| 3 | (on the game's own panel, not a card) "Press D, F, G or H as each stitch reaches the line." | play | `Game.knit_xp > base.knit` | the hit line |
| 4 | "Your first sweater. Wear it or store it. Either way it hangs in Gran's wardrobe." | choose | `Game.knit_xp > base.knit and not main.reveal.visible` (today's step "reveal") | the reveal's two buttons |

**A4. Naming a price. Guide: Wren.** From `act1_wren_asked` until `act1_sold`. Adds to T31; replaces nothing.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Click Wren and choose Name your price." (only if the panel is shut) | open it | `main.sale.visible` | Wren |
| 2 | "Wren named her range. Set a price inside it with the plus and minus buttons." | change the price | `main.sale.price` differs from the price the panel opened at (needs that opening price kept) | the four price buttons |
| 3 | "The bar shows how likely she is to say yes. Press Offer." | sell | flag `act1_sold` | the meter, `ui:sale_offer` |

**A5. Shopping. Guide: Steve.** From `act1_sold` until `act1_seeds`. Replaces T7.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Click Steve at Builder's Delight and choose Buy from Steve." | open his shop | `main.shop_menu.visible` | Steve (route) |
| 2 | "Open the Seeds tab and buy turnip seeds." | buy | `Game.count("turnip_seeds") > 0` | `ui:shop_tab:Seeds`, then the card |
| 3 | "New things go in your bag. Press I to look." | open the bag | `hud.bag_panel.visible` (T7's test) | keycap |

**A6. Planting. Guide: Steve.** From `act1_seeds` until a planted bed is watered (its own last step). Replaces T14, T15 and the Crops lesson's `plant` and `water` cards.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Click one of Gran's beds by the house and choose Plant turnips." | plant | `EmpireGoals.stat("planted") > base.planted` (today's step "plant") | nearest empty bed (`_nearest_plot`) |
| 2 | "Now click the same bed and choose Water. A dry bed does not grow." | water | a plot with `crop != "" and watered` (today's step "water") | the bed with the drop |
| end | "Turnips take a day. Water again when a drop floats over the bed." | - | - | - |

**A7. A bite to eat. Guide: Giorgio.** When `Game.count("pastry") > 0` and no other card is waiting on her. Replaces T10; the goal line "bakery" in `data/goals.json` and the tooltip at `hud.gd:772` should use the same words.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "The six bars, bottom left, show how Nora feels. Point at one to see its name." | hover a bar | needs a counter (the need bars' `mouse_entered`) | `ui:needs` |
| 2 | "Right-click the pastry in your hotbar, or press its number, to eat it." | eat | `Game.count("pastry")` below its baseline (needs the baseline) | the hotbar slot holding it |

**A8. Timber and a pen. Guide: Rowan.** From `act1_strays` until `pen_done`. Replaces T16, T17, the toast half of T18 (the bar stays) and T25j during Act 1. The banner lines at `act1.scene:407` and `:417` shrink to "Rowan 1/4. Get wood for a pen" and "Rowan 1/4. Build a pen near the strays".

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Buy wood from Steve, under Building. Ten wood makes the smallest pen." | buy or fell | `Game.count("wood") >= 9` or flag `act1_wood` | Steve (route) |
| 2 | "Press B to open Build, then F for Fences." | start the builder | `main.homestead.building` | the Build button, then Fences |
| 3 | "Click the grass to lay fence panels round a patch. One wood each." | lay three | `homestead.fences.size() >= base + 3` (needs the baseline) | - |
| 4 | "Press T, or the Gate button, then click a gap to hang the gate." | hang a gate | a "gate" value in `homestead.fences` | `ui:gate_btn` (`play_ui.gd:36`) |
| 5 | "Close the fence all the way round. Right-click takes a panel back up." | close it | `homestead.has_pen()` (flag `pen_done`) | - |

**A9. Working the dog. Guide: Rowan.** From `pen_done` until `act1_flock`. Replaces T5 and T19. The bark toast (T20) is not shown while this lesson runs.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Press Tab to play your dog. Tab again brings Nora back." | become the dog | `main.dog.controlled` | `ui:dog_btn` |
| 2 | "Sheep move away from him. Walk round behind a stray and push it to the gate." | pen one | `homestead.strays.size()` below its baseline | the gate |
| 3 | "One in. Now the other." | pen the last | flag `act1_flock` | - |

**A10. Shearing. Guide: Rowan.** From `act1_flock_in` until `act1_knit3`. Replaces T21 and "choose Shear" in the banner (`act1.scene:443`).

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "A woolly sheep shows the shears. Click it once to shear it." | shear | flag `seen_act1_sheared` (`story_player.gd` sets `seen_<scene>`) | nearest woolly sheep (`objectives._woolly()`) |
| 2 | "Each sheep gives two lamb wool. Its coat grows back overnight. Now knit." | knit | flag `act1_knit3` | the chair |

**A11. Selling in town. Guide: Rosa.** From `act1_knit3` until `act1_fence_done`. Replaces T22 and the first half of T25d.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Click anyone in town and choose Offer them a sweater." | open the sale | `main.sale.visible` | a buyer or Rosa (`objectives._buyer_or_rosa()`) |
| 2 | "Set your price and press Offer. If they say no, come down a little." | sell | flag `act1_fence_done` | `ui:sale_offer` |
| end | "A red pin over someone means they want a sweater today and pay more." | - | - | - |

**A12. Bedtime. Guide: Rowan.** The first time `Game.hour >= 20.0` in free play, in any act. Replaces T25h. Covers saving.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "It is getting dark. Click your bed and choose Sleep until morning." | sleep | `Game.day` above its baseline (needs the baseline) | the bed (`objectives._bed()`) |
| end | "Sleeping saves your game. It also saves by itself every minute." | - | - | - |

Also needed for saving: a small "Saved" mark by the date chip whenever `_save_game()` runs (open since 2026-11-30, U17).

### After Act 1 (the lesson is the first main objective, as today; lessons park)

**B1. Finding your way. Guide: Wren.** First thing on the first free morning. Replaces T6. Teaches O and M, which nothing teaches today.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "This box lists what to do next. Click it, or press O." | open it | `objectives.is_open()` | `ui:objectives_box` |
| 2 | "Click an objective to draw a blue line to it." | track one | `objectives.tracked_id() != ""` | the first row |
| 3 | "Press M for the whole map. Click anywhere on it to walk there." | open the map | `main.world_map.active` | keycap |

**B2. Catching a wild animal. Guide: Rowan.** When `wildlife.pen_room() > 0`. Replaces T20 and T25g; the Next lines "catch" and "lead" (`coach.gd:74,77`) shrink to their first sentence. The goal lines stay as rewards.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Play your dog with Tab and follow the blue line to a wild animal." | reach one | `dog.controlled` and a wild animal in bark range (needs a helper over `wildlife.animals`) | route to `objectives._wild()` |
| 2 | "Right-click to bark. Each bark fills its Fright bar. Stay close: it will run." | bark | a wild animal with `fright > 0` (same helper) | its meter |
| 3 | "Bar full: it follows you. One dog can lead two animals at a time." | catch it | `not wildlife.following().is_empty()` or `EmpireGoals.stat("caught") > base` | - |
| 4 | "Lead it home through your pen's gate. Or press H and he runs home." | pen it | `wildlife.penned().size()` above its baseline | route to the pen |
| end | "You can catch three animals a day for now. Bigger pens hold more." | - | - | - |

**B3. Fibre. Guide: Rosa.** When a penned wild animal's coat is ready (`objectives._furry_penned()`). Replaces the Knitting lesson's `yarn`, `menu` and `knit` cards.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Its coat is ready. Click it in the pen to comb its fibre." | comb | `EmpireGoals.stat("combed") > base` | the animal |
| 2 | "At the rocking chair, put the fibre and lamb wool on the needles." | fill slots | the knit menu open with a fibre in `knit_menu.units()` | the yarn cards |
| 3 | "The rarest yarn sets the sweater's rarity. Stars are how well it is knitted." | knit | `EmpireGoals.stat("fibre_knits") > base` | the rarity bars |

**B4. The wardrobe. Guide: Rosa.** When she owns a sweater and wears none (`Game.count("sweater") > 0 and Game.worn_design == ""`). Replaces T13.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Click Gran's wardrobe and choose Choose a sweater." | open it | `main.wview.active` | the wardrobe |
| 2 | "Left and Right browse. Enter puts one on. A better sweater keeps her warmer." | wear one | `Game.worn_design != ""` | - |

**B5. The market stall. Guide: Rosa.** Two sweaters in her bag, between 12:00 and 18:00 (`data/economy.json` "stall" `hours`). Replaces the second half of T25d and the stall sentence of the Next line (`coach.gd:41`).

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "After noon the market stall is yours to rent. Click it and rent it." | rent | `main.stall.active` | the stall (route) |
| 2 | "Buyers come to you. E takes an offer, R asks for more, Q says no." | sell one | the goal list's `stall_sales` count above its baseline | - |

**B6. Furnishing. Guide: Steve.** When she has 150c. Replaces T25j.

| # | Step text | She must | Done when | Highlight |
|---|---|---|---|---|
| 1 | "Press B for Build and Buy. Pick a tab, then a piece." | pick a piece | `main.mode == Mode.BUILD and main.ghost != null` | the tabs |
| 2 | "Click to set it down. R and T turn it. Right-click cancels." | place it | `main.furniture.size()` above its baseline | - |

**Kept from today, cut to 20-word steps and made to park:** Harvest (one step, when a crop is ripe), Bonfires (two steps, the first dusk away from home: tip T25e's own trigger), Building walls (seven steps; start it when she has about 350c or picks up the Walls tool herself, never as the second thing after Act 1). The Crops lesson shrinks to nothing: A6 covers it, and the ripening days belong on Steve's seed cards [opinion]. Helpers, A tidy town and The bell are outside the first two hours; they need the same cut (their closing cards are 119, 70 and 77 words).

**What stays as it is:** the story scenes; the goal banner and its gold light; Wren's spoken range; the builder's bar; the dog's banner of keys; the gold star; the Empire goals and their rewards; the key guide (make it readable: 14 px at 85% white, `hud.gd:945-946`).

**What goes for new players:** keycap hints T1-T7 (their tests move into A1, A2, A5, B1); tips T25a-j (each has a lesson now, or is feedback she no longer needs); the seven instruction toasts in `act1.scene`; the long Next lines.

That is 48 step lines and 4 closing lines for Alex to approve (counted by script; none is over 20 words, the longest is 18).

## 11. Veterans, returning players and old saves

- **An old save** (it has `act1_done`): on load, every Act 1 lesson (A1-A12) is marked done unseen. The after-Act-1 lessons use `skip_if` from state, as today: B2 skips at `stat("caught") >= 1`, B3 at `stat("fibre_knits") >= 1`, B5 at one stall sale, B6 when she owns any piece she bought, B1 when `Game.flags` has ever held `objective`.
- **A second New Game:** the New Game confirm gets one more choice, "Tutorials: on / off (I've played before)". Off sets the `off` flag before the bus arrives. The story is unchanged either way; only the guide cards go.
- **Any time:** Skip on the card, the Settings switch, replay from the Objectives panel.
- **A player who is ahead of the card:** nothing to do. Steps complete from state, so anything she has already done ticks past without a card (today's engine already works this way, in `tick()`, `tutorial.gd:384` on).

## 12. The autotest

- Act 1's checks read `hud.goal_label.text` 33 times and `hud.hint_text()` twice between `main.gd:5720` and `:6217`, and never the toast's text. [read]
- Nothing they read changes: `Tutorial.on` is already off in the autotest (`tutorial.gd:24`), the guided branch of `build_list()` still shows the story's goal, `@tip` falls back to the old toast, and `_hints()` is only suppressed while a guide card is up (never, with the tutorial off).
- One thing does change them: if the banner lines at `act1.scene:407`, `:417`, `:443` are shortened, any check that matches their words must be updated in the same commit. Grep for "Rowan 1/4" in `main.gd` before editing.
- New check, `scripts/checks/onboard_check.gd` (`--only=onboard`, picked up without a line in `main.gd`): play Act 1 with the tutorial on and assert, at every step: exactly one of {guide card, tip, keycap hint} is visible; the card's rect does not intersect the ringed Control or any open panel; the step completes by the real action; a save and load in mid-step brings the same card back; a lesson ends when its `until` flag is set; Skip leaves the story's goal intact. Screenshot each card. About three minutes on top of `--only=act1`'s five.

## 13. Build plan

| Stage | What | Size |
|---|---|---|
| 0 | The fixes in section 1 (R1-R6), `knit_done` kept, the "Saved" mark, the key guide's size. No design needed | S each |
| 1 | Engine: the guide card, the HUD ring and its registry, story windows (`from` / `until`), parking, data conditions, `busy()` and the one-teacher rule, Skip, "?", the Settings switch, `@tip` | M |
| 2 | Act 1 lessons A1-A12 in `data/tutorial.json`; the few helpers and baselines marked "needs"; the knitting game's one line; `onboard_check.gd` | M |
| 3 | After-Act-1 lessons B1-B6; cut Harvest, Bonfires and Building to short steps; retire tips and hints for new saves; shorten the Next lines | M |
| 4 | The later lessons (Helpers, A tidy town, The bell, the town cards) in the same form | S to M |
| 5 | Let the dog trigger area scenes (section 6 item 3); move the three fixed goal lights onto their buildings | S |

**Needs Alex**
- Approve or edit the 52 lines in section 10. They are the whole tutorial; nothing else new is shown to players.
- Choose the first-knit guide: Rosa's face before she has been met, or Gran's note with no face.
- Say whether New Game should ask about tutorials.
- Art: none. All ten guides have portraits; the ring and arrow are drawn in code.
- **Watch one person who has never seen the game play the first hour, without helping.** It has been the first item on two reviews and is still undone. It will reorder this list.

## 14. Earlier reviews: what is still open in this slice

| First raised | Item | State today |
|---|---|---|
| 2026-11-30 section 6 item 1; STEAM_READINESS step 19 | A watched first hour | Not done |
| 2026-11-25 section 3; 11-26 item 4; 11-30 U16 | Hints arrive too early | Half fixed: first person and photo camera now wait for Act 1's end; the dog (T5) and minimap (T6) hints still show in the first two minutes |
| 2026-11-25 section 3 | Areas only notice Nora | Open (`main.gd:13896`) |
| 2026-11-25 section 2 item 8 | The pen builder's keys cannot be rebound and its text names keys directly | Open (`homestead.gd:751,760` read `KEY_F`, `KEY_T` raw). R2 is what that costs: the text drifted from the key |
| 2026-11-25 section 3 | "Twelve goals in a row", no breather between the market and the porch | Open; the main path now sets sixteen goal lines in a row (the rows of section 2) |
| 2026-11-30 U6 | Instructions as sentences in a banner | Open: banners of 27 and 31 words (`act1.scene:407, 417`) |
| 2026-11-30 U7 | Gran's note, 180 words on one card | Open, and longer: 214 words |
| 2026-11-30 U17 | No sign that the game saved | Open |
| 2026-11-30 U2 | Small text | The key guide is 11 px at 55% white |
| 2026-11-25 section 2 item 7 | Text that is wrong now | The five listed then are fixed. New ones: "(G)" three times, "in a few hours", "choose Shear" |
| - | `docs/FIRST_30_MINUTES.md` (2026-11-14) | Describes a game that no longer exists: 4-minute days, 100c in Gran's tin, crops sold to Rosa. Mark it out of date or delete it (S) |

Fixed since those reviews, and holding: the order-proof story (`KEPT_EVENTS`), the first sale to someone other than Wren, Wren's floor price, shearing before penning, Giorgio's real pastry.
