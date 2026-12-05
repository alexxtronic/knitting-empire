extends Control
## The pattern book (Alex, 2026-11-30): she draws her own sweater pattern the way knitters do, on a
## colour chart. One square is one stitch, and the squares are a stitch's shape (wider than tall, the
## sweater's own gauge). The chart is one repeat; the page shows it with its neighbours either side,
## as it will go round the sweater, and the sweater's front laid flat beside it, drawn from the same
## stitches the knitted one gets (patterns.gd).
##
## Left click (or drag) draws in the chosen colour, right click rubs back to the main colour. Mirror
## draws both halves at once.
##
## Colours (Alex, 2026-12-01: "get rid of those ABDC Main things and just have the colors"): the
## page shows the pattern's own colours as swatches, the one she draws with outlined, the first the
## ground. A yarn on the shelf adds a colour (five at most: a knitter's limit, and the chart's
## format). A right click on a swatch offers "Change this colour": the next yarn she picks replaces
## it everywhere it is drawn (Patterns.recoloured; picking a yarn the pattern already has makes the
## two one colour). The ribs take one of the pattern's colours.
##
## Undo and Redo (the buttons; Cmd or Ctrl+Z, with Shift to redo, Ctrl+Y too) step through every
## change to the chart: a stroke (one press and drag is one step), Fill, Clear, a colour added or
## changed, the size, where it goes and the ribs. The history is the page's, forgotten when she
## turns to another pattern.
##
## Finishing a pattern never makes a sweater (Alex, 2026-12-01). "Use for my next knit" queues it:
## the page says "Will be applied to your next knit", the chair's knit row names it, the next
## sweater she knits is in it (main.gd, Game.knit_sweater) and then it is used up: the one after is
## the town's designs again unless she queues a pattern again. "Don't use a pattern" (shown only
## while one is queued) takes it off. Once knitted, a pattern can't be changed: Copy makes a new one.
##
## Opened from the rocking chair ("Design a pattern…") and Menu > Pattern book. While
## it's open the clock stands still and main.gd gives it the keys (handle_event: Esc closes, the
## undo keys; the name field types).
## Every line here is a DRAFT until Alex approves it.

const Patterns = preload("res://scripts/patterns.gd")
const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const HISTORY := 100 # how many steps Undo remembers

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
var _slots: Array = [] # the pattern's colour swatches, rebuilt as colours come and go
var _slot_row: HBoxContainer
var _ribs: Array = []
var _rib_row: HBoxContainer
var _shelf: GridContainer
var _shelf_hint: Label
var _swatch_menu: PopupMenu
var _menu_for := -1 # the swatch the right-click menu is open on
var changing := -1 # "Change this colour" is waiting for a yarn: the colour it will replace
var _undo: Array = [] # the chart before each change, oldest first
var _redo: Array = []
var _undo_btn: Button
var _redo_btn: Button
var _stroke := false # a press-and-drag on the chart is under way: one step for the whole of it
var _stroke_kept := false
var _unqueue: Button
var _queued: Label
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
	_unqueue = _small(hud._button("Don't use a pattern", func(): choose("")))
	_unqueue.tooltip_text = "Take the queued pattern off: your next knit is one of the town's designs."
	left.add_child(_unqueue)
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
	_undo_btn = _small(hud._button("Undo", undo))
	_undo_btn.tooltip_text = "Undo  (Cmd or Ctrl+Z)"
	tools.add_child(_undo_btn)
	_redo_btn = _small(hud._button("Redo", redo))
	_redo_btn.tooltip_text = "Redo  (Shift+Cmd or Ctrl+Z)"
	tools.add_child(_redo_btn)
	_mirror = _small(hud._button("Mirror", func(): set_mirror(not mirror)))
	_mirror.toggle_mode = true
	tools.add_child(_mirror)
	tools.add_child(_small(hud._button("Fill", fill)))
	tools.add_child(_small(hud._button("Clear", clear)))
	mid.add_child(tools)
	var where := HBoxContainer.new()
	where.add_theme_constant_override("separation", 8)
	where.add_child(hud._label("Repeat", 13, Color(TEXT, 0.75)))
	_w = OptionButton.new()
	for v in Patterns.cfg().get("widths", [8]):
		_w.add_item("%d wide" % int(v), int(v))
	_w.item_selected.connect(func(_i): resize_chart(_w.get_selected_id(), int(pat["h"])))
	where.add_child(_w)
	_h = OptionButton.new()
	for v in Patterns.cfg().get("heights", [8]):
		_h.add_item("%d rows" % int(v), int(v))
	_h.item_selected.connect(func(_i): resize_chart(int(pat["w"]), _h.get_selected_id()))
	where.add_child(_h)
	where.add_child(hud._label("  Where", 13, Color(TEXT, 0.75)))
	_place = OptionButton.new()
	for pl in Patterns.cfg().get("placements", []):
		_place.add_item(str(pl["name"]))
		_place.set_item_metadata(_place.item_count - 1, str(pl["id"]))
	_place.item_selected.connect(func(i): set_place(str(_place.get_item_metadata(i))))
	where.add_child(_place)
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
	_slot_row = HBoxContainer.new()
	_slot_row.add_theme_constant_override("separation", 6)
	_slot_row.custom_minimum_size = Vector2(0, 40)
	right.add_child(_slot_row)
	_rib_row = HBoxContainer.new()
	_rib_row.add_theme_constant_override("separation", 6)
	right.add_child(_rib_row)
	_swatch_menu = PopupMenu.new()
	_swatch_menu.add_item("Change this colour", 0)
	_swatch_menu.id_pressed.connect(func(_id): begin_change(_menu_for))
	add_child(_swatch_menu)
	_shelf_hint = hud._label("", 12, Color(TEXT, 0.7))
	right.add_child(_shelf_hint)
	_shelf = GridContainer.new()
	_shelf.columns = 8
	_shelf.add_theme_constant_override("h_separation", 4)
	_shelf.add_theme_constant_override("v_separation", 4)
	for y in Patterns.yarns():
		var yb := Button.new()
		yb.custom_minimum_size = Vector2(28, 24)
		yb.tooltip_text = str(y["name"])
		_paint(yb, Color(str(y["hex"])), false)
		yb.pressed.connect(pick_yarn.bind(str(y["hex"])))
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
	_knit = _small(hud._button("Use for my next knit", knit_this))
	_knit.tooltip_text = "The next sweater you knit in the knitting chair is in this pattern. It's for that one knit: use it again whenever you like."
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
	_queued = hud._label("", 14, GOLD)
	vb.add_child(_queued)
	_locked = hud._label("", 13, Color(1.0, 0.82, 0.5))
	vb.add_child(_locked)
	visible = false


func _small(b: Button) -> Button:
	b.add_theme_font_size_override("font_size", 13)
	b.custom_minimum_size = Vector2(0, 32)
	return b


func _paint(b: Button, c: Color, on: bool, waiting := false) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(5)
		sb.set_border_width_all(4 if waiting else (3 if on else 1))
		sb.border_color = Color.WHITE if waiting else (GOLD if on else Color(0, 0, 0, 0.5))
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
	changing = -1
	_swatch_menu.hide()
	_name.release_focus()
	Game.time_running = _clock_was


## Esc closes; everything else is the page's own (the name field types).
func handle_key(kc: Key) -> void:
	if kc == KEY_ESCAPE:
		if changing >= 0:
			changing = -1 # she changed her mind about changing the colour
			_refresh_colours()
		elif _name.has_focus():
			_name.release_focus()
		else:
			close()


## A key from main._input while the page is open. True if the page used it: Esc, and Cmd or Ctrl+Z
## to undo (with Shift, or Ctrl+Y, to redo). While she types the name those keys are the field's.
func handle_event(k: InputEventKey) -> bool:
	var kc := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
	if kc == KEY_ESCAPE:
		handle_key(KEY_ESCAPE)
		return true
	if _name.has_focus() or not (k.is_command_or_control_pressed() or k.meta_pressed or k.ctrl_pressed):
		return false
	if kc == KEY_Z:
		if k.shift_pressed:
			redo()
		else:
			undo()
		return true
	if kc == KEY_Y:
		redo()
		return true
	return false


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
	_forget_history()
	_refresh()


func show_pattern(pid: String) -> void:
	if pid != id:
		_keep_changes()
	var p := Patterns.pattern(pid)
	if p.is_empty():
		new_pattern()
		return
	if pid != id:
		_forget_history()
	id = pid
	pat = p.duplicate(true)
	dirty = false
	_refresh()


## Nothing in her book is locked any more (Alex, 2026-12-05): a knitted pattern can be edited, and
## the sweaters made in it keep their look (see patterns.gd). Only the page's own record of a hidden
## one would be, and show_pattern never opens those.
func locked() -> bool:
	return id != "" and not Patterns.editable(id)


## Draws the stitch at (x, y) in colour c (and its mirror image, with Mirror on).
func draw_at(x: int, y: int, c: int) -> void:
	if locked() or x < 0 or y < 0 or x >= int(pat["w"]) or y >= int(pat["h"]):
		return
	if Patterns.cell(pat, x, y) == c and (not mirror or Patterns.cell(pat, int(pat["w"]) - 1 - x, y) == c):
		return
	if not _stroke or not _stroke_kept: # one step for a whole press-and-drag
		_remember()
		_stroke_kept = true
	pat = Patterns.with_cell(pat, x, y, c)
	if mirror:
		pat = Patterns.with_cell(pat, int(pat["w"]) - 1 - x, y, c)
	_touch()


## The chart calls these as the mouse goes down and comes up: everything drawn between is one step.
func begin_stroke() -> void:
	_stroke = true
	_stroke_kept = false


func end_stroke() -> void:
	_stroke = false


func fill() -> void:
	if locked():
		return
	_remember()
	pat["cells"] = str(slot).repeat(int(pat["w"]) * int(pat["h"]))
	_touch()


func clear() -> void:
	if locked():
		return
	_remember()
	pat["cells"] = "0".repeat(int(pat["w"]) * int(pat["h"]))
	_touch()


func resize_chart(w: int, h: int) -> void:
	if locked():
		_refresh()
		return
	if w == int(pat["w"]) and h == int(pat["h"]):
		return
	_remember()
	pat = Patterns.resized(pat, w, h)
	_touch()
	_refresh()


func set_place(pl: String) -> void:
	if locked():
		_refresh()
		return
	if pl == str(pat.get("place", "allover")):
		return
	_remember()
	pat["place"] = pl
	_touch()


func set_ribs(i: int) -> void:
	if not locked() and i >= 0 and i < Patterns.colour_count(pat) and i != int(pat.get("ribs", 0)):
		_remember()
		pat["ribs"] = i
		_touch()
	_refresh_colours()


## Chooses the colour she draws with (one of the pattern's own, by its number).
func set_slot(i: int) -> void:
	slot = clampi(i, 0, Patterns.colour_count(pat) - 1)
	changing = -1
	_refresh_colours()


func set_mirror(on: bool) -> void:
	mirror = on
	_mirror.set_pressed_no_signal(on)


## A yarn on the shelf was clicked: it replaces the colour "Change this colour" is waiting on, or
## it is the colour to draw with (added to the pattern if it isn't one of its colours yet).
func pick_yarn(hex: String) -> void:
	if locked():
		return
	if changing >= 0:
		change_colour(changing, hex)
	else:
		add_colour(hex)


## Draw with this yarn: the pattern's own colour if it has it, else a new colour, five at most.
## Returns the colour's number, or -1 when the pattern is full.
func add_colour(hex: String) -> int:
	if locked():
		return -1
	var have := Patterns.colour_index(pat, hex)
	if have >= 0:
		set_slot(have)
		return have
	if Patterns.colour_count(pat) >= Patterns.SLOTS:
		hud.show_toast("Five colours is a pattern's limit. Right click one of them to change it.")
		return -1
	_remember()
	var cols: Array = (pat["colours"] as Array).duplicate()
	cols.append(hex)
	pat["colours"] = cols
	slot = cols.size() - 1
	_touch()
	_refresh_colours()
	return slot


## "Change this colour" on swatch i: the next yarn she picks from the shelf replaces it.
func begin_change(i: int) -> void:
	if locked() or i < 0 or i >= Patterns.colour_count(pat):
		return
	changing = i
	_refresh_colours()


## Colour i becomes another yarn, everywhere it is drawn (and on the ribs, if they're in it).
func change_colour(i: int, hex: String) -> void:
	changing = -1
	if locked() or i < 0 or i >= Patterns.colour_count(pat) or Patterns.colour_hex(pat, i).to_lower() == hex.to_lower():
		_refresh_colours()
		return
	_remember()
	var drawing := Patterns.colour_hex(pat, slot) # the yarn she draws with keeps its place under her hand
	var res := Patterns.recoloured(pat, i, hex)
	pat = res[0]
	slot = int(res[1]) if slot == i else clampi(Patterns.colour_index(pat, drawing), 0, Patterns.colour_count(pat) - 1)
	_touch()
	_refresh_colours()


# --- undo and redo ---------------------------------------------------------------------------------

## Keeps the chart as it is now, before a change, for Undo; a new change ends what Redo had.
func _remember() -> void:
	_undo.append(pat.duplicate(true))
	while _undo.size() > HISTORY:
		_undo.pop_front()
	_redo.clear()


func _forget_history() -> void:
	_undo.clear()
	_redo.clear()
	changing = -1


func can_undo() -> bool:
	return not _undo.is_empty() and not locked()


func can_redo() -> bool:
	return not _redo.is_empty() and not locked()


func undo() -> void:
	if can_undo():
		_step(_undo, _redo)


func redo() -> void:
	if can_redo():
		_step(_redo, _undo)


## One step back or forward. The name isn't part of the history: what she has typed stays.
func _step(from: Array, to: Array) -> void:
	to.append(pat.duplicate(true))
	var title := str(pat.get("name", ""))
	pat = from.pop_back()
	pat["name"] = title
	slot = clampi(slot, 0, Patterns.colour_count(pat) - 1)
	changing = -1
	dirty = true
	_refresh()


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


## Queues a kept pattern for the next sweater she knits ("" takes it off: the town's fifty designs).
## Nothing is knitted here.
func choose(pid: String) -> void:
	Patterns.choose(pid)
	if pid == "":
		hud.show_toast("No pattern queued. Your next knit is one of the town's designs.")
	else:
		hud.show_toast("\"%s\" will be applied to your next knit." % str(Patterns.pattern(pid).get("name", "")))
	_refresh()


## What the page says about the queue ("" when nothing is queued).
func queue_text() -> String:
	var q := Patterns.chosen()
	if q == "":
		return ""
	return "Will be applied to your next knit." if q == id else "\"%s\" will be applied to your next knit." % str(Patterns.pattern(q).get("name", ""))


## "Use for my next knit": keeps the page first if it has changed.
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
	_forget_history()
	_refresh()


func delete() -> void:
	if id == "":
		dirty = false # thrown away, not kept
		new_pattern()
		return
	if not Patterns.remove(id):
		hud.show_toast("That pattern can't be thrown away.")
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
	_refresh_history()


func _refresh_history() -> void:
	_undo_btn.disabled = not can_undo()
	_redo_btn.disabled = not can_redo()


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
	_knit.text = "Queued for your next knit" if knitting else "Use for my next knit"
	_knit.disabled = knitting
	_unqueue.visible = Patterns.chosen() != ""
	_queued.text = queue_text()
	_queued.visible = _queued.text != ""
	_refresh_history()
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


## The pattern's colours as swatches (the one she draws with outlined in gold, one waiting to be
## changed in white), and the ribs' own row of them.
func _refresh_colours() -> void:
	var n := Patterns.colour_count(pat)
	slot = clampi(slot, 0, n - 1)
	for row in [_slot_row, _rib_row]:
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
	_slots = []
	_ribs = []
	_rib_row.add_child(hud._label("Ribs", 13, Color(TEXT, 0.75)))
	for i in n:
		var col := Color(Patterns.colour_hex(pat, i))
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 40)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "%s: click to draw with it, right click to change it" % ("The ground colour" if i == 0 else _yarn_name(Patterns.colour_hex(pat, i)))
		_paint(b, col, i == slot, i == changing)
		b.pressed.connect(set_slot.bind(i))
		b.gui_input.connect(_swatch_input.bind(i))
		b.set_meta("colour", i)
		_slots.append(b)
		_slot_row.add_child(b)
		var rb := Button.new()
		rb.custom_minimum_size = Vector2(26, 22)
		rb.focus_mode = Control.FOCUS_NONE
		rb.tooltip_text = "Hem, collar and cuffs in this colour"
		_paint(rb, col, i == int(pat.get("ribs", 0)))
		rb.pressed.connect(set_ribs.bind(i))
		_ribs.append(rb)
		_rib_row.add_child(rb)
	if changing >= 0:
		_shelf_hint.text = "Pick the yarn to change it to  (Esc: leave it)"
	elif n >= Patterns.SLOTS:
		_shelf_hint.text = "Yarn shelf: five colours is the limit, right click one to change it"
	else:
		_shelf_hint.text = "Yarn shelf: click a yarn to add it and draw with it"
	_shelf_hint.add_theme_color_override("font_color", GOLD if changing >= 0 else Color(TEXT, 0.7))


func _yarn_name(hex: String) -> String:
	for y in Patterns.yarns():
		if str(y["hex"]).to_lower() == hex.to_lower():
			return str(y["name"])
	return "This colour"


## A right click on a swatch: "Change this colour".
func _swatch_input(e: InputEvent, i: int) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_RIGHT or locked():
		return
	open_swatch_menu(i)


func open_swatch_menu(i: int) -> void:
	_menu_for = i
	var at := (_slots[i] as Button).get_screen_position() + Vector2(0, (_slots[i] as Button).size.y)
	_swatch_menu.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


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
				page.begin_stroke()
				var c := cell_at(mb.position)
				page.draw_at(c.x, c.y, _down)
				accept_event()
			elif not mb.pressed:
				_down = -1
				page.end_stroke()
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
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.08, 0.07, 0.9))
		for rep in [-1, 1, 0]:
			var ox: float = at.x + rep * w * cw
			for y in h:
				for x in w:
					var r := Rect2(ox + x * cw, at.y + y * ch, cw, ch)
					if r.end.x < 0.0 or r.position.x > size.x:
						continue
					var c := Color(page.Patterns.colour_hex(page.pat, page.Patterns.cell(page.pat, x, y)))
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
