extends Node
## Town events (Alex, 2026-11-30: "every five days there's some sort of event where people are
## gathered doing something ... celebrating a birthday for someone in town, or some sort of made up
## holiday with a silly theme, create a banner that says celebration! and confetti and a disco ball
## and things like that to make it feel like a party a lot of bonfires and stuff"). Every name, line
## and number is in data/town_events.json, all drafts.
##
## When: every "every"th day (10, 20, 30...; Alex, 2026-12-03: "more like once every 10 days"), once Act 1's guided part is done. Which event comes from
## the day's number alone (event_for()), like the weather, so a save and a load agree and nothing
## about the schedule is saved. Birthdays take the cast in turn; the holidays between them are silly.
##
## The day: from "decor_from" the town square is dressed (four poles round a dance floor with
## bunting, string lights and balloons, the "Celebration!" banner with the event's name under it,
## a mirror ball over the middle, a table with a cake, the bonfires laid but unlit). From "from" to
## "to" it is a party: the fires are lit, confetti falls, the mirror ball's lights turn, and the
## town's cast and the townsfolk walk over and stay, talking in random pairs under the ball (a
## new shuffle each event day) or standing round a fire. After "to" the fires are out and everyone goes back; the square stays dressed till morning.
##
## Where: the clearest open ground in Town.TOWN, the nearer the fountain the better (_site()), so it
## follows whatever the world editor has done to the square. Fires, hay bales and the table block
## the walking grid while they stand (cells are marked, and put back after).
##
## Guests. The cast (main.villagers) are borrowed the way suburb.gd borrows them for the night:
## their home, roam, route, rest_yaw and talk_spot are kept and put back when the party ends, a
## story scene starts or the clock jumps. holds(id) tells the other routines (bed in Bretton Oaks,
## the café's regulars, the barista's and the market stall's customers) to leave a guest alone.
## The townsfolk get the state "party", which townsfolk.gd's own day leaves alone, like "stall".
## No dancing (Alex, 2026-12-03): the pairs under the ball face each other and take turns playing Talk,
## with a little sway of their own, the listener standing in Idle.
##
## For Nora: being there makes her happy (once a party, then a little an hour), the fires warm her
## (bonfire.extra), guests say something about the day when talked to (talk_line()), and a gift to
## the birthday person counts double that day (gift_mult()). The party's fires aren't hers: they are
## never in bonfire.fires or the save, and don't keep her up past midnight.
##
## `on` is off in the autotest but for --only=party (scripts/party_check.gd).

const Data = preload("res://scripts/data.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Town = preload("res://scripts/town.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Bonfire = preload("res://scripts/bonfire.gd")
const DISCO := preload("res://shaders/disco_ball.gdshader")

const POLE_H := 4.6
const TABLE := "res://assets/props/dining_table.glb"
const BALE := "res://assets/props/hay_bale.glb"
const FONTS := ["Marker Felt", "Chalkboard SE", "Comic Sans MS", "Arial Rounded MT Bold", "Verdana", "DejaVu Sans"]
const CREAM := Color(0.96, 0.93, 0.84)
const WOOD := Color(0.42, 0.29, 0.18)
const MIN_CLEAR := 2.6 # metres of open ground the dance floor needs round its middle

static var on := true

var main # main.gd
var data := {}
var event := {} # today's event while the square is dressed
var root: Node3D # everything built for it
var centre := Vector3.ZERO
var half := 4.0 # half the side of the square of poles
var party := false # the party's hours: fires lit, guests gathered
var fires: Array = [] # the party's bonfires (Bonfire.Fire nodes, never in bonfire.fires)
var spots: Array = [] # where guests stand: {"pos", "face", "dance", "host", "taken", "station", "slot"}
var _rng := RandomNumberGenerator.new() # seeded by the day: the same event day shuffles the same way
var _turns := {} # station -> {"who": slot talking, "next": when they swap}
var guests := {} # id -> {"v", "tf", "spot", "state": "walking" | "there", "saved", "phase"}
var banner_text := ""
var title_text := ""
var _key := "" # the day and event the square is dressed for
var _blocks: Array = [] # Rect2s we block on the walking grid
var _marked: Array = [] # the cells we made solid
var _stamp := -1 # main.grid_stamp when we marked them
var _last_now := -1.0
var _tick := 0.0
var _t := 0.0
var _place := false # the clock jumped into a party: guests are simply there
var _spin: Node3D
var _ball_mat: ShaderMaterial
var _dots: Decal
var _wash: OmniLight3D
var _confetti: CPUParticles3D
var _confetti_mat: StandardMaterial3D
var _at_h := -1.0 # the hour Nora's stay was last counted to
var _scene_kept := false # the story scene playing now started with her at the party: it stays up
var _originals := {} # id -> the cast as they were before today's party (kept once, never from a party spot)
var _lost := {} # ids another routine took from us mid-party: put back when it ends, if they're free


func _ready() -> void:
	name = "TownEvents"
	data = Data.load_json("town_events")
	if main and main.story:
		main.story.scene_started.connect(_on_scene_started)


## A story scene is starting. If Nora is at the party it is most likely one she started by talking
## to a guest (the gold star): the party stays as it is round them, and only the pairs's talking stops so
## the scene can walk people about. If she is somewhere else, everyone goes back to their own spot
## at once, as they'd be on any other day, and the square is out of sight till it ends.
func _on_scene_started(_id: String) -> void:
	_scene_kept = keeps_scene()
	if not _scene_kept:
		release_all(true)
		return
	for id in guests:
		var rec: Dictionary = guests[id]
		var v = rec["v"]
		if not is_instance_valid(v):
			continue
		if v._model:
			v._model.position.y = 0.0
		if bool(rec.get("ours", false)) and v.anim_override == "Talk":
			v.anim_override = ""
		rec["ours"] = false
		rec["state"] = "walking" # they take their place again when it's over (_step_guest)


## True if a story scene starting now would leave the party as it is: it's on, and she's at it.
func keeps_scene() -> bool:
	if not party or root == null or main == null or main.player == null:
		return false
	var p: Vector3 = main.player.position
	return Vector2(p.x - centre.x, p.z - centre.z).length() < float(cfg("reach", 15.0))


func cfg(key: String, fallback: Variant) -> Variant:
	return data.get(key, fallback)


static func now_h() -> float:
	return float(Game.day - 1) * 24.0 + Game.hour


# --- the calendar ---------------------------------------------------------------------------------

## The event on `day`, or {}: its "id" ("birthday" or a holiday's), "title", "about", "colours",
## "lines", and for a birthday "who" (a villager id) and "name". From the day's number alone.
func event_for(day: int) -> Dictionary:
	var every := maxi(1, int(cfg("every", 10)))
	var order: Array = cfg("order", ["birthday"])
	if day < every or day % every != 0 or order.is_empty():
		return {}
	var n := int(floor(float(day) / float(every))) - 1
	var kind := str(order[n % order.size()])
	var ev := {}
	if kind == "birthday":
		var list: Array = cfg("birthdays", [])
		if list.is_empty():
			return {}
		var b := int(floor(float(n) / float(order.size()))) * order.count("birthday")
		for i in n % order.size():
			if str(order[i]) == "birthday":
				b += 1
		var who := str(list[b % list.size()])
		ev = (cfg("birthday", {}) as Dictionary).duplicate(true)
		ev["who"] = who
		ev["name"] = _name_of(who)
	else:
		var h: Variant = (cfg("holidays", {}) as Dictionary).get(kind, {})
		if not (h is Dictionary) or (h as Dictionary).is_empty():
			return {}
		ev = (h as Dictionary).duplicate(true)
	ev["id"] = kind
	ev["day"] = day
	var vars := {"name": str(ev.get("name", ""))}
	ev["title"] = str(ev.get("title", "")).format(vars)
	ev["about"] = str(ev.get("about", "")).format(vars)
	return ev


func _name_of(who: String) -> String:
	var v = main._villager(who) if main else null
	return str(v.title) if v != null else who.capitalize()


## Today's event, or {}: none during Act 1's guided part (its days belong to the story).
func today() -> Dictionary:
	if not on or Game.flag("act1_done") != true:
		return {}
	return event_for(Game.day)


## The next day with an event, from `day` on.
func next_day(day: int) -> int:
	var every := maxi(1, int(cfg("every", 10)))
	return maxi(every, int(ceil(float(day) / float(every))) * every)


func party_hours() -> Vector2:
	return Vector2(float(cfg("from", 17.0)), float(cfg("to", 23.0)))


## True if `id` (a villager or one of the townsfolk) is at the party or on the way: other routines
## leave them where they are.
func holds(id: String) -> bool:
	return guests.has(id) or (main != null and main.get("first_snow") != null and main.first_snow.holds(id)) # or in the café out of the snow (first_snow.gd)


## What a gift to `vid` counts for today: more on their birthday.
func gift_mult(vid: String) -> int:
	var ev := today()
	if str(ev.get("id", "")) == "birthday" and str(ev.get("who", "")) == vid:
		return maxi(1, int(cfg("gift_mult", 2)))
	return 1


## What a guest standing at the party says when talked to, or "" (their usual line).
func talk_line(v) -> String:
	var id := str(v.vid)
	if not party or event.is_empty() or not guests.has(id) or str(guests[id]["state"]) != "there":
		return ""
	var lines: Array = event.get("host_lines", []) if id == str(event.get("who", "")) else event.get("lines", [])
	if lines.is_empty():
		return ""
	var rec: Dictionary = guests[id]
	rec["talks"] = int(rec.get("talks", 0)) + 1
	return str(lines[(absi(hash(id)) + int(rec["talks"])) % lines.size()]).format({"name": str(event.get("name", ""))})


## For the Objectives list: {"text", "target"} while the square is dressed and the party isn't over.
func objective() -> Dictionary:
	if root == null or event.is_empty() or Game.hour >= party_hours().y:
		return {}
	var text := "%s: join the party in the town square" % title_text if party else "%s: the party in the town square starts at %s" % [title_text, _clock(party_hours().x)]
	return {"text": text, "target": centre}


func _clock(hour: float) -> String:
	var h := int(hour)
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, int((hour - h) * 60.0), "AM" if h < 12 else "PM"]


# --- every frame, and twice a second --------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_animate(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	update()


func update() -> void:
	if not on or main == null or main.title_on:
		if root != null and main != null and main.title_on:
			_show(false)
		return
	var now := now_h()
	var jumped := _last_now < 0.0 or absf(now - _last_now) > 1.0
	_last_now = now
	var ev := today()
	var hrs := party_hours()
	var want_decor := not ev.is_empty() and Game.hour >= float(cfg("decor_from", 6.0))
	var want_party := want_decor and Game.hour >= hrs.x and Game.hour < hrs.y
	var key := "%d:%s" % [Game.day, str(ev.get("id", ""))]
	if root != null and (jumped or not want_decor or key != _key):
		clear() # a new day, a load, a night's sleep: everyone home at once and the square as it was
	if want_decor and root == null:
		_build(ev, key)
	if root == null:
		return
	if not main.story.is_playing():
		_scene_kept = false
	_show(not ((main.story.is_playing() and not _scene_kept) or (main.god != null and main.god.active)))
	if main.grid_stamp != _stamp:
		_mark_all() # the grid was built again: our fires and table go back on it
	if want_party and not party:
		_start(jumped and Game.hour > hrs.x + 0.4)
	elif not want_party and party:
		_end(false)
	if party:
		_tend_guests()
		_nora(now)
	_glow()
	_announce(hrs)


func _announce(hrs: Vector2) -> void:
	if main.story.is_playing() or main.sleeping or main.hud == null or Game.hour >= hrs.y:
		return
	if party:
		if int(Game.flag("party_started", 0)) != Game.day:
			Game.set_flag("party_started", Game.day)
			Game.set_flag("party_told", Game.day)
			main.hud.show_toast("%s: the party's started in the town square!" % title_text)
	elif int(Game.flag("party_told", 0)) != Game.day:
		Game.set_flag("party_told", Game.day)
		main.hud.show_toast("%s The square's dressed for it, and the party starts at %s." % [str(event.get("about", title_text)), _clock(hrs.x)])


## Being there: happier once for coming, then a little for every hour she stays.
func _nora(now: float) -> void:
	var p: Vector3 = main.player.position
	var near := Vector2(p.x - centre.x, p.z - centre.z).length() < float(cfg("reach", 15.0))
	if not near:
		_at_h = -1.0
		return
	if int(Game.flag("party_joined", 0)) != Game.day:
		Game.set_flag("party_joined", Game.day)
		Game.add_need("happiness", float(cfg("happiness", 12)))
		if main.hud:
			main.hud.show_toast("You joined the party.  (+%d happiness)" % int(cfg("happiness", 12)))
	if _at_h >= 0.0 and now > _at_h:
		Game.add_need("happiness", float(cfg("happiness_per_hour", 5)) * minf(now - _at_h, 0.5))
	_at_h = now


func _show(yes: bool) -> void:
	if root == null or root.visible == yes:
		return
	root.visible = yes
	for f in fires:
		for c in f.get_children():
			if c is AudioStreamPlayer3D:
				(c as AudioStreamPlayer3D).stream_paused = not (yes and party)


## The lights that only matter after dark: the ball's flashes, the dots on the ground, the wash.
func _glow() -> void:
	var night: float = 1.0 - clampf(Game.daylight(), 0.0, 1.0)
	var live := 1.0 if party else 0.0
	if _ball_mat:
		_ball_mat.set_shader_parameter("sparkle", 0.35 + 1.4 * night * live)
	if _dots:
		_dots.visible = party
		_dots.emission_energy = 0.1 + 0.8 * night # spots of light: hardly there in daylight
		_dots.albedo_mix = 0.1 * night
	if _wash:
		_wash.visible = party
		_wash.light_energy = 0.08 + 0.5 * night
	if _confetti:
		_confetti.emitting = party
		if _confetti_mat:
			_confetti_mat.albedo_color = Color.WHITE.darkened(0.45 * night)


func _animate(delta: float) -> void:
	if root == null or not root.visible:
		return
	if _spin:
		_spin.rotation.y += delta * (0.9 if party else 0.12)
	if _dots:
		_dots.rotation.y -= delta * 0.5
	if _wash:
		_wash.light_color = Color.from_hsv(fmod(_t * 0.07, 1.0), 0.75, 1.0)
	if not party:
		return
	_talk_pairs(delta)


## The pairs under the ball (Alex, 2026-12-03: "just have them talking to one another under the disco
## ball in random pairs"): each faces its partner, one plays Talk while the other stands listening, and
## they swap every few seconds (`talk_turn` in the data), each with a sway of its own. A guest whose
## partner hasn't come stands facing where they'd be, then turns to the middle.
func _talk_pairs(delta: float) -> void:
	var by_station := {}
	for id in guests:
		var rec: Dictionary = guests[id]
		var v = rec["v"]
		if str(rec["state"]) != "there" or not bool(rec["spot"].get("dance", false)) or not is_instance_valid(v) or v.hold_time > 0.0:
			continue
		var k: int = int(rec["spot"].get("station", -1))
		if not by_station.has(k):
			by_station[k] = []
		(by_station[k] as Array).append(id)
	var span: Vector2 = Vector2(float(cfg("talk_turn_min", 2.2)), float(cfg("talk_turn_max", 5.5)))
	for k in by_station:
		var ids: Array = by_station[k]
		var st: Dictionary = _turns.get(k, {})
		if st.is_empty() or _t >= float(st["next"]):
			st = {"who": _rng.randi() % 2, "next": _t + _rng.randf_range(span.x, span.y)}
			_turns[k] = st
		for id in ids:
			var rec: Dictionary = guests[id]
			var v = rec["v"]
			var mate = null
			for o in ids:
				if o != id:
					mate = guests[o]["v"]
			var slot: int = int(rec["spot"].get("slot", 0))
			var talking: bool = mate == null or int(st["who"]) == slot
			v.anim_override = "Talk" if talking else ""
			rec["ours"] = true
			if mate != null and not (rec.has("icon") and is_instance_valid(rec["icon"])): # a small speech bubble over a pair talking
				rec["icon"] = preload("res://scripts/gossip.gd").add_icon(v)
			var ph := float(rec["phase"])
			var at: Vector3 = mate.position if mate != null else centre
			var yaw := atan2(at.x - v.position.x, at.z - v.position.z) + (0.16 if talking else 0.08) * sin(_t * 1.3 + ph)
			v.rotation.y = lerp_angle(v.rotation.y, yaw, 1.0 - exp(-delta * 5.0))


# --- where --------------------------------------------------------------------------------------

func _fountain() -> Vector3:
	for b in Town.built:
		if str(b[1]) == "fountain" and is_instance_valid(b[0]) and (b[0] as Node3D).visible:
			return (b[0] as Node3D).global_position
	return Vector3(Town.FOUNTAIN)


## How far each of the town's cells is from the nearest thing in the way (a wall, a bench, a room
## you can walk into, the town's edge), in cells, counted over all eight neighbours.
func _clearance() -> Dictionary:
	var r: Rect2 = Town.TOWN
	var c0: Vector2i = main._cell(Vector3(r.position.x, 0, r.position.y))
	var c1: Vector2i = main._cell(Vector3(r.end.x, 0, r.end.y))
	var dist := {}
	var queue: Array = []
	for x in range(c0.x, c1.x + 1):
		for y in range(c0.y, c1.y + 1):
			var c := Vector2i(x, y)
			if x == c0.x or x == c1.x or y == c0.y or y == c1.y or not main._walkable(c) or Interiors.inside_of(main._cell_center(c)) != "":
				dist[c] = 0
				queue.append(c)
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		var d: int = int(dist[c]) + 1
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var n := Vector2i(c.x + dx, c.y + dy)
				if n.x < c0.x or n.x > c1.x or n.y < c0.y or n.y > c1.y or dist.has(n):
					continue
				dist[n] = d
				queue.append(n)
	return dist


func _clear_at(dist: Dictionary, p: Vector3) -> float:
	return float(int(dist.get(main._cell(p), 0))) * main.CELL


## The middle of the dance floor: the clearest ground in town, the nearer the fountain the better.
## Returns false if there's no room anywhere.
func _site(dist: Dictionary) -> bool:
	var f := _fountain()
	var best := -INF
	var at := Vector3.ZERO
	var room := 0.0
	for c in dist:
		var clear: float = float(int(dist[c])) * main.CELL
		if clear < MIN_CLEAR:
			continue
		var p: Vector3 = main._cell_center(c)
		var score: float = minf(clear, 5.0) - 0.05 * Vector2(p.x - f.x, p.z - f.z).length()
		if score > best:
			best = score
			at = p
			room = clear
	if best == -INF:
		return false
	centre = at
	half = clampf(room - 0.5, MIN_CLEAR, 4.5)
	return true


# --- the square, dressed ---------------------------------------------------------------------------

func _build(ev: Dictionary, key: String) -> void:
	var dist := _clearance()
	if not _site(dist):
		push_warning("town events: no open ground in town for the party")
		_key = key
		root = Node3D.new() # nothing to show, but the day is dealt with
		root.name = "Party"
		main.add_child(root)
		event = ev
		return
	event = ev
	_key = key
	banner_text = str(cfg("banner", "Celebration!"))
	title_text = str(ev.get("title", ""))
	root = Node3D.new()
	root.name = "Party"
	main.add_child(root)
	var cols: Array = []
	for c in ev.get("colours", ["#e2483d", "#f2b632", "#3d8fd1", "#58b368"]):
		cols.append(Color.html(str(c)))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var corners: Array = []
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: # NW, NE, SE, SW (north is -z)
		corners.append(centre + Vector3(s.x * half, 0, s.y * half))
	for i in 4:
		_pole(corners[i], cols, rng)
	var top := Vector3(0, POLE_H, 0)
	# bunting on three sides, string lights on the diagonals, ropes to the banner on the north side
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [[1, 2], [2, 3], [3, 0]]:
		_string(st, corners[side[0]] + top, corners[side[1]] + top, 0.55, Color(0.2, 0.17, 0.14))
		_flags(st, corners[side[0]] + top, corners[side[1]] + top, 0.55, cols)
	var bulbs: Array = []
	for d in [[0, 2], [1, 3]]:
		_string(st, corners[d[0]] + top, corners[d[1]] + top, 0.55, Color(0.12, 0.11, 0.1))
		var n := int(((corners[d[0]] as Vector3).distance_to(corners[d[1]])) / 0.6)
		for k in range(1, n):
			var t := float(k) / float(n)
			if absf(t - 0.5) > 0.04: # the mirror ball hangs at the middle
				bulbs.append(_hang(corners[d[0]] + top, corners[d[1]] + top, 0.55, t) - Vector3(0, 0.06, 0))
	var bw := minf(half * 2.0 - 1.0, 6.6)
	var by := POLE_H - 0.35 # the banner's top edge
	var bz := centre.z - half
	_string(st, corners[0] + top, Vector3(centre.x - bw * 0.5, by, bz), 0.04, Color(0.2, 0.17, 0.14))
	_string(st, corners[1] + top, Vector3(centre.x + bw * 0.5, by, bz), 0.04, Color(0.2, 0.17, 0.14))
	for sx in [-1.0, 1.0]: # cords down to the smaller strip
		_string(st, Vector3(centre.x + sx * bw * 0.3, by - 1.0, bz), Vector3(centre.x + sx * bw * 0.3, by - 1.15, bz), 0.0, Color(0.2, 0.17, 0.14))
	st.generate_normals()
	var lines := MeshInstance3D.new()
	lines.name = "Bunting"
	lines.mesh = st.commit()
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.roughness = 0.9
	lines.material_override = lm
	root.add_child(lines)
	_bulbs(bulbs)
	# the banner, and the event's own name on a strip under it
	var main_col: Color = cols[0]
	_cloth("Banner", Vector3(centre.x, by, bz), bw, 1.0, CREAM, main_col, banner_text, main_col.darkened(0.25))
	_cloth("Title", Vector3(centre.x, by - 1.15, bz), bw * 0.72, 0.52, main_col.darkened(0.12), (cols[1] as Color), title_text, CREAM)
	_mirror_ball(_hang(corners[0] + top, corners[2] + top, 0.55, 0.5))
	_confetti_fall(cols)
	# the table and its cake, the fires and their bales
	_blocks.clear()
	var table_at: Variant = null # the nearest open ground just outside the square of poles
	var table_far := INF
	for c in dist:
		if float(int(dist[c])) * main.CELL < 1.25:
			continue
		var p: Vector3 = main._cell_center(c)
		var out: float = maxf(absf(p.x - centre.x), absf(p.z - centre.z))
		if out < half + 1.5 or out > half + 4.0:
			continue
		var far: float = p.distance_to(centre) + (1.5 if p.z < centre.z else 0.0) # not behind the banner if it can be helped
		if far < table_far:
			table_far = far
			table_at = p
	if table_at != null:
		_table(table_at, cols, str(ev.get("id", "")) == "birthday")
	var fire_at := _fire_spots(dist, table_at)
	for p in fire_at:
		_fire(p, rng)
		_bales(p, dist)
	_spots(fire_at, table_at)
	_mark_all()
	_glow()


func _pole(at: Vector3, cols: Array, rng: RandomNumberGenerator) -> void:
	Catalog.cyl(root, 0.05, 0.065, POLE_H, at + Vector3(0, POLE_H * 0.5, 0), WOOD, Vector3.ZERO, 10)
	# it stands in a half barrel of stones
	Catalog.cyl(root, 0.3, 0.26, 0.42, at + Vector3(0, 0.21, 0), WOOD.darkened(0.15), Vector3.ZERO, 14)
	Catalog.cyl(root, 0.27, 0.27, 0.03, at + Vector3(0, 0.425, 0), Color(0.5, 0.48, 0.45), Vector3.ZERO, 14)
	for y in [0.1, 0.32]:
		Catalog.cyl(root, 0.31, 0.31, 0.03, at + Vector3(0, y, 0), Color(0.25, 0.24, 0.24), Vector3.ZERO, 14)
	# three balloons tied to the top
	for i in 3:
		var a := TAU * float(i) / 3.0 + rng.randf() * 0.8
		var off := Vector3(cos(a) * 0.3, 0.55 + 0.22 * float(i), sin(a) * 0.3)
		var c: Color = cols[(i + rng.randi()) % cols.size()]
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.19
		sm.height = 0.46
		sm.radial_segments = 14
		sm.rings = 8
		b.mesh = sm
		var bm := StandardMaterial3D.new()
		bm.albedo_color = c
		bm.roughness = 0.28
		bm.rim_enabled = true
		bm.rim = 0.35
		b.material_override = bm
		b.position = at + Vector3(0, POLE_H, 0) + off
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b)
		# its knot and string
		Catalog.cyl(root, 0.0, 0.03, 0.05, b.position - Vector3(0, 0.25, 0), c.darkened(0.2), Vector3.ZERO, 6)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_string(st, at + Vector3(0, POLE_H, 0), b.position - Vector3(0, 0.27, 0), 0.0, Color(0.9, 0.9, 0.86), 0.006)
		st.generate_normals()
		var smi := MeshInstance3D.new()
		smi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		smi.material_override = m
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(smi)


## A point `t` of the way along a line strung from a to b that sags `sag` in the middle.
func _hang(a: Vector3, b: Vector3, sag: float, t: float) -> Vector3:
	return a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)


## A string from a to b as two crossed ribbons, into `st`.
func _string(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, c: Color, w := 0.012) -> void:
	var steps := 1 if sag <= 0.0 else 12
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	for i in steps:
		var p0 := _hang(a, b, sag, float(i) / float(steps))
		var p1 := _hang(a, b, sag, float(i + 1) / float(steps))
		for off in [side * w, Vector3.UP * w if absf(along.y) < 0.9 else Vector3.FORWARD * w]:
			st.set_color(c)
			for p in [p0 - off, p0 + off, p1 + off, p0 - off, p1 + off, p1 - off]:
				st.add_vertex(p)


## Little triangular flags hanging from that string.
func _flags(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, cols: Array) -> void:
	var n := maxi(3, int(a.distance_to(b) / 0.42))
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var dt := 0.32 / float(n)
		var p0 := _hang(a, b, sag, t - dt)
		var p1 := _hang(a, b, sag, t + dt)
		var tip := (p0 + p1) * 0.5 - Vector3(0, 0.34, 0)
		st.set_color(cols[i % cols.size()])
		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(tip)


## The string lights' bulbs: one small glowing ball each.
func _bulbs(at: Array) -> void:
	if at.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.11
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.86, 0.6)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.36)
	m.emission_energy_multiplier = 2.6
	sm.material = m
	mm.mesh = sm
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(), at[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StringLights"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


## A strip of cloth `w` wide and `h` tall hanging from `at` (the middle of its top edge), with a
## coloured band along the top and bottom and `text` lettered on both sides. It faces north and south.
func _cloth(node_name: String, at: Vector3, w: float, h: float, cloth: Color, band: Color, text: String, ink: Color) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = at
	root.add_child(holder)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.0, band], [0.12, band], [0.12, cloth], [0.88, cloth], [0.88, band], [1.0, band]]
	var segs := 16
	for s in segs:
		var t0 := float(s) / float(segs)
		var t1 := float(s + 1) / float(segs)
		for r in range(0, rows.size(), 2):
			var ya: float = -h * float(rows[r][0])
			var yb: float = -h * float(rows[r + 1][0])
			var quad := []
			for tv in [[t0, ya], [t1, ya], [t1, yb], [t0, yb]]:
				var t: float = tv[0]
				var y: float = tv[1]
				quad.append(Vector3((t - 0.5) * w, y - 0.07 * 4.0 * t * (1.0 - t), 0.025 * sin(t * PI * 3.0) * (-y / h + 0.3)))
			st.set_color(rows[r][1])
			for i in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(quad[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	mi.material_override = m
	holder.add_child(mi)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONTS)
	font.font_weight = 700
	var px := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 160).x
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.name = "Text" if side > 0.0 else "TextBack"
		l.text = text
		l.font = font
		l.font_size = 160
		l.pixel_size = minf(w * 0.86 / maxf(px, 1.0), h * 0.62 / 160.0)
		l.modulate = ink
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		l.position = Vector3(0, -h * 0.5 - 0.05, 0.06 * side)
		l.rotation.y = 0.0 if side > 0.0 else PI
		holder.add_child(l)


func _mirror_ball(wire_at: Vector3) -> void:
	_spin = Node3D.new()
	_spin.name = "MirrorBall"
	_spin.position = wire_at - Vector3(0, 0.62, 0)
	root.add_child(_spin)
	Catalog.cyl(root, 0.012, 0.012, 0.28, wire_at - Vector3(0, 0.14, 0), Color(0.3, 0.3, 0.32), Vector3.ZERO, 6) # its chain
	Catalog.cyl(_spin, 0.05, 0.07, 0.06, Vector3(0, 0.36, 0), Color(0.3, 0.3, 0.32), Vector3.ZERO, 10) # and cap
	var ball := MeshInstance3D.new()
	ball.name = "Ball"
	var sm := SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.72
	sm.radial_segments = 40
	sm.rings = 20
	ball.mesh = sm
	_ball_mat = ShaderMaterial.new()
	_ball_mat.shader = DISCO
	ball.material_override = _ball_mat
	_spin.add_child(ball)
	# its spots of coloured light on the ground and on everyone under it: a decal, so no light to pay for
	_dots = Decal.new()
	_dots.name = "Dots"
	_dots.size = Vector3(half * 2.0 + 7.0, 2.8, half * 2.0 + 7.0) # the ground and whoever stands on it, not the trees' crowns
	_dots.position = Vector3(centre.x, 1.1, centre.z)
	var tex := _dots_texture()
	_dots.texture_albedo = tex
	_dots.texture_emission = tex
	_dots.albedo_mix = 0.3
	_dots.upper_fade = 0.02
	_dots.lower_fade = 0.02
	_dots.normal_fade = 0.6 # on the ground and the tops of things: thrown down a person's side, one spot painted the whole of them
	_dots.visible = false
	root.add_child(_dots)
	# and one soft light that drifts through the colours
	_wash = OmniLight3D.new()
	_wash.name = "Wash"
	_wash.position = _spin.position - Vector3(0, 0.6, 0)
	_wash.omni_range = half + 3.5
	_wash.shadow_enabled = false
	_wash.light_specular = 0.2
	_wash.set_meta("no_shadow", true)
	_wash.visible = false
	root.add_child(_wash)


static var _dots_tex: ImageTexture

## Bright dots of every colour on nothing, for the mirror ball's spots of light.
func _dots_texture() -> ImageTexture:
	if _dots_tex != null:
		return _dots_tex
	var n := 512
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in 95:
		var c := Vector2(rng.randf_range(10, n - 10), rng.randf_range(10, n - 10))
		if c.distance_to(Vector2(n, n) * 0.5) > n * 0.48:
			continue
		var r := rng.randf_range(4.0, 7.5)
		var col := Color.from_hsv(rng.randf(), rng.randf_range(0.35, 0.9), 1.0)
		for x in range(int(c.x - r - 1), int(c.x + r + 2)):
			for y in range(int(c.y - r - 1), int(c.y + r + 2)):
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				var a := smoothstep(0.0, 1.0, clampf((r - Vector2(x, y).distance_to(c)) / (r * 0.7), 0.0, 1.0))
				if a > img.get_pixel(x, y).a:
					img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	img.generate_mipmaps()
	_dots_tex = ImageTexture.create_from_image(img)
	return _dots_tex


func _confetti_fall(cols: Array) -> void:
	_confetti = CPUParticles3D.new()
	_confetti.name = "Confetti"
	_confetti.amount = int(cfg("confetti", 240))
	_confetti.lifetime = 6.0
	_confetti.preprocess = 4.0
	_confetti.emitting = false
	_confetti.position = centre + Vector3(0, POLE_H + 0.9, 0)
	_confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_confetti.emission_box_extents = Vector3(half + 1.5, 0.3, half + 1.5)
	_confetti.direction = Vector3(0, -1, 0)
	_confetti.spread = 35.0
	_confetti.gravity = Vector3(0, -0.6, 0)
	_confetti.initial_velocity_min = 0.3
	_confetti.initial_velocity_max = 0.9
	_confetti.damping_min = 0.2
	_confetti.damping_max = 0.5
	_confetti.angle_min = -180.0
	_confetti.angle_max = 180.0
	_confetti.angular_velocity_min = -260.0
	_confetti.angular_velocity_max = 260.0
	_confetti.scale_amount_min = 0.7
	_confetti.scale_amount_max = 1.4
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	for i in cols.size():
		offs.append(float(i) / float(cols.size()))
		cs.append(cols[i])
	g.offsets = offs
	g.colors = cs
	_confetti.color_initial_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.085, 0.055)
	_confetti_mat = StandardMaterial3D.new()
	_confetti_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_confetti_mat.vertex_color_use_as_albedo = true
	_confetti_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_confetti_mat.billboard_keep_scale = true
	_confetti_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = _confetti_mat
	_confetti.mesh = q
	_confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_confetti)


func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b: AABB = (n.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


const TABLE_TOP := 0.807 # the top of the dining table's runner (art/world_assets/house_furniture/build.py)
const TABLE_CENTREPIECE := ["dining_table_ceramic", "dining_table_band", "dining_table_stem", "dining_table_petal", "dining_table_eye"]

## Rebuilds a model's meshes without the surfaces of the named materials (its own copy: the
## imported mesh is shared with every other table in the game).
func _without(model: Node3D, mats: Array) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var kept := ArrayMesh.new()
		for i in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(i)
			if sm != null and str(sm.resource_name) in mats:
				continue
			kept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.mesh.surface_get_arrays(i))
			var over := m.get_surface_override_material(i)
			kept.surface_set_material(kept.get_surface_count() - 1, over if over != null else sm)
		for i in m.get_surface_override_material_count():
			m.set_surface_override_material(i, null)
		m.mesh = kept


func _table(at: Vector3, cols: Array, birthday: bool) -> void:
	var holder := Node3D.new()
	holder.name = "Table"
	holder.position = at
	root.add_child(holder)
	var t := Catalog.model(TABLE, holder)
	var box := AABB(Vector3(-0.8, 0, -0.45), Vector3(1.6, 0.76, 0.9))
	var top := 0.76
	if t != null:
		# the dining table comes laid with a jug of flowers in the middle, and the cake stood on top
		# of the flowers (Alex, 2026-12-01: "cake on top of flowers"). The party's table goes without
		# the jug, and the cake sits on the runner: the table's top, not the top of the whole model.
		_without(t, TABLE_CENTREPIECE)
		box = _aabb(holder)
		top = TABLE_TOP
	else:
		Catalog.box(holder, Vector3(1.6, 0.06, 0.9), Vector3(0, 0.73, 0), WOOD)
		for sx in [-0.7, 0.7]:
			for sz in [-0.35, 0.35]:
				Catalog.box(holder, Vector3(0.08, 0.7, 0.08), Vector3(sx, 0.35, sz), WOOD)
	_blocks.append(Rect2(at.x + box.position.x, at.z + box.position.z, box.size.x, box.size.z))
	var y := top
	# a cake on a board: two tiers, a band of icing round each
	var icing: Color = cols[4 % cols.size()]
	Catalog.cyl(holder, 0.3, 0.3, 0.02, Vector3(0, y + 0.01, 0), Color(0.85, 0.83, 0.8), Vector3.ZERO, 20)
	Catalog.cyl(holder, 0.24, 0.24, 0.14, Vector3(0, y + 0.09, 0), CREAM, Vector3.ZERO, 24)
	Catalog.cyl(holder, 0.245, 0.245, 0.03, Vector3(0, y + 0.04, 0), icing, Vector3.ZERO, 24)
	Catalog.cyl(holder, 0.15, 0.15, 0.12, Vector3(0, y + 0.22, 0), CREAM, Vector3.ZERO, 20)
	Catalog.cyl(holder, 0.155, 0.155, 0.03, Vector3(0, y + 0.175, 0), icing, Vector3.ZERO, 20)
	if birthday:
		for i in 5:
			var a := TAU * float(i) / 5.0
			var cp := Vector3(cos(a) * 0.09, y + 0.32, sin(a) * 0.09)
			Catalog.cyl(holder, 0.008, 0.008, 0.08, cp, cols[i % cols.size()], Vector3.ZERO, 6)
			Catalog.glow(Catalog.ball(holder, 0.014, cp + Vector3(0, 0.055, 0), Color(1.0, 0.8, 0.4), Vector3(1, 1.6, 1)), Color(1.0, 0.75, 0.35), 3.0)
	else:
		Catalog.ball(holder, 0.03, Vector3(0, y + 0.3, 0), cols[0])


## Where the bonfires go: open ground outside the square of poles, spread round it.
func _fire_spots(dist: Dictionary, table_at: Variant) -> Array:
	var want := int(cfg("fires", 5))
	var ring := half + 2.9
	var cands: Array = []
	for c in dist:
		if (c.x + c.y) % 2 != 0 or float(int(dist[c])) * main.CELL < 1.75:
			continue
		var p: Vector3 = main._cell_center(c)
		var dx := absf(p.x - centre.x)
		var dz := absf(p.z - centre.z)
		var far := Vector2(dx, dz).length()
		if maxf(dx, dz) < half + 1.9 or far > 13.0:
			continue
		if table_at != null and p.distance_to(table_at) < 3.2:
			continue
		cands.append([absf(far - ring), p])
	cands.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var out: Array = []
	for e in cands:
		var p: Vector3 = e[1]
		if out.all(func(o): return (o as Vector3).distance_to(p) >= 4.8):
			out.append(p)
			if out.size() >= want:
				break
	return out


func _fire(at: Vector3, rng: RandomNumberGenerator) -> void:
	var f := Bonfire.Fire.new()
	f.home = main.bonfire
	f.until = INF
	f.position = at
	f.party = self # laid and waiting until the evening, or until she lights it herself
	root.add_child(f)
	f.build(11.0, 2.4, true) # the same fire she builds, without its crackle, and not one of her own
	f.name = "PartyFire"
	f.rotation.y = rng.randf() * TAU
	if f.light and not fires.is_empty(): # one of them may throw shadows; a square of five would cost too much
		f.light.shadow_enabled = false
		f.light.set_meta("no_shadow", true)
	if fires.size() < 2:
		Catalog.fire_sound(f, Vector3(0, 0.5, 0), 16.0, -3.0)
	fires.append(f)
	_blocks.append(Rect2(at.x - 0.75, at.z - 0.75, 1.5, 1.5))
	_light_fire(f, false)


## Lit, or laid and waiting (the stones and logs without the flames, sparks, light and crackle).
func _light_fire(f: Node3D, lit: bool) -> void:
	if f.has_method("glow"):
		f.glow(lit)
	for c in f.get_children():
		if c is OmniLight3D or c is GPUParticles3D:
			(c as Node3D).visible = lit
		elif c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial:
			(c as Node3D).visible = lit
		elif c is AudioStreamPlayer3D:
			(c as AudioStreamPlayer3D).stream_paused = not lit


## She lights one of the square's laid fires herself, any time of the day (Alex, 2026-12-01: "use
## our existing bonfire assets that she can set herself"). It burns till the party's end and warms
## her like the rest.
func light_by_her(f: Node3D) -> void:
	if not is_instance_valid(f) or not fires.has(f):
		return
	_light_fire(f, true)
	if main.bonfire and not main.bonfire.extra.has(f):
		main.bonfire.extra.append(f)
	main.hud.click("ui_open")
	main.hud.show_toast("You light the bonfire. It'll burn for the party tonight.")


## Two hay bales to sit on, on the far side of the fire from the dancing.
func _bales(fire: Vector3, dist: Dictionary) -> void:
	var out := (fire - centre)
	out.y = 0.0
	out = out.normalized()
	for a in [-0.62, 0.62]:
		var p := fire + out.rotated(Vector3.UP, a) * 2.05
		if _clear_at(dist, p) < 0.9:
			continue
		var holder := Node3D.new()
		holder.name = "Bale"
		holder.position = p
		holder.rotation.y = atan2(fire.x - p.x, fire.z - p.z)
		root.add_child(holder)
		if Catalog.model(BALE, holder) == null:
			Catalog.box(holder, Vector3(1.0, 0.45, 0.5), Vector3(0, 0.225, 0), Color(0.82, 0.68, 0.36))
		_blocks.append(Rect2(p.x - 0.55, p.z - 0.55, 1.1, 1.1))


## Where guests stand: the birthday person under the banner, pairs facing each other under the ball
## (stations round the floor, two places a station, 1.1 m apart), three at each fire on the side
## toward the ball, two by the table.
func _spots(fire_at: Array, table_at: Variant) -> void:
	spots.clear()
	_turns.clear()
	_rng.seed = int(Game.day) * 7919 + 13
	var has_host := str(event.get("who", "")) != ""
	_add_spot(centre + Vector3(0, 0, -(half - 1.3)), centre + Vector3(0, 0, half), false, has_host)
	var rd := clampf(half - 1.4, 1.2, 2.6)
	var stations := 6 if rd >= 2.4 else 4
	var gap := float(cfg("pair_gap", 1.1)) * 0.5
	for i in stations:
		var a := TAU * (float(i) + 0.5) / float(stations)
		var c := centre + Vector3(cos(a) * rd, 0, sin(a) * rd)
		var tang := Vector3(-sin(a), 0, cos(a))
		var p0 := c - tang * gap
		var p1 := c + tang * gap
		_add_spot(p0, p1, true, false, i, 0)
		_add_spot(p1, p0, true, false, i, 1)
	for f in fire_at:
		var inward := (centre - (f as Vector3))
		inward.y = 0.0
		inward = inward.normalized()
		for a in [0.0, -1.05, 1.05]:
			_add_spot((f as Vector3) + inward.rotated(Vector3.UP, a) * 1.85, f, false, false)
	if table_at != null:
		var to_c := (centre - (table_at as Vector3)).normalized()
		for a in [-0.5, 0.5]:
			_add_spot((table_at as Vector3) + to_c.rotated(Vector3.UP, a) * 1.5, table_at, false, false)


func _add_spot(p: Vector3, face: Vector3, dance: bool, host: bool, station := -1, slot := 0) -> void:
	if not main._walkable(main._cell(p)) or Interiors.inside_of(p) != "":
		return
	for b in _blocks:
		if (b as Rect2).grow(0.35).has_point(Vector2(p.x, p.z)):
			return
	for s in spots:
		if (s["pos"] as Vector3).distance_to(p) < 0.85:
			return
	spots.append({"pos": p, "face": face, "dance": dance, "host": host, "taken": "", "station": station, "slot": slot})


# --- the walking grid -----------------------------------------------------------------------------

func _mark_all() -> void:
	_marked.clear()
	for r in _blocks:
		var rect := (r as Rect2).grow(0.2)
		var c0: Vector2i = main._cell(Vector3(rect.position.x, 0, rect.position.y))
		var c1: Vector2i = main._cell(Vector3(rect.end.x, 0, rect.end.y))
		for x in range(c0.x, c1.x + 1):
			for y in range(c0.y, c1.y + 1):
				var c := Vector2i(x, y)
				var cc: Vector3 = main._cell_center(c)
				if main._walkable(c) and rect.has_point(Vector2(cc.x, cc.z)):
					main.astar.set_point_solid(c, true)
					_marked.append(c)
	if not _marked.is_empty():
		main.grid_stamp += 1
	_stamp = main.grid_stamp


func _unmark() -> void:
	if _blocks.is_empty():
		return
	if main.grid_stamp == _stamp:
		for c in _marked:
			main.astar.set_point_solid(c, false)
		main.grid_stamp += 1
	else:
		main._rebuild_grid() # built again since: the whole grid, so nothing of ours is left on it
	_marked.clear()
	_blocks.clear()


# --- the party --------------------------------------------------------------------------------------

func _start(placed: bool) -> void:
	party = true
	_place = placed
	_at_h = -1.0
	for f in fires:
		if not f.lit:
			_light_fire(f, true)
	if main.bonfire:
		main.bonfire.extra = fires.duplicate()
	_glow()


## The party's hours are over (or, `now`, the day has changed under it): fires out, everyone back.
func _end(now: bool) -> void:
	if not party:
		return
	party = false
	release_all(now)
	_restore_lost(now)
	for f in fires:
		if is_instance_valid(f):
			_light_fire(f, false)
	if main.bonfire:
		main.bonfire.extra = []
	_glow()


## The square as it was: everyone at their own spot at once, everything built freed, the grid back.
func clear() -> void:
	_end(true)
	release_all(true)
	_unmark()
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null
	fires.clear()
	spots.clear()
	event = {}
	_key = ""
	_originals.clear()
	_lost.clear()
	_scene_kept = false
	_spin = null
	_dots = null
	_wash = null
	_confetti = null
	_ball_mat = null
	if main and main.bonfire:
		main.bonfire.extra = []


func _free_to_come(id: String, v) -> bool:
	if not v.visible or v.anim_override != "" or v.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	if Game.flag("home_" + id, null) != null or main.visitors.has(id):
		return false
	if main.first_snow != null and main.first_snow.holds(id): # in the café out of the snow (first_snow.gd)
		return false
	if main.cafe_visits and main.cafe_visits.visits.has(id):
		return false
	if main.suburb and main.suburb.sleepers.has(id):
		return false
	if main.barista and main.barista.active and str(main.barista.customer.get("vid", "")) == id:
		return false
	if main.stall != null and str(main.stall.customer.get("vid", "")) == id:
		return false
	if id == "barbara" and not main.post_round_done():
		return false
	return true


func _free_spot(host: bool) -> Dictionary:
	var open: Array = spots.filter(func(s): return str(s["taken"]) == "" and bool(s["host"]) == host)
	if open.is_empty() and host:
		return _free_spot(false)
	# the pairs under the ball are the heart of it: most take a place there while there is one, and
	# a station with one person in it fills before a new one starts
	var floor_spots: Array = open.filter(func(s): return bool(s["dance"]))
	if not floor_spots.is_empty() and (floor_spots.size() == open.size() or _rng.randf() < 0.6):
		var half_full: Array = floor_spots.filter(func(s): return spots.any(func(o): return int(o["station"]) == int(s["station"]) and str(o["taken"]) != ""))
		open = half_full if not half_full.is_empty() and _rng.randf() < 0.85 else floor_spots
	return {} if open.is_empty() else open[_rng.randi() % open.size()]


func _tend_guests() -> void:
	if main.story.is_playing() or spots.is_empty():
		return
	var host := str(event.get("who", ""))
	for v in main.villagers:
		if is_instance_valid(v) and not guests.has(str(v.vid)) and _free_to_come(str(v.vid), v):
			_invite(v, false, str(v.vid) == host)
	var tf = main.townsfolk
	if tf != null and tf.built and not tf.paused and Game.flag("tf_off") != true:
		for p in tf.people:
			if is_instance_valid(p) and not guests.has(str(p.vid)) and p.anim_override == "":
				_invite(p, true, false)
	for id in guests.keys():
		_step_guest(str(id))
	_place = false


func _invite(v, tf: bool, host: bool) -> void:
	var s := _free_spot(host)
	if s.is_empty():
		return
	var id := str(v.vid)
	var to: Vector3 = s["pos"]
	var rec := {"v": v, "tf": tf, "spot": s, "state": "walking", "phase": randf() * TAU, "t": 0.0}
	if tf:
		var town = main.townsfolk
		town._end_activity(v)
		if str(v.state) == "away" or not v.visible:
			v.settle_at(town.home_spot(v)) # in by their own way into town
		v.visible = true
		v.process_mode = Node.PROCESS_MODE_INHERIT
	var path: Array = main._find_path(v.position, to)
	var stuck: bool = path.is_empty() and Vector2(v.position.x - to.x, v.position.z - to.z).length() > 1.0
	if stuck and not tf and not _place:
		return # no way there from where they stand: they stay at their post
	if not tf:
		if not _originals.has(id): # as they are on an ordinary day: kept once, so a second invite never records a party spot
			_originals[id] = {"home": v.home, "roam": v.roam, "route": v.route.duplicate(), "route_i": v._route_i, "rest": v.rest_yaw, "talk": v.talk_spot}
		rec["saved"] = _originals[id]
		_lost.erase(id)
		v.talk_spot = null
	v.rest_yaw = null
	if _place or stuck:
		v.settle_at(to)
	else:
		v.walk_to(to, path)
	if tf:
		v.state = "party"
		v.goal = to
	s["taken"] = id
	guests[id] = rec


func _step_guest(id: String) -> void:
	var rec: Dictionary = guests[id]
	var v = rec["v"]
	var to: Vector3 = rec["spot"]["pos"]
	if not is_instance_valid(v):
		rec["spot"]["taken"] = ""
		guests.erase(id)
		return
	if bool(rec["tf"]):
		if str(v.state) != "party": # their own day took them back (a scene, the clock)
			_drop(id)
			return
	elif Vector2(v.home.x - to.x, v.home.z - to.z).length() > 0.05: # another routine has sent them elsewhere: theirs now
		_drop(id)
		_lost[id] = true
		return
	if str(rec["state"]) == "walking":
		rec["t"] = float(rec["t"]) + 0.5
		var far := Vector2(v.position.x - to.x, v.position.z - to.z).length()
		if far > 0.45 and (float(rec["t"]) > 120.0 or v.process_mode == Node.PROCESS_MODE_DISABLED or not v.visible):
			v.settle_at(to) # nobody's watching, or the walk never ends: they're simply there
			if bool(rec["tf"]):
				v.visible = true
			far = 0.0
		if far <= 0.45:
			rec["state"] = "there"
			var face: Vector3 = rec["spot"]["face"]
			var yaw := atan2(face.x - to.x, face.z - to.z)
			if bool(rec["spot"]["dance"]):
				rec["ours"] = true # _talk_pairs takes it from here
			else:
				v.rest_yaw = yaw
	elif not bool(rec["spot"]["dance"]) and randf() < 0.07:
		v.talk(randf_range(1.8, 4.0)) # a word with whoever's beside them


## No longer ours, and not ours to put back: just our own touches off them.
func _drop(id: String) -> void:
	var rec: Dictionary = guests[id]
	guests.erase(id)
	rec["spot"]["taken"] = ""
	var v = rec["v"]
	if rec.has("icon") and is_instance_valid(rec["icon"]):
		rec["icon"].queue_free()
	if not is_instance_valid(v):
		return
	if v._model:
		v._model.position.y = 0.0
	if bool(rec.get("ours", false)) and v.anim_override == "Talk":
		v.anim_override = ""


## Back to their own day: walking (or, `now`, there at once), with everything about them as it was.
func release(id: String, now: bool) -> void:
	if not guests.has(id):
		return
	var rec: Dictionary = guests[id]
	var v = rec["v"]
	var to: Vector3 = rec["spot"]["pos"]
	var ours: bool = is_instance_valid(v) and (str(v.state) == "party" if bool(rec["tf"]) else Vector2(v.home.x - to.x, v.home.z - to.z).length() <= 0.05)
	_drop(id)
	if not ours:
		return
	if bool(rec["tf"]):
		v.rest_yaw = null
		v.state = "idle" # townsfolk.gd takes it from here: a walk, or out of town if their day is done
		v.until = main.townsfolk.now_h()
		return
	var sv: Dictionary = rec["saved"]
	var home: Vector3 = sv["home"]
	var path: Array = [] if now else main._find_path(v.position, home)
	if now or path.is_empty():
		v.settle_at(home)
	else:
		v.walk_to(home, path)
	v.home = home
	v.roam = sv["roam"]
	v.route = sv["route"]
	v._route_i = int(sv["route_i"])
	v.rest_yaw = sv["rest"]
	v.talk_spot = sv["talk"]


func release_all(now: bool) -> void:
	for id in guests.keys():
		release(str(id), now)


## Those another routine took from the party and left where it had finished with them (a story
## scene walks someone off and doesn't walk them back): their own spot and round again, if nothing
## else holds them now.
func _restore_lost(now: bool) -> void:
	for id in _lost.keys():
		var v = main._villager(str(id))
		if v == null or guests.has(id) or not _originals.has(id) or not _free_to_come(str(id), v) or main.story.is_playing():
			continue
		var sv: Dictionary = _originals[id]
		var home: Vector3 = sv["home"]
		var path: Array = [] if now else main._find_path(v.position, home)
		if now or path.is_empty():
			v.settle_at(home)
		else:
			v.walk_to(home, path)
		v.home = home
		v.roam = sv["roam"]
		v.route = sv["route"]
		v._route_i = int(sv["route_i"])
		v.rest_yaw = sv["rest"]
		v.talk_spot = sv["talk"]
	_lost.clear()


## For checks and a clock that jumps into the party: everyone who can come is at their spot now.
func gather_now() -> void:
	if not party:
		return
	_place = true
	_tend_guests()
	for id in guests.keys():
		var rec: Dictionary = guests[id]
		if str(rec["state"]) == "walking":
			rec["v"].settle_at(rec["spot"]["pos"])
		_step_guest(str(id))
