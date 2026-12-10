extends RefCounted
## --only=knithome: knitted things for the house (knit_home.gd, Alex 2026-12-09). The knit menu's
## drop-down lists a sweater alone during Act 1's guided part and the five house kinds after it; each
## kind knitted on autopilot from chosen yarn comes out in those yarns' colours (the one used most the
## main colour), with a sweater's tier and stars, spends exactly that yarn, makes no sweater, counts
## nowhere and fires no knit_done; placement starts by itself; each is placed in her house, moved,
## taken up (into the store, for nothing), undone, and kept through a JSON save and load with its look;
## none can be sold or begun from the catalogue; the tapestry goes only on a wall; a full wardrobe
## doesn't stop one; her queued pattern is used and cleared; Esc keeps a piece for later and the
## "Your knits" list hands it back. After every step the rule holds: a piece is in the store or placed
## once, never both, never neither. Saves 99_knithome_menu.png, 99_knithome_<kind>.png,
## 99_knithome_room.png and 99_knithome_list.png. It quits after (the house is left rearranged).

const KnitCraft = preload("res://scripts/knit_craft.gd")
const Stars = preload("res://scripts/stars.gd")
const Tiers = preload("res://scripts/tiers.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Patterns = preload("res://scripts/patterns.gd")

var m
var kh
var menu
var chair
var made := {} # kind -> its look


func _c(label: String, ok: bool) -> void:
	m._check("knit home: " + label, ok)


func _rule(when: String) -> void:
	var why: String = kh.check_rule()
	if why != "":
		_c("a piece is in the store or placed once (%s): %s" % [when, why], false)


func _bag(yarn: Array) -> void:
	for id in ["wool"] + m.wildlife.fibres().keys():
		Game.inv.erase(id)
	Game.flags.erase("yarn_stars")
	for y in yarn:
		Game.add_starred(str(y[0]), int(y[1]), int(y[2]))


func _wait_knit() -> void:
	var t := 0.0
	await m._wait(0.3)
	while m.knit.active and t < 30.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.3)


## Knits `kind` from the menu on autopilot with these units ([[id, stars], ...] in order).
func _knit(kind: String, units: Array) -> void:
	Game.energy = 90.0
	m._perform(chair, "knit")
	await m._wait(0.2)
	menu.set_kind(kind)
	for i in menu.slots.size():
		menu.clear_slot(i)
	for u in units:
		menu.add_unit(str(u[0]), int(u[1]))
	menu.confirm(false)
	await _wait_knit()


## Clicks the held piece down at the first of these ground points where it may go. True if it went down.
func _put(points: Array) -> bool:
	for p in points:
		var sp: Vector2 = m.cam.unproject_position(p)
		m._update_ghost(sp)
		if m.ghost != null and m.ghost_valid:
			m._build_click(sp, false)
			return m.ghost == null
	return false


func _floor_points(r: Rect2, step := 0.5) -> Array:
	var out: Array = []
	var z := r.position.y + 0.5
	while z < r.end.y - 0.3:
		var x := r.position.x + 0.5
		while x < r.end.x - 0.3:
			out.append(Vector3(x, 0, z))
			x += step
		z += step
	return out


func _piece(n: int):
	return kh.placed_piece(n)


func _hex(c: Color) -> String:
	return c.to_html(false)


func run(main: Node) -> void:
	m = main
	kh = m.knithome
	menu = m.knit_menu
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	for f in m.furniture:
		if is_instance_valid(f) and f.item_id == "rocking_chair":
			chair = f
	if chair == null or kh == null:
		_c("there is a rocking chair and the module", false)
		return
	Stars.on = true
	m.knit_menu_in_tests = true
	Game.flags.erase("pranks")
	Game.flags.erase("knit_home")
	Game.flags.erase("knit_design")
	Game.hour = 11.0
	var ir: Rect2 = m.interior_rect()
	for f in m.furniture.duplicate(): # Gran's rug makes way for hers
		if f.item_id == "rug_red":
			m.furniture.erase(f)
			f.queue_free()
	m._rebuild_grid()
	m.player.position = Vector3(ir.end.x - 0.5, 0, ir.end.y - 0.6)
	m._set_cam_lock(false)
	m.cam_target = Vector3(ir.get_center().x, 0.3, ir.get_center().y)
	m.cam_dist = 11.0
	await m._wait(1.0)

	# --- the drop-down: a sweater alone in Act 1's guided part, the five after it
	Game.flags.erase("act1_done")
	_bag([["wool", 6, 1]])
	m._perform(chair, "knit")
	await m._wait(0.2)
	var before: Array = menu.kinds_listed()
	menu.set_kind("knit_rug")
	var refused: bool = menu.kind == "sweater"
	menu.close_menu()
	Game.flags["act1_done"] = true
	_bag([["wool", 4, 1], ["fox_fibre", 4, 3], ["lynx_fibre", 2, 4]])
	m._perform(chair, "knit")
	await m._wait(0.2)
	var after: Array = menu.kinds_listed()
	var names: Array = []
	for i in menu._kind_pick.item_count:
		names.append(menu._kind_pick.get_item_text(i))
	_c("the drop-down lists only a sweater before Act 1 is done (%s, a rug refused: %s) and then the dog's scarf and the five house kinds (%s)" % [str(before), refused, str(names)],
		before == ["sweater"] and refused and after == ["sweater", "scarf"] + KnitHome.kinds() and names.size() == 7 and menu._kind_pick.focus_mode == Control.FOCUS_NONE)
	menu.set_kind("knit_rug")
	var rug_slots: int = menu.slots.size()
	for u in [["fox_fibre", 3], ["fox_fibre", 3], ["fox_fibre", 3], ["wool", 1], ["wool", 1]]:
		menu.add_unit(str(u[0]), int(u[1]))
	var short_no: bool = menu._auto_btn.disabled # five of six
	menu.add_unit("lynx_fibre", 4)
	await m._wait(0.3)
	await m._shot("99_knithome_menu.png")
	menu.set_kind("knit_cushion")
	var cushion_slots: int = menu.slots.size()
	_c("a rug takes %d balls of yarn and a cushion %d (data), and a rug one short can't be knitted (%s)" % [rug_slots, cushion_slots, short_no],
		rug_slots == KnitHome.slots("knit_rug") and cushion_slots == KnitHome.slots("knit_cushion") and rug_slots > cushion_slots and short_no)
	menu.close_menu()

	# --- a full wardrobe stops a sweater, not a piece for the house
	var keep_sw := [Game.sweaters.duplicate(), Game.sweater_designs.duplicate(), Game.sweater_fibres.duplicate(), Game.sweater_tiers.duplicate()]
	while m.workers.room() > 0:
		Game.add_sweater(1, "", "common")
	_bag([["wool", 6, 1]])
	m._perform(chair, "knit")
	await m._wait(0.2)
	var sweater_blocked: bool = menu.full_reason() != "" and not menu.ready_to_knit()
	menu.set_kind("knit_cushion")
	var home_ok: bool = menu.full_reason() == "" and menu.ready_to_knit()
	menu.close_menu()
	_c("with her wardrobes full a sweater can't be knitted (%s) but a cushion can (%s)" % [sweater_blocked, home_ok], sweater_blocked and home_ok)
	Game.sweaters = keep_sw[0]
	Game.sweater_designs = keep_sw[1]
	Game.sweater_fibres = keep_sw[2]
	Game.sweater_tiers = keep_sw[3]

	# --- each kind, knitted on autopilot from chosen yarn, then placed
	var cases := [
		["knit_rug", [["fox_fibre", 3], ["fox_fibre", 3], ["wool", 1], ["fox_fibre", 3], ["wool", 1], ["fox_fibre", 3]], ["fox_fibre", "wool"], "rare", 2],
		["knit_rug_round", [["wool", 1], ["beaver_fibre", 2], ["wool", 1], ["beaver_fibre", 2]], ["wool", "beaver_fibre"], "ultra_rare", 2],
		["knit_cushion", [["wool", 1], ["wool", 1]], ["wool"], "common", 1],
		["knit_blanket", [["lynx_fibre", 4], ["wool", 1], ["lynx_fibre", 4], ["lynx_fibre", 4], ["wool", 1]], ["lynx_fibre", "wool"], "legendary", 3],
		["knit_tapestry", [["fox_fibre", 3], ["wool", 1], ["chinchilla_fibre", 5]], ["fox_fibre", "wool", "chinchilla_fibre"], "mythic", 3],
	]
	var spots := {
		"knit_rug": [Vector3(3.5, 0, 3.0)] + _floor_points(ir),
		"knit_rug_round": [Vector3(6.3, 0, 1.2)] + _floor_points(ir),
		"knit_cushion": _floor_points(ir, 0.25),
		"knit_blanket": _floor_points(ir, 0.25),
		"knit_tapestry": [],
	}
	var wx := ir.position.x + 0.8
	while wx < ir.end.x - 0.6: # along the back wall, then the left one
		(spots["knit_tapestry"] as Array).append(Vector3(wx, 0, ir.position.y + 0.3))
		wx += 0.25
	var wz := ir.position.y + 0.8
	while wz < ir.end.y - 0.6:
		(spots["knit_tapestry"] as Array).append(Vector3(ir.position.x + 0.3, 0, wz))
		wz += 0.25
	var xp0 := Game.knit_xp
	var sw0 := Game.sweaters.size()
	var ledger0: String = JSON.stringify(Game.flags.get("ledger", {}))
	var ward0: String = JSON.stringify(Game.wardrobe)
	var coins0 := Game.coins
	for cs in cases:
		var kind: String = cs[0]
		var bag := {}
		for u in cs[1]:
			var k := "%s|%d" % [u[0], u[1]]
			bag[k] = int(bag.get(k, 0)) + 1
		var give: Array = []
		for k in bag:
			give.append([str(k).get_slice("|", 0), int(bag[k]) + 1, int(str(k).get_slice("|", 1))]) # one more of each than she uses
		_bag(give)
		var n0: int = kh.stored().size()
		await _knit(kind, cs[1])
		var look: Dictionary = {}
		if m.ghost != null and m.ghost.has_meta("kh"):
			look = m.ghost.get_meta("kh")
		made[kind] = look
		var left_ok := true
		for g in give:
			if Game.count(str(g[0])) != 1:
				left_ok = false
		var want_c: Array = (cs[2] as Array).map(func(id): return KnitHome.yarn_hex(str(id)))
		var holding: bool = m.ghost != null and m.ghost.item_id == kind and m.mode == m.Mode.BUILD and kh.in_store(int(look.get("n", 0)))
		_c("%s: knitted on autopilot it is a %s %d★ (want %s %d★) in %s (want %s), motif %s; its yarn is spent and nothing else (%s); it went into her store (%d -> %d) and she is holding it to place (%s)" % [kind, str(look.get("t", "")), int(look.get("s", 0)), cs[3], cs[4], str(look.get("c", [])), str(want_c), str(look.get("m", "")), left_ok, n0, kh.stored().size(), holding],
			str(look.get("t", "")) == cs[3] and int(look.get("s", 0)) == int(cs[4]) and look.get("c", []) == want_c and left_ok and kh.stored().size() == n0 + 1 and holding
			and (KnitHome.cfg()["motifs"][kind][cs[3]] as Array).has(str(look.get("m", ""))))
		_rule("holding the new " + kind)
		# what she holds wears her yarn: the cloth's colour map and the tassels
		var pal: Array = KnitHome.palette(look)
		var img: Image = KnitHome.image(look)
		var seen := {}
		for y in range(0, img.get_height(), 2):
			for x in range(0, img.get_width(), 2):
				var px := img.get_pixel(x, y)
				for i in pal.size():
					var pc: Color = pal[i]
					if absf(px.r - pc.r) < 0.06 and absf(px.g - pc.g) < 0.06 and absf(px.b - pc.b) < 0.06:
						seen[i] = int(seen.get(i, 0)) + 1
						break
		var cloth := 0
		var trim_ok := true
		var trims := 0
		for mi in m.ghost.find_children("*", "MeshInstance3D", true, false):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var base: Material = (mi as MeshInstance3D).mesh.surface_get_material(i)
				var over: Material = (mi as MeshInstance3D).get_surface_override_material(i)
				if base != null and base.resource_name.ends_with("_knit") and over is ShaderMaterial and (over as ShaderMaterial).get_shader_parameter("design") == KnitHome.texture(look):
					cloth += 1
				if base != null and base.resource_name.ends_with("_trim"):
					trims += 1
					if not (over is BaseMaterial3D) or _hex((over as BaseMaterial3D).albedo_color) != _hex(pal[1]):
						trim_ok = false
		var main_most: bool = int(seen.get(0, 0)) > 0 and (seen.size() >= 2 or kind == "knit_cushion")
		_c("%s: its cloth is drawn from her yarn (colours seen in the map: %s of palette %s), on the knit shader (%d surface), its trim in the second colour (%d, %s)" % [kind, str(seen), str(pal.slice(0, 3).map(func(c): return _hex(c))), cloth, trims, trim_ok],
			main_most and cloth == 1 and trims >= 1 and trim_ok and img.get_width() == (KnitHome.ROUND_COLS if kind == "knit_rug_round" else int(KnitHome.kind_cfg(kind)["grid"][0])))
		# the tapestry: not in the middle of the room
		if kind == "knit_tapestry":
			var mid: Vector2 = m.cam.unproject_position(Vector3(ir.get_center().x, 0, ir.get_center().y))
			m._update_ghost(mid)
			var mid_ok: bool = m.ghost_valid
			var why: String = kh.why_not(m.ghost, m.ghost.position)
			m._build_click(mid, false)
			_c("the tapestry can't go down in the middle of the room (valid %s, still held %s): \"%s\"" % [mid_ok, m.ghost != null, why], not mid_ok and m.ghost != null and why != "")
		var down: bool = _put(spots[kind])
		var f = _piece(int(look.get("n", 0)))
		_c("%s: placed in her house for nothing (down %s, coins %d -> %d), out of the store (%s), flush on a wall if it hangs (%s)" % [kind, down, coins0, Game.coins, not kh.in_store(int(look.get("n", 0))), "y %.2f" % (f.position.y if f != null else -1.0)],
			down and f != null and Game.coins == coins0 and not kh.in_store(int(look.get("n", 0))) and m.furniture.has(f))
		_rule("after placing the " + kind)
		await m._wait(0.5) # build mode, opened for the piece, shuts again
		_c("%s: Build & Buy, opened to place it, shuts again once it's down (%s)" % [kind, m.mode == m.Mode.LIVE], m.mode == m.Mode.LIVE)
	_c("none of the five is a sweater: sweaters %d -> %d, knits counted %d -> %d, the ledger and the Lookbook unchanged (%s, %s)" % [sw0, Game.sweaters.size(), xp0, Game.knit_xp, JSON.stringify(Game.flags.get("ledger", {})) == ledger0, JSON.stringify(Game.wardrobe) == ward0],
		Game.sweaters.size() == sw0 and Game.knit_xp == xp0 and JSON.stringify(Game.flags.get("ledger", {})) == ledger0 and JSON.stringify(Game.wardrobe) == ward0)

	# --- pictures: each piece close, then the room
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.3)
	for kind in KnitHome.kinds():
		var f = _piece(int((made[kind] as Dictionary).get("n", 0)))
		if f == null:
			continue
		var wall: bool = f.is_wall()
		m.cam_target = f.position + Vector3(0, 0.9 if wall else -0.4, 0)
		m.cam_dist = {"knit_rug": 4.6, "knit_rug_round": 3.6, "knit_cushion": 2.6, "knit_blanket": 2.6, "knit_tapestry": 4.2}[kind]
		await m._wait(1.2)
		await m._shot("99_knithome_%s.png" % kind)
	m.cam_target = Vector3(ir.get_center().x, 0.3, ir.get_center().y)
	m.cam_dist = 10.0
	await m._wait(1.2)
	await m._shot("99_knithome_room.png")

	# --- never sold, never from the catalogue
	var rug = _piece(int((made["knit_rug"] as Dictionary).get("n", 0)))
	var listed: Array = KnitHome.kinds().filter(func(id): return Catalog.INDOOR.has(id) or Catalog.OUTDOOR.has(id) or m.hud.item_buttons.has(id))
	m.set_mode(m.Mode.BUILD)
	m._begin_place("knit_rug")
	var from_nothing: bool = m.ghost != null
	if m.ghost != null:
		m._cancel_ghost()
	_c("none is in the catalogue (%s), one can't be begun from nothing (%s), and taking one up is worth nothing (%dc)" % [str(listed), from_nothing, m.buildplus.sell_value(rug) if rug != null else -1],
		listed.is_empty() and not from_nothing and rug != null and m.buildplus.sell_value(rug) == 0 and m.buildplus.sell_wood(rug) == 0)

	# --- moved, taken up (into the store), undone, taken up again, handed back from the list
	m.cam_target = Vector3(ir.get_center().x, 0.3, ir.get_center().y)
	m.cam_dist = 11.0
	await m._wait(1.0)
	var cushion = _piece(int((made["knit_cushion"] as Dictionary).get("n", 0)))
	var cn: int = int((made["knit_cushion"] as Dictionary).get("n", 0))
	var at0: Vector3 = cushion.position if cushion != null else Vector3.ZERO
	var moved := false
	if cushion != null:
		m._build_click(m.cam.unproject_position(cushion.position + Vector3(0, 0.08, 0)), false)
		var held: bool = m.ghost == cushion
		var btn: String = m.hud.sell_btn.text
		var pts: Array = _floor_points(ir, 0.25).filter(func(p): return (p as Vector3).distance_to(at0) > 1.0)
		moved = held and _put(pts) and cushion.position.distance_to(at0) > 0.5 and m.furniture.has(cushion)
		_c("the cushion moves like any piece (picked up %s, set down %.1f m off), and its bar offers \"%s\", not a sale" % [held, cushion.position.distance_to(at0), btn], moved and btn == KnitHome.line("put_away_btn"))
		_rule("after moving the cushion")
		m.buildplus.undo()
		_c("undo puts the cushion back where it lay (%s)" % str(cushion.position), cushion.position.distance_to(at0) < 0.01)
		# taken up
		m._build_click(m.cam.unproject_position(cushion.position + Vector3(0, 0.08, 0)), false)
		var c1 := Game.coins
		m._sell_ghost()
		await m._wait(0.1)
		var away: bool = kh.in_store(cn) and _piece(cn) == null and Game.coins == c1
		_c("taken up (Del) the cushion is folded away into her store, for no coins (%s; \"%s\")" % [away, m.hud.toast_label.text], away)
		_rule("after putting the cushion away")
		m.buildplus.undo()
		await m._wait(0.1)
		var back = _piece(cn)
		_c("undo sets it out again where it lay, out of the store, with its look (%s)" % [back != null], back != null and not kh.in_store(cn) and back.position.distance_to(at0) < 0.01
			and JSON.stringify(back.get_meta("kh")) == JSON.stringify(made["knit_cushion"]))
		_rule("after undoing that")
		if back != null:
			m._build_click(m.cam.unproject_position(back.position + Vector3(0, 0.08, 0)), false)
			m._sell_ghost()
		await m._wait(0.4)
		# the list in Build & Buy
		var row = null
		for b in kh.list_btns:
			if int(b["n"]) == cn:
				row = b["button"]
		var shown: bool = kh._list != null and kh._list.visible and row != null
		await m._shot("99_knithome_list.png")
		if row != null:
			(row as Button).pressed.emit()
		var handed: bool = m.ghost != null and m.ghost.item_id == "knit_cushion" and JSON.stringify(m.ghost.get_meta("kh")) == JSON.stringify(made["knit_cushion"])
		_c("\"Your knits\" in Build & Buy lists what she has put by (%s) and a click hands it back to place (%s)" % [shown, handed], shown and handed)
		# Esc keeps it
		m._cancel_ghost()
		await m._wait(0.3)
		_c("Esc while holding it keeps it for later (in the store %s, nowhere placed %s)" % [kh.in_store(cn), _piece(cn) == null], kh.in_store(cn) and _piece(cn) == null)
		_rule("after Esc")
		# on a table
		kh.begin_place(cn)
		var table = null
		for f in m.furniture:
			if is_instance_valid(f) and f.surface_top() > 0.0 and f.lv() == 0:
				table = f
		var on_table := false
		if table != null and m.ghost != null:
			var sp: Vector2 = m.cam.unproject_position(table.position + Vector3(0, table.surface_top(), 0))
			m._update_ghost(sp)
			on_table = m.ghost_valid and absf(m.ghost.position.y - table.surface_top()) < 0.02
			if on_table:
				m._build_click(sp, false)
		_c("the cushion lies on a table too (%s: %s)" % [table.item_id if table != null else "no table", on_table], table == null or (on_table and _piece(cn) != null))
		if m.ghost != null:
			_put(_floor_points(ir, 0.25))
		_rule("after the table")
		# on the sofa's seat, and folded away when the sofa goes
		var sofa = null
		for f in m.furniture:
			if is_instance_valid(f) and f.item_id == "sofa":
				sofa = f
		var cu = _piece(cn)
		if sofa != null and cu != null:
			m.furniture.erase(cu) # (off the table and into her hands again)
			kh.keep(cu.get_meta("kh"), cu)
			cu.free()
			m.set_mode(m.Mode.BUILD)
			kh.begin_place(cn)
			cu = m.ghost
			var seat: Array = KnitHome.rest_on(sofa)
			var sr: Rect2 = seat[1]
			var sp2 := Vector2.ZERO
			var seat_ok := false
			for fx in [0.5, 0.25, 0.75, 0.1, 0.9]: # (the table may stand between the camera and part of the seat)
				for fz in [0.5, 0.3, 0.7]:
					if seat_ok:
						continue
					sp2 = m.cam.unproject_position(Vector3(sr.position.x + sr.size.x * fx, float(seat[0]), sr.position.y + sr.size.y * fz))
					m._update_ghost(sp2)
					seat_ok = cu != null and m.ghost == cu and m.ghost_valid and absf(cu.position.y - float(seat[0])) < 0.02
			if seat_ok:
				m._build_click(sp2, false)
			_c("the cushion lies on the sofa's seat (at %.2f m, the seat %.2f; down %s)" % [cu.position.y, float(seat[0]), m.ghost == null], seat_ok and m.ghost == null and _piece(cn) == cu)
			m.set_mode(m.Mode.LIVE)
			m.cam_target = cu.position
			m.cam_dist = 3.2
			await m._wait(1.2)
			await m._shot("99_knithome_sofa.png")
			m.cam_target = Vector3(ir.get_center().x, 0.3, ir.get_center().y)
			m.cam_dist = 11.0
			await m._wait(1.0)
			var lamp_host: Vector3 = sofa.position
			sofa.position = Vector3(-40, 0, -40) # the sofa gone from under it
			await m._wait(0.6)
			_c("with the sofa gone from under it the cushion is folded away into her store, not left in the air (%s)" % [kh.in_store(cn)], kh.in_store(cn) and _piece(cn) == null)
			sofa.position = lamp_host
			_rule("after the sofa went")
			m.set_mode(m.Mode.BUILD)
			await m._wait(0.3)
			kh.begin_place(cn)
			_put(_floor_points(ir, 0.25))
		# undo of a placing: back into the store, not lost
		var blanket = _piece(int((made["knit_blanket"] as Dictionary).get("n", 0)))
		var bn: int = int((made["knit_blanket"] as Dictionary).get("n", 0))
		if blanket != null:
			m._build_click(m.cam.unproject_position(blanket.position + Vector3(0, 0.05, 0)), false)
			m._sell_ghost()
			await m._wait(0.1)
			kh.begin_place(bn)
			var put2: bool = _put(_floor_points(ir, 0.25))
			m.buildplus.undo()
			await m._wait(0.1)
			var in_store: bool = kh.in_store(bn) and _piece(bn) == null
			_c("undoing a piece's placing puts it back in her store, not out of the game (placed %s, in the store %s)" % [put2, in_store], put2 and in_store)
			_rule("after undoing a placing")
			kh.begin_place(bn)
			_put(_floor_points(ir, 0.25))
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.3)

	# --- a JSON save and load: the placed and the stored keep their looks
	var tap = _piece(int((made["knit_tapestry"] as Dictionary).get("n", 0)))
	if tap != null: # one in the store for the round trip
		m.set_mode(m.Mode.BUILD)
		await m._wait(0.8)
		m.cam_target = Vector3(ir.get_center().x, 0.3, ir.get_center().y)
		m._build_click(m.cam.unproject_position(tap.position + Vector3(0, 1.3, 0)), false)
		if m.ghost == tap:
			m._sell_ghost()
		m.set_mode(m.Mode.LIVE)
	var before_looks := {}
	for f in m.furniture:
		if is_instance_valid(f) and f.has_meta("kh"):
			before_looks[int(f.get_meta("kh")["n"])] = [JSON.stringify(f.get_meta("kh")), f.position, f.item_id]
	var store_json: String = JSON.stringify(kh.stored())
	var entries: Array = JSON.parse_string(JSON.stringify(m.furniture.filter(func(f): return f.has_meta("kh")).map(func(f): return m.furniture_entry(f))))
	var flags_json: Variant = JSON.parse_string(JSON.stringify(Game.flags.get("knit_home", {})))
	for f in m.furniture.duplicate():
		if f.has_meta("kh"):
			m.furniture.erase(f)
			f.free()
	Game.flags["knit_home"] = flags_json
	for e in entries:
		m._spawn_entry(e)
	await m._wait(0.3)
	var same := true
	var dressed := true
	for f in m.furniture:
		if is_instance_valid(f) and f.has_meta("kh"):
			var n := int(f.get_meta("kh")["n"])
			var was: Array = before_looks.get(n, ["", Vector3.INF, ""])
			var now: String = JSON.stringify(JSON.parse_string(JSON.stringify(f.get_meta("kh"))))
			if JSON.stringify(JSON.parse_string(str(was[0]))) != now or f.position.distance_to(was[1]) > 0.002 or f.item_id != str(was[2]):
				same = false
			var has_mat := false
			for mi in f.find_children("*", "MeshInstance3D", true, false):
				for i in (mi as MeshInstance3D).mesh.get_surface_count():
					var over: Material = (mi as MeshInstance3D).get_surface_override_material(i)
					if over is ShaderMaterial and (over as ShaderMaterial).get_shader_parameter("design") == KnitHome.texture(f.get_meta("kh")):
						has_mat = true
			dressed = dressed and has_mat
	var kept_n: int = m.furniture.filter(func(f): return f.has_meta("kh")).size()
	_c("a JSON save and load keeps each placed piece where it was with its look (%d of %d, same %s, dressed %s) and the store's (%s)" % [kept_n, before_looks.size(), same, dressed, JSON.stringify(JSON.parse_string(JSON.stringify(kh.stored()))) == JSON.stringify(JSON.parse_string(store_json))],
		kept_n == before_looks.size() and kept_n >= 4 and same and dressed and JSON.stringify(JSON.parse_string(JSON.stringify(kh.stored()))) == JSON.stringify(JSON.parse_string(store_json)) and kh.stored().size() >= 1)
	_rule("after the save and load")

	# --- her own pattern on the needles: used for this knit, then cleared
	var chart: Dictionary = Patterns.blank(6, 6)
	chart["name"] = "Check test"
	chart["colours"] = ["#2a4a7a", "#f2e6c8", "#c8452e"]
	chart["cells"] = "001100001100110011110011002200002200"
	Game.flags["patterns"] = {"my_1": chart}
	Game.flags["knit_design"] = "my_1"
	_bag([["wool", 3, 1]])
	await _knit("knit_cushion", [["wool", 1], ["wool", 1]])
	var pl: Dictionary = m.ghost.get_meta("kh") if m.ghost != null and m.ghost.has_meta("kh") else {}
	var pimg: Image = KnitHome.image(pl) if not pl.is_empty() else null
	var navy := 0
	var red := 0
	if pimg != null:
		for y in pimg.get_height():
			for x in pimg.get_width():
				var px := pimg.get_pixel(x, y)
				if px.b > px.r + 0.12:
					navy += 1
				elif px.r > px.b + 0.3:
					red += 1
	_c("with her own pattern queued the cushion is knitted in that chart (motif %s, its colours %s, navy stitches %d, red %d) and the queue is used up (%s)" % [str(pl.get("m", "")), str(pl.get("c", [])), navy, red, not Game.flags.has("knit_design")],
		str(pl.get("m", "")) == "chart" and pl.has("p") and pl.get("c", []) == ["2a4a7a", "f2e6c8", "c8452e"] and navy > 200 and red > 20 and not Game.flags.has("knit_design"))
	if m.ghost != null:
		_put(_floor_points(ir, 0.25))
	await m._wait(0.5)
	_rule("after the pattern knit")

	# --- Act 1's guided part: a house piece never fires the story's knit_done
	var flags0: Dictionary = Game.flags.duplicate(true)
	Game.flags.erase("act1_done")
	Game.flags["act1_flock_in"] = true
	Game.flags.erase("seen_act1_knit3")
	Game.flags.erase("act1_knit3")
	_bag([["wool", 2, 1]])
	m._knit_home = "knit_cushion"
	m._knit_scarf = false
	m._knit_units = [{"id": "wool", "stars": 1}, {"id": "wool", "stars": 1}]
	m._finish_knit(1, "common")
	await m._wait(1.4)
	var quiet: bool = not m.story.is_playing() and Game.flags.get("act1_knit3") != true
	if m.ghost != null:
		m._cancel_ghost()
	if m.story.is_playing():
		m.story.stop() if m.story.has_method("stop") else null
	_c("finishing a house piece where a sweater would start Act 1's next scene starts nothing (%s), and the next knit is a sweater again (%s)" % [quiet, m._knit_home == ""], quiet and m._knit_home == "")
	var keep_kh = Game.flags.get("knit_home")
	Game.flags = flags0
	Game.flags["knit_home"] = keep_kh
	m.set_mode(m.Mode.LIVE)
	_rule("at the end")
	m._set_cam_lock(true)
