extends Node
## Her towns (2026-12-08; Alex: "Acts 2 and 3 are where you're encouraged to expand the town itself
## and make new towns to bring in passive income and expand town reputation ... a constant sense of
## progress and expansion"). Each large plot of Gary's ("building" "plots" "large") is a town of its
## own once it has a town hall (town_growth.gd: its hall, name, commission and morning card line).
## This module adds:
##   - ranks: Hamlet, Village, Market Town, Borough (data/towns.json "ranks") from what stands in a
##     town; a rank gained gives a toast, the chime, reputation and a little more commission
##     (rate_bonus(), read by town_growth.gd rate()). Game.flags["towns_rank"] {plot: rank announced}.
##   - the Towns ledger panel (the hall's "Your towns…", the ground ring's once she has a hall).
##   - shares in Maple Grove's own shops (Act 3, Game.unlocked("shops")): bought from Rosa, Giorgio,
##     Sabrina and Steve; her cut of each shop's day is paid each morning (Game.flags["shop_shares"]
##     {vid: day bought}, Game.flags["shares_take"] for the card). All four: deed_conglomerate.
##   - flags for goals: towns_two, towns_rank_market, shops_one, shops_all.
## Every coin is a share of a company's or a shop's sales. Every name, line and number is a DRAFT.

const Data = preload("res://scripts/data.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")

static var on := false
var main: Node
var cfg: Dictionary = {}
var panel: PanelContainer
var _text: Label
var _tick := 0.0
var last_toast := "" # the last rank announced (for checks)


func _ready() -> void:
	cfg = Data.load_json("towns")
	if main == null:
		return
	main.extra_rows.append(_rows)
	main.extra_actions.append(_action)
	main.extra_panels.append(func(): return panel != null and panel.visible)
	main.extra_objectives.append(_objectives)
	main.extra_ground_rows.append(_ground_rows)
	main.extra_ground_actions.append(_ground_action)
	main.extra_keys.append(_key)
	if not Game.day_started.is_connected(_on_day_started):
		Game.day_started.connect(_on_day_started)


func _tg():
	return main.get("towngrowth") if main != null else null


func _live() -> bool:
	return on and main != null and Game.flag("act1_done") == true and not (main.story != null and main.story.is_playing())


# --- ranks -----------------------------------------------------------------------------------------

func ranks() -> Array:
	return cfg.get("ranks", [])


func _matches(id: String) -> bool:
	for p in cfg.get("decor", []):
		var s := str(p)
		if s.ends_with("*") and id.begins_with(s.trim_suffix("*")):
			return true
		if id == s:
			return true
	return false


## What stands in a town: {"companies", "hall", "decor", "roads"}.
func tally(plot: String) -> Dictionary:
	var tg = _tg()
	var out := {"companies": 0, "hall": false, "decor": 0, "roads": 0}
	if tg == null or plot == "":
		return out
	out["companies"] = tg.shops_on(plot).size()
	out["hall"] = tg.hall(plot) != null and tg.plot_of(tg.hall(plot)) == plot
	var r: Rect2 = HouseBuilder.plot_rect(HouseBuilder.plot_def(plot))
	for f in main.furniture:
		if is_instance_valid(f) and _matches(str(f.item_id)) and r.has_point(Vector2(f.position.x, f.position.z)):
			out["decor"] = int(out["decor"]) + 1
	tg.roads()
	var n := 0
	for i in tg._state.size():
		if tg._state[i] == 2:
			var p: Vector3 = tg.cell_pos(i)
			if r.has_point(Vector2(p.x, p.z)):
				n += 1
	out["roads"] = n
	return out


## A town's rank: -1 with no hall, else the index into "ranks".
func rank(plot: String) -> int:
	var t := tally(plot)
	if not t["hall"]:
		return -1
	var best := 0
	for i in ranks().size():
		var d: Dictionary = ranks()[i]
		if int(t["companies"]) >= int(d.get("companies", 0)) and int(t["decor"]) >= int(d.get("decor", 0)) and int(t["roads"]) >= int(d.get("roads", 0)):
			best = i
	return best


func rank_name(i: int) -> String:
	return str((ranks()[clampi(i, 0, ranks().size() - 1)] as Dictionary).get("name", "")) if i >= 0 and not ranks().is_empty() else "No town hall yet"


## The rank she has been told of (what the commission bonus follows).
func announced(plot: String) -> int:
	var d: Variant = Game.flag("towns_rank", {})
	return int((d as Dictionary).get(plot, -1)) if d is Dictionary else -1


## What a town's rank adds to its commission rate (town_growth.gd rate()).
func rate_bonus(plot: String) -> float:
	var i := announced(plot)
	if i < 0 or ranks().is_empty():
		return 0.0
	return float((ranks()[mini(i, ranks().size() - 1)] as Dictionary).get("bonus", 0.0))


## Looks at each town; a rank gained is announced and rewarded once.
func update_ranks() -> void:
	var tg = _tg()
	if tg == null:
		return
	var d: Dictionary = (Game.flag("towns_rank", {}) as Dictionary).duplicate() if Game.flag("towns_rank", {}) is Dictionary else {}
	var changed := false
	for pl in tg.town_plots():
		var now := rank(pl)
		var was := int(d.get(pl, -1))
		if now <= was:
			continue
		for i in range(was + 1, now + 1):
			var rk: Dictionary = ranks()[i]
			var rep = main.get("reputation")
			if rep != null and rep.has_method("add"):
				rep.add("towns", float(rk.get("rep", 0)))
		d[pl] = now
		changed = true
		var label: String = tg.town_label(pl)
		if was < 0 and now == 0:
			last_toast = str(cfg.get("rank_first", "%s is a Hamlet.")) % label
		else:
			last_toast = str(cfg.get("rank_toast", "%s is a %s now! %d%%")) % [label, rank_name(now), roundi((float(tg.cfg.get("commission", 0.2)) + float((ranks()[now] as Dictionary).get("bonus", 0.0))) * 100.0)]
		main.hud.show_toast(last_toast)
		if main.get("audio") != null:
			main.audio.play("journal")
	if changed:
		Game.set_flag("towns_rank", d)
	if tg.town_plots().size() >= 2:
		Game.set_flag("towns_two")
	for pl in d:
		if int(d[pl]) >= 2:
			Game.set_flag("towns_rank_market")


func _process(delta: float) -> void:
	if not _live():
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	update_ranks()
	if panel != null and panel.visible:
		_text.text = ledger_text()


# --- shares in Maple Grove's shops -----------------------------------------------------------------

func share_def(vid: String) -> Dictionary:
	for s in cfg.get("shares", []):
		if str(s["vid"]) == vid:
			return s
	return {}


func shares() -> Dictionary:
	var d: Variant = Game.flag("shop_shares", {})
	return d if d is Dictionary else {}


func owns_share(vid: String) -> bool:
	return shares().has(vid)


## Why she can't buy a share in `vid`'s shop ("" if she can).
func share_why(vid: String) -> String:
	var s := share_def(vid)
	if s.is_empty() or owns_share(vid):
		return "-"
	if not Game.unlocked("shops"):
		return str(cfg.get("share_refused_act", "Not yet."))
	if Game.coins < int(s["price"]):
		return str(cfg.get("share_refused_coins", "%sc. %sc.")) % [main._thousands(int(s["price"])), main._thousands(Game.coins)]
	return ""


func buy_share(vid: String) -> String:
	var why := share_why(vid)
	if why != "":
		return why
	var s := share_def(vid)
	Game.coins -= int(s["price"])
	var d := shares().duplicate()
	d[vid] = Game.day
	Game.set_flag("shop_shares", d)
	Game.set_flag("shops_one")
	var v = main._villager(vid)
	var line := str(s.get("mayor" if Game.flag("a3_mayor") == true else "buy", ""))
	if v != null and line != "":
		main._say(v, line)
	main.hud.show_toast(str(cfg.get("share_toast", "%s %d%%")) % [str(s["shop"]), roundi(float(s["cut"]) * 100.0)])
	if d.size() >= (cfg.get("shares", []) as Array).size():
		Game.set_flag("shops_all")
		Game.set_flag("deed_conglomerate")
		main.hud.show_toast(str(cfg.get("all_toast", "")))
	var rep = main.get("reputation")
	if rep != null and rep.has_method("add"):
		rep.add("towns", 2.0)
	return ""


## What `vid`'s shop sold on `day` (coins), the same for the same day every time.
func shop_sales(s: Dictionary, day: int) -> int:
	var swing := float(cfg.get("swing", 0.15))
	var r := float(absi(("%d:%s:share" % [day, str(s["vid"])]).hash()) % 10000) / 10000.0
	return roundi(float(s["sales"]) * (1.0 - swing + 2.0 * swing * r))


## Her cut of each shop she owned a share of all of `day`: {"day", "coins", "by": [[shop, sales, cut]]}.
func shares_for(day: int) -> Dictionary:
	var out := {"day": day, "coins": 0, "by": []}
	var d := shares()
	for s in cfg.get("shares", []):
		var vid := str(s["vid"])
		if not d.has(vid) or int(d[vid]) > day:
			continue
		var sold := shop_sales(s, day)
		var mine := roundi(sold * float(s["cut"]))
		out["coins"] = int(out["coins"]) + mine
		(out["by"] as Array).append([str(s["shop"]), sold, mine])
	return out


func _on_day_started(day: int) -> void:
	if main == null:
		return
	var c := shares_for(day - 1)
	if int(c["coins"]) <= 0:
		Game.flags.erase("shares_take")
		return
	Game.coins += int(c["coins"])
	Game.set_flag("shares_take", c)
	if main.hud != null:
		main.hud.show_toast("Your shares in Maple Grove's shops paid %sc this morning." % main._thousands(int(c["coins"])))


## For the morning card (town_growth.gd commission_card()): {"lines", "coins"}.
func share_card() -> Dictionary:
	var c: Variant = Game.flag("shares_take", null)
	if not c is Dictionary or int((c as Dictionary).get("day", -1)) != Game.day - 1 or int(c.get("coins", 0)) <= 0:
		return {}
	var lines := ["Your shares in Maple Grove's shops"]
	for e in c.get("by", []):
		lines.append("   %s   %sc of %sc" % [str(e[0]), main._thousands(int(e[2])), main._thousands(int(e[1]))])
	return {"lines": lines, "coins": int(c["coins"])}


# --- hooks -----------------------------------------------------------------------------------------

func _rows(v) -> Array:
	if not _live() or v == null or not Game.unlocked("shops"):
		return []
	var s := share_def(str(v.get("vid")))
	if s.is_empty():
		return []
	if owns_share(str(s["vid"])):
		return [main._act("noop", str(cfg.get("share_owned", "%s %d%%")) % [str(s["shop"]), roundi(float(s["cut"]) * 100.0)], false)]
	var row: Dictionary = main._act("town_share:" + str(s["vid"]), str(cfg.get("share_row", "Buy a share in %s  (%sc)")) % [str(s["shop"]), main._thousands(int(s["price"]))], Game.coins >= int(s["price"]))
	return [main._shop(row, "Shares", "", int(s["price"]))]


func _action(v, id: String) -> bool:
	if not id.begins_with("town_share:"):
		return false
	var why := buy_share(id.substr(11))
	if why != "" and why != "-":
		main.hud.show_toast(why)
	return true


func _ground_rows(_g: Vector3) -> Array:
	var tg = _tg()
	if not _live() or tg == null or tg.halls().is_empty():
		return []
	return [main._act("towns_ledger", str(cfg.get("ground_row", "Your towns…")), true)]


func _ground_action(id: String, _g: Vector3) -> bool:
	if id != "towns_ledger":
		return false
	open_panel()
	return true


func _objectives() -> Array:
	var out: Array = []
	var tg = _tg()
	if not _live() or tg == null:
		return out
	var o: Dictionary = cfg.get("objectives", {})
	if Game.act == 2 and tg.town_plots().size() == 1 and tg.shops().size() >= 3 and Game.flag("towns_two") != true:
		out.append({"id": "towns_second", "kind": "side", "text": str(o.get("second", "Found a second town")), "target": main._villager("gary")})
	if Game.unlocked("shops") and shares().is_empty():
		out.append({"id": "towns_share", "kind": "side", "text": str(o.get("share", "Buy into a Maple Grove shop")), "target": main._villager("rosa")})
	return out


func _key(keycode: int, _shift: bool) -> bool:
	if keycode == KEY_ESCAPE and panel != null and panel.visible:
		panel.visible = false
		return true
	return false


func _input(e: InputEvent) -> void: # Esc closes the ledger before the Esc menu sees it
	if panel != null and panel.visible and e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		panel.visible = false
		get_viewport().set_input_as_handled()


# --- the ledger panel ------------------------------------------------------------------------------

func ledger_text() -> String:
	var tg = _tg()
	var lines: Array = []
	if tg == null:
		return ""
	var y: Dictionary = tg.commission_for(Game.day - 1)
	var by_plot := {}
	for t in y.get("towns", []):
		by_plot[str(t["plot"])] = t
	var staff := {}
	var rep = main.get("reputation")
	if rep != null and rep.has_method("st"):
		var jobs: Dictionary = (rep.st() as Dictionary).get("jobs", {})
		for vid in jobs:
			staff[int(jobs[vid].get("co", 0))] = int(staff.get(int(jobs[vid].get("co", 0)), 0)) + 1
	for pl in tg.town_plots():
		var t := tally(pl)
		var rk := announced(pl)
		var nxt := ""
		if rk + 1 < ranks().size():
			var d: Dictionary = ranks()[rk + 1]
			nxt = "   Next, %s: %d/%d companies, %d/%d benches and lamps, %d/%d m of road" % [str(d["name"]), mini(int(t["companies"]), int(d["companies"])), int(d["companies"]), mini(int(t["decor"]), int(d["decor"])), int(d["decor"]), mini(int(t["roads"]), int(d["roads"])), int(d["roads"])]
		lines.append("%s   ·   %s   ·   %d%% to you" % [tg.town_label(pl), rank_name(rk), roundi(tg.rate(pl) * 100.0)])
		var names: Array = []
		var n_staff := 0
		for f in tg.shops_on(pl):
			var co := int(f.get_meta("co", 0))
			names.append(str(tg.record_of(co).get("name", "?")))
			n_staff += int(staff.get(co, 0))
		lines.append("   %d compan%s: %s" % [names.size(), "y" if names.size() == 1 else "ies", ", ".join(names) if not names.is_empty() else "none yet"])
		lines.append("   Staff you found them: %d" % n_staff)
		var yt: Dictionary = by_plot.get(pl, {})
		lines.append("   Yesterday: %sc sold, %sc to you" % [main._thousands(int(yt.get("sales", 0))), main._thousands(int(yt.get("coins", 0)))])
		if nxt != "":
			lines.append(nxt)
		lines.append("")
	if tg.town_plots().is_empty():
		lines.append("No town of yours has a town hall yet.")
		lines.append("")
	var sh := shares()
	if not sh.is_empty():
		var sy := shares_for(Game.day - 1)
		lines.append("Shares in Maple Grove: %d of %d shops   ·   yesterday %sc to you" % [sh.size(), (cfg.get("shares", []) as Array).size(), main._thousands(int(sy["coins"]))])
		for e in sy["by"]:
			lines.append("   %s   %sc of %sc" % [str(e[0]), main._thousands(int(e[2])), main._thousands(int(e[1]))])
	return "\n".join(lines).strip_edges()


func open_panel() -> void:
	if main.hud == null:
		return
	if panel == null:
		panel = PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.11, 0.1, 0.95)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(16)
		panel.add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		panel.add_child(vb)
		var title := Label.new()
		title.text = str(cfg.get("panel_title", "Your towns"))
		title.add_theme_font_size_override("font_size", 22)
		title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
		vb.add_child(title)
		_text = Label.new()
		_text.add_theme_font_size_override("font_size", 14)
		_text.custom_minimum_size = Vector2(520, 0)
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_text)
		var close := Button.new()
		close.text = "Close  (Esc)"
		close.pressed.connect(func(): panel.visible = false)
		vb.add_child(close)
		main.hud.add_child(panel)
	_text.text = ledger_text()
	panel.visible = true
	panel.reset_size()
	var vp: Vector2 = main.get_viewport().get_visible_rect().size
	panel.position = Vector2(40, maxf(60.0, (vp.y - panel.size.y) * 0.5))
