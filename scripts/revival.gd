extends Node
## The run-down town and investing in it (docs/TOWN_REVIVAL.md parts 1 and 2; Alex, 2026-12-11).
## When Nora arrives Maple Grove's buildings are grimy, boarded and weedy. Paying coins to fix one up
## makes her an investor: its look comes back (with flower boxes) and each morning it pays her a share
## of its takings, times tourism(). State: Game.flags["revival"] (restored {building id: day},
## takings {day, coins, by}, paid_day, legacy). Every number and line is a draft (data/revival.json).

## On in the game; in the autotest only for --only=revival and --only=revival_all.
static var on := true

const Data = preload("res://scripts/data.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Town = preload("res://scripts/town.gd")
const Catalog = preload("res://scripts/catalog.gd")

var main: Node
var cfg: Dictionary = {}
var _t := 0.0
var _card_cb: Callable
var _prev_card: Callable
var _flags_sig := ""


func _ready() -> void:
	cfg = Data.load_json("revival")
	if main == null:
		return
	on = bool(main.module_on.get("revival", true))
	if not on:
		return
	_card_cb = _card
	main.extra_rows.append(_rows)
	main.extra_actions.append(_action)
	main.extra_ground_rows.append(_ground_rows)
	main.extra_ground_actions.append(_ground_action)
	main.extra_objectives.append(_objectives)
	if not Game.day_started.is_connected(_on_day):
		Game.day_started.connect(_on_day)


func _exit_tree() -> void:
	if _card_cb.is_valid() and EmpireGoals.extra_card == _card_cb:
		EmpireGoals.extra_card = _prev_card
	if Game.day_started.is_connected(_on_day):
		Game.day_started.disconnect(_on_day)


## Whether the module is running (reputation.gd asks; the static var is not readable through every path).
func active() -> bool:
	return on


# --- the API (the contract) ------------------------------------------------------------------------

func ids() -> Array:
	return (cfg.get("order", []) as Array).duplicate()


func B(id: String) -> Dictionary:
	return (cfg.get("buildings", {}) as Dictionary).get(id, {})


func restored(id: String) -> bool:
	return (st()["restored"] as Dictionary).has(id)


## Businesses she paid for (or, in an old save, found already fixed): never the free Mayor's Office.
func count() -> int:
	return _priced_restored()


## A save that was past Act 1 when it first met this module: the town stays as it was.
func is_legacy() -> bool:
	return bool(st().get("legacy", false))


## 1.0 and up: tourists arrived, lights strung, the Spirit's blizzards eased, the town's name spreading.
func tourism() -> float:
	var tc: Dictionary = cfg.get("tourism", {})
	var t := float(tc.get("base", 1.0))
	for tid in tc.get("tourists", []):
		if Game.flag("tourist_" + str(tid)) == true:
			t += float(tc.get("per_tourist", 0.1))
	var xl: Variant = Game.flag("xmas_lights", {})
	if xl is Dictionary:
		var n := 0
		for k in ["b", "t"]:
			if (xl as Dictionary).get(k) is Dictionary:
				n += ((xl as Dictionary)[k] as Dictionary).size()
		t += minf(float(tc.get("light_cap", 0.3)), float(n) * float(tc.get("per_light", 0.01)))
	if Game.flag("winter_eased") == true:
		t += float(tc.get("eased", 0.2))
	if main != null and main.reputation != null:
		t += float(tc.get("per_level", 0.04)) * float(main.reputation.level())
	return minf(t, float(tc.get("cap", 2.0)))


func building_node(id: String) -> Node3D:
	var kind := str(B(id).get("kind", ""))
	for e in Town.built:
		if str(e[1]) == kind and e[0] is Node3D and is_instance_valid(e[0]):
			return e[0] as Node3D
	return null


## What a building pays per day now, at today's tourism.
func share_today(id: String) -> int:
	return roundi(float(B(id).get("share", 0)) * tourism())


# --- state -------------------------------------------------------------------------------------------

func st() -> Dictionary:
	var s: Variant = Game.flags.get("revival", null)
	if s is Dictionary and (s as Dictionary).has("restored"):
		return s as Dictionary
	var d := {"restored": {}, "takings": {}, "paid_day": -1, "legacy": false}
	if Game.flag("act1_done") == true: # an older game: the town stays as it was, nothing owed
		d["legacy"] = true
		for id in ids():
			(d["restored"] as Dictionary)[id] = 0
	if main != null and main.title_on:
		return d # not stored until the game proper starts, so a new game or a load judges its own save
	Game.flags["revival"] = d
	return d


func _cheapest_price() -> int:
	var best := 1 << 30
	for id in ids():
		var p := int(B(id).get("price", 0))
		if p > 0:
			best = mini(best, p)
	return best


func pitch() -> bool:
	return Game.flag("revival_pitch") == true and Game.flag("act1_done") == true


func _priced_restored() -> int:
	var n := 0
	for id in ids():
		if int(B(id).get("price", 0)) > 0 and restored(id):
			n += 1
	return n


## The flags scenes and other modules read, kept true to the state.
func _sync_flags() -> void:
	var s := st()
	var n := count()
	var sig := "%d|%s|%s" % [n, str(s["restored"].keys()), str(pitch())]
	if not pitch():
		if Game.flag("act1_done") == true:
			Game.flags["revival_pitch"] = true
	var rundown: bool = not bool(s.get("legacy", false)) and _priced_restored() < int(cfg.get("rundown_until", 4))
	var all_on := true
	for id in ids():
		if int(B(id).get("price", 0)) > 0 and not restored(id):
			all_on = false
		Game.flags["revival_" + id] = restored(id)
	Game.flags["revival_n"] = n
	Game.flags["revival_legacy"] = bool(s.get("legacy", false))
	Game.flags["revival_first"] = n > 0
	Game.flags["revival_three"] = n >= 3
	Game.flags["revival_all"] = all_on
	Game.flags["town_rundown"] = rundown
	_flags_sig = sig


# --- every second ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not on or main == null or main.title_on:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	_ensure_card()
	if Game.flag("a3_mayor") == true and not restored("mayor"):
		(st()["restored"] as Dictionary)["mayor"] = Game.day
		main.hud.announce(str(cfg.get("mayor_toast", "")))
	_sync_flags()
	_apply_looks()


func _ensure_card() -> void:
	if EmpireGoals.extra_card != _card_cb:
		_prev_card = EmpireGoals.extra_card
		EmpireGoals.extra_card = _card_cb


# --- the look ---------------------------------------------------------------------------------------------

## "down" (run down), "up" (fixed up: flower boxes) or "orig" (the building as the model made it).
func look_state(id: String) -> String:
	if not restored(id):
		return "down"
	return "orig" if int((st()["restored"] as Dictionary)[id]) <= 0 else "up"


func _apply_looks() -> void:
	for id in ids():
		var node := building_node(id)
		if node == null:
			continue
		var want := look_state(id)
		if str(node.get_meta("rd_look", "orig")) != want:
			set_look(node, id, want)


func set_look(node: Node3D, id: String, want: String) -> void:
	_undo_grime(node)
	for nm in ["Rundown", "RundownBoards", "Restored"]:
		for c in node.find_children(nm, "Node3D", true, false):
			c.get_parent().remove_child(c)
			c.queue_free()
	if want == "down":
		_grime(node)
		_props_down(node, id)
	elif want == "up":
		_props_up(node, id)
	node.set_meta("rd_look", want)


func _skip(mi: MeshInstance3D, root: Node3D) -> bool:
	if mi.mesh == null or mi.material_override != null:
		return true
	var p: Node = mi
	while p != null and p != root:
		if p.has_meta("furnishing") or str(p.name).begins_with("Rundown") or str(p.name) == "Restored":
			return true
		p = p.get_parent()
	return false


func _dirty(c: Color) -> Color:
	var g: Array = (cfg.get("grime", {}) as Dictionary).get("tint", [0.66, 0.68, 0.56])
	var ds := float((cfg.get("grime", {}) as Dictionary).get("desat", 0.3))
	var l := c.get_luminance()
	var o := c.lerp(Color(l, l, l, c.a), ds)
	return Color(o.r * float(g[0]), o.g * float(g[1]), o.b * float(g[2]), c.a)


func _grimy(src: Material, cache: Dictionary) -> Material:
	if src == null:
		return null
	if cache.has(src):
		return cache[src]
	var out: Material = null
	if src is StandardMaterial3D:
		var m := src as StandardMaterial3D
		if m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not m.emission_enabled and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			var d := m.duplicate() as StandardMaterial3D
			d.albedo_color = _dirty(m.albedo_color)
			out = d
	elif src is ShaderMaterial:
		var sm := src as ShaderMaterial
		var tv: Variant = sm.get_shader_parameter("tint")
		if tv is Color:
			var d2 := sm.duplicate() as ShaderMaterial
			d2.set_shader_parameter("tint", _dirty(tv as Color))
			out = d2
	cache[src] = out
	return out


## A per-instance dirty copy of every wall, roof and trim surface; the originals are kept on the node.
func _grime(node: Node3D) -> void:
	var orig: Array = []
	var cache := {}
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if _skip(m, node):
			continue
		for i in m.mesh.get_surface_count():
			var cur: Material = m.get_surface_override_material(i)
			var src: Material = cur if cur != null else m.mesh.surface_get_material(i)
			var g := _grimy(src, cache)
			if g == null:
				continue
			orig.append([m, i, cur])
			m.set_surface_override_material(i, g)
	node.set_meta("rd_orig", orig)


func _undo_grime(node: Node3D) -> void:
	if not node.has_meta("rd_orig"):
		return
	var orig: Variant = node.get_meta("rd_orig")
	if orig is Array:
		for e in orig:
			if is_instance_valid(e[0]):
				(e[0] as MeshInstance3D).set_surface_override_material(int(e[1]), e[2])
	node.remove_meta("rd_orig")


## The building's box in its own space (the model's meshes only), and its front wall node if it has one.
func _bounds(node: Node3D) -> AABB:
	var inv := node.global_transform.affine_inverse()
	var bb := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if _skip(m, node):
			continue
		var a: AABB = (inv * m.global_transform) * m.get_aabb()
		bb = a if first else bb.merge(a)
		first = false
	return bb


func _front_wall(node: Node3D) -> Node3D:
	return node.find_child("wall_front", true, false) as Node3D


func _window_xs(bb: AABB) -> Array:
	var cx := bb.position.x + bb.size.x * 0.5
	return [cx - bb.size.x * 0.3, cx + bb.size.x * 0.3]


func _col(key: String, d: Array) -> Color:
	var a: Array = (cfg.get("grime", {}) as Dictionary).get(key, d)
	return Color(float(a[0]), float(a[1]), float(a[2]))


func _holder(node: Node3D, nm: String, host: Node3D) -> Node3D:
	var h := Node3D.new()
	h.name = nm
	(host if host != null else node).add_child(h)
	return h


func _props_down(node: Node3D, id: String) -> void:
	var bb := _bounds(node)
	if bb.size.length() < 0.1:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("revival/" + id)
	var fz := bb.position.z + bb.size.z
	var cx := bb.position.x + bb.size.x * 0.5
	var shop := str(B(id).get("kind", "")).begins_with("building_")
	var wall := _front_wall(node)
	if shop:
		# boards nailed across two windows, hung on the front wall so they go when it's cut down
		var boards := _holder(node, "RundownBoards", wall)
		for wx in _window_xs(bb):
			var at := Vector3(wx, 1.5, fz + 0.06)
			if wall != null:
				at = wall.to_local(node.to_global(at))
			for k in 3:
				var rot := Vector3(0, 0, [0.0, 14.0, -12.0][k])
				Catalog.box(boards, Vector3(1.15, 0.13, 0.04), at + Vector3(0, [0.0, 0.28, -0.26][k], 0.0), _col("plank", [0.42, 0.33, 0.22]).darkened(rng.randf() * 0.2), rot)
	var h := _holder(node, "Rundown", null)
	var n_weeds := 7 if shop else 6
	var half := bb.size.x * 0.5
	for i in n_weeds:
		var wx2 := cx - half + (float(i) + rng.randf()) * (bb.size.x / float(n_weeds))
		var wz := fz + 0.12 + rng.randf() * 0.35
		for b in 3:
			var col := _col("weed", [0.38, 0.42, 0.18]) if b < 2 else _col("straw", [0.6, 0.55, 0.3])
			Catalog.box(h, Vector3(0.035, 0.28 + rng.randf() * 0.2, 0.035), Vector3(wx2 + (b - 1) * 0.05, 0.16, wz), col, Vector3(rng.randf_range(-22, 22), rng.randf() * 90.0, rng.randf_range(-22, 22)))
	# a black bin bag by the door side
	var bag := Catalog.ball(h, 0.26, Vector3(cx + bb.size.x * 0.36, 0.22, fz + 0.6), _col("bag", [0.07, 0.07, 0.09]), Vector3(1.0, 0.8, 0.9))
	bag.name = "BinBag"
	Catalog.ball(h, 0.07, Vector3(cx + bb.size.x * 0.36, 0.47, fz + 0.6), _col("bag", [0.07, 0.07, 0.09]))


func _props_up(node: Node3D, id: String) -> void:
	if not str(B(id).get("kind", "")).begins_with("building_"):
		return
	var bb := _bounds(node)
	if bb.size.length() < 0.1:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("revival_up/" + id)
	var fz := bb.position.z + bb.size.z
	var wall := _front_wall(node)
	var boxes := _holder(node, "Restored", wall)
	var blooms := [Color(0.95, 0.45, 0.55), Color(0.98, 0.82, 0.3), Color(0.9, 0.3, 0.3), Color(0.85, 0.55, 0.9)]
	for wx in _window_xs(bb):
		var at := Vector3(wx, 0.95, fz + 0.18)
		if wall != null:
			at = wall.to_local(node.to_global(at))
		Catalog.box(boxes, Vector3(1.1, 0.2, 0.28), at, Color(0.4, 0.27, 0.16))
		Catalog.box(boxes, Vector3(1.0, 0.04, 0.2), at + Vector3(0, 0.11, 0), Color(0.18, 0.12, 0.08))
		for i in 6:
			Catalog.ball(boxes, 0.06, at + Vector3(-0.46 + i * 0.185, 0.2 + rng.randf() * 0.05, rng.randf_range(-0.05, 0.05)), blooms[rng.randi() % blooms.size()])


# --- investing --------------------------------------------------------------------------------------------

func _c(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _row_for(id: String) -> Dictionary:
	var b := B(id)
	var price := int(b.get("price", 0))
	var nm := str(b.get("name", id))
	if Game.coins >= price:
		return main._act("revival_fix:" + id, str(cfg["row"]) % [nm, _c(price)], true)
	return main._act("revival_fix:" + id, str(cfg["row_short"]) % [nm, _c(price), _c(price - Game.coins)], false)


func _rows(v) -> Array:
	if not on or not pitch():
		return []
	var out: Array = []
	for id in ids():
		var b := B(id)
		if str(b.get("keeper", "")) != str(v.vid) or int(b.get("price", 0)) <= 0:
			continue
		if not restored(id):
			out.append(_row_for(id))
		elif int((st()["restored"] as Dictionary)[id]) > 0:
			out.append(main._act("noop", str(cfg["row_info"]) % [str(b.get("name", id)), share_today(id)], false))
	return out


func _action(v, id: String) -> bool:
	if id.begins_with("revival_fix:"):
		restore(id.substr(12), v)
		return true
	return false


func _ground_rows(g: Vector3) -> Array:
	if not on or not pitch():
		return []
	var out: Array = []
	for id in ids():
		var b := B(id)
		if int(b.get("price", 0)) <= 0 or restored(id):
			continue
		var node := building_node(id)
		if node == null or node.global_position.distance_to(g) > 9.0:
			continue
		if main.player != null and main.player.position.distance_to(node.global_position) > 14.0 and str(b.get("keeper", "")) != "":
			continue # a shop is fixed up through its keeper, who is in town; the ring row is for what has none
		out.append(_row_for(id))
	return out


func _ground_action(id: String, _g: Vector3) -> bool:
	if id.begins_with("revival_fix:"):
		restore(id.substr(12), null)
		return true
	return false


## Pays for it, plays the keeper's line, raises the town's reputation, swaps the look. False if it can't.
func restore(id: String, keeper = null) -> bool:
	var b := B(id)
	var price := int(b.get("price", 0))
	if b.is_empty() or price <= 0 or restored(id) or not pitch():
		return false
	if Game.coins < price:
		main.hud.show_toast("Need %sc more." % _c(price - Game.coins))
		return false
	if not Game.spend(price):
		return false
	(st()["restored"] as Dictionary)[id] = Game.day
	var line := str(b.get("line", ""))
	var who = keeper
	if who == null and str(b.get("keeper", "")) != "":
		who = main._villager(str(b["keeper"]))
	if who != null and line != "":
		main._say(who, line)
	main.hud.announce(str(cfg["toast"]) % [str(b.get("name", id)), share_today(id)])
	if main.audio != null:
		main.audio.play("journal")
	if main.reputation != null:
		main.reputation.add("revival", float(b.get("rep", 3)))
	_sync_flags()
	_apply_looks()
	return true


# --- the morning --------------------------------------------------------------------------------------------

func _on_day(day: int) -> void:
	if not on or main == null:
		return
	var s := st()
	if int(s["paid_day"]) == day:
		return
	s["paid_day"] = day
	var total := 0
	var by: Array = []
	var tour := tourism()
	var rs: Dictionary = s["restored"]
	for id in ids():
		if not rs.has(id):
			continue
		var rd := int(rs[id])
		if rd <= 0 or rd > day - 1:
			continue
		var pay := roundi(float(B(id).get("share", 0)) * tour)
		if pay <= 0:
			continue
		Game.coins += pay
		total += pay
		by.append([str(B(id).get("short", id)), pay])
	s["takings"] = {"day": day - 1, "coins": total, "by": by, "tourism": tour}


## The morning card's block, chained after whatever was there (town_growth's commission card).
func _card() -> Dictionary:
	var base: Dictionary = _prev_card.call() if _prev_card.is_valid() else {}
	var tk: Variant = st().get("takings", {})
	if not (tk is Dictionary) or int((tk as Dictionary).get("day", -99)) != Game.day - 1 or int((tk as Dictionary).get("coins", 0)) <= 0:
		return base
	var lines: Array = (base.get("lines", []) as Array).duplicate()
	lines.append(str((cfg.get("card", {}) as Dictionary).get("title", "")) % float(tk.get("tourism", 1.0)))
	for e in tk.get("by", []):
		lines.append("   %s   %sc" % [str(e[0]), _c(int(e[1]))])
	return {"lines": lines, "coins": int(base.get("coins", 0)) + int(tk["coins"])}


# --- objectives ---------------------------------------------------------------------------------------------

func _objectives() -> Array:
	if not on or not pitch() or main.player == null:
		return []
	var best := ""
	var bp := 1 << 30
	for id in ids():
		var p := int(B(id).get("price", 0))
		if p > 0 and not restored(id) and p < bp:
			bp = p
			best = id
	if best == "":
		return []
	var target = null
	var kp := str(B(best).get("keeper", ""))
	if kp != "":
		target = main._villager(kp)
	if target == null:
		target = building_node(best)
	if target == null:
		return []
	return [{"id": "revival_fix", "kind": "side", "text": str(cfg["objective"]) % [str(B(best).get("name", best)), _c(bp)], "target": target}]
