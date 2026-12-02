extends SkeletonModifier3D
## Her legs astride the horse (horse.gd adds this to her skeleton while she rides; Alex, 2026-12-02:
## "make it so her legs are on either side of the horse"). She plays SitIdle in the saddle, which is
## a chair's sit: knees together, straight out in front. This turns each thigh out and down over
## the horse's barrel and hangs the shin from the knee, on top of whatever the loop poses, eased in
## and out. Directions are in her own space (she faces +Z, her left is +X), for her left leg; the
## right is the mirror. data/horse.json "astride": {"thigh": [x, y, z], "shin": [x, y, z]}.

var on := false
var weight := 0.0
var thigh := Vector3(0.55, -0.62, 0.55)
var shin := Vector3(0.1, -0.97, -0.22)

var _legs: Array = [] # [upper bone, lower bone, foot bone, side (+1 her left, -1 her right)]


func setup(sk: Skeleton3D, cfg: Dictionary) -> bool:
	if cfg.has("thigh"):
		thigh = _vec(cfg["thigh"], thigh)
	if cfg.has("shin"):
		shin = _vec(cfg["shin"], shin)
	_legs = []
	for pair in [["Left", 1.0], ["Right", -1.0]]:
		var up := sk.find_bone(str(pair[0]) + "UpperLeg")
		var lo := sk.find_bone(str(pair[0]) + "LowerLeg")
		var foot := sk.find_bone(str(pair[0]) + "Foot")
		if up >= 0 and lo >= 0 and foot >= 0:
			_legs.append([up, lo, foot, float(pair[1])])
	return _legs.size() == 2


func _vec(a, fallback: Vector3) -> Vector3:
	if a is Array and (a as Array).size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


func _process(delta: float) -> void:
	weight = move_toward(weight, 1.0 if on else 0.0, delta * 5.0)


func _process_modification() -> void:
	if weight <= 0.0:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	for leg in _legs:
		var side: float = leg[3]
		_aim(sk, int(leg[0]), int(leg[1]), Vector3(thigh.x * side, thigh.y, thigh.z))
		_aim(sk, int(leg[1]), int(leg[2]), Vector3(shin.x * side, shin.y, shin.z))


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
