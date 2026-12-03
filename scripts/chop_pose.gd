extends SkeletonModifier3D
## Her axe swing while she fells a tree (Alex, 2026-12-02: "can we add a chopping animation?";
## 2026-12-03: "should just be the axe hand moving, the left hand stays by her side. Should be 3
## chops and 3 chop sounds at a faster pace"). Her rig has no chop loop, so this turns her RIGHT arm
## (the axe hand, main.gd's TOOL_HOLD) and a little of her chest over whatever the loop poses:
## `swings` one-handed chops, each raising the axe over her right shoulder, then bringing it down to
## the trunk in front of her. Her left arm is never touched: it hangs as the loop has it. main.gd
## adds it to her skeleton (`_update_chop()`), calls start() when the felling begins, and `impact`
## is called at the moment each blow lands (the chop sound). Directions are in her own space (she
## faces +Z, her left is +X), as in ride_pose.gd.

var weight := 0.0
var t := -1.0 # seconds into the chop, -1 when not chopping
var total := 2.4
var swings := 3
var impact: Callable # called with the blow's number when it lands
var _hit := 0
var pose_hold := -1.0 # for a check's pictures: 0..1 holds the pose at that point of a swing
var hand_y := 0.0 # her right hand's height over her feet after the swing's pose (for the check)
var head_y := 0.0 # her head bone's, the same way
var left_hand_y := 0.0 # her left hand's (untouched: it should hang at her side)
var left_rest_y := 0.0 # the same before the chest turns (as the loop has it)
var hand_world := Vector3.ZERO # her right hand in the world, after the swing's pose
var _left := -1
var _handle := Vector3(0, 0, 1) # the handle's direction in the hand bone's own space

var _arm: Array = [] # her right arm: [upper, lower, hand]
var _chest := -1
var _head := -1

# Her right upper and lower arm's directions and the axe handle's (from her fist toward its head),
# at three points of the swing: raised (the elbow out to her right and up, the forearm up and back,
# the axe head behind her shoulder), halfway (the arm up in front of her right shoulder, the axe
# standing over it) and at the blow (the arm reaching forward, the forearm a little across toward
# her middle, the axe out in front of her chest at the trunk). The swing goes through the middle
# key so it stays in an upright plane on her right: a straight blend from raised to the blow swept
# her fist across her eyes in first person. The wrist is turned to the handle's direction, or the
# arm alone left the axe standing up out of her fist.
const UP := [Vector3(-0.6, 0.72, -0.2), Vector3(-0.15, 0.8, -0.55), Vector3(-0.1, 0.45, -0.9)]
const MID := [Vector3(-0.35, 0.4, 0.85), Vector3(-0.2, 0.25, 0.95), Vector3(-0.1, 0.75, 0.65)]
const DOWN := [Vector3(-0.1, -0.4, 0.91), Vector3(0.25, -0.3, 0.92), Vector3(0.35, -0.1, 0.93)]
const MID_AT := 0.55 # how far down the swing the middle key sits


## Arm and handle directions for `down` (0 raised, 1 at the blow): [upper, lower, handle].
static func key(down: float) -> Array:
	var a: Array = UP
	var b: Array = MID
	var k := down / MID_AT
	if down > MID_AT:
		a = MID
		b = DOWN
		k = (down - MID_AT) / (1.0 - MID_AT)
	k = clampf(k, 0.0, 1.0)
	var out: Array = []
	for n in 3:
		out.append((a[n] as Vector3).normalized().slerp((b[n] as Vector3).normalized(), k))
	return out


## `fist_axis` is the handle's direction through her right fist in her model's rest pose (body.gd's
## fist_axis, main.gd's FIST_AXIS).
func setup(sk: Skeleton3D, fist_axis := Vector3(0, 0, 1)) -> bool:
	_arm = []
	var up := sk.find_bone("RightUpperArm")
	var lo := sk.find_bone("RightLowerArm")
	var hand := sk.find_bone("RightHand")
	if up >= 0 and lo >= 0 and hand >= 0:
		_arm = [up, lo, hand]
		_handle = sk.get_bone_global_rest(hand).basis.orthonormalized().inverse() * fist_axis.normalized()
	_chest = sk.find_bone("Chest")
	_head = sk.find_bone("Head")
	_left = sk.find_bone("LeftHand")
	return _arm.size() == 3


func start(secs: float, n: int, on_hit: Callable) -> void:
	total = maxf(secs, 0.5)
	swings = maxi(n, 1)
	impact = on_hit
	t = 0.0
	_hit = 0


func stop() -> void:
	t = -1.0


## 0 raised, 1 at the blow, for the time within one swing (0..1): a brisk lift, a short hold at
## the top, a quick fall to the blow at 0.8, and the axe drawn back a little after.
static func lift(u: float) -> float:
	if u < 0.3:
		return 1.0 - smoothstep(0.0, 0.3, u) # from the last blow (or rest) up
	if u < 0.62:
		return 0.0
	if u < 0.8:
		var k := (u - 0.62) / 0.18
		return k * k
	return 1.0 - 0.25 * smoothstep(0.8, 1.0, u)


func _process(delta: float) -> void:
	var on := t >= 0.0
	if on and pose_hold < 0.0: # held for a picture, the swing waits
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
	if pose_hold >= 0.0:
		u = pose_hold
	var down := lift(u)
	if _left >= 0:
		left_rest_y = sk.get_bone_global_pose(_left).origin.y * sk.global_transform.basis.get_scale().y
	if _chest >= 0: # the chest leans back as she lifts and folds forward into the blow
		var g := sk.get_bone_global_pose(_chest)
		var bend := lerpf(-0.08, 0.1, down) * weight
		g.basis = Basis(Vector3(1, 0, 0), bend) * Basis(Vector3(0, 1, 0), lerpf(0.2, -0.05, down) * weight) * g.basis
		sk.set_bone_global_pose(_chest, g)
	var up: int = int(_arm[0])
	var lo: int = int(_arm[1])
	var hand: int = int(_arm[2])
	var dirs := key(down)
	_aim(sk, up, lo, dirs[0])
	_aim(sk, lo, hand, dirs[1])
	var hg := sk.get_bone_global_pose(hand)
	var now := (hg.basis.orthonormalized() * _handle).normalized()
	var want: Vector3 = dirs[2]
	hg.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(now, want), weight)) * hg.basis
	sk.set_bone_global_pose(hand, hg)
	var sy := sk.global_transform.basis.get_scale().y
	hand_y = sk.get_bone_global_pose(hand).origin.y * sy
	if _head >= 0:
		head_y = sk.get_bone_global_pose(_head).origin.y * sy
	if _left >= 0:
		left_hand_y = sk.get_bone_global_pose(_left).origin.y * sy
	hand_world = sk.global_transform * sk.get_bone_global_pose(hand).origin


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
