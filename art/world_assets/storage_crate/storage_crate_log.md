# Storage crate — Production Log

## Config
- Type: prop (static), game asset for Knitting Empire (Godot 4.7)
- Target: glTF/GLB in assets/props/storage_crate.glb, uncompressed (Godot cannot import Draco)
- Style: stylised, hand-painted, cozy; the farm props' woods
- Used by: scripts/food.gd (the crate by Nora's door that holds up to 100 pieces of food)

## Reference
- Asked for (Alex, 2026-12-01): "add storage crate outside house (render in blender with kiln + chatgpt skill)".
- ChatGPT picture: NOT made. The browser pane was not signed in to ChatGPT on 2026-12-01, so there is no
  reference image. Built instead from how a real lidded vegetable crate is made. Redo against a ChatGPT
  picture once Alex is signed in; this one is a first version, not a copy of a reference.

## Intent
- A lidded produce chest, 1.0 x 0.62 m body, 0.67 m to the lid: four boards a side with a gap between
  them, corner posts as feet, a boarded lid on two battens, two strap hinges, a hasp, rope handles.
- Palette: boards #b9814a, lid #a8733f, posts #96643a, iron #2f3136, rope #c9b182, inside #2a1d14.

## Pipeline
- Method: scripted (Blender 5.2, art/world_assets/storage_crate/build.py; helpers kelib.py, craftlib.py)
- Build: 4,332 triangles, 1.156 x 0.718 x 0.667 m, six materials, three 256 px painted woods with normals
- Front -Y, origin at the centre of the base on the ground
- Light bake (art/world_assets/light_bake): not done yet. light_bake/build.py carried another session's
  uncommitted edit on the day, so the crate was not added to its PROPS list.
- Review round 1 (review/hero.png, back.png, top.png, game.png, clay.png; my own reading, no fresh reviewer):
  reads as a slatted wooden chest from the game's camera; hinges on the back edge and hasp on the front
  line up with the lid; rope handles hang clear of the boards; nails sit where boards cross the posts.

## Realism pass (AGENTS.md: every Blender creation, 2026-11-29)
Checked part by part against a real slatted vegetable storage chest:
- Boards nailed outside corner posts, gaps for air: as real. Kept.
- Posts run to the ground as feet, the floor 5 cm up: real crates stand off wet ground. Kept.
- Dark lining box inside: not a real part. It is there so the gaps show shadow instead of daylight
  through an empty model; it cannot be seen as a shape. Kept for that reason.
- Lid boards run the long way with two battens across: as real. The battens sit on top, where a real
  lid more often has them underneath; on top they show from the game's high camera, and chest lids are
  built both ways. Kept, noted.
- Strap hinges: leaf on the lid, knuckle on the back edge, leaf down the back board. As real.
- Hasp: strap over the lid's front edge onto a staple. As real; no padlock (nothing in the game locks it).
- Rope handles: a loop through each end, knots against the board. As real.
- Nothing says "food" on it (no stencil, nothing showing). A real crate wouldn't either; if Alex wants
  it to read as the food store from afar, that is a design choice for the reference picture.

## Rebuilt from a ChatGPT reference (2026-12-02)
- Reference: ref/crate.jpg, made in ChatGPT in Alex's Chrome on 2026-12-02 (he was signed in there).
  A chunky honey-orange chest: three wide boards a side with gaps, a stout post outside each corner
  with dome bolts, a thick three-plank lid propped open, iron bands and a ring hasp on the lid, rope
  handles through iron eyes, turnips, carrots, a pumpkin and tomatoes heaped inside.
- Build: 19,360 triangles (the vegetables are most of them), 1.22 m wide, the lid open 52 degrees.
  The vegetables are the bag icons' own builders (item_icons/make_icons.py) and the crops' turnip
  bulb and pumpkin, on a bed of straw.
- Light bake: done (light_bake PROPS and Lighting.BAKED list it), 512 px atlas.
- Review: review/hero.png, top.png, game.png, back.png, clay.png, and in the game
  (--only=food, 92_food_crate.png). My own reading, no fresh reviewer.
- Against the reference: same parts in the same places. Differences: the wood's painted grain is
  plainer (ring knots, no brushwork), the rope is smooth where the reference's is twisted, and the
  vegetables are fewer and simpler.

### Realism pass on the rebuild
- Posts outside the corners with a bolt into each board's end: how a heavy crate is built. Kept.
- A lid propped half open would fall shut: the reference shows nothing holding it. Added a flat iron
  stay inside each end, rim to lid, as a real chest has. Kept.
- Iron bands over the lid wrapping its front edge, hinge pins and leaves at the back: as real.
- The hasp hangs from the open lid's front edge with its ring: as real for an open hasp.
- Rope through iron eyes: as real.
- The food showed even with the crate empty. Fixed the same day (Alex: "Yes, hide them"): the heap
  and its straw are a part of their own, `food`, which scripts/food.gd hides while nothing is stored;
  a thin dark lining inside the boards replaced the solid dark block, so the empty crate shows its floor.
