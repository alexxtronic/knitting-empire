# seed_tin — Production Log (2026-12-05, play-test note 17)

## Config
- Prop (static), GLB in assets/props/seed_tin.glb, uncompressed; origin at the base centre, front -Y in Blender (+Z in Godot).
- Source: no reference image; brief from Alex's note: a real model for Gran's seed tin instead of the code-built boxes
  in catalog.gd `_seed_tin()` (0.20 x 0.14 box, 0.16 tall).
- Method: scripted (build.py, bmesh lathe on an oval, numpy-painted maps), Cycles review with review.py.

## Design
- Oval 0.200 x 0.140 m, 0.150 m tall (body 0.118 + lid skirt overlapping the neck, lid top at 0.1495).
- Cream enamel body, a rolled bead at the foot, a stepped neck the lid fits over; green lid with a rolled rim,
  a flat dome and a faded ring of old lettering; a seed-packet label band round the front (sprigs, three kinds of
  flower, a stencilled title in block bars); a manila tag ("Seeds", a scribble at this size) on a string at the neck.
- Wear: paint rubbed to bare tin on the foot bead, neck shoulder and lid rim, chips, rust speckle, stains, three
  soft dents in the shell (displaced geometry) and one on the lid.
- ~2.1k triangles, 3 maps (body 1024 x 512, lid 1024 x 512, tag 256 x 128), flat roughness per material (0.5 / 0.45 / 0.9).

## Realism pass
Compared with real vintage biscuit / seed tins (oval Huntley and Palmers style tins, Burpee seed tins):
- Real ones have a rolled bead at the foot and at the lid's rim, a lid that overlaps the body by a centimetre or two
  rather than sitting flush, and print that is lithographed straight onto the metal: kept all three.
- Real ones show wear at the lid rim and base first, and rust speckle where paint has gone: kept; dents are shallow
  (2 to 3 mm), as on a tin that has been kept in a kitchen rather than dropped.
- Cut/changed: the first idea of a wide shoulder looked like a hat box, so the body walls run nearly straight with a
  slight proud middle; lid dome is flat, not domed, as real biscuit tins are.
- Weaker than a real tin: the label is plain flat paint with no embossing; the lid has no thumb-lift notch; the tag
  string is a straight stub, not a loop round the neck. All are invisible at 20 cm in the game's camera.
- Review: review/front.png, q_right.png, top.png (Cycles, white-ish sky; overexposed on purpose, wear reads).

## Pipeline
- build.py -> out/seed_tin.glb -> copied to assets/props/. Light bake: `light_bake/build.py -- seed_tin`
  (added to its PROPS: reach 0.3, stands on ground). Then Godot --import.
- NOTE: scripts/lighting.gd `BAKED` is not extended (not touched); add "seed_tin" there to make --only=light verify it.
