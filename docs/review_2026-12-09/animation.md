# Animation review (reviewer: animation), 2026-12-09

Tags: [measured] a tool printed it, [arithmetic] computed from data, [read] read in code, data or a picture,
[opinion] judgement. REVIEW_DIR is the review scratch folder; everything I made is in anim/.
Nothing in the repo was changed. Godot was not run, so nothing here has been seen in the engine.

## The answer, in five lines

1. Claude can do this. The pipeline already puts any humanoid clip on all three rig families in 2 to 30
   seconds a character, and I proved it today on five characters, including a real Mixamo dance. [measured]
2. What is missing is not skill, it is SOURCE CLIPS. The free CC0 pack in use has 43 clips: one idle, one
   talk, and a "dance" that is a 1.0 second bounce. No tool here can invent good motion from nothing. [measured]
3. Most of the gap can be filled with CC0 clips, safe in a public repo: the same author's second pack is free
   and has farming, tree chopping, carrying, a lantern idle, folded arms, a nod and a "no" (section 4).
   Mixamo is then needed for one thing above all: a VARIETY OF DANCES, plus waves, laughs and shrugs. Use it
   as a source of clips, not instead of our pipeline: Alex downloads, Claude retargets and does the game side.
4. Real dancing can come back this week with no action from Alex: Nora's own 4 s dance clip (already in the
   repo, played by nothing) retargets onto everyone. It reads as dancing on Rowan, Lars and Sabrina. [read: sheets]
5. One thing to decide before any Mixamo clip is committed: this repo is PUBLIC, and Adobe's terms do not
   allow Mixamo files to be given out on their own. Clips baked into GLBs in a public repo are arguably that.

## Findings, ranked

| # | Rank | Finding | Evidence | Size |
|---|---|---|---|---|
| A1 | RED FLAG (before any Mixamo clip is committed) | Public repo plus Mixamo clips is a licence risk. Decide: private repo, keep those files out of git, or stay on CC0. | Adobe General Terms 3.6 (below) | needs Alex |
| A2 | SHOULD FIX | Both people in a street chat play the Talk loop at once, for the whole chat: the listener gestures too. | gossip.gd:256-257, 294-295 set `hold_time` 99 s on both; villager.gd:254-256 plays Talk whenever `hold_time > 0` [read] | S |
| A3 | SHOULD FIX | A villager whose menu is open plays Talk for 15 s though nobody speaks. | main.gd:3558 `t.hold(15.0)`; same rule in villager.gd [read] | S |
| A4 | SHOULD FIX | One 2.5 s Idle, one 2.93 s Talk, one 1.67 s SitIdle for all 25 characters. A new loop always starts at frame 0, so two people who start together move in step. | glbinfo (below); body.gd:142 seeks to a random point only at load [measured, read] | M |
| A5 | SHOULD FIX | The Talk loop is a wide fighting stance with both forearms up. On the 11 fingerless rigs the hands are fists. This is the "unnatural talking". | anim/sheets/retarget_ual/rowan_tripo__Talk.jpg [read] | needs clips |
| A6 | SHOULD FIX | Only 8 `@anim` lines in all story scenes (act1.scene 2, rowan.scene 6). act2.scene (41 scenes), act3.scene (41) and act4.scene (32) have none: 114 scenes staged with Talk and Idle alone. | grep -c `@anim` data/scenes/*.scene [measured] | M, after clips exist |
| A7 | SHOULD FIX | Hands never move. Library clips drive 22 bones; the 14 rigs with finger bones keep flat open hands in every loop. | retarget_anims.py BONES; anim/sheets/retarget_more/lars_hyper__NoraDance.jpg [read] | S to M |
| A8 | SHOULD FIX | Every new clip is baked into every character GLB. One batch rewrites 25 GLBs (79.7 MB) and up to 29 blends (107 MB) in a repo whose pack is already 4.38 GiB. | du, git count-objects [measured] | M (sidecar files, below) |
| A9 | NICE TO HAVE | Wildlife has only Idle, Walk, Run. wild_animal.gd:137 already looks for a Graze loop that no wildlife GLB has. | inv_chars.tsv; wild_animal.gd [read] | M |
| A10 | NICE TO HAVE | The Hyper3D exports came with clips (Nora's had six) and the tools drop all but one. Nora's export is no longer in Downloads. Four new townsfolk are being rigged now: keep their clips. | AGENTS.md table; `ls ~/Downloads` [read, measured] | S |

Older items still open: DIRECTION.md line 234 ("A dance loop or two for every rigged character", stand-in "the
Talk loop, bounced and swayed", pointing at `_animate()`, which no longer exists); STEAM_READINESS_2026-12-05
item 5 ("a dance loop or two"); ROADMAP.md line 170 ("Animation pass on knitting, shearing, gifting");
REVIEW_2026-11-30 item 8 and STEAM_READINESS line 79 (a written list of every outside asset and its terms,
Mixamo and the animation library named): there is still only assets/audio/CREDITS.md. [read]
The overnight builders' notes (docs/agent_notes/*.md) and docs/STORY_BIBLE.md say nothing about animation:
one hit, finale.md line 25, "a cutscene camera for the Everlamb" not built. Alex's ask there was "cut scenes
that reward interaction"; the 114 scenes written for it use no body animation at all (A6). [measured: grep]

## 1. What exists

**Clips.** Every character GLB carries the same eight: Idle 2.50 s, Walk 1.33, Brisk 1.33, Run 0.93, Talk 2.93,
SitIdle 1.67, SitKnit 1.33, Work 2.93. Nora alone has a ninth, Dance, 4.03 s. [measured: anim/glbinfo.py]

**Who plays what.** `villager.gd` `_process_body()`: a story's `anim_override`, else Talk while `hold_time > 0`,
else Idle while waiting, else Walk. That is the whole state machine for the cast, the townsfolk, workers and
keepers. `player.gd` `_animate()` adds Run, SitKnit, SitIdle and Work. A shopkeeper at a post for minutes
plays the 2.5 s Idle and strolls a metre every 2 to 6 s (`_wait = randf_range(2.0, 6.0)`). [read]

**Cross-fade and speed.** `body.gd`: one AnimationPlayer per character, 0.22 s blend, Walk/Brisk/Run speed
scaled to ground speed by each character's stride speed in data/characters.json. No AnimationTree,
AnimationLibrary, BoneMap or SkeletonProfile anywhere in scripts. [measured: grep, zero hits]

**Procedural layers (good, and under-credited).** `rig.gd` adds look-at over five bones, lean into turns,
breathing, a slow never-repeating sway, and idle glances every 3.5 to 9 s. `face.gd` blinks and sets lids for
ten moods. `hand_pose.gd`, `chop_pose.gd`, `ride_pose.gd` and `eat_anim.gd` are SkeletonModifier3D layers over
the loops. So "idle" is not dead today; it has no weight shifts, stretches or fidgets. [read]

**Moods.** A story line sets the speaker's mood on the eyes only (story_player.gd:174), then `talk(2.5)`. The
body does not change with mood. [read]

**Rigs.** 25 models are loaded by the game: 11 with 24 bones (rig_sculpt, no fingers), 10 Hyper3D (53 to 54,
fingers), 4 Mixamo-rigged (35, 43, 67, 67). Every one has its build .blend and its _eyes .blend on disk (63 blends, 265 MB; 62 tracked
in git), so every character can be re-retargeted. 14 of the 25 have finger bones (a full hand on the ten Hyper3D rigs, Max and Sabrina; one or two
chains on Rebecca and Rosa), 11 have none. [measured]

## 2. Why the old dance looked bad

There was no dance clip for anyone but Nora. town_events.gd said so itself: dancers played the Talk loop while
code bobbed the whole model up and down 7 cm (`absf(sin(_t * 3.3 + ph)) * 0.07`) and swung it half a radian
left and right. It was a talking fighter on a pogo stick. Removed in commit 3711675 on 2026-12-03.
[read: `git show 3711675 -- scripts/town_events.gd`]

The next attempt is different in kind: full-body motion-captured or keyed dance clips, 4 to 15 s long, with
hips, knees, arms and head all moving, feet planted. The sheets in section 3 show it.

## 3. The proof

All runs: Blender 5.2.3 headless, the repo's blends copied to anim/src first, the tool's project
directory pointed at anim/proj so it saved and exported there. `git status` in the repo: no change
of mine.

### 3a. The unmodified tool, new loops from the CC0 library

`tools/retarget_anims.py` as it is, `--map Dance=Dance_Loop,Torch=Idle_Torch_Loop,Point=Spell_Simple_Idle_Loop,Formal=Walk_Formal_Loop`:

| Character | Rig | Time for 4 loops | Result |
|---|---|---|---|
| rowan_tripo | 22 bones, rig_sculpt | 10.9 s | exit 0 |
| lars_hyper | 52 bones, Hyper3D | 8.4 s | exit 0 |
| sabrina_tripo | 65 bones, Mixamo | 11.2 s | exit 0 |

(The finished _eyes models have two more bones each, the eyes: 24, 54, 67.) The tool's own last step, which
puts the soles on the ground, moved each loop by 0 to 2.5 cm; my render pass then found the lowest point of
every loop within 3 mm of the rest pose's. [measured: anim/logs/unmod_*.log, render_a_*.log]

### 3b. Nora's own dance onto others, unmodified tool

`--same-bones --map NoraDance=lib_Dance` from assets/nora_hyper.glb: rowan_tripo 9.7 s, lars_hyper 28.7 s,
sabrina_tripo 15.4 s, all exit 0. [measured: anim/logs/noradance_*.log]

### 3c. A real Mixamo dance (found in Alex's Downloads), a review copy of the tool

`~/Downloads/Dancing Twerk.fbx` is a Mixamo download from 2026-11-13: 41 bones, no skin, 15.2 s, 30 fps.
It is the only Mixamo clip on this Mac, so it is the test. It is not a dance for this game.
The tool needed four small changes, made in a copy (anim/retarget_anims_copy.py, about 30 lines):
FBX import; the Mixamo bone names (the reverse of import_mixamo.py's table); a source armature that is
scaled and turned (the tool asserts it is not; a skinless Mixamo FBX imports at 1/100 size); and one-shot clips.

| Character | Time | Result |
|---|---|---|
| rowan_tripo (22) | 4.2 s | exit 0 |
| lars_hyper (52) | 5.4 s | exit 0 |
| sabrina_tripo (65) | 6.1 s | exit 0 |
| tf_lily_tripo (child, big head, skirt) | 2.3 s | exit 0 |
| rowan_tripo_eyes, lars_hyper_eyes, nora_hyper_eyes (the FINISHED models) | 3.3 to 3.9 s | exit 0 |

[measured: anim/logs/copy2_*.log, eyes_*.log, lily.log]

The last row matters. The tool ran straight on the finished _eyes blends and exported GLBs with the same
meshes, the six eye blend shapes, the same bone count and the old clips, plus the new one. So adding clips
does NOT mean redoing eyes, grips or knitting hands. [measured: mesh, target and clip lists compared with
the repo's GLBs for rowan_tripo_eyes and nora_hyper_eyes]

### 3d. One-shots and seated clips, the review copy

`SitTalk=Sitting_Talking_Loop,SitDown=Sitting_Enter!,StandUp=Sitting_Exit!,Interact=Interact!,PickUp=PickUp_Table!`:
2.9 to 3.9 s a character, exit 0. Four of the five came out. **`Interact` was silently dropped** on all three
characters: exit 0, no error, and no such clip in the export. Cause [read: retarget_anims.py 276-279, 386-387]:
I gave the loop the same name as the library's clip, so `ensure_action()` handed back the library's own
action and the clean-up then deleted it with the rest of the library. The unmodified tool has the same trap.
Rerun as `Reach=Interact!`: 5.6, 6.5 and 7.0 s, exit 0, clip present. [measured: anim/logs/copy1_*.log, reach_*.log]

The unmodified tool cannot do one-shots or new seated clips: it makes the last frame repeat the first and
removes hip drift (a sit-down would end standing), and only SitIdle and SitKnit are seated by its rule.
[read: retarget_anims.py `t = s0 + span * (i % n) / n`, `SEATED`]

### 3e. The sheets, and my honest reading

Eight frames across one loop, two views. Paths under anim/sheets/. I opened and looked at every
sheet named in this table. The rest (listed under it) were rendered and measured but NOT inspected by eye.

| Sheet | What I see |
|---|---|
| `ual/ual__Dance_Loop.jpg`, `retarget_ual/rowan_tripo__Dance.jpg`, `lars_hyper__Dance.jpg`, `sabrina_tripo__Dance.jpg` | The CC0 dance. A one-second knee bounce with the elbows out. It does NOT read as real dancing. Better than Talk on a pogo stick, not what Alex asked for. Fine as a "groove" for a shy guest at the edge. |
| `retarget_more/rowan_tripo__MixDance.jpg`, `lars_hyper_eyes__MixDance.jpg` | The Mixamo dance. Reads as dancing at once: body roll, deep squat, weight changes, hands to the head. Arms clear of the body (0 hand-in-torso frames on Rowan, 2 of 914 on Lars). Feet stay planted (about 0.1 m/s of slide by my crude measure). |
| `retarget_more/tf_lily_tripo__MixDance.jpg` | Same clip on a child. Works, but her skirt stretches like a tent in the deep squat, and a hand is inside her body in 28 of 914 hand-frames (3%). Skirted characters (Lily, Rosa, the granny, the witch, the girl, the Spirit) need dances without wide squats. |
| `retarget_more/rowan_tripo__NoraDance.jpg`, `lars_hyper__NoraDance.jpg`, `sabrina_tripo__NoraDance.jpg`, `nora_hyper_eyes__Dance.jpg` | Nora's 4 s dance: a full turn with the arms up and out, then a low stepping half. Reads as dancing on all three, and the same as on Nora herself. Rowan's second half is hunched with his fists forward, a little like a boxer. Lars's feet slide more than Nora's own (1.30 against 0.72 m/s by the same measure) because `--same-bones` does not scale hip travel to leg length (`k_leg = 1.0 if SAME`, line 199). A one-line fix. |
| `retarget_more/rowan_tripo__SitDown.jpg`, `lars_hyper__StandUp.jpg` (re-rendered with the floor at the feet) | Stand, bend, reach back, sit; and the reverse. Clean on both. Hips travel 0.23 to 0.25 m back and 0.31 to 0.34 m down, so she must start a quarter metre in front of the seat. |
| `retarget_more/lars_hyper__SitTalk.jpg` (first render, legs under the floor) | Seated, hands gesturing over the lap. Usable for the cafe, benches and the date rock. |
| `retarget_more/rowan_tripo__Reach.jpg` | Steps into a wide stance, puts the right arm out at chest height, takes it back. Reads as handing over or pressing something. The stance is wider than a shop counter wants. |
| `retarget_more/lars_hyper__PickUp.jpg` | Leans, reaches down to one side, brings the hand to the chest. Reads as taking something from a low table. |
| `retarget_ual/rowan_tripo__Torch.jpg` | One forearm held up in front of the chest, nearly still, wide stance. Reads as holding something up. Usable for the lantern arm, upper body only. |
| `retarget_ual/lars_hyper__Point.jpg` | An arm held straight out, palm flat, knees bent. Reads as "halt" or casting, not pointing. Only useful with a pointing finger, which needs finger bones: MAYBE, down from my first guess. |
| `retarget_ual/sabrina_tripo__Formal.jpg` | A clean walk with long strides. Eight frames do not show whether it looks formal. |
| `retarget_ual/rowan_tripo__Talk.jpg` | Today's Talk, for comparison: wide stance, fists up at the chest. See A5. |
| `procedural/nora_procedural__Talk.jpg` | The old script-keyed Talk (build_character.py `a_talk`: sine waves on seven angles). One forearm bobs on a rigid body. This is the ceiling of animation written as code. |
| `ual_overview_00.jpg` to `_05.jpg` | All 43 library clips on the library's own mannequin, six frames each. |
| `inspect_composite.jpg` | One view each of nine of the sheets above, stacked: the quickest single picture to open. |

Rendered, measured, not inspected by eye: Torch, Point and Formal on the other two characters each; Idle on all
three; SitDown, StandUp, SitTalk, PickUp and Reach on the characters not named above; `sabrina_tripo__MixDance`
and `lars_hyper__MixDance`; the SitIdle sheets. Their numbers (no hand inside the torso, lowest point at the
floor) are in anim/logs/render_*.log, but a number is not a look.

A general point from the sheets: this library is an action-game set. Its standing clips share a wide,
knees-bent "ready" stance. That stance is half of why today's Talk looks odd, and Reach, Torch and Point have it
too. For this game they are best used as upper-body layers over our own Idle (section 9), not as whole-body loops.

What broke or surprised me:
- Hands. Fused mittens on the 22-bone rigs (acceptable at the game's camera distance), flat "karate" hands on
  the finger rigs because nothing drives the fingers. A relaxed curl keyed on the finger bones in every loop
  would fix the second (tools/add_knit_hands.py already curls fingers). [read, opinion]
- A loop named exactly like its library clip is dropped without an error (3d). The tool should refuse the name.
- A non-looping clip pops at the seam unless it is cut with the tool's `Clip:a-b` form, which blends 12 frames.
- The knitting needles show in my first sheets. That is my render (the game hides KnitProps), not a fault.
- Seated sheets were first drawn with the legs under the floor: seated loops put the seat on the origin.
  Re-rendered with the floor at the feet.
- Not tested: anything in Godot. Import time, cross-fades, loop seams and how it looks from the game's camera
  are all unverified.

## 4. The CC0 library: all 43 clips

Used today (7): Idle_Loop, Walk_Loop (Walk and Brisk), Jog_Fwd_Loop (Run), Idle_Talking_Loop (Talk),
Sitting_Idle_Loop (SitIdle), Fixing_Kneeling 30-118 (Work). Note: the brief calls Idle_Talking_Loop unused; it
is today's Talk (retarget_anims.py DEFAULT_MAP). [read]

| Clip | Length | Verdict for this game |
|---|---|---|
| Sitting_Talking_Loop | 2.93 s | YES. Seated talk: cafe, benches, date rock, granny, the Spirit on his throne. |
| Sitting_Enter, Sitting_Exit | 1.30, 1.03 s | YES. Sit-down and stand-up. |
| Interact | 2.00 s | YES. Reach forward and handle: counters, mailbox, barista steps, feeding. |
| PickUp_Table | 0.83 s | YES. Take something from a counter: buying, the post. |
| Idle_Torch_Loop | 1.27 s | YES. Arm up with a light: the lantern at night. |
| Walk_Formal_Loop | 1.33 s | YES. An upright second gait for Wren, Gary, Rebecca, the Spirit: character from one clip. |
| Crouch_Idle_Loop | 2.93 s | YES. On one knee: pet the dog, tend a bed, a kid shearing. |
| Spell_Simple_Enter, _Idle_Loop, _Exit, _Shoot | 0.5 to 2.1 s | MAYBE. An arm held out flat, in a bent-knee stance. Not a point without a finger pose. |
| Dance_Loop | 1.00 s | WEAK. A bounce. A "groove" for bystanders, not the dance. |
| Push_Loop, Driving_Loop | 2.67, 1.67 s | MAYBE. A wheelbarrow or a cart, if one is ever built. |
| Crouch_Fwd_Loop, Sprint_Loop | 2.00, 0.67 s | MAYBE. Creeping up on the goat; fleeing wolves. |
| Hit_Chest, Hit_Head | 0.33, 0.43 s | MAYBE. A flinch (the howl, Max). |
| A_TPose, Death01, Jump_Start/Loop/Land, Roll, Pistol_* (6), Punch_* (2), Sword_* (2), Swim_* (2) | | NO. |

So the free pack gives sit transitions, seated talk, three hand actions, a second walk and a kneel. It has no second idle, no listen or nod, no wave, laugh, shrug, clap, carry, sweep, sleep, eat, and no
real dance. [read: sheets]

### The rest of the same author's catalogue (CC0), read today

The author's viewer (https://quaternius.com/animviewer.html) lists every clip of both packs and marks each
"Standard" (in the free download) or "Source" (only in the paid editions). I read the list off the screen by
scrolling it; a row or two at each page join may be missing. [read: screenshots, 2026-12-09]

**Pack 1, clips we do NOT have because they are only in its paid edition** (the 43 we have are exactly the rows
marked Standard): Celebration; Counter_Idle, Counter_Give, Counter_Show, Counter_Angry, Counter_Enter,
Counter_Exit (a shopkeeper's set); Crying; Drink; GroundSit_Enter, _Exit, _Idle; Idle_LookAround; Idle_Tired;
Idle_Paper, Idle_Rock, Idle_Scissors; Sitting_Idle02, Sitting_Idle03, Sitting_Nodding; PickUp_Kneeling;
Push_Enter, Push_Exit; Turn90_L, Turn90_R; plus climbing, crawling, crouch-walking, dodges, jog directions,
kicks and more sword work.

**Pack 2, free (Standard) clips that fit this game:** Farm_Harvest, Farm_PlantSeed, Farm_Watering,
TreeChopping, Walk_Carry, Idle_Lantern, Idle_FoldArms, Idle_No (a head shake), Yes (a nod), Idle_TalkingPhone,
Idle_Rail and Idle_Rail_Call (leaning on a rail, calling out), Consume (eat or drink), Chest_Open, LayToIdle
(getting up from lying down), OverhandThrow. The rest of its free rows are swords, shields, slides, ninja
jumps and zombies.

**Pack 2, paid only, that fit:** Farm_PickingTree, Farm_ScatteringSeeds, Fish_Cast, Fish_Cast_Idle, Fish_Reel,
Fish_Reel_Failed, Mining, Surprise, Bandage, IdleToLay.

What this means:
- **Pack 2's free download covers the game's own verbs** (plant, water, harvest, chop, carry, lantern, eat, open
  a chest) and gives a nod, a "no" and folded arms for listening. CC0, free, no licence question. Getting it is
  a 2-minute job for Alex (quaternius.com, "Universal Animation Library 2", Standard). I can then sheet every
  clip on our characters in minutes. I have not seen these clips move, only their names.
- **The paid editions** add the shop-counter set, a second and third seated idle, seated nodding, look-around
  and tired idles, crying, drinking, a celebration, fishing and mining. A search result put pack 2's paid
  edition at about 15 dollars; I did not confirm either price. The pack page says CC0 for the kit and does not
  separate the tiers; check the License.txt in the paid zip before relying on that.
- **Neither pack has a real dance.** The only dance row in the whole catalogue is the 1 s bounce we already
  have. "Celebration" is the nearest thing. Dancing is the one request CC0 does not cover.
- Still missing after both packs: waves, claps, laughs, shrugs, standing talk variants, a carry idle.

Sources: the viewer above; https://quaternius.com/packs/universalanimationlibrary.html ("120+ animations",
CC0); https://quaternius.com/packs/universalanimationlibrary2.html ; an article,
https://digitalproduction.com/2026/02/10/130-animations-one-rig-zero-drama/ [read]

## 5. What cannot be done from here

- **Good motion written as code.** The repo's own first loops show the ceiling (sheet above). Simple poses work
  well as layers: the axe chop (three keyed poses), the saddle, the hand to the mouth. A dance, a natural
  idle or a conversation does not. [read, opinion]
- **Physics.** No cloth or hair simulation in the game. Skirts follow leg bones (they tent in a squat).
- **Lip-sync.** There are no mouth shapes. add_eyes.py makes eyeballs and lids only; face.gd drives six lid
  shapes. A mouth flap IS feasible on the rigid head, the same way the eyes were done: cut or mask a mouth
  patch per character and add an "open" shape driven by the mumble syllables in audio.gd `speak()`. It is per
  character hand-measured work (the eye outlines took a table row each), on painted Tripo mouths of very
  different shapes. L, and it needs Alex's eye on every face. I would not start here. [read, opinion]
- **Fingers on the 11 rigs with 24 bones.** No finger bones. Shape-key fists exist only for Nora's old model.
  New models from Hyper3D solve this by themselves.
- **Verification in the engine**, in this review.

## 6. Mixamo, honestly

**What it has that the CC0 library lacks.** About 2,500 clips: dozens of dances, many idles with weight
shifts and look-arounds, talking and arguing variations, nods and head shakes, waves, claps, cheers, laughs,
shrugs, sitting variations with sit-to-stand, carrying, picking up, digging, reactions. Motion-captured, so
weight and timing are right.

**What Alex does by hand** (about an hour, once):
1. Sign in at mixamo.com with his Adobe ID. I cannot do this for him.
2. Keep ONE character selected for every download (the default Y Bot is fine). Our retarget does not care
   which: the test clip was made on a 41-bone skeleton and went onto 22, 52 and 65-bone rigs.
3. For each clip: Download, Format "FBX Binary", Skin "Without Skin", 30 frames a second, no keyframe
   reduction. Tick "In Place" where it is offered.
4. Put the files in one folder outside the repo (for example Desktop/Knitting Game/mixamo/anims/).

**How they enter the pipeline.** Proven in 3c. Fold the review copy's four changes into
tools/retarget_anims.py (S), then one command per character, or one batch over all 25 (S to write; about 4
minutes to run at 10 s a character [arithmetic]). The 22-bone Tripo rigs need nothing special: the tool maps
by direction in world space, not by matching skeletons. Mixamo's finger motion is dropped today; copying it
onto the 14 finger rigs is an S to M addition.

**Shopping list** (names from memory of the Mixamo catalogue; I could not sign in to check them, so treat
them as search words):

| Use | Clips |
|---|---|
| Idles (4) | Breathing Idle, Happy Idle, Weight Shift, Looking Around |
| Fidgets, one-shots (5) | Arm Stretching, Yawn, Neck Stretching, Bored, Thinking |
| Talking (4) | Talking (two different ones), Standing Arguing, Telling A Secret |
| Listening (3) | Acknowledging, Head Nod Yes, Thoughtful Head Shake |
| Gestures, upper body (8) | Waving, Shrugging, Laughing, Clapping, Cheering, Pointing, Dismissing Gesture, Shaking Head No |
| Moods (4) | Sad Idle, Angry Gesture, Surprised, Excited |
| Sitting (4) | Sitting Idle, Sitting Talking, Sitting Laughing, Sitting Clap |
| Dances, upright, no deep squats (6) | Rumba Dancing, Swing Dancing, Salsa Dancing, Twist Dance, Silly Dancing, Chicken Dance |
| Work (4) | Digging, Picking Up, Carrying, Planting or Kneeling work |

About 42 clips. At 3 to 15 s each that is roughly 250 s of motion.

If Alex gets pack 2 (free) first, strike from this list: Head Nod Yes, Shaking Head No, Digging, Picking Up,
Carrying, Planting. With the paid editions also strike the sad and tired idles and two of the sitting rows.
What only Mixamo (or another mocap source) gives is then about 25 clips: the six dances, waves, claps, cheers,
laughs, shrugs, and the standing idle and talk variants. That is also the size of the licence question.

### Licence (read before committing anything)

- Adobe's Mixamo FAQ (https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html , last updated
  2021-09-14) says characters and animations may be used royalty free in personal, commercial and non-profit
  projects, and lists video games. It says nothing either way about giving the files to others. [read]
- Adobe's General Terms of Use (https://www.adobe.com/legal/terms.html , published and effective 2025-10-03),
  section 3.6 "Content Files": the licence is to embed them in your own end product; they may be distributed
  only as part of it, and, in Adobe's words, "under no circumstances can you distribute the Content Files on
  a stand-alone basis". [read]
- A long-standing community summary on Adobe's forum says the same in plain words: games yes; handing out
  raw character or animation files, or packs that contain them, no; training machine-learning models, no.
  It is a user's post, not Adobe's.
  (https://community.adobe.com/t5/mixamo-discussions/mixamo-faq-licensing-royalties-ownership-eula-and-tos/td-p/13234775) [read]

What that means here [opinion, and I am not a lawyer]: a shipped game with the clips inside is fine. A PUBLIC
GitHub repo that holds GLBs and .blend files with those clips on standard-named bones is hard to tell apart
from handing out the animation files: anyone can clone it and lift them. I would treat that as not allowed.
Options, in the order I would pick:
1. **Make the repo private** before the first Mixamo-derived file is committed. It also settles the same
   question for Tripo and Hyper3D outputs. (Alex chose public on 2026-11-13; this is a reason to revisit.)
2. Keep the repo public and keep Mixamo-derived clips OUT of it: sidecar clip files (section 8) in a
   git-ignored folder or a private submodule, with the retarget commands in the repo.
3. Stay on CC0 and owned sources only.

Already in the repo today: Mixamo's auto-rig (skeleton and weights) on Alex's own models for Sabrina, Rosa,
Max and Rebecca, and upload zips under tools/character_build/_mixamo_upload. No Mixamo animation is in the
repo; every loop is Quaternius CC0, bar Nora's Dance, which came out of Hyper3D. Check Hyper3D's plan terms
for that one clip the same way. [read]

## 7. Other sources, one line each

Licence notes marked * are from memory, not checked today.

| Source | Quality | Licence | Fit |
|---|---|---|---|
| Quaternius UAL1 (in use) | clean, game-ready, short loops, action-game stances | CC0 (License.txt in the zip) [read] | free part: sit, hands, second walk. Paid part: shop-counter set, more idles, seated nod |
| Quaternius UAL2 | same author, 130+ | CC0 on its page; part free, full set paid [read] | free part: farming, chopping, carrying, lantern, nod, no. No dances. Get it first |
| Mesh2Motion | web tool, mostly Quaternius clips | code MIT; assets reported CC0, one report says it varies by item [read] | little beyond UAL |
| Mixamo | mocap, very wide | free; embed only, no stand-alone distribution [read] | best breadth; public repo is the problem |
| Hyper3D (Rodin) | preset clips come with a rig (Nora's had six) | plan terms* | already Alex's route for new models: keep the clips |
| Rokoko free packs | studio mocap | free for use in projects, not for redistribution* | a few dances and idles; FBX |
| CMU mocap | raw 2000s mocap, noisy, feet slide | free for any use* | large but needs cleanup: poor value |
| Truebones free pack | uneven | free to use, no redistribution* | mixed bag |
| ActorCore (Reallusion) | high, curated | paid per clip or pack* | the paid route if a specific dance is wanted |
| DeepMotion, Move.ai, Kinetix | video to animation; noisy feet and hands | subscription; output usually yours* | a custom dance from a phone video; needs cleanup |
| Meshy and similar | preset clip libraries on an AI rig | plan terms* | same idea as Hyper3D |
| Cascadeur | a tool, not a library | free tier with limits* | for touch-up by a person; not scriptable from here |

## 8. Baked in every model, or shared?

**Cost of baking.** A clip costs about 11 KB per second per character (the 15.2 s test clip: 165 KB on a
22-bone rig, 167 KB on a 54-bone one). [measured] Today's 8 clips are 133 to 198 KB, 4 to 6% of a GLB.
A kit of 42 clips, 250 s: 250 x 11 KB = 2.75 MB a character, x 25 = 69 MB, on top of 79.7 MB of character
GLBs. [arithmetic] Download size is tolerable. The repo is the problem: see A8.

**What blocks one shared Godot AnimationLibrary.** Three rest poses. The same bone, LeftUpperArm, rests at
quaternion (0, 0, -0.66, 0.75) on the rig_sculpt rigs and near (-0.13, 0, 0.06, 0.99) on the Hyper3D and
Mixamo ones [measured: GLB nodes], and Godot's tracks are rotations relative to each skeleton's own rest.
Godot can fix that at import (a BoneMap and the humanoid profile on every GLB; our 22 bone names are already
that profile's names), but it rewrites every skeleton's rest, and hand_pose.gd's finger turns, the chop and
saddle poses, the fitted sweaters and their tuck files are all measured against today's rests. It would also
lose what our tool bakes per character: arm spread, the collar-bone rule, soles on the ground, each seat
height. L, risky, and untestable without Godot. [read, opinion]

**What I recommend instead: sidecar clip files.** Keep baking per character (it is what makes Barbara's arms
clear her jacket), but export the EXTRA clips to a small file per character with the skeleton and clips only,
for example `assets/anim/<id>_extra.glb`, and have body.gd add it to the character's AnimationPlayer as a
second library. Then a batch of new clips rewrites 25 files of 1 to 3 MB, not 80 MB of models and 107 MB of
blends, and the eight core loops stay where every check expects them. It is also the clean seam for licence
option 2. M: about 30 lines in body.gd, an export switch in the tool. Needs one Godot test of track paths.
[opinion]

## 9. Game-side work, whatever the source

| Work | Files | Size | Notes |
|---|---|---|---|
| Listen, not Talk, for whoever is not speaking; menu open is not talking | villager.gd, gossip.gd, main.gd:3558 | S | split "held" (Idle, look at them) from `talk()`; fixes A2, A3 with no new clip |
| Random start phase on every loop, small speed spread | body.gd `play()` | S | kills in-step crowds |
| Extra clips as data, not constants | body.gd (`OPTIONAL`), data/characters.json | S | a list per character; a missing clip falls back as Dance does now |
| One-shots | body.gd | S | `play_once(name)` then back to the loop; AnimationPlayer's queue does it |
| Idle variants and fidgets | body.gd, villager.gd | M | 2 to 4 idles picked by a per-character seed; a fidget every 10 to 25 s; never while held, seated or in a scene |
| Talk variants by mood | villager.gd, story_player.gd:174-183 | S after clips | the line's mood picks Talk, TalkWarm, TalkAngry |
| Mood posture | rig.gd, body.gd `set_mood()` | S to M | a slump, a lifted chest, a head tilt per mood, eased like the lean. No clips needed. Claude can do this well: it is the kind of layer rig.gd already is |
| Upper-body gestures over any loop | new gesture_layer.gd beside hand_pose.gd | M | a SkeletonModifier3D that samples a gesture clip's spine-and-arm tracks and blends them over the loop. Fits today's set-up. An AnimationTree with a blend mask is the textbook way but means rewriting body.gd's play, stride scaling and every `current()` reader (about ten places): L |
| Wave when Nora passes | villager.gd, townsfolk.gd | S after the gesture layer | once a day per person, friends only |
| Sit-down and stand-up | townsfolk.gd, cafe_visits.gd, workers.gd, player.gd | M | arrive 0.25 m in front, snap to the seat, play SitDown; armrests and tables may clip |
| Seated talk | cafe_visits.gd, story scenes `@anim x SitTalk` | S | clip proven |
| Dancing at the party | town_events.gd, party_check.gd, data/town_events.json | M | bring back the floor spots; each guest gets a dance by a seed of the day and the person; mirrored and phase-shifted copies so nobody is in step; skirts get the upright dances; Nora's Dance row returns |
| NPC activities and Nora's own work | villager.gd routines, jobs.gd, workers.gd, player.gd, main.gd `ACTIVITY_TOOLS` | M | Work is one loop for everything today. Pack 2's free Farm_PlantSeed, Farm_Watering, Farm_Harvest and TreeChopping map one to one onto planting, watering, harvesting and felling (the chop is a coded pose now); Reach at counters, Crouch for beds |
| Lantern, carrying | empire.gd, workers.gd | S | pack 1's Idle_Torch or pack 2's Idle_Lantern for the lantern arm; pack 2's Walk_Carry for the kids' wool, else a carry pose as a layer like ride_pose.gd |
| Story staging | data/scenes/*.scene | M | `@anim` and a new `@gesture` through Acts 2 to 4; text files, but it is hundreds of lines to place |
| Animals: graze, sit, lie | art/world_assets/wildlife/tripo_build.py, wild_animal.gd | M | script-keyed poses on the kiln rigs (the gait solver is there); wild_animal.gd already asks for Graze |
| Relaxed fingers | tools/add_knit_hands.py (curl), all finger rigs | S to M | fixes the flat hands |

## 10. Plan

**Stage 0. This week, nothing needed from Alex (about a day of agent work).**
1. Tool: fold the review copy's changes into tools/retarget_anims.py; fix `k_leg` for `--same-bones`; refuse a
   loop named like its library clip; a batch script over all 25 _eyes blends. S.
2. Clips from what is already here: Nora's Dance for everyone; from the CC0 pack SitTalk, SitDown, StandUp,
   PickUp, Crouch, the formal walk, and Reach and Torch as upper-body layers. Mirrored copies for variety. S.
3. Game: the listen fix, random phase, one-shots, seated talk, dancing back at the party with Nora's dance
   (phase-shifted and mirrored), mood posture in rig.gd. S to M each.
4. Look at it in the game (`--only=party`, `--only=rig`, `--only=cafe`) and show Alex pictures before going on.
   Ask before any full autotest.

**Stage 1. CC0 first: 2 minutes from Alex, no licence question.**
1. Alex downloads "Universal Animation Library 2", Standard, from quaternius.com, into a folder outside the repo.
2. Claude sheets every clip on three body types, Alex strikes what he dislikes, Claude batches the rest:
   planting, watering, harvesting, chopping, carrying, the lantern idle, folded arms, the nod and the "no",
   eating, opening a chest.
3. Optional, paid: the full editions of both packs for the shop-counter set, more idles, seated nodding,
   crying, drinking, fishing. Confirm price and licence on the page first.
4. Tell the agent rigging the new townsfolk to keep each Hyper3D export's clips (hyper3d_clips.py --probe).

**Stage 1b. Mixamo, for what CC0 does not have: about half an hour from Alex, and one decision.**
1. Decide the licence route (private repo, or sidecar files kept out of git, or no Mixamo at all).
2. Download the dances first, then waves, claps, laughs, shrugs and the idle and talk variants (section 6).
3. Claude sheets every clip, Alex strikes the ones he dislikes, Claude batches the rest onto everyone.

**Stage 2. Systems (two to three days of agent work).** Sidecar clip files; idle variants and fidgets; the
gesture layer; talk variants by mood; waves; sit transitions; activities; `@gesture` in story scenes.

**Stage 3. Polish.** Relaxed fingers and Mixamo finger motion on the finger rigs; animal graze, sit, lie;
a mouth flap only if Alex still wants it after seeing stages 0 to 2.

## 11. Risks

- **Licence** (A1). The only risk that is not technical.
- **Unseen in the engine.** Every claim about looks rests on Blender sheets. Cross-fades between very
  different poses (a deep dance into Idle at 0.22 s) may snap; one-shots need their own blend times.
- **Bodies differ.** Wide or skirted characters will clip on some clips. Each clip needs a sheet per body type
  before it ships; the tool's `--arm-spread` exists for exactly this.
- **The checks.** `--only=rig` requires every loop to move only its own bones, `--only=party` checks pairs
  talking and "no Dance row". Each stage must update its checks.
- **Repo weight** (A8) if clips are baked the old way.
- **Taste.** Alex removed a dance once. Show sheets and a short capture per dance before wiring it to guests.

## 12. Before committing Mixamo-derived files to a public repo, verify

1. Read section 3.6 of Adobe's General Terms yourself (link above) and decide whether a public repo is
   "stand-alone" distribution. If in doubt, ask Adobe support in writing, or do not commit them.
2. If the repo stays public: confirm the sidecar folder is in .gitignore and `git status` shows none of them.
3. Check Hyper3D's terms for clips that came with its rigs (Nora's Dance is already public).
4. Add the long-missing credits and licences list (STEAM_READINESS line 79): Quaternius CC0, Mixamo if used,
   Hyper3D, Tripo, Poly Haven, Freesound.
5. Keep the downloaded FBX files out of the repo in every case. They are the raw files.

## Files

- anim/sheets/ual_overview_00..05.jpg and sheets/ual/*.jpg: all 43 library clips.
- anim/sheets/retarget_ual/*.jpg: Dance, Torch, Point, Formal, Talk, Idle on Rowan, Lars, Sabrina.
- anim/sheets/retarget_more/*.jpg: Nora's dance, the Mixamo dance, SitTalk, SitDown, StandUp,
  PickUp on the same three; the Mixamo dance on Lily and on Lars's finished model; Nora's own dance.
- anim/sheets/procedural/*.jpg: the old script-keyed loops.
- anim/sheets/inspect_composite.jpg: nine of the sheets in one picture.
- anim/retarget_anims_copy.py: the review copy of the tool. render_clips.py, sheet.py, glbinfo.py: my
  render, tiling and GLB-measuring scripts. anim/logs/: every run's output.
- anim/proj/: the retargeted blends and GLBs (scratch; safe to delete).
