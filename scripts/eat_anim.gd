extends Node
## Eating or drinking from her bag (Alex, 2026-12-02: "Add animation and munch sound ... for when she
## drinks it or eats anything from her inventory"): her right hand comes up to her mouth and back twice,
## laid over whatever loop she plays (the wardrobe view's two-bone ReachIK, on her right arm), with a
## small stand-in of what she has in that hand (a takeaway cup for coffee, a round bite of its colour for
## anything else), and the munch (quieter for a drink). main.eat_item() calls play() after a bite.

const WardrobeView = preload("res://scripts/wardrobe_view.gd")
const Hud = preload("res://scripts/hud.gd")
const DUR := 2.4 # seconds for both trips of the hand
const DRINKS := ["coffee", "witch_potion"]

var main: Node
var t := -1.0 # seconds into the bite, -1 when she isn't eating
var item := ""
var peak_move := 0.0 # how far her right hand rose toward her mouth at most (the check reads it)
var _ik: WardrobeView.ReachIK
var _prop: BoneAttachment3D
var _hand0 := Vector3.ZERO
var _sk: Skeleton3D


func play(what: String) -> void:
	stop()
	var body = main.player.body if main and main.player else null
	if body == null or body.skeleton == null:
		return
	var sk: Skeleton3D = body.skeleton
	if sk.find_bone("RightHand") < 0:
		return
	item = what
	t = 0.0
	peak_move = 0.0
	_ik = WardrobeView.ReachIK.new()
	_ik.body = main.player
	_ik.side = 1
	sk.add_child(_ik)
	_prop = BoneAttachment3D.new()
	_prop.bone_name = "RightHand"
	sk.add_child(_prop)
	_prop.add_child(_make_prop(what))
	_hand0 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	_sk = sk
	if not sk.skeleton_updated.is_connected(_measure):
		sk.skeleton_updated.connect(_measure)
	if main.audio:
		main.audio.play("munch", -9.0 if what in DRINKS else -2.0, 0.05)


func active() -> bool:
	return t >= 0.0


func stop() -> void:
	if is_instance_valid(_ik):
		_ik.queue_free()
	if is_instance_valid(_prop):
		_prop.queue_free()
	_ik = null
	_prop = null
	t = -1.0


func _process(delta: float) -> void:
	if t < 0.0:
		return
	t += delta
	if t >= DUR or not is_instance_valid(_ik) or main.player.busy:
		stop()
		return
	var sk := _ik.get_skeleton()
	if sk == null:
		stop()
		return
	_ik.weight = 0.5 - 0.5 * cos(TAU * 2.0 * t / DUR) # up, down, up, down
	var head := sk.find_bone("Head")
	var fwd: Vector3 = main.player.global_transform.basis.z
	var mouth: Vector3 = sk.global_transform * sk.get_bone_global_pose(head).origin if head >= 0 else main.player.global_position + Vector3.UP * 1.5
	_ik.target = mouth + fwd * 0.12 + Vector3.DOWN * 0.04


## Her bones as the modifiers left them are only readable here (outside it they are the loop's pose).
func _measure() -> void:
	var sk := _sk
	if t < 0.0 or not is_instance_valid(sk):
		return
	var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	peak_move = maxf(peak_move, hand.y - _hand0.y)


func _make_prop(what: String) -> Node3D:
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.7
	if what == "coffee":
		var cup := CylinderMesh.new()
		cup.top_radius = 0.038
		cup.bottom_radius = 0.03
		cup.height = 0.11
		mi.mesh = cup
		mat.albedo_color = Color(0.93, 0.9, 0.84)
		var lid := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.036
		lm.bottom_radius = 0.04
		lm.height = 0.015
		lid.mesh = lm
		lid.position.y = 0.06
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.35, 0.22, 0.14)
		lid.material_override = lmat
		mi.add_child(lid)
	else:
		var s := SphereMesh.new()
		s.radius = 0.035
		s.height = 0.06
		mi.mesh = s
		var info = Hud.Slot.ITEM_INFO.get(what, Hud.Slot.extra.get(what, ["", Color(0.85, 0.6, 0.35)]))
		mat.albedo_color = info[1]
	mi.material_override = mat
	mi.position = Vector3(0, 0.08, 0.03) # in her palm, past the wrist
	return mi
