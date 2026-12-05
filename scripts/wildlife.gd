extends Node3D
## The wild animals and birds round the farm (data/wildlife.json).
##
## Animals come in six tiers, Common to Mythic, and above them Fabled: the one cashmere goat (Alex,
## 2026-12-01), which grazes a circle in the downs only for a few hours round dawn (goat_area(),
## goat_hours(); the giant, scripts/giant.gd, sells both) and bolts when she comes near at any pace.
## Below that, The commoner the animal, the more of them there
## are and the nearer the farm they live: wild sheep and rabbits in the fields by the house, foxes
## and raccoons in the woods and at the edge of town, beavers and mink in the swamp, coyotes in the
## low foothills, sables in the far east meadows, lynxes higher in the foothills, and one wild
## chinchilla up by the mountains. Walk up to one quietly and she can comb a little fibre from its
## coat (scripts/wild_animal.gd); run at it, or let the dog charge, and it bolts.
##
## A fibre's tier sets the least a sweater knitted with it can be: the chair's "Knit with ..." rows
## take two wool and one fibre (knit_floor in the data). Fibres ship from the mailbox.
##
## Birds peck about in small flocks and fly off when she or the dog comes near (scripts/bird.gd).
##
## Catching (Alex, 2026-11-15: the game's core loop): play the dog (Tab) and bark (right click). A bark
## frightens every wild animal within BARK_RANGE: each has a fright meter, and the rarer it is the
## more barks fill it (`barks` in the data); it bolts, so he has to keep after it, and it calms
## down if he lets up. At full fright it gives in and follows the dog, up to max_herd() at a time:
## `herd_per_dog` (two) for each dog she owns (Alex, 2026-11-24; her first, and the pack she buys
## from Lars in Act 2, kennel.gd), so one dog herds 2 and twelve herd 24. Each pack dog near the
## dog she plays barks when he does, and frightens what's round it (barked(at, power)). He brings them to a pen and they move in for good (Game.flags["penned"]). Only the player
## herds (Alex, 2026-11-16): the dog never rounds anything up by himself.
## A pen holds `pen_size` (four) animals, her sheep included, and she can build as many pens as
## she likes (homestead.gd's fences; every closed patch with a gate is one); Lars's barn adds
## `barn_stalls` while its rent is paid. A caught animal's place in the wild is empty for its
## tier's `respawn_days` (Game.flags["wild_gone"]), then another turns up there.
##
## Everything is placed with a fixed seed, so the world is the same every game. Animals and flocks
## beyond CULL metres of her and of the camera are hidden and stop thinking.

const Data = preload("res://scripts/data.gd")
const WildAnimal = preload("res://scripts/wild_animal.gd")
const Bird = preload("res://scripts/bird.gd")
const Crabs = preload("res://scripts/crabs.gd")
const Hud = preload("res://scripts/hud.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Tiers = preload("res://scripts/tiers.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Stars = preload("res://scripts/stars.gd")
const CULL := 60.0
const SEED := 20261114
const BARK_RANGE := 8.0 # a bark frightens the wild animals this close
const BARK_NEAR := 3.5 # full effect inside this; it falls to BARK_FAR_GAIN of that at BARK_RANGE
const BARK_FAR_GAIN := 0.45

var main: Node # main.gd
var data: Dictionary = {}
var animals: Array = [] # wild_animal.gd nodes
var flocks: Array = [] # bird.gd nodes
var crabs: Array = [] # crabs.gd groups on the beach
var built := false
var _said_t := 0.0 # seconds before "he can only herd so many" may be said again
var _cull_t := 0.0
var _label_t := 0.0
var _pen_labels: Array = [] # Label3D over each pen: "3/5", red when full (_update_pen_labels)
var _spots := {} # wild animal key -> [species, n, where it was placed], to put another there later


func _ready() -> void:
	name = "Wildlife"
	data = Data.load_json("wildlife")
	for id in fibres():
		var f: Dictionary = fibres()[id]
		Hud.Slot.extra[id] = [str(f.get("name", id)), Color.html(str(f.get("color", "#a08060")))]


func fibres() -> Dictionary:
	return data.get("fibres", {})


func fibre_info(id: String) -> Dictionary:
	return fibres().get(id, {})


func is_fibre(id: String) -> bool:
	return fibres().has(id)


func item_name(id: String) -> String:
	return str(fibre_info(id).get("name", Hud.Slot.item_name(id)))


func tier_name(t: String) -> String:
	return str((data.get("tier_names", {}) as Dictionary).get(t, t.capitalize()))


func tier_rank(t: String) -> int:
	return (data.get("tiers", []) as Array).find(t)


## The rects an animal wanders: its habitats, or for one with a grazing circle ("graze", the
## cashmere goat) the square inside that circle.
func rects_for(info: Dictionary) -> Array:
	var g: Variant = info.get("graze", null)
	if g is Dictionary:
		var r := float((g as Dictionary).get("r", 10.0)) * 0.7
		return [Rect2(float(g.get("x", 0.0)) - r, float(g.get("z", 0.0)) - r, 2.0 * r, 2.0 * r)]
	var rects: Array = []
	for h in info.get("habitats", []):
		rects.append(habitat(str(h)))
	return rects


func habitat(id: String) -> Rect2:
	var a: Array = (data.get("habitats", {}) as Dictionary).get(id, [0, 0, 1, 1])
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))


## Places every animal and flock. The same seed puts them in the same places every game.
func build() -> void:
	clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var species: Dictionary = data.get("animals", {})
	for id in species:
		var info: Dictionary = species[id]
		var rects: Array = rects_for(info)
		var herd := maxi(1, int(info.get("herd", 1)))
		var centre := Vector3.ZERO
		for n in int(info.get("count", 1)):
			var p: Vector3
			if n % herd == 0 or herd == 1: # a new herd (or a loner) somewhere in its habitats
				centre = _open_spot(rng, rects[floori(float(n) / herd) % rects.size()] if not rects.is_empty() else Rect2(0, 0, 10, 10))
				p = centre
			else: # the rest of a herd graze close by
				var near := Rect2(centre.x - 3.0, centre.z - 3.0, 6.0, 6.0)
				p = _open_spot(rng, near, centre)
				var hr: Rect2 = rects[floori(float(n) / herd) % rects.size()] if not rects.is_empty() else near
				if not hr.grow(0.5).has_point(Vector2(p.x, p.z)): # a herd by its habitat's edge: keep it inside
					p = _open_spot(rng, near.intersection(hr), centre)
			_spots["%s_%d" % [id, n]] = [str(id), n, p]
			if _gone("%s_%d" % [id, n]):
				continue # caught, and nothing has taken its place yet
			_spawn(str(id), n, p)
	for e in penned_list(): # the ones in her pens
		_spawn_penned(e)
	_assign_pens()
	var birds: Dictionary = data.get("birds", {})
	for id in birds:
		var info: Dictionary = birds[id]
		var i := 0
		for f in info.get("flocks", []):
			var zone := habitat(str(f[0]))
			var b := Bird.new()
			b.setup(main, self, str(id), i, info, zone, int(f[1]), _open_spot(rng, zone))
			add_child(b)
			flocks.append(b)
			i += 1
	var cr: Dictionary = data.get("crabs", {}) # shore crabs on the beach (crabs.gd)
	var ci := 0
	for g in cr.get("groups", []):
		var zone := habitat(str(g[0]))
		var c := Crabs.new()
		c.setup(main, self, ci, zone, int(g[1]), _open_spot(rng, zone), float(cr.get("flush", 3.0)))
		add_child(c)
		crabs.append(c)
		ci += 1
	built = true
	_cull(true)


func _spawn(id: String, n: int, p: Vector3) -> Node3D:
	var info: Dictionary = data.get("animals", {}).get(id, {})
	var rects: Array = rects_for(info)
	var a := WildAnimal.new()
	a.setup(main, self, id, n, info, rects)
	a.stars = stars_for(a.key)
	a.position = p
	add_child(a)
	animals.append(a)
	return a


func clear() -> void:
	for n in animals + flocks + crabs:
		if is_instance_valid(n):
			n.queue_free()
	animals = []
	flocks = []
	crabs = []
	_spots = {}
	built = false


## The stars of the wild animal at this place (stars.gd): rolled from the world's seed, its key and
## the day the last one there was caught, so the world's animals are the same every game, a reload
## changes nothing, and the one that turns up after a catch is another animal with its own roll.
## Never drawn from build()'s own rng: that would move every animal.
func stars_for(key: String) -> int:
	var gone: Dictionary = Game.flag("wild_gone", {})
	return Stars.roll("%d:%s:%d" % [SEED, key, int(gone.get(key, 0))])


## A walkable spot in the rect (or `fallback` if none turns up).
func _open_spot(rng: RandomNumberGenerator, r: Rect2, fallback := Vector3.INF) -> Vector3:
	for i in 40:
		var p := Vector3(rng.randf_range(r.position.x, r.end.x), 0.0, rng.randf_range(r.position.y, r.end.y))
		if main._walkable(main._cell(p)):
			return p
	return fallback if fallback != Vector3.INF else Vector3(r.get_center().x, 0.0, r.get_center().y)


func _process(delta: float) -> void:
	_label_t -= delta
	if _label_t <= 0.0:
		_label_t = 0.25
		_update_pen_labels()
	if not built:
		return
	_said_t = maxf(0.0, _said_t - delta)
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.4
		_cull(false)
		_update_home()


## Shows and wakes what is within CULL of her or of the camera; hides and stills the rest.
func _cull(force: bool) -> void:
	var eyes: Array = []
	if main.player:
		eyes.append(main.player.global_position)
	var cam := get_viewport().get_camera_3d()
	if cam:
		eyes.append(cam.global_position)
	for n in animals + flocks + crabs:
		if not is_instance_valid(n):
			continue
		var near: bool = n.get("caught") == true or n.get("penned") == true # hers: never asleep
		if near and not force and (n as Node3D).visible:
			continue
		for e in eyes:
			var d := Vector2((n as Node3D).global_position.x - e.x, (n as Node3D).global_position.z - e.z).length()
			if near or d < CULL:
				near = true
				break
		if near and not _about_now(n):
			near = false
		if force or near != (n as Node3D).visible:
			(n as Node3D).visible = near
			n.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED


## False for the cashmere goat outside its hours: it isn't there (hidden, still, and no bark reaches
## it). One being chased when its hours end stays until the dog lets it calm down. Back in hours, it
## is where it grazes again.
func _about_now(n: Node) -> bool:
	if not (n is WildAnimal) or not (n.info as Dictionary).has("graze") or n.caught or n.penned:
		return true
	if goat_out():
		if not n.visible and _spots.has(n.key) and not _in_area(n.global_position):
			n.position = _spots[n.key][2] # it comes out where it grazes
		return true
	return n.visible and float(n.fright) > 0.0


func _in_area(p: Vector3) -> bool:
	var g := goat_area()
	return Vector2(p.x - float(g.get("x", 0.0)), p.z - float(g.get("z", 0.0))).length() <= float(g.get("r", 10.0))


# --- the cashmere goat (Alex, 2026-12-01; the contract with the giant: side-session notes) ------

static func _goat_info() -> Dictionary:
	return (Data.load_json("wildlife").get("animals", {}) as Dictionary).get("cashmere_goat", {})


## Its grazing circle: {"x", "z", "r", "land"} from the data, so moving it there moves the giant's
## gold circle on the minimap too.
static func goat_area() -> Dictionary:
	var g: Variant = _goat_info().get("graze", {})
	return (g as Dictionary).duplicate() if g is Dictionary else {}


## The general time it comes out ("dawn"), what the giant says first.
static func goat_time() -> String:
	return str(_goat_info().get("time_of_day", "dawn"))


## Vector2i(from hour, to hour) on game day `day`: worked out from the day's number like the
## weather (weather.gd spells()), so the same day always gives the same hours.
static func goat_hours(day: int) -> Vector2i:
	var h: Dictionary = _goat_info().get("hours", {})
	var from: Array = h.get("from", [5, 7])
	var length: Array = h.get("length", [2, 3])
	var rng := RandomNumberGenerator.new()
	rng.seed = 6151 * day + 49157
	var a := rng.randi_range(int(from[0]), int(from[1]))
	return Vector2i(a, mini(24, a + rng.randi_range(int(length[0]), int(length[1]))))


## Whether the goat is out grazing now (today's hours, by Game.hour). `goat_force` (the check)
## holds it out (1) or in (0) whatever the hour.
static func goat_out() -> bool:
	if Game.flags.has("goat_force"):
		return int(Game.flags["goat_force"]) == 1
	var hrs := goat_hours(Game.day)
	return Game.hour >= float(hrs.x) and Game.hour < float(hrs.y)


# --- catching them for the pen ---------------------------------------------------------------

func _tier_value(a: Node3D, table: String, fallback: float) -> float:
	return float((data.get(table, {}) as Dictionary).get(a.tier(), fallback))


## Barks at close range that fill its fright meter: the rarer, the more.
func barks_for(a: Node3D) -> float:
	return maxf(1.0, _tier_value(a, "barks", 3.0))


## How many can follow the dogs at once: `herd_per_dog` for each dog she owns (kennel.gd).
func max_herd() -> int:
	var dogs: int = main.kennel.count() if main and main.kennel else 1
	return int(data.get("herd_per_dog", 2)) * dogs


## The daily catch limit (Alex, 2026-12-02: "restrictions on animals collected each day to prevent
## spamming collection. Maybe 3 per day to start, scales as game goes on"): `catch_per_day` in the
## data by act, and `catch_per_extra_dog` more for each dog past her first. An animal counts the
## moment it gives in and follows the dog (frightened()), so a herd can never grow past the day's
## allowance and one let go on the way home still counts. Kept in Game.flags["catches"]
## ({"day", "n"}), read against Game.day, so a new morning (sleep, a bonfire's night, a load) starts at 0.
func catch_limit() -> int:
	var by: Array = data.get("catch_per_day", [3]) as Array
	var n: int = int(by[clampi(Game.act - 1, 0, by.size() - 1)]) if not by.is_empty() else 3
	var dogs: int = main.kennel.count() if main and main.kennel else 1
	return n + int(data.get("catch_per_extra_dog", 0)) * maxi(0, dogs - 1)


func caught_today() -> int:
	var c: Variant = Game.flag("catches", {})
	if not (c is Dictionary) or int((c as Dictionary).get("day", -1)) != Game.day:
		return 0
	return int((c as Dictionary).get("n", 0))


func _count_catch() -> void:
	Game.flags["catches"] = {"day": Game.day, "n": caught_today() + 1}


## What the meter and the toast say once the day's allowance is used ("" while there's room).
func catch_full_text() -> String:
	if caught_today() < catch_limit():
		return ""
	return "Enough for today: %d of %d caught" % [caught_today(), catch_limit()]


func penned_list() -> Array:
	var l: Variant = Game.flag("penned", [])
	return l if l is Array else []


func penned() -> Array:
	return animals.filter(func(a): return is_instance_valid(a) and a.penned)


var _follow_n := 0 # counts animals giving in: their order in the line behind the dog


func following() -> Array:
	return animals.filter(func(a): return is_instance_valid(a) and a.caught)


## The one a following animal walks behind: the animal that gave in just before it, or the dog
## (single file, Alex 2026-12-05). Null if it isn't following.
func follow_ahead(a: Node3D) -> Node3D:
	var chain := following()
	chain.sort_custom(func(x, y): return int(x.follow_seq) < int(y.follow_seq))
	var at := chain.find(a)
	if at < 0:
		return null
	return chain[at - 1] if at > 0 else leader()


## Who the caught ones follow: the dog, or Nora if he isn't about.
func leader() -> Node3D:
	return main.dog if main.dog and main.dog.visible else main.player


## Her pens, the biggest first: every closed, gated patch of fence on the farm (homestead.gd), or
## the old pen on a farm that never had Act 1. None on the story farm before she builds one.
func pens() -> Array:
	var hs = main.homestead
	if hs and not hs.pens.is_empty():
		return hs.pens
	if hs and hs.story_farm():
		return []
	return [main.pen_rect.grow(-0.6)]


## The first pen: where her sheep live.
func pen() -> Rect2:
	var all := pens()
	return all[0] if not all.is_empty() else Rect2()


func pen_size() -> int:
	return maxi(1, int(data.get("pen_size", 4)))


## How many one pen holds (Alex, 2026-12-05): any closed shape with a gate is a pen; it holds its fence
## edges used (panels and the gate) divided by `pen_fence_per_place`, never more than its 1 m cells
## (homestead._pen_cap()). A rect that isn't one of the farm's pens is read as a plain rectangle.
func pen_places(r: Rect2) -> int:
	var hs = main.homestead
	if hs != null and hs.pen_caps.size() == hs.pens.size():
		var at: int = hs.pens.find(r)
		if at >= 0:
			return int(hs.pen_caps[at])
	# a pen's rect is its cells inset 0.45 m from the fence, so count whole cells
	var w := ceili(r.size.x - 0.01)
	var h := ceili(r.size.y - 0.01)
	var per := maxi(1, int(data.get("pen_fence_per_place", 4)))
	return maxi(int(data.get("pen_min", 1)), mini(int(2 * (w + h) / per), w * h))


## How many animals she can keep, her sheep included: each pen's `pen_places()`, and `barn_stalls`
## more in Lars's barn while its rent is paid up (homestead.gd).
func pen_capacity() -> int:
	var n := 0
	for r in pens():
		n += pen_places(r as Rect2)
	if n > 0 and stalls_rented():
		n += int(data.get("barn_stalls", 4))
	return n


## True while she rents Lars's barn and owes him nothing.
func stalls_rented() -> bool:
	var hs = main.homestead
	return hs != null and hs.barn_rent_on() and hs.barn_rent_owed() <= 0


## Places left in the pens themselves, counting the animals already on their way home. Lars's barn
## stalls are not counted (Alex, 2026-12-05: a pen never holds more than it says): nothing new is
## brought in over a pen's limit, so a pen never reads 6/4.
func pen_room() -> int:
	var n := 0
	for r in pens():
		n += pen_places(r as Rect2)
	return n - Game.sheep_count - penned_list().size() - following().size()


## What the pens themselves hold, without the barn's stalls.
func _pen_total() -> int:
	var n := 0
	for r in pens():
		n += pen_places(r as Rect2)
	return n


## Places left in pen `i` (pens() order): its capacity less its sheep and the animals living in it.
func pen_free(i: int) -> int:
	var all := pens()
	if i < 0 or i >= all.size():
		return 0
	return pen_places(all[i] as Rect2) - int(pen_counts()[i])


## Why this one can't be caught now ("" if it can).
func round_up_problem(a: Node3D) -> String:
	var d = main.dog
	if d == null or not d.visible:
		return "the dog isn't with you"
	if pens().is_empty():
		return "build a pen first"
	if pen_room() <= 0:
		return "the pens are full"
	if following().size() >= max_herd():
		return "he can only herd %d at a time" % max_herd()
	if catch_full_text() != "":
		return catch_full_text().to_lower()
	return ""


## A dog barked at `at` (main.dog_bark, and each pack dog near him, kennel.barked): every wild
## animal near enough takes fright and bolts, and one whose meter fills gives in and follows him.
## With max_herd() behind him already, or the pens full, they only bolt. `power` is that dog's
## scarf (dog.bark_power()); below 0, the dog she plays. Returns how many it reached.
func barked(at: Vector3, power: float = -1.0) -> int:
	var reached := 0
	var blocked := ""
	for a in animals:
		if not is_instance_valid(a) or a.caught or a.penned or not a.visible:
			continue
		var d := _flat(at, a.global_position)
		if d > BARK_RANGE:
			continue
		reached += 1
		a.hold(0.0)
		a.scare(at)
		if pens().is_empty():
			blocked = "Build a pen first: there's nowhere to keep it."
		elif pen_room() <= 0:
			blocked = "Your pens are full. Build another pen to keep more animals."
		elif following().size() >= max_herd():
			blocked = "He can only herd %d at a time. Take these home first." % max_herd()
		elif catch_full_text() != "":
			blocked = "%s. The next one can be caught tomorrow." % catch_full_text()
			a.refusal = catch_full_text()
			a.frighten(0.25) # it still takes fright and bolts, but never fills: nothing gives in
			if a.fright > 0.9:
				a.fright = 0.9
				a._full_t = 0.0
				a._show_meter()
		else:
			var near := lerpf(1.0, BARK_FAR_GAIN, smoothstep(BARK_NEAR, BARK_RANGE, d))
			var pw: float = power if power >= 0.0 else (main.dog.bark_power() if main and main.dog else 1.0) # his knitted scarf (scarves.gd)
			if a.frighten(near * pw / barks_for(a) + 0.0001):
				frightened(a)
	if blocked != "" and _said_t <= 0.0 and not (main.wolves and main.wolves.active()): # not over the wolves' warning
		_said_t = 6.0
		main.hud.show_toast(blocked)
	return reached


## Its fright meter is full: it gives in and follows the dog home.
func frightened(a: Node3D) -> void:
	a.caught = true
	_follow_n += 1
	a.follow_seq = _follow_n
	_count_catch()
	EmpireGoals.mark(a.species, "caught") # the Field Guide and the goal list
	a.fleeing = 0.0
	a.fright = 0.0
	a._show_meter()
	Game.add_need("happiness", 6.0)
	var n := following().size()
	main.hud.show_toast("The %s gives in and falls in behind the dog. Lead it home to a pen.  (%d of %d; %d of %d caught today)" % [str(a.info.get("name", a.species)).to_lower(), n, max_herd(), caught_today(), catch_limit()])


## Twice a second: an animal following the dog moves in once he has brought it to a pen, and the
## penned ones keep to their pens wherever those stand now.
func _update_home() -> void:
	_assign_pens()
	var all := pens()
	if all.is_empty():
		return
	if main.dog and main.dog.visible and str(main.dog.get("home_state")) != "":
		return # sent home by himself (main.send_dog_home): they wait with him until she's there to pen them
	var lead: Vector3 = leader().position
	var lead2 := Vector2(lead.x, lead.z)
	for a in following():
		var at := Vector2(a.position.x, a.position.z)
		# the pens he has brought it to, nearest to him first (Alex, 2026-12-05: it goes into THAT pen)
		var near: Array = []
		for i in all.size():
			var r: Rect2 = all[i]
			if r.grow(2.0).has_point(at) or (r.grow(3.5).has_point(lead2) and _flat(a.position, lead) < 7.0):
				near.append(i)
		if near.is_empty():
			continue
		near.sort_custom(func(x, y): return lead2.distance_to((all[x] as Rect2).get_center()) < lead2.distance_to((all[y] as Rect2).get_center()))
		var put := false
		for i in near:
			if pen_free(int(i)) > 0:
				pen_it(a, int(i))
				put = true
				break
		if not put and _said_t <= 0.0: # full: the herd waits with the dog, never pushed in over the limit
			_said_t = 6.0
			main.hud.show_toast("That pen is full. The herd waits with the dog: lead them to a pen with room.")


## Which pen each of her animals lives in: the sheep fill the first pen, then the caught ones take
## the free places pen by pen in the order she caught them; any beyond the pens (Lars's stalls)
## stay in the first. One whose pen changed is put in its new one.
func _assign_pens() -> void:
	var all := pens()
	if all.is_empty():
		return
	var hs = main.homestead
	var homes: bool = hs != null and hs.pens == all and hs.pen_comps.size() == all.size()
	var free: Array = []
	for i in all.size():
		free.append(pen_places(all[i] as Rect2) - (Game.sheep_count if i == 0 else 0))
	var where := {} # animal -> pen index
	var rest: Array = []
	# each keeps the pen it was brought to (pen_cell, kept in the save) while that pen stands and has room
	for a in penned():
		var k := -1
		if homes and a.pen_cell != Vector2i(-99999, -99999):
			k = hs.pen_at_cell(a.pen_cell)
		if k >= 0 and int(free[k]) > 0:
			free[k] = int(free[k]) - 1
			where[a] = k
		else:
			rest.append(a)
	for a in rest:
		var k := 0 # one over every limit (a save from before pens were capped) stays in the first
		for i in all.size():
			if int(free[i]) > 0:
				k = i
				break
		free[k] = int(free[k]) - 1
		where[a] = k
	for a in where:
		var k: int = where[a]
		var r: Rect2 = (all[k] as Rect2)
		if homes:
			var cell: Vector2i = (hs.pen_comps[k] as Dictionary).keys()[0]
			if a.pen_cell != cell and hs.pen_at_cell(a.pen_cell) != k:
				a.pen_cell = cell
				_save_pen_cell(a)
		if a.habitats.is_empty() or (a.habitats[0] as Rect2) != r:
			a.habitats = [r]
			# a spot it was walking to in its old pen is dropped: walked to in a straight line it took
			# the animal through the fence into the other pen and back (Alex, 2026-12-02)
			a.new_pen()
			if not r.grow(0.3).has_point(Vector2(a.position.x, a.position.z)):
				a.position = _pen_spot(r)


## Its pen's cell goes in its entry on her list, so a save and a load keep it in the pen it was put in.
func _save_pen_cell(a: Node3D) -> void:
	var list := penned_list().duplicate(true)
	for e in list:
		if str((e as Dictionary).get("key", "")) == str(a.key):
			(e as Dictionary)["pen"] = "%d,%d" % [a.pen_cell.x, a.pen_cell.y]
			Game.set_flag("penned", list)
			return


## It moves into a pen for good.
func pen_it(a: Node3D, pen_index := -1) -> void:
	var gone: Dictionary = (Game.flag("wild_gone", {}) as Dictionary).duplicate()
	gone[a.key] = Game.day
	Game.set_flag("wild_gone", gone)
	var n := int(Game.flag("pen_n", 0)) + 1
	Game.set_flag("pen_n", n)
	var entry := {"species": a.species, "key": "pen_%s_%d" % [a.species, n], "stars": int(a.stars)}
	var hs = main.homestead
	var brought: bool = pen_index >= 0 and hs != null and hs.pens == pens() and pen_index < hs.pen_comps.size()
	if brought: # the pen he brought it to goes in its entry too, so a save keeps it there
		var cell: Vector2i = (hs.pen_comps[pen_index] as Dictionary).keys()[0]
		entry["pen"] = "%d,%d" % [cell.x, cell.y]
		a.pen_cell = cell
	var list := penned_list().duplicate()
	list.append(entry)
	Game.set_flag("penned", list)
	a.make_penned(str(entry["key"]), Rect2())
	a.habitats = []
	_assign_pens() # puts it in the pen it was brought to, else the first with a free place
	Game.add_need("happiness", 12.0)
	var fname := item_name(a.fibre())
	main.hud.show_toast("%s%s is in your pen! Shear it for %s whenever its coat has grown back.  (%d of %d places taken)" % [
		str(a.info.get("name", a.species)), ("  " + Stars.text(a.stars)) if Stars.on else "", fname, _pen_total() - pen_room(), _pen_total()])
	main.story.trigger("event", "animal_penned")


func _pen_spot(r: Rect2) -> Vector3:
	for i in 30:
		var p := Vector3(randf_range(r.position.x, r.end.x), 0.0, randf_range(r.position.y, r.end.y))
		if main._walkable(main._cell(p)):
			return p
	return Vector3(r.get_center().x, 0.0, r.get_center().y)


func _spawn_penned(entry: Dictionary) -> Node3D:
	var id := str(entry.get("species", ""))
	if not (data.get("animals", {}) as Dictionary).has(id):
		return null
	var a := _spawn(id, 0, _pen_spot(pen()))
	a.make_penned(str(entry.get("key", "pen_" + id)), Rect2())
	if Stars.on and int(entry.get("stars", 0)) < 1: # penned before animals had stars: rolled once from its pen key, then kept
		entry["stars"] = Stars.roll("%d:%s" % [SEED, str(entry.get("key", id))])
	a.stars = clampi(int(entry.get("stars", 1)), 1, Stars.MAX)
	a.habitats = []
	var pc := str(entry.get("pen", ""))
	if pc != "":
		a.pen_cell = Vector2i(int(pc.get_slice(",", 0)), int(pc.get_slice(",", 1)))
	return a


## She opens the gate for it: it leaves the pen list and goes.
func set_free(a: Node3D) -> void:
	var list := penned_list().filter(func(e): return str((e as Dictionary).get("key", "")) != a.key)
	Game.set_flag("penned", list)
	animals.erase(a)
	a.queue_free()
	main.hud.show_toast("You let the %s go. It's off back to the wild." % str(a.info.get("name", a.species)).to_lower())


## True while a caught animal's place in the wild is still empty.
func _gone(key: String) -> bool:
	var gone: Dictionary = Game.flag("wild_gone", {})
	if not gone.has(key):
		return false
	var id: String = str(_spots[key][0]) if _spots.has(key) else key.get_slice("_", 0)
	var tier := str((data.get("animals", {}) as Dictionary).get(id, {}).get("tier", "common"))
	var days := int((data.get("respawn_days", {}) as Dictionary).get(tier, 3))
	return Game.day - int(gone[key]) < days


## Every morning: another animal turns up where one was caught, once its tier's days have passed.
func restock() -> void:
	if not built:
		return
	var here := {}
	for a in animals:
		if is_instance_valid(a) and not a.penned:
			here[a.key] = true
	for key in _spots:
		if here.has(key) or _gone(key):
			continue
		var sp: Array = _spots[key]
		_spawn(str(sp[0]), int(sp[1]), sp[2])
	_cull(true)


# --- what scares them -------------------------------------------------------------------------

## Where the thing scaring this animal is, or null: Nora running at it inside its shy distance, or
## the dog charging (galloping, or sent by the player) inside it. Walking up, she can come close.
func threat_to(a: Node3D) -> Variant:
	var shy := float(a.info.get("shy", 5.0))
	var p = main.player
	var wary := float(a.info.get("wary", 0.0)) # the goat: she can't walk up to it at all
	if p and wary > 0.0 and not (main.dog and main.dog.controlled) and _flat(p.global_position, a.global_position) < wary:
		return p.global_position
	if p and p.running and p.speed > p.walk_speed + 0.3 and _flat(p.global_position, a.global_position) < shy:
		return p.global_position
	var d = main.dog
	if d and d.visible and (d.controlled or d.speed > 2.2) and _flat(d.global_position, a.global_position) < shy:
		return d.global_position
	return null


## Whether something is close enough to put the birds up: Nora at any pace, or the dog.
func flusher(at: Vector3, radius: float) -> Variant:
	var p = main.player
	if p and _flat(p.global_position, at) < radius:
		return p.global_position
	var d = main.dog
	if d and d.visible and _flat(d.global_position, at) < radius * (1.3 if d.speed > 2.2 else 1.0):
		return d.global_position
	return null


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- combing, knitting, shipping ----------------------------------------------------------------

## The comb is done: a fibre for her bag, and its coat starts growing back.
func combed(a: Node3D) -> void:
	if not a.penned or not a.has_fur(): # Alex, 2026-12-05: only a penned animal is shorn, never one in the wild
		return
	a.comb()
	a.hold(1.5)
	var f: String = a.fibre()
	Game.add_starred(f, 1, a.stars) # its stars go with the fibre (stars.gd)
	EmpireGoals.mark(a.species, "combed") # the Field Guide and the goal list
	Game.add_need("happiness", 4.0)
	Game.add_need("fitness", 1.0)
	var t := tier_name(a.tier())
	main.hud.show_toast("+1 %s  (%s%s)" % [item_name(f), t, (" · " + Stars.text(a.stars)) if Stars.on else ""])
	if f == "wool":
		main._story_event_soon("sheared") # Act 1: a wild sheep shorn counts for Rowan's third task


func watch_line(a: Node3D) -> String:
	match str(a.species):
		"sheep": return "A wild ewe, shaggy from the hills. She chews and watches you right back."
		"rabbit": return "Its nose never stops twitching."
		"fox": return "It sits with its tail round its feet, watching you sideways."
		"raccoon": return "It turns something over in its little hands, very seriously."
		"beaver": return "It slaps the mud with its tail and goes on chewing."
		"mink": return "Sleek and quick. It's gone the moment you blink, then back again."
		"coyote": return "It tilts its head at you, ears high."
		"sable": return "A rare sable. Its coat shines gold where the light catches it."
		"lynx": return "The lynx looks at you for a long moment, then yawns."
		"chinchilla": return "A wild chinchilla. People say you see one once in a lifetime."
	return "You watch it for a while."


## The chair's old extra rows (the autotest's): knit with two wool and one wild fibre, a sweater
## likely of that fibre's tier (knit_craft.gd). Only fibres she has show.
func knit_rows() -> Array:
	var rows: Array = []
	for id in fibres():
		if Game.count(id) <= 0:
			continue
		var st := Game.best_stars(id) # her best-starred unit goes in (stars.gd)
		rows.append(main._act("knit_fibre:" + id, "Knit with %s…  (2 lamb wool + 1%s · likely %s)" % [item_name(id), (" " + Stars.text(st)) if st >= 2 else "", Tiers.name_of(Tiers.of_fibre(id))], Game.has_item("wool", 2)))
	return rows


func knit_floor(id: String) -> int:
	return clampi(int(fibre_info(id).get("knit_floor", 1)), 1, 5)


func fibre_count() -> int:
	var n := 0
	for id in fibres():
		n += Game.count(id)
	return n


## How many live in each pen now, in pens() order: her sheep in the first, each penned animal in
## the pen it was put in (_assign_pens), any it couldn't place in the first.
func pen_counts() -> Array:
	var all := pens()
	var counts: Array = []
	for i in all.size():
		counts.append(Game.sheep_count if i == 0 else 0)
	if all.is_empty():
		return counts
	var placed := 0
	for a in penned():
		var k := 0
		if not a.habitats.is_empty():
			var at: int = all.find(a.habitats[0])
			k = maxi(0, at)
		counts[k] = int(counts[k]) + 1
		placed += 1
	# penned on her list but not built as nodes (the wildlife not built, a far load): the first pen
	counts[0] = int(counts[0]) + maxi(0, penned_list().size() - placed)
	return counts


## A small "3/5" over the middle of each pen (Alex, 2026-12-02), white, red when full. Hidden in
## a story scene, on the title, in the cinematic camera and the world editor.
func _update_pen_labels() -> void:
	var all := pens()
	var show: bool = main != null and not main.title_on and not (main.story and main.story.is_playing()) \
		and not (main.cinema and main.cinema.active) and not (main.god and main.god.active)
	var counts := pen_counts()
	while _pen_labels.size() < all.size():
		var l := Label3D.new()
		l.name = "PenCount"
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = false
		l.fixed_size = false
		l.pixel_size = float(data.get("pen_label_size", 0.008))
		l.font_size = 56 # the same as a name tag (villager.gd), with pen_label_size 0.0055 (Alex, 2026-12-02)
		l.outline_size = 14
		l.outline_modulate = Color(0, 0, 0, 0.75)
		add_child(l)
		_pen_labels.append(l)
	for i in _pen_labels.size():
		var l: Label3D = _pen_labels[i]
		if i >= all.size() or not show:
			l.visible = false
			continue
		var r: Rect2 = all[i]
		var cap := pen_places(r)
		var n: int = int(counts[i])
		var c := r.get_center()
		l.position = Vector3(c.x, float(data.get("pen_label_height", 2.2)), c.y)
		l.text = "%d/%d" % [n, cap]
		l.modulate = Color(1.0, 0.32, 0.28) if n >= cap else Color(1, 1, 1)
		l.visible = true
