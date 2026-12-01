# Nora, Hyper3D (2026-12-01)

Alex's Hyper3D export (`base_basic_pbr.glb`; in his Downloads, not the repo), rigged by him on hyper3d.ai:
a Mixamo-named rig of 52 bones with full finger bones, rest pose a T-pose, 361k points, 1.90 m tall.
Brought to 1.70 m (the old Nora's height), 30k faces, our bone names, rigid head (chin at 1.362 m).

## The export's six clips

| clip | what it is | length | used |
|---|---|---|---|
| human_000000 | standing, talking with her hands | 8.87 s | no (the library's Talk) |
| human_000029 | a jog | 2.57 s | no (the library's Run) |
| human_000039 | a dance, turning, travels about 1 m | 4.03 s | **yes: `Dance`** |
| human_000085 | sitting cross-legged on the ground | 9.57 s | no |
| human_000089 | a walk | 1.03 s | no (the library's Walk and Brisk) |
| human_000093 | a plain idle | 8.33 s | no (the library's Idle) |

`tools/hyper3d_clips.py` exports them on our bone names at 1.70 m; `retarget_anims.py --same-bones --map Dance=lib_human_000039` copies the dance across (121 frames, no drift).

## Loops

Library (UAL1_Standard): Idle, Walk (stride 1.20 m/s), Brisk (1.31), Run (3.52), Talk, SitIdle, Work. SitKnit from `assets/nora_tripo.glb`. Dance from the export.

## Eyes, hands

- Eyes: `add_eyes.py` `nora_hyper` (`iris=12.0`); no face-down stitch triangles. The iris comes out browner than the painted green-olive one.
- Knitting fists: `add_knit_hands.py` `nora_hyper` row, fingers keyed in every loop, hands turned 55 and 45 degrees in SitKnit.
- Tool and lantern fists: `hand_poses.py --write` (data/characters.json "hands"), turned by `scripts/hand_pose.gd`.

## Realism pass (hands)

In the game (`--only=hud`, `47_fist_*.png`) every tool's handle sits across the palm with the four fingers closed over it and the thumb across the front, as a real hand grips a shaft; nothing pokes through the handle. The watering can is held by its top handle. SitKnit: fingers round each needle, the work hanging from the left needle; the needle tips meet rather than cross visibly (accepted).
