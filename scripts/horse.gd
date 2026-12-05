extends Node3D
## Her horse (data/horse.json). Alex, 2026-12-01: "add this horse so we can ride it, it's in the
## stable of the barn by farmer lars, costs 1500 coin to own. rig it similarly to the dog, default
## speed is 2x faster than our running speed and helps her save on energy. It will always be stored
## in the barn when she's done using it he'll just walk there himself."
##
## - It lives in a stall of Lars's barn (World.barn_horse_stall(): the barn's own node, so it follows
##   the world editor). Before she owns it, it stands there to be looked at; Lars's menu sells it
##   once Act 1 is done (rows_for()), and so does a click on the horse itself.
## - G (the "ride" key) gets her on when it's beside her out of doors, and off again; from further
##   away G whistles and it trots out of its stall to her, and she gets on when it arrives. The
##   whistle reaches anywhere on the map (call_reach); from more than `far` metres it comes at a
##   gallop (far_speed). A click on it does the same from its menu.
## - Riding, she goes at `speed` times her RUNNING speed whether or not Shift is held
##   (player.ride_mult), sat in the saddle (her SitIdle loop, her body lifted by `saddle`), and the
##   tiredness of hunger and cold counts `energy_mult` (Game.ride_energy_mult). Wading costs her
##   nothing on horseback (hazards.gd).
## - When she gets off, it waits `home_wait` seconds (long enough to dig a patch or comb an animal
##   and get back on), then walks home on the walking grid, into the
##   barn and its stall, and waits there. Saved as Game.flags["horse"] = [x, z, yaw]; a loaded game
##   finds it in its stall (an old save's horse too).
## - She gets off by herself for anything that isn't travelling: a story scene, sleep, knitting,
##   first person, the cinematic camera, the world editor, build mode, playing the dog, starting an
##   activity, or going indoors. It never herds and never counts as a herder (only she and the dog
##   do: Alex, 2026-11-16).
##
## The model is Alex's Hyper3D horse (assets/wildlife/horse.glb, art/world_assets/wildlife), with its
## own Idle, Walk, Trot and Run and their strides in the data.

const Data = preload("res://scripts/data.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Interiors = preload("res://scripts/interiors.gd")
const World = preload("res://scripts/world.gd")
const RidePose = preload("res://scripts/ride_pose.gd")

var main # main.gd
var data := {}
var riding := false
var owned := false
var state := "" # "stall" in its stall, "coming" to her whistle, "loose" where she left it, "homing" on its way back
var _model: Node3D
var _anim: AnimationPlayer
var _loop := ""
var _route: Array = [] # the way it's walking, coming or homing
var _mount_on_arrival := false
var _home_t := 0.0
var _astride: RidePose # her legs either side of the horse (ride_pose.gd), on her skeleton
var _gallop := false # she came to a whistle: she gallops the whole way
var _far := false # whistled from a long way off: it comes at a gallop
var _t := 0.0


func _ready() -> void:
	name = "Horse"
	data = Data.load_json("horse")
	visible = false


func econ(key: String, fallback):
	return data.get(key, fallback)


func size() -> float:
	return float(econ("scale", 1.0))


## Its stall in the barn as the barn stands now ({} without the barn's model).
func stall() -> Dictionary:
	if not World.barn_ready():
		return {}
	return World.barn_horse_stall(float(econ("behind", 1.2)) * size())


## From the save: whether it's hers. Either way it stands in its stall (where there is one).
func apply() -> void:
	riding = false
	_route = []
	_mount_on_arrival = false
	Game.ride_energy_mult = 1.0
	World.barn_extra_movers = []
	if main != null and main.player != null: # on foot, whatever the last game had her doing
		_sit_astride(false)
		main.player.riding = false
		main.player.ride_mult = 1.0
		if main.player.body:
			main.player.body.position.y = 0.0
	var e = Game.flags.get("horse", null)
	owned = e is Array and (e as Array).size() >= 3
	_ensure_model()
	state = ""
	if _stable():
		return
	# no barn (yet: _process stables it as soon as there is one): an owned horse stands where the
	# save left it, an unowned one isn't about
	visible = owned
	if owned:
		position = Vector3(float(e[0]), 0, float(e[1]))
		rotation.y = float(e[2])


## Puts it in its stall. False when there's no barn.
func _stable() -> bool:
	var st := stall()
	World.barn_horse = not st.is_empty()
	World.barn_gate_hold = {}
	if st.is_empty():
		return false
	position = st["stall"]
	rotation.y = float(st["yaw"])
	if str(st["gate"]) != "":
		World.barn_gate_hold[str(st["gate"])] = true
	state = "stall"
	visible = true
	_route = []
	return true


func _save() -> void:
	if owned:
		Game.flags["horse"] = [snappedf(position.x, 0.01), snappedf(position.z, 0.01), snappedf(rotation.y, 0.001)]


func _ensure_model() -> void:
	if _model != null:
		return
	_model = Catalog.model(str(econ("model", "res://assets/wildlife/horse.glb")), self)
	if _model == null:
		return
	var s := size()
	_model.scale *= s
	_model.position.z = -float(econ("seat_forward", 0.45)) * s # the saddle over the point she stands at
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	_anim = aps[0] if not aps.is_empty() else null
	if _anim:
		for n in ["Idle", "Walk", "Trot", "Run"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_play("Idle", 0.0)
	# its hitbox: click it for its menu
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 1.9, 2.5) * s
	cs.shape = bs
	cs.position = Vector3(0, 0.95, 0.4) * s
	body.add_child(cs)
	body.set_meta("target", self)
	add_child(body)


## Its loop for a ground speed: each plays near the speed its stride was keyed for.
func _play_for(v: float) -> void:
	var st: Dictionary = econ("stride", {})
	var s := size()
	var walk := float(st.get("Walk", 1.156)) * s
	var trot := float(st.get("Trot", 3.401)) * s
	var run := float(st.get("Run", 5.556)) * s
	_play("Idle" if v < 0.1 else ("Walk" if v < (walk + trot) * 0.5 else ("Trot" if v < (trot + run) * 0.5 else "Run")), v)


func _play(loop: String, ground_speed: float) -> void:
	if _anim == null:
		return
	if not _anim.has_animation(loop):
		loop = "Walk" if loop != "Idle" and _anim.has_animation("Walk") else "Idle"
	if loop != _loop:
		_anim.play(loop, 0.25)
		_loop = loop
	var stride := float((econ("stride", {}) as Dictionary).get(loop, 1.0)) * size()
	_anim.speed_scale = 1.0 if loop == "Idle" else clampf(ground_speed / maxf(stride, 0.01), 0.3, 2.0)


# --- buying it ----------------------------------------------------------------------------------

func price() -> int:
	return int(econ("price", 1500))


## Whether Lars is selling: from the start of the game, to anyone with the coins (Alex, 2026-12-02:
## "users can unlock horse and ride at any point in the game as long as they have the coin").
func for_sale() -> bool:
	return not owned


## Lars's rows.
func rows_for(_v) -> Array:
	if owned:
		return [main._act("noop", "%s is yours. She's in the barn: G to whistle for her" % display_name(), false)]
	if not for_sale():
		return []
	return [main._act("horse_buy", "Buy his horse  (%sc · twice your running speed)" % main._thousands(price()), Game.coins >= price())]


func action(v, id: String) -> void:
	if id == "horse_buy":
		buy(v)


## Hers for the price. `v`: Lars, when it's bought from his menu (he says his line).
func buy(v = null) -> bool:
	if not for_sale() or not Game.spend(price()):
		return false
	owned = true
	_ensure_model()
	if state != "stall" and not _stable(): # no barn: she stands by Nora
		var p: Vector3 = main._open_near(main.player.position, 2.5)
		position = Vector3(p.x, 0, p.z)
		rotation.y = main.player.rotation.y
		visible = true
	_save()
	if v != null:
		main._say(v, str(econ("line", "She's yours.")))
	main.hud.show_toast(str(econ("bought_toast", "New: a horse. Press G to whistle for her, G beside her to ride, G again to get off. She walks back to the barn by herself.")))
	return true


# --- her menu -------------------------------------------------------------------------------------

func display_name() -> String:
	return str(econ("name", "Your horse"))


func ke_actions() -> Array:
	if not owned:
		if not for_sale():
			return [{"id": "noop", "label": str(econ("not_yet", "Lars's horse. He isn't selling her yet")), "enabled": false}]
		return [{"id": "buy", "label": "Buy her from Lars  (%sc)" % main._thousands(price()), "enabled": Game.coins >= price()}]
	if riding:
		return [{"id": "dismount", "label": "Get off", "enabled": true}]
	var why := _blocked()
	return [{"id": "mount", "label": "Ride her  (G)" if why == "" else "Ride her: %s" % why, "enabled": why == ""}]


func ke_action(id: String) -> void:
	match id:
		"buy":
			buy(main._villager("lars") if main.has_method("_villager") else null)
		"mount":
			_leave_fps()
			if _indoors(position) or _indoors(main.player.position):
				call_over()
			else:
				main.player.walk(main._find_path(main.player.position, position + global_transform.basis.x * 1.1), func(): mount())
		"dismount":
			dismount()


## Why she can't ride at all just now ("" when she could, once out of doors).
func _blocked() -> String:
	if not owned:
		return "You have no horse."
	if main.dog != null and main.dog.controlled:
		return "Not while you're the dog (Tab)."
	if main.fp_blocked():
		return "Not now."
	if main.fps.active and main.fps.locked:
		return "Step away from here first."
	if main.player.busy:
		return "Finish what you're doing first."
	return ""


## Why she can't get on now ("" when she can).
func why_not() -> String:
	var why := _blocked()
	if why == "" and _indoors(main.player.position):
		return "Not indoors!"
	return why


func _indoors(p: Vector3) -> bool:
	return main.building_at(p) or Interiors.inside_of(p) != ""


## Inside the barn's walls (worked out here: World.barn_inside is a frame old).
func _in_barn(p: Vector3) -> bool:
	var q: Vector3 = World.barn.global_transform.affine_inverse() * p
	return absf(q.x) < World.BARN_SIZE.x * 0.5 and absf(q.z) < World.BARN_SIZE.y * 0.5


## The G key (main.gd): on, off, or whistle her over.
func key() -> void:
	if not owned:
		return
	if riding:
		dismount()
		return
	_leave_fps()
	var d := Vector2(position.x - main.player.position.x, position.z - main.player.position.z).length()
	if d <= float(econ("mount_reach", 4.0)) and not _indoors(position) and not _indoors(main.player.position):
		mount()
	elif d <= float(econ("call_reach", 2000.0)):
		call_over()
	else:
		main.hud.show_toast(str(econ("too_far", "She's too far off to hear you whistle. She'll be in Lars's barn.")))


## First person (V) hands back the overhead camera when she goes to ride: from her eyes beside the
## horse in its stall the camera sat in its flank (Alex's screenshot, 2026-12-02).
func _leave_fps() -> void:
	if main.fps.active and not main.fps.locked:
		main.fps.leave()


func mount() -> bool:
	var why := why_not()
	if why != "":
		main.hud.show_toast(why)
		return false
	_route = []
	_mount_on_arrival = false
	World.barn_extra_movers = []
	World.barn_gate_hold = {}
	state = "ridden"
	riding = true
	main.player.walk([])
	position = main.player.position
	rotation.y = main.player.rotation.y
	_set_speed()
	main.player.riding = true
	Game.ride_energy_mult = float(econ("energy_mult", 0.5))
	return true


## Her legs astride while she rides: the pose lives on her skeleton, so it's made again for a new
## body (the act skip swaps her model).
func _sit_astride(yes: bool) -> void:
	var body = main.player.body if main != null and main.player != null else null
	var sk: Skeleton3D = body.skeleton if body != null else null
	if sk == null:
		return
	if not is_instance_valid(_astride) or _astride.get_parent() != sk:
		if not yes:
			return
		_astride = RidePose.new()
		if not _astride.setup(sk, econ("astride", {})):
			_astride.free()
			_astride = null
			return
		sk.add_child(_astride)
	_astride.on = yes


## Riding, both her paces are `speed` times her run: no need to hold Shift on a horse.
func _set_speed() -> void:
	var pl = main.player
	var k := float(econ("speed", 2.0))
	pl.ride_mult = k if pl.running else k * pl.run_speed / maxf(pl.walk_speed, 0.01)


func dismount() -> void:
	if not riding:
		return
	riding = false
	_sit_astride(false)
	main.player.ride_mult = 1.0
	main.player.riding = false
	Game.ride_energy_mult = 1.0
	if main.player.body:
		main.player.body.position.y = 0.0
	# she steps down beside it
	var side: Vector3 = main.player.global_transform.basis.x * 1.0
	for q in [main.player.position + side, main.player.position - side]:
		if main._walkable(main._cell(q)):
			main.player.position = Vector3(q.x, 0, q.z)
			break
	state = "loose"
	_home_t = float(econ("home_wait", 300.0))
	_save()


## The whistle only (the J key `call_horse`, and a HUD button later): plays the whistle and brings her at a gallop from
## anywhere, never getting on. Out of the saddle only; a no-op while she rides.
func call_horse() -> void:
	if not owned or riding:
		return
	_leave_fps()
	call_over(false)


## A whistle: she trots over on the walking grid (out of her stall and the barn, if she's home) to
## stand beside Nora, who gets on when she arrives. With Nora inside the barn she comes out to the
## yard in front of its doors.
func call_over(and_mount: bool = true) -> void:
	var why := _blocked()
	if why != "":
		main.hud.show_toast(why)
		return
	var to: Vector3
	var st := stall()
	var in_barn: bool = not st.is_empty() and _in_barn(main.player.position)
	if in_barn:
		to = main._open_near(st["front"], 0.6)
	elif _indoors(main.player.position):
		main.hud.show_toast(str(econ("whistle_indoors", "Whistle for her out of doors.")))
		return
	else:
		to = main._open_near(main.player.position, 1.6)
	var way: Array = _way_out(to)
	if way.is_empty():
		main.hud.show_toast("She can't find a way to you from there.")
		return
	_route = way
	_far = position.distance_to(to) > float(econ("far", 60.0))
	_gallop = true # a whistle always brings her at a gallop (far_speed)
	_mount_on_arrival = and_mount
	state = "coming"
	if in_barn and and_mount: # she walks out to meet her, and gets on whichever of them arrives last
		var meet: Vector3 = main._open_near(to + (to - st["aisle"]).normalized() * 1.4, 0.8)
		main.player.walk(main._find_path(main.player.position, meet), func():
			if owned and not riding and state == "loose" and position.distance_to(main.player.position) <= float(econ("mount_reach", 4.0)) and why_not() == "":
				mount())
	World.barn_gate_hold = {}
	main.audio.play("whistle", float(econ("whistle_db", 0.0)))
	main.hud.show_toast(str(econ("out_toast", "%s walks out to the yard. G beside her to get on.") if in_barn else (econ("far_toast", "You whistle. %s is a long way off, but she's coming.") if _far else econ("whistle_toast", "You whistle. %s comes trotting."))) % display_name())


## The way from where it stands to `to`: from its stall, by the aisle (the stall itself is solid on
## the walking grid, as the sheep's are).
func _way_out(to: Vector3) -> Array:
	if state == "stall":
		var st := stall()
		if not st.is_empty():
			var way: Array = main._find_path(st["aisle"], to)
			if way.is_empty():
				return []
			way.push_front(st["aisle"])
			return way
	return main._find_path(position, to)


## Home by itself: the walking grid to the barn's aisle, then into its stall.
func go_home() -> bool:
	var st := stall()
	if st.is_empty():
		return false
	var way: Array = []
	if position.distance_to(st["aisle"]) > 0.6:
		way = main._find_path(position, st["aisle"])
		if way.is_empty():
			return false
	way.append(st["aisle"])
	way.append(st["stall"])
	_route = way
	_mount_on_arrival = false
	state = "homing"
	return true


func _process(delta: float) -> void:
	if main == null or main.player == null or _model == null:
		return
	if state == "" and not riding: # the barn wasn't built yet when the game loaded (or there is none)
		_stable()
	elif state == "stall": # the barn moved (the world editor, the layout laid after the load) or went
		var here := stall()
		if here.is_empty():
			World.barn_horse = false
			World.barn_gate_hold = {}
			state = ""
			visible = owned
		elif position.distance_to(here["stall"]) > 0.01 or absf(angle_difference(rotation.y, float(here["yaw"]))) > 0.01:
			_stable()
	if riding:
		if _must_get_off():
			dismount()
			return
		_set_speed()
		_sit_astride(true)
		position = main.player.position
		rotation.y = main.player.rotation.y
		if main.player.body:
			main.player.body.position.y = float(econ("saddle", 1.5)) * size()
		_play_for(main.player.speed)
		_t -= delta
		if _t <= 0.0:
			_t = 1.0
			_save()
		return
	match state:
		"coming":
			if _walk(delta, float(econ("far_speed", 8.0)) if _gallop else float(econ("come_speed", 4.6))):
				state = "loose"
				_home_t = float(econ("wait_for_her", 300.0))
				_save()
				if _mount_on_arrival and position.distance_to(main.player.position) <= float(econ("mount_reach", 4.0)) and why_not() == "":
					mount()
				_mount_on_arrival = false
		"homing":
			var st := stall()
			var last := _route.size() <= 1 # the last step, into the stall
			if _walk(delta, float(econ("stall_speed", 1.2)) if last else float(econ("home_speed", 3.0))):
				if not _stable():
					state = ""
				_save()
			elif last and not st.is_empty():
				rotation.y = lerp_angle(rotation.y, float(st["yaw"]), 1.0 - exp(-delta * 3.0))
		"loose":
			_play("Idle", 0.0)
			_home_t -= delta
			if _home_t <= 0.0 and not go_home():
				_home_t = 5.0 # no way home just now (or no barn): try again shortly
		_:
			_play("Idle", 0.0)
	World.barn_extra_movers = [position] if state == "coming" or state == "homing" else []


## One frame along `_route`. True when it has arrived.
func _walk(delta: float, spd: float) -> bool:
	if _route.is_empty():
		_play("Idle", 0.0)
		return true
	var next: Vector3 = _route[0]
	var to := next - position
	to.y = 0.0
	if to.length() <= spd * delta:
		position = Vector3(next.x, main.regions.relief(next.x, next.z) if main.regions else 0.0, next.z)
		_route.remove_at(0)
		if _route.is_empty():
			_play("Idle", 0.0)
			return true
	else:
		position += to.normalized() * spd * delta
		position.y = main.regions.relief(position.x, position.z) if main.regions else 0.0
		if state != "homing" or _route.size() > 1:
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-delta * 6.0))
	_play_for(spd)
	return false


func _must_get_off() -> bool:
	return main.fp_blocked() or main.fps.active or main.player.busy or _indoors(main.player.position)
