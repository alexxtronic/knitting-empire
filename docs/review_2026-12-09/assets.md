# Assets review: characters, stand-ins, textures, old assets, the shop (reviewer: assets, 2026-12-10)

Read only. Godot not run. Lighting, post-processing, ground shaders, water and the light bake as a frame-wide
effect are in `graphics.md` (cited as G-A5, G-A10, G-B4, G-B8 and so on); this file is about the models and maps.
Evidence: `inv_props.tsv`, `inv_chars.tsv` (written before 10 Dec), `data/*.json`, the scripts, and these sheets I
made from the game's own screenshots in `assets_work/`: `portraits.jpg` (all 18 portraits), `cast.jpg`, `fits.jpg`,
`faces.jpg`, `standins.jpg`, `world.jpg`, `wild.jpg`, `interiors.jpg`, plus `../tfview/sheet.jpg` (the 10 Dec
townsfolk). About 110 pictures looked at. Not found or not opened: `90_decor_*`, `92_fun_*`, the explore huts
(`75_explore_*` other than four), `62_barista_*`, `92_witch*`, `92_giant*`, `94_spirit_*` (I used the hamlet keeper
pictures and portraits instead).

Still open from earlier reviews (older = stronger flag):
- 16 Nov: "old character models still in `assets/`: check whether anything loads them" (section 7b: still there; the game loads none of the four old Noras/Rowan (one feeds `add_grip.py`), and about 240 MB more are fallbacks or retired models).
- 16 Nov / 26 Nov / 30 Nov: textures stored lossless (G-RF4: 1,808 of 1,877 imports).
- 26 Nov: "decimate the skinned models: people about 50k, animals 30k, birds 32 to 40k" (section 7: unchanged).
- 30 Nov / 5 Dec: "the far lands read as unfinished: huts made of boxes, stand-in animals" (sections 2, 4: unchanged
  but for the horse and cashmere goat, which are real now).

## 0. What to make, in order (the short version)

RED FLAG first (agent work, S): point Idris and Finn off the new child Dev (1b). SHOULD FIX (S): thin `candle.glb`
(7a). Needs Alex: decide on the 1.35M triangles of hand-placed detailed trees (7a; their frame cost in his layout is
unmeasured). Then, for Alex to make:

1. **Wren, Rowan** (Hyper3D, rigged, T-pose; spec in 1d). Then Lily, Pip, Jake, Rebecca; then Gary, Rosa, Steve,
   Sabrina (each also lifts the company keepers that copy them); Nora at 50, 75, 100 alongside.
2. **The town's trees**: matched maple pair and a spruce, about 5k triangles each (4, items 1 and 2).
3. **The farm**: crop bed (`dirt_plot`), fence set, bushes and hedge (4).
4. **The six missing swamp/dune plants** (2 row 13): 592 placements drawing nothing today.
5. **Litter, the farm pond rim, the party set, the barista kit** (2 rows 1 to 4): seen daily or in first person.
6. **Shop pieces 1 to 15** in 6c (kitchen, bathroom, curtains, grand-house pieces).
7. **Hamlet buildings and huts** (2 rows 5 to 7), then the stand-in animals, alpaca and vicuna first (2 row 11).
8. **More grannies and kids** (the endgame is 20 of each on three models: `data/workers.json` looks) and **dog
   breeds** (12 dogs are tinted retrievers): DIRECTION.md rows that still stand.
9. Agent work alongside: light-bake the shops, rocks and café pieces (3c); move about 260 MB of unused character
   files out of `assets/` (7b); decimate the shipped animal, bird and dog GLBs in place (7a; a clean re-bake needs
   Alex's Tripo exports, which are not in the repo). Keeping Hyper3D normal maps (3a) needs the tool change plus
   Alex's original exports again.

---

## 1. Characters

### 1a. Who uses what [read: `data/characters.json`, `data/townsfolk.json`, `inv_chars.tsv`]

| Character | Model in use | Source | Tris | Bones (fingers?) | Normal map | Fitted sweater |
|---|---|---|---|---|---|---|
| Lily, Pip (kids), Jake (teen) | `tf_<id>_tripo_eyes` | Tripo, cut from a 4-person A-pose lineup (`tools/split_people.py`), rigged on Rowan's rig (Lily on Nora's) | 12.6k (+eyes) | 22 (no) | no | no |
| Rebecca (police) | `rebecca_tripo_eyes` | Tripo light export straight to Mixamo | 9.7k | 33 (no) | no | no |
| Rowan, Wren, Gary, Steve | `<id>_tripo_eyes` | Tripo, `rig_sculpt.py` on Rowan's rig | 30.6k | 22 (no) | no | yes |
| Sabrina, Rosa, Max | `<id>_tripo_eyes` | Tripo, rigged on mixamo.com | 30k | 65 / 41 / 65 | no | Sabrina, Rosa |
| Theo, Dev, Hank, Marcus (10 Dec) | `tf_<id>_hyper(_eyes)` | Hyper3D unrigged `base.obj` -> `obj_to_glb.py` -> `rig_sculpt.py` on Rowan's rig | 30.6k body, 49.6k to 54k with eyes [measured, `inventory.py`] | 22 (no) | no | no |
| Nora, Barbara, Giorgio, Lars | `<id>_hyper_eyes` | Hyper3D rigged with Mixamo names -> `import_hyper3d.py` | 30k | 52 (yes) | no | yes |
| Granny, kid girl, kid boy, witch, giant, Spirit of Winter | `<id>_hyper_eyes` | same | 30k | 52 (yes) | no | no |

No person has a normal map: `normal` = 0 on every character and sweater row of `inv_chars.tsv` and on the four 10 Dec models [measured] (only the wildlife have one). Every one reads its
detail from the colour map alone; that is why skin and cloth look like painted clay up close (`faces.jpg`).

### 1b. Ranked worst to best, from the pictures

| Rank | Character | Why [read unless marked] | Screen time |
|---|---|---|---|
| 1 | Lily, Pip, Jake | 12.6k triangles, cut out of a group picture with hand-fixed torn fingertips (AGENTS.md "touch-ups"); blurry 2048 px map shared across four people's worth of detail; Lily's head on Nora's rig needed `--neck 1.15 --arm 51 0.73` to stop her arms hanging from her ears. In `64_townsfolk_bench.png` the capped teen (likely Jake) has a smeared face at game distance. Lily carries Act 2 to 4 story (her age clue, Act 4's gift) | high: up to `max_out` townsfolk in town all day |
| 2 | Rebecca | 9.7k triangles, the lightest person in the game, no fingers. Fine in her portrait (`portraits.jpg`); no close in-game picture of her (`51_cast_rebecca.png` is mostly roof) | high: square all day, Acts 2 to 4 story |
| 3 | Wren | Tripo: flat saturated orange skin, the bun a clay lump with loops (`47_face_wren.png`, `47_wren_body.png`); 22 bones. **She is in every act and opens the game** | very high |
| 4 | Gary | Tripo: same orange skin and clay hair as Wren (`55_fit_gary.png`, `portraits.jpg`) | high (romance, land) |
| 5 | Rowan | Tripo, orange arms, softer face than the Hyper3D cast (`55_fit_rowan.png`, `portraits.jpg`) | very high (tutorial, romance) |
| 6 | Steve, Sabrina, Rosa, Max | Tripo 30k; acceptable faces in portraits, clay hair; Rosa, Sabrina and Max rigged on mixamo.com | high (shops) / low (Max) |
| 7 | Theo, Dev, Hank, Marcus (new) | Good sculpt and cloth (`tfview/sheet.jpg`), but rigged on Rowan's 22-bone rig with tuned flags (`--hips`, `--arm-out`...), so no finger bones; Theo has no eyes ("hair covers them") so he never blinks. The thin needle sticks at the hands in `tfview/sheet.jpg` are Rowan's rig's `KnitProps`; the game hides them outside SitKnit (`body.gd:134-136`), so that is the render script only [read] | high |
| 8 | Granny, kids, witch, Spirit | Hyper3D rigged: clean, consistent; sit and knit work (`91_workers_knitting.png`, `79_hamlet_keeper_hexwood.png`, `79_hamlet_keeper_rimefall.png`, `portraits.jpg`) | medium |
| 9 | Nora, Lars, Giorgio, Barbara, giant | Best: natural skin tones, sculpted cloth, finger bones; Lars in a sweater (`55_fit_lars.png`) is the bar to match | very high |


**RED FLAG: Idris, Sunwell's keeper, is now a grown-up-sized child.** [read, not seen: the only Sunwell keeper
picture, `/tmp/ke_lead/79_hamlet_keeper_sunwell.png`, predates the 10 Dec swap and shows the old adult Dev]
`data/hamlets.json` hm_idris `"model": "tf_dev"` with no `scale`, so `hamlets.gd:620` passes 1.0. Dev became a
child on 10 Dec (`data/townsfolk.json` tf_dev `scale` 0.64, tags kid). Idris the caravan trader now wears a child's
body at a man's height. Fix (S): `"model": "tf_hank"` or `"tf_marcus"` until he has his own. Smaller: company
newcomer Finn (`data/companies.json` tw_6 `"like": "tf_dev"`, tags adult man) takes the 0.64 scale, so he is a
child labelled a man; point him at `tf_marcus`.

**SHOULD FIX: two sweater fits swallow the arms.** [read] In `55_fit_gary.png` and `55_fit_rosa.png` (yesterday's
full autotest) the sweater is a wide poncho with the arms inside it; Lars, Giorgio, Rowan and Wren in the same set
show sleeves. AGENTS.md (12-05 notes) says Gary's and Rosa's fits were "checked and look right"; these pictures say
otherwise. Refit both (`build.py -- gary rosa`, S to M) or fold it into their remakes.

[opinion] The style gap is not Tripo vs Hyper3D as such; it is skin and hair: every Tripo person has the same
over-saturated orange skin and lumpy clay hair, and the Hyper3D ones do not.

### 1c. What to remake, in order [opinion, ordered by screen time x how far below the bar]

0. **Fix Idris now** (data line, S); his own model comes with the hamlets (section 2). He is the last hamlet keeper
   on a borrowed body: Thistle, Brannoch and the Spirit have their own.
1. **Wren** (every act, the first face after the bus).
2. **Rowan** (Act 1's tutorial, the romance, Acts 2 to 4).
3. **Lily** and **Pip** (kids in the square every day; Lily is story in Acts 2 to 4). Then **Jake**.
4. **Rebecca**.
5. **Gary**, **Rosa**, **Steve**, **Sabrina** (shopkeepers seen daily; the company keepers copy them recoloured,
   `data/companies.json` kinds, so each remake also lifts up to 7 company keepers).
6. **Nora at 50, 75, 100** (`nora_ages` all point at today's model; Acts 2 to 4 are written for an ageing Nora). These
   need the most pipeline (sweater, grip, knit hands), so start them early even if they land after 1 to 5.
7. **Max** (one visit and an arrest).
8. Hamlet keeper Idris; company keepers (a chef, a tailor, an ice-cream seller) and 3 to 5 newcomers so the 10
   newcomers (`companies.json` people) stop being recoloured townsfolk.

### 1d. What a new character model must be (so it drops straight in)

Prefer the **rigged** Hyper3D route. It is the one that gave Nora, Lars, Giorgio, Barbara and the six others, needs
no per-model tuning flags, and gives finger bones. The unrigged route (`obj_to_glb.py` + `rig_sculpt.py`) is the
fallback; the 10 Dec townsfolk needed five new flags to fit Rowan's rig and have no fingers.

| Thing | Requirement | Why / where |
|---|---|---|
| Pose | **T-pose**, arms straight out, palms down, fingers spread, feet shoulder width | Hyper3D's and Mixamo's auto-riggers read a T-pose; arms-down broke Giorgio's shoulders (memory "Mixamo needs a T-pose"); `rig_sculpt.py` header: "T-pose, best for clean armpits" |
| Rig | Rigged on hyper3d.ai with Mixamo bone names (52 bones with fingers) | `tools/import_hyper3d.py` renames them; finger bones drive the tool grip and knitting fists (`hand_poses.py`) |
| Export | The `base_basic_pbr.glb` with the colour texture inside, or `base.glb` + `texture_diffuse.png` | `import_hyper3d.py --texture` |
| Height | Tell me the real height to the top of head or hat. Adults 1.70 to 1.85 m (Nora 1.70, Lars 1.85 to hair), chef's hat 2.05. **Children: model them as children** and give their height (Dev and Lily are scaled 0.64 to 0.65 in data) | `--height`, `data/townsfolk.json` `scale` |
| Detail | Up to 400k points is fine; the importer thins to 30k | `--faces 30000` |
| Face | Eyes open, both visible (not under hair or a hat brim), mouth closed, neutral | `tools/add_eyes.py` cuts each eye from its outline in the front map; Theo got no eyes because hair covers them |
| Hair, hats, skirts | Hair and hats must sit on the head (they become rigid with it); long skirts and coats are fine (`skirt_weights.py`, `sit_skirt.py`), but very wide sleeves need `sleeve_weights.py` (the Spirit's) | `tools/rigid_head.py` |
| Clothes | Arms and legs clear of the body; nothing held in the hands | auto-weights; a held object fuses to the hand |
| Textures | Hyper3D's normal, roughness and metallic maps are dropped today (`obj_to_glb.py`: "only the base colour goes along"; `import_hyper3d.py` step 4 packs one colour map). **Keep the normal map in the export anyway**: adding it to the pipeline (M agent work) is the cheapest fidelity win for every person | section 3 |
| Style | Match Nora/Lars: natural skin, sculpted hair with strands, not clay lumps; muted clothes from the style guide | `portraits.jpg` row 1 vs Wren |

After import, each new model needs (agent work, about an hour per character, S to M):
- `retarget_anims.py` (library loops, plus SitKnit borrowed with `--same-bones`), `add_eyes.py` (outline into its
  `EYES` table), `render_portraits.py <id>` (8 moods: **re-render all eight**), and for the knitter grannies
  `add_knit_hands.py`, `sit_skirt.py`.
- **Refit the sweater** (`art/world_assets/sweater/build.py -- <id>`) for: Rowan, Wren, Gary, Steve, Sabrina, Rosa
  (they have one: `assets/sweaters/*_sweater.glb`). Max and Rebecca have none: add them to `CHARS` when remade.
  Nora at 50/75/100: sweater, `hand_poses.py --write`, `add_knit_hands.py`.
- Put stride speeds in `data/characters.json` (`walk_anim_speed`, `brisk_anim_speed`, `run_anim_speed`).
- Then the old `_tripo` files for that character can leave `assets/` (section 7).

---

## 2. Stand-ins and code-built things

Ordered by screen time [opinion, from how often the code puts each in front of the player]. "Seen" = a picture I
opened; "code only" = no recent picture shows it, so I say nothing about its look. Every row is a model Alex (or a
kiln build from a ChatGPT sheet) can make; the right column is what the code expects so it drops in.

`docs/DIRECTION.md` "Models still needed" rows that are **done** and can be struck: the horse (`assets/wildlife/horse.glb`),
the cashmere goat (`cashmere_goat.glb`), three of the four hamlet keepers (Thistle,
Brannoch, the Spirit), the chests, Sunwell's palms. Out of date but **still wanted**: "a dance loop for every rigged
character" (dancing was taken out on 3 Dec and guests now talk in pairs; Alex's 9 Dec brief asks for real dancing
again: see `animation.md`). Everything else in that table still stands.

| # | Thing | Where seen | How often | Built at | What a real model needs |
|---|---|---|---|---|---|
| 1 | **Litter** (cup, can, crumpled paper, bottle) and the grabber | `99_rep_litter.png` (glint rings on cobbles) | Every day after Act 1: 3 + 1 per company + 0.5 per newcomer, up to 16 lying (`data/reputation.json` litter) | `reputation.gd:739` class `Litter` | Four tiny GLBs (8 to 25 cm), origin on the ground, under 500 tris each, one 256 px map; the glint ring stays code. The grabber: a 90 cm reacher held in her right fist, handle along the fist like the tools (`TOOL_HOLD` in `main.gd`) |
| 2 | **Farm pond** (water, rim, lily pads, reeds) | `63_perf_woods_day.png`: a flat blue disc with green coins on it | On the farm (layout `pond@2.50,-16.00`, now at x 1.7, z -18.2), passed daily | `world.gd:446` `build_pond` | One GLB: stone or earth rim, reeds, lily pads, as a ring around an open middle; keep the water code-drawn (G-B4 gives it depth). Must stay one node so god mode picks it up |
| 3 | **Town party set**: banner on two poles, bunting, bulb strings, balloons, poles in half barrels, mirror ball, two-tier cake | `89_party_ball.png`, `89_party_dressed.png` | Every 10th day after Act 1 (`data/town_events.json` `every` 10), evening | `town_events.gd:462` `_build`, `:554` `_pole`, `:634` `_bulbs`, `:717` `_mirror_ball`, `:870` `_table` | Banner: cloth with a blank band where `banner_text` is lettered by code (or two parts: cloth + a `sign_face` quad). Mirror ball: a sphere, origin at the chain's top; the code spins node `Ball` and keeps its `Dots` decal and `Wash` light. Cake: two tiers on a board, 40 cm, origin at its base (the code sits it on the table's runner) |
| 4 | **Barista kit**: grinder, drip brewer with filter and red button, glass pot | code only (no recent `62_barista_*`) | Every shift at the café, **in first person at arm's length** | `barista.gd:447` `_ensure_kit` | Three GLBs at real size (grinder 12 x 16 x 14 cm). The code shakes the grinder node, and fills the pot by scaling a cylinder from the pot's floor (`barista.gd` about line 487): suggested [opinion]: the pot's glass a separate see-through material with an empty inside, origin at its floor, so the code's coffee cylinder shows through |
| 5 | **Hamlet buildings**: cottages, Hexwood's leaning tower, adobes, desert tents, Larkhill's windmill | `79_hamlet_*.png` in `standins.jpg`: boxes with the house's plaster, timber and stone maps (`hamlets.gd:273` uses `HouseSkin`), prism roofs | Four hamlets, each found once and revisited for the keeper's daily sale; Act 3 and 4 story sends her to Hexwood and Rimefall | `hamlets.gd:236` `_building`, `:273` `_cottage`, `:324` `_tower`, `:341` `_adobe`, `:364` `_tent`, `:378` `_windmill` | One GLB per kind with its footprint near the data's `w`, `d`, `h` (`data/hamlets.json` buildings rows), origin centre-bottom, door on +Z. Windmill: the sails as a separate node named **`Sails`**, pivot at the hub (the code turns it, `hamlets.gd:387, 734`). Light bake on each |
| 6 | **Hamlet props**: cauldron (green fire), toadstools, ice pond, snowman, firepit, oasis pool | same sheet: the ice pond is a pale disc on blank white | as above | `hamlets.gd:407` `_prop` (cauldron `:413`, toadstools `:436`, snowman `:460`, ice_pond `:472`, firepit `:477`, pool `:489`) | Cauldron: about 60 cm, origin at its feet; it is hidden from the Hollow and shown by the Spirit's throne (`CauldronSpot`, `winter_spirit.gd`). Suggested [opinion]: the brew's surface as its own material so the green glow can stay code |
| 7 | **Explore huts**: 5 beach huts, stilt hut, dune ruin, 2 bothies, standing stones, snow cairn (`data/explore.json` huts, 11) | code only | Found once each; the chests beside them pull her back | `explore.gd:290` `_build_hut` (flat colours, `_mat()`; no maps) | One GLB per kind (6 kinds), origin centre-bottom, door on +Z; the chest spot is worked out per kind (`explore.gd:223`), so keep the footprint near today's |
| 8 | **Bonfire stones and logs** | `64_bonfire_night.png`, `64_bonfire_wide.png` | Any night she lights one; five at a party (`data/town_events.json` `fires`) | `bonfire.gd:263` class `Fire` | A ring of stones and a log tepee as one GLB, 1.4 m across; the flame sheets, sparks and light stay code (they're good) |
| 9 | **Crabs** | code only | Saltmeadow Beach | `crabs.gd:42-67` (spheres and boxes) | A tiny rigged crab with Idle and Walk (the code moves and buries them), or a static one the code bobs |
| 10 | **Companies' three stand-in buildings** (restaurant on the office, clothing store on the Yarn Barn, ice-cream parlour on the bakery), the partition wall and doorway, the town hall's name board | `95_town_kind_restaurant.png`, `95_town_kind_icecream.png`, `95_town_naming.png` | Acts 2 to 4, on her own streets | `data/companies.json` kinds; `catalog.gd:537` `_partition`; `town_growth.gd:1049` `_hall_sign` | Walk-in buildings in parts like the shops: `base`, `wall_<side>` and `wall_<side>_low`, `door` hinged on its left jamb, `roof` (`scripts/interiors.gd` uses those names), plus an `interiors.json` entry; surfaces named for `BuildingSkin` (`suburb_brick`, `*_roof_*`, `*_trim`) |
| 11 | **Wildlife stand-ins** (11 species) | `wild.jpg` shows the base models; the tinted ones are code only | In the Field Guide and the catch list from Act 2 | `data/wildlife.json` `stand_in` + `tint` + `model_scale`: nutria, muskrat, otter (beaver, mink); desert hare, fennec, jackal, sand cat (rabbit, fox, coyote, lynx); angora goat, alpaca, vicuna (sheep: `mohair_goat` `"model": "res://assets/props/sheep_woolly.glb"`, although AGENTS.md says it borrows the cashmere goat since 1 Dec [read]); sea otter (mink) | Same as the Tripo/Hyper3D animals: one animal in a side view, then `tripo_split.py` + `tripo_build.py` (Idle, Walk, Run with STRIDE into `data/wildlife.json`), and a `_shorn` twin. 4 groups of 3; alpaca and vicuna first (the downs' sheep stand-ins are the most obvious) |
| 12 | **Quest and finale props**: the Everlamb (tinted sheep, `finale.gd:733`), six coloured curios (tinted animals, `data/quests.json`), Gran's bell (none drawn; `quests.gd:203` ring of light), Brenda's jar and the flour marks (`quests.gd:40-41`), the loose floorboard (`finale.gd:686`), Gran's evergreen needles, the God Sweater (a flag) | `99_finale_lamb.png`, `99_quests_curio.png` | Once each, but they are the story's climaxes | as listed | Everlamb: a small rigged lamb like the sheep, Idle and Walk. Bell: a 15 cm hand bell for her right fist. Floorboard: one plank 1.2 m with a lifted end. Jar: 25 cm |
| 13 | Missing scenery, **drawn as nothing**: cattails, lily pads, snag tree, toadstools, fern, dead bush | n/a | 542 placements in the swamp and Deep Mire, 50 in the dunes skip silently (`data/regions.json` swamp extra and deep_mire, dunes scatter) [arithmetic] | `regions.gd` scatter | Single-mesh GLBs in `assets/props` under exactly those names, under 2k tris each (they are scattered by the hundred; see section 7) |
| 14 | Knitted hat and mittens | switched off (`Knitwear.on` false) | none until made | `knitwear.gd` `_build()` | A beanie and a mitten pair fitted to Nora's head and hand bones (the memory "no code-built wearables" applies) |

Ranks: rows 1 to 4 and 13 SHOULD FIX (seen daily, in first person, or drawing nothing; needs Alex for the models,
S of agent work each to wire in); rows 5 to 7 and 10 to 12 SHOULD FIX before the far lands and Acts 2 to 4 are
shown to players (needs Alex); rows 8, 9 and 14 NICE TO HAVE.

Not stand-ins, and fine as code: the chimneys (`main.gd:13724`, fieldstone with the house's stone map), Nora's house
and her built rooms (boxes skinned with `HouseSkin`, `main.gd:1351, 1551`), the fire and candle shaders, the stairs
(`stair_parts.gd`, built 6 Dec from a ChatGPT plank sheet).

---

## 3. Texture gaps

All [measured] from `inv_props.tsv` / `inv_chars.tsv` (via `assets_work/slice.py`, output `slice_out.txt`) unless
tagged. 277 props.

### 3a. Models with no colour map or no normal map

- **People: no normal maps at all** (section 1a). Hyper3D exports come with one; both import tools throw it away
  (`obj_to_glb.py` docstring: "the export's normal, roughness and metallic maps are left behind"; `import_hyper3d.py`
  step 4 packs only the base colour). Keeping it is pipeline work (M) plus re-running each Hyper3D character. Biggest
  fidelity gain per hour on screen [opinion]: faces, knit and denim are what the camera sees most in scenes.
- **No colour map (flat material colours), 11 props**: `coffee_table` (Codex-made, 11 Nov), `milk_churn` (the 9 Nov
  palette test prop from `tools/import_asset.py`),
  `plant` (the house plant: 5 flat materials), `toilet`, `toy_blocks`, `toy_box`, `door_interior`, `sliding_door`
  (Marcus's house), `wall_shelf`, `chandelier_crystal`, `chandelier_lantern`. The plant and coffee table are in Nora's
  starting house.
- **No normal map, 36 props**, among them every Marcus prop above plus `bathroom_vanity`, `bathtub`, `crt_tv`,
  `fridge_90s`, `garage_shelf`, the toys, the five paintings, `pinball_machine`, `gran_bed` (her starting bed: catalogue `bed`),
  `maplewood_bus` (the opening shot), the cozy lamps, `cactus_trio`, `pedestal_table`, `chandelier_brass`.

Ranks: people's normal maps SHOULD FIX (M, plus Alex's exports); the 11 flat props NICE TO HAVE (S each).

### 3b. 64 to 256 px maps on things that are big or seen up close

| Prop | Tris | Largest map | Why it matters |
|---|---|---|---|
| `tree_spruce` | 2.7k | 256 | the commonest tree: about 408 placed (150 mountains + 150 Gloamwood + 64 Frostfell + 10 downs + 34 layout) [arithmetic] |
| `fence_post`, `fence_rails`, `fence_section` | 0.6 to 1.8k | 256 | every pen she builds, the sandbox pen, Larkhill; the endgame target is 10 pens (`stress_loaded.txt`) |
| `cafe_bookshelf`, `cafe_counter`, `cafe_table`, `candle` | 1.7 to 11.9k | 256 | the café is "the main hangout"; seven bookshelves, dozens of candles; the barista view is first person |
| `hay_bale`, `daisy_crate` | 10.8k, 14.1k | 256 | heavy meshes with tiny maps: detail spent in the wrong place |
| `yarn_basket`, `yarn_balls` | 21.4k, 20.4k | 256, **128** | the knitting game's props, 20k triangles under a 128 px map |
| `flowers_*` (4), `tuft_*` (3) | 48 to 1.1k | **64** | thousands placed (tufts 448 + 327 + 297 + 117 in the layout alone); they read as colour, so 64 px is defensible for tufts, not for the flower heads |
| the 5 chandeliers | 9.7k to 12.9k | 256 or none | hung at eye level in first person |
| crops `turnip_0/1` | 1.2k, 2.6k | 256 | in the beds every day |

NICE TO HAVE, S per asset (re-bake at 512 to 1024 px), except the spruce and fences, which ride on section 4.
Total texture weight is not the problem (G-RF4 is: 1,808 of 1,877 imports are lossless). Raising these to
512 to 1024 px costs a few MB of video memory once compressed [estimate].

The five knitted house pieces of 10 Dec (`knit_rug`, `knit_rug_round`, `knit_blanket`, `knit_cushion`,
`knit_tapestry`): 2.4k to 4.1k triangles, colour and normal maps at 400 to 704 px, no light bake [measured,
`inventory.py`]. Fine for their size; add them to the bake (`99_knithome_room.png`, `99_knithome_sofa.png`: the rug
reads well). NICE TO HAVE, S.

### 3c. Static props without the Cycles light bake

153 of 277 have none (G-A10 covers why it matters below High). The ones with the most screen area, in order
[opinion]: the four walk-in shops (`building_shop`, `building_bakery`, `building_office`, `building_homegoods`),
the café's `cafe_bookshelf`, `cafe_counter`, `espresso_bar`, `cafe_table`; rocks (`rock_single` 306, `rock_cluster`
171, `rock_boulder` 95 placed [arithmetic, from `data/regions.json` and `data/world_layout.json`]); Marcus's Tripo
furniture (`bed_double`, `bunk_bed`, `crib`, `sofa_grey`, `tv_armoire`, `christmas_tree`); `maplewood_bus`,
`welcome_sign`, `winter_throne`, `chest_closed`/`chest_open`. Trees and tufts are scattered MultiMeshes and use the
foliage shaders, so leave them out. Size: M of machine time (`art/world_assets/light_bake/build.py -- <ids>`).

### 3d. Big surfaces drawn flat or procedural [read; looks per `world.jpg` and G section 3]

| Surface | How it is drawn | Picture | Verdict / fix |
|---|---|---|---|
| Farm lawn, meadows, downs, swamp, Gloamwood ground | `ground.gdshader`, `region_ground.gdshader`: colour and noise, a mask texture only | `49_world_downs.png`: smooth lime green | G-A5: one painted colour + normal pair per ground kind |
| Dunes and beach sand | same, sand colour | `49_world_dunes.png`: flat cream | G-A5 (sand ripples) |
| Snow (Frostfell, Rimefall, winter overlay) | `snow.gdshaderinc` colour | `49_world_frostfell.png`: blank white | G-A11 |
| Painted roads: dirt, gravel, pavement, sidewalk; Bretton Oaks asphalt | `painted_roads.gdshaderinc`: procedural per surface, the road map is only a mask | `49_world_meadow.png`: asphalt reads well; dirt paths are soft smears (`63_perf_woods_day.png`) | textures for dirt and gravel at least (S to M) |
| Cobbles | `assets/textures/cobblestone.png` + normal | `63_perf_town_day.png` | good: the bar the rest should reach |
| Water: pond, swamp pools, fountain, Sunwell pool, Rimefall ice | `water.gdshader`, flat | flat discs | G-B4 |
| Mountains behind the foothills | `regions.gd:628` one heightfield, **vertex colours only** (`regions.gd` about line 693 `vertex_color_use_as_albedo`) | `49_world_range.png`: grey streaks into a white void | a rock + snow triplanar pair (M), or G-B7's backdrop |
| Explore huts | flat `_mat()` colours, no maps (`explore.gd:290`) | code only | they want models (section 2 row 7) |
| Marcus's house walls and ceilings | flat paint | `67_walkin_living.png`: cream boxes, flat grey carpet | G-B8 (painted plaster with a normal, skirting) |
| Nora's house, built rooms, hamlet cottages | boxes skinned with the house maps (`HouseSkin`) | `46_house.png`, `79_hamlet_*` | good |
| Interior floors | `Planks` atlases, carpet and tile maps | `46_house.png`, `67_walkin_*` | good, except the first-person ceiling plaster scale (G section 3, `52_fps_indoors.png`) |

---

## 4. The oldest assets still in use

76 of 277 props were added on 9 to 11 Nov, the first three days (`slice_out.txt` "by date added"). Date alone says
little: the approved park bench, the barn and the fountain are from 11 Nov too. Below, ranked by **instances placed
x size on screen** [arithmetic from `data/regions.json` scatter counts and `data/world_layout.json` `scenery`; screen
judgement opinion]. Pictures: `63_perf_farm_day.png`, `world.jpg`, `cast.jpg`.

| Asset (added, how made) | Placed | Tris / map | Beside the newer assets [opinion] |
|---|---|---|---|
| `tree_spruce` (11 Nov, script-built `art/world_assets/trees`) | about 408 | 2.7k / **256 px** | Reads well as a stylised cone from above (`49_world_range.png`); blurry in first person and the photo camera |
| `tree_maple_autumn`, `tree_maple_green` (11 Nov, script-built) | about 234 and 225 (the layout's lists replace the farm's and meadow's scatter) | 2.3k, 2.0k / 512 px | The town's and farm's look; their crowns turn to speckle behind the see-through effect (G-RF1). Next to Alex's Tripo `tree_maple_red`/`tree_oak` they look like a different game |
| Rocks `rock_single`, `rock_cluster`, `rock_boulder` (11 Nov, script-built) | 306, 171, 95 | 2.5 to 9k / 1024 px, no bake | Grey lumps with no contact shading (`63_perf_farm_day.png` top left); good maps, missing the bake |
| Bushes `bush_round`/`tall`/`berry`/`autumn` and `hedge` (11 Nov) | about 122, 97, 64, 11; hedges 60 + layout | 720 to 1.9k / 512 px | The hedge row on the farm is a lumpy green tube (`63_perf_farm_day.png` left) |
| `dirt_plot` (11 Nov) | every crop bed, on the farm all game | 3.8k / 512 | Flat red-brown boxes with a lime rim (`63_perf_farm_day.png` right): the most "prototype" thing on the farm |
| Crop stages `crop_turnip_0..3`, `crop_pumpkin_0..3` (11 Nov) | in the beds; the eight newer crops borrow turnip stages 0 and 1 (`Plot.crop_model_for`) | 0.8 to 6.8k / 256 to 512 | Fine; the 256 px seedlings are what every bed shows for days |
| Fences `fence_post`, `fence_rails`, `fence_section`, `fence_picket` (11 Nov) | every pen (endgame: 10 pens, 400 edges, `stress_loaded.txt`); 25 picket in the layout | 0.6 to 1.8k / **256 px** | Will cover a big share of a late farm |
| Flowers (4) and tufts (3) (11 Nov) | thousands (tufts alone 1,189 in the layout) | 48 to 1.1k / **64 px** | Fine as colour from above; the flower heads are 64 px blobs up close |
| `lamp_post` (11 Nov) | 15 in the layout + town + Bretton Oaks | 0.9k / 512 | Eye level in first person at night |
| Nora's starting house: `plant` x2 (no colour map), `coffee_table` (Codex-made, no colour map), `gran_bed` (no normal) | seen from minute one (`data/world_layout.json` `house`) | 2.8 to 5.1k | Read fine from above; flat up close |
| `milk_churn` (9 Nov, the palette test prop from `tools/import_asset.py`, no colour map, 256 px bake) | Farm tab only (not in the starting house) | 2.5k | The oldest file in the game; low screen time |
| `maplewood_bus` (11 Nov) | the opening shot | 8.4k / 1024, no normal, no bake | The first thing a player sees |
| `market_stall` (11 Nov, Codex, joined with `tools/join_meshes.py`) | the square, daily | 13k / 1254 px, **8.7 MB** | Looks good (`51_cast_rosa_stall.png`); only heavy |

Not old in look: the barn, the four shops and the café (skinned at run time by `BuildingSkin`), the fountain,
benches, trash can, cobbles. `sheep_woolly`/`sheared` (11 Nov, Tripo) look right but are heavy (section 7).

### The ten replacements that lift the most screen area [opinion, ordered]

1. **`tree_maple_autumn` + `tree_maple_green`**: a matched pair, **about 5k triangles each with an import LOD**,
   1024 px. Not more: every tree swapped for the 8k sapling took the woods to about 46 fps from 60, and the detailed
   Tripo trees took the farm to 3 fps (AGENTS.md, measured 1 Dec). **No layered "pancake" maple** (memory
   "No layered maple tree").
2. **`tree_spruce`**: same budget; it is the most numerous tree.
3. **`dirt_plot`**: a tilled bed with a wooden edge (S; kiln from a ChatGPT sheet).
4. **Bushes and the hedge**: four bushes and a clipped hedge, 1 to 2k each.
5. **Fence set** (post, rails, gate, picket) at 1024 px: the endgame farm is fences.
6. **The swamp and dune plants that draw nothing** (section 2 row 13): 592 placements waiting.
7. **Rocks**: keep the shapes, run the light bake (`light_bake/build.py -- rock_single rock_cluster rock_boulder`, S);
   the scattered MultiMeshes keep the GLB's own materials (`nature.gd:70, 94`), so the bake would show.
8. **Nora's starting room**: `plant`, `coffee_table`, `gran_bed` remade with maps (S each); `milk_churn` when convenient.
9. **Crop seedlings**: a stage 0/1 per crop or at least 1024 px turnip seedlings.
10. **`lamp_post`** and **`maplewood_bus`** (first impression, and night light).

The ground itself (G-A5) beats all ten for screen area; it is a texture job, not a model.

---

## 5. Style consistency: where the sources clash

All [read] from the pictures named, judgement [opinion]. SHOULD FIX through sections 1 and 4; no separate work.

| Clash | Pictures | Note |
|---|---|---|
| Tripo people beside Hyper3D people: flat orange skin and clay-lump hair against natural skin and sculpted strands | `portraits.jpg` (Wren and Gary vs Nora and Lars), `fits.jpg`, `faces.jpg` (`47_face_wren` vs `55_fit_lars`) | The main reason the cast looks uneven; section 1 |
| Cartoon proportions: the 10 Dec townsfolk have short legs and big heads (hips 0.62 to 0.72 m against Rowan's 0.87, `rig_sculpt.py --hips` note) beside realistic-proportion Nora and Lars | `tfview/sheet.jpg` vs `55_fit_lars.png` | Pick one body style and give it to the Hyper3D prompt every time [opinion] |
| Detailed Hyper3D keepers in front of box-built hamlets | `79_hamlet_keeper_hexwood.png`, `79_hamlet_keeper_rimefall.png`, `79_hamlet_rimefall.png` | Thistle and the Spirit are the best-modelled people; their homes are boxes and a pale disc |
| Hand-placed Tripo trees (39k to 115k triangles, Tripo's own maps) beside the script-built 2k trees | layout: 6 `tree_maple_red`, 3 `tree_oak`, 11 `tree_fir` among 500 script-built maples | Also a frame-rate issue (section 7) |
| Saturated Tripo props in a muted world: the gold-and-orange chest, the candy-orange palm trunks | `59_wild_sable.png` (chest), `49_world_beach.png` | Style guide asks for muted colour (G section 4) |
| Marcus's house: Tripo furniture (`sofa_grey`, `tv_armoire`) beside script-built white 90s kitchen boxes and flat cream walls | `67_walkin_living.png` | G-B8 for the walls; the 90s kitchen pieces have no normal maps |
| Three furniture families in one catalogue: script-built cozy set (256 px, pastel flat, many no normal), Tripo decor (1024 px textured), fun decor (Tripo, 1024 px) | `84_cozy_catalog.png`, `interiors.jpg` | They sit side by side in one room; the cozy set looks plastic next to the Tripo set [opinion] |
| The café: everything one orange (G section 3) | `56_cafe_inside.png` | Also 44 candles at 9.2k triangles each (section 7) |

---

## 6. The shop

### 6a. What is for sale now [read]

`data/furniture.json`: 205 entries; 188 are on sale with a tab: Living 93, Bed & Study 32, Garden 25, Kitchen 22, Crafts
10, Farm 6 (one more Kitchen entry has a tab but no `shop`; 16 are shop fittings with no tab). At run time Build & Buy adds every world-editor model as `w_<kind>`
(Garden & Nature, Shop & Town), the Buildings tab (starter house, farm, barn, companies) and the Town tab
(`build_plus.gd register()`, `buildings.gd`, `town_growth.gd`), so the shop is bigger than the file. Two entries
have no model and are code-built: `rug_round`, `flower_pot`. 41 can be recoloured, 15 give light.

### 6b. Gaps for a massive house and a 100-animal farm [read the lists; opinion on what matters]

- **Bathroom**: 4 pieces (toilet, vanity, bathtub, clawfoot bath), Marcus's 90s set. No shower, towel rail, mirror
  cabinet, bath mat, laundry.
- **Kitchen**: Gran's one-piece `kitchen` and Marcus's white 90s units. No farmhouse range, matching counters and
  corner piece, island, fridge in the cottage style, pantry shelves, pot rack, sink unit.
- **Windows and walls**: no curtains or blinds at all; 5 paintings, 2 prints, 3 mirrors, 2 wall shelves.
- **Grand-house pieces**: one fireplace kind; no piano, grandfather clock, console table, hall bench, window seat,
  big dining set (one table), library ladder.
- **Crafts (her trade)**: 10 pieces. No loom, yarn swift and ball winder, dye pots, sweater mannequin, knitting
  display wall.
- **Garden/yard**: no patio table and chairs, porch swing, pergola or gazebo, greenhouse, raised planters, outdoor
  string lights or path lights (only the lamp post), well, dog house.
- **Farm (6 pieces) for 100 animals**: no water trough, feeder, hay rack, animal shelter or lean-to, gate arch, coop.

SHOULD FIX for the endgame Alex describes (a massive house, 100 animals); needs Alex.

### 6c. Shopping list, in priority order (about thirty)

What the game needs from every model (README "Adding content without code", `data/furniture.json` `_about`, and how
the existing ones are made):
- **One GLB**, real size in metres, **facing +Z**, **origin on the floor at the middle of its footprint**. Wall pieces
  (paintings, shelves, curtains): origin at the back face, centred, with `hang` (metres above the floor) in its entry.
  Ceiling pieces: origin at the top of the ceiling cap, hanging down (the chandeliers).
- **Recolourable parts as their own materials** named `<id>_<part>` (`<id>_fabric`, `<id>_paint`, `<id>_shade`), listed
  in `colors` with a palette (`fabric`, `shade`, `soft`, `velvet`, `glaze`, `lacquer`, `wicker`, ...).
- **Lights**: a `light` [x, y, z] in the piece's own space where the bulb is (a warm shadowless omni); any glowing
  part a material named `*_glow`. **Candles**: `candles` spots.
- **Surfaces**: `surface: true` (+ `surface_h`) if things stand on it; `tabletop: true` if it stands on a table.
- **Textures**: a colour map and a normal map, 1024 px for anything at chair height or bigger, 512 for small things.
  Then the light bake (`art/world_assets/light_bake/build.py -- <id>`, and add the id to `Lighting.BAKED`).
- **Budget**: under 10k triangles (most current pieces are 1 to 10k); under 3k for anything placed many times.
- **No catalogue picture needed**: the game renders the card from the model (`hud.gd:1569 render_thumbnails`).
- Entry: `name`, `price`, `size` [w, d], `height`, `where` (in/out/any), `shop` (indoors/yard), `cat`, `model`.

| # | Piece | Tab | Special |
|---|---|---|---|
| 1 | Curtains, two sizes (window and patio) | Living | wall piece, `hang`; `curtain_fabric` recolour |
| 2 | Farmhouse range cooker | Kitchen | `surface`, `light` in the oven window optional |
| 3 | Kitchen counter run: straight, corner, sink unit, tall pantry | Kitchen | matching set, `surface`; `paint` recolour |
| 4 | Kitchen island with stools | Kitchen | `surface` |
| 5 | Cottage fridge | Kitchen | `paint` recolour |
| 6 | Large dining table (8 seats) + two chair styles | Kitchen | `surface`, `fabric` on the chairs |
| 7 | Walk-in shower | Bed & Study | glass as its own material |
| 8 | Towel rail + towels, bath mat, mirror cabinet | Bed & Study | wall pieces `hang` |
| 9 | Washing machine and laundry basket | Bed & Study | |
| 10 | Upright piano | Living | |
| 11 | Grandfather clock | Living | pendulum as its own node if it should swing (code work) |
| 12 | Console table, hall bench, umbrella stand | Living | `surface` on the console |
| 13 | Window seat with cushions | Living | `fabric` |
| 14 | Second and third fireplace (a brick one, a grand stone one) | Living | `candles` on the mantel. Code work (S): the chimney and fire only follow `item_id == "fireplace"` (`main.gd` `_update_chimneys`, about line 1723; fire from `Catalog.build`), so a new fireplace id needs adding there |
| 15 | Large rugs, 3 x 4 m, three patterns | Living | `flat: true`, very thin |
| 16 | Four-poster bed | Bed & Study | `fabric` |
| 17 | Floor loom | Crafts | the most on-theme piece missing |
| 18 | Yarn swift and ball winder | Crafts | `tabletop: true` |
| 19 | Dye pots on a stove | Crafts | `light` under the pot |
| 20 | Dress-form mannequin | Crafts | a sweater on it would need code |
| 21 | Patio table and four chairs | Garden | `where: out`, `fabric` cushions |
| 22 | Porch swing | Garden | |
| 23 | Pergola / gazebo | Garden | big (3 x 3 m), light bake |
| 24 | Greenhouse | Garden | glass as its own material |
| 25 | Raised planter beds | Garden | |
| 26 | Path lights and outdoor string lights | Garden | `light` |
| 27 | Water trough | Farm | |
| 28 | Feed trough / hay rack | Farm | |
| 29 | Animal lean-to shelter | Farm | big, light bake |
| 30 | Dog house (12 dogs) | Farm | |

Size: "needs Alex" for the models; S per piece of agent work to import, add the entry and bake.

---

## 7. Triangles, memory and files that could go

### 7a. Red flags [arithmetic unless marked]

| What | Numbers | Why it matters | Fix |
|---|---|---|---|
| **Penned animals** (SHOULD FIX, L) | 30k triangles each, and each `WildAnimal` loads the furry and shorn model (2 x 30k); penned ones are never culled (`tech.md`, `wildlife.gd:232-234`). Stress run: 25 -> 100 penned animals took primitives from about 1.06M to 2.0M at Medium [measured, `stress_loaded.txt`, loaded machine] | Alex's endgame is 100 animals | Re-run `tripo_build.py` at about 8k, plus an import LOD (L, machine time); open since 26 Nov |
| **Birds** (SHOULD FIX, S to M) | sparrow 32k, robin 32k, gull 40k, in flocks | A sparrow should be under 2k | re-bake at 2k (S to M) |
| **Dogs** (NICE TO HAVE, M) | `dog.glb` 57.5k; 12 dogs = 690k | Endgame pack | 15k version (M) |
| **People with eyes** (SHOULD FIX, M) | 30k body + about 20k of eye, lid and lash geometry = 48k to 58k each (`inv_chars.tsv`: barbara 30.0k -> 50.5k) | 20 grannies + 20 kids + 25 town people = 65 x 50k = 3.25M if all were near | add_eyes' eyeballs and lids are dense spheres: 2k would do [opinion]; or decimate bodies to 15k (open since 26 Nov) |
| **Hand-placed detailed trees** (SHOULD FIX, needs Alex; cost in this layout unmeasured) | 6 `tree_maple_red` (115k) + 3 `tree_oak` (78k) + 11 `tree_fir` (38.6k) in the layout = **1,352,051 triangles**, about as much as the whole farm view (1.6M triangles a frame, measured 1 Dec, AGENTS.md) | Godot's import LOD gave them no relief (AGENTS.md) | Make 8k versions (AGENTS.md already says so) or remove them from the layout (needs Alex: it is his layout) |
| **Café candles** (SHOULD FIX, S) | 44 candles in the café (its pieces' `candles` lists and loose `candle` pieces, `data/interiors.json`) x 9,230 triangles = **406k triangles of candle** | The café draws about 2.06M primitives at Medium (`perf_levels.txt` cafe_day), so the candles could be about a fifth of it [arithmetic, rough: all in view from above] | `candle.glb` is a pillar with drips fused in by a voxel remesh (AGENTS.md); decimate it to under 1k in `art/world_assets/cafe_props/build.py` (S) |
| Heavy small props | `yarn_basket` 21k, `yarn_balls` 20k (in her starting room), `storage_crate` 19k, `daisy_crate` 14k, `hay_bale` 10.8k, `lantern` 11k | detail under 128 to 512 px maps | thin to 3 to 5k when next touched |
| Buildings | `building_cafe` 74k, `building_mayor` 51k, 4096 px maps, 15.6 and 16.8 MB | fine as single instances; a town of hers holds up to 8 companies, any of them cafés (`data/companies.json` `max` 8) | watch |

Total: 277 props = 2.06M triangles and 315 MB of GLB [measured, `slice_out.txt`]; `assets/` is 1.1 GB, `assets/props`
547 MB, `.godot/imported` 1.2 GB [measured, `du`]. G-RF4 (lossless textures) is the bigger memory win.

### 7b. Files nothing in the game loads [read: grep of `scripts/`, `data/`, `project.godot`]

There is no `export_presets.cfg`, so an export would take everything in `assets/`.

| Bucket | Files | Size | Safe to move out of `assets/`? |
|---|---|---|---|
| A. Never loaded by the game: the procedural, TripoSR and sculpt Noras and the procedural Rowan, with their textures (`nora.glb`, `nora_sculpt.glb`, `nora_tsr.glb`, `rowan.glb`, `nora_*.png`, `rowan_*.png`) | 22 | 22.7 MB | Mostly. `data/characters.json` names them under `model_procedural`, `model_triposr`, `model_sculpt`, keys no script reads. **But `tools/add_grip.py:318-325` reads `assets/nora.glb` for the knitting swatch texture**: move it with a path change there, or keep it. `rig_sculpt.py` starts from the `.blend` in `tools/character_build` [read: grep of `tools/` and `art/` `*.py`] |
| B. Fallback only: the eye-less `*_tripo.glb` / `*_hyper.glb` and their albedo PNGs, loaded only if the `_eyes` model is missing (`body.gd:77`, `model_painted_eyes`) | 76 | 207 MB | Yes, once each `_eyes` model is confirmed present (no `tools/` or `art/` script names an eye-less `*_tripo.glb`/`*_hyper.glb` path [read]; the eye, sweater and grip tools work from the `.blend` files). **Except** `tf_theo_hyper.glb` (live: Theo has no eyes model) and `nora_tripo.glb` (loaded by `acts_check.gd:185` and the SitKnit source in the retarget commands) |
| C. Retired `_eyes` models: `nora_tripo`, `barbara_tripo`, `lars_tripo`, `giorgio_tripo` (`model_tripo` keys) and `tf_dev/hank/marcus/theo_tripo` (replaced 10 Dec) | 39 | 34.8 MB | Yes; `model_tripo` is read by no script. Keep them in `art/` or git history in case Alex wants a look back |

So about **264 MB** (A + B + C, less `nora.glb`'s 3 MB if kept) of the 399 MB of top-level `assets/` files are not part of the running game
[measured, sizes from `os.path.getsize`]. Moving them to `art/` (or adding an export exclude filter) is S. Also note
`tech.md`: Lars's and Giorgio's retired Mixamo-rigged GLBs in a public repo touch Mixamo's terms.
