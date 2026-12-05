extends RefCounted
## --only=pattern: her own sweater patterns (patterns.gd, pattern_designer.gd; Alex, 2026-11-30). The
## layout copied into data/pattern_designer.json still matches the sweater's rib mask; a chart's
## stitches land where they should on the colour map, a repeat centred on the front; the knitter's
## notes flag three colours in a row and a long float and pass a clean two-colour chart; the chair
## offers "Design a pattern…" once she has knitted; the page opens with the clock stopped, draws
## (mirrored too), keeps the pattern; the colours are the pattern's own swatches: a yarn adds one,
## five at most, "Change this colour" replaces one everywhere it is drawn and a yarn it already has
## makes the two one; Undo and Redo (the buttons and Cmd or Ctrl+Z, with Shift) step through a
## stroke, Fill, a colour change, the size, the placement and the ribs; "Use for my next knit" makes
## no sweater, says "Will be applied to your next knit" and names it on the chair's knit row, and
## "Don't use a pattern" shows only then; the next sweater is in it, hangs in her wardrobe, isn't in
## the Lookbook's count, locks the pattern and uses the queue up (the one after is the town's); she
## wears it (the fitted sweater with the pattern's own colour map); a villager who buys
## it wears it; the book and the choice come back from a save. Saves 86_pattern_designer.png,
## 86_pattern_worn.png and 86_pattern_villager.png. Leaves the game as it found it.

const Patterns = preload("res://scripts/patterns.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const WardrobePanel = preload("res://scripts/wardrobe_panel.gd")


func run(m: Node) -> void:
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "s": Game.sweaters.duplicate(), "d": Game.sweater_designs.duplicate(),
		"f": Game.sweater_fibres.duplicate(), "w": Game.wardrobe.duplicate(), "wd": Game.worn_design, "wq": Game.worn_quality, "xp": Game.knit_xp,
		"coins": Game.coins, "clock": Game.time_running, "cd": m.cam_dist, "pos": m.player.position}
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	Game.flags.erase("patterns")
	Game.flags.erase("knit_design")
	Patterns.forget()
	# --- the layout: the copy in data/ against the sweater's own rib mask
	var c: Dictionary = Patterns.cfg()
	var mask: Image = (load(Sweaters.TEX + "sweater_rib_mask.png") as Texture2D).get_image()
	var px := int(c["px"])
	var ok_mask := mask.get_width() == int(c["atlas"][0]) and mask.get_height() == int(c["atlas"][1])
	var seen := []
	for part in c["regions"]:
		var r: Dictionary = c["regions"][part]
		var mid := Vector2i(int(r["x"]) + int(r["w"]) * px / 2, int(r["y"]) + int(r["h"]) * px / 2)
		var last := Vector2i(int(r["x"]) + int(r["w"]) * px - 2, int(r["y"]) + int(r["h"]) * px - 2)
		var rib := str(part) in ["hem", "collar", "cuff"]
		var white: bool = mask.get_pixelv(mid).r > 0.5 and mask.get_pixelv(last).r > 0.5
		var black: bool = mask.get_pixelv(mid).r < 0.5 and mask.get_pixelv(last).r < 0.5
		ok_mask = ok_mask and (white if rib else black)
		seen.append("%s %s" % [part, "rib" if white else "plain"])
	m._check("pattern: the layout in data/pattern_designer.json matches the sweater's rib mask (%s)" % ", ".join(seen), ok_mask)
	# --- a chart on the colour map: one contrast column down the middle of the repeat, one row across
	var p := Patterns.blank(8, 8)
	p["colours"] = ["#f1e3c2", "#1f2f52", "#c0261d", "#d9a520", "#24492f"]
	for y in 8:
		p = Patterns.with_cell(p, 4, y, 1)
	for x in 8:
		p = Patterns.with_cell(p, x, 0, 2)
	p["ribs"] = 3
	var img := Patterns.image(p)
	var tor: Dictionary = c["regions"]["torso"]
	var W := int(tor["w"])
	var front := int(W / 2.0)
	var at := func(col: int, row: int) -> Color: return img.get_pixel(int(tor["x"]) + col * px + 1, int(tor["y"]) + row * px + 1)
	var cols: Array = p["colours"]
	var near := func(a: Color, hex: String) -> bool: return absf(a.r - Color(hex).r) < 0.06 and absf(a.g - Color(hex).g) < 0.06 and absf(a.b - Color(hex).b) < 0.06
	var hem: Dictionary = c["regions"]["hem"]
	var hem_px := img.get_pixel(int(hem["x"]) + 9, int(hem["y"]) + 9)
	m._check("pattern: on the colour map the chart's column is on the front's centre line, its row comes round every 8 rows, the ground is the main colour and the ribs their own (%dx%d)" % [img.get_width(), img.get_height()],
		near.call(at.call(front, 3), cols[1]) and near.call(at.call(front + 8, 5), cols[1]) and near.call(at.call(front + 2, 3), cols[0])
		and near.call(at.call(front + 2, 8), cols[2]) and near.call(at.call(front + 2, 16), cols[2]) and near.call(hem_px, cols[3]))
	# where it goes: a yoke band leaves the body below it plain, a border sits above the hem
	var yoke := p.duplicate(true)
	yoke["place"] = "yoke"
	var gy := Patterns.part_grid(yoke, "torso")
	var border := p.duplicate(true)
	border["place"] = "border"
	var gb := Patterns.part_grid(border, "torso")
	var H := int(tor["h"])
	m._check("pattern: a yoke band is at the top and leaves the body plain; a border sits just above the hem",
		gy[2 * W + front] == 2 and gy[40 * W + front] == 0 and gb[40 * W + front] == 0 and gb[(H - 9) * W + front] == 2 and gb[(H - 3) * W + front] == 1)
	# --- a knitter's notes
	var n0 := Patterns.notes(p)
	var clean := Patterns.blank(8, 4)
	for y in 4:
		for x in 8:
			if (x + y) % 2 == 0:
				clean = Patterns.with_cell(clean, x, y, 1)
	var busy := Patterns.blank(8, 4)
	for x in 8:
		busy = Patterns.with_cell(busy, x, 0, x % 3)
	busy = Patterns.with_cell(busy, 0, 2, 1)
	var nb := Patterns.notes(busy)
	m._check("pattern: the notes pass a two-colour check with short floats (\"%s\"), and flag three colours in a row and a long float (%d over, %d floats, longest %d)" % [Patterns.notes_text(clean), int(nb["over"]), int(nb["floats"]), int(nb["longest"])],
		int(Patterns.notes(clean)["over"]) == 0 and int(Patterns.notes(clean)["floats"]) == 0 and "real" in Patterns.notes_text(clean) and int(nb["over"]) == 1 and int(nb["floats"]) == 1 and int(nb["longest"]) == 7 and int(n0["colours"]) == 3)
	# --- the chair and the page
	var chair = null
	for f in m.furniture:
		if is_instance_valid(f) and f.item_id == "rocking_chair":
			chair = f
	Game.knit_xp = 0
	var before: bool = chair != null and m._actions_for(chair).any(func(a): return a["id"] == "design_pattern")
	Game.knit_xp = 1
	var after: bool = chair != null and m._actions_for(chair).any(func(a): return a["id"] == "design_pattern")
	m._check("pattern: the rocking chair offers \"Design a pattern…\" once she has knitted a sweater (before %s, after %s)" % [before, after], not before and after)
	Game.time_running = true
	if chair:
		m._perform(chair, "design_pattern")
	await m._wait(0.3)
	var page = m.designer
	m._check("pattern: it opens the pattern book with the clock stopped and a new chart on the page (%dx%d)" % [int(page.pat.get("w", 0)), int(page.pat.get("h", 0))],
		page.visible and not Game.time_running and page.id == "" and int(page.pat["w"]) == 8)
	page.set_slot(1)
	page.set_mirror(true)
	# a diamond, drawn on one half
	for cell in [[3, 0], [2, 1], [1, 2], [0, 3], [1, 4], [2, 5], [3, 6]]:
		page.draw_at(cell[0], cell[1], 1)
	page.set_mirror(false)
	# colours: the pattern's own swatches, a yarn from the shelf adds one
	var two: int = page._slots.size()
	var red: int = page.add_colour("#c0261d")
	page.draw_at(3, 3, red)
	page.draw_at(4, 3, red)
	var again: int = page.add_colour("#1F2F52") # a yarn it already has: that colour, not a new one
	var n_after: int = Patterns.colour_count(page.pat)
	for hex in ["#d9a520", "#24492f"]:
		page.add_colour(hex)
	var full: int = page.add_colour("#f7f4ec") # a sixth is refused
	m._check("pattern: a new chart has two colour swatches (%d) and no Main/A/B/C/D buttons; a yarn from the shelf adds a third and draws with it (colour %d), a yarn it already has picks that one (%d, still %d colours), and a sixth is refused (%d, %d swatches)" % [two, red, again, n_after, full, page._slots.size()],
		two == 2 and red == 2 and again == 1 and n_after == 3 and full == -1 and page._slots.size() == 5 and Patterns.colour_count(page.pat) == 5
		and page._slots.all(func(b): return (b as Button).text == ""))
	# "Change this colour": a right click's menu, then a yarn, and every stitch in it changes
	var cells0 := str(page.pat["cells"])
	page.set_slot(1)
	page.open_swatch_menu(2)
	await m._wait(0.2)
	var menu_up: bool = page._swatch_menu.visible and page._swatch_menu.get_item_text(0) == "Change this colour"
	page._swatch_menu.hide()
	page.begin_change(2)
	var waiting: bool = page.changing == 2
	page.pick_yarn("#7a3fa0")
	var changed: bool = Patterns.colour_hex(page.pat, 2) == "#7a3fa0" and str(page.pat["cells"]) == cells0 and Patterns.cell(page.pat, 3, 3) == 2 and page.changing == -1 and page.slot == 1
	# changed to a yarn the pattern already has: the two become one colour
	page.change_colour(2, "#1f2f52")
	var merged: bool = Patterns.colour_count(page.pat) == 4 and Patterns.cell(page.pat, 3, 3) == 1 and Patterns.cell(page.pat, 3, 0) == 1 and Patterns.colour_hex(page.pat, 2) == "#d9a520"
	page.undo()
	var unmerged: bool = Patterns.colour_count(page.pat) == 5 and Patterns.cell(page.pat, 3, 3) == 2 and Patterns.colour_hex(page.pat, 2) == "#7a3fa0"
	page.change_colour(2, "#c0261d")
	m._check("pattern: a right click on a swatch offers \"Change this colour\" (%s, waiting for a yarn %s); the yarn replaces it everywhere it was drawn with the chart untouched (%s); changed to a yarn the pattern has, the two become one colour (%s) and Undo parts them again (%s)" % [menu_up, waiting, changed, merged, unmerged],
		menu_up and waiting and changed and merged and unmerged)
	# undo and redo
	var base := str(page.pat["cells"])
	var steps0: int = page._undo.size()
	page.set_slot(3)
	page.begin_stroke() # one press and drag over three stitches
	page.draw_at(0, 7, 3)
	page.draw_at(1, 7, 3)
	page.draw_at(2, 7, 3)
	page.end_stroke()
	var one_step: bool = page._undo.size() == steps0 + 1
	var drawn := str(page.pat["cells"])
	await _undo_key(m, false)
	var key_undo: bool = str(page.pat["cells"]) == base
	await _undo_key(m, true)
	var key_redo: bool = str(page.pat["cells"]) == drawn
	page.resize_chart(12, 8)
	page.set_place("yoke")
	page.set_ribs(1)
	page.fill()
	var filled: bool = int(page.pat["w"]) == 12 and str(page.pat["place"]) == "yoke" and int(page.pat["ribs"]) == 1 and str(page.pat["cells"]) == "3".repeat(96)
	page._undo_btn.pressed.emit() # the fill
	var u1: bool = str(page.pat["cells"]) != "3".repeat(96) and int(page.pat["ribs"]) == 1
	page._undo_btn.pressed.emit() # the ribs
	var u2: bool = int(page.pat["ribs"]) == 0 and str(page.pat["place"]) == "yoke"
	page._undo_btn.pressed.emit() # where it goes
	var u3: bool = str(page.pat["place"]) == "allover" and int(page.pat["w"]) == 12
	page._undo_btn.pressed.emit() # the size
	var u4: bool = int(page.pat["w"]) == 8 and str(page.pat["cells"]) == drawn and page._w.get_selected_id() == 8
	page._redo_btn.pressed.emit()
	var r1: bool = int(page.pat["w"]) == 12 and not page._redo_btn.disabled
	page._undo_btn.pressed.emit()
	page.draw_at(7, 7, 1) # a new change ends what Redo had
	var redo_gone: bool = page._redo_btn.disabled and not page._undo_btn.disabled
	page.undo()
	page.undo() # the stroke
	m._check("pattern: a press-and-drag is one step (%s); Cmd or Ctrl+Z undoes it (%s) and with Shift redoes it (%s); the Undo button steps back through a fill, the ribs, the placement and the size (%s: %s %s %s %s), Redo forward again (%s), and a new change empties Redo (%s)" % [one_step, key_undo, key_redo, filled, u1, u2, u3, u4, r1, redo_gone],
		one_step and key_undo and key_redo and filled and u1 and u2 and u3 and u4 and r1 and redo_gone and str(page.pat["cells"]) == base)
	page._name.text = "Check diamond"
	page.pat["name"] = "Check diamond"
	var mirrored: bool = Patterns.cell(page.pat, 4, 0) == 1 and Patterns.cell(page.pat, 7, 3) == 1 and Patterns.cell(page.pat, 5, 5) == 1
	await m._wait(0.3)
	await m._shot("86_pattern_designer.png")
	var pid: String = page.save()
	var sweaters0 := Game.sweaters.size()
	var hidden0: bool = not page._unqueue.visible and not page._queued.visible
	page.knit_this()
	await m._wait(0.2)
	var row := ""
	if chair:
		for a in m._actions_for(chair):
			if a["id"] == "knit":
				row = str(a["label"])
	await m._shot("86_pattern_queued.png")
	m._check("pattern: drawing with Mirror on draws both halves (%s); kept as %s; \"%s\" makes no sweater (%d to %d), the page says \"%s\" and the chair's row names it (\"%s\"); \"%s\" shows only now (hidden before %s)" % [mirrored, pid, "Use for my next knit", sweaters0, Game.sweaters.size(), page._queued.text, row, page._unqueue.text, hidden0],
		mirrored and Patterns.is_custom(pid) and Patterns.chosen() == pid and "Check diamond" in row and Patterns.editable(pid) and Game.sweaters.size() == sweaters0
		and page._queued.visible and page._queued.text == "Will be applied to your next knit." and page._unqueue.visible and page._unqueue.text == "Don't use a pattern" and hidden0
		and page._knit.disabled and page._knit.text == "Queued for your next knit")
	page._unqueue.pressed.emit()
	var off: bool = Patterns.chosen() == "" and not page._unqueue.visible and not page._queued.visible and page._knit.text == "Use for my next knit" and not page._knit.disabled
	var row_off := ""
	if chair:
		for a in m._actions_for(chair):
			if a["id"] == "knit":
				row_off = str(a["label"])
	page.knit_this()
	m._check("pattern: \"Don't use a pattern\" takes it off (%s, the chair's row \"%s\"), and it can be queued again (%s)" % [off, row_off, Patterns.chosen()], off and not ("Check diamond" in row_off) and Patterns.chosen() == pid)
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.3)
	m._check("pattern: Esc shuts the book and the clock runs again", not page.visible and Game.time_running)
	# from the Menu, and what she draws is kept without pressing anything
	m.hud.patterns_pressed.emit()
	await m._wait(0.3)
	var by_menu: bool = page.visible and not Game.time_running
	page.new_pattern()
	page.draw_at(1, 1, page.add_colour("#d9a520"))
	var n_before := Patterns.ids().size()
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.3)
	var kept_ids := Patterns.ids()
	var auto: Dictionary = Patterns.pattern(str(kept_ids[-1])) if not kept_ids.is_empty() else {}
	m._check("pattern: Menu > Pattern book opens it too (%s); a page she drew on and left is kept (%d to %d patterns, stitch %d), the clock runs again and the chosen pattern is still %s" % [by_menu, n_before, kept_ids.size(), Patterns.cell(auto, 1, 1), Patterns.chosen()],
		by_menu and kept_ids.size() == n_before + 1 and Patterns.cell(auto, 1, 1) == 2 and Game.time_running and not page.visible and Patterns.chosen() == pid)
	m.hud.patterns_pressed.emit()
	await m._wait(0.2)
	page.new_pattern()
	var blanks := Patterns.ids().size()
	page.close()
	m._check("pattern: an untouched blank page isn't kept (%d patterns still)" % Patterns.ids().size(), Patterns.ids().size() == blanks)
	# --- knitted, hung, worn
	m._hang_sweaters({})
	Game.wear("")
	var looks0 := Game.wardrobe.size()
	var q := Game.knit_sweater(3)
	var made: String = str(Game.sweater_designs[-1]) if not Game.sweater_designs.is_empty() else ""
	var d := Sweaters.design(made)
	m._check("pattern: the next sweater is knitted in it (%s, \"%s\", %d stars for a %s knit), hangs in her wardrobe, stays out of the Lookbook's count (%d to %d) and sets the pattern (editable %s)" % [made, str(d.get("name", "")), int(d.get("stars", 0)), Game.stars(q), looks0, Game.wardrobe.size(), Patterns.editable(pid)],
		made == pid and str(d.get("name", "")) == "Check diamond" and int(d.get("stars", 0)) >= 1 and Game.stored().has(pid)
		and WardrobePanel.entries().any(func(e): return str(e["id"]) == pid) and Game.wardrobe.size() == looks0 and int(Patterns.pattern(pid).get("knit", 0)) > 0)
	# used up by that one knit: the chair's row is plain again and the knit after is one of the town's
	var used: bool = Patterns.chosen() == ""
	var row_after := ""
	if chair:
		for a in m._actions_for(chair):
			if a["id"] == "knit":
				row_after = str(a["label"])
	Game.knit_sweater(3)
	var second: String = str(Game.sweater_designs[-1])
	Patterns.choose(pid) # queued again (a knitted pattern can be used as often as she likes), for the save below
	m._check("pattern: it was for that one knit: nothing is queued after it (%s, the chair's row \"%s\"), the sweater after is one of the town's (%s), and a knitted pattern can be queued again (%s)" % [used, row_after, second, Patterns.chosen()],
		used and not ("Check diamond" in row_after) and not Patterns.is_custom(second) and Patterns.chosen() == pid)
	var worn := Game.wear(pid)
	await m._wait(0.3)
	var sw := m.player.body.skeleton.get_node_or_null(Sweaters.NODE) as MeshInstance3D
	var tex_ok := false
	if sw and sw.material_override is ShaderMaterial:
		tex_ok = (sw.material_override as ShaderMaterial).get_shader_parameter("design") == Patterns.texture(pid)
	m._check("pattern: she wears it, the fitted sweater in the pattern's own colour map (%s on her)" % Sweaters.worn(m.player.body), worn and Sweaters.worn(m.player.body) == pid and tex_ok)
	# a real save and load, with the pattern on her back
	var saved_txt := JSON.stringify(Game.to_dict())
	Game.flags.erase("patterns")
	Game.flags.erase("knit_design")
	Game.worn_design = ""
	Patterns.forget()
	Sweaters.forget_custom()
	await m._wait(0.3)
	var off_between: bool = Sweaters.worn(m.player.body) == ""
	Game.from_dict(JSON.parse_string(saved_txt) as Dictionary)
	await m._wait(0.4)
	var sw2 := m.player.body.skeleton.get_node_or_null(Sweaters.NODE) as MeshInstance3D
	var tex2: Variant = (sw2.material_override as ShaderMaterial).get_shader_parameter("design") if sw2 and sw2.material_override is ShaderMaterial else null
	m._check("pattern: after a save and a load she still wears it (%s, off in between %s), in a colour map painted again from the saved chart, and it's still queued for her next knit (%s) and still counted as knitted" % [Sweaters.worn(m.player.body), off_between, Patterns.chosen()],
		off_between and Game.worn_design == pid and Sweaters.worn(m.player.body) == pid and tex2 is ImageTexture and tex2 == Patterns.texture(pid) and Patterns.chosen() == pid and int(Patterns.pattern(pid).get("knit", 0)) > 0
		and str(Patterns.pattern(pid).get("name", "")) == "Check diamond")
	m.player.position = Vector3(8.0, 0, 12.0) # out in the yard, in the light
	await m._wait(0.6)
	var c1 := _front_cam(m, m.player, 3.4, 1.05)
	await m._wait(0.5)
	await m._shot("86_pattern_worn.png")
	c1.queue_free()
	m.cam.current = true
	# --- a villager who buys it wears it
	var steve = m._villager("steve")
	var sold := false
	if steve:
		var bought0: Dictionary = (Game.flag("npc_sweaters", {}) as Dictionary).duplicate()
		sold = m.sell_sweater_to(steve, Game.sweater_designs.find(pid), 60)
		await m._wait(0.4)
		m._check("pattern: sold to Steve, he wears it (%s) and it's off her back and out of her wardrobe" % Sweaters.worn(steve.body), sold and Sweaters.worn(steve.body) == pid and Game.worn_design == "" and not Game.stored().has(pid))
		var c2 := _front_cam(m, steve, 3.6, 1.05)
		await m._wait(0.6)
		await m._shot("86_pattern_villager.png")
		c2.queue_free()
		m.cam.current = true
		Game.set_flag("npc_sweaters", bought0)
	# --- a knitted pattern can be edited and thrown away, and the sweaters made in it keep their look
	var old_img: PackedByteArray = Patterns.image(Patterns.pattern(pid)).get_data()
	var old_name := str(Patterns.pattern(pid).get("name", ""))
	page.show_pattern(pid)
	var was_locked: bool = page.locked()
	page.draw_at(2, 2, 0 if Patterns.cell(page.pat, 2, 2) != 0 else 1)
	var pid2: String = page.save()
	var frozen := Patterns.pattern(pid)
	var edit_ok: bool = not was_locked and pid2 != "" and pid2 != pid and str(Patterns.pattern(pid2).get("name", "")) == old_name \
		and Patterns.ids().has(pid2) and not Patterns.ids().has(pid) and bool(frozen.get("hidden", false)) and Patterns.chosen() == pid2 \
		and Patterns.image(frozen).get_data() == old_img and Patterns.image(Patterns.pattern(pid2)).get_data() != old_img and int(Patterns.pattern(pid2).get("knit", 0)) == 0
	m._check("pattern: a knitted pattern can be edited (%s): the edit carries on as %s with the same name, the old chart is frozen and hidden, and the queue follows (%s)" % [was_locked, pid2, Patterns.chosen()], edit_ok)
	var villager_ok: bool = steve != null and Sweaters.worn(steve.body) == pid and Patterns.texture(pid) != null and not Sweaters.design(pid).is_empty()
	var after_edit_img: PackedByteArray = (Patterns.texture(pid).get_image().get_data()) if Patterns.texture(pid) else PackedByteArray()
	m._check("pattern: the sweater already made keeps its look after the edit (Steve in %s, its colour map unchanged %s)" % [Sweaters.worn(steve.body) if steve else "", after_edit_img == old_img], villager_ok and after_edit_img == old_img)
	Game.knit_sweater(3)
	var third: String = str(Game.sweater_designs[-1])
	m._check("pattern: the next knit uses the edited version (%s, wanted %s)" % [third, pid2], third == pid2)
	# thrown away after being knitted: gone from the book, its sweater still renders
	page.show_pattern(pid2)
	page.delete()
	var gone: bool = not Patterns.ids().has(pid2) and bool(Patterns.pattern(pid2).get("hidden", false)) and Patterns.chosen() == "" and Patterns.texture(pid2) != null and not Sweaters.design(pid2).is_empty() and Sweaters.material(pid2) != null
	m._check("pattern: a knitted pattern can be thrown away (out of the book, queue empty), and its sweater still renders (%s)" % [Patterns.texture(pid2) != null], gone)
	page.new_pattern()
	page.draw_at(0, 0, page.add_colour("#c0392b"))
	var temp: String = page.save()
	page.delete()
	m._check("pattern: a pattern never knitted is erased outright when thrown away", temp != "" and not Patterns.all().has(temp))
	page.close()
	# --- a save
	var queued_id: String = Patterns.keep(Patterns.pattern(Patterns.ids()[0]) if not Patterns.ids().is_empty() else Patterns.blank())
	Patterns.choose(queued_id)
	var saved: Dictionary = Game.to_dict()
	var flags_saved: Variant = saved.get("flags", {})
	var in_save: bool = flags_saved is Dictionary and (flags_saved as Dictionary).get("patterns", {}) is Dictionary and ((flags_saved as Dictionary)["patterns"] as Dictionary).has(pid) and ((flags_saved as Dictionary)["patterns"] as Dictionary).has(pid2) and str((flags_saved as Dictionary).get("knit_design", "")) == queued_id
	m._check("pattern: her book and the pattern queued for her next knit are in the save", in_save)
	# as it was
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.sweaters = keep["s"]
	Game.sweater_designs = keep["d"]
	Game.sweater_fibres = keep["f"]
	Game.wardrobe = keep["w"]
	Game.worn_design = keep["wd"]
	Game.worn_quality = keep["wq"]
	Game.knit_xp = keep["xp"]
	Game.coins = keep["coins"]
	Game.time_running = keep["clock"]
	Patterns.forget()
	Sweaters.forget_custom()
	m.cam_dist = keep["cd"]
	m.player.position = keep["pos"]
	m.cam_target = m.player.position


## Cmd+Z (Ctrl+Z off a Mac) as the keyboard sends it, with Shift for redo.
func _undo_key(m: Node, shift: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_Z
	ev.physical_keycode = KEY_Z
	ev.pressed = true
	ev.shift_pressed = shift
	if OS.get_name() == "macOS":
		ev.meta_pressed = true
	else:
		ev.ctrl_pressed = true
	ev.set_meta("ke_test", true)
	Input.parse_input_event(ev)
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	up.set_meta("ke_test", true)
	Input.parse_input_event(up)
	await m.get_tree().process_frame


## A camera in front of someone, for a picture of what they wear (free it and give main's back).
func _front_cam(m: Node, who: Node3D, dist: float, height: float) -> Camera3D:
	var cam2 := Camera3D.new()
	m.add_child(cam2)
	cam2.fov = 30.0
	var body: Node3D = who.body if who.get("body") != null else who
	var fwd: Vector3 = body.global_transform.basis.z.normalized()
	var mid: Vector3 = who.global_position + Vector3(0, height, 0)
	cam2.global_position = mid + fwd.rotated(Vector3.UP, 0.35) * dist + Vector3(0, 0.25, 0)
	cam2.look_at(mid, Vector3.UP)
	cam2.current = true
	return cam2
