# UI review (reviewer `ui`), 2026-12-09

Status: FINAL. 75 picture rows: 17 from the first reviewer (kept), 58 new rows covering 68 pictures I viewed (66 new to the log). Picture-log findings are all [read] (seen in the picture). Every picture is 1280x800, which is also the Steam Deck's screen, so what you see in them is what a Deck player sees.

Overlap: the knit-menu overflow and toast-timing *cause* analysis are in onboarding.md (R1, verdict 1); tutorial design is there too. Rendering is graphics.md. Cited, not repeated.

## Picture log (name, folder, one-line finding)

| # | Picture | Folder | Finding |
|---|---|---|---|
| 1 | 46_hud.png | ke_lead | HUD at rest with modules OFF: 6 elements. Key guide bottom right is 11 px code = 8.8 px on screen, white at 55% alpha, no backing: unreadable over grass. Tool toast is 2 lines top centre. |
| 2 | 99_journey_act1_day3.png | ke_pacing | All modules on, Act 1 after the guided part: 12 persistent elements. Top-centre banner repeats the Objectives box's first line word for word. Reputation chip says only "Sleepy" (no noun). Hint "N Ring the bell" sits on the needs. |
| 3 | 99_journey_act2_clues.png | ke_pacing | "+600" coin pop is drawn on top of the reputation chip ("Sleepy" unreadable). Banner and toast stack as two bars. Objectives line wraps with "0/3" orphaned on its own line. |
| 4 | 99_journey_act3_spine.png | ke_pacing | Act 3, 10,315c: first objective and banner are still "Next: Knit a sweater: click the rocking chair. (Wild fibre knits a rarer one.)". Toast "Rowan will remember that." |
| 5 | 99_journey_act4_fleece.png | ke_pacing | "Knit the God Sweater" appears three times (banner, objective line 1, objective line 3) with "Next: Knit a sweater" between. Toast "Journal: The Everlamb". |
| 6 | 99_journey_card.png | ke_pacing | The ending card ("Cast off.") is a 430 px felt panel in body text; HUD stays on behind it, dimmed; "+3000" pop over the reputation chip again; "0c earned". After 40 hours this is the game's last screen. |
| 7 | 46_coin_pop.png | ke_shots | "+25" with a coin rises left of the coin chip, exactly where the reputation chip now sits (see 3, 6). |
| 8 | 46_hotkeys.png | ke_shots | Key guide with a horse: 9 lines, still 8.8 px on screen, no backing. |
| 9 | 46_banner_build.png | ke_shots | Build & Buy open: the tool toast covers the panel's top-left corner (title reads "uild & Buy"); the coach banner moves left, runs two lines and is cut with "…". Three text blocks fight for the top of the screen. |
| 10 | 47_tools_hotbar.png | ke_shots | Nine hotbar slots: axe, hoe, shears read as similar brown sticks at 38 px on screen (U9 of 30 Nov, still open). |
| 11 | 46_bag.png | ke_shots | Bag: 27 bare squares, no names, sort or tabs (U8 of 30 Nov; hover text was added 5 Dec). Footer hint is 11 px code = 8.8 px on screen and hard-codes "I or Esc closes" (hud.gd:993) even when the bag is rebound. |
| 12 | 46_keys.png | ke_shots | Key bindings page: felt panel, gold section heads, in style. Shows bag on K while the bag's own footer still says I. |
| 13 | 50_minimap.png | ke_shots | Minimap 160 px on screen with + / - buttons; fine. Pen label "4/5" in the world. |
| 14 | 83_objectives_box.png | ke_pacing | Box + banner + a two-line "Goal done: Plant a seed in one of Gran's beds (click a dug bed with a seed packet in your bag) (+15c)" toast + "+15" coin pop at once: four pieces of text for one event. |
| 15 | 83_objectives_route.png | ke_pacing | Blue chevron route on the ground and on the minimap reads clearly. Good. |
| 16 | 83_objectives_side.png | ke_pacing | Full list: first main objective is a 5-line, 58-word paragraph; others one line. Close is an X button (also O, Esc). Tracked row is blue. A faded "Goal done" toast shows through behind the banner. |
| 17 | 83_objectives_panel.png | ke_pacing | Act 1 guided part: one objective, clean. Footer help in 11 px code (8.8 px on screen). |
| 18 | 97_knit_menu.png | ke_lead (Dec 8) | Knit menu at first open: clean. Six tier bars in tier colours, "Autopilot ★★★ · Knitting game ★★ to ★★★★★ (level 2 of 6)". Best-designed panel in the game. Its own `_label()` copy (knit_craft.gd:298), 26 px gold title. |
| 19 | 97_knit_menu_two / _full / _scarf / _act1.png | ke_lead (Dec 8) | BUG: on every reopen after the first, the panel is wider than the window: title, yarn row and close button off-screen, tier bars stretched to ~290 px each. _act1 is Act 1's first knit. reset_size() is called (knit_craft.gd:363) so some child's minimum width is huge; cause not found by reading. Reproduce on the Dec 10 build. |
| 20 | 99_knithome_menu.png | ke_knithome (Dec 10) | New "what to knit" drop-down (Rug (rectangle)) replaces the Sweater/Scarf toggle. Six slots fit. Note line "For the house: you choose where it goes, and it can't be sold" right-aligned at 11 px. Fine. |
| 21 | 95_knit_ask.png | ke_lead | Knit question: a different design language (full-height dark left pane, 40 px title, red-bordered option, "↑ ↓ choose · Enter · Esc to go back"). Good-looking. Not shown when knitting from the knit menu (main.gd:3841 sets `ask` false), so it is a leftover screen for the old route only. |
| 22 | 61_sale_haggle.png | ke_lead | Haggle panel: clear (meter, "A stretch · 30% likely", Rosa's price as anchor). Sweater cards' text is ~9 px on screen. Toast "Shipped! +42c" above, unrelated. |
| 23 | 61_sale_fibre.png | ke_lead | "★ Pocket Fox Rare ★★★ · fox fluff": two different stars in one card (★ = what they want, ★★★ = quality). Confusing. |
| 24 | 61_sale_wren_ring.png | ke_lead | Ring: 3 rows, greyed "Sell a sweater…" with "Bought a sweater from you today" in ~8 px grey on dark. Villager tag "Mayor Wren" sits on the ring's left row. |
| 25 | 85_stall_offer.png | ke_lead | Stall: one compact strip, keys on the buttons ([E] [R] [Q]), "(1 of 4)" with arrows. Best keyboard UI in the game. Text 11-13 px on screen. |
| 26 | 97_shop_steve.png | ke_lead | Shop: 5 cards in a 330x420 panel, half empty. Item names and prices ~9 px on screen. Hoe icon looks like an axe. Footer 8 px. |
| 27 | 97_shop_broke.png | ke_lead | Greyed cards say "Need 25c more": good. Toast "+10 wood (40 of 1000000 in your bag)" (autotest cap; in game 20). Steve's talk box overlaps the shop panel's left edge. |
| 28 | 71_buildplus_catalog.png | ke_bp | Build & Buy: 6 tool rows, a 3-line paragraph, 10 tabs in two rows, then only 6 cards visible (two rows of 3) in the bottom third. Help text 8-9 px on screen. "Tree Fir" / "Maple tree (autumn)" / "Tree Maple Red": three naming styles in one row. |
| 29 | 71_buildplus_refused.png | ke_bp | Refusal: red ghost + toast "Maple Grove's streets aren't yours to change." Good. The placement bar (Turn left (R) … Cancel (Esc)) runs into the panel; its own hint "Size… costs 5c a step" is drawn over grass with no backing, unreadable. |
| 30 | 62_build_room.png | ke_bd | Door ghost amber, toast says the first door is free. Clear. |
| 31 | 70_goals.png | ke_lead | Old Empire goal list (modules off): "Next" + 5 goals, each with how-to in brackets ("(click a dug bed with a seed packet in your bag)"); 9 lines of wrapped text top left. Goal toast + "+20" pop. |
| 32 | 70_ledger.png | ke_lead | Morning ledger card under the toast: small, clear, good. |
| 33 | 70_field_guide.png | ke_lead | Field Guide: silhouettes, "Seen Caught Shorn" pips at ~8 px. Charming. |
| 34 | 70_lookbook.png | ke_lead | Lookbook: "Knitted 4 of 150", 146 dark "???" squares; many unknit swatches still show their pattern, so "???" is half a secret. |
| 35 | 55_wardrobe.png | ke_shots | Wardrobe panel: tier names in tier colours with stars, "wearing" tag. Clean, but star colour changes per row (blue for Rare, purple for Ultra Rare) while elsewhere stars are gold. |
| 36 | 57_wardrobe_open.png | ke_shots | Wardrobe from her eyes: the best-looking screen in the game. Key hint line at 11 px. Key guide overprints the hangers. |
| 37 | 53_mail_letter.png | ke_lead | Letters: paper page inside the felt panel, good. A 70 px "Postwoman" name tag and a 120 px new-talk star from the 3D world show behind/over the panel. |
| 38 | 56_book_open.png | ke_base | Books: two-page spread, genre colours. Good. Activity bar "Reading [Stop]" sits on the need bars. |
| 39 | 63_store_screen.png | ke_base | Online store: a cream web-page style on purpose (diegetic). Reads well; footer keys 8 px. |
| 40 | 72_acts_card.png | ke_lead | Act card: a 415 px felt box on black, body text, no art, music or animation. "Animals 3 (3 sheep, 0 wild)", "Sweaters knitted 0". The biggest moment in the game is a stats box. |
| 41 | 99_rep_panel.png | ke_fix | Reputation panel: "trade x1.11", "Sweaters sold in town: 25.0 of 25", "A tidy town: 7.6 of 15": spreadsheet decimals and an unexplained multiplier. Panel butts the minimap; a toast runs under it. |
| 42 | 99_rep_hud.png | ke_fix | Level-up: one toast "The town's reputation rose: Pleasant!" plus Wren's talk box. Chip says "Pleasant" with a thin bar and no word "reputation". |
| 43 | 99_quests_wind.png | ke_lead | Winding minigame: own CanvasLayer, square corners, flat brown, no stitching: looks like another game. Works. |
| 44 | 99_quests_count.png | ke_lead | Counting sheep: flat green box, clip-art sheep, a third of the panel empty, "(or the buttons)" but no buttons visible. Placeholder feel. |
| 45 | 99_saga3_desk.png | ke_fix | Mayor's desk: felt, readable, three choices as buttons. Fine. Coin pop "+750" uses a different-looking coin. |
| 46 | 99_finale_porch.png | ke_finale | The game's final choice: an EMPTY dialogue box ("click or press Space"). Coin pop "+12095" runs into the "12345" chip. |
| 47 | 99_finale_knit.png | ke_finale | God Sweater knit: a quest toast is drawn across the song panel; "Perfect" labels overprint each other in the lanes. |
| 48 | 99_towns_panel.png | ke_lead | Towns: a flat square panel (towns.gd's own style) + the takings card + Gary's talk box + a toast + "+1743" pop running into "853473": five text blocks at once. |
| 49 | 99_tutorial_card_rarity.png | ke_lead | Lesson card (Rosa): 5 lines, tier names explained. The banner and the box's first line say the same thing; "Lesson done: Crops" toast between them. |
| 50 | 99_tutorial_build_open.png | ke_lead | Lesson: blue marker + route to the door though the step is "Press B". Same banner/box duplicate. |
| 51 | 99_journey_act2_start.png | ke_lead | Act 2 starts with a toast: "Act 2: Loose Threads. Talk to the town." Key guide unreadable over snow. "Next: Knit a sweater" is objective 2 in Act 2. |
| 52 | 46_bag_icons_0.png | ke_lead | Bag full: 27 slots of 28 px icons, counts ~8 px. The four found needles are near-identical crossed sticks. Tool toast is 2 lines. |
| 53 | 60_bark.png | ke_empire | Bark: a world word "Woof", three "Fright" bars over animals, the dog banner with all keys. Readable, functional. |
| 54 | 60_round_up.png | ke_empire | "You're the dog now…" toast (2 lines) and the dog banner say the same thing twice. |
| 55 | 24_act1_note.png | ke_base | Story box with portrait and name tab: the best text box in the game. Letterbox bars. |
| 56 | 26_act1_pen.png | ke_base | Banner (2 lines, 26 words) + toast (4 lines, 55 words) stacked at the top; giant world label "0/3" over the fence. |
| 57 | 27_act1_wren_sale.png | ke_base | Guided sale works. The 3D tag "Mayor Wren" shows through the 88%-opaque panel. Hint "I Look in your bag" bottom left. |
| 58 | 40_settings.png | ke_shots | Settings: 10 controls (+ God mode in the editor build). No UI scale, text speed, camera speed, pause-on-unfocus, FPS cap or colour aid. |
| 59 | 41_title.png | ke_shots | Title: script logo from a system font (hud.gd:2833-2843), four buttons, "Early build 0.1" at ~8 px. Handsome on this Mac; no font is shipped. |
| 60 | 02_menu.png / 02d_menu_sheep.png | ke_shots | Rings of 1-2 rows: puck, name tag, number keycaps, greyed "Shear / lamb wool regrowing" with a progress bar. Clean at this size. |
| 61 | 85_stall_row.png | ke_lead | One-row ring with a second line ("12c · buyers come to you and offer more"). Good. |
| 62 | 99_journey_act1_day3 / act4_after.png | ke_pacing | Rest HUD after Act 1: 11 blocks (Menu, Objectives box, banner, reputation chip, coins, minimap+2 buttons, control hint, 6 needs, hotbar 9+3 buttons, date chip, key guide). Act 4 after the ending, 24,115c: objectives still "Next: Knit a sweater", "Save up for a computer", "Buy Lars's horse". |
| 63 | 99_tutorial_reveal.png | ke_lead | Knit reveal: turning sweater, tier, stars, "Sells for about 86c", Wear it / Put it in storage. Lovely. Rosa's lesson card overlaps its bottom edge. |
| 64 | 95_knit_songs.png / 95_knit_skip.png | ke_lead | Song list with one song at level 1; skip bar "Knitting… A sweater on autopilot: ★". Large type, readable, consistent left-pane style. |
| 65 | 99_quests_curio.png | ke_lead | Curio fox glowing red, "N Ring the bell" hint. No UI moment for finding the rarest animal. |
| 66 | 99_finale_card.png | ke_finale | Ending: toast "A memory, written down: Twenty-five again" over an EMPTY dialogue box (second empty box in the finale captures; may be mid-typewriter, verify). |
| 67 | 73_partner_ask.png | ke_lead | Asking Rowan out: story box, letterbox. Fine. |
| 68 | 99_floors_selected_floor3.png | ke_fl | Level row says "Floor 3", toast says "closed in on Floor 6". "+29875" pop fades into the "294120" chip. |
| 69 | 95_town_naming.png | ke_fix | Naming panel: flat square box, plain-text buttons (town_growth.gd style), a stale "Build mode: …" toast above it. |
| 70 | 82_coach_dog_menu.png | ke_lead | "Your dog" → "Play as the dog / Tab". Clear. |
| 71 | 49_album.png | ke_shots | Album: 2 thumbnails in a 700 px empty felt panel. Fine. |
| 72 | 99_rep_grab.png | ke_fix | Grabber bought: toast + Wren's talk box; a red can on the cobbles is the litter, no highlight. |
| 73 | 99_saga3_election.png | ke_fix | Fully black (fade). The election result itself is a toast with the count (saga3.gd). |
| 75 | 24_act1_note_paper.png | ke_base | Gran's note: a cream page, ~190 words at 12 px on screen, one page (U7 still open). The instruction toast "Click the rocking chair and choose Knit…" is drawn BEHIND the note, so the next step is hidden while the note is open. |
| 74 | 63_store_picker.png | ke_base | Price picker on paper style, clear; toast behind it says "You need a computer to sell online." while it is open. |

Not found in any folder: 92_worldmap*, 98_reveal_*, 86_pattern_designer, 97_land_picker, 80_kits_*, 98_gate_ring (their checks did not run in these folders). Judged from code only.

---

## RED FLAGS

| # | Flag | Evidence | Size |
|---|---|---|---|
| RF1 | **The knit menu is wider than the screen whenever it autofills from lamb wool alone**, i.e. every knit in Act 1, the first included: title, yarn row and close button off-screen. Cause and fix in onboarding.md R1 (old slot buttons are only `queue_free()`d, then `reset_size()` runs the same frame). Still there: the same picture in the Dec 10 00:34 run (/tmp/ke_knithome/97_knit_menu_two.png), and `refresh()` at HEAD still frees without `remove_child()` (knit_craft.gd:472, 490). [read] | rows 18-19 | S |
| RF2 | **Instructions live in toasts that vanish and overwrite each other.** Every toast holds 2.6 s + 0.6 s fade whatever its length (hud.gd:1876). Scene toasts run to 226 chars (median 65, `@toast` in data/scenes); the pen-building how-to is one of them. Only 13 calls use the queue (`announce()`, hud.gd:1837); the other 326 `show_toast()` calls replace whatever is showing at once. | [read] hud.gd:1837-1877; [arithmetic] 226 chars ≈ 14 s to read | S |
| RF3 | **Text is too small at 1280x800 / Steam Deck, and there is no UI scale.** Base canvas 1600x900, `canvas_items` + `expand` (project.godot:24-27) → scale 0.8 at 1280x800. Of 182 explicit `_label()` sizes, 132 (73%) are 17 or less = under 14 px on screen; 80 (44%) are 14 or less = under 11.2 px. The key guide is 11 → 8.8 px, white at 55% with no backing (hud.gd:945). Open since U2 (30 Nov) and Steam readiness item 8 (5 Dec). | [arithmetic] size histogram; rows 1, 8, 26 | M |
| RF4 | **No controller and no keyboard focus in menus.** 0 references to joypad input in scripts/; 38 buttons set `FOCUS_NONE`. Steam Deck verification needs a pad. Open since Steam readiness item 7. | [read] grep | L |
| RF5 | **The biggest moments get the smallest screens, and the end game's objectives are stale.** The act card is a 415 px stats box on black (row 40); the ending card is the same box, 430 px, "0 sweaters knitted. 6 days on the farm." (/tmp/ke_pacing/99_finale_card.png). After the ending a 100-year-old with 24,115c is told "Next: Knit a sweater", "Save up for a computer", "Buy Lars's horse" (row 62). (The empty dialogue boxes in /tmp/ke_finale, rows 46 and 66, were a check bug that took the picture a frame late: docs/agent_notes/journey.md item 7. Not a game bug.) [read] | screenshots | S (objectives), M + needs Alex (cards) |
| RF7 | **Every knitting song is the same placeholder track.** All four songs in data/songs/ point at `res://assets/audio/songs/placeholder.ogg` at 99.4 BPM, so the God Sweater, the finale's set piece, plays the placeholder too (row 47 reads "Fair Isle 99 BPM"). U5, open since 30 Nov. [read] | data/songs/*.json | needs Alex (music) |
| RF6 | **The logo font is whatever the computer has** (`SystemFont` over Snell Roundhand, Segoe Script…, hud.gd:2833-2843); no .ttf/.otf ships at all. Windows/Linux players get a different or fallback logo. Open since U13 and Steam readiness item 8. | [read] find *.ttf → none | S + needs Alex (pick a licensed font) |

---

Tags in the sections below: counts and sizes are [arithmetic] from code; anything seen in a picture is [read]; judgements are [opinion].

## 1. The HUD at rest

| Act | Persistent blocks | Notes |
|---|---|---|
| Act 1 guided | 10: Menu, Objectives box (1 line, row 17), banner, coin chip, minimap (+2 zoom buttons), control hint, 6 need bars, hotbar (9 slots + Bag/Build/Dog), date chip, key guide | Calm enough (row 55: letterboxed story is the best-looking state) |
| Act 1 free → Act 4 | 11: the above + Objectives box (3 lines) + reputation chip; + Horse button once owned | Cockpit. Text in all four corners and top centre; the top centre carries two or three stacked bars (banner, toast, ledger card) most of the time (rows 3, 14, 48) |

[read] Calm or cockpit: cockpit after Act 1. The banner repeats the Objectives box's first line word for word in every journey capture (rows 2, 49, 50, 62), so one block is pure duplication. The coach's "Next: Knit a sweater" survives into Act 4 (row 62).

**Collisions seen at 1280x800:** coin pop over the reputation chip (rows 3, 6; row 3's picture is from 03:35 on Dec 8, 40 min after `coin_pop_shift` was added in ec74be2, reputation.gd:244, so the fix did not take; verify); a 5-digit pop runs into the coin chip itself (rows 46, 48, 68); the next-step toast hidden behind Gran's note (row 75); toast over Build & Buy's title (row 9); control hint on the need bars (row 2); placement bar into the build panel and its hint over bare grass (row 29); talk box under the shop panel (row 27); lesson card over the knit reveal (row 63); quest toast over the knitting game (row 47); five text blocks in the towns morning (row 48); 3D name tags showing through 88-94% opaque panels (rows 37, 57).

**1920x1080:** scale 1.2 (min(1920/1600, 1080/900)); 15-source text becomes 18 px, 11 becomes 13.2; corners anchor, so it just gets roomier. Fine. **Steam Deck 1280x800:** identical to every picture here (scale 0.8): body text 12 px, small text 9-10 px. Too small for a 7-inch screen [opinion]. **UI scale setting: none** (grep for `content_scale_factor`, `ui_scale`: 0 hits outside checks).

## 2. Consistency

**Panel inventory (styles):**
- *Felt* (dark brown, stitched dashed border, radius 12; `hud._sb()` via the root theme, hud.gd:511-528): Settings, Bag, Build & Buy, Objectives, Field Guide, Lookbook, Wardrobe, Letters, Books, Album, Knit menu, Knit reveal, Item reveal, Haggle, Shop menu, Mayor's desk, Reputation panel, talk box, story box, ring pills. This is the game's look and it is good.
- *Paper* (cream page): letter body, book pages, online store and its price picker. Diegetic, fine.
- *Different game*: quests minigames (own CanvasLayer quests.gd:61, square corners, flat, no stitching; rows 43-44), towns panel (towns.gd:393, square flat; row 48), town naming (town_growth.gd flat panel, plain-text buttons; row 69), the act card (plain box on black; row 40), the knit question/song/skip screen (full-height dark left pane, 40 px titles; rows 21, 64: different but deliberate and handsome). market_stall.gd:630 and online_store.gd:615 also make their own CanvasLayers, so they never inherit the theme. 12 scripts build their own `StyleBoxFlat` (barista, book_panel, hud, letters_panel, market_stall, online_store, pattern_designer, play_ui, quests, reputation, town_growth, towns).
- *Titles*: 13, 14, 15, 18, 20, 22, 24, 26, 30 px across panels (Bag and Build & Buy 20, most 24, Knit 26) [read grep of `_label(..., GOLD)`].
- *Close*: "Close" ×11, "Close (Esc)" ×4, "✕" ×1 (knit menu), "X" ×2, "Close (G)" ×1 (play_ui.gd:60: stale, G is the horse now), "click anywhere to close" (talk box), and Esc-only. Two copies of `_label()` (hud.gd:547, knit_craft.gd:298).
- *Stars*: gold everywhere, except the wardrobe panel colours them by tier (row 35); the fibre-want marker in the haggle cards is also a ★ (row 23).

**Proposed design system (put the tokens in hud.gd, one place):**
- Text: `FS_SMALL` 15, `FS_BODY` 18, `FS_TITLE` 26 (design units at 1600x900; 12/14.4/20.8 px on a Deck, 18/21.6/31 at 1080p). Nothing below 15. Big numbers (prices, scores) may use 30.
- Panels: `FELT` (the theme's PanelContainer) for every game panel; `PAPER` for things read in the world (letters, books, store, Gran's note). Nothing else.
- Button: the theme's felt button only. Close = "✕" top right on panels with a title, Esc always; drop text "Close" buttons at the bottom except on modal cards (act card, reveal).
- Tier tokens: `Tiers.color(tier)` (already in scripts/tiers.gd from data/wildlife.json) is the only source; stars always `GOLD`; tier colour only on the tier word or a thin edge.
- Adoption touches: hud.gd (`_make_theme`, `_label`, the new consts), the 12 StyleBoxFlat scripts, the three CanvasLayer panels (set `theme = hud.theme` on their root), knit_craft.gd's own `_label`, acts.gd/finale.gd cards. Size M.

## 3. Input

**Bindable (Keys.ACTIONS, keybinds.gd:21-53, 32 actions):** WASD walk, Shift run, I bag, O objectives, M map, Q/E turn camera, Space camera follow, C walls, B build, R turn piece, X sell piece, Tab dog, H dog home, G ride, J whistle, N bell, V first person, E use (fps), P cinematic, F photo, E/Q fly, Alt slow, H hide hint, D F G H knitting lanes.
**Hard-coded, not in the bindings page:** T (turn piece the other way, and the pen builder's gate), + / - (resize a piece), F (fences), Delete/Backspace (sell), Ctrl/Cmd+Z (undo), [ ] (land size), 1-9 (hotbar and ring rows), L (list from the wardrobe view), Enter/Esc/arrows (fixed) [read main.gd:2422-2475, homestead.gd, wardrobe_view.gd].
**Same key, several meanings:** E = turn camera / use / fly up / "Take [E]" at the stall; Q = turn camera / fly down / "No thanks [Q]"; H = dog home / hide hint / lane 4; X = sell piece / take off sweater / take down listing; Space = camera lock / next line / stall take. Modal, so safe, but a player learns E as "turn camera" first [opinion].
**Undiscoverable:** Space camera lock, C walls, J whistle, H home (only on the dog banner), + / - resize, T turn, right-click bark (taught by toast), and the full map has **no button at all** (only M; the minimap click walks her there; the Esc menu has no Map entry, hud.gd `_build_game_menu`). Mouse-only players cannot open the map or the Towns panel without the keyboard or the ground ring.
**Esc:** every modal panel I checked closes on Esc (knit menu, reveal, item reveal, towns, reputation, desk, quests, stall, store, map, and the chain in main.gd:2476-2512). The new knit_home "Your knits" list has no Esc of its own, but it is a passive side list shown only in Build & Buy (knit_home.gd:802-838), which Esc closes. [read] Key thieves: the store's price picker and the world map take every key while open (main.gd:2362, 2372): fine.
**Ring length:** number keys pick rows 1-9 only (main.gd:2411). By the row sources in `main._villager_actions` + `extra_rows`, Lars in Act 2-3 can show Talk, Buy from Lars…, barn rent, ask out, request, crate food, offer a sweater, buy back, Give a gift…, counting sheep, the lamb quiz, a hunt row and Act 2's radio row: 10-13 rows [arithmetic, not seen in a picture]. Rosa similar. Rows past 9 have no key.
**Greyed rows** carry their reason as a second line (pie_menu `_fold`), good, but that line is ~8 px grey on dark (row 24).
**Controller:** none (RF4).

## 4. Feedback and juice

| Action | What the player gets | Verdict |
|---|---|---|
| Bark | "Woof" world word, bark sound, Fright bars fill | OK |
| Catch | bar turns green "Following!", 25-word toast with two counters (wildlife.gd:534) | Toast too long; wants a one-second sting |
| Pen | toast (wildlife.gd:651, ~25 words) | Just a toast |
| Shear | clipper sound, coat meter | OK |
| Knit done | reveal: turning sweater, tier chime, glow and sparkles from Rare/Ultra Rare (row 63) | **The game's best moment. Copy it.** |
| Sale | toast + coin pop + cha-ching | OK |
| Coins | "+N" pop beside the chip | Collides (above) |
| Reputation level | toast "rose: Pleasant!" + chime + chip flourish + Wren's line (row 42) | A toast for a town-wide milestone |
| Goal complete | toast "Goal done: …" + pop + coins sound at -6 dB (empire_goals.gd:485-487) | Four text blocks, no tick in the list itself (row 14) |
| Act card | stats box on black (row 40) | **Biggest moment, smallest ceremony** |
| Five-star catch | gold glow on the animal | Nothing on screen says "five stars!" |
| Chest | item reveal panel with chime | Good |
| Land bought | toast "It's yours: N m² of cleared ground." (land.gd:149) | Just a toast |
| Room built | toast "The room's closed in…" | Just a toast |
| Town rank | announce toast + journal chime (towns.gd:143-148) | Just a toast |
| Curio found (hunt payoff) | the glowing animal, no UI (row 65) | Missed beat |

Where one or two seconds pay off [opinion]: the act card (Nora's new portrait, a music sting, stats as icons, 3 s hold), the first catch, the first pen closed, town rank and reputation level (a centred title card for 1.5 s, using the reveal's panel and chime), and goal complete (tick the line in the Objectives box instead of a toast). Busiest moment: the towns morning (toast + ledger card + Towns panel + talk box + pop: 5 blocks, row 48) and any "Goal done" (banner + box + toast + pop, row 14). Because `show_toast()` overwrites, simultaneous events lose all but the last toast.

## 5. Readability

- No backing: key guide (8.8 px, 55% white) over grass and snow (rows 1, 51); the placement hint over grass (row 29). Everything else has a panel.
- Panels at 88-94% alpha let 3D name tags and the new-talk star show through (rows 37, 57).
- Toasts too long for 2.6 s: scene toasts up to 226 chars; literal toasts median 33, p90 75, max 130 chars [arithmetic over 244 literal calls].
- Truncation and wrap: banner cut with "…" in Build mode (row 9); Objectives "0/3" orphaned on its own line (row 3); 5-line first objective in the full list (row 16).
- Jargon: "trade x1.11", "25.0 of 25", "7.6 of 15" (row 41); "level 2 of 6" (row 18); "neat 6" (row 43); "21% to you" (row 48); "(Shift: by 25)". The rarity/stars split is now consistent in words (U3 closed) but ★ means two things in the haggle card (row 23).
- Placeholder look: counting sheep (row 44), the act card (row 40), the winding game's flat box (row 43), "Close (G)" (play_ui.gd:60).
- Stale text: How to Play says crops "nobody buys them" (hud.gd:1706; the crate sells them) and hard-codes keys instead of reading Keys; bag footer says "I or Esc closes" even when rebound (row 11); "+10 wood (40 of 1000000…)" is autotest-only.
- Inconsistent names: "Tree Fir" / "Maple tree (autumn)" / "Tree Maple Red" in one catalogue row (row 28); the chair is "Knitting Chair" in the shop and "Gran's rocking chair" in lines; reputation chip shows "Sleepy" with no noun.

## 6. The confusing first-hour menus

- **Knit menu:** RF1. Then the panel says "Autopilot ★★★ · Knitting game ★★ to ★★★★★ (level 2 of 6)" in one gold line (row 18): split it into two labelled lines under each button ("Autopilot: ★★★, about 8 s" / "Play: ★★ to ★★★★★, harder at rarer yarn") so the choice reads at a glance. Size S.
- **Haggle:** strong already (U14 closed). Fix the double ★: show the wanted fibre as a coloured "Wanted" tag, not a star (sweater_sale.gd). S.
- **Build & Buy:** 6 tool rows + a 3-line paragraph + 10 tabs leave room for 6 cards (row 28). Split into "Furnish" and "Build" (U10, open since 30 Nov); move the paragraph to tooltips. M, hud.gd `_build_catalog`.
- **Shop menu:** 5 cards in a half-empty panel, names and prices ~9 px (row 26). Two columns of wide rows (icon 48 px, name 15, price 18) fill it; fix the hoe icon. S, shop_menu.gd + item_icons/make_icons.py.
- **Pen builder bar:** the instructions are a 226-char toast (RF2) and the banner names the wrong key (onboarding R2). Put "Click: panel · T: gate · Right-click: take up · F: done" on the bar itself, with keycaps. S, play_ui.gd.

## 7. Settings

Present (hud.gd:2499-2560, row 58): Graphics (Low/Medium/High/Ultra cycle), 3D detail, Music, Sound, Voices, Full screen, Show FPS, On-screen camera buttons, Show the key guide, Key bindings…; God mode block in the editor build only.
Missing: UI/text scale (RF3); text and dialogue speed / auto-advance; toast duration; camera rotate and zoom speed, edge pan; colour-blind aid (tier colours carry meaning: Rare blue, Ultra Rare purple, Mythic pink; add the tier word or an icon everywhere a colour is the only cue); reduce motion (camera glides, bobbing pins, coin pop, sparkles); window mode and resolution beyond a full-screen switch; FPS cap / vsync (only checks touch vsync); pause or mute when the window loses focus (no focus-out handling in scripts); hold-vs-toggle run; a controller page.

## Earlier reviews (REVIEW_2026-11-30 U-items): status today

Closed: U3 (one tier ladder), U12 placeholder-sound note, U14 (big price, meter), U16 (camera hints wait for Act 1). Partly: U4 (the knit game's right panel shows a row of yarn pips, not the sweater), U6 (bar exists; how-to still a toast), U8 (hover names added 5 Dec; no tabs or sort), U11 (store reads better; still a white page), U17 ("Game saved." toast exists, main.gd:809; still one save file). **Still open:** U2 text size / UI scale, U5 songs (RF7), U7 Gran's note one 190-word page (row 75), U9 tools look alike (row 10), U10 Build & Buy split, U13 logo font, U15 no end-of-day card (no code found for one; the morning ledger card exists), Steam readiness 7 (gamepad) and 8 (UI scale, fonts), ROADMAP row 8 and phase 5 (controller, text size, localisation hooks). U1 (six needs) stays by Alex's choice (AGENTS 2026-11-30). Already reported by the overnight builders and still open: coin pop over the chip and toasts overwriting (docs/agent_notes/journey.md lines 35-36); stale saga3 objective in Act 4 (same file).

## Fifteen ranked changes

| # | Change | Size | File |
|---|---|---|---|
| 1 | Fix the knit menu's width (onboarding R1) and add a check that every panel's rect is inside the viewport | S | knit_craft.gd |
| 2 | Toasts: hold `clamp(2.0 + 0.06 × chars, 3, 15)` s (226 chars → 15 s); route `show_toast()` through the queue; no instruction may live only in a toast | S | hud.gd:1837-1877 |
| 3 | UI scale setting 100-150% (window `content_scale_factor`), and a 15-unit text floor (all 80 labels under it, key guide 11 → 15 with a backing) | M | hud.gd + ~30 scripts |
| 4 | One voice at the top: hide the banner when it equals the box's first line; retire the coach's "Next" line after Act 1; drop goals that no longer fit (computer, horse) once owned or past Act 2 | S | objectives.gd, hud.gd `set_banner`, coach.gd, empire_goals.gd |
| 5 | Coin pop under the coin chip, not left of it | S | hud.gd:1919-1921 |
| 6 | Ceremony for the act card and the ending (portrait, sting, 3 s, icons); verify the empty dialogue boxes at the porch and ending | M + needs Alex (portraits) | acts.gd, finale.gd |
| 7 | Adopt the design system: theme the three CanvasLayers, replace the flat panels (quests, towns, town naming, minigames) with felt | M | hud.gd, quests.gd, towns.gd, town_growth.gd, market_stall.gd, reputation.gd |
| 8 | Build & Buy: Furnish / Build switch, help paragraph to tooltips, consistent catalogue names | M | hud.gd `_build_catalog`, data/economy.json names |
| 9 | Shop menu: wide two-column rows with 15+ px names; new hoe icon | S | shop_menu.gd, make_icons.py |
| 10 | Reputation: chip reads "Town: Pleasant"; panel shows whole numbers and "Shops pay you 11% more" | S | reputation.gd |
| 11 | Ring: past 8 rows fold the rest into "More…"; quest and minigame rows into one "Ask about…" group | S | pie_menu.gd `_fold`, main.gd |
| 12 | Milestone card (1.5 s, the reveal's panel and chime) for first catch, first pen, rank, reputation level, five-star catch, curio found; tick goals in the box instead of a toast | M | hud.gd, wildlife.gd, towns.gd, reputation.gd, empire_goals.gd |
| 13 | Settings: text speed, toast time, camera speed, colour aid, reduce motion, FPS cap, pause when unfocused | M | hud.gd `_build_settings`, main.gd |
| 14 | Map button on the minimap and "Map (M)" in the Esc menu; How to Play rewritten from Keys and current rules; remove "Close (G)" | S | minimap.gd, hud.gd:1696-1712, play_ui.gd:60 |
| 15 | Controller support with focus navigation (ring by stick, hotbar by bumpers, knitting lanes on face buttons) | L | main.gd input, every panel (38 `FOCUS_NONE`) |

## Verdict

[opinion] Cozy in its bones, not yet in its screens. The felt-and-stitch panels, the story box with portraits, the wardrobe from her eyes and the knit reveal are genuinely warm and better than most indie cozies. But after Act 1 the screen becomes a cockpit: four corners of small text, a banner that repeats the box under it, toasts that say a paragraph and vanish in three seconds, coin pops landing on chips, and a handful of panels (minigames, towns, naming, the act card) that look like another, plainer game. The biggest moments (a new act, the ending, a town rank) get the least ceremony, while knitting a Common sweater gets the most. Fix the knit menu, toast timing and text size first; they are small. Then spend the reveal's ceremony on the act card and milestones, and the game will feel as cozy as it looks.
