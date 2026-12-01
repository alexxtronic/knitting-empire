extends SkeletonModifier3D
## Fingers that close round what she holds, for a rig with finger bones (Nora's Hyper3D model,
## 2026-12-01). The old Tripo Nora had none, so her fists were shape keys (grip_R, knit_L:
## tools/add_grip.py); here the same fists are turns of the finger bones, laid over whatever the loop
## poses each frame:
##   - grip: the right hand round a tool's handle (main.gd turns it on while the tool shows)
##   - hold: the left hand round the lantern's ring (body.hold_left, empire.gd)
## The knitting fists are keyed in the SitKnit loop itself (tools/add_knit_hands.py), not here.
##
## tools/hand_poses.py works out each joint's turn at rest (the fingers about their bone's direction x the
## palm's normal, the thumb toward the handle) and writes it to data/characters.json "hands"; this turns
## each bone that way, eased in and out, on top of whatever the loop poses.

var grip := 0.0 # 0..1, eased toward grip_on
var hold := 0.0
var grip_on := false
var hold_on := false

var _turns := {"Right": [], "Left": []} # [bone index, local axis, full angle (radians)]
var _ok := false


## cfg: data/characters.json "hands": "grip" and "hold", each a list of [bone, axis (the model's space at
## rest, Godot's axes), degrees], from tools/hand_poses.py.
func setup(sk: Skeleton3D, cfg: Dictionary) -> bool:
	for pair in [["Right", "grip"], ["Left", "hold"]]:
		for t in cfg.get(pair[1], []):
			var b := sk.find_bone(str(t[0]))
			var ax: Array = t[1]
			if b < 0 or ax.size() != 3:
				continue
			var w := Vector3(float(ax[0]), float(ax[1]), float(ax[2])).normalized()
			var local: Vector3 = (sk.get_bone_global_rest(b).basis.orthonormalized().inverse() * w).normalized()
			(_turns[pair[0]] as Array).append([b, local, deg_to_rad(float(t[2]))])
	_ok = not (_turns["Right"] as Array).is_empty() or not (_turns["Left"] as Array).is_empty()
	return _ok


func has_grip() -> bool:
	return not (_turns["Right"] as Array).is_empty()


func _process(delta: float) -> void:
	var k := 1.0 - exp(-delta * 14.0)
	grip = lerpf(grip, 1.0 if grip_on else 0.0, k)
	hold = lerpf(hold, 1.0 if hold_on else 0.0, k)
	if absf(grip - (1.0 if grip_on else 0.0)) < 0.005:
		grip = 1.0 if grip_on else 0.0
	if absf(hold - (1.0 if hold_on else 0.0)) < 0.005:
		hold = 1.0 if hold_on else 0.0


func _process_modification() -> void:
	if not _ok:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	for side in ["Right", "Left"]:
		var w := grip if side == "Right" else hold
		if w <= 0.0:
			continue
		for t in _turns[side]:
			var b: int = t[0]
			sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(t[1], float(t[2]) * w))
