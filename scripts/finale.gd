extends Node
## Act 4, "Cast Off" (2026-12-08; data/finale.json, data/scenes/act4.scene, data/goals_act4.json).
## Nora is 100. Gran's last letter (Barbara's row) gives the pattern's last third and says where her
## needles are: under the loose floorboard by Gran's rocking chair (a click box beside the chair,
## `Floorboard`). Gran's bell rung in Frostfell Vale at dawn brings the Everlamb (this script's own
## node, the shorn sheep restyled small and gold with the five-star glow; not in data/wildlife.json),
## which gives three everfleece. The God Sweater is knitted at the chair in the knitting game at its
## hardest. Then the choice on the porch at dusk: wear it (25 again; 90% of her coins to the town),
## fold it away (her life told back from the save's numbers, then she plays on) or give it away (to
## Rebecca, or to Lily if the children stayed small).
##
## State is flags, each step its own: a4_started, a4_gran_letter, a4_needles (and needles_evergreen
## for quests.gd), a4_giant_met, a4_lamb_came, a4_everfleece (3), a4_knit_tries, a4_god_sweater,
## a4_knit_stars, a4_ending ("wear", "fold", "give") with boolean mirrors a4_end_wear/_fold/_give and
## a4_ended for the scenes (story.gd can't compare strings), a4_paid (the coins given, once),
## a4_given_to ("rebecca" or "lily"). Scenes test only the boolean ones.

const Data = preload("res://scripts/data.gd")
const Story = preload("res://scripts/story.gd")
const Stars = preload("res://scripts/stars.gd")
const WildAnimal = preload("res://scripts/wild_animal.gd")
const KnitCraft = preload("res://scripts/knit_craft.gd")
const KnitGame = preload("res://scripts/knit_game.gd")

const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const SOFT := Color(0.86, 0.80, 0.70)
const ENDINGS := ["wear", "fold", "give"]
## The villagers' closing talks (act4.scene), which the porch choice waits for.
const GOODBYES := ["a4_wren_close", "a4_rowan_close", "a4_lars_close", "a4_gary_close", "a4_giorgio_close", "a4_sabrina_close",
	"a4_steve_close", "a4_rebecca_close", "a4_barbara_close", "a4_rosa_sendoff"]

## Off in the autotest but for its own check (scripts/checks/finale_check.gd, --only=finale).
static var on := true

var main # main.gd
var data := {}
var spot: Floorboard # the click box by Gran's chair
var chair: Node3D
var lamb: Everlamb
var card: Control
var card_open := false
var hold_card := false # the check holds the card for its picture
var _card_rows: VBoxContainer
static var _tmpl := {} # scene id -> the ops as written, before the numbers were filled in (static: Story.scenes() is a static cache that outlives a reload, so a second Finale would copy filled-in ops)
var _t := 0.0
var _story_hooked := false
var _knitting := false
var last_hint := "" # what the last ring said (the check reads it)


func _ready() -> void:
	name = "Finale"
	data = Data.load_json("finale")
	main.extra_rows.append(_rows_for)
	main.extra_actions.append(_action)
	main.extra_ground_rows.append(_ground_rows)
	main.extra_ground_actions.append(_ground_action)
	main.extra_objectives.append(objectives)
	main.extra_panels.append(func() -> bool: return card_open)
	if main.get("quests") != null and main.quests.has_signal("rang"):
		main.quests.rang.connect(ring)


func line(k: String) -> String:
	return str((data.get("lines", {}) as Dictionary).get(k, k))


func live() -> bool:
	return on and Game.act >= 4 and Game.flag("act1_done") == true


func ending() -> String:
	return str(Game.flags.get("a4_ending", ""))


# --- each frame ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _story_hooked and main.story != null:
		main.story.scene_finished.connect(_on_scene_finished)
		_story_hooked = true
	if not live():
		if spot != null:
			spot.visible = false
			spot.set_live(false)
		if lamb != null and not on:
			_drop_lamb()
		return
	if lamb != null:
		lamb.step(delta)
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	start()
	_keep_spot()
	if main.story.is_playing() or main.hud.title_visible() or _knitting or card_open:
		return
	if Game.flag("a4_needles") == true and Game.flag("a4_giant_met") != true and in_vale(main.player.position):
		Game.set_flag("a4_giant_met")
		main.story.play("a4_giant")
		return
	if Game.flag("a4_god_sweater") == true and ending() == "" and Game.hour >= float(data.get("dusk", 17.5)) and goodbyes_ok() \
			and _flat(main.player.position).distance_to(porch2()) < float(data.get("porch_reach", 5.0)) \
			and int(Game.flags.get("a4_porch_day", -1)) != Game.day:
		begin_choice()
		return
	if lamb != null and not lamb.arriving and lamb.combed and lamb.global_position.distance_to(main.player.position) > 40.0:
		_drop_lamb()


## Once Act 4 has come: what earlier acts may have left unset (an old save, a skipped scene) is set,
## so nothing dead-ends, and the string flags get the mirrors the scenes can test.
func start() -> void:
	if Game.flag("a4_started") != true:
		Game.set_flag("a4_started")
		if Game.flag("a2_truth_told") != true:
			Game.set_flag("a2_truth_told")
	var kids := str(Game.flags.get("a3_children_choice", ""))
	Game.set_flag("a4_kids_stay", kids == "stay")
	Game.set_flag("a4_kids_grew", kids == "grow")


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func porch2() -> Vector2:
	var a: Array = data.get("porch", [9.8, 3.0])
	return Vector2(float(a[0]), float(a[1]))


func porch() -> Vector3:
	var p := porch2()
	return Vector3(p.x, 0.0, p.y)


# --- Gran's chair and the floorboard --------------------------------------------------------------

## Gran's own rocking chair: the first one in her furniture with nobody hired sitting in it.
func gran_chair() -> Node3D:
	for f in main.furniture:
		if is_instance_valid(f) and str(f.get("item_id")) == "rocking_chair":
			if main.workers != null and main.workers.has_method("sitter") and main.workers.sitter(f) != null:
				continue
			return f
	return null


func _keep_spot() -> void:
	var c := gran_chair()
	if c != chair or spot == null or not is_instance_valid(spot):
		if spot != null and is_instance_valid(spot):
			spot.queue_free()
		spot = null
		chair = c
		if chair == null:
			return
		spot = Floorboard.new()
		spot.name = "Floorboard"
		spot.finale = self
		spot.position = Vector3(0.95, 0.0, 0.2) # beside the chair, in its own space
		chair.add_child(spot)
		spot.build()
	spot.visible = true
	spot.set_live(true)


func spot_rows() -> Array:
	var out: Array = []
	if Game.flag("a4_needles") != true:
		if Game.flag("a4_gran_letter") == true:
			out.append(main._act("a4_lift", line("lift_row")))
		else:
			var r: Dictionary = main._act("a4_lift", line("lift_row"), false)
			r["sub"] = line("lift_wait")
			out.append(r)
		return out
	if Game.flag("a4_god_sweater") != true:
		var ok := int(Game.flags.get("a4_everfleece", 0)) >= int(data.get("fleece", 3))
		var r2: Dictionary = main._act("a4_knit", line("knit_row"), ok)
		if not ok:
			r2["sub"] = line("knit_needs")
		out.append(r2)
	elif ending() == "":
		var dusk := Game.hour >= float(data.get("dusk", 17.5))
		var r3: Dictionary = main._act("a4_porch", line("porch_row"), dusk and goodbyes_ok())
		if not goodbyes_ok():
			r3["sub"] = goodbyes_text("goodbyes_wait")
		elif not dusk:
			r3["sub"] = line("porch_wait")
		out.append(r3)
	for e in ENDINGS:
		if Game.flag("a4_seen_" + e) == true:
			var r4: Dictionary = main._act("a4_remember_" + e, line("remember_" + e))
			r4["group"] = line("remember")
			out.append(r4)
	return out


func spot_action(id: String) -> void:
	match id:
		"a4_lift":
			if Game.flag("a4_gran_letter") == true and Game.flag("a4_needles") != true:
				main.story.play("a4_floorboard")
		"a4_knit":
			start_knit()
		"a4_porch":
			begin_choice()
		_:
			if id.begins_with("a4_remember_"):
				remember(id.substr(12))


# --- Barbara's letter, the keepers -----------------------------------------------------------------

func _rows_for(v) -> Array:
	if not live() or v == null:
		return []
	var vid := str(v.get("vid")) if v.get("vid") != null else ""
	if vid == "barbara" and Game.flag("a4_gran_letter") != true:
		return [main._act("a4_letter", line("letter_row"))]
	var keeper := _keeper_kind(v)
	if keeper != "" and int(Game.flags.get("a4_everfleece", 0)) > 0 and Game.flag("a4_god_sweater") != true:
		var done_flag := "a4_dyed" if keeper == "witch" else "a4_blessed"
		if Game.flag(done_flag) != true:
			return [main._act("a4_show_" + keeper, "Show her the everfleece" if keeper == "witch" else "Show him the everfleece")]
	return []


## "witch" for Thistle, "winter" for the Spirit, else "".
func _keeper_kind(v) -> String:
	if v.get("hamlet_id") == null:
		return ""
	var h := str(v.get("hamlet_id"))
	if h == "hexwood":
		return "witch"
	if h == "rimefall":
		return "winter"
	return ""


func _action(_v, id: String) -> bool:
	match id:
		"a4_letter":
			main.story.play("a4_letter")
			return true
		"a4_show_witch":
			main.story.play("a4_thistle")
			return true
		"a4_show_winter":
			main.story.play("a4_spirit")
			return true
	return false


# --- the bell and the Everlamb ---------------------------------------------------------------------

func vale_rect() -> Rect2:
	var r: Dictionary = main.regions.defs.get("frostfell", {}) if main.regions != null else {}
	var w: Array = r.get("walk", [4.0, -144.0, 112.0, 46.0])
	return Rect2(float(w[0]), float(w[1]), float(w[2]), float(w[3]))


func in_vale(p: Vector3) -> bool:
	return vale_rect().has_point(_flat(p))


## A spot to send her to in the vale: the open cell nearest its middle (read from the grid each time).
func vale_spot() -> Vector3:
	var r := vale_rect()
	var c := Vector3(r.get_center().x, 0.0, r.get_center().y)
	for ring in range(0, 40):
		for a in 16:
			var p := c + Vector3(cos(a * TAU / 16.0), 0.0, sin(a * TAU / 16.0)) * float(ring) * 1.5
			if r.has_point(_flat(p)) and main._walkable(main._cell(p)):
				return p
	return c


func _ground_rows(g: Vector3) -> Array:
	if not live():
		return []
	var out: Array = []
	if Game.flag("has_bell") == true and in_vale(g) and not (main.get("quests") != null and main.quests.has_signal("rang")):
		out.append(main._act("a4_ring", line("bell_row")))
	if Game.flag("a4_god_sweater") == true and ending() == "" and _flat(g).distance_to(porch2()) < float(data.get("porch_reach", 5.0)):
		var dusk := Game.hour >= float(data.get("dusk", 17.5))
		var r: Dictionary = main._act("a4_porch", line("porch_row"), dusk and goodbyes_ok())
		if not goodbyes_ok():
			r["sub"] = goodbyes_text("goodbyes_wait")
		elif not dusk:
			r["sub"] = line("porch_wait")
		out.append(r)
	return out


func _ground_action(id: String, _g: Vector3) -> bool:
	match id:
		"a4_ring":
			ring(main.player.position, Game.hour)
			return true
		"a4_porch":
			begin_choice()
			return true
	return false


## Gran's bell rung at `pos` at `hour` (quests.gd's signal, or the ground row).
func ring(pos: Vector3, hour: float) -> void:
	if not live():
		return
	var dawn: Array = data.get("dawn", [5.0, 7.0])
	if not in_vale(pos):
		last_hint = "place"
	elif Game.flag("a4_lamb_came") == true and int(Game.flags.get("a4_everfleece", 0)) >= int(data.get("fleece", 3)):
		last_hint = "done"
	elif hour < float(dawn[0]) or hour >= float(dawn[1]):
		last_hint = "hour"
	else:
		last_hint = "came"
		call_lamb(pos)
		return
	main.hud.announce(line("hint_" + last_hint))


func call_lamb(pos: Vector3) -> void:
	_drop_lamb()
	var cfg: Dictionary = data.get("lamb", {})
	lamb = Everlamb.new()
	lamb.finale = self
	lamb.name = "Everlamb"
	main.add_child(lamb)
	lamb.build(cfg)
	var dist := float(cfg.get("appear", 14.0))
	var r := vale_rect()
	var at := pos
	for k in 16: # a spot in the vale, a fair way off, on open ground
		var a := k * TAU / 16.0
		var p := pos + Vector3(cos(a), 0.0, sin(a)) * dist
		if r.has_point(_flat(p)) and main._walkable(main._cell(p)):
			at = p
			break
	lamb.position = Vector3(at.x, _gy(at), at.z)
	lamb.arriving = true
	main.player.path = []
	Game.set_flag("a4_lamb_came")


func _gy(p: Vector3) -> float:
	return main.regions.ground_y(p.x, p.z) if main.regions != null else 0.0


func lamb_arrived() -> void:
	main.story.play("a4_everlamb")


func comb() -> void:
	if lamb == null or lamb.combed:
		return
	lamb.combed = true
	Game.flags["a4_everfleece"] = int(data.get("fleece", 3))
	main.hud.announce(line("combed"))
	main.story.play("a4_combed")


func _drop_lamb() -> void:
	if lamb != null and is_instance_valid(lamb):
		lamb.queue_free()
	lamb = null


# --- the God Sweater ------------------------------------------------------------------------------

func can_knit() -> bool:
	return live() and Game.flag("a4_needles") == true and Game.flag("a4_god_sweater") != true \
		and int(Game.flags.get("a4_everfleece", 0)) >= int(data.get("fleece", 3)) and not _knitting


## The longest song of the hardest difficulty there is.
static func hardest_song() -> String:
	var best := ""
	var key := Vector2i(-1, -1)
	for s in KnitGame.load_songs():
		var k := Vector2i(int(s["difficulty"]), (s["notes"] as Array).size())
		if k.x > key.x or (k.x == key.x and k.y > key.y):
			key = k
			best = str(s["id"])
	return best


func start_knit() -> void:
	if not can_knit() or chair == null:
		return
	var cfg: Dictionary = data.get("knit", {})
	_knitting = true
	var first := int(Game.flags.get("a4_knit_tries", 0)) == 0
	var testing: bool = main._autotest_dir != ""
	var opts := {"best": Game.flag("knit_best", {}), "auto": testing, "fast": 11.0 if testing else 1.0, "silent": testing,
		"settle": int(cfg.get("settle", 3)), "least": 1, "what": "God Sweater", "tier_text": "The God Sweater",
		"skip_seconds": float(cfg.get("skip_seconds", 20.0))}
	opts.merge(KnitCraft.level_opts(int(cfg.get("level", 6))), true)
	if first:
		opts["song"] = hardest_song() # the first time she plays it through: no skipping the God Sweater
	else:
		if testing:
			opts["skip_now"] = true # the check takes autopilot straight off
		else:
			opts["ask"] = true # after a first go, autopilot is allowed
	main.knit.finished.disconnect(main._on_knit_finished)
	main.knit.finished.connect(_on_knit)
	main.set("_knit_clock_was", Game.time_running)
	Game.time_running = false
	main.player.quiet_needles = true
	main.player.start_activity("Knitting", 100000.0, Callable(), main._seat_point(chair), chair.rotation.y)
	main._knit_frame(true)
	main.knit.open(opts)


func _on_knit(res: Dictionary) -> void:
	main.knit.finished.disconnect(_on_knit)
	main.knit.finished.connect(main._on_knit_finished)
	_knitting = false
	Game.time_running = bool(main.get("_knit_clock_was"))
	main.player.quiet_needles = false
	main.player.cancel_activity()
	main._knit_frame(false)
	if bool(res.get("cancelled", false)):
		main.hud.announce("You put Gran's needles down. The everfleece waits.")
		return
	Game.flags["a4_knit_tries"] = int(Game.flags.get("a4_knit_tries", 0)) + 1
	var stars := clampi(int(res.get("stars", 1)), 1, 5)
	Game.flags["a4_knit_stars"] = stars
	Game.set_flag("a4_knit_great", stars >= 4)
	Game.set_flag("a4_knit_poor", stars <= 2)
	Game.set_flag("a4_god_sweater")
	if not Game.flags.has("a4_god_day"):
		Game.flags["a4_god_day"] = Game.day
	main.story.play("a4_knit_done")


# --- the choice and the endings ------------------------------------------------------------------

func keep_of(coins: int) -> int:
	return int(floor(float(coins) * float(data.get("keep_share", 0.1))))


static func _n(n: int, noun: String) -> String:
	return "%d %s%s" % [n, noun, "" if n == 1 else "s"]


func tokens() -> Dictionary:
	var coins: int = Game.coins
	var keep := keep_of(coins)
	var wild: int = main.wildlife.penned_list().size() if main.wildlife != null else 0
	var earned := 0
	var led: Variant = Game.flags.get("ledger", {})
	if led is Dictionary and (led as Dictionary).get("total") is Dictionary:
		for k in ((led as Dictionary)["total"] as Dictionary):
			earned += int(((led as Dictionary)["total"] as Dictionary)[k])
	var friends: Array = []
	for id in Game.friends:
		friends.append([Game.hearts(str(id)), str(id)])
	friends.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	var names: Array = []
	for f in friends.slice(0, 3):
		var v = main._villager(str(f[1]))
		names.append(str(v.display_name()) if v != null and v.has_method("display_name") else str(f[1]).capitalize())
	var close := "nobody in particular" if names.is_empty() else (", ".join(names.slice(0, names.size() - 1)) + (" and " if names.size() > 1 else "") + str(names[-1]))
	return {"coins": coins, "price": coins - keep, "keep": keep, "paid": int(Game.flags.get("a4_paid", coins - keep)),
		"days": Game.day, "knits": Game.knit_xp, "animals": Game.sheep_count + wild, "earned": earned,
		"days_s": _n(Game.day, "day"), "knits_s": _n(Game.knit_xp, "sweater"), "animals_s": _n(Game.sheep_count + wild, "animal"),
		"friends": close, "town": str(Game.flags.get("town_name", "Maple Grove"))}


## Fills {price}, {days} and the rest into a scene's lines from the save, keeping the text as written.
func prime(id: String) -> void:
	var sc: Dictionary = Story.scenes().get(id, {})
	if sc.is_empty():
		return
	if not _tmpl.has(id):
		_tmpl[id] = (sc["ops"] as Array).duplicate(true)
	var tk := tokens()
	var ops: Array = (_tmpl[id] as Array).duplicate(true)
	for op in ops:
		for key in ["text", "prompt"]:
			if (op as Dictionary).has(key):
				op[key] = str(op[key]).format(tk)
		if (op as Dictionary).has("options"):
			for o in op["options"]:
				o["text"] = str(o["text"]).format(tk)
	sc["ops"] = ops


## The villagers' closing talks heard so far (a4_*_close and Rosa's send-off).
func goodbyes() -> int:
	var n := 0
	for id in GOODBYES:
		if Game.flag("seen_" + id) == true:
			n += 1
	return n


## The porch choice waits for her goodbyes: `goodbyes` closing talks heard, or `goodbyes_days` days
## after the God Sweater was knitted, whichever comes first, so it can never deadlock.
func goodbyes_ok() -> bool:
	if goodbyes() >= int(data.get("goodbyes", 5)):
		return true
	var d: Variant = Game.flags.get("a4_god_day", null)
	return d != null and Game.day - int(d) >= int(data.get("goodbyes_days", 6))


func goodbyes_text(key: String) -> String:
	return line(key) % [mini(goodbyes(), int(data.get("goodbyes", 5))), int(data.get("goodbyes", 5))]


func begin_choice() -> void:
	if not live() or Game.flag("a4_god_sweater") != true or ending() != "" or main.story.is_playing() or not goodbyes_ok():
		return
	Game.flags["a4_porch_day"] = Game.day # asked once an evening; the row asks again
	for k in ["a4_pick_wear", "a4_pick_fold", "a4_pick_give", "a4_pick_lily"]:
		Game.flags.erase(k)
	prime("a4_choice")
	main.story.play("a4_choice")


func _on_scene_finished(id: String) -> void:
	match id:
		"a4_choice":
			for e in ["wear", "fold", "give", "lily"]:
				if Game.flag("a4_pick_" + e) == true:
					choose("give" if e == "lily" else e, "lily" if e == "lily" else "rebecca")
					return
		"a4_end_wear", "a4_end_fold", "a4_end_give":
			show_card(id.substr(7))


## Makes the ending (once) and plays its scene.
func choose(e: String, to := "rebecca") -> void:
	if not e in ENDINGS or ending() != "":
		return
	if e == "wear" and not Game.flags.has("a4_paid"):
		var keep := keep_of(Game.coins)
		var paid: int = Game.coins - keep
		Game.flags["a4_paid"] = paid
		Game.coins = keep # a gift to the town: not a sale, not income, not on the ledger
		if main.get("reputation") != null and main.reputation.has_method("add"):
			main.reputation.add("god_sweater", float(data.get("reputation", 25.0)))
	if e == "give":
		Game.flags["a4_given_to"] = to
		Game.set_flag("a4_gave_lily", to == "lily")
	Game.flags["a4_ending"] = e
	Game.set_flag("a4_end_" + e)
	Game.set_flag("a4_ended")
	if main.act_frame != null:
		main.act_frame.apply_model()
	remember(e)


## Plays an ending's scene again (from the floorboard's "Remember…" rows, and the first time).
func remember(e: String) -> void:
	if not e in ENDINGS or main.story.is_playing():
		return
	Game.set_flag("a4_seen_" + e)
	prime("a4_end_" + e)
	main.story.play("a4_end_" + e)


func card_lines(e: String) -> Array:
	var tk := tokens()
	var out: Array = []
	for l in (data.get("lines", {}) as Dictionary).get("card_" + e, []):
		out.append(str(l).format(tk))
	return out


func show_card(e: String) -> void:
	if card == null:
		_build_card()
	for c in _card_rows.get_children():
		c.queue_free()
	var hud: Node = main.hud
	var lines := card_lines(e)
	for i in lines.size():
		var l: Label = hud._label(str(lines[i]), 30 if i == 0 else (19 if i == 1 else 16), GOLD if i == 0 else (TEXT if i == 1 else SOFT))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(480, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_rows.add_child(l)
	var b: Button = hud._button(line("keep_playing") if e == "fold" else line("continue"), close_card)
	b.custom_minimum_size = Vector2(180, 36)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card_rows.add_child(b)
	card.visible = true
	card.move_to_front()
	card_open = true
	await get_tree().process_frame
	card.move_to_front() # anything the story's end added to the HUD this frame goes under it
	var t := 0.0
	while card_open:
		await get_tree().process_frame
		t += get_process_delta_time()
		if main.story.auto and not hold_card and t > 0.3:
			close_card()
	card.visible = false
	if e == "fold" and Game.flags.get("a4_fold_slept", -1) != Game.day:
		keep_playing()


## After the folded ending: the next morning, on her porch, as if nothing had ended. Nothing is locked.
func keep_playing() -> void:
	Game.sleep()
	Game.flags["a4_fold_slept"] = Game.day
	main.player.path = []
	main.player.position = porch()
	main.cam_target = main.player.position


func close_card() -> void:
	card_open = false


func _build_card() -> void:
	var hud: Node = main.hud
	card = Control.new()
	card.name = "FinaleCard"
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", hud._sb(Color(0.16, 0.12, 0.09, 0.95), 14, GOLD, 30.0))
	panel.custom_minimum_size = Vector2(540, 0)
	_card_rows = VBoxContainer.new()
	_card_rows.add_theme_constant_override("separation", 10)
	panel.add_child(_card_rows)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(panel)
	card.add_child(centre)
	card.visible = false
	hud.root.add_child(card) # in the HUD's own root, as acts.gd's card is, and brought to the front each time it shows (journey check)


func _input(e: InputEvent) -> void:
	if card_open and e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo \
			and (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
		close_card()
		get_viewport().set_input_as_handled()


# --- the Objectives list -------------------------------------------------------------------------

func objectives() -> Array:
	if not live() or ending() != "":
		return []
	var o := func(id: String, text: String, target) -> Dictionary:
		return {"id": id, "kind": "main", "text": text, "target": target}
	if Game.flag("a4_gran_letter") != true:
		return [o.call("a4_letter", line("obj_letter"), main._villager("barbara"))]
	if Game.flag("a4_needles") != true:
		return [o.call("a4_floor", line("obj_floor"), spot if spot != null else chair)]
	if int(Game.flags.get("a4_everfleece", 0)) < int(data.get("fleece", 3)):
		if lamb != null and not lamb.combed:
			return [o.call("a4_comb", line("obj_comb"), lamb)]
		return [o.call("a4_vale", line("obj_vale"), vale_spot())]
	if Game.flag("a4_god_sweater") != true:
		return [o.call("a4_knit", line("obj_knit"), spot if spot != null else chair)]
	if not goodbyes_ok():
		var who = null
		for id in GOODBYES:
			if Game.flag("seen_" + id) != true and who == null:
				who = main._villager(str(id).trim_prefix("a4_").get_slice("_", 0))
		return [o.call("a4_goodbyes", goodbyes_text("obj_goodbyes"), who)]
	return [o.call("a4_porch", line("obj_porch"), porch())]


# --- the click box beside Gran's chair -------------------------------------------------------------

class Floorboard extends Node3D:
	var finale
	var _box: StaticBody3D
	var _board: MeshInstance3D

	func build() -> void:
		_board = MeshInstance3D.new() # a stand-in: one board, a shade darker, a hair proud of the floor
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.02, 0.9)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.36, 0.25, 0.16)
		mat.roughness = 0.85
		bm.material = mat
		_board.mesh = bm
		_board.position.y = 0.01
		add_child(_board)
		_box = StaticBody3D.new()
		_box.collision_layer = 2
		_box.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.5, 0.25, 1.0)
		cs.shape = bs
		cs.position.y = 0.12
		_box.add_child(cs)
		_box.set_meta("target", self)
		add_child(_box)

	func set_live(on: bool) -> void:
		if _box:
			_box.collision_layer = 2 if on else 0

	func display_name() -> String:
		return finale.line("spot_name_open") if Game.flag("a4_needles") == true else finale.line("spot_name")

	func ke_actions() -> Array:
		return finale.spot_rows() if finale.live() else []

	func ke_action(id: String) -> void:
		finale.spot_action(id)

	func stand_point() -> Vector3:
		return to_global(Vector3(0.0, 0.0, 0.9))


# --- the Everlamb ----------------------------------------------------------------------------------

class Everlamb extends Node3D:
	var finale
	var arriving := false
	var combed := false
	var _model: Node3D
	var _anim: AnimationPlayer
	var _speed := 0.9
	var _stop := 1.6

	func build(cfg: Dictionary) -> void:
		_speed = float(cfg.get("speed", 0.9))
		_stop = float(cfg.get("stop", 1.6))
		var ps: PackedScene = load(str(cfg.get("model", "res://assets/props/sheep_woolly.glb")))
		if ps != null:
			_model = ps.instantiate() as Node3D
			add_child(_model)
			WildAnimal.restyle(_model, {"model_scale": float(cfg.get("model_scale", 0.55)), "tint": str(cfg.get("tint", "#fff1c8"))})
			var gl := float(cfg.get("glow", 0.0)) # its coat glows faintly through its own map, so it reads in the dawn light (journey check)
			if gl > 0.0:
				for mi in _model.find_children("*", "MeshInstance3D", true, false):
					var inst := mi as MeshInstance3D
					if inst.mesh == null:
						continue
					for i in inst.mesh.get_surface_count():
						var mat := inst.get_active_material(i)
						if mat is StandardMaterial3D:
							var own := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
							own.emission_enabled = true
							own.emission = Color.html(str(cfg.get("tint", "#fff1c8")))
							own.emission_texture = own.albedo_texture
							own.emission_energy_multiplier = gl
							inst.set_surface_override_material(i, own)
			var aps := _model.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty():
				_anim = aps[0] as AnimationPlayer
		var was: bool = Stars.on
		Stars.on = true # its glow is the five-star one, whatever the switch says
		Stars.badge(self, 5, 0.9, 1.4)
		Stars.on = was
		var badge := get_node_or_null("StarBadge")
		if badge != null and badge.get_node_or_null("Stars") != null:
			var word: Node = badge.get_node("Stars") # no stars over it: it isn't graded
			word.remove_from_group("star_label")
			word.queue_free()
		var body := StaticBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6, 0.7, 0.9)
		cs.shape = bs
		cs.position.y = 0.35
		body.add_child(cs)
		body.set_meta("target", self)
		add_child(body)
		_play("Idle")

	func _play(n: String) -> void:
		if _anim != null and _anim.has_animation(n) and _anim.current_animation != n:
			_anim.play(n)

	func glows() -> bool:
		return get_node_or_null("StarBadge/StarGlow") != null

	func step(delta: float) -> void:
		var p: Vector3 = finale.main.player.position
		var to := Vector3(p.x - position.x, 0.0, p.z - position.z)
		if to.length() > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, delta * 3.0))
		if not arriving:
			_play("Idle")
			return
		if to.length() <= _stop:
			arriving = false
			_play("Idle")
			finale.lamb_arrived()
			return
		_play("Walk")
		var mv := to.normalized() * _speed * delta * (6.0 if finale.main._autotest_dir != "" else 1.0)
		position += mv
		position.y = finale._gy(position)

	func display_name() -> String:
		return finale.line("lamb_name")

	func ke_actions() -> Array:
		if combed or arriving:
			return []
		return [finale.main._act("a4_comb", finale.line("comb_row"))]

	func ke_action(id: String) -> void:
		if id == "a4_comb":
			finale.comb()

	func stand_point() -> Vector3:
		return position + (finale.main.player.position - position).normalized() * 0.9
