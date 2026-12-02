# Tree stump — Production Log

## Config
- Type: prop (static), game asset for Knitting Empire (Godot 4.7). Stands where a maple or spruce was felled.
- Target: `assets/props/tree_stump.glb`, uncompressed (no Draco), one mesh, one material, both 1024 px maps
  (base colour, normal) embedded as PNG the way `storage_crate.glb` carries its textures.
- Skill: `.claude/skills/blender-image-to-3d` (kiln), phases 0 to 5, 9, 10. Nobody was there to approve
  gates: each was passed on its numbers and the sheets are kept in `review/`.
- Reference: `ref/stump.png`, one perspective picture. Brief: `asset-brief.md`.

## Rebuild
```
sh art/world_assets/tree_stump/rebuild.sh     # master, meshes, validate, bake, GLB -> assets/props, roundtrip (about 2 min)
sh art/world_assets/tree_stump/gates.sh       # every review picture and number below (about 5 min, Cycles on the CPU)
```
- `shape.py` the surface and every measured constant (plain numpy); `build.py` the Blender side;
  `fit.py` projects `shape.py` through the reference camera without Blender and measures renders;
  `tune.py` the coordinate descent that fitted the constants; `review.py` renders the delivered GLB.
- `out/*.blend` (42 MB each) are ignored by the folder's own `.gitignore`; `rebuild.sh` makes them again.

## Result
- 4,200 triangles (2,161 points in Blender, 2,311 after the GLB splits the UV seams), one material `tree_stump`,
  images `tree_stump_color` and `tree_stump_normal`, 1.36 MB.
- Box in Blender (X, Y, Z): -0.481..0.516, -0.453..0.476, -0.030..0.420 m. In the GLB (Y up):
  X -0.481..0.516, Y -0.030..0.420, Z -0.476..0.453. Above the ground: 1.00 wide x 0.93 deep x 0.42 tall.
- Front (the side the picture shows) is -Y in Blender, +Z in Godot. Origin: centre of the trunk on the ground.
  Nothing is under z = 0 but the 3 cm root skirt.
- Sizes used: cut top with its rim 0.618 m across by 0.623 m front to back (measured on the rim's outer
  row; its radius runs 0.253 in the deepest notch to 0.314, mean 0.302), 0.42 m tall, roots 1.00 m across. **The task asked for roots about 1.15 m across; this is 13 percent under.** The picture's top is
  737 px and its roots 1176 px, 1 : 1.60; with the top at 0.62 the picture's roots are 1.00 m. The top and the
  height were held (the top is what replaces a trunk), the roots left where the picture puts them.

## Phase log

### 0 Brief
`asset-brief.md`. Camera fitted, not read off: azimuth 0, elevation 18.6 degrees, 85 mm (the task said
about 25 degrees; in the first scan, before the constants were tuned, 24 degrees scored 0.75 to 0.87 against
0.81 to 0.90 at 16 to 20, and the tuned model scores 0.97 at 18.6. The top's ellipse alone says 19.4).

### 1 Calibration
`init_master.py`: `out/PR_TreeStump_master.blend`, 1 unit = 1 m, Z up, front -Y, ruler at 0.42 m, the
reference as a plane, game camera az 30, elevation 50, 50 mm.

### 2 Blockout and silhouette (LOW's own shape, clay, reference camera) — `review/02_blockout/`
- compose_review (boxes aligned): IoU **0.969**. Band widths, render minus reference over the height, top
  to bottom: +0.090, +0.039, -0.004, +0.004, -0.004, +0.020, +0.024, +0.039, 0.000, +0.066.
- Width-registered (`fit.py`: scaled by box width only, ground lines together, so a wrong height shows):
  IoU **0.974**, height 0.993 of the reference's, worst band 0.061.
- Gate: IoU over 0.85 passes. Bands: eight of ten are inside 0.05. **Two are not: the top band (+0.090)
  and the bottom band (+0.066).** The top band's cause is not established: HIGH has the same outline and
  reads +0.012 there, and the width-registered measure of this same render reads +0.009, so it is most
  likely how the box alignment lands on the far rim's thin sliver, not a shape error; it is still the
  worst number on the delivered mesh. The bottom band is the two front root toes, which the model makes
  rounder and wider than the picture's. Left as measured.
- The skirt under the ground is left out of the gate meshes (`GATE_LOW`, `GATE_HIGH`): the picture's
  stump stands on its ground.

### 3 Forms (HIGH, clay) — `review/03_forms/`
- compose_review IoU **0.971**; bands +0.012, +0.023, 0.000, +0.016, +0.004, +0.016, +0.012, +0.031,
  -0.012, +0.047. Width-registered IoU **0.973**, height 0.996, worst band 0.046.
- Gate (forms): IoU over 0.90 passes. Bands within 0.03 but for two: +0.031 at 75 percent of the height and
  **+0.047 at the bottom** (the same front toes).
- Built: 528k faces. Bark columns between the cracks, ten root lobes that run up the trunk as ribs, the
  rim 2 cm proud and notched, cracks cut into the face, two knots, soft bark ridges.
- Tried and dropped: "knuckles" along the roots (a lump noise on the radius). It read better close up
  and took the IoU from 0.97 to 0.95 with the bottom band at +0.31, so it came out.

### 4 Topology — `review/04_validate.json`, `review/04_topology/`
- LOW is the same surface sampled 120 columns (3 degrees, so every crack lands on a column) by 18 rings,
  triangulated before the bake. 4,200 triangles (budget 3,000 to 6,000, asserted in `build.py`).
- validate.py: 0 FAIL, 1 WARN ("no material": the master's LOW gets its material from the bake).
  120 boundary edges: the bottom of the skirt is open, under the ground.
- Root lobes, rim scallops and crack notches are geometry; ridges, rings, face cracks and knots are in
  the normal map (the knots keep 40 percent of their relief in LOW).

### 5 UVs, bake, material — `tex/`, `review/final/`
- UVs are written from the surface's own coordinates: the top (face and rim) looked at from above, a disc
  at 614 px/m; the bark in two strips, front half under back half, seams at the two sides. About 30 percent
  of the sheet (right of the disc) is unused.
- bake_maps.py: normal HIGH to LOW (cage 2 cm, rays 6 cm) and base colour from HIGH's painted vertex
  colours, colour pass only, so no light is in the base colour. Crease and groove darkening is painted
  from the shape (how deep between roots, how deep in a groove), not from a light.
- Material: base colour, normal (OpenGL), roughness 0.85 constant, metallic 0.
- Colour against the picture, same boxes, the delivered GLB under one sun and an even sky
  (`review/final/colour_compare.json`, sRGB medians, render minus reference):
  face centre -14, 0, +10; bark front -23, -7, +11; bark right -50, -20, +4; root front +16, +12, +10;
  crease front +9, +15, +22; knot -1, +11, +27; moss +29, +14, +29. The picture is a lit painting with a strong key from the
  upper left, so its right side is as bright as its front; the render's right side falls off. Blue runs
  10 to 27 high everywhere: the render is less saturated than the picture.
  ("face front" reads -55, -64, -35 because the box lands on one of the model's cracks.)

- **Not done from the skill's Phase 5 gate:** the moving-light material turntable and the UV checker
  render. In their place: `review/final/left_seam.png` and `right_seam.png` look straight at the two UV
  seams (no line shows in either, and the second knot, which the left seam crosses, is whole), and the
  two maps were read for black or missed texels (none).
- A last colour-only pass after the first full review: moss from 42 to 70 percent and over a wider band
  (it now shows as olive patches low between the roots, still weaker than the picture's: the moss box
  reads +29, +14, +29, browner than the reference's), and the knot's ring narrower, higher and lighter.

### 9 Export and round trip — `review/09_roundtrip/`
- `build.py -- export` renames to the game's names and writes the GLB; `out/stats.json`.
- roundtrip.py: one mesh, 4,200 triangles, both images arrive, height 0.45 (0.42 and the skirt).
  It exits with **one error by design: "geometry sits 0.030 m below the ground plane"**. That is the skirt
  the task asked for.

### 10 Acceptance — `review/final/`
- `compare_ref_material.png`, `compare_ref_clay.png`, `compare_ref_grey.png`: the delivered GLB from the
  fitted camera beside the picture. IoU 0.969 (compose), 0.974 (width-registered).
- `game.png` (az 30, elevation 50, 50 mm) and `game_90px.png` (the stump 91 x 90 px, on grass green, in
  grey, and enlarged): the pale top, the notched rim and the root toes all read at that size.
- `back.png`, `top.png`, `left_seam.png`, `right_seam.png`, `ref_material.png`, `ref_clay.png`.
- Not done, outside this task's scope: Godot import (`.import` file), the light bake
  (`art/world_assets/light_bake`), the row in AGENTS.md's generated-assets table, any game code.

## Where it does not match the picture
- Bark: the picture's bark is richly painted, with brush texture, wrinkles across the roots and roots that
  fork. This one has smooth soft ridges and plain round-backed roots. It is the largest gap.
- Cracks: the picture has six or so long, irregular cracks, some kinked. These are straight wedges.
- Rim: the picture's bark segments are irregular blocks of different heights; these are even scallops.
- Knot: present where the picture has it, a dark hollow with a raised lighter ring; softer than the
  picture's crisp oval ring. The second knot, edge-on in the picture, is a full second knot here and shows
  beside the first from the left.
- Moss: olive patches low in the creases, fainter and less green than the picture's.
- Saturation and the right side's brightness, as measured above.
- Root span against the task (1.00 m, not 1.15), and the two silhouette bands over tolerance.

## Inferred (never seen in the picture)
- The whole back: four roots (two placed only by the flanks they show at the left and right silhouette, two
  guessed), the back bark, six of the thirteen cracks.
- The underside: none. Open under a 3 cm skirt.
- Depth of cracks and grooves, the roughness, and the real size (the task's).

## Realism pass (AGENTS.md: every Blender creation, 2026-11-29)
Checked part by part against a real sawn stump:
- Root flare with buttresses running up the trunk and creases between: as real. Kept. Ten roots is many
  for a trunk this size (four to eight is usual); the picture shows six in its front half, so kept.
- Root toes ending 20 cm out: a real stump's roots run on under the ground. They do here too: the skirt
  goes 3 cm under, so the toes dive in and nothing ends in mid-air or shows a gap on grass. Kept.
- Radial cracks, widest at the bark and closing toward the pith: as real drying checks. **Changed:** the
  first build gave all thirteen rim cracks a length of 0.18 to 0.24 of the radius or more, a regular
  thirteen-spoke star no stump has. The six minor ones are now 0.10 to 0.14, barely past the bark, leaving
  seven long checks of different lengths.
- Growth rings: 13 across 27 cm is 2 cm a year, far wider than a real maple's. Kept as the picture has
  them: real spacing would be under a pixel at 90 px. Their relief in the normal map was cut from 0.9 mm to
  0.12 mm: a sawn face is flat, the rings are colour. Their centre is off the trunk's centre, as real.
- **Bark standing 2 cm proud of the cut: not real.** A saw cuts bark and wood flush; old stumps even lose
  bark at the rim. The picture has it and the task names it, so it stays. Logged as a conflict the
  reference wins.
- Knot low on the trunk: a branch scar, as real. Kept.
- Moss low in the creases, where water sits: as real. Kept.
- No saw marks, no hinge or felling notch on the face: a real felled stump has both. The picture has
  neither. Not added.
- "Knuckles" on the roots would be real, and were dropped for the silhouette (phase 3).
Verdict: reads as a cartoon of a real stump. The proud bark rim and the wide rings are the picture's
stylisation, not mistakes to fix here.
