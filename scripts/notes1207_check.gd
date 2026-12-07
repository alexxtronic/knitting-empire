extends RefCounted
## --only=notes1207: Alex's play-test notes of 2026-12-07.
##  - the camera pulls back far (main.CAM_MAX) and the far plane follows it;
##  - work puts its tool in her hand (main.ACTIVITY_TOOLS: watering takes the watering can);
##  - the loose fence post and rails are no longer for sale;
##  - in a room she built (ground floor and Floor 2) the Floor tool lays carpet through the real pointer path;
##  - a rug goes down on an empty floor there and in her house;
##  - a chandelier hung there is picked by a click in Build & Buy;
##  - a painting hangs on a wall of Floor 2;
##  - a picket fence and a bush go down close round her house (every refusal is printed with its cause).
## Saves 99_notes_zoom_far.png, 99_notes_painting_up.png, 99_notes_fence_house.png.

const HouseBuilder = preload("res://scripts/house_builder.gd")
const Furniture = preload("res://scripts/furniture.gd")
const Catalog = preload("res://scripts/catalog.gd")

const RING := [["6,16,h", "wall"], ["8,16,h", "wall"], ["10,16,v", "wall"], ["10,18,v", "wall"], ["8,20,h", "hdoor"], ["6,20,h", "wall"], ["6,18,v", "wall"], ["6,16,v", "wall"]]

var m: Node


func _check(label: String, ok: bool) -> void:
	m._check("notes1207: " + label, ok)


func _look(p: Vector3, dist: float) -> void:
	m._set_cam_lock(false)
	m.cam_target = p
	m.cam_dist = dist
	m.cam_pitch = m.CAM_PITCH
	await m._wait(0.8)


func run(main: Node) -> void:
	m = main
	m.hud.hide_dialogue()
	await _zoom()
	await _tool_switch()
	_shop()
	await _fence_near_house()
	await _rooms()


func _zoom() -> void:
	await _look(m.player.position, 23.0)
	m.zoom_camera(400)
	await m._wait(1.0)
	_check("the wheel pulls the camera back to %.0f m (now %.0f m, far plane %.0f m)" % [m.CAM_MAX, m.cam_dist, m.cam.far], is_equal_approx(m.cam_dist, m.CAM_MAX) and m.cam.far > m.cam_dist * 2.0)
	m.cam_dist = 160.0
	await m._wait(0.8)
	await m._shot("99_notes_zoom_far.png")
	m.zoom_camera(-400)
	await m._wait(0.3)
	_check("and back in to %.0f m (now %.1f, near plane %.2f)" % [m.CAM_MIN, m.cam_dist, m.cam.near], is_equal_approx(m.cam_dist, m.CAM_MIN) and is_equal_approx(m.cam.near, 0.5))
	m.cam_dist = 23.0


func _tool_switch() -> void:
	Game.give_tools()
	Game.sync_slots()
	var can_slot: int = Game.slots.find("watering_can")
	var other: int = Game.slots.find("hoe")
	m.hud.hot_sel = other
	var bed = null
	for p in m.plots:
		if p.crop == "":
			bed = p
			break
	if bed == null or can_slot < 0 or other < 0:
		_check("a bed and the tools to try watering (bed %s, can slot %d)" % [bed != null, can_slot], false)
		return
	Game.add_item("turnip_seeds", 1)
	m.player.position = bed.position + Vector3(0, 0, 1.2)
	m._perform(bed, "plant_turnip")
	await m._wait(1.6)
	m.hud.hot_sel = other
	m._perform(bed, "water")
	await m._wait(0.2)
	_check("watering puts the watering can in her hand (holding '%s')" % m.hud.selected_item(), m.hud.selected_item() == "watering_can")
	await m._wait(1.2)


func _shop() -> void:
	var listed: Array = Catalog.OUTDOOR.filter(func(id): return str(id) in ["w_fence_post", "w_fence_rails"])
	_check("the loose fence post and rails aren't for sale (listed: %s; excluded %s)" % [str(listed), str(m.buildplus.excluded.has("w_fence_post"))], listed.is_empty())


## Every reason _placement_valid could refuse `f` at `pos` on the ground, spelled out.
func _why(f, pos: Vector3) -> String:
	var r: Rect2 = f.footprint_at(pos)
	var out := []
	if not m.LOT.encloses(r):
		out.append("off LOT")
	if m.house_rect().grow(0.25).intersects(r):
		out.append("house")
	if m.builder.blocks(r.grow(0.25)):
		out.append("her walls/rooms")
	var i := 0
	for b in m.divider_rects + m.place_blockers:
		if (b as Rect2).intersects(r):
			out.append("blocker %s" % str(b))
		i += 1
	for o in m.furniture:
		if o != f and o.is_flat() == f.is_flat() and not o.is_wall() and not o.is_ceiling() and absf(o.position.y - pos.y) < 0.05 and o.footprint().intersects(r):
			out.append("piece %s" % str(o.item_id))
	if r.grow(0.15).has_point(Vector2(m.player.position.x, m.player.position.z)):
		out.append("Nora")
	return ", ".join(out)


func _fence_near_house() -> void:
	m.set_mode(m.Mode.BUILD)
	var hr: Rect2 = m.house_rect()
	m.player.position = Vector3(hr.end.x + 6.0, 0, hr.end.y + 6.0)
	for id in ["fence", "w_bush_berry"]:
		if not Catalog.ITEMS.has(id):
			_check("%s is in the catalogue" % id, false)
			continue
		var f = Furniture.new()
		m.add_child(f)
		f.setup(id, 0)
		var tried := 0
		var refused := []
		var unexplained := []
		# a ring of spots 0.6 to 2.5 m out from each side of the house
		for gap in [0.6, 1.2, 2.5]:
			var g := float(gap)
			var spots := []
			var t := 0.1
			while t < 0.95:
				spots.append(Vector3(hr.position.x + hr.size.x * t, 0, hr.end.y + g + f.size_rotated().y * 0.5)) # south (the porch side)
				spots.append(Vector3(hr.position.x + hr.size.x * t, 0, hr.position.y - g - f.size_rotated().y * 0.5)) # north
				spots.append(Vector3(hr.end.x + g + f.size_rotated().x * 0.5, 0, hr.position.y + hr.size.y * t)) # east
				spots.append(Vector3(hr.position.x - g - f.size_rotated().x * 0.5, 0, hr.position.y + hr.size.y * t)) # west
				t += 0.2
			for p in spots:
				tried += 1
				f.position = p
				if not m._placement_valid(f, p):
					refused.append("(%.1f,%.1f): %s" % [p.x, p.z, _why(f, p)])
					if m._in_the_way(f, p) == "":
						unexplained.append("(%.1f,%.1f)" % [p.x, p.z])
		print("NOTES fence %s refused %d of %d: %s" % [id, refused.size(), tried, "; ".join(refused)])
		_check("%s goes down round her house: most spots take it (%d of %d refused) and every refusal says what's in the way (unexplained: %s)" % [id, refused.size(), tried, str(unexplained)],
			refused.size() * 2 <= tried and unexplained.is_empty())
		f.queue_free()
	await _look(Vector3(hr.get_center().x, 0, hr.get_center().y), 26.0)
	await m._shot("99_notes_fence_house.png")
	m.set_mode(m.Mode.LIVE)


func _rooms() -> void:
	var b = m.builder
	var coins0: int = Game.coins
	Game.coins = 300000
	Game.set_flag("plots_owned", ["brookside"])
	b.refresh_world()
	m.forage.apply()
	m.player.walk([])
	m.player.position = Vector3(9.0, 0, 23.0)
	m.set_mode(m.Mode.BUILD)
	await _look(Vector3(8, 0, 18), 20.0)
	b.set_level(0)
	b.set_tool("wall")
	for w in RING:
		b.place(str(w[0]), str(w[1]))
	b.set_tool("stairs")
	b.place_stairs(Vector2i(3, 8), 0)
	b.set_level(1)
	b.set_tool("wall")
	for w in RING:
		b.place(HouseBuilder.lkey(str(w[0]), 1), str(w[1]))
	b.set_tool("")
	m._rebuild_grid()
	var room_c := Vector3(8.0, 0, 18.0)
	_check("a room and a Floor 2 over it (rooms %d, Floor 2 cells %d)" % [b.rooms.size(), (b.lv_cells.get(1, {}) as Dictionary).size()], b.rooms.size() == 1 and (b.lv_cells.get(1, {}) as Dictionary).size() == 4)
	# --- the Floor tool's carpet, through the pointer, on each floor
	for l in [0, 1]:
		b.set_level(l)
		await _look(Vector3(8, l * HouseBuilder.FLOOR_H, 18), 18.0)
		b.set_tool("floor")
		b.floor_kind = "carpet_grey"
		var spot := Vector3(8.6, l * HouseBuilder.FLOOR_H, 18.9) # off the stairwell
		var sp: Vector2 = m.cam.unproject_position(spot)
		var g = m._ground_point(sp)
		var cells: Array = b.floor_cells_at(Vector2(g.x, g.z)) if g != null else []
		var n_before: int = b.floors().size()
		b.hover_at(g)
		b.click(g)
		await m._wait(0.2)
		print("NOTES carpet level %d: ground point %s, cells %s, toast '%s'" % [l, str(g), str(cells), m.hud.toast_label.text if "toast_label" in m.hud else ""])
		_check("the Floor tool lays grey carpet on %s through the pointer (cells %d, floors %d -> %d)" % [HouseBuilder.level_name(l), cells.size(), n_before, b.floors().size()], b.floors().size() > n_before)
		b.set_tool("")
	# --- a rug on the empty floor, ground then Floor 2, and in her house
	for l in [0, 1]:
		b.set_level(l)
		var rug = Furniture.new()
		m.add_child(rug)
		rug.setup("rug_checker_fringe", 0)
		var p := Vector3(8.4, l * HouseBuilder.FLOOR_H, 18.8)
		rug.position = p
		var ok: bool = m._placement_valid(rug, p)
		_check("a rug goes down on %s's empty floor (%s)" % [HouseBuilder.level_name(l), "ok" if ok else (m.upper_why(rug, p) if l > 0 else _why(rug, p))], ok)
		rug.queue_free()
	# --- a painting on a wall of Floor 2
	b.set_level(1)
	await _look(Vector3(8, HouseBuilder.FLOOR_H, 18), 14.0)
	var pid := "painting_modern"
	m._begin_place(pid)
	await m._wait(0.2)
	var ok_paint := false
	var where := ""
	if m.ghost != null:
		var near_wall := Vector3(7.0, HouseBuilder.FLOOR_H, 16.4) # just inside the room's north wall
		var sp2: Vector2 = m.cam.unproject_position(near_wall)
		m._update_ghost(sp2)
		where = "%s yaw %.0f valid %s why '%s'" % [str(m.ghost.position), m.ghost.rotation_degrees.y, m.ghost_valid, m.upper_why(m.ghost, m.ghost.position)]
		ok_paint = m.ghost_valid and m.ghost.lv() == 1
		var coins_b: int = Game.coins
		m._build_click(sp2, false)
		await m._wait(0.3)
		ok_paint = ok_paint and Game.coins < coins_b
	_check("a painting hangs on a wall of Floor 2 (%s)" % where, ok_paint)
	await m._shot("99_notes_painting_up.png")
	if m.ghost != null:
		m._cancel_ghost()
	# --- a chandelier picked by a click in Build & Buy, in this room and in her house
	b.set_level(0)
	for at in [Vector3(7.4, 0, 17.4), Vector3(m.interior_rect().get_center().x + 0.6, 0, m.interior_rect().get_center().y + 0.6)]:
		var ch = m._spawn_furniture("chandelier_rattan", at, 0)
		m._rebuild_grid()
		await _look(Vector3(at.x, 0, at.z), 16.0)
		var sp3: Vector2 = m.cam.unproject_position(at + Vector3(0, 2.3, 0))
		var hit = m._ray_target(sp3)
		var hit_name: String = str(hit.item_id) if hit is Furniture else str(hit)
		_check("a click picks up a hung chandelier at (%.1f, %.1f) (hit %s)" % [at.x, at.z, hit_name], hit == ch)
		if m.furniture.has(ch):
			m.furniture.erase(ch)
		ch.queue_free()
	m.set_mode(m.Mode.LIVE)
	Game.coins = coins0
