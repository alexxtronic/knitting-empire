extends Node
## The town's monthly vote for mayor (2026-12-11; docs/TOWN_REVIVAL.md part 3, data/town_vote.json,
## data/scenes/vote.scene). Alex: "Every month in game the town votes on its mayor. She is probably voted in
## by the end of Act 2 if she has picked up litter, hired grannies and kids, and restored the local
## businesses." The mayor is Wren; the vote comes from an old town charter Barbara finds.
##
## 25 votes in all, 13 to win. Nora's count is four capped parts added up (friends with 4+ hearts, restored
## businesses, the reputation level, grannies and kids hired); Wren gets the rest. `preview()` is that sum.
## The schedule is one due DAY in her save (`vote.next`): the charter sets it `charter_wait` days on, every
## vote sets it `month_days` on, the act skip moves it with `Acts.extra_shift`. A vote that falls due waits for
## a2_truth_told (Wren's confession) while Act 2's story is on, and is held the next free daytime moment in
## Act 2. From a2_truth_told, once her count reaches `need`, Barbara will call one early (`early_gap` days
## apart). A win sets the Act 3 contract (a3_mayor, a3_mayor_route "elected", a3_win_any, a3_win_good,
## a3_mayor_asked, a3_election_done, town_mayor_day) and saga3.gd then skips Wren's ask, the hand-over and the
## election; votes stop. State: Game.flags["vote"] {next, early_day, held}, flags vote_called, vote_n,
## vote_last_nora, vote_last_wren, vote_won, vote_day_due. Every line and number is a DRAFT.
##
## Off (static `on`, from main.module_on) it adds no rows, objectives or panel and does nothing per frame.

const Data = preload("res://scripts/data.gd")
const Story = preload("res://scripts/story.gd")
const Saga2 = preload("res://scripts/saga2.gd")
const Acts = preload("res://scripts/acts.gd")

static var on := true

var main: Node
var data: Dictionary = {}
var panel: PanelContainer
var _body: Label
var _t := 0.0
static var _tmpl := {} # scene id -> ops as written (static: Story.scenes() is a static cache that outlives a reload)
var _pending := {}
var _linked := false


func _ready() -> void:
	name = "TownVote"
	on = bool(main.module_on.get("town_vote", true)) if main != null else true
	data = Data.load_json("town_vote")
	if main == null:
		return
	main.extra_rows.append(_rows)
	main.extra_actions.append(_action)
	main.extra_objectives.append(objectives)
	main.extra_panels.append(func() -> bool: return panel != null and panel.visible)
	main.extra_keys.append(_key)
	Acts.extra_shift = Acts.extra_shift.filter(func(c): return c is Callable and (c as Callable).is_valid())
	Acts.extra_shift.append(_shift)


func line(key: String) -> String:
	return str(data.get("lines", {}).get(key, key))


static func st() -> Dictionary:
	var s: Variant = Game.flags.get("vote", null)
	if not s is Dictionary:
		s = {}
		Game.flags["vote"] = s
	var d: Dictionary = s
	if not d.get("held") is Array:
		d["held"] = []
	return d


static func f(n: String) -> bool:
	var v: Variant = Game.flags.get(n, null)
	return v != null and not (v is bool and v == false)


## The day the next vote is due, or -1 before the charter is called.
func next_day() -> int:
	var s := st()
	return int(s["next"]) if s.has("next") else -1


## Nora's count against Wren's: {nora, wren, need, total, parts: [[label, n]]}.
func preview() -> Dictionary:
	var caps: Dictionary = data.get("caps", {})
	var total := int(data.get("total", 25))
	var friends := 0
	for v in data.get("voters", []):
		if Game.hearts(str(v)) >= int(data.get("heart_need", 4)):
			friends += 1
	var restored := 0
	var rv = main.get("revival") if main else null
	if rv != null and rv.has_method("count"):
		restored = int(rv.count())
	var rl := 0
	var rep = main.get("reputation") if main else null
	if rep != null and rep.has_method("level"):
		rl = int(rep.level())
	var helpers := 0
	var wk: Variant = Game.flags.get("workers", null)
	if wk is Dictionary:
		for k in ["grannies", "kids"]:
			if (wk as Dictionary).get(k) is Array:
				helpers += ((wk as Dictionary)[k] as Array).size()
	var raw := {"friends": friends, "restored": restored, "reputation": rl, "helpers": helpers}
	var parts: Array = []
	var nora := 0
	for k in ["friends", "restored", "reputation", "helpers"]:
		var n := clampi(int(raw[k]), 0, int(caps.get(k, 99)))
		nora += n
		parts.append([str(data.get("labels", {}).get(k, k)), n])
	nora = mini(nora, total)
	return {"nora": nora, "wren": total - nora, "need": int(data.get("need", 13)), "total": total, "parts": parts}


func parts_text(p: Dictionary) -> String:
	var bits: Array = []
	for pr in p["parts"]:
		bits.append("%s: %d" % [str(pr[0]), int(pr[1])])
	return "; ".join(bits) + "."


# --- the poll ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or main == null or not on:
		return
	_t = 0.5
	if main.title_on or not f("act1_done"):
		return
	update()


func _connect() -> void:
	if _linked or main == null or main.story == null:
		return
	_linked = true
	main.story.scene_finished.connect(_on_scene_finished)


func busy() -> bool:
	return main == null or main.story == null or main.story.is_playing() or main.title_on or main.sleeping or main.panel_open()


func daytime() -> bool:
	var h: Array = data.get("hours", [8.0, 18.0])
	return Game.hour >= float(h[0]) and Game.hour < float(h[1])


## Whether the vote waits on Wren's confession (only while Act 2's story is on).
func truth_ok() -> bool:
	return not Saga2.on or f("a2_truth_told")


func due() -> bool:
	return f("vote_called") and not f("vote_won") and Game.act == 2 and next_day() > 0 \
		and Game.day >= next_day() and truth_ok()


## Works out the flags and plays what is waiting. Safe to call at any time (the check calls it).
func update() -> void:
	_connect()
	var s := st()
	if f("a3_mayor") and not f("vote_won"): # mayor already (Act 3's own road, or an old save): the votes are over
		_mark_won(false)
	if f("vote_won"):
		Game.flags["vote_day_due"] = false
		return
	if not f("vote_called") and Game.act >= 2 and f("first_snow_done"):
		call_charter()
	if not f("vote_called"):
		return
	Game.flags["vote_day_due"] = due()
	if busy() or not daytime() or Game.act != 2:
		return
	if s.get("charter_due", false) == true:
		if main.story.play("vote_charter"):
			s["charter_due"] = false
		return
	if due() and _pending.is_empty():
		hold(false)


## The old charter is invoked: the first vote is charter_wait days on.
func call_charter() -> void:
	var s := st()
	Game.flags["vote_called"] = true
	s["next"] = Game.day + int(data.get("charter_wait", 7))
	s["charter_due"] = Game.act == 2
	if not Game.flags.has("vote_n"):
		Game.flags["vote_n"] = 0


func _shift(n: int) -> void: # the act skip: every day still to come moves on with it, once
	if not on:
		return
	var s := st()
	if s.has("next"):
		s["next"] = int(s["next"]) + n


# --- holding a vote ---------------------------------------------------------------------------------

## Fills the scene's {votes_*} tokens from the count, keeping the text as written (as finale.gd does).
func prime(id: String, p: Dictionary) -> void:
	var sc: Dictionary = Story.scenes().get(id, {})
	if sc.is_empty():
		return
	if not _tmpl.has(id):
		_tmpl[id] = (sc["ops"] as Array).duplicate(true)
	var tk := {"votes_n": int(p["nora"]), "votes_w": int(p["wren"]), "votes_need": int(p["need"]),
		"votes_total": int(p["total"]), "votes_next": int(data.get("month_days", 28)), "votes_parts": parts_text(p)}
	var ops: Array = (_tmpl[id] as Array).duplicate(true)
	for op in ops:
		for key in ["text", "prompt"]:
			if (op as Dictionary).has(key):
				op[key] = str(op[key]).format(tk)
		if (op as Dictionary).has("options"):
			for o in op["options"]:
				o["text"] = str(o["text"]).format(tk)
	sc["ops"] = ops


## Counts the vote and plays the count at the fountain. False if a scene is playing already.
func hold(early: bool) -> bool:
	if main == null or main.story == null or main.story.is_playing() or f("vote_won"):
		return false
	var p := preview()
	var win: bool = int(p["nora"]) >= int(p["need"])
	Game.flags["vote_result_win"] = win
	prime("vote_count", p)
	_pending = {"p": p, "win": win, "early": early}
	if not main.story.play("vote_count"):
		_pending = {}
		return false
	return true


func _on_scene_finished(id: String) -> void:
	if id != "vote_count" or _pending.is_empty():
		return
	var pe := _pending
	_pending = {}
	finish(pe["p"], bool(pe["win"]), bool(pe["early"]))


## The vote's result: counted, dated and, on a win, made real.
func finish(p: Dictionary, win: bool, early: bool) -> void:
	var s := st()
	(s["held"] as Array).append(Game.day)
	Game.flags["vote_n"] = int(Game.flags.get("vote_n", 0)) + 1
	Game.flags["vote_last_nora"] = int(p["nora"])
	Game.flags["vote_last_wren"] = int(p["wren"])
	Game.flags["vote_day_due"] = false
	s["next"] = Game.day + int(data.get("month_days", 28))
	if early:
		s["early_day"] = Game.day
	if win:
		_mark_won(true)
	if main and main.hud:
		main.hud.announce(line("toast_count") % [int(p["nora"]), int(p["wren"]), int(p["need"])])
		if not win:
			main.hud.announce(line("toast_lost") % when_text(int(s["next"])))


## She is mayor: the Act 3 contract (saga3.gd skips Wren's ask, the hand-over and the election).
func _mark_won(by_vote: bool) -> void:
	Game.flags["vote_won"] = true
	Game.flags["a3_mayor"] = true
	if not Game.flags.has("a3_mayor_route"):
		Game.flags["a3_mayor_route"] = "elected"
	if by_vote:
		for k in ["a3_win_any", "a3_win_good", "a3_mayor_asked", "a3_election_done", "deed_became_mayor"]:
			Game.flags[k] = true
		if not Game.flags.has("town_mayor_day"):
			Game.flags["town_mayor_day"] = Game.day
	Game.flags["vote_day_due"] = false


# --- the early vote, rows and the panel ----------------------------------------------------------------

## "" when Barbara can call a vote now, else why not.
func early_why() -> String:
	if f("vote_won") or not f("vote_called") or Game.act != 2:
		return "no"
	if not f("a2_truth_told"):
		return "no"
	var p := preview()
	if int(p["nora"]) < int(p["need"]):
		return line("why_count") % [int(p["nora"]), int(p["total"]), int(p["need"])]
	var s := st()
	if s.has("early_day"):
		var gap := int(data.get("early_gap", 7)) - (Game.day - int(s["early_day"]))
		if gap > 0:
			return line("why_gap") % gap
	return ""


func _rows(v) -> Array:
	if not on or v == null or main == null or str(v.get("vid")) != "barbara":
		return []
	if not f("vote_called") or f("vote_won") or Game.act != 2:
		return []
	var rows: Array = [main._act("town_vote_panel", "Check the vote count")]
	var why := early_why()
	if why == "":
		rows.append(main._act("town_vote_early", line("row_early")))
	elif why != "no":
		rows.append(main._act("town_vote_early", line("row_early_why") % why, false))
	return rows


func _action(_v, id: String) -> bool:
	match id:
		"town_vote_panel":
			open_panel()
			return true
		"town_vote_early":
			if early_why() != "":
				return true
			var s := st()
			s["next"] = Game.day
			if busy() or not daytime():
				main.hud.announce(line("toast_early_wait"))
			else:
				hold(true)
			return true
	return false


func objectives() -> Array:
	var out: Array = []
	if not on or main == null or not f("vote_called") or f("vote_won") or Game.act != 2 or not f("act1_done"):
		return out
	var p := preview()
	var barbara = main._villager("barbara")
	if early_why() == "":
		out.append({"id": "town_vote:early", "kind": "side", "text": line("obj_early") % [int(p["nora"]), int(p["total"]), int(p["need"])], "target": barbara})
	elif next_day() > 0:
		out.append({"id": "town_vote:next", "kind": "side", "text": line("obj_next") % [when_text(next_day()), int(p["nora"]), int(p["total"]), int(p["need"])], "target": barbara})
	return out


func _build_panel() -> void:
	var hud = main.hud
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", hud._sb(Color(0.16, 0.12, 0.09, 0.96), 12, Color(0.85, 0.7, 0.4), 18.0))
	panel.custom_minimum_size = Vector2(520, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	vb.add_child(hud._label("The town vote", 22))
	_body = hud._label("", 16)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(480, 0)
	vb.add_child(_body)
	vb.add_child(hud._button("Close", close))
	panel.visible = false
	hud.root.add_child(panel)
	hud._place(panel, 0.5, 0.5, Vector2.ZERO)


func open_panel() -> void:
	if panel == null:
		_build_panel()
	var p := preview()
	var rows: Array = [line("panel_head") % [int(p["nora"]), int(p["total"]), int(p["need"])], ""]
	for pr in p["parts"]:
		rows.append("%s: %d" % [str(pr[0]), int(pr[1])])
	rows.append("")
	rows.append("Next vote: %s" % when_text(next_day()))
	_body.text = "\n".join(rows)
	panel.visible = true


func close() -> void:
	if panel:
		panel.visible = false


func _key(keycode: int, _shift_down: bool) -> bool:
	if panel != null and panel.visible and keycode == KEY_ESCAPE:
		close()
		return true
	return false


## When a vote day is, as the player reads it: the date chip shows the season's day, never the game's own
## count, so "in 5 days", "tomorrow" or "today" (a draft).
func when_text(day: int) -> String:
	var n := maxi(day - Game.day, 0)
	if n == 0:
		return "today"
	if n == 1:
		return "tomorrow"
	return "in %d days" % n
