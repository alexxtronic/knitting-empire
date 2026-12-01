# Knitting Empire

A cozy life-sim prototype built in Godot 4. Raise sheep, knit sweaters, grow crops, decorate your house, make friends in the town of Maple Grove and buy property to rent out.

![Rowan and Nora](tools/character_build/lineup.png)

## Play

1. Install [Godot 4.7+](https://godotengine.org/download) into `/Applications`.
2. Double-click `Play.command`, or run these two (the first imports any model or texture that changed since the last import, which starting the game alone never does):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
```

```bash
open -n -a /Applications/Godot.app --args --path .
```

Controls:
- Click the floor to walk. Hold the button down and she keeps walking toward the mouse until you let go.
- The map in the top right corner, under the coins, shows the land round you. Click it to walk there. The mouse wheel or its + and - buttons zoom it.
- M opens the whole map, full screen, north up: the land she has explored (the rest under fog), the names of the lands she has been to, the town's buildings, her house, the barn, Bretton Oaks and the hidden hamlets she has found. Click it to walk there, use the wheel to zoom and drag to look round; M or Esc closes it.
- Click objects and people to open a ring of actions round them. Click an option, or press its number (1 to 9).
- WASD or the arrow keys pan the camera.
- Q and E rotate the camera, and the scroll wheel or a trackpad pinch zooms.
- Space or the lock button locks the camera to your character.
- C toggles the walls.
- B toggles Build mode. In Build mode, R rotates a piece, X sells it and Esc cancels. Its Walls row builds onto her house a wall at a time (a closed room gets a floor and roof and joins the house), and on a plot bought from Gary at Willow Homes a new house. A piece she holds can be bought in another colour.
- P (or Menu > Cinematic camera) turns on cinematic mode, a free camera that leaves Nora where she is and stops the clock. WASD flies, the mouse looks round (the arrow keys or a two-finger swipe also work), E or Space climbs, Q or C sinks, Shift goes faster, Alt slower, and the scroll wheel sets the cruising speed. It goes right down to the grass and up to 300 m. F, Enter or a click takes a photo, H hides the hint, and Esc or P goes back to Nora. Photos are saved as PNGs in Godot's user folder (`user://photos/`), named by the date and the time in the game, and **Menu > Photo album** shows them as thumbnails, full size, and lets you delete them.
- V (or Menu > First person) plays in first person, through Nora's eyes. The mouse looks round (the arrow keys or a two-finger swipe also work), WASD walks her the way she looks, S steps back and Shift jogs. Look down and you see her own arms, hands, legs and feet. A click or E uses what's under the dot in the middle of the screen, with the same ring of actions as clicking it from above. Indoors there's a ceiling over her: every building's roof stays on in first person, while from above it lifts off whenever she's inside (and, for her house and the cottage, while you're building or placing furniture). V or Esc goes back to the overhead camera, and so does a story scene, bed, the knitting game, a chat, building mode, the dog (Tab) or the cinematic camera (P).

The game opens on a title screen (Continue, New Game, Settings, Quit) over the farm. **Settings** (also behind the Menu button, or Esc) has the picture quality, music and sound volumes, full screen, and switches for the frame counter and the on-screen camera buttons, all kept per computer in `user://settings.cfg`.

## What's in it

- **Act 1: Cast On.** A new game opens on the story. Nora steps off the last bus in the rain, running from something she won't name, and walks up to the Welcome to Maple Grove sign. The rain stops, the arrival music swells, and the camera takes in the town (Giorgio at his bakery stall, Barbara the postwoman on her round) before coming back to her: "I think I'm going to like it here." Wren the mayor, brisk and plainly stressed, gives her a ten-minute tour (Steve, Rosa, Giorgio, Gary and Sabrina) and leaves her at Gran's door. Gran is in Florida for her health, staying with her sister, and Nora looks after the farm while she's away. Inside, Gran's note on the coffee table goes into her bag, with 100 coins and a request: a little rent in Gran's tin each week (20c every 7 days, `data/economy.json` "story"). She buys yarn from Rosa at the Yarn Barn, knits her first sweater in the rocking chair (the first memory thread, a sepia flashback to the navy sweater her ex threw away), then follows the bleating to two stray sheep by the pond, where she meets Rowan. To keep them she buys wood from Steve at Builder's Delight (10 for 30c), builds a pen panel by panel (**F**, or the Build pen button: click to lay a panel for 1 wood, right-click or the Take up button to take one up for all its wood back, Ctrl/Cmd+Z or Undo to take back the last piece, drag to lay a run) and crafts a gate (**G**: 2 wood, `data/recipes.json`), then herds the strays in: they shy away from her. She sells the sweater to Rosa at the market stall, who gives her wool on credit, and ends the day on the porch with a voicemail from Max and Rowan's lantern. Choices set flags and relationship stats for later. Memories and notes go into the **Journal** (Menu, or Esc). Old saves skip it; start a **New Game** to see it. The farm part is `scripts/homestead.gd`. A recording of the old opening is in [`docs/opening.mp4`](docs/opening.mp4).
- **Home and farm:** a house you can expand, furniture to place, sheep to shear, crops to plant, water and harvest, and a mailbox for the post (it ships sweaters too, once she owns a computer).
- **Maple Grove:**
  - villagers with friendship hearts, gifts and dialogue (the cast Alex set on 2026-11-12, `data/villagers.json`):
    - **Rosa** Marchetti: the Yarn Barn (wool, sheep, and she buys sweaters), and the market stall on mornings (8 to 12)
    - **Gary**: the estate agent at Willow Homes, a snarky pretty boy. He calls at the farm on her second day to pitch three plots of land she can't afford (Eastfield Acres, Greyspine Hollow, Saltmeadow Point: `data/economy.json` "land", `data/scenes/town.scene`), then every two weeks to pitch trading up. Buying land isn't in yet
    - **Giorgio**: the baker at Heart Bakery, fatherly, kind, running from something
    - **Sabrina**: the Coffee Shop's snarky teenager (coffee warms Nora up). She starts cool (trust -20) and has to be won over
    - **Steve**: Builder's Delight (wood), gruff and few words, soft-hearted
    - **Wren**: the mayor, brisk, busy and always stressed
    - **Barbara**: the postwoman, kind and full of wise advice. At nine every morning she walks the post to every door in town and out to Nora's mailbox
    - **Rowan**: the shepherd (below)
    - **Lars**: the farmer next door, very chill and easygoing, and a possible romance. He lives in the loft of the big barn by Nora's farm and rents her its stalls for her sheep: 60c a month from the day her first sheep are penned, paid to him in person (`data/economy.json` "story" `barn_rent`, `scripts/homestead.gd`). He wears his own model, from Hyper3D since 2026-12-01 (his Mixamo-rigged Tripo one is kept)
    - **Rebecca**: the police officer, steady and kind. She walks the square. After Nora's ex Max has turned up at the farm and been sent away, Nora can report him to her: Rebecca is waiting the next time he comes, and he is never seen again. It's a choice; left alone, he comes back once (`data/scenes/max.scene`). Her own model isn't in yet, so for now she is plain shapes in uniform colours
  - Over each head, and at the top of their menu, a tag reads what they do and then their name: Farmer Lars, Mayor Wren, Officer Bekka (`title` and `nick` in `data/villagers.json`; the titles are drafts)
  - The nine new faces (Rosa's and Lars's since 2026-11-13, Rebecca's since 2026-11-15) wear their Tripo models (`data/characters.json`), with real eyes that blink, look about and take the story's moods (Alex approved them on 2026-11-13)
  - daily market prices
  - a wool shop where you can also buy sheep
  - Rosewood Cottage, which you can buy, furnish and rent out (hidden for now: `Town.COTTAGE_ON` in `scripts/town.gd`)
- **Life-sim UI:** actions open in a ring round whatever you click, with progress bars on things that take time (crops, wool, knitting). The screen is kept bare: a Menu button, her coins, the clock, and a hotbar along the bottom with what she carries (keys 1 to 9 pick a slot, I opens the bag of 27 more, and Build at its end opens Build & Buy). She owns six tools (hoe, watering can, shears, shovel, axe, scythe): with one in her hand a click uses it, so the hoe digs new beds on open ground, the shovel clears them, the axe takes wood from a tree once a day and the scythe cuts hay. Each tool has its own model (`assets/props/<tool>.glb`) and shows in her right hand while it is picked; the watering can hangs from its handle. Their hotbar pictures in `assets/icons` are cut from the reference sheet in `art/world_assets/tools` (`make_icons.py`). Energy, Hunger, Happiness, Love, Warmth and Fitness are bars with trend arrows, top left under the Menu button. Build mode shows furniture as picture cards rendered in the game.
- **Max's visit:** after about four hours of play (counted in the save; `data/economy.json` "story" `max_visit_hours`), Max, Nora's ex, drives up to the farm to win her back (`data/scenes/max.scene`). The player chooses whether she gives him a chance; either way he soon shows his true colours and she sends him away. The choice is remembered (`max_accepted` or `max_refused`). He plays in his own model; earlier drafts called him Daniel, and older saves are renamed when they load.
- **The post:** Barbara fills the mailbox by Nora's porch on her nine o'clock round; the red flag goes up when there's something in it. Click the mailbox to take the post out and read it (or Menu > Letters). Gran writes from Florida (sometimes with a few coins or a little wool), Max writes asking Nora to come home, and customers far away order sweaters by post: put a sweater of the stars they asked for in the mailbox, Barbara takes it the next morning, and the payment comes the morning after (a tip for each star more than they asked). Letters are in `data/mail.json`; the code is `scripts/mail.gd` and `scripts/letters_panel.gd`.
- **The empire's loop** (see `docs/DIRECTION.md`): play the dog (Tab), bark at wild animals (right click) until the "Fright" meter over them fills and they follow him, lead up to three home to a pen (four animals each, as many pens as you build) and comb them for fibre; knit that into sweaters; buy better needles from Rosa and a lantern from Steve; fill locals' requests for a sweater of a rare fibre (`data/requests.json`). A day is 20 real minutes, and nights are never too dark to see in. Logic in `scripts/empire.gd` and `scripts/wildlife.gd`.
- **Jobs (for friendship, not money, since 2026-11-15):** a little petty cash, the boss's trust and a random drop (wool, angora, seeds or a piece of furniture) for each full shift. After Act 1, Giorgio offers Nora mornings at Heart Bakery; Sabrina takes her on at the Coffee Shop in the afternoons once she trusts her (trust 10); Barbara shares the morning post round. Nora holds one job at a time (taking another leaves the old one) and works one shift a day: she clocks in by talking to the boss in the job's hours, then walks from task to task (the oven, the flour, the shelves; the café terrace; every door in town) while the clock moves on and her needs drain, and is paid at the end, or in part if she stops early.
- **Selling sweaters:** sweaters are the only way to earn. Ask anyone in town if they're looking for one; on a yes, set a price while a meter shows how likely they are to take it, and they may come back with their own. Of an afternoon she can rent the market stall in the square for a small fee: buyers come to her there and offer more. Rosa buys at the day's price. Once she has saved up for a computer she can sell online, and the mailbox ships at a plain price. Locals who like her ask for particular sweaters and pay a bonus. Pay, hours, tasks and the bosses' lines are in `data/economy.json` "jobs", the offers in `data/scenes/jobs.scene`, the logic in `scripts/jobs.gd`. All drafts for Alex.
- **Wildlife:** animals in five rarities live round the farm, the commoner nearer home and in greater numbers, the rarer further out and fewer (`data/wildlife.json`): wild sheep and rabbits (Common) in the fields by the house, foxes and raccoons (Rare) in the woods and at the edge of town, beavers, mink and coyotes (Ultra Rare) in the swamp, by the sea and in the low foothills, sables and lynxes (Legendary) in the far east meadows and high in the foothills, and one wild chinchilla (Mythic) up by the mountains. Sheep, wild and penned, are the commonest of all. Walk up quietly and Nora can comb a little fibre from an animal's coat (shear, for a wild sheep), which grows back in a day or more, and until it does the animal goes about in its shorn form; run at one, or let the dog charge, and it bolts. At the rocking chair, "Knit with ..." uses two wool and one wild fibre, and the fibre's rarity sets the least the sweater can come out as (angora Uncommon, fox or raccoon Rare, beaver, coyote or mink Epic, sable, lynx or chinchilla Legendary). The bin ships wild fibre too. Sparrows, robins and gulls peck about in small flocks and fly off when she or the dog comes near. The models were made in Tripo from ChatGPT pictures, five animals to a picture (the nine shorn forms all on one 3 x 3 sheet), and are re-baked, rigged and animated by `art/world_assets/wildlife/tripo_build.py` and `tripo_birds.py`; the code is `scripts/wildlife.gd`, `scripts/wild_animal.gd` and `scripts/bird.gd`. Names and prices are drafts.
- **Needs:** Warmth follows the weather, the time of day, being indoors and the best sweater she owns (knitting gets better with practice). Love fills from time with people. Fitness grows with walking and farm work and makes her walk a little faster.
- **Rowan (romance v1):** after Act 1, talking to Rowan opens one new topic a day as he warms up: his sheep, Gran (and Nora's memory of Gran's burnt bread), the long evenings on the hill. Gifts land differently with each villager (loved, liked, anything else), and with Rowan they can grow romance; the first sweater you give him has its own scene. At three hearts he asks Nora up to the rock in the back field at sunset, where she darns the hat Gran knit him and decides how close to let him. Later, if he trusts her, he tells her about Anna.
- **World:** real grass (tens of thousands of blades that sway in the wind and part round Nora, worn earth on paths), trees that move in the wind, a pond with ripples and rain rings, a sky with drifting clouds and stars, soft shadows, bounce light, a light haze for sunbeams and mist, and depth of field in close-ups.
- **Sound:** footsteps on grass and on wood floors, needle clicks while she knits, page turns for the journal, soft UI clicks, birdsong by day, crickets at night and rain that cross-fade with the clock and the weather (muffled indoors), and an original guitar and flute tune, "Cast On". During a memory flashback the music goes distant and muffled. Every sound is made by `tools/make_audio.py`, so there are no samples or licences to track; real recordings can replace them later under the same file names in `assets/audio/`.
- **Tips:** after Act 1, a one-time tip appears at the bottom of the screen the first time something becomes possible (shearing, knitting, selling, sleeping, Rowan, Build mode). Click it to dismiss.
- **Graphics setting:** the **Graphics** button in Settings cycles High, Medium and Low (saved per computer in `user://settings.cfg`). Medium drops the bounce light and reflections and thins the grass; Low also drops the haze, contact shading and lamp shadows and draws less grass, nearer. On every setting the 3D view is drawn at a fixed pixel budget and upscaled (MetalFX on Macs), so a bigger window looks sharper without getting slower.
- **Characters:** Nora (the heroine you play, working name) and Rowan (the shepherd in Maplewood) were first generated by the Blender script `tools/build_character.py`. Both now play with models made on [tripo.ai](https://www.tripo3d.ai) from their turnarounds and put on those rigs (`assets/nora_tripo.glb`, `assets/rowan_tripo.glb`); the generated bodies, and Nora's two earlier experiments (image-to-sculpt and TripoSR), are kept in `assets/` for comparison. Each is one skinned mesh on the same 22-bone humanoid skeleton, named to match Godot's humanoid profile, and both share the same loops: Idle, Walk, SitKnit, SitIdle, Work and Talk. Knitting needles and a swatch appear while knitting. Nora and Rowan move with motion capture: Idle, Walk, Talk, SitIdle and Work (kneeling, for chores) come from Quaternius's [Universal Animation Library](https://quaternius.itch.io/universal-animation-library) (CC0), retargeted onto our skeleton by `tools/retarget_anims.py`. They also have a Run loop, a light jog the player gets by holding Shift. SitKnit is still our own knitting loop. When they look at someone, the turn is shared between the upper chest, neck and head, and the head is skinned as one rigid piece from the jaw line up (`tools/rigid_head.py`, run by `rig_sculpt.py`), so faces don't bend. Nora walks at about 1.1 m/s and jogs at about 3 m/s (both rise a little with fitness); villagers stroll at 1 m/s.

## Project layout

| Path | What |
|---|---|
| `data/*.json` | game content: furniture, crops, prices, villagers, dialogue |
| `scripts/data.gd` | loads and cross-checks the data files |
| `scripts/main.gd` | world, input, camera, actions, building, autotest |
| `scripts/game_state.gd` | autoloaded save data, economy and story flags |
| `scripts/hud.gd` | HUD, hotbar and bag, menus, camera pad, dialogue |
| `scripts/town.gd`, `villager.gd`, `dialogue.gd` | Maple Grove |
| `scripts/homestead.gd`, `play_ui.gd`, `data/recipes.json` | Act 1's farm: the pen builder, gate crafting, the strays and herding, Gran's note and rent |
| `scripts/player.gd` | the character you play and her activity states |
| `scripts/body.gd` | a skinned character body; picks and cross-fades animation loops |
| `scripts/story.gd`, `story_player.gd` | reads and plays the plain-text story scenes in `data/scenes/` |
| `scripts/pie_menu.gd` | the ring of actions |
| `scripts/thumbs.gd` | renders the Build mode picture cards |
| `scripts/mail.gd`, `letters_panel.gd`, `data/mail.json` | the post: the mailbox, letters and sweater orders, and the letters panel |
| `scripts/market_stall.gd`, `data/economy.json` "stall" | renting the market stall for the afternoon: buyers come to her and offer more |
| `scripts/cinematic.gd`, `photo_album.gd` | cinematic mode (the free camera and its photos) and the photo album |
| `scripts/first_person.gd` | first person: the camera at Nora's eyes, her head hidden from it |
| `scripts/regions.gd`, `data/regions.json` | the lands round the farm: Mirewood Swamp, Greyspine Foothills and the mountains, Saltmeadow Beach and the sea, Eastfield Meadows, and the trails out to them |
| `scripts/god_mode.gd`, `data/world_layout.json` | the admin's world editor (Settings > God mode) and the map layout it saves |
| `scripts/audio.gd` | music, ambience and sound effects on three buses (Music, Ambience, SFX) |
| `tools/make_audio.py` | makes every sound in `assets/audio/` (footsteps, needles, UI, ambience loops, the music) |
| `scripts/rig.gd` | procedural motion on top of the loops: head turns to look at people, idle glances and weight shifts, leaning into turns, breathing |
| `scripts/grass.gd` | the ground and the grass blades |
| `scripts/lighting.gd`, `shaders/mist.gdshader` | the morning mist and its light shafts, SDFGI on High |
| `art/world_assets/light_bake/build.py` | Cycles light bake: each static prop's contact shadows and bounce light, baked into its GLB |
| `shaders/woolcore.gdshader` | the felt and knit look |
| `shaders/ground`, `grass_blade`, `foliage`, `water`, `sky` | ground, grass, trees, pond and sky |
| `docs/woolcore/` | style frames (ignored by Godot) |
| `tools/build_character.py` | Blender character generator: builds `assets/<id>.glb` |
| `tools/cutout_views.py`, `project_colors.py`, `run_triposr.py`, `rig_sculpt.py` | turnaround to sculpt to rigged character (see [Characters](#characters)) |
| `tools/retarget_anims.py` | motion-capture loops (Quaternius's CC0 library) onto a character's rig; see `AGENTS.md` for the command |
| `tools/rigid_head.py` | re-skins a rigged character so the head turns as one piece on a short band of neck (`rig_sculpt.py` runs it; can also fix an existing `.blend`) |
| `tools/import_asset.py` | brings any generated model (Tripo, etc.) into the Woolcore look: `assets/props/<id>.glb` |
| `tools/import_textured.py` | brings a textured model in looking like the original (its own texture and normal map, decimated and game-sized): the sheep |
| `tools/join_meshes.py` | joins a many-part model into one mesh (one draw call per material): the market stall and coffee table |
| `data/palette.json` | the 31 Woolcore colours every surface uses |
| `docs/STYLE_GUIDE.md` | the art rules: palette, materials, shapes, polygon budgets, UI, asset pipeline |

## Adding content without code

Prices, furniture, crops, villagers and their lines all live in `data/`. Edit the JSON and run the game.

- **A new price or limit:** change it in `economy.json`.
- **A letter or a sweater customer:** add it to `mail.json` (its `_about` lists every field: when it comes, what's enclosed, what an order wants and pays).
- **A job:** add it to `economy.json` "jobs" (its boss, building, hours, pay, tasks and lines; the `_about` there lists every field) and write its offer as a `job_<id>` scene in `data/scenes/jobs.scene`.
- **A new villager:** add an entry to `villagers.json`, then give them an intro, three tiers of lines and a loved-gift line in `dialogue.json`. Give them `"works_in": "shop"` (or `bakery`, `office`, `homegoods`) to put them behind that shop's counter, or `"at"` to stand them by a building that isn't walk-in (Sabrina on the Coffee Shop's terrace). The `_about` at the top of `villagers.json` lists every field.
- **A shop's furniture:** `interiors.json` lists what stands in each shop you can walk into (the Yarn Barn, Heart Bakery, Willow Homes, Builder's Delight), where the shopkeeper stands and where you stand to talk to them, all in the building's own space, so it all moves with the building in the world editor.
- **A new crop:** add it to `crops.json` and give it a sell price in `economy.json`.
- **Furniture:** add it to `furniture.json`. Either give it a `"model"` (a glb made with `tools/import_asset.py`, see [`docs/STYLE_GUIDE.md`](docs/STYLE_GUIDE.md)) or write a builder in `catalog.gd`. Give it a `"shop"` (`indoors` or `yard`) and a `"cat"` (its tab: Living, Kitchen, Bed & Study, Crafts, Garden or Farm) to sell it in Builder's Delight's catalogue, and a `"wood"` cost if it can be built from wood.
- **Wild animals and birds:** `wildlife.json` holds each animal's rarity, fibre, how many live in the world, the habitats they wander (rectangles of the map), their walk and run speeds, how shy they are and how long their coat takes to grow back, and each fibre's name, price and the least a sweater knitted from it can be. Birds are listed with the zones their flocks peck in. Its `_about` lists every field.
- **Tools and seeds for sale:** Steve's counter at Builder's Delight sells what's in `economy.json` "store" (tools, seed packets, Gran's seed tin's contents). Felling and trimming are in its "forage" block.

The autotest checks the files against each other and names anything missing.

Story progress is kept as named flags (`Game.set_flag("met_rowan")`, `Game.flag("met_rowan")`) and saved with the game. Save files carry a version number. When the format changes, add a step to `Game.migrate()` so older saves still load.

When exporting, add `data/*` to the export preset's non-resource include filter, so the JSON and scene files ship with the game.

## God mode: arranging the world

The map is laid out in the game itself. Run the game from the project, open **Settings**, and under **God mode** switch on **Edit the world**. (The switch is for the admin only: it appears when the game runs from the project with the Godot editor build, and never in an exported game.)

- **Select & move:** click anything (a tree, a rock, a hedge, a lamp post, a shop, the fountain, a crop plot) and drag it. Hold Shift to snap to 25 cm.
- **Turn:** R turns the selected thing 15 degrees to the left, T to the right.
- **Resize:** + makes the selected thing bigger and - smaller (10% a press, from a fifth to five times its size). While placing, they resize the preview and everything set down after it. The Place list also has "Rock cluster (small)" and "Rock (small)", which start at half size.
- **Delete:** Delete, Backspace or X. **Copy:** Ctrl/Cmd+D (scenery, lamp posts, benches and other decor). **Undo:** Ctrl/Cmd+Z.
- **Place:** choose anything from the drop-down next to Place (every kind of tree, rock, plant and leaf, every model in `assets/props`, every catalog piece) and it appears under the pointer with a green outline. R and T turn it. Click to set one down, or hold the button and drag for a stream of them (Shift keeps the stream on a straight line; fences and hedges dragged along their length join end to end).
- **Roads:** pick Dirt road, Gravel road or Cobblestones and drag to paint. One click with a wide round brush makes a round patch (a cul-de-sac). Hold **Shift** while dragging for a straight line; it snaps to the nearest 45 degrees and follows the pointer until you let go. The brush can be round or square and up to 30 m across; `[` and `]` change its size. Erase road rubs out any road, including the plaza and paths the game starts with. Painting a road clears the grass, tufts and flowers under it.
- The camera works as usual (WASD, right-drag, wheel) and can go out to the far trees. The clock stops while you edit.
- **Done** saves. The layout goes to `data/world_layout.json`, which the game applies every time it starts: it is the map every player gets, so commit it. **Reset world** throws the saved layout away.

The sheep pen moves as one piece and turns in quarter turns; the sheep go with it. Nora's house and Rosewood Cottage can't be moved (the game's rules are tied to where they stand), nor can villagers or single sheep.

## Writing story scenes

Scenes are plain text in `data/scenes/*.scene`. The full format is described at the top of `scripts/story.gd`. Here's a short example:

```
== rowan_town_chat
@trigger talk rowan
@once
@camera rowan 6
Rowan (wry): You've got hay on your sweater and a city coat over it.
? What do you say?
- I'm still figuring out which end of a sheep is which. -> honest | trust rowan +2
- I'll manage. I always do. -> guarded | set nora_guarded
@label honest
Rowan (happy): The end that bites is the front. Mostly.
@goto done
@label guarded
Rowan (neutral): Fair enough.
@label done
@set met_rowan
```

- A line is `Speaker (mood): text`. The mood picks a portrait from `assets/portraits/<id>_<mood>.png`: neutral, happy, warm, sad, wry, surprised, worried or angry.
- `> text` is narration.
- `?` starts a choice, followed by `- option -> label | effects`.
- Other commands move the camera, fade, show title cards, walk and animate characters, set flags, and change relationship stats.
- `@memory on` / `@memory off` fade the sepia flashback look in and out. `@journal memory Title | text` (or `note`) writes to the Journal.
- `@music arrival` plays `assets/audio/music_arrival.ogg` over the scene (`@music off` fades it). `@farm note` hands over Gran's note and her 100 coins and starts the rent; `@farm strays` puts the two stray sheep out by the pond.
- `@time 21:30` sets the clock, `@sleep` ends the day, `give`/`take` also work with `coins`, and `@if has sweater -> label` branches on what's in the bag.
- `@when hearts rowan >= 3` (or any stat, `hour < 17`, `has sweater`) holds a scene back until it's true. `@daily` lets at most one such scene play a day, which paces a run of talk topics. `@trigger gift rowan sweater` plays after a gift.
- `@camera between rowan nora 4.5 low` drops the camera to a low, close angle for intimate moments.
- Rowan's romance is in `data/scenes/rowan.scene`. Gift reactions are `likes` and `romance` in `villagers.json` and `gift_lines` in `dialogue.json`.
- Staging commands set the goal shown at the top of the screen (with a marker on the map), make it rain, put down props like a bus or a suitcase, ring the phone, shake the camera, let the sheep out, and park a villager somewhere until a later scene sends them home.
- A scene plays when you talk to someone (`@trigger talk rowan`), on a new game (`@trigger start`), when you walk into a named place from `data/areas.json` (`@trigger area farm_gate`), or after an event such as finishing a knit (`@trigger event knit_done`). Act 1's farm fires `yarn_bought`, `wood_bought`, `pen_built` (a closed pen with a gate) and `sheep_penned`.
- Act 1 is in `data/scenes/act1.scene`, which is a good worked example.
- Relationships have three stats: **familiarity** (shown as hearts), **trust** and **romance**.
- The autotest checks every scene file, so a typo or a jump to a missing label shows up as a failed check.

## Woolcore style (v0)

The world is meant to look handmade: felt and knitting.

The full rules (palette, materials, shapes, polygon budgets, UI and how to bring in new models) are in [`docs/STYLE_GUIDE.md`](docs/STYLE_GUIDE.md), a draft waiting for sign-off.

![The farm](docs/woolcore/style_01_farm.png)

- **Shader:** `shaders/woolcore.gdshader`. Every solid surface is felt, with soft mottling, fine fibres and a fuzzy rim. The shader can also knit surfaces in stockinette stitches, but that overlay is switched off for now (`KNIT_STITCHES` in `scripts/catalog.gd`), so everything is plain felt. Textures are projected in world space, so the felt grain stays the same size on any shape.
- **Which surfaces would be knitted** (with `KNIT_STITCHES` on): the `KNIT` list in `scripts/catalog.gd` (a colour and a stitch width) and the `knit` widths in `data/palette.json`. Glass, water and glowing things stay plain. Set `Catalog.woolcore = false` to compare with the old look.
- **Grade:** plum-tinted shadows, warm cream highlights and a little extra contrast (`_setup_environment` in `main.gd`), plus a soft vignette. Rain greys it down.
- **UI:** bordered panels and buttons are felt patches with a running stitch sewn round the edge, drawn in code (`_stitched` in `hud.gd`), so there are no image files to keep in sync.

To record the opening again (the game plays Act 1 by itself at reading pace, then quits; `ffmpeg` turns the AVI into an MP4):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path "$PWD" --resolution 1280x800 --write-movie /tmp/opening.avi --fixed-fps 30 -- --capture
```

The three style frames in `docs/woolcore/` are made by the game itself:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path "$PWD" --resolution 1280x800 -- --styleframes="$PWD/docs/woolcore"
```

**Light.** Two halves. Live, in Godot: the sun moves through the day with soft shadows that are crisp where a thing touches the ground and blur further out, screen-space bounce light and contact shading, SDFGI on High (light bouncing across the whole scene, the sky shut out under the trees and indoors), and a morning mist (`scripts/lighting.gd`): a low, patchy volumetric fog that rises before first light, is thickest when Nora wakes at 6 and burns off by about 10, with the low sun's shadows through it as shafts of light between the trees. Baked, in Blender: `art/world_assets/light_bake/build.py` path-traces each static prop in Cycles under a white sky (the shade under a bench seat, the creases of a sofa, the foot of a wall, and the light bouncing back into them) and bakes it into an atlas inside the prop's GLB, which Godot reads as ambient occlusion. Only what is close to the prop counts, so the bake moves with it when it's moved in the world editor; the sun's shadows stay live because the sun moves.

To see what each graphics effect costs, the frame-cost probe times the town at noon and the farm at night with each effect switched off in turn (vsync off; macOS sometimes turns it back on, and then every reading pins at the display's refresh time):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path "$PWD" --disable-vsync --always-on-top --resolution 1280x800 -- --fpsprobe
```

## Characters

**Sculpted characters (Nora).** The path from a turnaround to the game:
1. Five views (front, ¾ front, side, ¾ back, back) on plain white, cut out with `tools/cutout_views.py`.
2. image-to-sculpt fits a mesh to them (free and offline; the paid step adds face and surface detail).
3. `tools/project_colors.py` paints the mesh from the views.
4. `tools/rig_sculpt.py` puts it on the character's rig in Blender, with the same bones, loops and knitting props, and writes `assets/<id>.glb`:

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b tools/character_build/nora/nora.blend -P tools/rig_sculpt.py -- "$PWD" painted.ply nora_sculpt --render /tmp/rig_check
```

5. Point `model` in `data/characters.json` at it. Nora's first sculpt (`model_sculpt`) came out too lumpy without the paid detail step, so for now she plays with her generated body.

**Tripo.ai (what Nora and Rowan use).** Export from tripo.ai as GLB with a 2K texture, no vertex colours and no Tripo rig. `rig_sculpt.py` takes the `.glb` directly: it welds the UV-seam splits, decimates to about 30k faces and keeps Tripo's own UVs and texture (scaled to `--tex`), so nothing is re-baked. The source export is about 60 MB and stays out of the repo; the rigged `assets/nora_tripo.glb` is what the game loads (Rowan: his own `tools/character_build/rowan/rowan.blend` and `rowan_tripo`):

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b tools/character_build/nora/nora.blend -P tools/rig_sculpt.py -- "$PWD" ~/Downloads/tripo_export.glb nora_tripo --faces 30000 --tex 2048 --render /tmp/rig_check
```

Pictures are in `art/turnarounds/nora/tripo/` and `art/turnarounds/rowan/tripo/`. For the next character, Tripo's Clean Topology (quad) mode should bend better at elbows and knees; Generate in Parts and 8K textures don't help here. A turnaround with the arms a little away from the body keeps hands from fusing to hips.

**Mixamo (Sabrina, Rosa, Max, Lars, Giorgio and Rebecca).** For a Tripo model that rigs badly on our own skeleton, Mixamo's auto-rigger does better:

1. `tools/to_mixamo.py` makes a light copy (welded, lightly smoothed, cut to 30k faces, unwrapped afresh, colours baked from the full model; a model already under 30k faces, like Rebecca's, is only welded and keeps its own UVs and texture) and zips it as OBJ, MTL and texture: `Blender -b --factory-startup -P tools/to_mixamo.py -- <tripo.glb> <out.zip> <height_m>`.
2. Upload the zip to mixamo.com, place the markers (chin, wrists, elbows, knees, groin: measure them from the mesh rather than by eye), and download the rigged T-pose as FBX. If the upload answers "unable to map your existing skeleton", try it again: Rebecca's went through the second time, unchanged. The mesh must be in a T-pose, arms level: Giorgio went up with his arms down and Mixamo set his shoulder joints out on his sleeves, 11 cm low. `Blender -b tools/character_build/<id>/<id>.blend -P tools/fix_shoulders.py -- "$PWD" <id>` repairs a rig like that (it moves the joints up to the real shoulders and gives the sleeves to the upper arms; run the loops, the eyes and the portraits again after it, and refit the sweater).
3. `Blender -b --factory-startup -P tools/import_mixamo.py -- "$PWD" <T-Pose.fbx> <id> --rig-name <Name>` renames the bones to ours, fills in any face the colour bake missed (those come out pure black: Lars's brows, patches of Rosa's and Max's clothes), makes the head rigid and saves `tools/character_build/<id>/<id>.blend`. `--height m` scales the rig and mesh to a height (the top of the head or hat, in metres), for a model whose upload came out a different size from the one it replaces.
4. A long skirt or dress: `Blender -b tools/character_build/<id>/<id>.blend -P tools/skirt_weights.py -- "$PWD" <id>`, so it swings as one bell instead of two trouser legs (Mixamo splits it down the middle and hangs the hem from the feet).
5. The loops: `tools/retarget_anims.py` with Quaternius's library (it grounds each standing loop by the body's soles and sits a new rig with its seat on the origin), then again with `--same-bones --map SitKnit=lib_SitKnit` and `assets/nora_tripo.glb` to borrow the knitting loop. Put the stride speeds it prints in `data/characters.json`.
6. Real eyes with `tools/add_eyes.py` (below), then import and add the character to `data/characters.json`.

**TripoSR (one picture).** `tools/run_triposr.py` makes a mesh from a single cut-out picture with [TripoSR](https://github.com/VAST-AI-Research/TripoSR) in about a minute on the Mac GPU, and writes a `rig_ready.ply` for step 4. Nora's try is `assets/nora_tsr.glb` (`model_triposr`): a good silhouette at playing distance, but soft up close. Pictures are in `art/turnarounds/nora/triposr/`. The pictures, report and timelapse are in `art/turnarounds/nora/sculpt/`.

**Procedural characters.** `tools/build_character.py` holds a spec for each character: body proportions (height, shoulders, waist, hips, bust, limbs, head), face, hair style, palette and outfit. Every character gets the same skeleton and the same animations, so a loop added once works for everyone. A spec can also pick its own style for some loops (`"anim": "nora"`): Nora's Idle, Walk and Talk are lighter than Rowan's, with a softer arm swing and a little hip and shoulder sway. To add a character, add a spec and rebuild, list it in `data/characters.json`, and give a villager `"look": {"model": "<id>"}` in `data/villagers.json`.

Rebuild every character, and render turntables, pose sheets and a lineup:

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/build_character.py -- "$PWD" --character all --render /tmp/character_render --poses
```

Run the automated smoke test, which writes screenshots and prints PASS/FAIL lines:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --autotest=/tmp/ke_shots
```

Add `--only=photo` after it to check just cinematic mode and the photo album (about fifteen seconds), or `--only=fps` for just first person (about fifteen seconds). See `AGENTS.md` for the other quick checks.
