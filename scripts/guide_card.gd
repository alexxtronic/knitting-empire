extends PanelContainer
## The tutorial's guide card (Alex, 2026-12-09: "flesh out the early game tutorials so they're more
## step-by-step using popups and having NPCs guide you through the steps one by one"; the design is
## docs/review_2026-12-09/onboarding.md section 8). A small card down the left edge, under the
## Objectives box: the guide's portrait and name, "Step 2 of 5" with pips, one short line, the keys as
## keycaps, and two small buttons, "?" (the why, and the ring pulses again) and "Skip". It goes only when
## the step is done: no timer, and a click in the world passes straight through it. tutorial.gd drives it.

signal help_pressed
signal skip_lesson
signal tutorials_off
signal replay_step(delta: int) # -1 back, +1 next, 0 close (a lesson read again from the Objectives panel)

const W := 300.0

var hud: Node
var _face: TextureRect
var _face_frame: PanelContainer
var _name: Label
var _step: Label
var _pips: HBoxContainer
var _text: Label
var _keys: HBoxContainer
var _why: Label
var _row: HBoxContainer
var _ask: HBoxContainer
var _tick: Label
var _help: Button
var _replay: HBoxContainer
var _next: Button
var _prev: Button
var shown_key := "" # "lesson:step" on the card now, or "done:<lesson>"
var why_open := false


func setup(h: Node) -> void:
	hud = h
	name = "GuideCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", hud._sb(Color(0.17, 0.13, 0.11, 0.94), 12, hud.GOLD, 12.0))
	custom_minimum_size.x = W
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 7)
	add_child(vb)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)
	_face_frame = PanelContainer.new()
	_face_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_frame.add_theme_stylebox_override("panel", hud._sb_flat(Color(0.33, 0.25, 0.19, 1.0), 8, hud.GOLD, 2.0))
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(56, 56)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_frame.add_child(_face)
	top.add_child(_face_frame)
	var head := VBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_constant_override("separation", 2)
	top.add_child(head)
	_name = hud._label("", 17, hud.GOLD)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_name)
	_step = hud._label("", 13, Color(hud.TEXT, 0.75))
	_step.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_step)
	_pips = HBoxContainer.new()
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.add_theme_constant_override("separation", 4)
	head.add_child(_pips)
	_tick = hud._label("✓", 26, Color(0.62, 0.86, 0.5))
	_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick.visible = false
	top.add_child(_tick)
	_text = hud._label("", 16)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = W - 24.0
	vb.add_child(_text)
	_keys = HBoxContainer.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.add_theme_constant_override("separation", 6)
	vb.add_child(_keys)
	_why = hud._label("", 14, Color(hud.TEXT, 0.8))
	_why.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_why.custom_minimum_size.x = W - 24.0
	_why.visible = false
	vb.add_child(_why)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.alignment = BoxContainer.ALIGNMENT_END
	_row.add_theme_constant_override("separation", 6)
	vb.add_child(_row)
	_help = _small("?", func(): help_pressed.emit())
	_help.tooltip_text = "Why, and show me again"
	_row.add_child(_help)
	var skip := _small("Skip", func(): _row.visible = false; _ask.visible = true)
	skip.tooltip_text = "Skip this lesson, or turn the tutorials off"
	_row.add_child(skip)
	_ask = HBoxContainer.new()
	_ask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ask.alignment = BoxContainer.ALIGNMENT_END
	_ask.add_theme_constant_override("separation", 6)
	_ask.visible = false
	vb.add_child(_ask)
	_ask.add_child(_small("Skip this lesson", func(): _back(); skip_lesson.emit()))
	_ask.add_child(_small("Tutorials off", func(): _back(); tutorials_off.emit()))
	_ask.add_child(_small("Back", _back))
	_replay = HBoxContainer.new()
	_replay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_replay.alignment = BoxContainer.ALIGNMENT_END
	_replay.add_theme_constant_override("separation", 6)
	_replay.visible = false
	vb.add_child(_replay)
	_prev = _small("Back", func(): replay_step.emit(-1))
	_replay.add_child(_prev)
	_next = _small("Next", func(): replay_step.emit(1))
	_replay.add_child(_next)
	_replay.add_child(_small("Close", func(): replay_step.emit(0)))
	visible = false


func _small(t: String, cb: Callable) -> Button:
	var b: Button = hud._button(t, cb)
	b.add_theme_font_size_override("font_size", 13)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b


func _back() -> void:
	_ask.visible = false
	_row.visible = true


## A step: who says it, where it is in the lesson, the line, its keys (already named), the why.
func show_step(key: String, who: String, face: Texture2D, i: int, n: int, title: String, text: String, keys: Array, why: String, why_shown := false, replay := false) -> void:
	shown_key = key
	_tick.visible = false
	_face.texture = face
	_face_frame.visible = face != null
	_name.text = who
	_step.text = "%s · Step %d of %d" % [title, i + 1, n] if title != "" else "Step %d of %d" % [i + 1, n]
	_set_pips(i, n)
	_text.text = text
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	for k in keys:
		_keys.add_child(hud._keycap(str(k)))
	_keys.visible = not keys.is_empty()
	_why.text = why
	_help.visible = why != ""
	why_open = why_shown and why != ""
	_why.visible = why_open
	_back()
	_row.visible = not replay
	_replay.visible = replay
	if replay:
		_prev.disabled = i <= 0
		_next.text = "Next" if i < n - 1 else "Done"
	visible = true
	reset_size()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


## The lesson's closing words, with a tick; tutorial.gd takes it down after a while.
func show_done(key: String, who: String, face: Texture2D, title: String, text: String) -> void:
	shown_key = key
	_tick.visible = true
	_face.texture = face
	_face_frame.visible = face != null
	_name.text = who
	_step.text = "%s · done" % title
	_set_pips(-1, 0)
	_text.text = text
	for c in _keys.get_children():
		_keys.remove_child(c)
		c.queue_free()
	_keys.visible = false
	_why.visible = false
	_row.visible = false
	_ask.visible = false
	_replay.visible = false
	visible = true
	reset_size()


func toggle_why() -> void:
	why_open = not why_open and _why.text != ""
	_why.visible = why_open
	reset_size()


func hide_card() -> void:
	visible = false
	shown_key = ""


func _set_pips(i: int, n: int) -> void:
	for c in _pips.get_children():
		_pips.remove_child(c)
		c.queue_free()
	for k in n:
		var p := ColorRect.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.custom_minimum_size = Vector2(14, 5)
		p.color = hud.GOLD if k < i else (Color(hud.GOLD, 0.95) if k == i else Color(hud.TEXT, 0.2))
		if k == i:
			p.custom_minimum_size = Vector2(22, 5)
		_pips.add_child(p)
	_pips.visible = n > 1


## The words on the card now (for the checks).
func text() -> String:
	return _text.text if visible else ""


## Everything the card says now, its why included (for the checks).
func words() -> String:
	return (_text.text + "\n" + _why.text) if visible else ""
