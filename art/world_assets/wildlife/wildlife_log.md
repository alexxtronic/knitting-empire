# wildlife — Production Log

## Config
- Type: creatures (rigged, animated), game assets for Knitting Empire (Godot 4.7)
- Target: GLB in assets/wildlife/, uncompressed (Godot cannot import Draco)
- Tier: balanced (about 13.7k triangles per animal, 7.7k per bird; one 1024 px colour and normal
  map per animal, one 512 px colour map per bird)
- Style: stylised, soft and fluffy, cozy (the farm dog and the sheep are the template)
- Mode: auto

## Brief
- Alex, 2026-11-14: "I want birds that fly away whenever you walk near them. I want animals that will
  be using to make wool of different rarities ... sheep have to be the most common ... Scale the
  rarities like any other game with the ultra rare, common, rare, legendary mythic as the most rare.
  Use the screenshot for inspiration generate the assets with ChatGPT as images in our style, and then
  render them in blender using the kiln skill ... scattered them throughout the game world in order of
  their rarity".
- The screenshot was a list of fur animals: mink, fox, chinchilla, coyote, rabbit, raccoon, beaver,
  sable, lynx. Rarities chosen here (Alex left them to us): Common sheep and rabbit; Rare fox and
  raccoon; Ultra Rare beaver, coyote and mink; Legendary sable and lynx; Mythic wild chinchilla.

## Reference images
- ref/<id>.png: one ChatGPT sheet per animal (side view on the left, front three-quarter on the
  right, white ground), asked for in the game's style: chunky, soft, big friendly eyes, fluffy fur.
- ref/birds.png: a house sparrow, a robin and a herring gull standing in side view, and the sparrow
  in flight.
- Assumptions: real sizes from the animals (fox 0.68 m to the ear tips, rabbit 0.42 m, lynx 0.9 m,
  chinchilla 0.32 m; sparrow and robin 0.2 m, gull 0.42 m: birds a little over real size so they read
  from the game camera). The backs and far sides are not shown; they mirror the near side.

## Source
- Method: scripted (Blender 5.2, build.py with species.py, gait.py and review.py; birds.py for the
  birds). No hand edits: every number is in species.py or birds.py.
- Bodies: metaball ellipsoids and tapered leg capsules measured on each reference's side view (u from
  the nose, v up from the ground, in units of the figure's height), converted, thinned and roughed into
  fur clumps. Ears, eyes (glossy, lined), nose, teeth and the beaver's paddle are their own parts.
- Paint: per point, by part and position (species.py), baked in Cycles to colour (with a share of
  the ambient occlusion) and a fur-clump normal map.
- Rig: kiln bone names, bone heat, rigid head (only the head, snout, cheeks and neck). Loops Idle,
  Walk and Run, every paw solved to its spot on the ground (gait.py); each loop prints its STRIDE, which
  data/wildlife.json holds so the game plays it at the rate that keeps the paws planted.
- Birds: body and head metaballs, cone beak, tail fan, stick legs and toes, open wings as their own
  meshes on wing bones (spread and flapping in Fly, scaled to nothing in the shoulder in Idle; the
  folded wings are painted on the sides). Loops Idle (looks about, pecks, flicks its tail) and Fly.

## Gates (side view on the reference's own grid, review/<id>/gate_side.png)
| Animal | IoU | Walk / Run STRIDE m/s | Notes |
|---|---|---|---|
| fox | 0.869 | 0.515 / 1.705 | passes the 0.85 blockout bar |
| raccoon | 0.836 | 0.465 / 1.542 | mask band sloped to the reference's |
| beaver | 0.838 | 0.274 / 0.779 | paddle seen edge-on from the side (see deviations) |
| sable | 0.837 | 0.404 / 2.193 | |
| mink | 0.820 | 0.380 / 2.060 | |
| chinchilla | 0.818 | 0.516 / 1.277 | |
| rabbit | 0.792 | 0.591 / 1.463 | ears turned out and widened in round 2 |
| coyote | 0.784 | 0.673 / 2.229 | legs near straight at rest: the Run crouches 0.116 m |
| lynx | 0.735 | 0.681 / 2.257 | the reference's legs and ruff are fuller than metaballs give |

## Review rounds
- Round 1: ears were thin spikes seen edge-on → a `turn` (yaw outward), broader pointy and long
  profiles, bases set on the head's surface. A white sheet hung from the fox's tail tip: the rigid head
  plane caught tail points → the rigid head now takes only head, snout, cheek and neck points.
- Round 2: rabbit Run missed a paw by 10 mm (hind crouched too deep) → shorter hop. One failing
  animal stopped the batch → each builds on its own and the batch fails at the end.
- Round 3 (lynx, chinchilla): lynx ears horn-like and its ruff white → broad cat ears with black
  tips, a warm cream ruff; the chinchilla's ears small → big round discs turned out to the side.
- Birds round 1: tails read as sticks from the side, a shadow line on every flank (the spread wings cut
  the body during the occlusion bake), bodies too round → tails given depth at the rump, wings moved
  out of the way for the bake, lower longer bodies with a fuller neck. Round 2: the robin's orange
  stopped at a band (the back paint covered its face) → orange face and breast with a grey edge.
- Reviewers: my own reading each round against the reference sheets, no fresh reviewer subagents (as
  with the earlier props).

## Deviations
- The reference "side" views are drawn in slight perspective, a little from the front; the gates
  measure against them as if orthographic, which costs a few points on every animal.
- The beaver's flat paddle is edge-on in a true side view, so it shows as a thin line where the
  reference (seen a little from above) shows its scales.
- No whiskers: single-pixel strands shimmer at the game camera's distance.
- Birds' folded wings are paint, not geometry.

## Optimize
- Skipped for the game copy (no Draco, no WebP), as with every Godot asset.

## Tripo rebuild (2026-11-14)
Alex found the metaball animals above "terrible, low poly" and asked for the sheep's quality, made in
Tripo, five animals to an image to save credits. `build.py`, `species.py` and `birds.py` no longer make
the game's models; `gait.py` still keys the loops.

- Pictures: three ChatGPT lineups in `tripo/ref/` (one row, all facing left, plain background):
  coyote, lynx, fox, raccoon, beaver; rabbit, sable, mink, chinchilla, gull; and lynx again (its first
  ear tufts came out of Tripo as antlers), a sparrow, a robin and a sparrow and a gull in flight.
- Tripo Studio: H3.1 Best Quality, Ultra mesh, 4K PBR textures with the lighting removed, 300k
  triangles; three generations at 55 credits each. Each animal got 42k to 80k faces.
- `tripo_split.py`: welds the export, cuts it into its five loose parts, turns each to face -Y (Tripo
  keeps the three-quarter pose it was drawn in: lined up by the long axis of the feet, with `YAW`
  corrections for the raccoon and the chinchilla), scales it to its game height and renders grid views.
- `tripo_build.py`: thins to 30k triangles, bakes Tripo's colour and normal detail at 2048 px, places
  the joints from `HAND` (read off the grid views; the automatic tail and trunk tracing ran across the
  body), skins by bone heat with a rigid head, keys Idle, Walk and Run with `gait.py`, exports.
- `tripo_birds.py`: one rig carries the standing bird (Body, Head) and the bird in flight (FlyBody,
  WingL, WingR); Idle scales the flier to nothing and pecks, Fly scales the stander to nothing and
  beats the wings. The robin flies on the sparrow's wings with its pale feathers turned orange.

Rounds:
- Rabbit, sable, mink: the bounding Run's crouch left a lifted paw too close to the shoulder to reach
  (missed by 2 to 15 mm) → the stride and lift shorten 12% at a time until every paw lands.
- Rabbit: its long ears made it bounce like a 42 cm animal and its near-straight legs crouched it flat
  → motion scaled by the hips (`U = min(H, hips / 0.35)`), a shorter higher hop, elbows and knees bent
  further off the line to the paw (`bend`).
- Gull: the beak tip lay outside the head's weights and bent when it pecked → the head reaches past
  the beak tip. Robin in flight: the first recolour caught 2% of the map → 16%.
- In the game (`--only=wildlife`, 16 checks pass): the lynx's short tufts still read a little twiggy
  close up; the fox's inner ear is dark where the bake reached into the fold.

## Shorn forms (2026-11-16)
Alex asked for every shearable animal "in naked form as well for after she sheers them for wool",
made in one large sheet to save Tripo credits. Wild sheep reuse `sheep_sheared.glb`.

- Picture: a 3 x 3 grid of the furry animals' own renders went to ChatGPT, which drew each one shorn
  in the same pose and facing (`tripo/ref/shorn_1.png`: coyote, lynx, fox; raccoon, beaver, rabbit;
  sable, mink, chinchilla). One Tripo generation, 55 credits, same settings as the lineups.
- `tripo_split.py --rows 3`: the parts are grouped into rows by whichever axis (z or y) leaves the
  widest gaps, then read left to right. `level()` stands each animal on its four paws (a plane fitted
  through the lowest point in each quarter of its footprint): Tripo had tipped the fox 1 to 2 cm onto
  its forepaws, which pushed its right hind paw out of the ground band, both hind legs onto one side
  and the Idle's leg past its full length. Each shorn animal is scaled to its furry self's height to
  the ear tips (`SHORN_HEIGHT` for a factor where that doesn't fit; none needed).
- `tripo_build.py`: a `<id>_shorn` takes its species' settings from the furry id; its joints are its
  own `HAND` entry, read off its own grid views (the bodies are slimmer). All nine built first time
  after the fox's tilt was fixed: legs at most 95% straight, paws within 0.75 mm.
- In the game: `wild_animal.gd` loads both models, shows one and stops the other's loops, and swaps
  on a comb, on being penned, on coming into view and every couple of seconds (the day turning over
  grows the coat back). The shorn model plays its own strides (`shorn_stride`).

## Wolves (2026-11-16)
Alex: "generate 3 wolf assets (one small, one medium and one large and scary) in chatgpt in our style
and render in tripo, rig like the dog". For the night wolves (docs/DIRECTION.md: a small chance each
night that a wolf kills one of her animals; she can scare them off, and later tame them to round up
animals for her).

- Picture: `tripo/ref/lineup_4.png`, one ChatGPT lineup (lineup_1 attached for the style): a grey and
  cream pup, a grey timber wolf, and a charcoal alpha with a bristling mane, head lowered, snarling,
  amber eyes. All facing left on white.
- Tripo Studio: H3.1 Best Quality, Ultra mesh, 4K PBR, one generation (55 credits): 1.95M faces.
  The export (`wolf pack 3d model.glb`, 67 MB) stays in Alex's Downloads.
- `tripo_split.py -- <export> wolf_small wolf_medium wolf_large`: three clean pieces (262k, 583k, 1.1M
  faces), turned 59, 42 and 37 degrees to face -Y. Heights to the top of the head (the large one's
  mane): 0.55, 0.92 and 1.25 m; lengths nose to tail 0.69, 1.29 and 2.24 m.
- `tripo_build.py -- wolf_small wolf_medium wolf_large --render`: dog gait, three tail bones, `HAND`
  joints read off each side view on its 5 cm grid (`--bones` checked before the bake). The large wolf's
  nose hangs below its neck; the nose search found it (y -1.325, z 0.699), so no `FIX` was needed.
  30k triangles, 2048 px colour and normal, 19 bones each.
- Review sheets: `review/<id>/tripo_sheet.png`, laid out by the new `tripo_sheet.py` (Idle, Walk and
  Run, side and three-quarter, four frames each). Every paw planted (0.00 mm), legs at most 95%
  straight, the heads turn in one piece and the large wolf's mane and snarl hold together.

STRIDE (m/s) for the wolves session (data/wildlife.json `stride`, if they go in there):

| Wolf | Walk | Run | Height | Walk / Run crouch |
|---|---|---|---|---|
| wolf_small | 0.535 | 1.773 | 0.55 m | 0.034 / 0.041 m |
| wolf_medium | 0.764 | 2.532 | 0.92 m | 0.059 / 0.075 m |
| wolf_large | 0.843 | 2.792 | 1.25 m | 0.058 / 0.065 m |

- Not added to `data/wildlife.json`: that file places the wild animals and the autotest checks its tiers
  and counts; the wolves session wires them in.

## The cashmere goat (2026-12-01)

Alex: "a legendary Cashmere Goat (the rarest animal in the game that produces the rarest wool for
sweaters called Cashmere)". Source: Alex's Hyper3D (Rodin) export (`base.obj`, 500k faces, with
`texture_diffuse.png` and `texture_normal.png`), in his Downloads, not the repo.

- `hyper_to_glb.py`: the OBJ is Y up with no .mtl. Its head is found as the end of the body's long
  axis holding the highest points (the horns), and it's turned to face -X, as a lineup's animals do.
  It's written out as one GLB with the colour and normal maps.
- `tripo_split.py -- goat.glb cashmere_goat`: one piece, level within 0.4 degrees, 1.0 m to the horns'
  top (`HEIGHTS`), 1.21 m nose to tail, 0.80 m across the horns.
- `HAND`: the coat hangs to its knees, so the shoulders (y -0.25, z 0.55) and hips (0.24, 0.56) are
  where the legs come out under it on the side view; neck (-0.36, 0.68), head (-0.50, 0.78), a short
  two-bone tail. `--bones` checked before the bake. Dog gait.
- 30k triangles, 2048 px, 18 bones. Every hoof planted (0.00 mm), legs at most 95% straight.
  STRIDE: Walk 0.801, Run 2.653 m/s (in `data/wildlife.json`).
- Realism pass: a real cashmere goat is about 60 to 70 cm at the withers, with long guard hair over the
  down, a beard, cloven hooves and horns that sweep back and out. This one has all of them, and its
  shoulder sits at 0.72 m, a large buck. The horns and face are rigid with the head, and the coat
  swings with the body without tearing. The model's own stylised smile was kept, as were Hyper3D's
  shapes; nothing was cut. Its colours came out a little greyer under the review's light than
  Hyper3D's own render; to judge in the game (`92_goat.png`). No shorn model: combing takes the
  undercoat and leaves the long coat looking the same.

## Her horse (2026-12-01)

Alex: "add this horse so we can ride it ... rig it similarly to the dog". Source: his Hyper3D (Rodin)
export (`base.obj`, 500k faces, with diffuse, normal, roughness and metallic maps), in his Downloads,
not the repo. A cartoon chestnut cob in a western saddle with a bedroll, bridle and reins, white
feathered socks and a long mane and tail.

- **It is modelled mid-stride**, not standing: the right foreleg reaches forward and the right hind
  leg trails, both off the ground (the fore hoof 15 cm up, the hind one toe down). Everything the
  pipeline assumed about four hooves on the ground had to be told otherwise:
  - `hyper_to_glb.py` as it was (it found the head: the ears are the highest points).
  - `tripo_split.py -- horse.glb horse`: `MID_STRIDE` skips the levelling (it had tilted the horse
    3.7 degrees to bring the two lifted hooves down) and turns and centres it by its barrel, not its
    hooves (they put it 4 degrees off the axis and 13 cm off centre). `HEIGHTS` 2.27 m to the ears'
    top, which puts the withers at 1.6 m; 3.48 m nose to tail's end, 1.08 m across the stirrups.
  - `HAND["horse"]` has `legs`: each leg's four joints (the top of the leg inside the body, the knee
    or hock, the fetlock, the toe) read off that side's own view. The side views were made by cutting
    the model in half down its spine and rendering each half on a 10 cm grid, with the legs'
    cross-sections printed every 5 cm of height (a scratch script, not kept). `stand` is where each
    fetlock stands when it stands square, `sole` a standing hoof's slope, which each hoof is turned to
    (the trailing hind hoof by 91 degrees).
  - `gait.py` took two options: `poles` (a horse's knee points forward and its hock back, where a
    dog's elbow points back and its knee forward) and `levels` (each hoof's turn to level, given
    rather than read off the sole, since a hoof in the air has no level sole).
- The solver aims each bone in the world, so the mid-stride rest pose costs nothing: the legs are
  solved to their spots from wherever they were modelled. Upper and lower leg lengths came out within
  4 cm left to right (0.46 / 0.40 and 0.48 / 0.44 fore, 0.52 / 0.37 and 0.53 / 0.40 hind).
- `SPECIES["horse"]`: dog gait with its own strides; `trot` adds a Trot (the dog's, from
  `tools/rig_dog.py`); `calm` 0.45 keeps the back's bob and arch under a rider; `cap` lets the legs
  go 99% straight standing and 97.5% moving (a dog's 92% and 95% left the knees and hocks visibly
  bent on legs this long); `tail_drop` hangs the tail standing (62 degrees) and walking (30): it was
  modelled streaming out behind, 1 m past the rump, which no stall has room for.
- 30k triangles, 2048 px colour and normal, 19 bones, rigid head. Every hoof planted (0.00 mm).

STRIDE (m/s), in `data/horse.json` `stride`:

| Loop | Seconds | STRIDE |
|---|---|---|
| Walk | 1.00 | 1.156 |
| Trot | 0.56 | 3.401 |
| Run | 0.56 | 5.556 |

The Run is keyed for twice Nora's running speed (5.5 to 6.7 m/s with her fitness).

In the game it is shown at 0.8 (`data/horse.json` `scale`; the strides are multiplied by it there): at
full size its cartoon head and barrel dwarfed Nora (1.70 m) in the saddle and it filled the barn's
aisle. So the Run plays about 1.3 times its keyed speed at her pace.

- Realism pass (against photos of a cob under western tack): a real cob is 1.45 to 1.55 m at the
  withers with feathered fetlocks, a short thick neck and a round barrel; this one is all of that,
  drawn as a cartoon, at 1.6 m. A saddle sits on a pad with a girth under the belly and stirrups
  hanging from leathers; all there, and the bedroll is tied behind the cantle where one goes. Kept as
  Hyper3D made them. What doesn't hold up, and isn't fixed:
  - Standing, the forelegs keep a slight bend at the knee and the hind legs stand a little under
    him: the bend the mid-stride pose baked into the mesh. A real horse's forelegs are straight.
  - The reins run from the bit to the saddle horn and are skinned between neck and back, so they
    stretch a little when the head nods. The head moves little; nothing tears.
  - The mane and tail were sculpted streaming in the wind of a gallop. They read right at a run and
    windswept standing still.
  - Two small scraps of tail hair float free of the tail (Hyper3D's). Too small to see in the game.
  - One hind hoof was modelled toe down; turned level it is slightly foreshortened.

## The fox's right eye (2026-12-02)

- Alex: "Fix the eye of the fox". Its right eye was a smear of black and cream in the fur. Close renders
  of the source (`out_tripo/fox/fox_src.blend`) show the fault is in Tripo's own paint, not the bake;
  the shorn fox's right eye is smeared the same way.
- Fix in the build: `EYE_MIRROR` in `tripo_build.py` gives the bad eye's centre (by ray from the front
  on the source), the head's middle and a radius; `mirror_eye()` bakes colour and normal again from the
  source mirrored across that plane and blends them in over the eye with a soft-edged mask, so the right
  eye is a copy of the good left one. Both models rebuilt; strides unchanged.
- Realism pass: from the front both eyes now read as the same glossy black eye with its highlight and
  cream rim, as a real fox's would; the mended eye sits a touch lower and further out than the left,
  because Tripo's head is not quite symmetric, and a faint dark mark is left above it at the mask's edge.
  Accepted: it reads as an eye at the game's distance. Not changed: the ears' bake (noted above).
  The fennec borrows this model, so it is mended too.

## Every animal's eyes reviewed (2026-12-05)

- Alex: "The raccoon's eye looks bad: review every animal's eyes and fix the bad ones." Close front and
  three-quarter renders of every animal (`eye_fix/heads.py`) showed Tripo's paint is broken on the animal's
  right eye (the left of a front view) of nine models, and the furry raccoon's left eye is also a pink swirl:
  raccoon (right eye a sliver, left reddish), beaver (right eye missing under fur), beaver_shorn, chinchilla
  (a wink line), chinchilla_shorn, lynx_shorn (a glossy smear), mink (missing), mink_shorn (black blob),
  rabbit_shorn (grey smudge). OK as they were: fox and fox_shorn (mended 2026-12-02), rabbit, raccoon_shorn,
  coyote and coyote_shorn, lynx, sable and sable_shorn, the three wolves, the cashmere goat, the horse, both
  sheep and the dog.
- Fix, texture only (rig, loops and meshes untouched): `eye_fix/posbake.py` (Blender) renders a flat front
  view of the head and bakes each texel's world position; `compose.py` copies the good eye's pixels from that
  render over the bad eye's texels (mirrored; the raccoon's two eyes come from `raccoon_shorn`'s), flattens the
  normal map under it, and `inject.py` swaps the new JPEGs into the GLB's buffer. `eyes.json` holds each eye's
  place (px in the 700 px, 0.5 m head render), size and source. Not a rebuild: the GLB's bones, skin and
  animations are byte for byte as they were.
- Realism pass: each animal's two eyes now match in size, colour and highlight, set where a real one's would
  be (forward, either side of the muzzle). Limits: the raccoon's right-of-animal eye is foreshortened because
  Tripo yawed its head (the eye sits in a crease beside the nose), and the furry beaver's and mink's copies are
  seen partly under fur from the front.
