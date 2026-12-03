extends RefCounted
## --only=luxury: the luxury interior pack of 2026-12-01 (art/world_assets/luxury_decor; Alex: "luxury interior
## items that will all be priced 40% more than average"). Each is its model at the catalogue's
## height with a catalogue picture, and Build mode finds each a spot in her cleared house, eight at a time.
## Saves 93_luxury_catalog.png and 93_luxury_<n>.png.

const Catalog = preload("res://scripts/catalog.gd")
const Furniture = preload("res://scripts/furniture.gd")

const IDS := ["egg_chair_leather", "footstool_leather", "lounge_chair_velvet", "wishbone_chair", "sideboard_tambour",
	"pendant_tiered", "mushroom_lamp_cream", "vase_glass", "relief_panel",
	"coffee_table_pedestal", "wall_clock_brass", "mirror_pebble", "swan_chair_velvet", "nesting_tables"]
const GROUP := 8


## The height of f's meshes from its own floor (a hung piece measured from where it hangs).
static func height_of(f: Node3D) -> float:
	var lo := INF
	var hi := -INF
	for m in f.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = minf(lo, box.position.y)
		hi = maxf(hi, box.end.y)
	return hi - lo if hi > lo else 0.0


func run(m: Node) -> void:
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	var bad_model := []
	var bad_height := []
	for id in IDS:
		if not Catalog.ITEMS.has(id):
			bad_model.append(id + " (not in the catalogue)")
			continue
		var item: Dictionary = Catalog.ITEMS[id]
		if not ResourceLoader.exists(str(item.get("model", ""))):
			bad_model.append(id + " (no model)")
			continue
		var f = Furniture.new()
		m.add_child(f)
		f.setup(id, 0)
		var h := height_of(f)
		if absf(h - float(item["height"])) > maxf(0.03, 0.12 * float(item["height"])):
			bad_height.append("%s %.2f m, catalogue %.2f" % [id, h, float(item["height"])])
		f.queue_free()
	m._check("the luxury pieces are their models (%d of %d; wrong: %s)" % [IDS.size() - bad_model.size(), IDS.size(), str(bad_model)], bad_model.is_empty())
	m._check("each stands at the catalogue's height (wrong: %s)" % str(bad_height), bad_height.is_empty())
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
	var card = m.hud.item_buttons.get("sideboard_tambour")
	var sc = card.get_parent() if card != null else null
	while sc != null and not (sc is ScrollContainer):
		sc = sc.get_parent()
	if sc != null:
		(sc as ScrollContainer).ensure_control_visible(card)
	await m._wait(0.6)
	await m._shot("93_luxury_catalog.png")
	m.set_mode(m.Mode.LIVE)
	var ir: Rect2 = m.interior_rect()
	m.player.position = Vector3(ir.end.x - 0.4, 0, ir.end.y - 0.4)
	Game.hour = 11.0
	m._set_cam_lock(false)
	var placed_all := []
	for g in range(0, IDS.size(), GROUP):
		for f in m.furniture.duplicate():
			if ir.grow(0.3).has_point(Vector2(f.position.x, f.position.z)):
				m.furniture.erase(f)
				f.queue_free()
		await m._wait(0.2)
		for id in IDS.slice(g, g + GROUP):
			var probe = Furniture.new()
			m.add_child(probe)
			probe.setup(id, 0)
			var spot = null
			var z := ir.position.y
			while spot == null and z < ir.end.y:
				var x := ir.position.x
				while x < ir.end.x:
					var p := Vector3(x + probe.size_rotated().x * 0.5, 0, z + probe.size_rotated().y * 0.5)
					if m._placement_valid(probe, p):
						spot = p
						break
					x += 0.25
				z += 0.25
			probe.queue_free()
			if spot != null:
				m._spawn_furniture(id, spot, 0)
				placed_all.append(id)
		m._rebuild_grid()
		m.cam_target = Vector3(ir.get_center().x, 0.6, ir.position.y + 1.6)
		m.cam_dist = 8.5
		await m._wait(1.6)
		await m._shot("93_luxury_%d.png" % (g / GROUP))
	m._check("Build mode finds a spot in her house for each (%d of %d; missing %s)" % [placed_all.size(), IDS.size(), str(IDS.filter(func(id): return not placed_all.has(id)))],
		placed_all.size() == IDS.size())
	m._set_cam_lock(true)
