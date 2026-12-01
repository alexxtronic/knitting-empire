extends RefCounted
## --only=lantern: the lantern in her left fist, close up (Alex, 2026-12-01, on the Hyper3D Nora: "looks
## like my lantern is floating in my hand"). After dark she holds it by its ring: her left hand is closed
## (hand_pose.gd's hold, or the old model's knit_L key), the ring's top sits inside the fist (the fist's
## centre between her knuckles and her curled finger tips), standing and walking, from above and from her
## own eyes looking down. Also run at the end of --only=empire. Saves 60_lantern_close.png,
## 60_lantern_close_walk.png and 60_lantern_fps.png. Leaves the game as it found it.

const FINGER := "LeftHandMiddle"

var _seen := {} # read in skeleton_updated, when the finger bones carry the fist


func run(m: Node) -> void:
	var keep := {"inv": Game.inv.duplicate(true), "hour": Game.hour, "clock": Game.time_running, "cd": m.cam_dist, "pitch": m.cam_pitch, "yaw": m.cam_yaw_goal}
	Game.time_running = false
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	if not Game.has_item("lantern"):
		Game.add_item("lantern", 1)
	Game.hour = 22.0
	var pl = m.player
	pl.walk([])
	pl.cancel_activity()
	var start := Vector3(20.0, 0, 8.0)
	for i in 200:
		var q := Vector3(20.0 + (i % 20) * 2.0, 0, 8.0 - (i / 20) * 2.0)
		if m._walkable(m._cell(q)) and m._walkable(m._cell(q + Vector3(0, 0, -8))):
			start = q
			break
	pl.position = start
	pl.rotation.y = 0.0
	var sk: Skeleton3D = pl.body.skeleton
	sk.skeleton_updated.connect(_read.bind(m, sk))
	await m._wait(1.0)
	var lan := m.get_node_or_null("Lantern") as Node3D
	var a := _gap(m)
	m._check("after dark her left hand closes round the lantern's ring, standing (closed %.2f, the ring's top %.3f m from the fist's centre, %.3f m from her middle finger's tip, fingers %.3f m round)" % [a["closed"], a["ring"], a["tip"], a["curl"]],
		lan != null and lan.visible and a["closed"] > 0.9 and a["ring"] < 0.02 and a["tip"] < 0.06)
	# close, from above and to her left
	var hand: Vector3 = lan.global_position if lan else pl.position
	m.cam_glide = {"pos": hand + Vector3(0, -0.45, 0), "dist": 1.4, "pitch": 22.0}
	m.cam_yaw_goal = deg_to_rad(90.0)
	await m._wait(1.6)
	await m._shot("60_lantern_close.png")
	# walking
	pl.walk([start + Vector3(0, 0, -3), start + Vector3(0, 0, -8)])
	m.cam_yaw_goal = deg_to_rad(-90.0) # she has turned round: her left side
	for i in 12: # the camera keeps up with her hand
		await m._wait(0.1)
		if lan:
			m.cam_target = lan.global_position + Vector3(0, -0.45, 0)
			m.cam_glide = {"pos": m.cam_target, "dist": 1.4, "pitch": 22.0}
	var w := _gap(m)
	await m._shot("60_lantern_close_walk.png")
	m._check("and walking (closed %.2f, the ring's top %.3f m from the fist's centre, %.3f m from her middle finger's tip)" % [w["closed"], w["ring"], w["tip"]],
		w["closed"] > 0.9 and w["ring"] < 0.03 and w["tip"] < 0.07)
	pl.walk([])
	m.cam_glide = {}
	await m._wait(0.5)
	# from her own eyes, looking down at her left hand
	pl.position = start
	pl.rotation.y = 0.0
	m.fps.enter()
	await m._wait(0.4)
	m.fps.pitch = deg_to_rad(-89.0)
	m.fps.yaw = pl.rotation.y
	await m._wait(0.8)
	var f := _gap(m)
	m.hud.root.visible = false # the hotbar would hide her hand
	await m._wait(0.1)
	await m._shot("60_lantern_fps.png")
	m.hud.root.visible = true
	m._check("and from her eyes (first person %s, closed %.2f, the ring's top %.3f m from the fist's centre)" % [m.fps.active, f["closed"], f["ring"]],
		m.fps.active and f["closed"] > 0.9 and f["ring"] < 0.02)
	m.fps.leave()
	sk.skeleton_updated.disconnect(_read)
	Game.inv = keep["inv"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	m.cam_dist = keep["cd"]
	m.cam_pitch = keep["pitch"]
	m.cam_yaw_goal = keep["yaw"]
	await m._wait(0.3)


## The posed left hand as drawn (finger bones included), read when the skeleton has just been updated.
func _read(m: Node, sk: Skeleton3D) -> void:
	var hb := sk.find_bone("LeftHand")
	if hb < 0:
		return
	var fist: Vector3 = sk.get_bone_global_rest(hb).affine_inverse() * (m.player.body.fist_c_l as Vector3)
	_seen["fist"] = sk.global_transform * (sk.get_bone_global_pose(hb) * fist)
	var f1 := sk.find_bone(FINGER + "1")
	var f3 := sk.find_bone(FINGER + "3")
	if f1 >= 0 and f3 >= 0:
		var g3 := sk.get_bone_global_pose(f3)
		var rest3 := sk.get_bone_rest(f3) # the tip: a joint's length past the last joint
		var tip_local: Vector3 = g3 * (Vector3(0, rest3.origin.length(), 0))
		_seen["tip"] = sk.global_transform * tip_local
		_seen["knuckle"] = sk.global_transform * sk.get_bone_global_pose(f1).origin


func _gap(m: Node) -> Dictionary:
	var b = m.player.body
	var closed: float = b.hand_pose.hold if b.hand_pose else (1.0 if b.hold_left else 0.0)
	var lan := m.get_node_or_null("Lantern") as Node3D
	var ring: Vector3 = lan.global_position if lan else Vector3.ZERO
	var out := {"closed": closed, "ring": 9.0, "tip": 9.0, "curl": 9.0}
	if _seen.has("fist"):
		out["ring"] = ring.distance_to(_seen["fist"])
	if _seen.has("tip"):
		out["tip"] = ring.distance_to(_seen["tip"])
		out["curl"] = (_seen["tip"] as Vector3).distance_to(_seen["knuckle"])
	print("LANTERN ring %s fist %s tip %s knuckle %s" % [ring, _seen.get("fist"), _seen.get("tip"), _seen.get("knuckle")])
	return out
