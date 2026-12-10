# Technical health and production readiness (reviewer: tech), 2026-12-10

Read-only review of the code at `3469ec4` (main, 2026-12-10). The game was not run. Tags: [measured] a tool printed it,
[arithmetic] computed, [read] read in code/data/logs, [opinion] judgement. Sizes: S under an hour of agent work, M a
few hours, L a day or more.

Numbers from `stress_loaded.txt` and `perf_levels.txt` were taken on a machine under 3 to 4 times its normal load (the
calibration row read 44 ms then 22 ms against about 10 ms quiet). I quote their draw calls, primitives and object
counts. Single CPU timings from them (grid rebuild, fences, a path) are given as "on the loaded machine" only: no
quiet number exists yet (no perf_quiet.txt when this was written).

---

## RED FLAGS

### R1. One bad write loses the whole farm, silently, and the game then overwrites it [read]
- The save is one file, `user://knitting_empire_save.json` (`game_state.gd:56`), rewritten in place:
  `FileAccess.open(path, WRITE)` then `store_string(JSON.stringify(d))` (`main.gd:5106-5108`). No temp file and rename,
  no backup, no slots, no check that the write finished.
- It is written every 60 s (`main.gd:2041-2043`, with no title, scene or menu guard), on every sleep (`main.gd:4374`), on
  the window's close button (`main.gd:5448`) and from the Esc menu.
- If the file is cut short (a crash, power loss, a full disk, a quit mid-write), `_load_game()` gets a non-Dictionary
  and returns false (`main.gd:5114-5116`). `_ready` then builds a new world (`main.gd:602-604`) and the title hides
  Continue (`show_title(loaded)`, `main.gd:769`). The first autosave 60 s later writes the new farm over the old file.
  "New game" on the title also deletes it (`main.gd:5401-5404`, `5441-5442`). Nothing tells the player.
- A save from a newer build is loaded without a word: `migrate()` only steps up (`game_state.gd:774-821`), so a
  version-11 save on a version-10 build loads, drops what it doesn't know, and the next save stamps it
  `"version": SAVE_VERSION` (`game_state.gd:761`), i.e. back to 10, so the newer build can't even tell it was damaged.
- Unknown furniture ids are dropped on load (`main.gd` `_spawn_entry`: `if not Catalog.ITEMS.has(id): return`) and the
  next autosave makes it permanent. Renaming or retiring a catalogue id deletes players' bought pieces.
- **Fix (M):** write to `save.json.tmp`, flush, then rename over `save.json`; keep `save.bak` (the previous good file)
  and 3 rotating autosaves; on a failed parse try the backup and tell the player; refuse (with a message) a save whose
  version is higher than `SAVE_VERSION`; map retired item ids instead of dropping them. Steam Cloud then syncs whole
  files only. Save slots (3 plus autosave) are still open from the 30 November review (P1) and the Steam readiness doc
  (step 6).

### R2. The tested game is not the shipped game [read]
- `main.gd:354-763` switches about 25 systems OFF whenever `--autotest` is given: Stars, gossip, EmpireGoals,
  Objectives, Tutorial, Reputation, Quests, Saga2, Saga3, Towns, Finale, Hamlets, GiantNpc, WinterSpirit, TownGrowth,
  Workers, Weather, TownEvents, Partners, suburb nights, Wolves, Jobs (22 classes declare `static var on`). The wildlife
  and the townsfolk are not built at launch (`main.gd:625-631`); `_wildlife_checks` and `_townsfolk_checks` build them
  for their own part and clear them, and the wolf and job checks switch theirs on and off. So each system is tested
  alone, never together: the 812 PASS of the 8 December full run never had wildlife, townsfolk, weather, goals,
  objectives and the later story running at the same time.
- Of 71 check scripts (`scripts/*_check.gd`, `scripts/checks/*_check.gd`), only 9 run in the full run [arithmetic,
  traced from `main.gd:8188-8440` through every function it awaits]: catch_limit, fibre_want, house_sale, hud_notes,
  lantern, shepherd, store, suburb, townsfolk. The other 62 (4 of them tools: perf, stress, walkmap, houselook) run only
  when someone types their `--only=`. Never in the full run: workers, helpers, objectives, goals, tutorial, acts,
  partners, weather, party, hamlets, witch, giant, spirit, goat, stars, explore, horse, dogs, land, floors, kits,
  buildplus, town, towns, reputation, quests, saga2, saga3, finale, journey, wiring, knithome, knit_flow, knit_craft,
  pattern, reveal, buyback, shopmenu, woodbag, stall, food, pens, pengates, gateclose, coach, walkin, chandelier,
  sleepeyes, voice, worldmap, notes, notes1207, cozy, decor, fun, luxury, knitwear.
- Only `--only=journey` and `--only=wiring` run with the modules on, and journey turns Tutorial off
  (AGENTS.md "The later game played through"). No check runs the exact configuration a player gets: every module on,
  real 20-minute days (`Game.fast_clock` is on in tests), Medium graphics (tests run Ultra), wildlife and townsfolk built.
- Why it matters: interactions between modules (a party during a wolf raid, a granny's share on a cursed online sale,
  the tutorial covering a story card) are where a player's game breaks, and nothing exercises them every night.
- **Fix:** the nightly plan in section 2 (M), plus a "shipping soak" check (M, below).

### R3. An exported build will probably lose its story, much of the catalogue and players' purchases [read; verify with one export, S]
- There is no `export_presets.cfg` and there never was one (`git log --all -- export_presets.cfg` is empty). The game
  has only ever run from the project folder on a Mac.
- The game reads folders at run time:
  - every story scene from `res://data/scenes/*.scene` (`story.gd:97-104`). `.scene` is not a Godot resource type, so
    an export without `*.scene` in "Filters to export non-resource files" ships no story at all. Act 1 starts on the bus
    and nothing plays.
  - every model in `res://assets/props` by `.glb` name (`god_mode.gd:1618`, `place_options()`), which
    `buildplus.register()` (`build_plus.gd:130`) uses at launch to make the `w_*` catalogue (trees, rocks, bushes,
    cactuses, shop fittings, the Town pieces). In an exported PCK the folder lists `*.glb.import` files, not `*.glb`
    (Godot 4.4 added `ResourceLoader.list_directory()` for exactly this). If so, every `w_*` entry is gone, and by R1's
    `_spawn_entry` rule every tree, rock or garden piece a player bought is deleted from their save on the first load
    and the autosave makes it permanent.
  - songs from `res://data/songs` (`knit_game.gd:158`) and the act goals from `res://data/goals_act*.json`
    (`empire_goals.gd:74`). JSON is exported by Godot's JSON loader, but confirm.
- **Fix (S to M):** add export presets (macOS, Windows, Linux) with `*.json, *.scene` included; replace the three
  `DirAccess` scans with `ResourceLoader.list_directory()` or a generated manifest; run `--only=journey` against an
  exported build in the nightly. Still open from the 30 November review and Steam readiness step 5.

### R4. A crash on a grass worker thread, cause unproven [measured once, read]
- `/tmp/ke_v_god/run.log` (a `--godcheck` run): `ERROR: /root: The caller thread can't call propagate_notification()`
  with the backtrace `_outer_amount (grass.gd:307) <- _plant_buf (grass.gd:373) <- _task (grass.gd:514)`, then
  `handle_crash: Program crashed with signal 11`. The rerun passed 40/40.
- The `propagate_notification` line is most likely the crash handler notifying `/root` from the thread that crashed, so
  it is a symptom, not a worker touching the scene tree: `_task` only computes a buffer and writes `_done` under
  `_mutex` (`grass.gd:512-518`).
- What the worker reads, through `self`: `full_img`, `road_img`, `shore_z`, `lands`, `lawns` (`grass.gd:282-312`). The
  main-thread writes I found are all behind `_finish_tasks()` (`build()` `grass.gd:145`, `replant()` `:441`) or happen
  once before streaming starts (`set_lands()` returns early once `lands` is set, `:250`). `remask()` swaps `mask_img`
  without waiting, but the worker doesn't read `mask_img`. No other script writes these members (`grep` for
  `grass.lands|lawns|full_img|road_img|shore_z` outside `grass.gd`: none). So I could not prove the race. Candidates: a teardown path
  that frees the grass node without `_exit_tree` (`:621`) waiting; the scene reload in `--godcheck` (the same
  `reload_current_scene()` a player's "New game" uses, `main.gd:5444`); or concurrent GDScript reads of shared
  Arrays/Dictionaries by several workers.
- **Fix (S):** make the worker a static function over an immutable snapshot (copies of the images, `lands`, `lawns`,
  `shore_z`, `_gen`) taken on the main thread when the task is queued, so it never reads the Node; then loop
  `--godcheck` 20 times to see whether it recurs. A worker crash takes the whole game down, and with R1 that can cost a
  save.

### R5. Licences in a PUBLIC repository and a commercial release [read; needs Alex]
- The repository is public (`gh repo view`: `"visibility":"PUBLIC"`) and has no LICENSE file. Still open since the
  30 November review and Steam readiness step 3.
- Mixamo-rigged characters are tracked and downloadable as plain GLBs: Sabrina, Rosa, Max and Rebecca play in them
  (`data/characters.json`: `sabrina_tripo_eyes.glb`, `rosa_tripo_eyes.glb`, `max_tripo_eyes.glb`,
  `rebecca_tripo_eyes.glb`, all rigged on mixamo.com per AGENTS.md "Generated assets"), and the retired
  Mixamo-rigged `assets/lars_tripo.glb` (8.1 MB) and `assets/giorgio_tripo.glb` (6.2 MB) are still tracked. Adobe's terms allow Mixamo
  output inside a game but not redistribution of the files on their own. A public repo of the GLBs is closest to the
  latter. Making the repo private fixes it.
- Tripo and Hyper3D models: almost every character, animal and many props. Whether each generation's plan allowed
  commercial use and private ownership is not recorded anywhere in the repo. Steam's AI disclosure needs it. Needs
  Alex: list the plan each was made on.
- Sounds: `assets/audio/CREDITS.md` lists CC0 sources for most, but `munch.wav` ("source not given ... the licence
  wants confirming by Alex") and `wood_chop.wav` ("source not recorded") are unverified.
- Sweater paintings (`art/world_assets/sweater/patterns_more.py:928+`): Leonardo, Van Gogh, Hokusai, Munch, Vermeer,
  Whistler, Monet and Botticelli are long public domain. American Gothic (Grant Wood, published 1930) is public
  domain in the US since 1 January 2026 and in life+70 countries since 2013 (Wood died 1942): dates recalled, confirm
  before the store page. Likely fine. Two "own" designs
  allude to surrealists still in copyright outside the US: "Runny Time" (Dalí's melting watches, Dalí d. 1989) and
  "Just a Pipe ... It is only a picture of one" (Magritte's *The Treachery of Images*, Magritte d. 1967). A motif is not
  a composition, so the risk is low [opinion], but the "Just a Pipe" about-line quotes the painting's joke; reword it.
- There is no in-game credits screen (no "credits" in `hud.gd`). Godot's MIT notice must ship with the game.
- 83 tracked text files contain `~/...` paths (render logs, validate.json files under `art/`): they
  reveal the account name. No e-mail addresses or keys were found in tracked text. [measured by `git grep`]
- **Fix:** make the repo private now (S, needs Alex); add LICENSE (all rights reserved) and a credits screen (S); record
  the Tripo/Hyper3D plan per asset (needs Alex); confirm or replace the two sounds (S).

### R6. Every build click and every felled tree can freeze the game [read; measured counts]
- `_rebuild_grid()` (`main.gd:1847-1883`) marks the whole 848 x 420 walking grid (356,160 cells) solid, then re-opens
  every walk area cell by cell in GDScript, then re-marks every blocker, every furniture footprint, the relief and
  Marcus's house. It runs on every Build & Buy placement, move and sale (`_build_click`, `_cancel_ghost`,
  `_sell_ghost`), every wall, opening and stair (`house_builder.gd` `_place`, `_remove`, `_set_opening`,
  `_place_stairs`), every fence edit (`homestead.gd` `_rebuild_fences`), every felled tree (`forage.gd:110 fell()`),
  every bought plot or land square, and undo: 37 calling functions in game code (more in checks).
- The stress tool timed it at 151 ms and a 400-edge fence change at 503 ms, on the loaded machine only (not a quiet
  number). The finding rests on the code: 356,160 cells set solid and re-opened in a GDScript loop on every click, plus
  one footprint per piece of furniture (`main.gd:1865-1875`), so it grows with the house and the towns. A rebuild of
  tens of ms per click is a visible hitch [opinion until measured quietly].
- **Fix (M):** keep a cached base grid (walk areas and static blockers) as a byte array and copy it in with
  `fill_solid_region` per rect, and re-mark only the dirty rectangle a placement changes. Do the same for fences.

---

## SHOULD FIX

### S1. Endgame scale: what breaks first [read, measured counts]
Alex's target is 100 animals, 20 grannies, 20 kids, 12 dogs, three towns and a big furnished house.
- **Animals break first.** Penned and caught animals are never culled: `wildlife.gd:232-234` skips the distance test
  for them, so all 100 animate and run `_process` anywhere on the map. Each `WildAnimal` loads two 30,000-triangle
  skinned models (furry and shorn, `inv_chars.tsv`), the hidden one with processing off (`wild_animal.gd:254-255`).
  There is no animation LOD like the dogs' `set_lod()`. In the stress run, going from 25 to 50 penned animals at
  Medium took draws from about 570 to about 820 and primitives from about 1.06M to about 1.6M; 100 animals about 2.0M
  [measured counts]. A walking penned animal tests every fence edge each frame (`homestead.gd crosses_any_fence`, a
  loop over all `fences`): 100 animals and 400 edges is up to 40,000 segment tests a frame in GDScript [arithmetic].
- **Hired hands are never culled either:** `workers.gd:733` `w.visible = near or w.hired`; each granny model is
  50,010 triangles with eyes, each kid about 53,000 (`inv_chars.tsv`). 40 of them is about 2.1M skinned triangles
  [arithmetic], always animating.
- **Pathfinding on the main thread:** one long path across the map took 44 ms (stress, on the loaded machine only). `_find_path` has 56
  callers in `main.gd` plus workers, dogs, townsfolk, café visits, town events, horse, wolves, and the Objectives route
  (re-solved every 8 s or 3 m off route). At endgame scale these collide in one frame.
- **Whole-list scans on timers:** 37 loops over `main.furniture` across 11 scripts, several every 0.5 s
  (`town_growth.sync()`, `workers.wardrobes()`), and `_update_chimneys()` every frame (`main.gd:1716`). Every
  `Furniture` has its own `_process` (`furniture.gd:239`), cheap but one call per piece per frame.
- **Not measured at all:** grannies, kids, townsfolk, newcomers, a multi-floor furnished house, three towns
  (`stress_check.gd:11` says so).
- **Fix (M each):** cull penned animals and hired hands like wild ones (hide past 60 m, keep logic at 2 Hz); one
  animation player per species with `advance()` at 10 Hz past 30 m, like `dog.set_lod()`; a spatial bucket for fence
  edges; queue paths (a budget of N ms a frame); extend `--only=stress` to the full endgame and run it on a quiet
  machine.

### S2. main.gd makes every edit risky [read, arithmetic]
- `main.gd` is 16,346 lines, 407 functions, 217 top-level variables. 8,733 of its lines (53%) are test code
  (`_autotest`, `_*_checks`). Other scripts reach into it 5,966 times (`main.`), calling 81 of its private `_x`
  functions directly. `hud.gd` is 3,072 lines, `house_builder.gd` 3,078.
- Open since 16 November ("Prompt E: move the tests out of main.gd", then 11,414 lines), again on 26 November (13,600).
  It has grown by 5,000 lines since it was first flagged.
- AGENTS.md, which every agent reads first, is 477 KB (200 KB on 26 November).
- **Fix (L, mechanical):** move the `_*_checks` into `scripts/tests/` (the 62 newer checks already show the pattern);
  give the hooks other scripts call (`_find_path`, `_rebuild_grid`, `_save_game`, `_perform`) public names. Split
  AGENTS.md into a short index and per-system files.

### S3. No pause [read]
- The Esc menu (`hud.toggle_game_menu`, `hud.gd`) only shows a panel; nothing sets `Game.time_running = false`
  (`game_state.gd:201-202`) or pauses the tree. The 45-second wolf window counts on (`data/wolves.json` `window`),
  needs drain. The raid's countdown pauses only for the title, a story scene and the cinematic camera
  (`wolves.gd:244`), so a player who opens Settings during a raid can lose an animal. **Fix (S):** stop
  the clock and the wolf timer while the Esc menu, Settings or any full panel is open.

### S4. Input is keyboard and mouse only [read]
- No `InputMap` action is used anywhere in `scripts/` (0 matches for `InputMap`, `ui_accept`, `ui_cancel` outside
  checks); every key is a raw keycode passed through `Keys.map()`. A controller needs an input layer first. Steam
  Deck verification needs a controller. Open since 30 November (U12, "a controller page") and Steam step 7. (L)

### S5. Windows and Linux have never been built [read]
- The upscaler falls back to FSR 1 off macOS (`main.gd:1123`), the spatial upscaler the code's own comment says made
  grass blades flicker (`main.gd:1116-1119`); use `SCALING_3D_MODE_FSR2` there (S).
- The title logo asks for system script fonts (`hud.gd:2833` `LOGO_FONTS`: Snell Roundhand, Savoye LET, Apple Chancery,
  Segoe Script...); no font file is tracked, so a Linux machine gets the fallback. Open since 30 November (U13). Ship
  one licensed font (S, needs Alex to choose).
- 31 custom shaders (`shaders/`) have only been compiled by Metal. Expect at least one to fail on Vulkan or D3D12 (M,
  once a Windows box exists). No shader warm-up or pipeline pre-compile exists, so first sights of the café, a party or
  snow may stutter [opinion].

### S6. Localisation and accessibility [read]
- Player text is in code: at least 337 `show_toast("...")`, `announce("...")` and menu-row literals in GDScript, plus
  4,778 lines of `data/scenes/*.scene` and the `data/*.json` lines; no `tr()` anywhere. English-only at launch is fine,
  but decide before the text grows further. (L to retrofit)
- No UI scale (open since 30 November, U12; Steam step 8). `window/dpi/allow_hidpi=false` (`project.godot:28`) on
  purpose. Font sizes of 11 to 13 px appear in `hud.gd`.

### S7. Static registries survive New Game [read]
- "New game" is `reload_current_scene()` (`main.gd:5444`); the `Game` autoload and every `static var` survive it.
  `Interiors.shops` (`interiors.gd:53`) keeps `co_<n>` company entries whose nodes are freed (the readers I sampled,
  `Interiors.update()` and `townsfolk.gd:149`, check `is_instance_valid`, so it leaks rather than crashes; a new reader
  that forgets the check will crash after a New Game), `EmpireGoals.after_took`,
  `cut_took`, `extra_card` and `Acts.extra_shift` are re-pointed at the new nodes only if those modules run their setup
  again. The full run's log ends with `596 ObjectDB instances were leaked at exit`, and 30 of the last 40 check logs end
  with a leak warning [measured]. **Fix (S):** a `reset_statics()` called from `_new_game()` that clears every registry; or quit to the title
  by restarting the process.

### S8. Autosave during a story scene can repeat its rewards [read]
- A scene's `seen_<id>` flag is set only when it ends (`story_player.gd:122`), but its `@flag`, coin and item effects
  are applied as it runs, and the 60 s autosave and the close-button save run during scenes. Quit mid-scene, reload,
  and the scene plays again with its gifts given twice. **Fix (S):** skip the autosave while `story.is_playing()`,
  and on close save the state from before the scene.

### S9. Flaky checks [read; facts from the lead]
- `--only=townsfolk` fails now and then when a townsperson walking into the café clips a lamp post or bench
  (`cafe_visits.gd` routes them with `_find_path`, 6 call sites). The two FAILs of 8 December (the Medium graphics
  check naming `Building_cafe`, `/tmp/ke_autotest.log:29`; Rosa's walk to the stall, `:430`) were timing checks, since
  fixed (commits d271451, 1aa8c07). The autotest has 1,588 real-time waits (`_wait(` and `create_timer`: 642 in
  `main.gd`, 946 in check files) on a 10 s-an-hour clock, so another session's load turns passes into fails. Prefer
  waiting on conditions with a timeout over fixed waits.

### S10. Log noise that hides real problems [measured, `/tmp/ke_*.log`, last 40 logs]
| Count | Message | Class |
|---|---|---|
| 32 | `world layout: 2 saved changes match nothing ... bathtub@1.31,3.80, maple_tree` | stale entries in `data/world_layout.json` (the deleted layered `maple_tree` and a moved bathtub). Harmless; clear them in the editor so new warnings stand out. |
| 30 | `N ObjectDB instances were leaked at exit` (596 in the full run) | quit without freeing, plus S7. Harmless at exit, but it means a real leak can't be seen. |
| 30+30 | `Pages in use exist at exit in PagedAllocator` | same cause. |
| 1 | `SCRIPT ERROR: Cannot call method 'duplicate' on a null value` (`build_plus_check.gd:277`, 6 December) | a check bug, since fixed. |
| 1 | `AudioOutputUnitStart failed` | macOS audio device busy; harmless. |
The 8 December full run has 0 `SCRIPT ERROR` lines.

---

## NICE TO HAVE

- `Furniture._process` runs for every piece even without lights (`furniture.gd:239`); turn processing off when
  `lights` and `flames` are empty (S).
- 22.4 MB of character GLBs are named nowhere in `scripts/` or `data/` (`lars_tripo.glb` 8.1 MB, `giorgio_tripo.glb`
  6.2 MB, `barbara_tripo.glb`, the four old townsfolk `tf_*_tripo.glb`), and every character keeps a `model_tripo`
  fallback in the data. Retired features still in code: Rosewood Cottage (`COTTAGE_ON`), knitted hats and gloves
  (`knitwear.gd`, `on := false`), `_expand_house()` with its button hidden. Decide which to delete (S).
- The settings file and the save are separate files with no versioned migration for settings beyond
  `GFX_SETTINGS_VERSION` (fine for now).
- `docs/opening.mp4` (16 MB) and the light-bake PNGs tracked twice (`art/world_assets/light_bake/out/*/light.png` and
  `assets/props/*_light.png`, about 10 MB each for the big buildings).
- 0 `TODO`/`FIXME` in `scripts/`: the "Not built" lists in AGENTS.md are the real backlog; keep one list.

---

## 1. Saves in detail [read]

| Question | Answer |
|---|---|
| Where | `user://knitting_empire_save.json` (`game_state.gd:56`); settings in `user://settings.cfg`. One file, one slot. |
| How often | every 60 s of play (`main.gd:2041`, no guard for scenes, panels or the knitting game), on sleep (`main.gd:4374`), on the window's close (`main.gd:5448`), from Esc > Save. Not on quit from the title (`hud.title_quit` -> `get_tree().quit()`, `main.gd:813`, harmless there). |
| Backups / atomic write | none (R1). |
| Version from the future | loaded silently, saved back (R1). |
| Size | 17 kB with 100 penned animals, built in 2.2 ms (`stress_loaded.txt`) [measured]; the base64 explored grid (~2.4 kB) and Build & Buy's ground paint PNG ride in `flags`. Size is not a problem. |
| Floats after JSON | every number in `flags` comes back as a float. The code reads them with `int()`/`float()` throughout (`from_dict`, AGENTS.md rule). Int dictionary keys would come back as strings; the ones I checked are keyed by `str()` (`town_growth.gd:806` `st()["list"][str(o["co"])]`). No bug found, but nothing enforces it: a JSON round trip is in the journey (`Game.to_dict()`), towns (`Game.flags` only), quests, knithome and reputation checks; the saga2, saga3, finale and tutorial checks have none. |
| Data ids changing | unknown furniture ids are dropped (R1); inventory keeps any id (`from_dict` copies `inv` by `str(k)`); villager, flag and scene ids are strings in `flags` and silently stop matching. `migrate()` has steps for each past rename (v7 Daniel -> Max). |

**What is not saved (lost on reload) [read]:** where everyone stands (villagers, townsfolk, newcomers, wild animals
other than penned ones, dogs: the pack is rebuilt beside her), the horse's position (always back in its stall), a
story scene in progress (it replays: S8), the dog sent home (AGENTS: "Not saved: after a load he's at her side"), an
item reveal not yet shown, a Build & Buy undo stack (by design), a curio animal called by the bell (`quests.gd`:
"gone after a load; ring again"), what a kid is carrying (`_carry_stars`, AGENTS: "not saved, like `carry`"). None of
these corrupts a save; the kid's armful is a small loss of yarn.

**Dead-end and corruption risks in the newest modules [read]:**
- saga2/saga3/finale gate everything on flags and days since the act's skip; each recovers a missing gate for an old
  save (`a2_start`, finale's `start()` sets `a2_truth_told`, `has_bell`, the letters). Act 4's porch waits for five
  goodbyes OR six days after the God Sweater (`finale.gd`, `goodbyes_days`), so it can't deadlock. Good.
- `finale.gd:411-413` disconnects `main._on_knit_finished` from `knit.finished` for the God Sweater and reconnects it
  in `_on_knit` (`:421-423`). If the knit is closed by anything that does not emit `finished` (a load, the title), every
  later knit in that session does nothing. Low risk; guard with `is_connected` on open (S).
- `towns.gd`: an old save whose town already qualifies is promoted (with its reputation point) the first second it
  runs, on purpose (AGENTS). `from_act` on Gary's plot rows is now wired (`main.gd:14725`).
- `knit_home.gd` (2026-12-09/10): its check does round-trip its state (16 save/JSON references in
  `knithome_check.gd`). Not in the full run.
- `quests.gd`: a load or new game resets a trail and any curio (by design).
- `tutorial.gd`: state is `Game.flags["tutorial"]` with baselines taken when a lesson starts; its check has no save
  round trip, so a lesson saved mid-step and reloaded is untested (a stale baseline could complete or stall a step).

## 2. Test coverage and a nightly plan

Coverage [arithmetic]: 71 check scripts; 9 run in the full run; 58 run only by `--only=`; 4 are tools. Plus about 60
`_*_checks` functions inside `main.gd` (most in the full run). Systems with no check at all that I could find: the
Esc menu and Settings round trip (a settings check exists only for graphics), save corruption and recovery (none can
exist yet), an exported build, controller input (none exists), and the game at real speed with every module on.

Timing-dependent: the autotest runs a 10 s game hour (`Game.fast_clock`) with 1,588 fixed waits; "two Godot windows
at once ... the time-based checks then fail at random" (AGENTS.md). The cast and graphics flakes of 8 December were
both of this kind.

**A realistic nightly (one Mac, one window at a time):**
1. **Full run** as today, about 35 minutes.
2. **Module shard**, about 45 to 60 minutes: every `--only=` check not in the full run, one process each, in a fixed
   order, each with a 10-minute timeout, failing the night on `FAIL`, `SCRIPT ERROR`, `Parse Error` or a missing
   `AUTOTEST DONE`. A shell loop over a list file is enough (S).
3. **Shipping soak**, new, about 20 minutes (M to write): every module on (no `_autotest_dir` switches), wildlife and
   townsfolk built, Medium graphics, the real clock sped up only by sleeping: play 10 game days with a save, quit and
   load each morning, compare `Game.to_dict()` before and after, and fail on any script error or a p95 frame over
   50 ms.
4. **Export smoke**, new (S once presets exist): export a release build headless, run `--only=journey` and the soak's
   first day against the exported binary.
5. **Weekly:** `--only=perf` and `--only=stress` on a quiet machine, results appended to a CSV so trends show.
Run 1 to 4 overnight on alternate nights if the total is too long.

## 3. Code structure and per-frame work [read]

**What `main._process` does every frame** (`main.gd:2002-2044`): `_update_chop`, `_update_tags` (loops villagers),
`_update_camera`, `_knit_keep_clear`, `see_through.update`, `_update_walls` (every roof each frame), `_update_chimneys`
(every piece of furniture each frame, building a signature string), `_update_held_tool`, `_update_sweater` (reads
`npc_sweaters` for every villager), `_update_hold`, `_update_flock` (throttled 0.5 s), `World.update_barn`
(filters `sheep_list` each frame), `Interiors.update` (every shop), `_update_lighting`, `light_budget.update`
(throttled 0.2 s inside), `_update_story_staging`, `_update_needs` (grass follow, dog), `_update_gaze` (villagers x
villagers), `_update_tips`, `_update_hints`, `_update_new_talk` (0.5 s for labels, the loop over villagers every
frame), `_update_rounds` (0.5 s), `jobs.update`, `empire.update`, then the midnight and autosave checks.

75 scripts, `main.gd` included, have a `_process` [measured]. The modules mostly poll on 0.5 s timers (`workers.gd`
`TICK 0.5`, `town_growth.gd:1377`, `wildlife.gd` cull 0.4 s, objectives twice a second, buildplus `sync_town` twice a
second). Polling instead of signals is why a load or a new game "needs nothing more" (AGENTS) and is a fair trade at
today's scale; it is what scales badly at the endgame (S1).

**The static switches:** 22 classes have `static var on` (20 default true; `towns.gd:20` and `knitwear.gd:39` default
false). The shipped values depend on `main._ready` lines 354-763 setting each from `_autotest_dir == ""`. A mistake
there ships a feature off with no error (e.g. deleting `main.gd:674` leaves `Towns.on` false and her towns earn
ranks never). Checks flip them and put them back (`Jobs.on = true` at `main.gd:6955`, `false` at `:7138`); a check
that fails midway leaves the rest of the run in the wrong state. Statics also survive New Game (S7). **Fix (S):** one
`Features` table with every switch, a shipped default, and one assert at startup that prints the shipped set.

**Signals:** 183 `.connect(` calls, 5 `is_connected` guards. Modules connect to the autoload's `Game.day_started` in
their `_ready`; Godot drops those when the node is freed, so New Game does not double them. One manual swap
(finale's knit hook, above). No double connection found.

**Freed-instance checks:** 427 `is_instance_valid` calls [measured]: defensive, and a sign that nodes are held in
plain arrays and dictionaries across frees (workers' `people`, `opened` companies, `Interiors.shops`).

## 4. Performance at the endgame (see S1 and R6)

What breaks first, in order [read, opinion on order]:
1. **Build & Buy hitches** (R6): every click rebuilds the 356k-cell grid; bigger houses and towns make it longer.
2. **100 penned animals**: never culled, 2 skinned models each, no animation LOD, fence tests per step.
3. **40 hired hands**: never culled, about 2.1M skinned triangles.
4. **Paths**: a long `_find_path` is tens of ms on the main thread; kids, grannies, newcomers, dogs and the
   Objectives route all ask for them.
5. **Lights**: every lamp, candle and chandelier is an omni light (`Catalog.omni()`); only shadows are budgeted
   (`light_budget.gd`), not the lights themselves. A big furnished house with 40 lit pieces adds 40 clustered lights
   [opinion: Forward+ copes, but measure].
6. `house_builder.compute()` (rooms from walls) runs on rebuilds, not per frame; `town_growth.scan()` runs only when
   her painted roads change (`town_growth.gd:279-289`). Neither is a per-frame risk.

## 5. Shipping [read]

| Item | State |
|---|---|
| Export presets | none, never existed (R3). |
| Folder scans of `res://` | `story.gd:97` (`*.scene`), `god_mode.gd:1618` (`assets/props/*.glb`, shipped code; `main.gd:9866` is the same scan in a check), `knit_game.gd:158` (songs) (R3). |
| `res://` writes | only god mode's `data/world_layout.json`, gated by `OS.has_feature("editor")` (`god_mode.gd:217`). Good. |
| Settings | graphics, 3D detail, volumes, key bindings, HUD options, fullscreen, saved to `user://settings.cfg`. No UI scale, no frame cap, no vsync switch [read `main.gd:5406-5440`]. |
| Controller | none (S4). |
| Pause | none (S3). Quit: title Quit, window close saves. |
| Localisation | none (S6). |
| Accessibility | no UI scale, no colour-blind option for the star and tier colours, no subtitles needed (mumble voices). Rhythm game is optional (autopilot). |
| Windows/Linux | never built; FSR 1 fallback, system fonts, Metal-only shader testing (S5). |
| Crash log | none in `user://logs` (Steam step 9 still open). |
| Steam readiness doc (5 Dec) | open: Steamworks account, export presets, signing, GodotSteam (achievements, Cloud), LICENSE, credits, private repo, fonts, save slots, gamepad, UI scale, crash log, relaxed mode. Done since: Act 2 to 4 story and goals were written (8 Dec), not played. |

## 6. Licences: see R5.

Checked and fine [read]: Freesound CC0 sounds with links (`assets/audio/CREDITS.md`), the mumble voices (dodrio, CC0,
`assets/audio/voice/CREDITS.md`), Quaternius's Universal Animation Library (CC0) for the loops, Poly Haven scans
(CC0) for the café wood, Alex's own theme song. ChatGPT reference sheets and textures: the output belongs to the user
under OpenAI's terms, but Steam's AI disclosure must list them.

## 7. The repository [measured]

- **Public**, 4.7 GB `.git` (pack 4.38 GiB), 10,258 tracked files, 4,624 MB at HEAD: `art/world_assets` 2,986 MB,
  `assets/props` 539 MB, `tools/character_build` 490 MB, `assets/wildlife` 79 MB. `art/`, `tools/` and `docs/` carry
  `.gdignore`, so they don't reach the game. Largest files: `building_mayor.glb` 16.4 MB, `docs/opening.mp4` 15.8 MB,
  `building_cafe.glb` 15.2 MB, `barn.glb` 10.5 MB, `building_mayor_light.png` 9.5 MB (tracked twice). Git LFS for
  `assets/` and `art/` (Steam readiness step 3) is still open.
- **AGENTS.md accuracy**, 13 claims checked against code and data: 11 right (`GRID_SIZE` 848 x 420 `main.gd:113`;
  `Wildlife.CULL` 60 `wildlife.gd:44`; wardrobe `holds` 10; 150 sweater designs; land `cap_by_act` [2000, 12000,
  40000, 120000]; `pen_fence_per_place` 4; town events `every` 10; `catch_per_day` [3, 5, 8, 12] and `herd_per_dog` 2;
  `SAVE_VERSION` 10; "expect over 760 PASS" (812); Knitwear off). 2 wrong:
  - the horse's `home_wait` is "30 s" at AGENTS.md:389 but 300 in `data/horse.json` (a later bullet says 300);
  - "a full bar lasts about three days" (`HUNGER`, `game_state.gd:16`): 100 / 0.0433 = 2,309 s = 1.9 game days of
    1,200 s [arithmetic]; with the night slept through and sleep's 8 it is nearer two days than three.
  It is 477 KB and contradicts itself in places ("the lines read before this text that say a pen holds four are out of
  date"). Trim it to current truth.
- **Dead code and retired features:** see Nice to have. 0 `TODO`/`FIXME`.

## Still open from earlier reviews (oldest first)

| Item | First raised | Now |
|---|---|---|
| Tests inside `main.gd` | 16 Nov (11,414 lines) | 16,346 lines, 53% tests |
| `AGENTS.md` size | 26 Nov (200 KB) | 477 KB |
| Repo public, 4 GB, no LICENSE | 26 Nov | public, 4.7 GB, no LICENSE |
| No export presets / Windows build | 30 Nov | none |
| Save slots | 30 Nov (P1) | one file, no backup (R1) |
| Controller | 30 Nov | none |
| Logo font from the system | 30 Nov (U13) | unchanged |
| UI scale | 30 Nov (U12) | none |
| Credits screen | 5 Dec | none |
| Crash log | 5 Dec | none |

## If this shipped tomorrow: what would break for a stranger

A stranger on Windows downloads it. There is no Windows build, so assume one is exported tonight with Godot's
defaults.
- **The story might be missing.** `.scene` files are not resources; without an export filter they are left out and
  nothing plays after the bus (R3). Build & Buy's tree, rock and garden pieces may be missing too, and any they buy
  are deleted on the next load (R3 with R1).
- **The shaders and upscaler have never run off a Mac.** FSR 1 makes the grass flicker by the code's own note; a
  shader that compiles on Metal may not on D3D12 or Vulkan (S5). The title logo is in whatever script font Windows
  has (Segoe Script) and on Linux a plain fallback.
- **One crash can cost the save.** If the game dies while saving, or the save is cut short, the next launch starts a
  new farm and overwrites the old one a minute later (R1). A rare worker-thread crash exists (R4).
- **No controller, no pause, no UI scale.** A Steam Deck player can't play. Opening Settings during a wolf raid
  costs an animal (S3).
- **Late game slows down.** With dozens of penned animals and hired hands nothing is culled, and every click in Build &
  Buy pauses the game while the whole walking grid is rebuilt (S1, R6).
- **Acts 2 to 4 have never been played** by a person, and their systems are never in the nightly test (R2). The first
  person to reach Act 3 is the test.
- **Legal:** the repo is public with Mixamo-rigged characters downloadable, no LICENSE, no credits screen, two sounds of
  unknown source, and no record of the Tripo/Hyper3D plans (R5).
