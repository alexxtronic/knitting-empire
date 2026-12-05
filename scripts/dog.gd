extends Node3D
## The farm dog: a golden retriever in a red scarf (assets/props/dog.glb, rigged by tools/rig_dog.py).
##
## Tab hands the player's clicks to him and back (main.gd's toggle_dog). While you play him, a
## click walks him there like it walks Nora, and holding Shift he gallops. The rest of the time he
## keeps Nora company: he trots after her when she gets away from him, gallops to catch up when she
## is far off, and stands at her side looking about when she stops.
##
## Four loops, each keyed so a planted paw stays exactly where it was put. STRIDE is the ground
## speed each covers at speed 1 (rig_dog.py prints it); the loop playing is chosen by his speed and
## sped up or slowed to match it, so his paws never slide.
##
## He herds only while you play him (Alex, 2026-11-16): then he is in homestead.herders, and
## strays shy from him further off than from Nora; following her he moves nothing. For now he's
## with her from the start of every game (main.DOG_FROM_START); in Act 1 he can only herd once the
## pen is built (the "pen_done" flag, main.dog_herds()).
##
## A knitted scarf (scripts/scarves.gd, data/scarves.json) takes the place of his red one: wear_scarf()
## tints the scarf's red in his colour map (dog.glb has one material, so the scarf isn't a part of
## its own; shaders/dog_scarf.gdshader), speeds his trot and gallop, makes each bark frighten more
## (bark_power(), read by wildlife.barked) and keeps its warmth for cold lands (warmth()).
##
## The pack (scripts/kennel.gd): the dogs she buys from Act 2 are this script too, with
## `pack_leader` set. They keep a loose formation behind it (Nora, or the dog she plays), steering
## straight for their place on the walking grid and only asking for a path when something stands
## in the way. They herd nothing and go after nothing: only the player herds. Each has its own coat
## (set_coat(), the fur tinted in the same shader as the scarf) and its own knitted scarf. Far off
## or past the first few, set_lod() has the AnimationPlayer and the steering run a few times a
## second instead of every frame.

const Keys = preload("res://scripts/keybinds.gd")
const SplitHouse = preload("res://scripts/split_house.gd")
const Catalog = preload("res://scripts/catalog.gd")
const WorldLabel = preload("res://scripts/world_label.gd")
const SCARF_SHADER := preload("res://shaders/dog_scarf.gdshader")
const MODEL := "res://assets/props/dog.glb"
const LOOPS := ["Idle", "Walk", "Trot", "Run"]
const STRIDE := {"Walk": 0.669, "Trot": 1.459, "Run": 3.424}
## Walk gives way to Trot above TROT_ABOVE m/s and comes back below WALK_BELOW (two thresholds so
## he doesn't flicker between them); Trot gives way to the gallop likewise.
const TROT_ABOVE := 0.85
const WALK_BELOW := 0.7
const RUN_ABOVE := 2.5
const TROT_BELOW := 2.2
const MIN_RATE := 0.6 # a loop never plays slower than this: a first step is quick, not slow motion
const BLEND := 0.25
const ACCEL := 7.0
const BRAKE := 8.0
const TURN := 9.0
const HEEL := 1.3 # how close to Nora he settles
const ROOM := 1.1 # in a story scene, anyone who comes this close moves him round to her other side
const BARK_EVERY := 0.6 # seconds between barks
const SCARE_RADIUS := 3.4 # sheep move off when he is this close (Nora: homestead.HERD_RADIUS)

var main: Node # main.gd
var controlled := false # the player's clicks move him (Tab)
var barks := 0 # how many times he has barked (for the autotest)
var _bark_t := 0.0 # seconds until he can bark again
var _woof: Label3D
var running := false # Shift held, while he's the one you play
var walk_speed := 1.6 # a brisk trot when you send him somewhere
var run_speed := 4.2 # the gallop
var speed := 0.0 # ground speed right now
var path: Array = []
var _model: Node3D
var _anim: AnimationPlayer
var _repath := 0.0
var _look_t := 0.0
var _giving_way := false # walking round to Nora's far side to make room in a scene
var scarf_q := 0 # the knitted scarf he wears (its rarity: 1 Common .. 6 Fabled), 0 for his red one
var _trot_mult := 1.0
var _run_mult := 1.0
var _bark_mult := 1.0
var _warmth := 0.0
var _scarf_mats := {} # the scarf shader material made for each of the model's own materials
var _scarf_tint: Variant = null # the knitted scarf's colour (null: his own red one)
var model_path := MODEL # a coat's own model, for the breeds to come (kennel.gd)
var pack_index := -1 # one of the pack she bought (kennel.gd), -1 for her first dog
var pack_name := "" # its name, for a pack dog
## Sent home on autopilot (main.send_dog_home, H while the player plays him; Alex, 2026-12-01):
## "going" he runs to `home_spot` by himself at a pace his herd keeps, "waiting" he sits there until
## Nora comes within HOME_RELEASE of him or the player plays him again. "" otherwise.
var home_state := ""
var home_spot := Vector3.ZERO
const HOME_PACE := 3.8 # m/s at most on the way: a follower keeps up at his speed + 0.6, 4.6 at most (wild_animal.gd)
const HOME_RELEASE := 4.5 # m: Nora this near while he waits, and he's at her side again
var pack_leader: Node3D = null # whom a pack dog follows (Nora, or the dog she plays); null: he stays
var pack_slot := Vector3.ZERO # his place behind the leader, in the leader's own frame (kennel.slot())
var coat_id := "" # a pack dog's coat (data/economy.json "dogs" "coats")
var _coat: Variant = null # its colour (null: the golden fur as the model has it)
var lod_hz := 0.0 # 0: every frame; else the loops and the steering run this many times a second
var _lod_acc := 0.0
var _dressed_key := "-" # the scarf scarves.gd last dressed him in


func _ready() -> void:
	_model = Catalog.model(model_path, self)
	if _model:
		var aps := _model.find_children("*", "AnimationPlayer", true, false)
		_anim = aps[0] if not aps.is_empty() else null
	if _anim:
		for n in LOOPS:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_anim.play("Idle")
	var body := StaticBody3D.new() # so a click on him can be told apart (and the autotest can find him)
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.4, 0.6, 1.0)
	cs.shape = bs
	cs.position.y = 0.32
	body.add_child(cs)
	body.set_meta("target", self)
	add_child(body)


func display_name() -> String:
	return pack_name if pack_name != "" else "Dog"


## Puts a knitted scarf on him (`tier` a row of data/scarves.json "tiers"; `max_rate` caps his
## loops' playback), or with an empty `tier` gives him his red one back.
func wear_scarf(tier: Dictionary, max_rate := 1.5) -> void:
	scarf_q = int(tier.get("rarity", 0))
	_trot_mult = minf(float(tier.get("trot", 1.0)), maxf(1.0, max_rate * float(STRIDE["Trot"]) / walk_speed))
	_trot_mult = minf(_trot_mult, (RUN_ABOVE - 0.1) / walk_speed) # a boosted trot stays a trot
	_run_mult = minf(float(tier.get("run", 1.0)), maxf(1.0, max_rate * float(STRIDE["Run"]) / run_speed))
	_bark_mult = maxf(1.0, float(tier.get("bark", 1.0)))
	_warmth = float(tier.get("warmth", 0.0))
	_scarf_tint = Color.html(str(tier["color"])) if tier.has("color") else null
	_apply_look()


## A pack dog's coat: the golden fur tinted to `c` (null for the model's own).
func set_coat(c: Variant) -> void:
	_coat = c
	_apply_look()


## The coat colour his material draws now, as hex ("" when the fur is the model's own).
func coat_key() -> String:
	if _model == null or _coat == null:
		return ""
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var sm := (m as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		if sm != null and float(sm.get_shader_parameter("coat_on")) > 0.5:
			var v: Vector3 = sm.get_shader_parameter("coat")
			return Color(v.x, v.y, v.z).to_html(false)
	return ""


## The model's own material when he wears his red scarf in his own coat; else the scarf shader with
## the knitted scarf's colour, the coat's, or both.
func _apply_look() -> void:
	if _model == null:
		return
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if base == null:
				continue
			if _scarf_tint == null and _coat == null:
				mi.set_surface_override_material(i, null)
				continue
			var sm: ShaderMaterial = _scarf_mats.get(base.get_instance_id())
			if sm == null:
				sm = ShaderMaterial.new()
				sm.shader = SCARF_SHADER
				sm.set_shader_parameter("albedo_tex", base.albedo_texture)
				sm.set_shader_parameter("normal_tex", base.normal_texture)
				sm.set_shader_parameter("roughness_v", base.roughness)
				sm.set_shader_parameter("normal_depth", base.normal_scale)
				_scarf_mats[base.get_instance_id()] = sm
			if _scarf_tint != null:
				var c: Color = _scarf_tint
				sm.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
			sm.set_shader_parameter("scarf_on", 1.0 if _scarf_tint != null else 0.0)
			if _coat != null:
				var k: Color = _coat
				sm.set_shader_parameter("coat", Vector3(k.r, k.g, k.b))
			sm.set_shader_parameter("coat_on", 1.0 if _coat != null else 0.0)
			mi.set_surface_override_material(i, sm)


## How much more each bark frightens a wild animal (1 with his red scarf).
func bark_power() -> float:
	return _bark_mult


## The warmth of the scarf he wears, for cold lands (none yet): 0 with his red one.
func warmth() -> float:
	return _warmth


## His trot and gallop with the scarf he wears.
func trot_speed() -> float:
	return walk_speed * _trot_mult


func gallop_speed() -> float:
	return run_speed * _run_mult


## A click on him: "Play as the dog" on her own dog (Alex, 2026-11-27: the switch has to be easy to
## find; Tab still does it), then the scarf rows (scarves.gd) once she has knitted him one.
func ke_actions() -> Array:
	var rows: Array = []
	if main and main.dog == self and not controlled and main.has_method("dog_playable") and main.dog_playable():
		rows.append({"id": "play_dog", "label": "Play as the dog  (%s)" % Keys.key_name(Keys.bound("dog")), "enabled": true})
	if main and main.scarves:
		rows.append_array(main.scarves.dog_rows(self))
	return rows


func ke_action(id: String) -> void:
	if id == "play_dog":
		if main:
			main.toggle_dog(true)
		return
	if main and main.scarves:
		main.scarves.perform(id, self)


## Far off or past the first few of the pack (kennel.gd): `hz` times a second, 0 for every frame.
func set_lod(hz: float) -> void:
	if is_equal_approx(hz, lod_hz):
		return
	lod_hz = hz
	_lod_acc = 0.0
	if _anim:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if hz > 0.0 else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func scare_radius() -> float:
	return SCARE_RADIUS


## Whether the model loaded with every loop (for the autotest).
func ok() -> bool:
	if _anim == null:
		return false
	for n in LOOPS:
		if not _anim.has_animation(n):
			return false
	return true


func current_loop() -> String:
	return _anim.current_animation if _anim else ""


func loop_rate() -> float:
	return _anim.speed_scale if _anim else 0.0


## Where floating text and the camera aim: over his back.
func head_point() -> Vector3:
	return global_position + Vector3(0, 0.75, 0)


## Sends him along a path (world points), as a click does.
func walk(p: Array) -> void:
	path = p


## He barks, if he has his breath back (BARK_EVERY seconds between barks): a "Woof!" over his
## head. main.gd plays the sound and tells the wild animals. True if he did.
func bark() -> bool:
	if _bark_t > 0.0 or not visible:
		return false
	_bark_t = BARK_EVERY
	barks += 1
	if _woof == null:
		_woof = Label3D.new()
		_woof.name = "Woof"
		_woof.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		WorldLabel.tame(_woof, 1.5)
		_woof.pixel_size = 0.007
		_woof.font_size = 44
		_woof.outline_size = 12
		_woof.outline_modulate = Color(0.25, 0.14, 0.08, 0.95)
		_woof.modulate = Color(1.0, 0.95, 0.8)
		_woof.text = "Woof!"
		add_child(_woof)
	_woof.visible = true
	_woof.position = Vector3(0.0, 1.15, 0.0)
	return true


var _floor_y := 0.0 # the floor of Marcus's house under him last frame (split_house.gd)


## Every frame: the step, then up or down to the floor under him (split_house.gd: the floors of
## Marcus's house aren't at ground level; everywhere else this is 0).
func _process(delta: float) -> void:
	if lod_hz > 0.0: # drawn cheaply: he still moves every frame, but thinks and animates less often
		_lod_acc += delta
		var think := _lod_acc >= 1.0 / lod_hz
		_move(delta, think)
		if think:
			if _anim:
				_anim.advance(_lod_acc)
			_lod_acc = 0.0
	else:
		_step(delta)
	_floor_y = SplitHouse.follow(self, _floor_y)


func _step(delta: float) -> void:
	_move(delta, true)


## The bark's breath, his path and his loop. `think` false (a cheap frame, set_lod) only moves him on.
func _move(delta: float, think: bool) -> void:
	if _bark_t > 0.0:
		_bark_t -= delta
	if _woof and _woof.visible: # the "Woof!" rises and fades in the time between barks
		var k := clampf(_bark_t / BARK_EVERY, 0.0, 1.0)
		_woof.position.y = 1.15 + 0.5 * (1.0 - k)
		_woof.modulate.a = k
		_woof.visible = k > 0.02
	if pack_index >= 0:
		if think:
			_follow_leader(maxf(delta, _lod_acc))
	elif not controlled:
		if home_state != "":
			_home_step(delta)
		else:
			_follow_nora(delta)
	var walking := not path.is_empty()
	if walking:
		var next: Vector3 = path[0]
		var to := next - position
		to.y = 0.0
		var d := to.length()
		var top := _top_speed()
		var off := absf(angle_difference(rotation.y, atan2(to.x, to.z))) if d > 0.01 else 0.0
		var want := top * clampf(1.15 - off / 1.6, 0.3, 1.0)
		want = minf(want, maxf(0.4, sqrt(2.0 * BRAKE * _path_left())))
		speed = move_toward(speed, want, (ACCEL if want > speed else BRAKE) * delta)
		var step := speed * delta
		if d <= step:
			position = Vector3(next.x, 0.0, next.z)
			path.remove_at(0)
			if path.is_empty():
				speed = 0.0
		else:
			position += to / d * step
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-delta * TURN))
	else:
		speed = move_toward(speed, 0.0, BRAKE * delta)
		if think:
			_idle_look(delta)
	if think:
		_play_gait()


func _top_speed() -> float:
	if controlled:
		return gallop_speed() if running else trot_speed()
	if home_state == "going":
		return minf(gallop_speed(), HOME_PACE)
	if pack_index >= 0: # keeping his place in the pack: a gallop to catch up, then the leader's pace
		if pack_leader == null:
			return trot_speed()
		var gap := Vector2(_slot_point().x - position.x, _slot_point().z - position.z).length()
		var lead_v := float(pack_leader.get("speed")) if pack_leader.get("speed") != null else 0.0
		if gap > 6.0:
			return maxf(gallop_speed(), lead_v + 0.6)
		if gap > 2.0:
			return maxf(trot_speed(), lead_v + 0.3)
		return maxf(0.6, lead_v)
	# keeping up with Nora: a walk beside her, a trot when she's drawn ahead, a gallop to catch up
	var d := _to_nora().length()
	if d > 7.0:
		return gallop_speed()
	if d > 3.0:
		return trot_speed()
	return maxf(0.6, main.player.speed if main else 0.6)


func _to_nora() -> Vector3:
	if main == null or main.player == null:
		return Vector3.ZERO
	var v: Vector3 = main.player.position - position
	v.y = 0.0
	return v


## On his way home by himself, then waiting there. He leads only what already follows him: he
## never barks and is never in homestead.herders, so only the player herds.
func _home_step(delta: float) -> void:
	if main == null or main.player == null:
		home_state = ""
		return
	if home_state == "waiting":
		path = []
		if _to_nora().length() < HOME_RELEASE:
			home_state = ""
		return
	var left := Vector2(home_spot.x - position.x, home_spot.z - position.z).length()
	if left < 1.2 or (path.is_empty() and left < 3.0):
		path = []
		home_state = "waiting"
		if main.has_method("dog_got_home"):
			main.dog_got_home()
		return
	_repath -= delta
	if path.is_empty() and _repath <= 0.0: # knocked off his way (the grid changed under him): find it again
		_repath = 0.8
		path = main._find_path(position, home_spot) if main.has_method("_find_path") else [home_spot]
		if path.is_empty():
			home_state = "waiting" # no way on from here: he waits where he is
			if main.has_method("dog_got_home"):
				main.dog_got_home()


## Off the lead he stays near her: when she's more than a few steps off he heads for a spot at her
## side, and picks it again every so often as she moves.
func _follow_nora(delta: float) -> void:
	if main == null or main.player == null:
		return
	_repath -= delta
	var d := _to_nora().length()
	if d > 25.0: # left far behind (she went through a door, a scene moved her): he catches up out of sight
		position = main.player.position - main.player.global_transform.basis.z * 1.5 + main.player.global_transform.basis.x * 0.8
		position.y = 0.0 # her height isn't his: follow() stands him on the ground where he is (a hillside, a floor)
		path = []
		return
	var crowd := _crowding()
	if crowd != null: # in a scene, someone has walked up to her where he sits: he goes round to her far side
		var away: Vector3 = main.player.position - crowd.global_position
		away.y = 0.0
		if away.length() < 0.05:
			away = main.player.global_transform.basis.z
		var clear: Vector3 = main.player.position + away.normalized() * HEEL
		if path.is_empty() or (path[-1] as Vector3).distance_to(clear) > 0.5:
			path = main._find_path(position, clear) if main.has_method("_find_path") else [clear]
		_giving_way = true
		return
	if _giving_way and not path.is_empty(): # he goes all the way round, not just out of the way
		return
	_giving_way = false
	if d < HEEL + 0.6 and main.player.path.is_empty():
		if not path.is_empty() and d < HEEL:
			path = []
		return
	if _repath > 0.0 and not path.is_empty():
		return
	_repath = 0.6
	var nora: Vector3 = main.player.position
	var side: Vector3 = main.player.global_transform.basis.x * 0.9 - main.player.global_transform.basis.z * 0.5
	var spot := nora + side
	path = main._find_path(position, spot) if main.has_method("_find_path") else [spot]


## A pack dog's place now: his slot behind the leader, turned with him.
func _slot_point() -> Vector3:
	if pack_leader == null:
		return position
	var b: Basis = pack_leader.global_transform.basis
	var p: Vector3 = pack_leader.global_position + b.x.normalized() * pack_slot.x + b.z.normalized() * pack_slot.z
	p.y = 0.0
	return p


## Whether the walking grid is open all along the straight line from here to `to`.
func _line_clear(to: Vector3) -> bool:
	if main == null or not main.has_method("_walkable"):
		return true
	var d := Vector2(to.x - position.x, to.z - position.z).length()
	var n := maxi(1, int(ceil(d / 0.5)))
	for i in range(1, n + 1):
		if not main._walkable(main._cell(position.lerp(to, float(i) / n))):
			return false
	return true


## A pack dog keeps his place behind the leader: straight there when the way is open, by the
## walking grid's path when something's in it, asked for only every so often (staggered, so the
## pack doesn't all ask on the same frame). He goes after nothing else: only the player herds.
func _follow_leader(delta: float) -> void:
	if main == null or pack_leader == null:
		path = []
		return
	var target := _slot_point()
	var lead: Vector3 = pack_leader.global_position
	var far := Vector2(lead.x - position.x, lead.z - position.z).length()
	if far > 25.0: # left far behind (a door, a scene, a jump): he catches up out of sight
		if main._walkable(main._cell(target)):
			position = Vector3(target.x, 0.0, target.z)
		else:
			position = Vector3(lead.x, 0.0, lead.z) - pack_leader.global_transform.basis.z.normalized() * 1.5
		path = []
		return
	_repath -= delta
	var gap := Vector2(target.x - position.x, target.z - position.z).length()
	var lead_still := float(pack_leader.get("speed")) < 0.05 if pack_leader.get("speed") != null else true
	if gap < 0.7 or (gap < 1.4 and lead_still):
		if lead_still:
			path = []
		return
	if _line_clear(target): # the usual case: straight there, aimed afresh each time he thinks
		path = [target]
		return
	if _repath > 0.0: # round something by the grid, and not too often (a place inside a wall
		return # would otherwise ask every frame once he's as near as he can get)
	_repath = 0.45 + 0.07 * (pack_index % 5)
	path = main._find_path(position, target) if main.has_method("_find_path") else [target]


## While a story scene plays, the person within ROOM of where he is (they came to talk to her), so
## he can make way; null when nobody is, or no scene is on.
func _crowding() -> Node3D:
	if main.story == null or not main.story.is_playing():
		return null
	for v in main.villagers + main.visitors.values(): # the town's cast, and anyone visiting for a scene (Max)
		if is_instance_valid(v) and v.visible and (v as Node3D).global_position.distance_to(position) < ROOM:
			return v
	return null


## Standing: now and then he turns to look at Nora, or somewhere else.
func _idle_look(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0 or main == null or controlled:
		return
	_look_t = randf_range(3.0, 7.0)
	var to := _to_nora() if pack_leader == null else Vector3(pack_leader.global_position.x - position.x, 0.0, pack_leader.global_position.z - position.z)
	if to.length() > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.6)


## Picks the loop for his speed and plays it at the rate that keeps his paws planted.
func _play_gait() -> void:
	if _anim == null:
		return
	var cur := _anim.current_animation
	var want := "Idle"
	if speed > 0.05:
		if cur == "Run":
			want = "Run" if speed > TROT_BELOW else ("Trot" if speed > WALK_BELOW else "Walk")
		elif cur == "Trot":
			want = "Run" if speed > RUN_ABOVE else ("Trot" if speed > WALK_BELOW else "Walk")
		else:
			want = "Run" if speed > RUN_ABOVE else ("Trot" if speed > TROT_ABOVE else "Walk")
	if cur != want:
		_anim.play(want, BLEND)
	_anim.speed_scale = maxf(speed / float(STRIDE[want]), MIN_RATE) if want != "Idle" else 1.0


func _path_left() -> float:
	var total := 0.0
	var from := position
	for p in path:
		total += Vector2(p.x - from.x, p.z - from.z).length()
		from = p
	return total
