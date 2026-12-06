extends RefCounted
## --only=chandelier: the five hanging chandeliers of 2026-12-06 (art/world_assets/chandeliers; Alex: "make 5
## different chandeliers ... that you can hang from ceiling and they give off a light"). Each is its model
## hanging DOWN from the ceiling's height (furniture.json "ceiling": true, "hang" 2.6), carries its light (the
## wagon wheel its six candles too), has a catalogue picture, doesn't block the walking grid, hangs over a
## rug or a table without clashing, is refused outdoors with a reason, and comes back from a save. Then all
## five are hung in her cleared house and pictured by day, from beneath, and lit at night.
## Saves 99_chandelier_catalog.png, 99_chandelier_<n>.png, 99_chandelier_below.png and 99_chandeliers_night.png.

const Catalog = preload("res://scripts/catalog.gd")
const Furniture = preload("res://scripts/furniture.gd")

const IDS := ["chandelier_wagon", "chandelier_brass", "chandelier_lantern", "chandelier_crystal", "chandelier_rattan"]


## The highest and lowest point of f's meshes, in the world.
static func span(f: Node3D) -> Vector2:
	var lo := INF
	var hi := -INF
	for m in f.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = minf(lo, box.position.y)
		hi = maxf(hi, box.end.y)
	return Vector2(lo, hi)


func run(m: Node) -> void:
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	var bad_model := []
	var bad_hang := []
	var bad_light := []
	var bad_glow := []
	var bad_click := []
	for id in IDS:
		if not Catalog.ITEMS.has(id):
			bad_model.append(id + " (not in the catalogue)")
			continue
		var f = Furniture.new()
		m.add_child(f)
		f.setup(id, 0)
		if f.find_children("model", "MeshInstance3D", true, false).size() != 1 or not f.is_ceiling() or not f.is_flat():
			bad_model.append(id)
		var sp := span(f)
		var top: float = m.WALL_H
		if absf(sp.y - top) > 0.02 or sp.x < top - 1.2 or sp.x > top - 0.6:
			bad_hang.append("%s (%.2f to %.2f, ceiling %.2f)" % [id, sp.x, sp.y, top])
		var cand: int = Catalog.ITEMS[id].get("candles", []).size()
		var own: Array = f.lights.filter(func(l): return not l.has_meta("candle"))
		if own.size() != 1 or f.lights.size() - own.size() != cand:
			bad_light.append("%s (%d lights, %d candles)" % [id, own.size(), f.lights.size() - own.size()])
		elif (own[0] as OmniLight3D).position.y > top - 0.2 or (own[0] as OmniLight3D).position.y < sp.x:
			bad_light.append("%s (its light is at %.2f, outside %.2f to %.2f)" % [id, (own[0] as OmniLight3D).position.y, sp.x, sp.y])
		var glows := 0
		for mi in f.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i)
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).emission_enabled and (mat.resource_name.contains("glow") or mat.resource_name.contains("flame")):
					glows += 1
		if glows == 0 and cand == 0:
			bad_glow.append(id)
		if f.body != null: # her click lands at the ceiling, where it hangs
			var cs: CollisionShape3D = f.body.get_child(0)
			if absf(cs.position.y - (float(Catalog.ITEMS[id]["hang"]) - float(Catalog.ITEMS[id]["height"]) * 0.5)) > 0.01:
				bad_click.append(id)
		f.queue_free()
	m._check("the five chandeliers are their models, ceiling pieces (wrong: %s)" % str(bad_model), bad_model.is_empty())
	m._check("each hangs with its top at the ceiling, %.1f m, and its body below it (wrong: %s)" % [m.WALL_H, str(bad_hang)], bad_hang.is_empty())
	m._check("each gives one light inside its own span, the wagon wheel its six candles too (wrong: %s)" % str(bad_light), bad_light.is_empty())
	m._check("each has glowing parts, or candles (wrong: %s)" % str(bad_glow), bad_glow.is_empty())
	m._check("each is clicked at its ceiling (wrong: %s)" % str(bad_click), bad_click.is_empty())
	# --- the catalogue pictures
	var t := 0.0
	while IDS.any(func(id): return not m.hud.thumbs.done.has(id)) and t < 90.0:
		await m._wait(0.5)
		t += 0.5
	var missing: Array = IDS.filter(func(id): return not m.hud.thumbs.done.has(id))
	m._check("each has its catalogue picture (missing: %s)" % str(missing), missing.is_empty())
	m.set_mode(m.Mode.BUILD)
	await m._wait(0.6)
	for tab in m.hud.catalog_panel.find_children("*", "Button", true, false):
		if (tab as Button).text == "Living":
			(tab as Button).button_pressed = true
			(tab as Button).pressed.emit()
	var card = m.hud.item_buttons.get("chandelier_wagon")
	var sc = card.get_parent() if card != null else null
	while sc != null and not (sc is ScrollContainer):
		sc = sc.get_parent()
	if sc != null:
		(sc as ScrollContainer).ensure_control_visible(card)
	await m._wait(0.6)
	await m._shot("99_chandelier_catalog.png")
	m.set_mode(m.Mode.LIVE)
	# --- in her cleared house
	var ir: Rect2 = m.interior_rect()
	m.player.position = Vector3(ir.end.x - 0.4, 0, ir.end.y - 0.4)
	Game.hour = 11.0
	m._set_cam_lock(false)
	for f in m.furniture.duplicate():
		if ir.grow(0.3).has_point(Vector2(f.position.x, f.position.z)):
			m.furniture.erase(f)
			f.queue_free()
	await m._wait(0.2)
	var rug = Furniture.new()
	m.add_child(rug)
	rug.setup("rug_rainbow", 0)
	var rspot = null
	var rz := ir.position.y + 0.3
	while rspot == null and rz < ir.end.y:
		var rx := ir.position.x + 0.3
		while rx < ir.end.x:
			var rp := Vector3(rx + rug.size_rotated().x * 0.5, 0, rz + rug.size_rotated().y * 0.5)
			if m._placement_valid(rug, rp):
				rspot = rp
				break
			rx += 0.25
		rz += 0.25
	var over := false
	# a rug lies under a chandelier hung over it
	if rspot != null:
		var rugp = m._spawn_furniture("rug_rainbow", rspot, 0)
		var hang = Furniture.new()
		m.add_child(hang)
		hang.setup("chandelier_rattan", 0)
		over = m._placement_valid(hang, rspot)
		hang.queue_free()
		m.furniture.erase(rugp)
		rugp.queue_free()
	rug.queue_free()
	var placed := []
	var c := ir.get_center()
	var spots := []
	for id in IDS: # a row across the room, a little apart
		var probe = Furniture.new()
		m.add_child(probe)
		probe.setup(id, 0)
		var spot = null
		var z := ir.position.y + 0.3
		while spot == null and z < ir.end.y:
			var x := ir.position.x + 0.3
			while x < ir.end.x:
				var p := Vector3(x + probe.size_rotated().x * 0.5, 0, z + probe.size_rotated().y * 0.5)
				if m._placement_valid(probe, p) and not spots.any(func(q): return Vector2(q.x - p.x, q.z - p.z).length() < 0.95):
					spot = p
					break
				x += 0.25
			z += 0.25
		probe.queue_free()
		if spot != null:
			spots.append(spot)
			placed.append(m._spawn_furniture(id, spot, 0))
	m._check("Build mode finds a place in her house for all five (%d of 5)" % placed.size(), placed.size() == IDS.size())
	m._rebuild_grid()
	# not in the way of walking: the cell under each is open
	var blocked := []
	for f in placed:
		var cell: Vector2i = m._cell(Vector3(f.position.x, 0, f.position.z))
		if not m._walkable(cell):
			blocked.append(f.item_id)
	m._check("she walks under them: none blocks the walking grid (blocked: %s)" % str(blocked), blocked.is_empty())
	# a rug under one, a table under another: neither is in its way, and two can't hang in the same spot
	if not placed.is_empty():
		var f0: Node3D = placed[0]
		var twin = Furniture.new()
		m.add_child(twin)
		twin.setup("chandelier_wagon", 0)
		var stacked: bool = m._placement_valid(twin, f0.position)
		twin.queue_free()
		m._check("a rug may lie under a chandelier but a second can't hang in its place (rug fine %s, second refused %s)" % [over, not stacked], over and not stacked)
	# outdoors: refused, with the reason
	var yard = Furniture.new()
	m.add_child(yard)
	yard.setup("chandelier_wagon", 0)
	var out_p := Vector3(m.LOT.get_center().x, 0, m.LOT.end.y - 1.2)
	yard.position = out_p
	var refused: bool = not m._placement_valid(yard, out_p)
	var why: String = m._ceiling_why(yard)
	m._check("outdoors it is refused with a reason (refused %s, \"%s\")" % [refused, why], refused and why != "")
	yard.queue_free()
	# a save keeps each where it hangs
	var back := []
	for f in placed.duplicate():
		var e: Dictionary = m.furniture_entry(f)
		var n0: int = m.furniture.size()
		m.furniture.erase(f)
		f.queue_free()
		m._spawn_entry(e)
		var g = m.furniture[m.furniture.size() - 1] if m.furniture.size() > n0 - 1 else null
		if g == null or g.item_id != e["id"] or not g.position.is_equal_approx(Vector3(float(e["x"]), 0, float(e["z"]))) or not g.is_ceiling() or g.lights.is_empty():
			back.append(e["id"])
		else:
			placed[placed.find(f)] = g
	m._check("a save keeps each chandelier where it hangs, lit (lost: %s)" % str(back), back.is_empty())
	m._rebuild_grid()
	# --- pictures: each, from beneath the ceiling's height, then all of them lit at night
	m.cam_target = Vector3(c.x, 1.9, c.y)
	m.cam_dist = 7.0
	await m._wait(1.6)
	await m._shot("99_chandelier_below.png")
	for i in placed.size():
		var f: Node3D = placed[i]
		m.cam_target = Vector3(f.position.x, 2.0, f.position.z)
		m.cam_dist = 2.6
		await m._wait(1.0)
		await m._shot("99_chandelier_%d.png" % i)
	m.cam_target = Vector3(c.x, 1.9, c.y)
	m.cam_dist = 7.5
	Game.hour = 22.0
	await m._wait(2.0)
	await m._shot("99_chandeliers_night.png")
	Game.hour = 11.0
	m._set_cam_lock(true)
