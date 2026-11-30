extends Node
## Hired hands (Alex, 2026-11-30: "grannies we hire to knit for us automatically (for a % fee of sales)
## ... the kids are also downtown wandering around, can be hired for a daily fee of 30 coins each. They
## hang out by our pens and shear the animals when they're ready and bring the yarn to the grannies").
## Every number and line is data/workers.json, all drafts.
##
## From Act 2 (Game.unlocked("workers")) one granny and one kid ("downtown") stroll Maple Grove by day,
## name tags showing, waiting to be asked. Hire one and the next turns up: there are always more.
##
## A granny: asked, she names her share of what her sweaters sell for (rolled per granny). Hiring her
## builds her a knitting shelter on the farm (a roof, Gran's kind of rocking chair, a basket and
## needles: SHELTER cost, or free if a shelter stands empty) and she walks over and sits down. Nora gives
## her yarn (3 wool, or 2 wool and a wild fibre; the kids bring it too) and she knits by herself on the
## game's clock, longer the rarer the fibre ("hours" by its knit floor). A finished sweater goes into
## Nora's wardrobe (Game.add_sweater, tagged with its fibre) with a toast and the journal chime, while
## there's room: each wardrobe in her house holds "holds" sweaters (Game.sweaters counts), so she buys
## more wardrobes to produce more. With no room the granny keeps it and waits. Her share is taken when
## one of her sweaters is paid for (EmpireGoals.took's hook, below).
##
## A kid: hired for "wage" a day (paid on hiring and each morning; unpaid, they go home). They stand by
## her biggest pen, walk to any farm sheep that's woolly or penned animal whose coat is back, kneel
## (the Work loop) and shear or comb it, then carry the yarn to the granny with the least (or into
## Nora's basket when no granny has room) and go back to the pen.
##
## Needles and food (Alex, 2026-11-30: "users want me to provide knitting sticks for the granny's, will
## also need to feed them and the kids to keep them active (not often just once every two days or so,
## hunger meter over the granny and kids)"). A granny knits only once Nora has bought her a pair of
## needles ("needles" "price"; a granny hired before this has hers), and they show in her hands while
## she knits (the real knitting_needles.glb, carried between her hands). Everyone hired gets hungry:
## a full belly lasts "food" "hours" game hours (two days), kept as `fed_at`, the game hour they were
## last full (acts.gd moves it on with a skip). Hungry, a granny's sweater waits where it is (its hours
## are pushed on) and a kid shears nothing, until fed from Nora's bag ("food" "foods": how much of a
## belly each fills). A small meter rides over each hired head, near her or when it runs low.
##
## State: Game.flags["workers"] (see st()). The nodes are built from it twice a second (sync()), so a
## load, a new game or a check needs nothing more. `on` is off in the autotest but for --only=workers.

const Data = preload("res://scripts/data.gd")
const Town = preload("res://scripts/town.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Worker = preload("res://scripts/worker.gd")
const Catalog = preload("res://scripts/catalog.gd")
const TICK := 0.5
const CULL := 60.0
const NOOK := 2.6 # the shelter's footprint, metres a side
const SEAT_Y := 0.42 # the rocking chair's cushion (main._seat_point)
const METER_W := 0.5 # the hunger meter's width, m
const NEEDLES_AT := Vector3(0, -0.04, 0) # the pair's model, set so its crossing sits between her hands
const NEEDLES_TILT := 1.0 # radians its points lift from level
const NEEDLES_OUT := 0.06 # m in front of the line between her hands
const NEEDLES_SCALE := 0.75

static var on := true

var main: Node
var data: Dictionary = {}
var people := {} # id -> Worker
var nooks: Array = [] # Nook nodes, in the order of st()["nooks"]
var _tick := 0.0
var _claimed := {} # animal instance id -> kid id


class Nook extends Node3D:
	var crew: Node
	var index := 0

	func granny() -> Dictionary:
		return crew.granny_in(index)

	func ke_actions() -> Array:
		var g := granny()
		if g.is_empty():
			return [{"id": "noop", "label": "An empty knitting shelter: hire a granny in town", "enabled": false}]
		var w = crew.people.get(str(g["id"]))
		return crew.actions(w) if w else []

	func ke_action(id: String) -> void:
		var g := granny()
		if not g.is_empty() and crew.people.has(str(g["id"])):
			crew.action(crew.people[str(g["id"])], id)

	func stand_point() -> Vector3:
		return global_position + global_transform.basis.z * 1.7


func _ready() -> void:
	data = Data.load_json("workers")
	EmpireGoals.after_took = _on_took
	Game.day_started.connect(_on_day_started)


func cfg(kind: String, key: String, default: Variant) -> Variant:
	return (data.get(kind, {}) as Dictionary).get(key, default)


func line(key: String) -> String:
	var l: Variant = (data.get("lines", {}) as Dictionary).get(key, "")
	if l is Array:
		return str(l[randi() % (l as Array).size()]) if not (l as Array).is_empty() else ""
	return str(l)


static func now_h() -> float:
	return float(Game.day - 1) * 24.0 + Game.hour


## A number in 0..1 fixed for this id and question.
static func roll(id: String, what: String) -> float:
	return float(absi(("%s:%s" % [id, what]).hash()) % 10000) / 10000.0


## The state, made whole: {"next": {granny, kid}, "grannies": [...], "kids": [...], "nooks": [[x, z, yaw]],
## "made": [{design, q, fibre, who, share}], "pending": [{who, share, day}], "asked": {id: day},
## "cuts": coins her grannies took, "wages": coins paid to kids}.
func st() -> Dictionary:
	var d: Variant = Game.flags.get("workers")
	if not d is Dictionary:
		d = {}
		Game.flags["workers"] = d
	for k in ["grannies", "kids", "nooks", "made", "pending"]:
		if not (d as Dictionary).get(k) is Array:
			d[k] = []
	if not (d as Dictionary).get("next") is Dictionary:
		d["next"] = {"granny": 0, "kid": 0}
	if not (d as Dictionary).get("asked") is Dictionary:
		d["asked"] = {}
	return d


func grannies() -> Array:
	return st()["grannies"]


func kids() -> Array:
	return st()["kids"]


func record(id: String) -> Dictionary:
	for g in grannies():
		if str(g["id"]) == id:
			return g
	for k in kids():
		if str(k["id"]) == id:
			return k
	return {}


func granny_in(nook_i: int) -> Dictionary:
	for g in grannies():
		if int(g.get("nook", -1)) == nook_i:
			return g
	return {}


# --- who's downtown ----------------------------------------------------------------------------

## The ids waiting downtown now: the next "downtown" of each kind not yet hired.
func candidates() -> Array:
	var out: Array = []
	if not Game.unlocked("workers"):
		return out
	var h: Array = data.get("hours", [7.0, 20.0])
	if Game.hour < float(h[0]) or Game.hour >= float(h[1]):
		return out
	var down: Dictionary = data.get("downtown", {"granny": 1, "kid": 1})
	for kind in ["granny", "kid"]:
		var n0 := int((st()["next"] as Dictionary).get(kind, 0))
		for i in int(down.get(kind, 1)):
			out.append("wk_%s_%d" % [kind, n0 + i])
	return out


static func kind_of(id: String) -> String:
	return "granny" if id.begins_with("wk_granny_") else "kid"


static func index_of(id: String) -> int:
	return int(id.get_slice("_", 2))


func look_of(id: String) -> String:
	if kind_of(id) == "granny":
		return str(cfg("granny", "look", "granny"))
	var looks: Array = cfg("kid", "looks", ["kid_girl", "kid_boy"])
	return str(looks[index_of(id) % looks.size()])


func name_of(id: String) -> String:
	var i := index_of(id)
	if kind_of(id) == "granny":
		var names: Array = cfg("granny", "names", ["Mabel"])
		return str(names[i % names.size()])
	var look := look_of(id)
	var all: Dictionary = cfg("kid", "names", {})
	var names2: Array = all.get(look, ["Sam"])
	var looks: Array = cfg("kid", "looks", ["kid_girl", "kid_boy"])
	return str(names2[(i / looks.size()) % names2.size()])


## Her share of each sale, for this granny: rolled between the two and rounded to 5%.
func share_of(id: String) -> float:
	var r: Array = cfg("granny", "share", [0.15, 0.3])
	var s := lerpf(float(r[0]), float(r[1]), roll(id, "share"))
	return roundf(s * 20.0) / 20.0


func skill_of(id: String) -> int:
	var r: Array = cfg("granny", "skill", [1, 3])
	return clampi(int(r[0]) + int(roll(id, "skill") * float(int(r[1]) - int(r[0]) + 1)), 1, 5)


func shelter_cost() -> int:
	return 0 if free_nook() >= 0 else int(cfg("granny", "shelter", 600))


func wage() -> int:
	return int(cfg("kid", "wage", 30))


## The first shelter nobody sits in, or -1.
func free_nook() -> int:
	for i in (st()["nooks"] as Array).size():
		if granny_in(i).is_empty():
			return i
	return -1


# --- the wardrobes -------------------------------------------------------------------------------

func wardrobes() -> int:
	var n := 0
	for f in main.furniture:
		if is_instance_valid(f) and str(f.item_id) == "wardrobe":
			n += 1
	return n


func capacity() -> int:
	return wardrobes() * int((data.get("wardrobe", {}) as Dictionary).get("holds", 10))


func room() -> int:
	return capacity() - Game.sweaters.size()


# --- the loop ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if on:
		_hold_needles()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	if not on or main.title_on:
		return
	sync()
	_hunger_all()
	_knit_all()
	_reconcile()
	for id in people:
		var w = people[id]
		if not w.hired:
			_wander(w)
		elif w.kind == "kid":
			_kid_step(w)
	_cull()
	_meters()


## Builds and frees the nodes so they match the state: the candidates downtown, every hired hand, every shelter.
func sync() -> void:
	var noks: Array = st()["nooks"]
	while nooks.size() < noks.size():
		nooks.append(_build_nook(nooks.size(), noks[nooks.size()]))
	while nooks.size() > noks.size():
		var n = nooks.pop_back()
		if is_instance_valid(n):
			n.queue_free()
	var want := {}
	for id in candidates():
		want[id] = false
	for g in grannies():
		want[str(g["id"])] = true
	for k in kids():
		want[str(k["id"])] = true
	for id in people.keys():
		if not want.has(id) or not is_instance_valid(people[id]):
			if is_instance_valid(people[id]):
				_release(people[id])
				people[id].queue_free()
			people.erase(id)
	for id in want:
		if not people.has(id):
			people[id] = _spawn(id, want[id])
		elif want[id] and not people[id].hired: # hired while standing downtown
			people[id].hired = true


func _spawn(id: String, hired: bool):
	var kind := kind_of(id)
	var w = Worker.new()
	w.crew = self
	w.kind = kind
	w.look = look_of(id)
	w.hired = hired
	w.walk_speed = float(cfg(kind, "walk_speed", w.WALK_SPEED))
	var at := _town_spot() if not hired else _home_of(id)
	w.setup(id, name_of(id), "", "", at, {"model": w.look, "scale": float(cfg(kind, "scale", 1.0))})
	w.job = str(cfg("granny", "title", "Granny")) if kind == "granny" else ""
	if w.tag:
		w.tag.text = w.display_name()
	main.add_child(w)
	if hired:
		if kind == "granny":
			_seat(w)
		else:
			w.settle_at(_kid_spot(w))
			w.state = "idle"
	else:
		w.roam = Vector2(2.5, 2.5)
		w.wander_at = _secs() + randf_range(25.0, 60.0)
	return w


func _secs() -> float:
	return Time.get_ticks_msec() / 1000.0


func _wander(w) -> void:
	if _secs() < w.wander_at or main.story.is_playing():
		return
	w.wander_at = _secs() + randf_range(40.0, 90.0)
	var to := _town_spot()
	w.walk_to(to, main._find_path(w.position, to))


## A spot in town she could walk to, outdoors (as townsfolk.gd's town_spot()).
func _town_spot() -> Vector3:
	var r: Rect2 = Town.TOWN
	for _i in 40:
		var q := Vector3(randf_range(r.position.x, r.end.x), 0, randf_range(r.position.y, r.end.y))
		if main._walkable(main._cell(q)) and not _in_shop(q):
			return q
	return Vector3(Town.TOWN_ARRIVE)


func _in_shop(q: Vector3) -> bool:
	for id in Interiors.shops:
		var s = Interiors.shops[id]
		if s.node and is_instance_valid(s.node):
			var local: Vector3 = (s.node as Node3D).global_transform.affine_inverse() * q
			var half: Vector2 = s.size * 0.5
			if absf(local.x) < half.x and absf(local.z) < half.y:
				return true
	return false


func _home_of(id: String) -> Vector3:
	var r := record(id)
	if kind_of(id) == "granny" and int(r.get("nook", -1)) >= 0 and int(r["nook"]) < nooks.size():
		return (nooks[int(r["nook"])] as Node3D).global_position
	return _pen_side(0)


func _cull() -> void:
	var p: Vector3 = main.player.global_position
	for id in people:
		var w = people[id]
		var near: bool = w.global_position.distance_to(p) < CULL
		w.visible = near or w.hired
		if not w.hired:
			w.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED


func _release(w) -> void:
	if w.animal and is_instance_valid(w.animal):
		_claimed.erase(w.animal.get_instance_id())
	w.animal = null


# --- the menus ---------------------------------------------------------------------------------

func _row(id: String, label: String, enabled := true) -> Dictionary:
	return {"id": id, "label": label, "enabled": enabled}


func actions(w) -> Array:
	if w == null:
		return []
	if not w.hired:
		var rows := [_row("talk", "Talk")]
		var asked := (st()["asked"] as Dictionary).has(w.vid)
		if w.kind == "granny":
			if not asked:
				rows.append(_row("ask", "Ask her to knit for you"))
			else:
				var cost := shelter_cost()
				var pct := int(roundf(share_of(w.vid) * 100.0))
				var where := "a shelter stands empty for her" if cost == 0 else "her shelter %dc" % cost
				rows.append(_row("hire", "Hire %s  (%s · %d%% of her sweaters' sales)" % [w.title, where, pct], Game.coins >= cost))
		else:
			if not asked:
				rows.append(_row("ask", "Ask %s to mind your animals" % w.title))
			else:
				rows.append(_row("hire", "Hire %s  (%dc a day, the first today)" % [w.title, wage()], Game.coins >= wage()))
		return rows
	if w.kind == "granny":
		return _granny_rows(w)
	var status := "Minding your animals"
	match str(w.state):
		"to_animal", "working":
			status = "Shearing" if w.animal and w.animal.has_method("is_woolly") else "Combing"
		"carrying":
			var g := record(w.for_granny)
			status = "Taking yarn to %s" % ("Granny " + str(g.get("name", "")) if not g.is_empty() else "your basket")
	var kr := record(w.vid)
	if hungry(kr):
		status = "Too hungry to work"
	return [_row("noop", status, false)] + _feed_rows(w, kr) + [_row("talk", "Talk"), _row("dismiss", "Send %s home" % w.title)]


func _granny_rows(w) -> Array:
	var g := record(w.vid)
	var rows: Array = []
	var k: Dictionary = g.get("knit", {})
	if not k.is_empty():
		var a := float(k["from"])
		var b := float(k["until"])
		var r := _row("noop", "Knitting a %s sweater" % _fibre_label(str(k["fibre"])), false)
		r["progress"] = clampf((now_h() - a) / maxf(b - a, 0.01), 0.0, 1.0)
		r["hint"] = "%d hours to go" % ceili(maxf(0.0, b - now_h()))
		rows.append(r)
	elif not (g.get("done", []) as Array).is_empty():
		rows.append(_row("noop", "A sweater waits: your wardrobes are full (%d of %d)" % [Game.sweaters.size(), capacity()], false))
	else:
		rows.append(_row("noop", "No needles: she can't knit without a pair" if not has_needles(g) else "Out of yarn: give her 3 wool", false))
	if hungry(g):
		rows[0] = _row("noop", "Too hungry to knit: bring her something to eat", false)
	if not has_needles(g):
		rows.append(_row("needles", "Buy her a pair of needles  (%dc)" % needles_price(), Game.coins >= needles_price()))
	rows.append_array(_feed_rows(w, g))
	var cap := int(cfg("granny", "yarn_cap", 12))
	var wool := int(g.get("wool", 0))
	rows.append(_row("give_wool", "Give her 3 wool  (she has %d)" % wool, Game.has_item("wool", 3) and wool + 3 <= cap))
	var n := mini(Game.count("wool"), cap - wool)
	if n > 3:
		rows.append(_row("give_all", "Give her %d wool" % n))
	for f in main.wildlife.fibres():
		if Game.count(f) > 0 and f != "wool":
			rows.append(_row("give_fibre:" + str(f), "Give her %s  (knits a %s or better)" % [main.wildlife.item_name(f), KnitGame.rarity_name(main.wildlife.knit_floor(f))]))
	rows.append(_row("talk", "Talk"))
	rows.append(_row("dismiss", "Let her go"))
	return rows


func _fibre_label(f: String) -> String:
	return "wool" if f == "" or f == "wool" else main.wildlife.item_name(f).to_lower()


func action(w, id: String) -> void:
	if w == null:
		return
	if w.state != "seated": # in her rocking chair she stays facing the way it does
		w.face_point(main.player.position, 6.0)
	var who: String = w.look
	match id:
		"talk":
			var key := "%s_%s" % [w.kind, "hello" if not w.hired else ("working" if w.kind == "kid" or not (record(w.vid).get("knit", {}) as Dictionary).is_empty() else "idle")]
			if w.hired and hungry(record(w.vid)):
				key = "%s_hungry" % w.kind
			elif w.hired and w.kind == "granny" and not has_needles(record(w.vid)):
				key = "granny_no_needles"
			main.hud.show_dialogue(w.display_name(), -1, line(key), who)
		"ask":
			(st()["asked"] as Dictionary)[w.vid] = Game.day
			var t := line("%s_fee" % w.kind).replace("{share}", str(int(roundf(share_of(w.vid) * 100.0)))).replace("{wage}", str(wage()))
			main.hud.show_dialogue(w.display_name(), -1, t, who)
		"hire":
			if w.kind == "granny":
				hire_granny(w.vid)
			else:
				hire_kid(w.vid)
			if w.hired:
				main.hud.show_dialogue(w.display_name(), -1, line("%s_hired" % w.kind), who)
		"give_wool":
			give(w.vid, "wool", 3)
		"give_all":
			give(w.vid, "wool", mini(Game.count("wool"), int(cfg("granny", "yarn_cap", 12)) - int(record(w.vid).get("wool", 0))))
		"dismiss":
			main.hud.show_dialogue(w.display_name(), -1, line("%s_bye" % w.kind), who)
			dismiss(w.vid)
		"needles":
			if give_needles(w.vid):
				main.hud.show_dialogue(w.display_name(), -1, line("granny_needles"), who)
		_:
			if id.begins_with("feed:"):
				if feed(w.vid, id.get_slice(":", 1)):
					main.hud.show_dialogue(w.display_name(), -1, line("%s_fed" % w.kind), who)
			elif id.begins_with("give_fibre:"):
				give(w.vid, id.get_slice(":", 1), 1)


# --- hiring --------------------------------------------------------------------------------------

func hire_granny(id: String) -> bool:
	if not record(id).is_empty():
		return false
	var cost := shelter_cost()
	if cost > 0 and not Game.spend(cost):
		return false
	var nook := free_nook()
	if nook < 0:
		var spot := _nook_spot()
		(st()["nooks"] as Array).append([spot.x, spot.z, 0.0])
		nook = (st()["nooks"] as Array).size() - 1
	grannies().append({"id": id, "name": name_of(id), "share": share_of(id), "skill": skill_of(id), "nook": nook,
		"wool": 0, "fibres": {}, "knit": {}, "done": [], "day": Game.day, "needles": false, "fed_at": now_h()})
	_next("granny")
	sync()
	var w = people.get(id)
	if w:
		w.hired = true
		var seat := _seat_at(nook)
		if w.global_position.distance_to(seat) > 1.0:
			w.anim_override = ""
			w.walk_to(Vector3(seat.x, 0, seat.z), main._find_path(w.position, Vector3(seat.x, 0, seat.z)))
			w.state = "to_nook"
	main.hud.show_toast("Granny %s will knit for you%s. She needs a pair of needles and wool, at her shelter on your farm." % [name_of(id), "" if cost == 0 else " (her shelter: %dc)" % cost])
	return true


func hire_kid(id: String) -> bool:
	if not record(id).is_empty() or not Game.spend(wage()):
		return false
	st()["wages"] = int(st().get("wages", 0)) + wage()
	kids().append({"id": id, "name": name_of(id), "look": look_of(id), "paid": Game.day, "day": Game.day, "fed_at": now_h()})
	_next("kid")
	sync()
	var w = people.get(id)
	if w:
		w.hired = true
		w.state = "returning"
		var spot := _kid_spot(w)
		w.dest = spot
		w.walk_to(spot, main._find_path(w.position, spot))
	main.hud.show_toast("%s will mind your animals for %dc a day." % [name_of(id), wage()])
	return true


func _next(kind: String) -> void:
	var nx: Dictionary = st()["next"]
	nx[kind] = int(nx.get(kind, 0)) + 1


func dismiss(id: String) -> void:
	var g := record(id)
	if g.is_empty():
		return
	if kind_of(id) == "granny":
		Game.add_item("wool", int(g.get("wool", 0)))
		for f in (g.get("fibres", {}) as Dictionary):
			Game.add_item(str(f), int(g["fibres"][f]))
		var k: Dictionary = g.get("knit", {})
		if not k.is_empty(): # the yarn on her needles comes back too
			Game.add_item("wool", 2 if str(k["fibre"]) != "" else 3)
			if str(k["fibre"]) != "":
				Game.add_item(str(k["fibre"]))
		for d in (g.get("done", []) as Array):
			_deposit(g, d, true)
		grannies().erase(g)
	else:
		for f in (people[id].carry if people.has(id) else {}):
			Game.add_item(str(f), int(people[id].carry[f]))
		kids().erase(g)
	sync()


# --- the grannies' knitting ----------------------------------------------------------------------

func give(id: String, item: String, n: int) -> bool:
	var g := record(id)
	if g.is_empty() or n <= 0 or not Game.take_item(item, n):
		return false
	_add_yarn(g, item, n)
	main.audio.play("ui_click")
	main.hud.show_toast("Granny %s: %s" % [str(g["name"]), _yarn_text(g)])
	_knit_all()
	return true


func _add_yarn(g: Dictionary, item: String, n: int) -> void:
	if item == "wool":
		g["wool"] = int(g.get("wool", 0)) + n
	else:
		var fb: Dictionary = g.get("fibres", {})
		fb[item] = int(fb.get(item, 0)) + n
		g["fibres"] = fb


func _yarn_text(g: Dictionary) -> String:
	var parts := ["%d wool" % int(g.get("wool", 0))]
	for f in (g.get("fibres", {}) as Dictionary):
		if int(g["fibres"][f]) > 0:
			parts.append("%d %s" % [int(g["fibres"][f]), main.wildlife.item_name(f).to_lower()])
	return "she has " + ", ".join(parts)


func knit_hours(fibre: String) -> float:
	var hrs: Dictionary = cfg("granny", "hours", {})
	var key := "wool" if fibre == "" or fibre == "wool" else str(main.wildlife.knit_floor(fibre))
	return float(hrs.get(key, 8))


## Finishes what's due and starts what she has the yarn for, for every granny.
func _knit_all() -> void:
	for g in grannies():
		var k: Dictionary = g.get("knit", {})
		_account(g) # hungry hours first, so a sweater that waited isn't finished by them
		if not k.is_empty() and now_h() >= float(k["until"]):
			(g["done"] as Array).append({"q": int(k["q"]), "fibre": str(k["fibre"])})
			g["knit"] = {}
		var done: Array = g.get("done", [])
		while not done.is_empty() and room() > 0:
			_deposit(g, done.pop_front())
		if (g.get("knit", {}) as Dictionary).is_empty() and done.is_empty() and has_needles(g) and not hungry(g):
			_start(g)
		var w = people.get(str(g["id"]))
		if w and w.state == "seated":
			w.anim_override = "SitKnit" if not (g.get("knit", {}) as Dictionary).is_empty() and not hungry(g) else "SitIdle"


func _start(g: Dictionary) -> void:
	var wool := int(g.get("wool", 0))
	var fb: Dictionary = g.get("fibres", {})
	var best := ""
	for f in fb:
		if int(fb[f]) > 0 and (best == "" or main.wildlife.knit_floor(f) > main.wildlife.knit_floor(best)):
			best = str(f)
	if best != "" and wool >= 2:
		fb[best] = int(fb[best]) - 1
		if int(fb[best]) <= 0:
			fb.erase(best)
		g["wool"] = wool - 2
	elif wool >= 3:
		best = ""
		g["wool"] = wool - 3
	else:
		return
	var q := int(g.get("skill", 1))
	if best != "":
		q = maxi(q, main.wildlife.knit_floor(best))
	g["knit"] = {"fibre": best, "q": clampi(q, 1, 5), "from": now_h(), "until": now_h() + knit_hours(best)}


## Hangs a finished sweater in her wardrobe (over the cap only when a granny is let go) and remembers whose it is.
func _deposit(g: Dictionary, d: Dictionary, quiet := false) -> void:
	var q := int(d["q"])
	var fibre := str(d["fibre"])
	var design := Sweaters.design_for(q, randi())
	Game.add_sweater(q, design)
	if fibre != "":
		Game.sweater_fibres[Game.sweater_fibres.size() - 1] = fibre
	Game.wardrobe[design] = maxi(q, int(Game.wardrobe.get(design, 0)))
	(st()["made"] as Array).append({"design": design, "q": q, "fibre": fibre, "who": str(g["id"]), "share": float(g["share"])})
	if not quiet:
		main.audio.play("journal")
		main.hud.show_toast("Granny %s finished a %s %s sweater. It's in your wardrobe (%d of %d)." % [str(g["name"]), KnitGame.rarity_name(q), _fibre_label(fibre), Game.sweaters.size(), capacity()])


# --- needles and food ----------------------------------------------------------------------------

func needles_price() -> int:
	return int((data.get("needles", {}) as Dictionary).get("price", 40))


## A granny hired before needles were hers to buy has a pair already.
func has_needles(g: Dictionary) -> bool:
	return bool(g.get("needles", true))


func give_needles(id: String) -> bool:
	var g := record(id)
	if g.is_empty() or has_needles(g) or not Game.spend(needles_price()):
		return false
	g["needles"] = true
	main.audio.play("ui_click")
	_knit_all()
	return true


func food(key: String, default: Variant) -> Variant:
	return (data.get("food", {}) as Dictionary).get(key, default)


## How full a hired hand is, 1 just fed to 0 hungry: a belly lasts "food" "hours" game hours.
func fullness(rec: Dictionary) -> float:
	if rec.is_empty():
		return 1.0
	var span := maxf(1.0, float(food("hours", 48.0)))
	return clampf(1.0 - (now_h() - float(rec.get("fed_at", now_h()))) / span, 0.0, 1.0)


func hungry(rec: Dictionary) -> bool:
	return not rec.is_empty() and fullness(rec) <= 0.0


## The foods in her bag a hired hand will take: [item id, how much of a belly it fills].
func foods_held() -> Array:
	var out: Array = []
	var foods: Dictionary = food("foods", {"pastry": 1.0, "pumpkin": 1.0, "turnip": 0.5})
	for f in foods:
		if Game.count(str(f)) > 0:
			out.append([str(f), float(foods[f])])
	return out


func _feed_rows(w, rec: Dictionary) -> Array:
	var rows: Array = []
	var full := fullness(rec)
	var who: String = "her" if w.kind == "granny" or w.look == "kid_girl" else "him"
	if full > float(food("full_at", 0.9)):
		return rows
	var held := foods_held()
	for f in held:
		rows.append(_row("feed:" + str(f[0]), "Give %s a %s  (fed %d%%)" % [who, str(f[0]).replace("_", " "), int(roundf(full * 100.0))]))
	if held.is_empty():
		rows.append(_row("noop", "Nothing to feed %s: a pastry, a pumpkin or a turnip  (fed %d%%)" % [who, int(roundf(full * 100.0))], false))
	return rows


## Feeds a hired hand one `item` from her bag.
func feed(id: String, item: String) -> bool:
	var rec := record(id)
	var foods: Dictionary = food("foods", {})
	if rec.is_empty() or not foods.has(item) or not Game.take_item(item):
		return false
	_account(rec) # the hungry hours so far are lost for good, not made up by eating
	var span := maxf(1.0, float(food("hours", 48.0)))
	var full := minf(1.0, fullness(rec) + float(foods[item]))
	rec["fed_at"] = now_h() - (1.0 - full) * span
	main.audio.play("ui_click")
	_knit_all()
	_meters()
	return true


## Hunger's bookkeeping for one record: a first sight is a full belly, and the hours a granny has sat
## hungry since it was last looked at are added to the sweater on her needles, so it waits.
func _account(rec: Dictionary) -> void:
	if not rec.has("fed_at"):
		rec["fed_at"] = now_h()
	var k: Variant = rec.get("knit", {})
	if not k is Dictionary or (k as Dictionary).is_empty():
		return
	var seen := float(k.get("seen", k["from"]))
	var starved_from := float(rec["fed_at"]) + maxf(1.0, float(food("hours", 48.0)))
	var lost := maxf(0.0, now_h() - maxf(seen, starved_from))
	if lost > 0.0:
		k["from"] = float(k["from"]) + lost
		k["until"] = float(k["until"]) + lost
	k["seen"] = now_h()


func _hunger_all() -> void:
	for g in grannies():
		_account(g)
	for k in kids():
		_account(k)


## What her hired hands are waiting on her for, for the Objectives list: [{"id", "text", "target"}].
func wants() -> Array:
	var out: Array = []
	for rec in grannies() + kids():
		var w = people.get(str(rec["id"]))
		if w == null or not is_instance_valid(w):
			continue
		if hungry(rec):
			out.append({"id": "feed:" + str(rec["id"]), "text": "%s is hungry: bring a pastry, a pumpkin or a turnip" % w.display_name(), "target": w})
		elif kind_of(str(rec["id"])) == "granny" and not has_needles(rec):
			out.append({"id": "needles:" + str(rec["id"]), "text": "%s needs a pair of needles before she can knit (%dc)" % [w.display_name(), needles_price()], "target": w})
	return out


## The act skip (acts.gd): nobody starves over the years between, and a sweater on the needles keeps its place.
func shift_days(n: int) -> void:
	for rec in grannies() + kids():
		if rec.has("fed_at"):
			rec["fed_at"] = float(rec["fed_at"]) + n * 24.0
		var k: Variant = rec.get("knit", {})
		if k is Dictionary and not (k as Dictionary).is_empty():
			for key in ["from", "until", "seen"]:
				if (k as Dictionary).has(key):
					k[key] = float(k[key]) + n * 24.0


## The hunger meter over each hired head: a small bar, shown when she's near or it has run low.
func _meters() -> void:
	var near := float(food("meter_within", 22.0))
	var low := float(food("low", 0.3))
	for id in people:
		var w = people[id]
		if not is_instance_valid(w):
			continue
		var m: Node3D = w.get_node_or_null("Hunger")
		var rec := record(id) if w.hired else {}
		var full := fullness(rec)
		var show: bool = w.hired and not rec.is_empty() and w.visible and (full <= low or w.global_position.distance_to(main.player.global_position) < near)
		if m == null:
			if not show:
				continue
			m = _build_meter(w)
		m.visible = show
		if not show:
			continue
		var q: QuadMesh = (m.get_child(2) as MeshInstance3D).mesh
		q.size.x = maxf(0.001, METER_W * full)
		q.center_offset.x = -METER_W * 0.5 * (1.0 - full)
		(q.material as StandardMaterial3D).albedo_color = Color(1.0, 0.3, 0.2).lerp(Color(0.5, 0.84, 0.36), smoothstep(0.1, 0.6, full))
		var word := m.get_child(0) as Label3D
		word.text = "Hungry!" if full <= 0.0 else "Fed"
		word.modulate = Color(1.0, 0.6, 0.5) if full <= 0.0 else Color(1.0, 0.95, 0.82)


func _build_meter(w) -> Node3D:
	var m := Node3D.new()
	m.name = "Hunger"
	m.position.y = (w.tag.position.y if w.tag else 2.0) + 0.3 # over the name tag
	w.add_child(m)
	var word := Label3D.new()
	word.font_size = 36
	word.pixel_size = 0.004
	word.outline_size = 10
	word.no_depth_test = true
	word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	word.position.y = 0.16
	m.add_child(word)
	for i in 2: # the dark back, then the fill on top of it
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(METER_W + 0.06, 0.13) if i == 0 else Vector2(METER_W, 0.07)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.no_depth_test = true
		mat.render_priority = i
		mat.albedo_color = Color(0.14, 0.1, 0.08, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		q.material = mat
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(mi)
	return m


## Her needles, while she knits: the real pair (knitting_needles.glb), carried between her two hands
## every frame, its length across from hand to hand and its points up and away from her.
func _hold_needles() -> void:
	for g in grannies():
		var w = people.get(str(g["id"]))
		if w == null or not is_instance_valid(w):
			continue
		var n: Node3D = w.get_node_or_null("Needles")
		var show: bool = w.visible and has_needles(g) and str(w.anim_override) == "SitKnit" and w.body != null and w.body.skeleton != null
		if n == null:
			if not show:
				continue
			n = Node3D.new()
			n.name = "Needles"
			n.top_level = true
			w.add_child(n)
			var mdl := Catalog.model("res://assets/props/knitting_needles.glb", n)
			if mdl:
				mdl.position = NEEDLES_AT
		n.visible = show
		if not show:
			continue
		var sk: Skeleton3D = w.body.skeleton
		var li := sk.find_bone("LeftHand")
		var ri := sk.find_bone("RightHand")
		if li < 0 or ri < 0:
			n.visible = false
			continue
		var l: Vector3 = (sk.global_transform * sk.get_bone_global_pose(li)).origin
		var r: Vector3 = (sk.global_transform * sk.get_bone_global_pose(ri)).origin
		var x := (l - r).normalized()
		var fwd: Vector3 = w.global_transform.basis.z.normalized()
		var z := (fwd * cos(NEEDLES_TILT) + Vector3.UP * sin(NEEDLES_TILT)).normalized()
		var y := z.cross(x).normalized()
		z = x.cross(y).normalized()
		n.global_transform = Transform3D(Basis(x, y, z) * Basis.from_scale(Vector3.ONE * NEEDLES_SCALE), (l + r) * 0.5 + fwd * NEEDLES_OUT)


# --- her share of the sales --------------------------------------------------------------------

## A granny's sweater no longer among hers is waiting to be paid for: it's moved to "pending".
func _reconcile() -> void:
	var have := {}
	for i in Game.sweaters.size():
		var key := "%s|%d" % [str(Game.sweater_designs[i]), int(Game.sweaters[i])]
		have[key] = int(have.get(key, 0)) + 1
	var made: Array = st()["made"]
	var keep: Array = []
	for m in made:
		var key := "%s|%d" % [str(m["design"]), int(m["q"])]
		if int(have.get(key, 0)) > 0:
			have[key] = int(have[key]) - 1
			keep.append(m)
		else:
			(st()["pending"] as Array).append({"who": str(m["who"]), "share": float(m["share"]), "day": Game.day})
	st()["made"] = keep
	# given away, or never paid for: forgotten after a couple of days (a posted one is paid the next morning)
	st()["pending"] = (st()["pending"] as Array).filter(func(p): return Game.day - int(p["day"]) <= 2)


## EmpireGoals.took's hook: a payment for sweaters came in. Each granny's sweater that left with it takes
## her share of its part of the payment.
func _on_took(_channel: String, coins: int) -> void:
	_reconcile()
	var pend: Array = st()["pending"]
	if pend.is_empty() or coins <= 0:
		return
	var each := float(coins) / float(pend.size())
	var cut := 0
	var names: Array = []
	for p in pend:
		cut += int(roundf(each * float(p["share"])))
		var g := record(str(p["who"]))
		var nm := str(g.get("name", name_of(str(p["who"]))))
		if not names.has(nm):
			names.append(nm)
	st()["pending"] = []
	if cut <= 0:
		return
	Game.coins = maxi(0, Game.coins - cut)
	st()["cuts"] = int(st().get("cuts", 0)) + cut
	main.hud.show_toast("Granny %s's share: %dc" % [" and ".join(names), cut])


# --- the kids ------------------------------------------------------------------------------------

func _on_day_started(_day: int) -> void:
	if not on:
		return
	for k in kids().duplicate():
		if int(k.get("paid", 0)) >= Game.day:
			continue
		if Game.coins >= wage():
			Game.coins -= wage()
			k["paid"] = Game.day
			st()["wages"] = int(st().get("wages", 0)) + wage()
		else:
			main.hud.show_toast(line("kid_quit").replace("{name}", str(k["name"])))
			dismiss(str(k["id"]))


func _pen_rect() -> Rect2:
	var pens: Array = main.wildlife.pens() if main.wildlife else []
	return pens[0] if not pens.is_empty() else main.pen_rect


## Where kid number i stands: just outside the south side of her biggest pen, spread along it.
func _pen_side(i: int) -> Vector3:
	var r := _pen_rect()
	var x := r.position.x + r.size.x * (0.25 + 0.5 * fposmod(float(i) * 0.37, 1.0))
	var p := Vector3(x, 0, r.end.y + float(cfg("kid", "spot", 1.6)))
	return p if main._walkable(main._cell(p)) else main._open_near(p, 4.0)


func _kid_spot(w) -> Vector3:
	var i := 0
	for k in kids():
		if str(k["id"]) == w.vid:
			break
		i += 1
	return _pen_side(i)


## The farm sheep and penned animals whose coats are ready, that no other kid is on.
func _ready_animals() -> Array:
	var out: Array = []
	for s in main.sheep_list:
		if is_instance_valid(s) and s.visible and s.is_woolly() and not _claimed.has(s.get_instance_id()):
			out.append(s)
	if main.wildlife:
		for a in main.wildlife.penned():
			if a.visible and a.has_fur() and not _claimed.has(a.get_instance_id()):
				out.append(a)
	return out


func _arrived(w) -> bool:
	return Vector2(w.position.x - w.dest.x, w.position.z - w.dest.z).length() < 0.35


func _go(w, to: Vector3) -> bool:
	var path: Array = main._find_path(w.position, to)
	if path.is_empty() and w.position.distance_to(to) > 0.5:
		return false
	w.dest = path[path.size() - 1] if not path.is_empty() else to
	w.walk_to(w.dest, path)
	return true


func _kid_step(w) -> void:
	match str(w.state):
		"idle":
			var spot := _kid_spot(w)
			if w.position.distance_to(spot) > 2.0:
				w.state = "returning"
				_go(w, spot)
				return
			if hungry(record(w.vid)):
				return
			var list := _ready_animals()
			if list.is_empty():
				return
			list.sort_custom(func(a, b): return a.global_position.distance_to(w.position) < b.global_position.distance_to(w.position))
			var a: Node3D = list[0]
			var wp: Vector3 = w.position
			var near: Vector3 = a.global_position + (wp - a.global_position).normalized() * 0.9
			if not _go(w, near if main._walkable(main._cell(near)) else a.global_position):
				return
			w.animal = a
			_claimed[a.get_instance_id()] = w.vid
			w.state = "to_animal"
			w.until = _secs() + 60.0 # give up if it never gets there
		"to_animal":
			var a: Node3D = w.animal
			if a == null or not is_instance_valid(a) or not _coat_ready(a) or _secs() > w.until:
				_release(w)
				w.state = "idle"
				return
			if w.position.distance_to(a.global_position) < 1.6 or _arrived(w):
				if w.position.distance_to(a.global_position) > 2.6: # it wandered off: after it again
					_go(w, a.global_position)
					return
				var secs := float(cfg("kid", "work_secs", 4.0))
				a.hold(secs + 1.0)
				w.settle_at(Vector3(w.position.x, 0, w.position.z))
				w.face_point(a.global_position, secs + 1.0)
				w.anim_override = "Work"
				w.state = "working"
				w.until = _secs() + secs
		"working":
			if _secs() < w.until:
				return
			w.anim_override = ""
			var a: Node3D = w.animal
			_release(w)
			if a and is_instance_valid(a) and _coat_ready(a):
				_shear(w, a)
			_carry_on(w)
		"carrying":
			if _arrived(w):
				var g := record(w.for_granny)
				if not g.is_empty():
					for f in w.carry:
						_add_yarn(g, str(f), int(w.carry[f]))
					_knit_all()
				else:
					for f in w.carry:
						Game.add_item(str(f), int(w.carry[f]))
				w.carry = {}
				w.for_granny = ""
				w.state = "returning"
				_go(w, _kid_spot(w))
		"returning":
			if _arrived(w) or w.position.distance_to(_kid_spot(w)) < 1.0:
				w.state = "idle"
				w.settle_at(w.position)


func _coat_ready(a: Node3D) -> bool:
	return a.is_woolly() if a.has_method("is_woolly") else a.has_fur()


func _shear(w, a: Node3D) -> void:
	if a.has_method("is_woolly"): # a farm sheep
		a.shear()
		w.carry["wool"] = int(w.carry.get("wool", 0)) + 2
	else:
		a.comb()
		var f: String = a.fibre()
		w.carry[f] = int(w.carry.get(f, 0)) + 1
		EmpireGoals.mark(a.species, "combed")


## Takes what it's carrying to the granny with the least wool who has room, or into Nora's basket.
func _carry_on(w) -> void:
	var cap := int(cfg("granny", "yarn_cap", 12))
	var best := {}
	for g in grannies():
		if has_needles(g) and int(g.get("wool", 0)) + int(w.carry.get("wool", 0)) <= cap and (best.is_empty() or int(g.get("wool", 0)) < int(best.get("wool", 0))):
			best = g
	if not best.is_empty() and int(best.get("nook", -1)) < nooks.size():
		var nook: Node3D = nooks[int(best["nook"])]
		w.for_granny = str(best["id"])
		w.state = "carrying"
		if _go(w, main._open_near(nook.global_position + nook.global_transform.basis.z * 1.5, 2.0)):
			return
	for f in w.carry:
		Game.add_item(str(f), int(w.carry[f]))
	main.hud.show_toast("%s put %s in your basket." % [w.title, ", ".join(w.carry.keys().map(func(f): return "%d %s" % [int(w.carry[f]), "wool" if f == "wool" else main.wildlife.item_name(f).to_lower()]))])
	w.carry = {}
	w.state = "returning"
	_go(w, _kid_spot(w))


# --- the shelters --------------------------------------------------------------------------------

## A clear 2.6 m square on the farm for a new shelter: open ground, out of the pens and the house,
## clear of her furniture and the other shelters, as near her biggest pen as there is.
func _nook_spot() -> Vector3:
	var lot: Rect2 = main.LOT
	var pen := _pen_rect()
	var c := pen.get_center()
	var best := Vector3.INF
	var best_d := INF
	var y := lot.position.y + 1.5
	while y < lot.end.y - 1.5:
		var x := lot.position.x + 1.5
		while x < lot.end.x - 1.5:
			var d := Vector2(x, y).distance_to(c)
			if d < best_d and _clear(Vector3(x, 0, y), pen):
				best = Vector3(x, 0, y)
				best_d = d
			x += 1.0
		y += 1.0
	return best if best != Vector3.INF else main._open_near(Vector3(c.x, 0, pen.end.y + 5.0), 6.0)


func _clear(p: Vector3, pen: Rect2) -> bool:
	var h := NOOK * 0.5 + 0.4
	var r := Rect2(p.x - h, p.z - h, 2.0 * h, 2.0 * h)
	for pr in (main.wildlife.pens() if main.wildlife else []) + [pen]:
		if (pr as Rect2).grow(1.0).intersects(r):
			return false
	if "house" in main and main.house is Rect2 and (main.house as Rect2).grow(1.5).intersects(r):
		return false
	for f in main.furniture:
		if is_instance_valid(f) and r.grow(0.6).has_point(Vector2(f.global_position.x, f.global_position.z)):
			return false
	for n in st()["nooks"]:
		if Vector2(float(n[0]), float(n[1])).distance_to(Vector2(p.x, p.z)) < NOOK + 1.2:
			return false
	var fz := r.position.y
	while fz <= r.end.y:
		var fx := r.position.x
		while fx <= r.end.x:
			if not main._walkable(main._cell(Vector3(fx, 0, fz))):
				return false
			fx += 0.5
		fz += 0.5
	return true


func _seat_at(i: int) -> Vector3:
	var n: Node3D = nooks[i]
	return n.global_position + Vector3(0, SEAT_Y, 0) + n.global_transform.basis.z * 0.05


func _seat(w) -> void:
	var g := record(w.vid)
	var i := int(g.get("nook", -1))
	if i < 0 or i >= nooks.size():
		return
	var n: Node3D = nooks[i]
	w.settle_at(_seat_at(i))
	w.rotation.y = n.rotation.y
	w.rest_yaw = n.rotation.y
	w.state = "seated"
	w.anim_override = "SitKnit" if not (g.get("knit", {}) as Dictionary).is_empty() else "SitIdle"


func _physics_process(_delta: float) -> void:
	for id in people:
		var w = people[id]
		if w.hired and w.kind == "granny" and w.state == "to_nook" and _arrived_xz(w, _home_of(id)):
			_seat(w)


func _arrived_xz(w, p: Vector3) -> bool:
	return Vector2(w.position.x - p.x, w.position.z - p.z).length() < 0.4


## The shelter: four oak posts, a shingled roof, Gran's kind of rocking chair facing out, a basket of yarn
## and a pair of needles. A STAND-IN built from plain shapes round the real chair (docs/DIRECTION.md
## "Models still needed"). Hers, kept in her save (never data/world_layout.json), like her bonfires.
func _build_nook(i: int, at: Array) -> Node3D:
	var n := Nook.new()
	n.crew = self
	n.index = i
	n.name = "KnitNook%d" % i
	main.add_child(n)
	n.global_position = Vector3(float(at[0]), 0, float(at[1]))
	n.rotation.y = float(at[2]) if at.size() > 2 else 0.0
	var oak := Color(0.45, 0.31, 0.2)
	var h := NOOK * 0.5 - 0.1
	for px in [-h, h]:
		for pz in [-h, h]:
			Catalog.box(n, Vector3(0.12, 2.3, 0.12), Vector3(px, 1.15, pz), oak)
	Catalog.box(n, Vector3(NOOK + 0.1, 0.12, 0.14), Vector3(0, 2.28, -h), oak)
	Catalog.box(n, Vector3(NOOK + 0.1, 0.12, 0.14), Vector3(0, 2.28, h), oak)
	var shingle := Color(0.36, 0.22, 0.17)
	for s in [-1.0, 1.0]: # a gable roof, its ridge running front to back
		Catalog.box(n, Vector3(NOOK * 0.62, 0.07, NOOK + 0.5), Vector3(s * NOOK * 0.26, 2.62, 0), shingle, Vector3(0, 0, -s * 28.0))
	Catalog.box(n, Vector3(NOOK - 0.2, 0.04, NOOK - 0.2), Vector3(0, 0.02, 0), Color(0.55, 0.42, 0.3)) # a board floor
	var chair := Catalog.model("res://assets/props/rocking_chair.glb", n)
	if chair == null:
		Catalog.box(n, Vector3(0.6, 0.45, 0.6), Vector3(0, 0.22, 0), oak)
	var basket := Catalog.cyl(n, 0.2, 0.16, 0.22, Vector3(0.75, 0.11, 0.35), Color(0.62, 0.48, 0.28))
	basket.name = "Basket"
	for b in [[0.7, 0.29, 0.3, Color(0.93, 0.9, 0.84)], [0.82, 0.29, 0.4, Color(0.72, 0.22, 0.2)], [0.75, 0.33, 0.28, Color(0.42, 0.55, 0.7)]]:
		Catalog.ball(n, 0.09, Vector3(b[0], b[1], b[2]), b[3])
	for s2 in [-1.0, 1.0]: # the needles, standing in the basket
		Catalog.cyl(n, 0.008, 0.008, 0.42, Vector3(0.75 + s2 * 0.04, 0.4, 0.38), Color(0.8, 0.7, 0.5), Vector3(0, 0, s2 * 12.0), 6)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(NOOK, 2.4, NOOK)
	cs.shape = bs
	cs.position.y = 1.2
	body.add_child(cs)
	body.set_meta("target", n)
	n.add_child(body)
	return n


## Everything off (a new game, a check putting things back): frees the nodes; the state stays in the flags.
func clear() -> void:
	for id in people:
		if is_instance_valid(people[id]):
			people[id].queue_free()
	people.clear()
	for n in nooks:
		if is_instance_valid(n):
			n.queue_free()
	nooks.clear()
	_claimed.clear()
