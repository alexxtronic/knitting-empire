extends Node
## The "learn the ropes" lessons (Alex, 2026-12-06: "Work on fleshing out the tutorial elements in the
## beginning, explain each core loop in detail (certain plants take longer than others, explain star
## rating system for knits and rarity, explain how to make a bonfire, the build system (walk them
## through one step at a time their first house extension with walls etc.) one at a time as main
## objectives").
##
## Once Act 1's guided part is over (`act1_done`) the lessons in data/tutorial.json come one at a time:
## crops, knitting, bonfires (from 6 PM), building, then harvesting once a crop is ripe. The current step
## is the first main objective (objectives.gd asks objective()), with the blue route to wherever it is
## done, and a card (the dialogue box, a villager speaking) explains it the first time it starts. Each
## step is done by the game's real state: stats and flags read against baselines taken when the lesson
## starts, so a step she has already done by herself ticks over. A lesson whose `when` isn't true yet
## (the bonfire in the morning) waits and the next goes first. A veteran's save skips a lesson its
## `skip_if` says is already learnt. State: Game.flags["tutorial"] = {"done": [lesson ids], "lesson",
## "step", "base", "told": ["lesson:step"], "off"}. Every line is a draft (data/tutorial.json's _about).

const Data = preload("res://scripts/data.gd")
const Keys = preload("res://scripts/keybinds.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Catalog = preload("res://scripts/catalog.gd")
const GuideCardScript = preload("res://scripts/guide_card.gd")
const GuideRingScript = preload("res://scripts/guide_ring.gd")

## Off in the autotest but for its own check (like Objectives.on): no lessons, no cards.
static var on := true

var main: Node
var data := {}
var _t := 1.0
var gap := 0.0 # seconds to leave after a lesson ends before the next card, so its closing words can be read
var hold := 0.0 # seconds before the next step's card, so what someone just said (a granny's fee) can be read first
var pending_outro: Array = [] # [name, text, vid]: a "wait_quiet" lesson's closing card, held until the dialogue box is free (not saved)
var yielding := false # a story step leads the main objectives now (worked out once a tick)
var _hooked := false
# the guide card (guide_card.gd) and its ring round a HUD button (guide_ring.gd): lessons marked "guide"
var card # GuideCard (guide_card.gd)
var ring # GuideRing (guide_ring.gd)
var _done_t := 0.0 # seconds the closing card stays up
var _sale_was := false
var _sale_p0 := -1 # the price the haggle panel opened at (A4: "change the price")
var _settings_check: CheckButton
var _title_check: CheckButton
var _lessons_row: HFlowContainer
var _lessons_sig := ""
var replaying := {} # {"id", "i"}: a lesson read again on the card from the Objectives panel (not saved)


func _ready() -> void:
	name = "Tutorial"
	data = Data.load_json("tutorial")


# --- state -----------------------------------------------------------------------------------------

func st() -> Dictionary:
	var d: Variant = Game.flags.get("tutorial")
	if not (d is Dictionary):
		d = {"done": [], "lesson": "", "step": 0, "base": {}, "told": []}
		if not new_games_on():
			d["off"] = true # the title screen's "Tutorial popups for a new game" was off
		Game.flags["tutorial"] = d
	return d as Dictionary


const SETTINGS := "user://settings.cfg"

## The title screen's choice for a new game (kept in settings.cfg, [tutorial] new_games; on by default).
static func new_games_on() -> bool:
	if not on:
		return true
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) != OK:
		return true
	return bool(cf.get_value("tutorial", "new_games", true))


static func set_new_games(v: bool) -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("tutorial", "new_games", v)
	cf.save(SETTINGS)


func lessons() -> Array:
	return data.get("lessons", [])


func lesson_def(id: String) -> Dictionary:
	for l in lessons():
		if str((l as Dictionary).get("id", "")) == id:
			return l
	return {}


func is_done(id: String) -> bool:
	return (st().get("done", []) as Array).has(id)


## Stops every lesson for good (an old hand who wants none of it).
func skip_all() -> void:
	st()["off"] = true
	st()["lesson"] = ""
	_cleanup()


## Lessons may run (each lesson's own window then says when: Act 1's guide lessons from a story flag,
## the rest once Act 1 is done).
func active() -> bool:
	return on and main != null and st().get("off", false) != true


## The tutorial is teaching: Act 1's how-to toasts (@tip) stay quiet and the keycap hints it covers go.
func covers_story_tips() -> bool:
	return active()


## A guide card is on screen: tips and keycap hints wait (one teacher at a time).
func busy() -> bool:
	return card != null and card.visible


const COVERED_HINTS := ["walk", "talk", "camera", "run", "dog", "bag"]
const COVERED_TIPS := ["knit", "shear", "sell", "dog", "night"]


func blocks_hint(id: String) -> bool:
	return busy() or (active() and id in COVERED_HINTS)


func blocks_tip(id: String) -> bool:
	return busy() or (active() and id in COVERED_TIPS)


## The lesson running now ({} when none).
func current() -> Dictionary:
	return lesson_def(str(st().get("lesson", "")))


func step_index() -> int:
	return int(st().get("step", 0))


## The step she is on ({} when none).
func current_step() -> Dictionary:
	var l := current()
	var steps: Array = l.get("steps", [])
	var i := step_index()
	return steps[i] if i >= 0 and i < steps.size() else {}


# --- what the game says ----------------------------------------------------------------------------

func _built_walls() -> Dictionary:
	var b: Variant = Game.flags.get("built_walls", {})
	return b as Dictionary if b is Dictionary else {}


func _doors() -> int:
	var n := 0
	for k in _built_walls():
		if str(_built_walls()[k]) in ["door", "hdoor", "slide"]:
			n += 1
	var ho: Variant = Game.flags.get("house_openings", {}) # a door cut into the house's own wall
	if ho is Dictionary:
		for k in ho:
			if str((ho as Dictionary)[k]) in ["door", "hdoor", "slide"]:
				n += 1
	return n


func _dsize(key: String) -> int:
	var v: Variant = Game.flags.get(key, {})
	return (v as Dictionary).size() if v is Dictionary else 0


func _seeds() -> int:
	var n := 0
	for k in Game.inv:
		if str(k).ends_with("_seeds"):
			n += int(Game.inv[k])
	return n


## The numbers a lesson's steps are measured against, taken when it starts.
func snapshot() -> Dictionary:
	return {"planted": EmpireGoals.stat("planted"), "harvested": EmpireGoals.stat("harvested"), "knit": Game.knit_xp,
		"walls": _built_walls().size(), "rooms": main.builder.rooms.size() if main.builder != null else 0, "doors": _doors(),
		"floors": _dsize("floors"), "paint": _dsize("wall_paint"),
		"rep_picked": int(_rep_flag("picked")), "rep_binned": int(_rep_flag("binned")), "rep_level": _rep_level(), "rings": int(_q_flag("rings")),
		"walked": float(main.get("_hint_walked")) if main.get("_hint_walked") != null else 0.0, "cam": float(main.cam_dist), "yaw": float(main.cam_yaw_goal),
		"pastry": Game.count("pastry"), "fences": main.homestead.fences.size() if main.homestead != null else 0,
		"strays": main.homestead.strays.size() if main.homestead != null else 0, "day": Game.day,
		"penned": main.wildlife.penned_list().size() if main.wildlife != null else 0, "caught": EmpireGoals.stat("caught"),
		"stat_combed": EmpireGoals.stat("combed"), "stat_fibre_knits": EmpireGoals.stat("fibre_knits"), "stall_sold": _stall_sold(),
		"furniture": main.furniture.size()}


# --- the 2026-12-08 modules, read from their flags (their st() writes defaults into the save) ----------

func _rep_on() -> bool:
	return main != null and main.get("reputation") != null and main.reputation.on


func _q_on() -> bool:
	return main != null and main.get("quests") != null and main.quests.on


func _town_on() -> bool:
	return main != null and main.get("towngrowth") != null and main.towngrowth.on and main.builder != null and Game.unlocked("town")


func _rep_flag(k: String) -> Variant:
	var r: Variant = Game.flags.get("reputation", {})
	return (r as Dictionary).get(k, 0) if r is Dictionary else 0


func _q_flag(k: String) -> Variant:
	var r: Variant = Game.flags.get("quests", {})
	return (r as Dictionary).get(k, 0) if r is Dictionary else 0


func _rep_level() -> int:
	return main.reputation.level() if _rep_on() else 0


## Any coloured-animal hunt asked for, under way or done.
func _hunt_started() -> bool:
	var h: Variant = _q_flag("hunts")
	if not (h is Dictionary):
		return false
	for id in h:
		var d: Variant = (h as Dictionary)[id]
		if d is Dictionary and str((d as Dictionary).get("stage", "")) != "":
			return true
	return false


func _curio_found() -> bool:
	var c: Variant = _q_flag("curios")
	if c is Dictionary and not (c as Dictionary).is_empty():
		return true
	var h: Variant = _q_flag("hunts")
	if h is Dictionary:
		for id in h:
			var d: Variant = (h as Dictionary)[id]
			if d is Dictionary and str((d as Dictionary).get("stage", "")) in ["found", "done"]:
				return true
	return false


## The hunt she'd be asked about now (the next offered, or the one under way).
func _hunt_now() -> String:
	if not _q_on():
		return ""
	var a: String = main.quests.active_hunt()
	return a if a != "" else str(main.quests.next_hunt())


func _hunt_asker():
	var id := _hunt_now()
	if id == "":
		var hs: Array = main.quests.hunts() if _q_on() else []
		id = str((hs[0] as Dictionary)["id"]) if not hs.is_empty() else ""
	return main._villager(str(main.quests.hunt(id).get("asker", "rowan"))) if id != "" else null


func _spot_of(n: Variant) -> Variant:
	return (n as Node3D).global_position if n != null else null


func _nearest(nodes: Array) -> Variant:
	var best: Variant = null
	var bd := INF
	for n in nodes:
		if is_instance_valid(n) and (n as Node3D).visible:
			var d: float = (n as Node3D).global_position.distance_to(main.player.position)
			if d < bd:
				bd = d
				best = n
	return best


func _fires() -> int:
	return main.bonfire.fires.size() if main.bonfire != null else 0


func _plot_has(pred: Callable) -> bool:
	for p in main.plots:
		if is_instance_valid(p) and pred.call(p):
			return true
	return false


## Whether a step is done: its "done" (a condition) when it has one, else its id.
func step_is_done(cs: Dictionary) -> bool:
	if cs.has("done"):
		return cond(cs["done"])
	return step_done(str(cs.get("id", "")))


## A condition in data: a step id (a string), or {"flag": f}, {"not_flag": f}, {"count": [item, n]},
## {"stat_up": name} (an EmpireGoals stat above the lesson's baseline), {"ui": name} (that Control is on
## screen), {"hour_from": h}, {"all": [..]}, {"any": [..]}.
func cond(c: Variant) -> bool:
	if c is String:
		return step_done(c)
	if not (c is Dictionary):
		return false
	var d := c as Dictionary
	var b: Dictionary = st().get("base", {})
	if d.has("flag"):
		return Game.flag(str(d["flag"])) == true
	if d.has("not_flag"):
		return Game.flag(str(d["not_flag"])) != true
	if d.has("count"):
		return Game.count(str(d["count"][0])) >= int(d["count"][1])
	if d.has("stat_up"):
		return EmpireGoals.stat(str(d["stat_up"])) > int(b.get("stat_" + str(d["stat_up"]), b.get(str(d["stat_up"]), 0)))
	if d.has("ui"):
		var u := point_control("ui:" + str(d["ui"]))
		return u != null and u.is_visible_in_tree()
	if d.has("hour_from"):
		return Game.hour >= float(d["hour_from"])
	if d.has("all"):
		for x in d["all"]:
			if not cond(x):
				return false
		return true
	if d.has("any"):
		for x in d["any"]:
			if cond(x):
				return true
		return false
	return false


## Whether step `id` of the running lesson is true now.
func step_done(id: String) -> bool:
	var b: Dictionary = st().get("base", {})
	match id:
		# --- Act 1's guide lessons (onboarding.md section 10) ---
		"walk":
			return main.get("_hint_walked") != null and float(main._hint_walked) > float(b.get("walked", 0.0)) + 8.0
		"run":
			return main.player.running and not main.player.path.is_empty()
		"camera":
			return absf(float(main.cam_dist) - float(b.get("cam", main.cam_dist))) > 2.0 or absf(angle_difference(float(main.cam_yaw_goal), float(b.get("yaw", main.cam_yaw_goal)))) > 0.3
		"hello":
			return Game.flags.keys().any(func(k): return str(k).begins_with("met_") and str(k) != "met_rowan")
		"knit_open":
			return _knit_menu_open() or (main.knit != null and main.knit.active) or Game.knit_xp > int(b.get("knit", 0))
		"knit_go":
			return (main.knit != null and main.knit.active) or Game.knit_xp > int(b.get("knit", 0))
		"sale_open":
			return (main.sale != null and main.sale.visible) or Game.flag("act1_sold") == true
		"sale_price":
			return Game.flag("act1_sold") == true or (main.sale != null and main.sale.visible and _sale_p0 >= 0 and int(main.sale.price) != _sale_p0)
		"shop_open":
			return (main.shop_menu != null and main.shop_menu.visible) or Game.count("turnip_seeds") > 0 or Game.flag("act1_seeds") == true
		"seeds_bought":
			return Game.count("turnip_seeds") > 0 or Game.flag("act1_seeds") == true
		"bag":
			return main.hud.bag_panel.visible
		"needs_look":
			var np: Control = main.hud.needs_panel
			return np != null and np.is_visible_in_tree() and np.get_global_rect().has_point(np.get_viewport().get_mouse_position())
		"eat":
			return Game.count("pastry") < int(b.get("pastry", 0))
		"wood":
			return Game.count("wood") >= 9 or Game.flag("act1_wood") == true or Game.flag("pen_done") == true
		"builder":
			return (main.homestead != null and main.homestead.building) or Game.flag("pen_done") == true
		"fence3":
			return main.homestead != null and (main.homestead.fences.size() >= int(b.get("fences", 0)) + 3 or main.homestead.has_pen())
		"gate":
			return main.homestead != null and (main.homestead.fences.values().has("gate") or main.homestead.has_pen())
		"pen":
			return Game.flag("pen_done") == true or (main.homestead != null and main.homestead.has_pen())
		"dog":
			return main.dog != null and main.dog.controlled
		"stray1":
			return Game.flag("seen_act1_flock") == true or (main.homestead != null and main.homestead.strays.size() < int(b.get("strays", 0)))
		"sleep":
			return Game.day > int(b.get("day", Game.day))
		# --- catching (B2) ---
		"wild_near":
			return _wild_by_dog(main.wildlife.BARK_RANGE * 1.5 if main.wildlife != null else 12.0) != null or _wild_frightened() or _catching(b)
		"bark":
			return _wild_frightened() or _catching(b)
		"catch":
			return _catching(b)
		"pen_it":
			return main.wildlife != null and main.wildlife.penned_list().size() > int(b.get("penned", 0))
		# --- after Act 1 (B1, B3 to B6) ---
		"ob_open":
			return main.objectives != null and main.objectives.is_open()
		"ob_track":
			return main.objectives != null and main.objectives.tracked_id() != ""
		"map_open":
			return main.world_map != null and main.world_map.active
		"comb":
			return EmpireGoals.stat("combed") > int(b.get("stat_combed", 0))
		"fibre_slot":
			return (_knit_menu_open() and main.knit_menu.units().any(func(u): return str((u as Dictionary).get("id", "wool")) != "wool")) \
				or EmpireGoals.stat("fibre_knits") > int(b.get("stat_fibre_knits", 0))
		"fibre_knit":
			return EmpireGoals.stat("fibre_knits") > int(b.get("stat_fibre_knits", 0))
		"wardrobe":
			return (main.wview != null and main.wview.active) or Game.worn_design != ""
		"wear":
			return Game.worn_design != ""
		"stall_rent":
			return (main.stall != null and main.stall.active) or _stall_sold() > int(b.get("stall_sold", 0))
		"stall_sell":
			return _stall_sold() > int(b.get("stall_sold", 0))
		"bb_pick":
			return (int(main.mode) == 1 and main.ghost != null) or main.furniture.size() > int(b.get("furniture", 0))
		"bb_place":
			return main.furniture.size() > int(b.get("furniture", 0))
		"seeds":
			return _seeds() > 0 or EmpireGoals.stat("planted") > int(b.get("planted", 0))
		"plant":
			return EmpireGoals.stat("planted") > int(b.get("planted", 0))
		"water":
			return _plot_has(func(p): return str(p.crop) != "" and p.watered)
		"harvest":
			return EmpireGoals.stat("harvested") > int(b.get("harvested", 0))
		"yarn":
			return Game.count("wool") >= 2 or Game.knit_xp > int(b.get("knit", 0)) or _knit_menu_open()
		"menu":
			return _knit_menu_open() or Game.knit_xp > int(b.get("knit", 0))
		"knit":
			return Game.knit_xp > int(b.get("knit", 0))
		"reveal":
			return Game.knit_xp > int(b.get("knit", 0)) and not (main.reveal != null and main.reveal.visible)
		"supplies":
			return _fires() > 0 or (Game.count("wood") >= main.bonfire.wood_cost() and Game.count("matches") >= main.bonfire.match_cost())
		"light":
			return _fires() > 0
		"open":
			return int(main.mode) == 1 or _built_walls().size() > int(b.get("walls", 0))
		"tool":
			return (main.builder != null and main.builder.tool != "") or _built_walls().size() > int(b.get("walls", 0))
		"wall1":
			return _built_walls().size() > int(b.get("walls", 0))
		"room":
			return main.builder != null and main.builder.rooms.size() > int(b.get("rooms", 0))
		"door":
			return _doors() > int(b.get("doors", 0))
		"floor":
			return _dsize("floors") > int(b.get("floors", 0))
		"paint":
			return _dsize("wall_paint") > int(b.get("paint", 0))
		"w_meet":
			var wk = main.workers
			if wk == null:
				return false
			if not wk.grannies().is_empty():
				return true
			var g = waiting("granny")
			return g != null and (wk.st()["asked"] as Dictionary).has(g.vid)
		"w_chair":
			return main.workers != null and (main.workers.can_seat() or not main.workers.grannies().is_empty())
		"w_hire":
			return main.workers != null and not main.workers.grannies().is_empty()
		"w_needles":
			return main.workers != null and main.workers.grannies().any(func(g): return main.workers.has_needles(g))
		"w_wool":
			return main.workers != null and main.workers.grannies().any(func(g): return int(g.get("wool", 0)) > 0 or not (g.get("knit", {}) as Dictionary).is_empty() or int(g.get("made_n", 0)) > 0)
		"w_kid":
			return main.workers != null and not main.workers.kids().is_empty()
		"w_first":
			return main.workers != null and main.workers.grannies().any(func(g): return int(g.get("made_n", 0)) > 0)
		"rep_pick":
			return int(_rep_flag("picked")) > int(b.get("rep_picked", 0))
		"rep_grabber":
			return Game.flag("rep_grabber") == true
		"rep_bin": # five in a bin, or every piece there was
			var binned := int(_rep_flag("binned")) - int(b.get("rep_binned", 0))
			var left: int = main.reputation.pieces.size() + int(_rep_flag("carried")) if _rep_on() else 0
			return binned >= int(data.get("bin_n", 5)) or (binned > 0 and left == 0)
		"rep_panel":
			return (_rep_on() and main.reputation.panel != null and main.reputation.panel.visible) or _rep_level() > int(b.get("rep_level", 0))
		"q_bell":
			return Game.flag("has_bell") == true
		"q_ring":
			return int(_q_flag("rings")) > int(b.get("rings", 0))
		"q_ask":
			return _hunt_started()
	return false


## The hired hand of this kind waiting to be asked (the bench's first), or the first hired one when `hired`.
func waiting(kind: String, hired := false):
	var wk = main.workers
	if wk == null:
		return null
	var best = null
	for id in wk.people:
		var w = wk.people[id]
		if is_instance_valid(w) and w.kind == kind and bool(w.hired) == hired:
			if best == null or wk.index_of(str(id)) < wk.index_of(str(best.vid)):
				best = w
	return best


## A wild animal she could catch within `r` metres of the dog while she plays him.
func _wild_by_dog(r: float):
	if main.wildlife == null or main.dog == null or not main.dog.controlled:
		return null
	for a in main.wildlife.animals:
		if is_instance_valid(a) and a.visible and not a.penned and not a.caught and a.global_position.distance_to(main.dog.global_position) < r:
			return a
	return null


func _wild_frightened() -> bool:
	if main.wildlife == null:
		return false
	for a in main.wildlife.animals:
		if is_instance_valid(a) and not a.penned and float(a.fright) > 0.0:
			return true
	return false


func _catching(b: Dictionary) -> bool:
	return main.wildlife != null and (not main.wildlife.following().is_empty() or EmpireGoals.stat("caught") > int(b.get("caught", 0)) \
		or main.wildlife.penned_list().size() > int(b.get("penned", 0)))


func _stall_sold() -> int:
	var v: Variant = Game.flags.get("stall", {})
	return int((v as Dictionary).get("sold", 0)) if v is Dictionary else 0


func _knit_menu_open() -> bool:
	return main.knit_menu != null and main.knit_menu.visible


## Whether a lesson's window is open: Act 1's guide lessons run between their "from" and "until" story
## flags; any other lesson waits for Act 1 to be done (as all of them did before 2026-12-10).
func _window(l: Dictionary) -> bool:
	if l.has("until") and Game.flag(str(l["until"])) == true:
		return false
	if l.has("from"):
		return Game.flag(str(l["from"])) == true
	if l.get("any_act", false) == true:
		return Game.flag("act1_toured") == true or Game.flag("act1_done") == true
	return Game.flag("act1_done") == true


## Whether a lesson may start now.
func _may_start(l: Dictionary) -> bool:
	if not _window(l):
		return false
	var wait: Variant = l.get("start_if", null)
	if wait != null and not cond(wait):
		return false
	for a in l.get("after", []):
		if not is_done(str(a)):
			return false
	match str(l.get("when", "")):
		"evening":
			return main.bonfire != null and main.bonfire.is_evening()
		"ripe":
			return _plot_has(func(p): return p.is_ready())
		"workers": # hired hands are about (30 sweaters of her own) and the first granny is there to meet
			return main.workers != null and main.workers.on and main.workers.unlocked() and (waiting("granny") != null or not main.workers.grannies().is_empty())
		"litter": # the reputation module is on and litter lies in town
			return _rep_on() and not main.reputation.pieces.is_empty()
		"bell": # a coloured-animal hunt can be asked for (or is under way), so no step can stick for days
			return _q_on() and _hunt_now() != ""
		"star_near": # someone with a scene waiting is close and she hasn't said hello to anyone yet
			return main.has_method("_new_talker_near") and main._new_talker_near(9.0)
		"pastry":
			return Game.count("pastry") > 0
		"night":
			return Game.hour >= 20.0 and not main.sleeping
		"pen_room": # an animal can go in a pen of hers
			return main.wildlife != null and main.wildlife.pen_room() > 0
		"furry_penned": # a penned animal's coat is ready to comb
			return main.objectives != null and main.objectives._furry_penned() != null
		"unworn": # she has a sweater and wears none
			return Game.count("sweater") > 0 and Game.worn_design == ""
		"stall_time": # two sweaters to sell, in the stall's afternoon hours
			var hrs: Array = (Data.load_json("economy").get("stall", {}) as Dictionary).get("hours", [12, 18])
			return main.stall != null and main.stall.spot != null and Game.count("sweater") >= 2 and Game.hour >= float(hrs[0]) and Game.hour < float(hrs[1]) - 1.0
		"coins": # enough coins for a first piece of furniture
			return Game.coins >= 150
	return true


## A veteran's save: the lesson is already learnt.
func _learnt(l: Dictionary) -> bool:
	if l.has("until") and Game.flag(str(l["until"])) == true:
		return true # its part of the story is over (an old save, or she got there another way)
	if l.has("from") and Game.flag("act1_done") == true and l.get("any_act", false) != true:
		return true # an Act 1 lesson on a save past Act 1
	var s: Variant = l.get("skip_if", {})
	if not (s is Dictionary):
		return false
	var d := s as Dictionary
	if d.has("lessons"): # another lesson taught it, shown to her (Act 1's planting lesson before the crops one)
		for x in d["lessons"]:
			if (st().get("seen", []) as Array).has(str(x)):
				return true
	if d.has("stat_at_least"):
		var a: Array = d["stat_at_least"]
		return EmpireGoals.stat(str(a[0])) >= int(a[1])
	if d.has("knit_at_least"):
		return Game.knit_xp >= int(d["knit_at_least"])
	if d.has("walls_at_least"):
		return _built_walls().size() >= int(d["walls_at_least"])
	if d.has("flag"):
		return Game.flag(str(d["flag"])) == true
	if d.has("flag_exists"): # the save has ever held it (an objective tracked once)
		return Game.flags.has(str(d["flag_exists"]))
	if d.has("rep_level_at_least"): # only with the module on: off, its level means nothing
		return _rep_on() and _rep_level() >= int(d["rep_level_at_least"])
	if d.has("curio_found"):
		return _q_on() and _curio_found()
	if d.has("workers_hired"): # a save that already has a granny and a kid
		return main.workers != null and not main.workers.grannies().is_empty() and not main.workers.kids().is_empty()
	return false


# --- running -----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if main == null:
		return
	gap = maxf(0.0, gap - delta)
	hold = maxf(0.0, hold - delta)
	_update_card(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	tick()


## One look at the game: remember a fire, start the next lesson, move a step on, speak.
func tick() -> void:
	if _fires() > 0:
		Game.flags["tutorial_bonfire_lit"] = true
	if not _hooked and main.get("extra_objectives") != null:
		_hooked = true
		main.extra_objectives.append(side_objectives)
	if not active() or main.story.is_playing() or main.hud.title_visible():
		return
	yielding = story_leads()
	if not pending_outro.is_empty():
		if _quiet_box():
			var po := pending_outro
			pending_outro = []
			if po.size() > 3 and card != null: # a guide lesson's closing words, on the card
				card.show_done("done:" + str(po[3]), str(po[0]), _face(str(po[2])), str(po[4]), str(po[1]))
				_done_t = clampf(3.0 + 0.06 * str(po[1]).length(), 4.0, 12.0)
			else:
				_say_card(str(po[0]), str(po[1]), str(po[2]), 22.0)
		return
	_cards()
	var s := st()
	if str(s.get("lesson", "")) != "" and current().is_empty():
		s["lesson"] = "" # a lesson the data no longer has
	if str(s.get("lesson", "")) == "":
		if gap > 0.0:
			return
		var next := ""
		for l in lessons(): # every lesson already learnt is marked done, then the first that may start begins
			var ld := l as Dictionary
			var id := str(ld.get("id", ""))
			if is_done(id):
				continue
			if _learnt(ld):
				_finish(id, false)
				continue
			if next == "" and _may_start(ld) and _resumable(ld):
				next = id
		if next != "":
			_begin(next)
		if str(s.get("lesson", "")) == "":
			return
	# move on past every step already true
	var guard := 0
	while guard < 12:
		guard += 1
		var cs := current_step()
		if cs.is_empty():
			break
		var done := step_is_done(cs)
		if not done and cs.get("optional", false) == true and int(main.mode) != 1 and step_done("floor") and str(cs["id"]) == "paint":
			done = true # she's left Build & Buy: the optional last step is hers to skip
		if not done:
			break
		s["step"] = step_index() + 1
		hold = float(current().get("step_hold", 0.0))
		if _guided() and main.audio != null:
			main.audio.play("journal", -12.0)
		if step_index() >= (current().get("steps", []) as Array).size():
			_finish(str(s["lesson"]), true)
			return
	var ul := str(current().get("until", ""))
	if ul != "" and Game.flag(ul) == true:
		_finish(str(s["lesson"]), false) # its window closed before the last step (the story moved on)
		return
	if _guided():
		var ws: Variant = current_step().get("wait", null)
		if ws != null and not cond(ws):
			_park() # this step can't be done now (too few coins, the wrong hour): the next lesson may go first
		return
	if hold <= 0.0 and gap <= 0.0 and (current().get("wait_quiet", false) != true or _quiet()):
		_speak()


## Whether one of the later acts' story steps leads the main objectives (saga2, saga3, finale through
## main.extra_objectives). A lesson marked "yield" then steps down to a side line (side_objectives()).
func story_leads() -> bool:
	if main.get("extra_objectives") == null:
		return false
	for cb in main.extra_objectives:
		if cb == side_objectives:
			continue
		for xo in (cb as Callable).call():
			if str((xo as Dictionary).get("kind", "side")) == "main":
				return true
	return false


## The dialogue box is free: nobody is mid-line (a villager's own words aren't covered by a card).
func _quiet() -> bool:
	return gap <= 0.0 and hold <= 0.0 and not main.hud.dlg_panel.visible


func _say_card(name_: String, text: String, vid: String, secs: float) -> void:
	main.hud.show_dialogue(name_, -1, text, vid, secs)


# --- one-off cards: no objective, no lesson slot (data "cards") --------------------------------------

## Each card shows once, when its "when" holds and the box is free; on the first look a card whose
## "veteran" already holds is marked told without showing (an old save that has done it).
func _cards() -> void:
	var s := st()
	var told: Array = s.get("told", [])
	var first: bool = s.get("cards_seen", false) != true
	for c in data.get("cards", []):
		var cd := c as Dictionary
		var key := "card:" + str(cd.get("id", ""))
		if told.has(key):
			continue
		if not _card_live(str(cd.get("when", ""))):
			continue
		if first and _card_veteran(str(cd.get("veteran", ""))):
			told.append(key)
			continue
		if not _quiet():
			break
		told.append(key)
		s["told"] = told
		var sp: Array = cd.get("speaker", ["", ""])
		_say_card(str(sp[1]), _fill(str(cd.get("explain", ""))), str(sp[0]), 26.0)
		gap = float(data.get("gap_secs", 14.0))
		break
	s["told"] = told
	if _q_on() or _town_on():
		s["cards_seen"] = true


func card_told(id: String) -> bool:
	return (st().get("told", []) as Array).has("card:" + id)


func _card_live(w: String) -> bool:
	match w:
		"near_rosa_wind": # Rosa's wool winding is on offer and Nora is near her
			if not _q_on() or not main.quests.ready_for_play():
				return false
			var r = main._villager("rosa")
			return r != null and r.global_position.distance_to(main.player.position) < float(data.get("near", 9.0)) and main.quests._plays_left("wind") > 0
		"town_plot":
			return _town_on() and main.builder.owns_large()
		"town_first":
			return _town_on() and not main.towngrowth.shops().is_empty()
		"town_hall":
			return _town_on() and main.towngrowth.hall() != null
		"town_named":
			return _town_on() and main.towngrowth.hall() != null and main.towngrowth.town_name() != ""
	return false


func _card_veteran(w: String) -> bool:
	match w:
		"wound":
			var pl: Variant = _q_flag("plays")
			return pl is Dictionary and (pl as Dictionary).has("wind")
		"hall":
			return _town_on() and main.towngrowth.hall() != null
	return false


func _begin(id: String) -> void:
	var s := st()
	s["lesson"] = id
	s["step"] = 0
	s["base"] = snapshot()
	var pk: Dictionary = s.get("parked", {})
	if pk.has(id): # back to where it was parked, against its own baselines
		s["step"] = int((pk[id] as Dictionary).get("step", 0))
		s["base"] = (pk[id] as Dictionary).get("base", s["base"])
		pk.erase(id)


func _park() -> void:
	var s := st()
	var pk: Dictionary = s.get("parked", {})
	pk[str(s["lesson"])] = {"step": step_index(), "base": s.get("base", {})}
	s["parked"] = pk
	s["lesson"] = ""
	s["step"] = 0


## A parked lesson starts again only once the step it waits at can be done.
func _resumable(l: Dictionary) -> bool:
	var pk: Dictionary = st().get("parked", {})
	var id := str(l.get("id", ""))
	if not pk.has(id):
		return true
	var steps: Array = l.get("steps", [])
	var i := int((pk[id] as Dictionary).get("step", 0))
	if i < 0 or i >= steps.size():
		return true
	var ws: Variant = (steps[i] as Dictionary).get("wait", null)
	return ws == null or cond(ws)


func _guided() -> bool:
	return current().get("guide", false) == true


func _finish(id: String, show: bool) -> void:
	var s := st()
	var d: Array = s.get("done", [])
	if not d.has(id):
		d.append(id)
	s["done"] = d
	s["lesson"] = ""
	s["step"] = 0
	var l := lesson_def(id)
	(s.get("parked", {}) as Dictionary).erase(id)
	if show:
		var sn: Array = s.get("seen", [])
		if not sn.has(id):
			sn.append(id)
		s["seen"] = sn
	if show and main != null and l.get("guide", false) == true:
		gap = float(data.get("guide_gap_secs", 4.0))
		var outro := _fill(str(l.get("outro", "")))
		var sp: Array = l.get("speaker", ["", ""])
		if outro != "" and l.get("wait_quiet", false) == true and not _quiet_box():
			pending_outro = [str(sp[1]), outro, str(sp[0]), id, str(l.get("title", ""))] # after the line on screen
			if card != null:
				card.hide_card()
		elif outro != "" and card != null:
			card.show_done("done:" + id, str(sp[1]), _face(str(sp[0])), str(l.get("title", "")), outro)
			_done_t = clampf(3.0 + 0.06 * outro.length(), 4.0, 12.0)
			gap = maxf(gap, _done_t) # the next lesson waits for them to be read
		elif card != null:
			card.hide_card()
		if main.audio != null:
			main.audio.play("journal", -8.0)
		if main.objectives != null:
			main.objectives.call_deferred("_refresh")
		return
	if show and main != null:
		gap = float(data.get("gap_secs", 14.0))
		main.hud.show_toast("Lesson done: %s" % str(l.get("title", id)))
		var sp: Array = l.get("speaker", ["", ""])
		if l.get("wait_quiet", false) == true and not _quiet_box():
			pending_outro = [str(sp[1]), _fill(str(l.get("outro", ""))), str(sp[0])]
		else:
			main.hud.show_dialogue(str(sp[1]), -1, _fill(str(l.get("outro", ""))), str(sp[0]), 22.0)
		if main.objectives != null:
			main.objectives.call_deferred("_refresh")


func _quiet_box() -> bool: # the box alone (gap was just set by _finish itself)
	return not main.hud.dlg_panel.visible and hold <= 0.0


func _cleanup() -> void:
	if main != null and main.objectives != null:
		main.objectives.call_deferred("_refresh")


## The card for a step, once.
func _speak() -> void:
	if _guided():
		return # the guide card is drawn from state every frame (_update_card)
	var cs := current_step()
	if cs.is_empty():
		return
	var key := "%s:%s" % [str(st().get("lesson", "")), str(cs["id"])]
	var told: Array = st().get("told", [])
	if told.has(key):
		return
	told.append(key)
	st()["told"] = told
	var sp: Array = current().get("speaker", ["", ""])
	main.hud.show_dialogue(str(sp[1]), -1, _fill(str(cs.get("explain", ""))), str(sp[0]), 28.0)
	if main.objectives != null:
		main.objectives.call_deferred("_refresh")


## Plays a step's card again (the Objectives list can ask).
func repeat() -> void:
	var cs := current_step()
	if cs.is_empty():
		return
	var sp: Array = current().get("speaker", ["", ""])
	main.hud.show_dialogue(str(sp[1]), -1, _fill(str(cs.get("explain", ""))), str(sp[0]), 28.0)


# --- words -------------------------------------------------------------------------------------------

func crop_times() -> String:
	var parts: Array = []
	var rows: Array = Data.load_json("crops").get("crops", [])
	for c in rows:
		var days: int = int(round(float((c as Dictionary).get("hours", 24.0)) / 24.0))
		var nm := str((c as Dictionary).get("name", "")).to_lower()
		parts.append("%s %d" % [nm, days])
	if parts.is_empty():
		return ""
	var last: String = parts.pop_back()
	return "Days to ripen: " + ", ".join(parts) + " and " + last + "."


func _fill(t: String) -> String:
	var eco := Data.load_json("economy")
	var b: Dictionary = eco.get("building", {})
	var op: Dictionary = b.get("openings", {})
	var store: Dictionary = eco.get("store", {})
	var matches: Array = store.get("matches", [20, 30])
	var story: Dictionary = eco.get("story", {})
	var tokens := {
		"{key_build}": Keys.key_name(Keys.bound("build")),
		"{key_dog}": Keys.key_name(Keys.bound("dog")),
		"{crop_times}": crop_times(),
		"{wall_c}": str(int(b.get("wall", 80))),
		"{wall_wood}": str(int(b.get("wall_wood", 10))),
		"{door_c}": str(int((op.get("hdoor", {}) as Dictionary).get("coins", 40))),
		"{floor_c}": str(int(((b.get("floors", {}) as Dictionary).get("carpet_grey", {}) as Dictionary).get("coins", 12))),
		"{paint_c}": str(int(b.get("paint", 5))),
		"{wood_cost}": str(main.bonfire.wood_cost() if main != null and main.bonfire != null else 10),
		"{pack_wood}": str(int(story.get("wood_pack", 10))),
		"{pack_price}": str(int(story.get("wood_pack_price", 30))),
		"{matches}": str(int(matches[0])),
		"{match_price}": str(int(matches[1])),
		"{tree_wood}": str(int((eco.get("forage", {}) as Dictionary).get("tree_wood", 8))),
		"{key_bell}": Keys.key_name(Keys.bound("bell")),
		"{bin_n}": str(int(data.get("bin_n", 5))),
		"{grab_c}": str(int((Data.load_json("reputation").get("grabber", {}) as Dictionary).get("price", 45))),
	}
	if t.contains("{hunt_asker}") or t.contains("{hunt_who}"):
		var a = _hunt_asker() if main != null else null
		tokens["{hunt_asker}"] = str(a.display_name()) if a != null else "Rowan"
		tokens["{hunt_who}"] = "me, as it happens" if a != null and str(a.vid) == "rowan" else tokens["{hunt_asker}"]
	if main != null and main.workers != null and t.contains("{"):
		tokens.merge(_worker_tokens())
	for k in tokens:
		t = t.replace(k, str(tokens[k]))
	while t.contains("{key:"): # {key:<action>}: the key it's bound to now (Settings > Key bindings)
		var i := t.find("{key:")
		var j := t.find("}", i)
		if j < 0:
			break
		t = t.substr(0, i) + Keys.key_name(Keys.bound(t.substr(i + 5, j - i - 5))) + t.substr(j + 1)
	return t


## The hired-hands lesson's numbers, from workers.gd and data/workers.json, so the words follow the data.
func _worker_tokens() -> Dictionary:
	var wk = main.workers
	var g = waiting("granny")
	if g == null:
		g = waiting("granny", true)
	var k = waiting("kid")
	if k == null:
		k = waiting("kid", true)
	var gid: String = g.vid if g != null else "wk_granny_0"
	var share: float = wk.share_of(gid)
	var rec: Dictionary = wk.record(gid)
	if not rec.is_empty():
		share = float(rec.get("share", share))
	var lv: Array = wk.levels()
	var day1: Dictionary = wk.estimate(0, 0, 1, share)
	var top: Dictionary = wk.estimate(lv.size() - 1, 20, 5, share)
	var chair := int((Catalog.ITEMS.get("rocking_chair", {}) as Dictionary).get("price", 210))
	var start: int = wk.hire_fee("granny") + chair + wk.needles_price()
	return {
		"{granny}": "Granny " + wk.name_of(gid),
		"{kid}": wk.name_of(k.vid if k != null else "wk_kid_0"),
		"{hire_fee}": str(wk.hire_fee("granny")),
		"{kid_fee}": str(wk.hire_fee("kid") + wk.wage()),
		"{wage}": str(wk.wage()),
		"{share}": str(int(roundf(share * 100.0))),
		"{needles_c}": str(wk.needles_price()),
		"{chair_c}": str(chair),
		"{start_cost}": str(start),
		"{h0}": str(int(roundf(float(day1["hours"])))),
		"{day1_net}": str(int(roundf(float(day1["net"]) / 5.0) * 5)),
		"{top_net}": str(int(roundf(float(top["net"]) / 5.0) * 5)),
		"{top_share}": str(int(roundf(float(top["share"]) * 100.0))),
		"{up_c}": str(int((lv[1] as Dictionary).get("price", 0)) if lv.size() > 1 else 0),
		"{payback}": str(ceili(float(start) / maxf(1.0, float(day1["net"])))),
		"{knits}": str(wk.unlock_knits()),
		"{kid_shears}": str(wk.shears_a_day()),
	}


# --- the objective -----------------------------------------------------------------------------------

## {"id", "text", "target"} for the Objectives list, or {} when no lesson is running.
func objective() -> Dictionary:
	if not active() or Game.flag("act1_done") != true: # in Act 1 the story's own goal leads; the card adds the how
		return {}
	var l := current()
	var cs := current_step()
	if l.is_empty() or cs.is_empty():
		return {}
	if l.get("yield", false) == true and yielding:
		return {} # the story leads: this lesson is a side line meanwhile (side_objectives)
	return _objective_item()


func _objective_item() -> Dictionary:
	var l := current()
	var cs := current_step()
	var n: int = (l.get("steps", []) as Array).size()
	var text := "%s %d/%d · %s" % [str(l.get("title", "")), step_index() + 1, n, _fill(str(cs.get("text", "")))]
	return {"id": "tutorial", "text": text, "target": target_for(str(cs["id"]))}


## main.extra_objectives: a "yield" lesson stepped down to a side line while a story step leads.
func side_objectives() -> Array:
	if not active() or not yielding or Game.flag("act1_done") != true:
		return []
	var l := current()
	if l.is_empty() or current_step().is_empty() or l.get("yield", false) != true:
		return []
	var o := _objective_item()
	return [{"id": "tutorial_side", "kind": "side", "text": o["text"], "target": o["target"]}]


## Where a step is done: a villager, the chair, a bed, a spot on open ground.
func target_for(id: String) -> Variant:
	var ob = main.objectives
	if ob == null:
		return null
	var hr: Rect2 = main.house_rect()
	match id:
		"seeds":
			return main._villager("steve")
		"plant":
			return _nearest_plot(func(p): return str(p.crop) == "")
		"water":
			return _nearest_plot(func(p): return str(p.crop) != "" and not p.watered)
		"harvest":
			return _nearest_plot(func(p): return p.is_ready())
		"yarn":
			var w: Variant = ob.coach_target("shear")
			if w != null:
				return w
			return _nearest_plot(func(_p): return false) if main.sheep_list.is_empty() else main.sheep_list[0]
		"menu", "knit", "reveal":
			return ob._chair()
		"supplies":
			if Game.count("matches") < main.bonfire.match_cost() or (Game.count("wood") < main.bonfire.wood_cost() and Game.count("axe") <= 0):
				return main._villager("steve")
			return ob._tree()
		"light":
			return Vector3(hr.get_center().x, 0, hr.end.y + 7.0)
		"open", "tool", "wall1", "room", "door", "floor", "paint":
			return Vector3(hr.end.x + 1.5, 0, hr.get_center().y)
		"w_meet", "w_hire":
			return waiting("granny")
		"w_chair":
			return Vector3(hr.get_center().x, 0, hr.get_center().y)
		"w_needles", "w_wool", "w_first":
			return waiting("granny", true)
		"w_kid":
			return waiting("kid")
		"rep_pick": # a spot, not the node: a piece is freed the moment it's picked up
			return _spot_of(_nearest(main.reputation.pieces)) if _rep_on() else null
		"rep_grabber":
			return main._villager("steve")
		"rep_bin":
			if _rep_on() and int(_rep_flag("carried")) <= 0 and not main.reputation.pieces.is_empty():
				return _spot_of(_nearest(main.reputation.pieces))
			return _nearest(main.reputation.bins()) if _rep_on() else null
		"q_bell":
			return main._villager("rowan")
		"q_ring":
			return Vector3(hr.get_center().x, 0, hr.end.y + 6.0)
		"q_ask":
			return _hunt_asker()
		"wild_near", "bark", "catch":
			var w = _wild_by_dog(40.0)
			return w if w != null else ob._wild(func(_a): return true)
		"pen_it":
			return ob._pen_point()
		"comb":
			return ob._furry_penned()
		"fibre_slot", "fibre_knit":
			return ob._chair()
		"stall_rent", "stall_sell":
			return main.stall.spot if main.stall != null else null
	return null


func _nearest_plot(pred: Callable) -> Variant:
	var best: Variant = null
	var bd := INF
	var h: Vector3 = main.player.position
	for p in main.plots:
		if not is_instance_valid(p) or not pred.call(p):
			continue
		var d := Vector2(p.global_position.x - h.x, p.global_position.z - h.z).length()
		if d < bd:
			bd = d
			best = p
	return best


# --- the guide card (guide lessons) ------------------------------------------------------------------

func _face(id: String) -> Texture2D:
	if id == "":
		return null
	var path := "res://assets/portraits/%s_warm.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _build_card() -> void:
	var hud = main.hud
	card = GuideCardScript.new()
	card.setup(hud)
	hud.root.add_child(card)
	card.help_pressed.connect(func():
		card.toggle_why()
		if ring != null:
			ring.pulse = 1.5)
	card.skip_lesson.connect(func():
		var id := str(st().get("lesson", ""))
		if id != "":
			_finish(id, false)
		card.hide_card()
		gap = float(data.get("guide_gap_secs", 4.0)))
	card.tutorials_off.connect(func():
		skip_all()
		card.hide_card())
	ring = GuideRingScript.new()
	hud.root.add_child(ring)
	card.replay_step.connect(_on_replay_step)
	_add_settings_switch()
	_add_title_switch()


## Settings gets "Tutorial popups" (this save's lessons on or off), before Key bindings.
func _add_settings_switch() -> void:
	var sp: Control = main.hud.settings_panel
	if sp == null:
		return
	for b in sp.find_children("*", "Button", true, false):
		if (b as Button).text == "Key bindings…":
			_settings_check = CheckButton.new()
			_settings_check.text = "Tutorial popups"
			_settings_check.focus_mode = Control.FOCUS_NONE
			_settings_check.tooltip_text = "Step-by-step guide cards for this save's lessons"
			_settings_check.toggled.connect(func(v: bool):
				main.hud.click()
				st()["off"] = not v
				if not v and card != null:
					card.hide_card())
			b.get_parent().add_child(_settings_check)
			b.get_parent().move_child(_settings_check, b.get_index())
			return


## Why the card is out of the way now: a scene, the title, sleep, the free camera, the map, the
## knitting game (it has its own panel), the wardrobe from her eyes, the world editor.
func _card_hidden() -> bool:
	if main.story.is_playing() or main.hud.title_visible() or main.sleeping:
		return true
	for n in ["cinema", "world_map", "knit", "wview", "god"]:
		var o = main.get(n)
		if o != null and o.get("active") == true:
			return true
	return false


func _update_card(delta: float) -> void:
	if main.hud == null or main.hud.root == null:
		return
	if card == null:
		_build_card()
	if _settings_check != null and main.hud.settings_panel.visible:
		_settings_check.set_pressed_no_signal(st().get("off", false) != true)
	if main.sale != null:
		if main.sale.visible and not _sale_was:
			_sale_p0 = int(main.sale.price)
		_sale_was = main.sale.visible
	ring.target = null
	if _done_t > 0.0:
		_done_t -= delta
		if _done_t <= 0.0 and card.shown_key.begins_with("done:"):
			card.hide_card()
	_lessons_list()
	if _title_check != null and main.hud.title_visible():
		_title_check.set_pressed_no_signal(new_games_on())
	if not replaying.is_empty():
		_show_replay()
		return
	var l := current()
	var cs := current_step()
	var show: bool = active() and l.get("guide", false) == true and not cs.is_empty() and not _card_hidden() \
		and hold <= 0.0 and not (l.get("wait_quiet", false) == true and main.hud.dlg_panel.visible)
	if card.shown_key.begins_with("done:") and _done_t > 0.0 and current().is_empty(): # the closing words, until the next lesson's first step
		card.visible = not _card_hidden()
		_place_card()
		return
	if not show:
		if card.visible:
			card.visible = false
		return
	var key := "%s:%s" % [str(l.get("id", "")), str(cs.get("id", ""))]
	if card.shown_key != key or not card.visible:
		var sp: Array = l.get("speaker", ["", ""])
		var keys: Array = []
		for k in cs.get("keys", []):
			var ks := str(k)
			keys.append(ks.substr(1) if ks.begins_with("=") else Keys.key_name(Keys.bound(ks)))
		var explain := str(cs.get("explain", ""))
		card.show_step(key, str(sp[1]), _face(str(sp[0])), step_index(), (l.get("steps", []) as Array).size(),
			str(l.get("title", "")), _fill(str(cs.get("text", ""))), keys, _fill(str(cs.get("why", explain))), explain != "" and not cs.has("why"))
		var told: Array = st().get("told", [])
		if not told.has(key):
			told.append(key)
			st()["told"] = told
	ring.target = point_control(str(cs.get("point", "")))
	_place_card()


## Down the left edge, under the Objectives box (or its open panel, or the Menu button), clear of the
## ringed button.
func _place_card() -> void:
	var hud = main.hud
	var below := 64.0
	var ob = main.objectives
	if ob != null and ob.get("panel") != null and ob.panel.visible:
		below = ob.panel.get_global_rect().end.y + 12.0
	elif ob != null and ob.get("box") != null and ob.box.is_visible_in_tree():
		below = ob.box.get_global_rect().end.y + 12.0
	elif hud.menu_btn != null:
		below = hud.menu_btn.get_global_rect().end.y + 12.0
	card.reset_size()
	var pos := Vector2(16.0, below)
	var r: Rect2 = ring.rect() if ring != null else Rect2()
	if r.size != Vector2.ZERO and Rect2(pos, card.size).grow(8.0).intersects(r):
		pos.x = r.end.x + 24.0
	card.position = pos


## A HUD Control by name, for a step's "point" ("ui:dog_btn"); null when there is none (draws nothing).
func point_control(p: String) -> Control:
	if not p.begins_with("ui:") or main == null:
		return null
	var hud = main.hud
	var n := p.substr(3)
	match n:
		"dog_btn":
			return hud.dog_btn
		"build_btn":
			return hud.build_btn
		"fences":
			return hud.fence_btn
		"build_fences": # Build first, then its Fences button
			return hud.fence_btn if int(main.mode) == 1 and hud.fence_btn != null and hud.fence_btn.is_visible_in_tree() else hud.build_btn
		"needs":
			return hud.needs_panel
		"objectives":
			return main.objectives.box if main.objectives != null else null
		"knit_auto":
			return main.knit_menu.get("_auto_btn") if main.knit_menu != null and main.knit_menu.visible else null
		"knit_play":
			return main.knit_menu.get("_play_btn") if main.knit_menu != null and main.knit_menu.visible else null
		"sale_offer":
			return main.sale.get("_offer") if main.sale != null and main.sale.visible else null
		"gate_btn":
			return main.homestead.ui.get("_gate_btn") if main.homestead != null and main.homestead.ui != null else null
	if n.begins_with("shop_tab:") and main.shop_menu != null and main.shop_menu.visible:
		var tabs = main.shop_menu.get("_tabs")
		if tabs != null:
			for b in (tabs as Node).get_children():
				if b is Button and (b as Button).text == n.substr(9) and not (b as Button).is_queued_for_deletion():
					return b
		return null
	if n.begins_with("hot:"): # the hotbar square holding that item
		var item := n.substr(4)
		for i in mini(hud.HOTBAR, Game.slots.size()):
			if str(Game.slots[i]) == item and i < hud.slot_btns.size():
				return hud.slot_btns[i]
	return null


## Everything the guide card says now (for the checks).
func card_words() -> String:
	return card.words() if card != null else ""


# --- reading a lesson again, and the choice for new games ------------------------------------------

## Reads a finished lesson's steps again on the card, one at a time (Back, Next, Close).
func replay(id: String) -> void:
	if lesson_def(id).is_empty():
		return
	replaying = {"id": id, "i": 0}


func _show_replay() -> void:
	var l := lesson_def(str(replaying["id"]))
	var steps: Array = l.get("steps", [])
	var i := int(replaying["i"])
	if steps.is_empty() or i < 0 or i >= steps.size() or _card_hidden():
		if i >= steps.size() or steps.is_empty():
			replaying = {}
		card.visible = false
		return
	var cs: Dictionary = steps[i]
	var key := "replay:%s:%d" % [str(l.get("id", "")), i]
	if card.shown_key != key or not card.visible:
		var sp: Array = l.get("speaker", ["", ""])
		var keys: Array = []
		for k in cs.get("keys", []):
			var ks := str(k)
			keys.append(ks.substr(1) if ks.begins_with("=") else Keys.key_name(Keys.bound(ks)))
		var explain := str(cs.get("explain", ""))
		card.show_step(key, str(sp[1]), _face(str(sp[0])), i, steps.size(), str(l.get("title", "")), _fill(str(cs.get("text", ""))),
			keys, _fill(str(cs.get("why", explain))), true, true)
	_place_card()


func _on_replay_step(d: int) -> void:
	if replaying.is_empty():
		return
	if d == 0:
		replaying = {}
		card.hide_card()
		return
	var n := (lesson_def(str(replaying["id"])).get("steps", []) as Array).size()
	var i := int(replaying["i"]) + d
	if i >= n:
		replaying = {}
		card.hide_card()
		return
	replaying["i"] = maxi(0, i)


## The Objectives panel's "Lessons" row: a button for each lesson she was shown, to read it again.
func _lessons_list() -> void:
	var ob = main.objectives
	if ob == null or ob.get("panel") == null or not ob.panel.visible:
		return
	if _lessons_row == null:
		var vb: Node = ob.panel.get_child(0)
		var head: Label = main.hud._label("LESSONS · read one again", 13, main.hud.GOLD)
		head.name = "LessonsHead"
		_lessons_row = HFlowContainer.new()
		_lessons_row.name = "Lessons"
		_lessons_row.add_theme_constant_override("h_separation", 5)
		_lessons_row.add_theme_constant_override("v_separation", 5)
		_lessons_row.custom_minimum_size.x = 420.0
		vb.add_child(head)
		vb.move_child(head, vb.get_child_count() - 2)
		vb.add_child(_lessons_row)
		vb.move_child(_lessons_row, vb.get_child_count() - 2)
	var seen: Array = st().get("seen", [])
	var sig := ",".join(seen)
	if sig == _lessons_sig:
		return
	_lessons_sig = sig
	for c in _lessons_row.get_children():
		_lessons_row.remove_child(c)
		c.queue_free()
	(_lessons_row.get_parent().get_node("LessonsHead") as Control).visible = not seen.is_empty()
	_lessons_row.visible = not seen.is_empty()
	for id in seen:
		var l := lesson_def(str(id))
		if l.is_empty():
			continue
		var b: Button = main.hud._button(str(l.get("title", id)), replay.bind(str(id)))
		b.add_theme_font_size_override("font_size", 13)
		_lessons_row.add_child(b)


## The title screen gets "Tutorial popups for a new game" under New Game.
func _add_title_switch() -> void:
	var tb: Button = main.hud.get("title_new_btn")
	if tb == null or tb.get_parent() == null:
		return
	_title_check = CheckButton.new()
	_title_check.text = "Tutorial popups for a new game"
	_title_check.focus_mode = Control.FOCUS_NONE
	_title_check.tooltip_text = "Step-by-step guide cards. Turn off if you've played before."
	_title_check.button_pressed = new_games_on()
	_title_check.toggled.connect(func(v: bool):
		main.hud.click()
		set_new_games(v))
	_title_check.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tb.get_parent().add_child(_title_check)
	tb.get_parent().move_child(_title_check, tb.get_index() + 1)
