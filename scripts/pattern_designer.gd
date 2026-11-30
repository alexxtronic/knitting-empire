extends Control
## The pattern book (Alex, 2026-11-30): she draws her own sweater pattern the way knitters do, on a
## colour chart. One square is one stitch, and the squares are a stitch's shape (wider than tall, the
## sweater's own gauge). The chart is one repeat; the page shows it with its neighbours either side,
## as it will go round the sweater, and the sweater's front laid flat beside it, drawn from the same
## stitches the knitted one gets (patterns.gd).
##
## Left click (or drag) draws in the chosen colour, right click rubs back to the main colour. Mirror
## draws both halves at once. A pattern has a main colour and four contrast colours, each any yarn
## on the shelf; the ribs take one of the five. "Knit in this pattern" makes it the pattern of every
## sweater she knits from then on in the rocking chair (main.gd, Game.knit_sweater). Once knitted, a pattern
## can't be changed: Copy makes a new one from it.
##
## Opened from the rocking chair or armchair ("Design a pattern…") and Menu > Pattern book. While
## it's open the clock stands still and main.gd gives it the keys (Esc closes; the name field types).
## Every line here is a DRAFT until Alex approves it.

const Patterns = preload("res://scripts/patterns.gd")
const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const SLOT_NAMES := ["Main", "A", "B", "C", "D"]

var hud: Node
var main: Node
var id := "" # the pattern on the page ("" a new one, not kept yet)
var pat := {} # a working copy
var slot := 1 # the colour she draws with
var mirror := false
var dirty := false

var _panel: PanelContainer
var _list: VBoxContainer
var _chart: Chart
var _preview: TextureRect
var _notes: Label
var _name: LineEdit
var _w: OptionButton
var _h: OptionButton
var _place: OptionButton
var _slots: Array = [] # the five colour buttons
var _ribs: Array = []
var _shelf: GridContainer
var _mirror: Button
var _save: Button
var _knit: Button
var _copy: Button
var _delete: Button
var _locked: Label
var _clock_was := true


func setup(h: Node, m: Node) -> void:
	hud = h
	main = m
	name = "PatternDesigner"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	_panel = PanelContainer.new()
	centre.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(hud._label("Pattern book", 24, GOLD))
	var sub: Label = hud._label("One square is one stitch. Draw one repeat; it goes round the sweater, centred on the front.", 14, Color(TEXT, 0.75))
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	vb.add_child(head)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	vb.add_child(cols)
	# her patterns
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.add_child(hud._label("Your patterns", 14, GOLD))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(176, 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	left.add_child(sc)
	left.add_child(_small(hud._button("New pattern", new_pattern)))
	left.add_child(_small(hud._button("Knit the town's designs", func(): choose(""))))
	cols.add_child(left)
	# the chart
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 8)
	_chart = Chart.new()
	_chart.page = self
	_chart.custom_minimum_size = Vector2(440, 300)
	mid.add_child(_chart)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	_mirror = _small(hud._button("Mirror", func(): set_mirror(not mirror)))
	_mirror.toggle_mode = true
	tools.add_child(_mirror)
	tools.add_child(_small(hud._button("Fill", fill)))
	tools.add_child(_small(hud._button("Clear", clear)))
	tools.add_child(hud._label("  Repeat", 13, Color(TEXT, 0.75)))
	_w = OptionButton.new()
	for v in Patterns.cfg().get("widths", [8]):
		_w.add_item("%d wide" % int(v), int(v))
	_w.item_selected.connect(func(_i): resize_chart(_w.get_selected_id(), int(pat["h"])))
	tools.add_child(_w)
	_h = OptionButton.new()
	for v in Patterns.cfg().get("heights", [8]):
		_h.add_item("%d rows" % int(v), int(v))
	_h.item_selected.connect(func(_i): resize_chart(int(pat["w"]), _h.get_selected_id()))
	tools.add_child(_h)
	mid.add_child(tools)
	var where := HBoxContainer.new()
	where.add_theme_constant_override("separation", 8)
	where.add_child(hud._label("Where", 13, Color(TEXT, 0.75)))
	_place = OptionButton.new()
	for pl in Patterns.cfg().get("placements", []):
		_place.add_item(str(pl["name"]))
		_place.set_item_metadata(_place.item_count - 1, str(pl["id"]))
	_place.item_selected.connect(func(i): set_place(str(_place.get_item_metadata(i))))
	where.add_child(_place)
	where.add_child(hud._label("  Ribs", 13, Color(TEXT, 0.75)))
	for i in Patterns.SLOTS:
		var rb := Button.new()
		rb.custom_minimum_size = Vector2(26, 22)
		rb.toggle_mode = true
		rb.tooltip_text = "Hem, collar and cuffs in colour %s" % SLOT_NAMES[i]
		rb.pressed.connect(set_ribs.bind(i))
		_ribs.append(rb)
		where.add_child(rb)
	mid.add_child(where)
	_notes = hud._label("", 13, Color(TEXT, 0.85))
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes.custom_minimum_size = Vector2(440, 38)
	mid.add_child(_notes)
	cols.add_child(mid)
	# colours and the sweater
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.add_child(hud._label("Colours", 14, GOLD))
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 6)
	for i in Patterns.SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 40)
		b.toggle_mode = true
		b.text = SLOT_NAMES[i]
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = "The main colour" if i == 0 else "Contrast colour %s: click to draw with it" % SLOT_NAMES[i]
		b.pressed.connect(set_slot.bind(i))
		_slots.append(b)
		slots.add_child(b)
	right.add_child(slots)
	right.add_child(hud._label("Yarn shelf: click a yarn to put it in the chosen colour", 12, Color(TEXT, 0.7)))
	_shelf = GridContainer.new()
	_shelf.columns = 8
	_shelf.add_theme_constant_override("h_separation", 4)
	_shelf.add_theme_constant_override("v_separation", 4)
	for y in Patterns.yarns():
		var yb := Button.new()
		yb.custom_minimum_size = Vector2(28, 24)
		yb.tooltip_text = str(y["name"])
		_paint(yb, Color(str(y["hex"])), false)
		yb.pressed.connect(set_yarn.bind(str(y["hex"])))
		_shelf.add_child(yb)
	right.add_child(_shelf)
	right.add_child(hud._label("On the sweater", 14, GOLD))
	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(272, 190)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right.add_child(_preview)
	cols.add_child(right)
	# the foot of the page
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(hud._label("Name", 13, Color(TEXT, 0.75)))
	_name = LineEdit.new()
	_name.custom_minimum_size = Vector2(200, 32)
	_name.max_length = 28
	_name.placeholder_text = "My pattern"
	_name.text_changed.connect(func(t): pat["name"] = t; _touch(false))
	foot.add_child(_name)
	_save = _small(hud._button("Keep it", func(): hud.click("ui_open"); save()))
	foot.add_child(_save)
	_knit = _small(hud._button("Knit in this pattern", knit_this))
	_knit.tooltip_text = "Every sweater you knit from now on is in this pattern, until you choose another or \"Knit the town's designs\"."
	foot.add_child(_knit)
	_copy = _small(hud._button("Copy", copy))
	foot.add_child(_copy)
	_delete = _small(hud._button("Throw away", delete))
	foot.add_child(_delete)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	foot.add_child(_small(hud._button("Close", close)))
	vb.add_child(foot)
	_locked = hud._label("", 13, Color(1.0, 0.82, 0.5))
	vb.add_child(_locked)
	visible = false


func _small(b: Button) -> Button:
	b.add_theme_font_size_override("font_size", 13)
	b.custom_minimum_size = Vector2(0, 32)
	return b


func _paint(b: Button, c: Color, on: bool) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(5)
		sb.set_border_width_all(3 if on else 1)
		sb.border_color = GOLD if on else Color(0, 0, 0, 0.5)
		b.add_theme_stylebox_override(st, sb)
	var dark := c.get_luminance() < 0.45
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, Color(1, 1, 1, 0.92) if dark else Color(0.1, 0.08, 0.06, 0.92))


# --- opening and closing ---------------------------------------------------------------------------

func open() -> void:
	if visible:
		return
	hud.click("ui_open")
	_clock_was = Game.time_running
	Game.time_running = false
	visible = true
	move_to_front()
	var start := Patterns.chosen()
	if start == "" and not Patterns.ids().is_empty():
		start = str(Patterns.ids()[-1])
	if start != "":
		show_pattern(start)
	else:
		new_pattern()


func close() -> void:
	if not visible:
		return
	_keep_changes()
	visible = false
	_name.release_focus()
	Game.time_running = _clock_was


## Esc closes; everything else is the page's own (the name field types).
func handle_key(kc: Key) -> void:
	if kc == KEY_ESCAPE:
		if _name.has_focus():
			_name.release_focus()
		else:
			close()


# --- the pattern on the page ---------------------------------------------------------------------

## What she has drawn is never lost: leaving the page (another pattern, a new one, Close, Esc) keeps
## it if it has changed. An untouched blank page isn't kept.
func _keep_changes() -> void:
	if dirty and not locked():
		save()


func new_pattern() -> void:
	_keep_changes()
	id = ""
	pat = Patterns.blank()
	dirty = false
	_refresh()


func show_pattern(pid: String) -> void:
	if pid != id:
		_keep_changes()
	var p := Patterns.pattern(pid)
	if p.is_empty():
		new_pattern()
		return
	id = pid
	pat = p.duplicate(true)
	dirty = false
	_refresh()


func locked() -> bool:
	return not Patterns.editable(id)


## Draws the stitch at (x, y) in colour c (and its mirror image, with Mirror on).
func draw_at(x: int, y: int, c: int) -> void:
	if locked() or x < 0 or y < 0 or x >= int(pat["w"]) or y >= int(pat["h"]):
		return
	if Patterns.cell(pat, x, y) == c and (not mirror or Patterns.cell(pat, int(pat["w"]) - 1 - x, y) == c):
		return
	pat = Patterns.with_cell(pat, x, y, c)
	if mirror:
		pat = Patterns.with_cell(pat, int(pat["w"]) - 1 - x, y, c)
	_touch()


func fill() -> void:
	if locked():
		return
	pat["cells"] = str(slot).repeat(int(pat["w"]) * int(pat["h"]))
	_touch()


func clear() -> void:
	if locked():
		return
	pat["cells"] = "0".repeat(int(pat["w"]) * int(pat["h"]))
	_touch()


func resize_chart(w: int, h: int) -> void:
	if locked():
		_refresh()
		return
	pat = Patterns.resized(pat, w, h)
	_touch()
	_refresh()


func set_place(pl: String) -> void:
	if locked():
		_refresh()
		return
	pat["place"] = pl
	_touch()


func set_ribs(i: int) -> void:
	if not locked():
		pat["ribs"] = i
		_touch()
	_refresh_colours()


func set_slot(i: int) -> void:
	slot = i
	_refresh_colours()


func set_mirror(on: bool) -> void:
	mirror = on
	_mirror.set_pressed_no_signal(on)


## Puts a yarn from the shelf in the chosen colour.
func set_yarn(hex: String) -> void:
	if locked():
		return
	var cols: Array = (pat["colours"] as Array).duplicate()
	cols[slot] = hex
	pat["colours"] = cols
	_touch()
	_refresh_colours()


func save() -> String:
	if locked():
		return id
	var kept := Patterns.keep(pat, id)
	if kept == "":
		hud.show_toast("Your pattern book is full (%d). Throw one away first." % Patterns.max_count())
		return ""
	id = kept
	pat = Patterns.pattern(id).duplicate(true)
	dirty = false
	_refresh()
	return id


## Makes a kept pattern the one her next sweater is knitted in ("" for the town's fifty designs again).
func choose(pid: String) -> void:
	Patterns.choose(pid)
	if pid == "":
		hud.show_toast("Your sweaters will be the town's designs again.")
	else:
		hud.show_toast("From now on your sweaters are knitted in \"%s\", until you choose another or the town's designs." % str(Patterns.pattern(pid).get("name", "")))
	_refresh()


## "Knit in this pattern": keeps the page first if it has changed.
func knit_this() -> void:
	var pid := id
	if dirty or pid == "":
		pid = save()
	if pid != "":
		choose(pid)


func copy() -> void:
	var p := pat.duplicate(true)
	p["knit"] = 0
	p["name"] = (str(p.get("name", "")) + " 2").strip_edges().left(28)
	id = ""
	pat = p
	dirty = true
	_refresh()


func delete() -> void:
	if id == "":
		dirty = false # thrown away, not kept
		new_pattern()
		return
	if not Patterns.remove(id):
		hud.show_toast("You've knitted this one: it stays in the book.")
		return
	var rest := Patterns.ids()
	if rest.is_empty():
		new_pattern()
	else:
		show_pattern(str(rest[-1]))


func _touch(redraw := true) -> void:
	dirty = true
	if redraw:
		_chart.queue_redraw()
		_preview.texture = ImageTexture.create_from_image(Patterns.flat_image(pat))
		_notes.text = Patterns.notes_text(pat)
	_save.disabled = locked()


func _refresh() -> void:
	_name.text = str(pat.get("name", ""))
	_name.editable = not locked()
	for i in _w.item_count:
		if _w.get_item_id(i) == int(pat["w"]):
			_w.select(i)
	for i in _h.item_count:
		if _h.get_item_id(i) == int(pat["h"]):
			_h.select(i)
	for i in _place.item_count:
		if str(_place.get_item_metadata(i)) == str(pat.get("place", "allover")):
			_place.select(i)
	_w.disabled = locked()
	_h.disabled = locked()
	_place.disabled = locked()
	_chart.queue_redraw()
	_preview.texture = ImageTexture.create_from_image(Patterns.flat_image(pat))
	_notes.text = Patterns.notes_text(pat)
	_refresh_colours()
	var knitting := id != "" and Patterns.chosen() == id
	_knit.text = "Knitting in this pattern" if knitting else "Knit in this pattern"
	_knit.disabled = knitting
	_save.disabled = locked()
	_delete.disabled = locked()
	_locked.text = "You've knitted this one, so it's set. Copy it to change it." if locked() else ""
	_locked.visible = locked()
	# her book
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for pid in Patterns.ids():
		var p := Patterns.pattern(str(pid))
		var b: Button = hud._button("%s%s" % ["▸ " if Patterns.chosen() == str(pid) else "", str(p.get("name", ""))], show_pattern.bind(str(pid)))
		b.add_theme_font_size_override("font_size", 13)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size = Vector2(170, 30)
		b.set_meta("pattern", str(pid))
		if str(pid) == id:
			b.add_theme_color_override("font_color", GOLD)
		_list.add_child(b)
	if id == "":
		var nb: Label = hud._label("(a new one, not kept yet)", 12, Color(TEXT, 0.6))
		_list.add_child(nb)


func _refresh_colours() -> void:
	var cols: Array = pat.get("colours", [])
	for i in _slots.size():
		_paint(_slots[i], Color(str(cols[i])), i == slot)
		(_slots[i] as Button).set_pressed_no_signal(i == slot)
		_paint(_ribs[i], Color(str(cols[i])), i == int(pat.get("ribs", 0)))
		(_ribs[i] as Button).set_pressed_no_signal(i == int(pat.get("ribs", 0)))


# --- the chart -------------------------------------------------------------------------------------

## The chart: the repeat in the middle with a faded copy either side, squares the shape of a stitch.
class Chart extends Control:
	var page: Control
	var _down := -1 # the colour being dragged, or -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	## The size of one square and where the repeat's top-left corner is.
	func geom() -> Array:
		var w := int(page.pat.get("w", 8))
		var h := int(page.pat.get("h", 8))
		var g: Array = page.Patterns.cfg().get("gauge", [0.009, 0.0075])
		var ratio := float(g[1]) / float(g[0]) # a stitch is wider than it is tall
		var cw := minf(size.x / (w * 2.0), size.y / (h * ratio))
		cw = floorf(clampf(cw, 4.0, 34.0))
		var ch := floorf(cw * ratio)
		return [cw, ch, Vector2(floorf((size.x - w * cw) * 0.5), floorf((size.y - h * ch) * 0.5))]

	func cell_at(pos: Vector2) -> Vector2i:
		var g := geom()
		var p: Vector2 = pos - (g[2] as Vector2)
		return Vector2i(int(floorf(p.x / float(g[0]))), int(floorf(p.y / float(g[1]))))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			var mb := e as InputEventMouseButton
			if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
				_down = page.slot if mb.button_index == MOUSE_BUTTON_LEFT else 0
				var c := cell_at(mb.position)
				page.draw_at(c.x, c.y, _down)
				accept_event()
			elif not mb.pressed:
				_down = -1
		elif e is InputEventMouseMotion and _down >= 0:
			var c := cell_at((e as InputEventMouseMotion).position)
			page.draw_at(c.x, c.y, _down)

	func _draw() -> void:
		var w := int(page.pat.get("w", 8))
		var h := int(page.pat.get("h", 8))
		var g := geom()
		var cw: float = g[0]
		var ch: float = g[1]
		var at: Vector2 = g[2]
		var cols: Array = page.pat.get("colours", [])
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.08, 0.07, 0.9))
		for rep in [-1, 1, 0]:
			var ox: float = at.x + rep * w * cw
			for y in h:
				for x in w:
					var r := Rect2(ox + x * cw, at.y + y * ch, cw, ch)
					if r.end.x < 0.0 or r.position.x > size.x:
						continue
					var c := Color(str(cols[page.Patterns.cell(page.pat, x, y)]))
					if rep != 0:
						c = c.lerp(Color(0.1, 0.08, 0.07), 0.55)
					draw_rect(r, c)
		# the grid, a heavier line every four stitches, as on knitter's graph paper
		for x in w + 1:
			var px := at.x + x * cw
			draw_line(Vector2(px, at.y), Vector2(px, at.y + h * ch), Color(0, 0, 0, 0.55 if x % 4 == 0 else 0.22), 1.0)
		for y in h + 1:
			var py := at.y + y * ch
			draw_line(Vector2(at.x, py), Vector2(at.x + w * cw, py), Color(0, 0, 0, 0.55 if y % 4 == 0 else 0.22), 1.0)
		draw_rect(Rect2(at, Vector2(w * cw, h * ch)), page.GOLD, false, 2.0)
