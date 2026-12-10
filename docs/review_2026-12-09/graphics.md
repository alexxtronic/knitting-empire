# Graphics review: light, shadow, atmosphere and what it costs (reviewer: graphics, 2026-12-09)

Scope: the frame as a whole (another reviewer audits single models and textures). Read only. Godot was not run.
Tags: [measured] a tool printed it, [arithmetic] computed from code or data, [read] read in code, data or a picture, [opinion], [estimate] a cost nobody has measured.

**Pictures looked at: 102.** The ten Medium pictures in `/tmp/ke_rv_perf` at full size, and 92 others as 23 sheets of four (`graphics_tmp/A.jpg` to `W.jpg`; the labels on each tile give the source file). Sets named in my brief that exist in no recent folder: `62_house_*`, `62_window`, `62_roof`, `62_chimney`, `61_fire_*`, `62_grass`, `62_flowers`, `92_worldmap`. `63_building_*` is not in `/tmp/ke_shots`; I used `/tmp/ke_chalk/63_*` of 5 Dec. `perf_probe.txt` (per-effect costs) never appeared, and the lead's perf run was made on a loaded machine, so most costs below are estimates and say so.

## 1. Verdict

1. **From the game's usual camera the picture is flat at every graphics level, by day.** In every wide top-down day picture, Medium or Ultra, the darkest 1% of the frame is at 17 to 23% grey and about 0% of pixels are under 8% grey (section 3). [measured] The one same-view pair across levels in hand, a close view of the cafe roof at Low and at Ultra (`/tmp/ke_chalk/63_cafe_gfx0.png`, `63_cafe_gfx3.png`), is almost the same picture (darkest 1% at 13% and 9%). [measured] So "deep shadows" is not a matter of turning Ultra on.
2. **Part of that is by design.** `docs/STYLE_GUIDE.md` (a draft of 9 Nov) says "never pure black or white", names charcoal `#2b2826` (16% grey) as the darkest colour, and lists "hard black shadows" and "bloom" under what the game is not. The measured black level is that charcoal. Alex's new brief ("deep shadows, rich fidelity") asks for something the guide forbids. **This needs his decision first** (section 4).
3. **The low-angle pictures already look rich** (`48_light_noon.png`, `52_fps_ahead.png`, `/tmp/ke_chalk/63_building_barn.png`): from the side you see the shaded faces of things and long shadows. From above at a 55 to 60 degree midday sun you see lit tops and short shadows.
4. **The see-through stipple is the most common defect in the set.** A tree in the way is drawn as scattered dots over the middle of the screen. It covers a third of `/tmp/ke_rv_perf/63_perf_suburb_night.png` and hides both actors in the romance scene `/tmp/ke_shots/35_rowan_date_rock.png`. [read]
5. **The town at night at Medium is as bright as at 1 PM** (median cobble brightness 0.535 against 0.537) and no lamp throws a visible pool. [measured] Ultra night pictures of cobbles are 3 to 5 times darker, but they are other views on other days (RF2).
6. **The big surfaces have no texture.** Lawn, sand, snow and hills are colour and noise from a shader. Roofs, cobbles, plaster and knitwear are textured and look a class better. [read]
7. Most of what Alex asks for can be had for about zero frame time: light balance, sun height, tone curve, shadow fitting, an indoor ambient, textures in place of noise. SDFGI, SSIL and SSR are not what the default picture is missing most. [opinion]

## 2. How the picture is made today [read]

| Thing | Where | Value now |
|---|---|---|
| Renderer | `project.godot` | Forward+, MSAA 4x project default, SSAO quality 3 |
| Tonemapper | `main.gd:890-892` | Filmic, exposure 0.95, white 6.0 |
| Grade | `main.gd:914-923` | contrast 1.08, saturation 1.1, one 3-stop gradient for every hour (plum black 0.025/0.012/0.035, warm mid, cream white) |
| Night exposure | `lighting.gd:196` | x1.7 (`NIGHT_EXPOSURE`) |
| Sun | `main.gd:1136`, `lighting.gd:210`, `sky_bodies.gd:20` | energy 1.85, x1.2 by day = 2.22. Height `PEAK` 60 degrees: 55 at 11:00, 60 at 13:00, above 38 from 9:00 to 16:30 [arithmetic]. Angular size 0.55, blur 1.0 |
| Sun shadow | `main.gd:936-942, 1086-1087, 2147` | Ultra/High 4 splits on 4096, Medium/Low 2 on 2048. Splits at 0.08 / 0.2 / 0.45 of the reach. Reach = camera distance x 2.4 + 8 m, capped 40 / 55 / 62 / 70 m. Soft filter 4 at every level |
| Ambient | `main.gd:889, 1140`, `lighting.gd:206-208` | sky ambient, energy 0.5 by day, 68% from the sky |
| Night fill | `lighting.gd:195-199` | ambient 0.38 x 3.4 (new moon) to x 4.0 (full), blue (0.42, 0.52, 0.86), 15% from the sky |
| Moon | `sky_bodies.gd:24-27` | 0.6 (new moon or starlight) to 0.95 (full), shadow opacity 0.5 |
| SSAO | `main.gd:894-899, 1069` | Medium and up. radius 1.0, intensity 2.2, power 1.6, light affect 0.15 |
| SSIL, SSR | `main.gd:1070-1071` | High and Ultra |
| SDFGI | `lighting.gd:99-116` | High (3 cascades), Ultra (4). Below High nothing stands in for bounce or for shade under a roof except the sky ambient and SSAO |
| Glow | `main.gd:909-912` | on at every level: intensity 0.32, bloom 0.0, threshold 1.1. The same at noon and midnight |
| Fog | `main.gd:924-930, 1160-1164`, `lighting.gd:19, 140-156` | depth fog 0.0012, coloured like the horizon; volumetric haze at Medium and up at dawn, dusk, in rain and mist; mist density 0.06. `fog_aerial_perspective` never set |
| Anti-aliasing | `main.gd:1097-1123` | 3D scale above 95%: MSAA 4x (2x on Low). Below: MetalFX temporal on a Mac (no MSAA), FSR 1 + MSAA elsewhere |
| 3D pixels | `main.gd:962`, `project.godot:28` | 0.7 / 1.1 / 1.35 / 1.6 million by level. hidpi is off |
| Lamp shadows | `main.gd:978` | 0 / 1 / 2 / 4 nearest lamps |
| Depth of field | `main.gd:2143-2150` | far blur only when the camera is within 9 m, and in the photo camera |
| Reflection probes, lightmaps | whole repo | none |
| Decals | `town_events.gd` | one (the party's light spots) |
| Texture filtering | `project.godot` | nothing set (Godot's default, 4x anisotropic) |
| Wind | `main.gd:1170-1175`, `foliage`, `tree_leaves`, `grass_blade` shaders | on, and stronger in rain. Hand-placed Tripo trees, palms and cactuses use plain materials and stand still |
| Draw distance | `regions.gd:37`, `nature.gd:108`, `god_mode.gd:687` | trees 150 m, rocks 110, bushes 90, flowers 50; `VISIBILITY_RANGE_FADE_DISABLED`: they pop |
| Light bake (Cycles AO inside the GLB) | `inv_props.tsv` | 124 of 277 props carry it, 153 do not: `building_shop`, `building_bakery`, `building_office`, `building_homegoods` (largest texture 512 px), every rock, bush and tree, Marcus's props |

## 3. What the pictures show

sRGB values (0 to 1) over the middle of each picture, HUD cropped (`graphics_tmp/stats.py`). p1 is the darkest 1%, p99 the brightest 1%. [measured]

| Picture | Level, view | p1 | median | p99 | % under 0.08 |
|---|---|---|---|---|---|
| `63_perf_farm_day` | Medium, top-down | 0.20 | 0.37 | 0.75 | 0.0 |
| `/tmp/ke_final/46_house` | Ultra, top-down, same house | 0.18 | 0.52 | 0.84 | 0.0 |
| `63_perf_town_day` | Medium, top-down | 0.20 | 0.57 | 0.86 | 0.0 |
| `09_town` | Ultra, top-down | 0.23 | 0.62 | 0.90 | 0.0 |
| `63_cafe_gfx0` / `63_cafe_gfx3` | Low / Ultra, same view | 0.13 / 0.09 | 0.34 / 0.31 | 0.59 / 0.62 | 0.0 / 0.6 |
| `63_perf_cafe_day` | Medium, indoors | 0.17 | 0.42 | 0.85 | 0.0 |
| `48_light_noon` | Ultra, low angle | 0.11 | 0.47 | 0.75 | 0.0 |
| `63_perf_town_night` | Medium, 9:30 PM | 0.13 | 0.53 | 0.84 | 0.2 |
| `63_perf_farm_night` / `60_night_new_moon` | Medium / Ultra farm | 0.07 / 0.07 | 0.23 / 0.23 | 0.69 / 0.57 | 1.3 / 1.6 |
| `63_perf_woods_mist` | Medium, 6:30 AM | 0.15 | 0.23 | 0.54 | 0.0 (spread 0.07) |
| `63_perf_swamp_dawn` | Medium | 0.14 | 0.18 | 0.38 | 0.0 (spread 0.05, the flattest) |
| `48_light_dawn` | Ultra | 0.31 | 0.51 | 0.85 | 0.0 (a whiteout) |
| `49_world_frostfell` | Ultra | 0.26 | 0.90 | 0.95 | 0.0 (29% of pixels over 0.92) |
| `79_hamlet_rimefall` | Ultra | 0.40 | 0.90 | 0.92 | 0.0 (spread 0.09) |
| `49_cinematic_high` | Ultra, photo camera | 0.58 | 0.72 | 0.93 | 0.0 |
| `56_cafe_fps_top` | Ultra, first person indoors | 0.04 | 0.08 | 0.17 | 42.8 |

Lit-to-shade spread on grass (90th over 10th percentile, linear): Medium top-down 2.9 to 3.2, Ultra top-down 1.6 to 2.9 (`46_house`, `03_farm`), Ultra low angle 6.4 (`48_light_noon`). [measured, `graphics_tmp/contrast.py`; different views] The camera angle moves this number more than the level does.

### Set by set [read]

**Medium, the default (`/tmp/ke_rv_perf/63_perf_*.png`)**
- `farm_day`: pleasant and soft. With the roof off, the room has no furniture shadows and no corner darkening. A stippled tree covers the bottom centre.
- `farm_night`: the warm room is lovely. The lawn is dark but plainly green.
- `town_day`: the cobble texture carries it. Bench and lamp-post shadows are thin and pale. The fountain is a flat cyan disc.
- `town_night`: pink-violet daylight; lamp heads do not glow.
- `cafe_day`: walls, floor and furniture are one orange; nothing under the tables. `cafe_night`: inviting, but the grey stone fireplace is **bright blue** in an orange room (the blue night fill indoors). Ultra's `56_cafe_night.png` shows the same.
- `swamp_dawn`: grey-violet murk; the pool is a flat dark shape. `woods_mist`: a brown-grey veil, no shafts from above.
- `woods_day`: the best of the ten. The pond is a flat blue disc; the dirt path a soft smear.
- `suburb_night`: looks broken. Stipple over the whole centre, saturated green lawn at 10 PM.

**Light and sky at Ultra (`48_light_*`, `48_sky_*`)**: noon and dusk are good. Dawn is a pink whiteout. The day sky is cream on cream with a plain disc for a sun and smudged clouds. The night sky (moon with halo and phase, stars) is good.

**The lands (`49_world_*`, `49_grass_*`, `/tmp/ke_final/75_explore_*`, `/tmp/ke_lead/79_hamlet_*`)**: the beach works. The downs and every hill are smooth lime-green with no blades (`49_world_downs`, `75_explore_hilltop`). Dunes: flat sand. Frostfell and Rimefall: blank white, the frozen pond a pale disc. Foothills (`49_world_mountains`, `49_world_range`): a white void behind grey-streaked mountains. Swamp and Gloamwood: the mood is right, the water is flat (`75_explore_wading`).

**Night at Ultra (`60_night_*`, `06_night`, `64_bonfire_*`, `66_suburb_night`)**: readable, and the lantern pool is good. Grain shows on the white wall in `60_night_new_moon`. `64_bonfire_night` is lost under stipple.

**Buildings (`/tmp/ke_chalk/63_building_*`)**: the strongest set. Tiles, shakes, timber and plaster hold up close.

**Interiors (`56_cafe_*`, `/tmp/ke_final/46_house*`, `/tmp/ke_h8/67_walkin_*`, `46_shop_inside`)**: Nora's house and Rosa's shop are cosy. The cafe is one orange. Marcus's house is a blockout: plain cream boxes for walls. The ceiling plaster in first person (`52_fps_indoors`) is scaled so large it reads as sand dunes.

**Winter (`/tmp/ke_frost/87_*`)**: `87_winter_night` is the best night picture in the set: warm pools on cobbles against blue snow. In `87_winter_farm` one tree stays summer green. In `87_weather_rain` nothing looks wet.

**Story, party, characters (`12_story_line`, `31_act1_porch_rowan`, `35_rowan_date_rock`, `/tmp/ke_lead/99_saga2_fountain`, `89_party_*`, `47_face_rest`)**: people are lit by whatever the world gives. No key light, no rim, no blurred background unless the camera is within 9 m. The party reads well.

**Photo camera, fog of war, 100 animals (`49_cinematic_*`, `65_fog_*`, `/tmp/ke_rv_stress/98_stress_*`)**: from high up the map is a pastel wash and the lands are hard-edged rectangles. The fog of war is a clean, quiet veil. The pens with 100 animals read clearly.

## 4. Decision needed from Alex before any tuning

`docs/STYLE_GUIDE.md` lines 17-18 and 40: muted colour, "never pure black or white", charcoal the darkest, light = "low warm sun, soft long shadows", not = "flat noon light, hard black shadows, bloom". Lines 46 and 122 say props need no textures and rule out imported textures; the buildings have worn textured maps since 16 Nov (drawn from noise and strokes, not photographs; only the cafe's wood comes from photo scans). The guide and the new brief now disagree, and the guide is partly out of date.

My reading of how to have both [opinion]: keep large areas above charcoal, but let small areas go darker (contact shadows, under trees, room corners, night away from lamps), down to about 6% grey; keep shadows soft-edged but give them an edge; allow a little glow at night only. And follow the guide where the game does not: the guide asks for a low sun and the game has a 60 degree one. If Alex agrees, update the guide's Light row so the next agent does not "fix" it back.

## 5. Red flags

**RF1. The see-through stipple. RED FLAG.** [read] `see_through.gd:17-18, 181-188`: a tree in the way is swapped for a copy drawn with alpha hash at 93% see-through, so 7% of its pixels stay as dots. Seen in 6 of the 10 Medium pictures and in `48_light_*`, `49_world_mountains`, `49_grass_suburb`, `49_grass_swamp`, `58_see_through`, `64_bonfire_night`, `35_rowan_date_rock`, `75_explore_*`, `87_winter_*`. Worst where she walks under trees (Bretton Oaks, the woods). Its look also depends on the window: with MSAA the dots are fixed; under MetalFX temporal they are blended over frames, and nobody has a picture of that. Fix: A2.

**RF2. The town at night at Medium. SHOULD FIX, after one matched test.**
- [measured] Cobbles: median linear brightness 0.535 at 9:30 PM against 0.537 at 1 PM (`63_perf_town_night`, `63_perf_town_day`). Ultra night cobbles: 0.10 (`99_saga2_fountain`), 0.20 (`87_winter_night`) and 0.45 (`89_party_night`, with five bonfires and the party's lights). Those are other views, days and moons, so the level comparison is indicative only. On the open farm lawn Medium and Ultra nights match (grass 0.025 against 0.037 to 0.048).
- [arithmetic, rough] Light on open level ground = energy x the colour's luminance x the sine of the light's height x exposure. By day: sun 2.22 x 0.87 (warm white) x 0.8 (55 degrees up) x 0.95 = about 1.5, plus about 0.2 of sky fill. At new moon: starlight 0.6 x 0.49 (`MOON_COLOR`) x 0.82 (55 degrees) x 1.6 (0.95 x 1.7) = about 0.4; blue fill 0.38 x 3.4 x 0.22 (the fill colour's luminance 0.25, 85% of the ambient) x 1.6 = about 0.45. So half the night's light is a fill that casts no shadow, and it is twice the day's fill. Add a dozen street lamps on pale stone and the square reaches day level.
- [opinion] At High and Ultra, SDFGI probably shuts much of that fill out between buildings; below High nothing does. That would explain why the farm matches and the town does not, but it is not proven.
- Test first: the same spot and hour at Medium and Ultra. `--only=perf` saves a picture at the default level only (AGENTS.md); let it save one per level. Then A1.

**RF3. The checks never show the default picture. SHOULD FIX, size S.** [read] The autotest is always Ultra (`main.gd:1030`). Medium is seen only in ten `--only=perf` pictures. Things that exist only above Medium: furniture shadows inside shops (`Interiors.no_casters = not ultra`, `main.gd:1088`), shut shops' lights from outside (`Interiors.lights_off`, `main.gd:1089`), four shadow splits, SDFGI, SSIL, SSR. The reverse also holds: the fog of war, the weather, the townsfolk, the wildlife and the 2026-12-08 modules are off in the autotest and on in the game, so the frame a player sees (fog veil, rain, people, litter) appears only in the ten perf pictures. Add a `--only=look` run: twelve fixed views with everything a real game has on, each saved at Medium and Ultra, in a 1280 x 800 window and a full-screen-sized one. Judge every lighting change on it.

**RF4. 1,808 of 1,877 texture imports are lossless; 69 are VRAM-compressed. SHOULD FIX, size M.** [measured, grep of `assets/**/*.import`] Open since 16 Nov (1,244 of 1,331), 26 Nov and 30 Nov (1,383 of 1,452). It costs video memory and loading time, not looks, and it grows with every asset.

**RF5. Nobody has a picture of the upscaled path. SHOULD FIX, size S (part of RF3).** [arithmetic] Every picture here is a 1280 x 800 window: 3D at 100%, MSAA 4x. Full screen on the Air's own screen (1470 x 956 with hidpi off) Medium renders at sqrt(1.1 M / 1.405 M) = 88% through MetalFX temporal, then macOS stretches the frame, HUD and all, to the 2560 x 1664 panel. On the 2560 x 1378 screen AGENTS.md cites, it is sqrt(1.1 M / 3.53 M) = 56%. A real player's picture is softer than any screenshot in this review. The non-Mac path (FSR 1 with `fsr_sharpness` 0.8, `main.gd:1125-1128`) has never been seen at all: the game has only ever run on a Mac (`docs/STEAM_READINESS_2026-12-05.md:12`). The MetalFX path sets no sharpening.

**RF6. Interiors have two opposite faults. SHOULD FIX.** [measured] Below High they are over-filled (`63_perf_cafe_day`, p1 0.17), and the workaround `lighting._dim_indoors` dims the whole world's ambient while she is inside. At High and Ultra in first person they go nearly black (`56_cafe_fps_top`, median 0.08) and a hidden ceiling light covers for it (`main._update_room_fill`). Both come from having no indoor ambient. Fix: B2.

**RF7. A hundred animals more than double the triangles. SHOULD FIX, size M.** [measured, `stress_loaded.txt`] At Medium the frame goes from 0.81 to 2.0 million triangles and 573 to 960 draw calls between 0 and 100 penned animals, about 12,000 triangles an animal counting the shadow passes. "An LOD for skinned models past 25 m" has been open since the 30 Nov review (item 19). Alex's end game is 100 animals; this is the rendering cost of it.

Also still open from 16 Nov: the minimap still draws lit geometry several times a second (`minimap.gd` never sets `debug_draw`); the ground's noise was to be baked into a texture (`ground.gdshader` still calls noise 10 times a pixel, plus the grass patches and the painted-roads include): that is A5 below.

## 6. Improvements

Levels are named on each. Cost evidence: High draws 24 to 66% more calls than Medium at the same spot (farm day 2,058 to 2,555; town night 1,943 to 3,048; Bretton Oaks night 885 to 1,465) [measured, load-independent]; two more shadow splits and a second lamp shadow are most of that. The millisecond columns of `perf_levels.txt` are 3 to 4 times too high (the lead's caveat) and are not used.

### A. Cheap wins: about zero frame time

**A1. Night: less fill, more moon, lamps that show. SHOULD FIX. Size S, then Alex's eye. Levels: Medium and Low first; High and Ultra only if the matched test (RF2) shows the same.**
- Now: `lighting.gd:196-199` `NIGHT_EXPOSURE 1.7`, `NIGHT_FILL 3.4`, `NIGHT_FILL_FULL 4.0`; `sky_bodies.gd:24-27` `MOON_NEW 0.6`, `STARLIGHT 0.6`, `MOON_FULL 0.95`.
- Try: fill 3.4 to 1.8 (full moon 4.0 to 2.2), exposure 1.7 to 1.35, new moon and starlight 0.6 to 0.9 (full 0.95 to 1.2). By the rough sum of RF2 the fill falls from 0.45 to 0.19 and the starlight rises from 0.4 to 0.46: a quarter less light in the open, most of it now from a light that casts shadows.
- Lamps: at night raise glow intensity 0.32 to about 0.5 and lower the threshold 1.1 to 0.9 (`main.gd:910-912`, blended on `Game.daylight()` in `lighting.update`), and street lantern range 5.5 to 8 m (`catalog.gd:1081`). The style guide says no bloom: Alex's call.
- Picture: `63_perf_town_night` moves toward `87_winter_night`.
- Cost: none; these are numbers on lights that exist. [estimate]
- AGENTS.md says not to lower the night without looking at `60_night_woods.png`. That picture is Ultra. Look at it at Medium too.

**A2. Replace the stipple with a clean cut. RED FLAG fix. Size M. All levels.**
- Scenery: stop ghosting the whole tree. Simplest: hide the leaf surfaces of a tree in the way and keep its trunk. Better: a soft-edged round hole round her on screen: one global shader uniform (her screen position and a radius) and a `discard` inside it in `tree_leaves.gdshader`, `foliage.gdshader` and the plain-material stand-in; only the ring's edge is dithered.
- Story scenes: whatever is between the camera and a speaker is hidden fully for the scene.
- Cost: none or slightly less than now (the stand-in meshes go). [estimate]

**A3. A lower sun. SHOULD FIX, untested [opinion]. Size S, Alex's eye. All levels.**
- Now `sky_bodies.gd:20` `PEAK := 60.0`. A 1 m post casts a 0.58 m shadow at noon and 0.70 m at 11:00. [arithmetic: 1 / tan]
- Try `PEAK` 45 to 48: 1.0 m at noon, 1.15 m at 11:00. Shadows a metre long are what gives a top-down picture its depth, and it is what the style guide asks for. Level ground then gets sin 45 / sin 60 = 18% less sun at noon [arithmetic]: raise the sun's energy to match (1.85 to about 2.2) or accept a softer noon.
- Evidence that it works from above: `/tmp/ke_shots/22_act1_overview_bakery.png`, a high story camera in the arrival scene. A new game starts at 8:00 (`game_state.gd:174`), when the sun is about 27 degrees up [arithmetic]: tree shade is deep and the building has form. It is one picture and the scene may have moved the clock, so test before trusting.
- Cost: none. Longer shadows cover a little more ground; no extra passes.

**A4. Fit the sun's shadow map to what the camera sees. SHOULD FIX. Size S. All levels.**
- Now [arithmetic]: camera 23 m back, pitch 48, fov 32 (`main.gd:123, 136, 364`), so 17 m up. The bottom of the screen meets the ground 18 m along the view, the top 31 m, the corners about 34 m; a tree top is no nearer than about 12 m. The shadow reaches 23 x 2.4 + 8 = 63 m (55 at Medium). With two splits the first ends at 0.08 x 55 = 4.4 m: **it holds nothing on screen and takes half the map.** The second covers 4.4 to 55 m, of which 34 to 55 m is off screen. With four splits, the first two (to 14 m) are just as empty.
- Change at `main.gd:2147`: reach = min(level cap, far visible depth x 1.15), about 39 m at the usual zoom; for the top-down camera set `directional_shadow_split_1` to about 0.6 with two splits, and 0.45 / 0.6 / 0.78 with four. First person and the photo camera set their own reach (`first_person.gd:118`, `cinematic.gd:214`): give them back 0.08 / 0.2 / 0.45 there.
- Picture: each visible split spans roughly 25 to 40 m instead of 65, so about twice the shadow detail on screen [arithmetic, rough]. Bench slats, lamp posts, fence rails and chair legs get shadows with an edge.
- Cost: the same number of passes; the first split now holds objects, so some more shadow draw calls. [estimate: under 0.5 ms]

**A5. Textures on the ground instead of noise. SHOULD FIX. Size M. All levels.** (The 16 Nov item 6.)
- Now: `ground.gdshader`, `region_ground.gdshader` and the hills are procedural colour with a noise normal. The 16 Nov review measured the ground at 4 to 9 ms.
- Change: one tileable colour and normal pair per ground kind (lawn thatch, dry grass, sand ripples, snow crust, forest floor, mud), 1024 px, sampled at two scales, replacing the low-frequency noise calls. The style guide forbids photo textures: paint them in the game's style, as the planks and plaster were.
- Cost: about neutral (texture taps for hash arithmetic). Time it with `--only=perf --perfprobe --perftoggles=ground`. [estimate]

**A6. Blades on the hills. SHOULD FIX. Size M. All levels.** AGENTS.md lists it as not built ("planted at y 0, under the mound"). Lift each blade by `regions.relief(x, z)` when its square is planted. No runtime cost. Proof of need: `49_world_downs`, `75_explore_hilltop`.

**A7. One grading pass. NICE TO HAVE until section 4 is decided. Size S to try. All levels.**
- Try, judging on Medium pictures: AgX (in Godot since 4.4) at exposure about 1.1 with `adjustment_contrast` 1.15, so fire, lamps and sun roll to white instead of clipping to flat yellow; or keep Filmic and lower `tonemap_white` 6.0 to 4.0 for a steeper curve.
- Three grade gradients instead of one, blended by hour: day (neutral), golden hour (today's plum and cream), night (blue-black shadows, warm highlights). The texture is 256 x 1.
- Cost: none; both passes already run. [read]

**A8. A sky with colour, and distance that fades into it. NICE TO HAVE. Size S. All levels.**
- Now the lower sky is cream all day (`main.gd:1137`, `lighting.gd:211-217`) and depth fog takes that colour (`main.gd:1141`), so the first-person horizon is a white void (`52_fps_ahead`, `66_street_ultra_0`, `49_world_range`).
- Try: midday top about (0.22, 0.45, 0.82), midday horizon about (0.62, 0.78, 0.92); cream at dawn and dusk only. Tighten the cloud edge in `sky.gdshader:98` (`thresh + 0.14` to about `+ 0.07`). Set `env.fog_aerial_perspective` to about 0.7 so far things fade to the sky behind them. For the photo camera, lower `fog_density` with height (`49_cinematic_high`).
- Cost: none.

**A9. Stronger contact shading. SHOULD FIX. Size S. Medium and up.** `main.gd:894-899`: `ssao_light_affect` 0.15 to about 0.35 (so it shows in sunlight, under furniture), intensity 2.2 to about 3.0, radius 1.0 to 1.4. Same pass, same samples. [estimate: no cost] Watch for halos round Nora.

**A10. Extend the Cycles light bake. SHOULD FIX. Size M (machine time). All levels.** 153 of 277 props have none. First the four unbaked shop buildings, then Marcus's props, rocks and tree trunks. Below High the bake is the only steady contact shadow there is. No frame cost.

**A11. Snow that is not paper. SHOULD FIX. Size S. All levels.** Snow albedo down to about 0.80 with blue in the shade, fine sparkle from a high-frequency normal, darker glossy ice on the pond. No cost. (`49_world_frostfell` clips 29% of the frame.)

**A12. Mist in proportion. NICE TO HAVE. Size S. Medium and up.** `lighting.gd:19` `MIST_DENSITY` 0.06 to about 0.035; the sun's fog energy 4.5 to about 2.8 (`lighting.gd:143`). `48_light_dawn` should show the woods through the light.

**A13. Wet looks wet. NICE TO HAVE. Size S to M. All levels.** The ground already darkens 28% and gets glossier in rain (`ground.gdshader:110, 115-116`; `region_ground.gdshader:74, 77`; set from `grass.gd:719` and `regions.gd:426`). [read] From above, under an overcast sky, there is nothing bright for a glossy surface to reflect, so `87_weather_rain.png` reads as dimmer, not wet. What is missing: noise-masked puddles on dirt, cobbles and asphalt (flat normal, roughness 0.1, tinted with the sky's colour so they show without SSR), and small splash rings where the rain lands. A few operations a pixel and one particle system. [estimate]

**A14. Small ones. NICE TO HAVE. Size S each.**
- Alpha-to-coverage on the cut-out leaf materials, so MSAA smooths leaf edges (free where MSAA is on; ignored under MetalFX). [estimate]
- Anisotropic filtering: the cobbles, roofs, building skins and planks already ask for it (`cobble_painted.gdshader:7-8`, `roof_tiles.gdshader:10-11`, `building_skin.gd:220`, `house_skin.gd:36`, `planks.gd:38`), but `project.godot` leaves the level at Godot's default (4x). Raise it to 8x or 16x: first person shows the cobbles blurring a few metres out. All levels. [estimate: small]
- Fade scenery out instead of popping: `VISIBILITY_RANGE_FADE_SELF` with a margin on the MultiMeshes (`nature.gd:108`, `regions.gd:862`, `god_mode.gd:687`). Seen in first person and the photo camera only.
- Wind on the hand-placed Tripo trees and palms (they use plain materials): a small vertex sway by height.

### B. Worth it, but they cost something

**B1. Blob shadows under everyone. SHOULD FIX. Size S to M. All levels, most use at Low and Medium.** A soft dark disc (a `Decal`) under each character and animal, gone past 40 m. Below High only one lamp casts a shadow, and people float indoors and under trees. Cost [estimate]: under 0.3 ms for 30; matters more with 100 animals.

**B2. An ambient of its own for every interior. SHOULD FIX. Size M. All levels.** A `ReflectionProbe` with `interior = true` and a warm ambient colour, fitted to each walk-in building and to Nora's house. Inside it the sky's ambient and the blue night fill stop. That fixes the blue fireplace, replaces `_dim_indoors` and `_update_room_fill`, and gives glass something local to reflect. Cost [estimate]: one capture when a building is built, then under 0.5 ms.

**B3. A key light and a soft background in story scenes. SHOULD FIX. Size M. All levels.** One shadowless warm light from the camera's side and a cool rim from behind, set on the speakers when a scene starts; far depth of field in every scene (today only within 9 m, `main.gd:2143`); a faint rim term on skin and hair (`rim_enabled`, about 0.25). Cost only while a scene plays. [estimate: about 1 ms for the blur]

**B4. Water with a shore. NICE TO HAVE. Size M. All levels.** Ponds, swamp pools, the fountain and Sunwell's pool are flat discs (`water.gdshader` reads neither depth nor screen). Fade to the bed colour and add a foam line from the depth buffer on these small surfaces (keep the sea's own shore band), add slow normal ripples, and one static reflection probe by the fountain and the farm pond so water shows trees without SSR. [estimate: small; they cover little of the screen]

**B5. Life in the air. NICE TO HAVE. Size S each. Medium and up (fewer particles at Low).** One small particle system near the camera each: falling leaves in autumn, chimney smoke (the chimneys exist: `main._update_chimneys`), dust in window light, breath in the cold lands, seeds over the meadows. Fireflies already exist and work (`63_perf_farm_night`). Then footprints in snow and sand as decals. [estimate: 0.1 to 0.3 ms each]

**B6. Volumetric fog only where it is seen. NICE TO HAVE. Size S. Medium.** From above the shafts point away from the lens and the volume reads as a grey veil (`63_perf_woods_mist`). Use the height fog Low already has (`lighting.gd:153-155`) for the top-down camera and the volume in first person, the photo camera and low story cameras. This should save time on misty and rainy days, but nobody has measured the fog: measure first.

**B7. A backdrop. NICE TO HAVE. Size M. All levels.** A ring of low hills and tree line past the map's edge, and a mountain range that is more than grey streaks. A few thousand triangles. First person and photo camera only.

**B8. Marcus's house walls. SHOULD FIX (shared with the asset reviewer). Size M. All levels.** Painted plaster with a normal map, skirting, a darker band where wall meets floor. It is the one interior that looks like a prototype (`67_walkin_*`).

**B9. A skinned-model LOD. SHOULD FIX. Size M. All levels.** See RF7.

**B10. Sharpness in full screen. NICE TO HAVE. Size M, needs pictures first (RF5).** A light sharpen after MetalFX, or hidpi on with 3D upscaled straight to the panel's pixels so the HUD is native. The second raises the cost of every pass after upscaling.

### C. What I would not do on this hardware

- SDFGI, SSIL or SSR at Medium: they are the draw-call gap to High, and section A buys more for nothing.
- Baked lightmaps or VoxelGI: the world is edited in game, roofs lift, the player builds, the sun moves.
- Skin subsurface scattering, TAA, volumetric clouds, parallax or tessellated ground, planar reflections for the sea.
- Auto-exposure: the exposure is authored by hour, and it would fight the night and the snow.
- More lamp shadows: 38 shadowed lamps once took half the frame (AGENTS.md, measured 16 Nov).
- Scattering the detailed Tripo trees: measured at 3 fps (AGENTS.md).

## 7. The first five, for the biggest jump at Medium

1. **A2**: the stipple.
2. **A3 + A4 + A9**: lower sun, fitted shadow map, stronger contact shading. This is the "deep shadows" item.
3. **A1**: the night, after the matched test.
4. **A5 + A6**: ground textures and blades on the hills.
5. **B2 + B1**: interior ambient and blob shadows.
Before any of it: the decision in section 4 and the `--only=look` pictures of RF3, so each change is judged at Medium.

## 8. A look for each level, in one line

- **Low**: clean and graded: a fitted two-split sun shadow, blob shadows and the baked AO in place of SSAO, height fog, textured ground.
- **Medium**: the designed look: long crisp sun shadows, strong SSAO, a dark night with warm lamp pools and one lamp shadow, interior ambient, height mist. No GI.
- **High**: Medium plus bounce and shade (SDFGI in 3 cascades, SSIL), SSR on water, volumetric shafts, four splits.
- **Ultra**: High plus furniture shadows indoors, four lamp shadows, 4096 shadows to 70 m, depth of field in every scene.

## 9. Other rendering notes [read]

- Global setters: SSIL quality and the fog volume size are set back for Ultra each time (`lighting.gd:106-111`); the sun's soft filter is 4 at every level by choice; the DOF quality setter (`main.gd:6547`) is only in a developer tool (`--photoframes`). No leak found.
- Glow is on at Low; the 16 Nov review suggested off. With A1 it earns its place.
- The sky's uniforms are written every frame (`main.gd:1151-1160`, cloud drift included), and Godot re-filters the sky's light when its material changes. Worth one probe run with the writes at twice a second. [estimate]
- With A1, the town at night will lean on window glow, and below High shut shops' lights are off from outside (`Interiors.lights_off`). Check `63_perf_town_night` again after A1.
- Before anyone tunes costs, one quiet run of `--only=perf --perfprobe` is needed. Only B6 and B10 depend on it.
