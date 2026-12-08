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


func _ready() -> void:
	name = "Tutorial"
	data = Data.load_json("tutorial")


# --- state -----------------------------------------------------------------------------------------

func st() -> Dictionary:
	var d: Variant = Game.flags.get("tutorial")
	if not (d is Dictionary):
		d = {"done": [], "lesson": "", "step": 0, "base": {}, "told": []}
		Game.flags["tutorial"] = d
	return d as Dictionary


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


func active() -> bool:
	return on and main != null and Game.flag("act1_done") == true and st().get("off", false) != true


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
		"rep_picked": int(_rep_flag("picked")), "rep_binned": int(_rep_flag("binned")), "rep_level": _rep_level(), "rings": int(_q_flag("rings"))}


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


## Whether step `id` of the running lesson is true now.
func step_done(id: String) -> bool:
	var b: Dictionary = st().get("base", {})
	match id:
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


func _knit_menu_open() -> bool:
	return main.knit_menu != null and main.knit_menu.visible


## Whether a lesson may start now.
func _may_start(l: Dictionary) -> bool:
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
	return true


## A veteran's save: the lesson is already learnt.
func _learnt(l: Dictionary) -> bool:
	var s: Variant = l.get("skip_if", {})
	if not (s is Dictionary):
		return false
	var d := s as Dictionary
	if d.has("stat_at_least"):
		var a: Array = d["stat_at_least"]
		return EmpireGoals.stat(str(a[0])) >= int(a[1])
	if d.has("knit_at_least"):
		return Game.knit_xp >= int(d["knit_at_least"])
	if d.has("walls_at_least"):
		return _built_walls().size() >= int(d["walls_at_least"])
	if d.has("flag"):
		return Game.flag(str(d["flag"])) == true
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
			_say_card(str(po[0]), str(po[1]), str(po[2]), 22.0)
		return
	_cards()
	var s := st()
	if str(s.get("lesson", "")) == "":
		if gap > 0.0:
			return
		for l in lessons():
			var ld := l as Dictionary
			var id := str(ld.get("id", ""))
			if is_done(id):
				continue
			if _learnt(ld):
				_finish(id, false)
				continue
			if _may_start(ld):
				_begin(id)
				break
		if str(s.get("lesson", "")) == "":
			return
	# move on past every step already true
	var guard := 0
	while guard < 12:
		guard += 1
		var cs := current_step()
		if cs.is_empty():
			break
		var done := step_done(str(cs["id"]))
		if not done and cs.get("optional", false) == true and int(main.mode) != 1 and step_done("floor") and str(cs["id"]) == "paint":
			done = true # she's left Build & Buy: the optional last step is hers to skip
		if not done:
			break
		s["step"] = step_index() + 1
		hold = float(current().get("step_hold", 0.0))
		if step_index() >= (current().get("steps", []) as Array).size():
			_finish(str(s["lesson"]), true)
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


func _finish(id: String, show: bool) -> void:
	var s := st()
	var d: Array = s.get("done", [])
	if not d.has(id):
		d.append(id)
	s["done"] = d
	s["lesson"] = ""
	s["step"] = 0
	var l := lesson_def(id)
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
	if not active():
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
	if not active() or not yielding:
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
