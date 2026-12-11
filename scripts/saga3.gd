extends Node
## Act 3, "The Whole Cloth" (2026-12-08; docs/STORY_BIBLE.md, data/saga3.json, data/scenes/act3.scene).
## Nora at 75. Wren asks her to be mayor (an election against Gary, or a quiet hand-over when Wren likes
## her enough); as mayor she answers the town's petitions at "the mayor's desk" (a row on Wren, a panel
## of its own); she decides whether Lily and Pip may grow up; she reconciles Thistle and the Spirit of
## Winter, who turn out to be married (the starlight needles); each villager has two scenes; her partner
## offers to grow old with her; Barbara brings Gran's letter at seventy-five.
##
## Scenes only read flags, hearts and the hour, so this module works out the flags they wait for (see the
## header of act3.scene): a3_open, the day gates a3_dN, her partner, her reading, whether the cauldron
## feud is settled, the election's count, and the waits between beats. It plays the keepers' scenes from
## rows on their menus (a talk trigger never reaches a keeper), and the children's from the desk.
## State: Game.flags["saga3"] ({"start", "answered": {petition: option}, "desk_day", "called_day",
## "gary_day", "mayor_day", "children_day"}) plus the a3_* flags. Every line and number is a DRAFT.

const Data = preload("res://scripts/data.gd")
const ItemReveal = preload("res://scripts/item_reveal.gd")
const WinterSpirit = preload("res://scripts/winter_spirit.gd")
const Town = preload("res://scripts/town.gd")

## Off in the autotest but for its own check (scripts/checks/saga3_check.gd, --only=saga3).
static var on := true

var main: Node
var data: Dictionary = {}
var panel: PanelContainer
var _title: Label
var _body: Label
var _opts: VBoxContainer
var _decided: Label
var _result := ""
var _t := 0.0


func _ready() -> void:
	name = "Saga3"
	data = Data.load_json("saga3")
	if main == null:
		return
	main.extra_rows.append(_rows)
	main.extra_actions.append(_action)
	main.extra_panels.append(func() -> bool: return panel != null and panel.visible)
	main.extra_keys.append(_key)
	main.extra_objectives.append(objectives)
	if main.story:
		main.story.scene_finished.connect(_on_scene_finished)
	Game.day_started.connect(_on_day_started)


func _on_day_started(_d = null) -> void: # recount at once after sleep, not on the next tick
	if on and main != null and active():
		update()


func line(key: String) -> String:
	return str(data.get("lines", {}).get(key, key))


static func st() -> Dictionary:
	var s: Variant = Game.flags.get("saga3", null)
	if not s is Dictionary:
		s = {}
		Game.flags["saga3"] = s
	var d: Dictionary = s
	if not d.get("answered") is Dictionary:
		d["answered"] = {}
	return d


static func f(n: String) -> bool:
	var v: Variant = Game.flags.get(n, null)
	return v != null and not (v is bool and v == false)


func active() -> bool: # Act 3 only: its leftover talks and objectives would be odd in Act 4 (the outcome flags stay)
	return Game.act == 3 and Game.flag("act1_done") == true


# --- the poll --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or main == null or not on:
		return
	_t = 0.5
	if Game.act > 3 and Game.flags.has("a3_open"): # the act is over: its unplayed talks stop (they need a3_open)
		Game.flags.erase("a3_open")
	if main.title_on or not active():
		return
	update()
	_near_fountain()


## Works out every flag the scenes wait for. Safe to call at any time (the check calls it).
func update() -> void:
	var s := st()
	if not s.has("start"): # the act's own first day, or today for an old save already in Act 3
		var alog: Dictionary = Game.flags.get("acts_log", {}) if Game.flags.get("acts_log", {}) is Dictionary else {}
		var e: Variant = alog.get("3", null)
		s["start"] = int((e as Dictionary).get("day", Game.day)) if e is Dictionary else Game.day
	Game.flags["a3_open"] = true
	_adopt_vote_win()
	if not f("a2_truth_told"): # Act 2's story skipped (an old save): nothing here may wait on it
		Game.flags["a2_truth_told"] = true
	var d := Game.day - int(s["start"])
	var every := int(data.get("day_every", 2))
	var n := every
	while n <= int(data.get("day_max", 20)):
		if d >= n:
			Game.flags["a3_d%d" % n] = true
		n += every
	# her partner now
	var pid := _partner()
	for p in ["rowan", "lars", "gary"]:
		Game.flags["a3_pt_" + p] = pid == p
	Game.flags["a3_pt_none"] = pid == ""
	# her reading (Sabrina's books)
	var done_books := 0
	var bk: Variant = Game.flags.get("books", {})
	if bk is Dictionary:
		for k in bk:
			if bk[k] is Dictionary and (bk[k] as Dictionary).get("done", false) == true:
				done_books += 1
	Game.flags["a3_reader"] = done_books >= int(data.get("reader_books", 3))
	Game.flags["a3_reader_big"] = done_books >= int(data.get("reader_big_books", 8))
	Game.flags["a3_witch_ok"] = witch_ok()
	# the election
	if f("a3_election_called") and not s.has("called_day"):
		s["called_day"] = Game.day
	if s.has("called_day") and Game.day - int(s["called_day"]) >= int(data.get("election_wait", 2)):
		Game.flags["a3_election_day"] = true
	if f("a3_election_day") and not f("a3_election_done"):
		var c := count()
		var half := (int(c["nora"]) + int(c["gary"])) / 2.0
		Game.flags["a3_win_any"] = float(c["nora"]) > half
		Game.flags["a3_win_good"] = float(c["nora"]) + float(c["speech"]) > half
	if f("a3_gary_mayor") and not s.has("gary_day"):
		s["gary_day"] = Game.day
	if s.has("gary_day") and Game.day - int(s["gary_day"]) >= int(data.get("gary_term", 1)):
		Game.flags["a3_gary_quits_due"] = true
	if f("a3_mayor") and not s.has("mayor_day"):
		s["mayor_day"] = Game.day
	if s.has("mayor_day"):
		if Game.day - int(s["mayor_day"]) >= int(data.get("wren_rest_wait", 2)):
			Game.flags["a3_wren_rest_due"] = true
		if Game.day - int(s["mayor_day"]) >= int(data.get("feast_wait", 1)):
			Game.flags["a3_feast_due"] = true
	if f("a3_desk_open") and not s.has("desk_day"):
		s["desk_day"] = Game.day
	if answered_n() >= int(data.get("children_after", 2)):
		Game.flags["a3_children_petition"] = true
	if f("a3_children_decided"):
		if not s.has("children_day"):
			s["children_day"] = Game.day
		if Game.day - int(s["children_day"]) >= int(data.get("children_wait", 2)):
			Game.flags["a3_children_payoff_due"] = true
	if f("a3_reconciled"):
		_settle_cauldron()
	Game.flags["saga3"] = s


## She won the town's monthly vote in Act 2 (town_vote.gd): she is mayor already, so Wren's ask, the quiet
## hand-over, Gary's run and the election never play (their scenes also require !vote_won) and the act goes
## on to Wren as deputy and the mayor's desk, as after an election win. Idempotent, and it never touches a
## road to the chain that Act 3 itself took.
func _adopt_vote_win() -> void:
	if not f("vote_won"):
		return
	if not f("a3_mayor"):
		Game.flags["a3_mayor"] = true
	for k in ["a3_mayor_asked", "a3_election_done", "a3_win_any"]:
		Game.flags[k] = true
	if not Game.flags.has("a3_mayor_route"):
		Game.flags["a3_mayor_route"] = "elected"
	Game.flags["deed_became_mayor"] = true


func _partner() -> String:
	var p: Variant = Game.flags.get("partner", null)
	return str((p as Dictionary).get("id", "")) if p is Dictionary else ("" if p == null else str(p))


## The cauldron feud (winter_spirit.gd) is settled, or never began: only then may the reconciliation
## start. Mid-quest or cursed, the Objectives list says to finish that first.
func witch_ok() -> bool:
	var stg := WinterSpirit.stage()
	return not WinterSpirit.cursed() and (stg == "" or stg == "done")


## Reconciled before the town ever asked about the storms: the theft must never start afterwards, so the
## Spirit's questline is written as finished (no curse: that is started only by handing the pot over).
func _settle_cauldron() -> void:
	if WinterSpirit.stage() != "":
		return
	Game.flags["winter_storm_seen"] = Game.day
	Game.flags["winter_asked"] = true
	Game.flags["winter_eased"] = true
	Game.flags["winter_quest"] = {"stage": "done", "done_day": Game.day, "via": "a3_reconciled"}


## The count: each villager in `voters` with heart_need hearts votes Nora, the rest Gary; the townsfolk
## split by the town's reputation level (out of 5), townsfolk_default for her without that module.
func count() -> Dictionary:
	var e: Dictionary = data.get("election", {})
	var nora := 1
	var gary := 1 # each votes for themselves
	for v in e.get("voters", []):
		if Game.hearts(str(v)) >= int(e.get("heart_need", 2)):
			nora += 1
		else:
			gary += 1
	var tf := int(e.get("townsfolk", 7))
	var tn := int(e.get("townsfolk_default", 3))
	var rep = main.get("reputation") if main else null
	if rep != null and rep.has_method("level"):
		tn = clampi(int(round(tf * float(rep.level()) / 5.0)), 0, tf)
	nora += tn
	gary += tf - tn
	return {"nora": nora, "gary": gary, "speech": int(e.get("speech", 3))}


func _on_scene_finished(id: String) -> void:
	if id == "a3_election" and main and main.hud:
		var c := count()
		var nv := int(c["nora"]) + (int(c["speech"]) if f("a3_speech_good") else 0)
		var total := int(c["nora"]) + int(c["gary"])
		main.hud.announce(line("count_toast") % [nv, total - nv])


## Walking up to the fountain itself (wherever the world editor put it) at dusk plays the meeting too:
## the area in data/areas.json is a fixed rectangle.
func _near_fountain() -> void:
	if not f("a3_meeting_set") or f("a3_reconciled") or main.story.is_playing() or main.sleeping:
		return
	if Game.hour < 17.0 or not f("a3_d10") or main.player.position.distance_to(fountain()) > 9.0:
		return
	main.story.play("a3_fountain")


func fountain() -> Vector3:
	for b in Town.built:
		if str(b[1]) == "fountain" and is_instance_valid(b[0]):
			return (b[0] as Node3D).global_position
	return Vector3(Town.FOUNTAIN)


# --- the mayor's desk: petitions --------------------------------------------------------------------

func answered_n() -> int:
	return (st()["answered"] as Dictionary).size()


## The petitions on the desk so far: one more every petition_every days from the desk's first day; the
## children's once children_after have been answered.
func arrived() -> Array:
	var s := st()
	if not s.has("desk_day"):
		return []
	var n := 1 + (Game.day - int(s["desk_day"])) / maxi(1, int(data.get("petition_every", 2)))
	var out: Array = []
	for p in data.get("petitions", []):
		if p.has("scene"):
			if f("a3_children_petition"):
				out.append(p)
			continue
		if out.filter(func(q): return not q.has("scene")).size() < n:
			out.append(p)
	return out


func is_answered(p: Dictionary) -> bool:
	if p.has("done_flag"):
		return f(str(p["done_flag"]))
	return (st()["answered"] as Dictionary).has(str(p["id"]))


func waiting() -> Array:
	return arrived().filter(func(p): return not is_answered(p))


## Answers petition `pid` with option `i`. Returns the desk's result line ("" if it couldn't).
func answer(pid: String, i: int) -> String:
	var p: Dictionary = {}
	for q in data.get("petitions", []):
		if str(q["id"]) == pid:
			p = q
	if p.is_empty() or is_answered(p) or p.has("scene"):
		return ""
	var opts: Array = p.get("options", [])
	if i < 0 or i >= opts.size():
		return ""
	var o: Dictionary = opts[i]
	var cost := int(o.get("coins", 0))
	if cost > 0 and not Game.spend(cost):
		return ""
	for vid in o.get("hearts", {}):
		Game.add_friendship(str(vid), int(o["hearts"][vid]))
	var rep = main.get("reputation") if main else null
	if float(o.get("rep", 0)) != 0.0 and rep != null and rep.has_method("add"):
		rep.add("mayor", float(o["rep"]))
	if o.has("deed"):
		Game.flags["deed_" + str(o["deed"])] = true
	if o.has("flag"):
		Game.flags[str(o["flag"])] = true
	if o.has("give"):
		var snap: Dictionary = ItemReveal.snap()
		var g: Dictionary = (Game.flag("given", {}) as Dictionary).duplicate()
		for piece in o["give"]:
			g[piece] = int(g.get(piece, 0)) + int(o["give"][piece])
		Game.set_flag("given", g)
		ItemReveal.grant(snap, "mayor")
	var s := st()
	s["answered"][pid] = i
	Game.flags["saga3"] = s
	Game.flags["a3_petitions_n"] = answered_n()
	return str(o.get("result", ""))


func _build_panel() -> void:
	var hud = main.hud
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", hud._sb(Color(0.16, 0.12, 0.09, 0.96), 12, Color(0.85, 0.7, 0.4), 18.0))
	panel.custom_minimum_size = Vector2(600, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	_title = hud._label(line("desk_title"), 22)
	vb.add_child(_title)
	_body = hud._label("", 16)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(560, 0)
	vb.add_child(_body)
	_opts = VBoxContainer.new()
	_opts.add_theme_constant_override("separation", 6)
	vb.add_child(_opts)
	vb.add_child(HSeparator.new())
	_decided = hud._label("", 13)
	_decided.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_decided.custom_minimum_size = Vector2(560, 0)
	vb.add_child(_decided)
	vb.add_child(hud._button(line("close"), close))
	panel.visible = false
	hud.root.add_child(panel)
	hud._place(panel, 0.5, 0.5, Vector2.ZERO)


func open() -> void:
	if panel == null:
		_build_panel()
	_result = ""
	panel.visible = true
	refresh()


func close() -> void:
	if panel:
		panel.visible = false


## The buttons on the desk now (the check presses them).
func buttons() -> Array:
	return _opts.get_children() if _opts else []


func refresh() -> void:
	if panel == null:
		return
	for c in _opts.get_children():
		_opts.remove_child(c)
		c.queue_free()
	var w := waiting()
	if w.is_empty():
		_body.text = (_result + "\n\n" if _result != "" else "") + line("desk_empty")
	else:
		var p: Dictionary = w[0]
		_body.text = (_result + "\n\n" if _result != "" else "") + "%s\n\n%s" % [str(p["title"]), str(p["text"])]
		if p.has("scene"):
			_opts.add_child(main.hud._button(line("children_hear"), func(): _hear(str(p["scene"]))))
		else:
			var opts: Array = p.get("options", [])
			for i in opts.size():
				var o: Dictionary = opts[i]
				var cost := int(o.get("coins", 0))
				var b: Button = main.hud._button(str(o["label"]) + (line("cant_afford") % cost if cost > Game.coins else ""),
					func(): _pick(str(p["id"]), i))
				b.disabled = cost > Game.coins
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				_opts.add_child(b)
	var lines: Array = []
	for p in data.get("petitions", []):
		if is_answered(p):
			if p.has("scene"):
				lines.append("· %s: %s" % [str(p["title"]), "they may grow up" if f("a3_children_grow") else "not yet"])
			else:
				var i := int((st()["answered"] as Dictionary)[str(p["id"])])
				lines.append("· %s: %s" % [str(p["title"]), str(p["options"][i]["label"])])
	_decided.text = line("decisions") + "\n" + ("\n".join(lines) if not lines.is_empty() else "·  none yet")


func _pick(pid: String, i: int) -> void:
	var r := answer(pid, i)
	if r != "":
		_result = r
	refresh()


func _hear(scene: String) -> void:
	close()
	main.story.play(scene)


func _key(keycode: int, _shift: bool) -> bool:
	if panel != null and panel.visible and keycode == KEY_ESCAPE:
		close()
		return true
	return false


# --- rows on menus ----------------------------------------------------------------------------------

func _rows(v) -> Array:
	if not on or not active() or v == null:
		return []
	var vid := str(v.get("vid"))
	if vid == "wren" and f("a3_desk_open"):
		var n := waiting().size()
		return [main._act("saga3_desk", line("desk_row") % n if n > 0 else line("desk_row_none"))]
	if vid == "hm_thistle":
		if f("a3_rift_known") and f("a3_witch_ok") and not f("a3_msg_carried"):
			return [main._act("saga3_thistle_1", line("thistle_ask"))]
		if f("a3_offering_ready") and not f("a3_meeting_set"):
			return [main._act("saga3_thistle_2", line("thistle_cake"))]
	if vid == "hm_winter" and f("a3_msg_carried") and not f("a3_offering_wanted"):
		return [main._act("saga3_spirit_1", line("winter_letter"))]
	return []


func _action(_v, id: String) -> bool:
	match id:
		"saga3_desk":
			open()
			return true
		"saga3_thistle_1":
			main.story.play("a3_thistle_1")
			return true
		"saga3_thistle_2":
			main.story.play("a3_thistle_2")
			return true
		"saga3_spirit_1":
			main.story.play("a3_spirit_1")
			return true
	return false


# --- the Objectives list ------------------------------------------------------------------------------

func _keeper(vid: String, hamlet: String):
	var hm = main.get("hamlets")
	if hm == null:
		return null
	if not hm.is_found(hamlet):
		return null # a hidden hamlet is never pointed at
	for k in hm.keepers:
		if is_instance_valid(k) and str(k.vid) == vid:
			return k
	return null


## " (in a day or two)" while a beat's day gate hasn't opened yet.
func _soon(gate: String) -> String:
	return "" if f(gate) else line("soon")


func _o(id: String, kind: String, text: String, target) -> Dictionary:
	return {"id": "saga3:" + id, "kind": kind, "text": text, "target": target}


## The next story beat, so she's never lost: the mayoralty as the main thread, the rest as side quests.
func objectives() -> Array:
	var out: Array = []
	if not on or main == null or not active():
		return out
	var wren = main._villager("wren")
	if not f("a3_mayor_asked"):
		out.append(_o("wren_asks", "main", line("obj_wren_asks"), wren))
	elif not f("a3_mayor"):
		if f("a3_handover"):
			out.append(_o("handover", "main", line("obj_handover") + _soon("a3_d2"), wren))
		elif f("a3_gary_mayor"):
			if f("a3_gary_quits_due"):
				out.append(_o("gary", "main", line("obj_gary"), main._villager("gary")))
			else:
				out.append(_o("gary_wait", "main", line("obj_gary_wait"), main._villager("gary")))
		elif f("a3_election_day"):
			out.append(_o("election", "main", line("obj_election"), wren))
		elif f("a3_election_called"):
			var left := maxi(1, int(data.get("election_wait", 2)) - (Game.day - int(st().get("called_day", Game.day))))
			out.append(_o("campaign", "main", line("obj_campaign") % (line("day_one") if left == 1 else line("days_n") % left), wren))
	elif not f("a3_desk_open"):
		out.append(_o("deputy", "main", line("obj_deputy") + _soon("a3_d4"), wren))
	else:
		var w := waiting()
		if not w.is_empty():
			var kid: bool = w[0].has("scene")
			out.append(_o("children" if kid else "desk", "main", line("obj_children") if kid else line("obj_desk"), wren))
	# Thistle and the Spirit
	if f("a3_d6") and not f("a3_reconciled"):
		if not f("a3_witch_ok") and not f("a3_rift_known"):
			pass # the cauldron questline has its own objectives (winter_spirit.gd)
		elif not f("a3_rift_known"):
			pass # Barbara's letters come first (a talk scene: the gold star shows it)
		elif not f("a3_msg_carried"):
			out.append(_o("rift", "side", line("obj_rift") if f("a3_witch_ok") else line("obj_thistle_wait"), _keeper("hm_thistle", "hexwood")))
		elif not f("a3_offering_wanted"):
			out.append(_o("letter", "side", line("obj_letter"), _keeper("hm_winter", "rimefall")))
		elif not f("a3_offering_ready"):
			out.append(_o("cake", "side", line("obj_cake") + _soon("a3_d8"), main._villager("giorgio")))
		elif not f("a3_meeting_set"):
			out.append(_o("cake_give", "side", line("obj_cake_give"), _keeper("hm_thistle", "hexwood")))
		else:
			out.append(_o("fountain", "side", line("obj_fountain") + _soon("a3_d10"), fountain()))
	if f("a3_d12") and not f("a3_gran_letter"):
		out.append(_o("gran", "side", line("obj_gran"), main._villager("barbara")))
	return out
