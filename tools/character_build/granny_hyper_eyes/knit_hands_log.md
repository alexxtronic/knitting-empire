# Granny's knitting hands (2026-11-30)

`tools/add_knit_hands.py`, run on `granny_hyper_eyes.blend` after `add_eyes.py`.

- Right hand's finger bones and weights mirrored from the left: Hyper3D's rig had the right thumb bone
  along the fingers and most finger skin on the hand bone, so a curl tore the fingers into shards.
- Fingers keyed in SitKnit (three curled, index nearly straight, thumb over); every other loop keys them at rest.
- SitKnit: upper arms out 14 degrees (the borrowed loop had her fists almost touching), each hand turned
  so its knuckle line lies along its needle and the palm faces down (right 63 degrees, left 54).
- KnitProps: two needles through the fists crossing in front of her, the swatch on the left needle, yarn over
  the right index finger to a ball on her lap. Materials and swatch texture from Nora's blend.

Realism pass (against Nora's set and a photo of hands knitting): a needle is held under the curled fingers
with the butt past the little finger and the tips crossing between the hands: holds. The index fingers read
long and straight on her big cartoon hands; curl raised from 22/30/18 to 28/38/24 degrees. The yarn ball
first sat against her belly; moved onto her right thigh. Not fixed here: under her skirt the seated legs
poke through the hem from in front and below (the model's sit pose, not the hands).

## Seated skirt (2026-11-30, later)

`tools/sit_skirt.py`: a `sit` shape key. Before, her knees and shins came through the front of the bell and
the faces under the hem stretched into streaks. Now the skirt lies over her thighs (apron on her lap) and
hangs from her knees, boots below. Realism pass: first try had a flat drum-top lap with a hard rim; the lap
was rounded across the thighs and the bell below the knees narrowed (bell 0.5 to 0.3). Left: a small fold of
the underside shows between her boots from straight in front at floor level.
