extends SkeletonModifier3D
## Her axe swing while she fells a tree (Alex, 2026-12-02: "can we add a chopping animation? just
## swinging the axe twice slowly"). Her rig has no chop loop, so this turns her arms and chest over
## whatever the loop poses: `swings` slow two-handed chops, each raising the axe over her right
## shoulder, holding, then bringing it down and across to the trunk in front of her. main.gd adds it
## to her skeleton (`_chop_pose()`), calls start() when the felling begins, and `impact` is called
## at the moment each blow lands (the chop sound). Directions are in her own space (she faces +Z,
## her left is +X), as in ride_pose.gd.

var weight := 0.0
var t := -1.0 # seconds into the chop, -1 when not chopping
var total := 3.4
var swings := 2
var impact: Callable # called with the blow's number when it lands
var _hit := 0
var hand_y := 0.0 # her right hand's height over her feet after the swing's pose (for the check)
var head_y := 0.0 # her head bone's, the same way

var _arms: Array = [] # [upper, lower, hand, side (+1 her left, -1 her right)]
var _chest := -1
var _head := -1

# Each arm's upper and lower bone directions, raised and at the blow (right arm; left mirrored by
# the stance below). Both hands meet on the handle: raised over the right shoulder, down in front.
const UP_R := [Vector3(-0.25, 0.9, -0.2), Vector3(0.15, 0.95, -0.15)]
const UP_L := [Vector3(0.05, 0.8, -0.05), Vector3(-0.45, 0.85, -0.1)]
const DOWN_R := [Vector3(-0.1, -0.35, 0.93), Vector3(0.2, -0.55, 0.8)]
const DOWN_L := [Vector3(-0.25, -0.35, 0.9), Vector3(-0.15, -0.5, 0.85)]


func setup(sk: Skeleton3D) -> bool:
	_arms = []
	for pair in [["Left", 1.0], ["Right", -1.0]]:
		var up := sk.find_bone(str(pair[0]) + "UpperArm")
		var lo := sk.find_bone(str(pair[0]) + "LowerArm")
		var hand := sk.find_bone(str(pair[0]) + "Hand")
		if up >= 0 and lo >= 0 and hand >= 0:
			_arms.append([up, lo, hand, float(pair[1])])
	_chest = sk.find_bone("Chest")
	_head = sk.find_bone("Head")
	return _arms.size() == 2


func start(secs: float, n: int, on_hit: Callable) -> void:
	total = maxf(secs, 0.5)
	swings = maxi(n, 1)
	impact = on_hit
	t = 0.0
	_hit = 0


func stop() -> void:
	t = -1.0


## 0 raised, 1 at the blow, for the time within one swing (0..1): a slow lift, a hold at the top,
## a quick fall to the blow at 0.8, and the axe drawn back a little after.
static func lift(u: float) -> float:
	if u < 0.15:
		return 1.0 - smoothstep(0.0, 0.15, u) # from the last blow (or rest) up
	if u < 0.65:
		return 0.0
	if u < 0.8:
		var k := (u - 0.65) / 0.15
		return k * k
	return 1.0 - 0.25 * smoothstep(0.8, 1.0, u)


func _process(delta: float) -> void:
	var on := t >= 0.0
	if on:
		t += delta
		var per := total / float(swings)
		while _hit < swings and t >= per * (_hit + 0.8):
			_hit += 1
			if impact.is_valid():
				impact.call(_hit)
		if t >= total:
			t = -1.0
			on = false
	weight = move_toward(weight, 1.0 if on else 0.0, delta * 4.0)


func _process_modification() -> void:
	if weight <= 0.0:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	var per := total / float(swings)
	var u := fposmod(maxf(t, 0.0), per) / per if t >= 0.0 else 0.8
	var down := lift(u)
	if _chest >= 0: # the chest leans back as she lifts and folds forward into the blow
		var g := sk.get_bone_global_pose(_chest)
		var bend := lerpf(-0.15, 0.35, down) * weight
		g.basis = Basis(Vector3(1, 0, 0), bend) * Basis(Vector3(0, 1, 0), lerpf(0.25, -0.1, down) * weight) * g.basis
		sk.set_bone_global_pose(_chest, g)
	for arm in _arms:
		var right: bool = float(arm[3]) < 0.0
		var a: Array = UP_R if right else UP_L
		var b: Array = DOWN_R if right else DOWN_L
		_aim(sk, int(arm[0]), int(arm[1]), (a[0] as Vector3).lerp(b[0], down))
		_aim(sk, int(arm[1]), int(arm[2]), (a[1] as Vector3).lerp(b[1], down))
		if right:
			var sy := sk.global_transform.basis.get_scale().y
			hand_y = sk.get_bone_global_pose(int(arm[2])).origin.y * sy
			if _head >= 0:
				head_y = sk.get_bone_global_pose(_head).origin.y * sy


## Turns `bone` by the shortest way so the line to its `child` points along `dir` (her own space).
func _aim(sk: Skeleton3D, bone: int, child: int, dir: Vector3) -> void:
	var g := sk.get_bone_global_pose(bone)
	var now: Vector3 = sk.get_bone_global_pose(child).origin - g.origin
	if now.length() < 0.0001 or dir.length() < 0.0001:
		return
	var q := Quaternion(now.normalized(), dir.normalized())
	q = Quaternion.IDENTITY.slerp(q, weight)
	g.basis = Basis(q) * g.basis
	sk.set_bone_global_pose(bone, g)
