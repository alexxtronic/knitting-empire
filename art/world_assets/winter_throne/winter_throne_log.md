# The Spirit of Winter's throne (2026-12-01)

Alex: "Spirit of Winter usually sitting on a large wooden throne when she comes to him (make it in blender
with kiln workflow)". No reference image: a large rustic joined throne in weathered dark oak, in the
project's own style (script-built, numpy-painted maps, like cozy_decor). Front -Y in Blender (+Z in Godot).

## Brief and measurements

- He is `assets/winter_hyper_eyes.glb`, 1.95 m to his hat's tip. Measured in his SitIdle loop (posed mesh,
  frames 1 and 25): his soles 0.37 m under his origin, his hips 0.32 m behind it, his coat's back 0.52 m
  behind it, his sleeves 0.57 to 0.64 m out each side.
- So: a dais 1.70 x 1.45 x 0.16 m his feet rest on; the seat top 0.38 m above the dais (0.54 m from the
  ground); the arms' top 0.28 m over the seat; the back posts to 2.42 m, finials to 2.67 m.
- His origin sits at SIT = (0, -0.14, 0.54) in the throne's space (Godot: 0.14 m toward the front, 0.54 up).

## Blockout and build

The joinery of a real chair, large: back posts floor to finial in one piece; front legs rising to carry the
arms; seat boards (four, front to back) on aprons tenoned into the legs, pegs showing; side and back
stretchers low down (none across the front, where his feet go); arms tenoned into the posts with a framed
panel under each; the back in two tiers of upright boards between a low rail, a middle rail and an arched
crest rail; a birch snowflake let into the crest; carved bands where the arms meet the posts; the dais a
frame of beams under eight boards, iron nails at the board ends, iron corner straps on its front.
14,452 triangles; materials throne_oak (512 px plank map + normal), throne_endgrain (pegs), throne_birch,
throne_iron, throne_fur.

## Review rounds (review/sheet.png: three-quarter, back, close on the arm joint; seated front, side, three-quarter)

Round 1:
- The sheepskin, dropped by cloth simulation over the crest, crumpled into a rag on top of it. A real pelt
  thrown over a narrow rail slides off or hangs; this read as neither.
- The arm panels' rails and stiles had faces in one plane: black squares where they crossed.
- The arm scrolls showed a big end-grain spiral on their sides. A scroll carved from the arm's own board
  shows side grain there.
- He sat about 15 cm forward of the back.

Round 2 (fixes): the stiles stand 3 mm behind the rails' faces; the scrolls take the oak's side grain
running front to back; SIT moved 6 cm back; the cloth simulation, with less friction, lost the pelt off the
rail entirely (it fell to -8 m), so the sheepskin is now laid out from the arm's own section: a short fall
inside toward the seat, over the rounded top, down the outside of the panel in soft folds deeper toward the
bottom, its hang uneven and shorter at the two ends like a real pelt's.

Round 3: passes. Nothing floats: every rail ends in a post or leg, the seat rests on the aprons, the pelt
lies on the arm, the dais boards rest on their frame.

## Realism pass (Alex's rule, 2026-11-29)

Compared with real joined oak armchairs and Scandinavian high-backed chairs: the back posts and front legs
carry the load to the floor as a real chair's do; the pegs sit where drawbored tenons would be; a real
throne this tall would want the back stretcher it has. Changed by the pass: the sheepskin (round 1 to 2),
the scroll grain, the panel frames. Left as is: the finials are a simple turned acorn (no carving detail
at the game's distance); the oak is a hand-painted map, not a scan, to match the rest of the props.

## Not done

- No light bake (art/world_assets/light_bake): the hamlets' own buildings and props aren't baked either.
  Add `winter_throne` to its PROPS and to `Lighting.BAKED` if Rimefall's props are ever baked.
