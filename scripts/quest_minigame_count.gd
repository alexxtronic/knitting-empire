extends Control
## Counting sheep with Lars (quests.gd, data/quests.json "minigames" "count", 2026-12-08). A flock runs
## across the screen in a few bunches; then she says how many (Left/Right or the -/+ buttons, Enter or OK).
## `rounds` rounds; exact scores 2, one out scores 1. Esc quits (nothing counted). Drawn with _draw.
## Every line and number is a DRAFT.

var q # quests.gd
var cfg: Dictionary = {}
var game_id := ""
var host
var round_i := 0
var score := 0
var n := 0 # sheep this round
var guess := 0
var state := "run" # "run": they're crossing; "guess": she's saying how many; "shown": the answer, a moment
var t := 0.0
var total_t := 0.0
var result := ""
var last_said := ""
var _sheep: Array = [] # [start time, lane y 0..1, speed]
var _rng := RandomNumberGenerator.new()
var _sfx_good: AudioStreamPlayer
var _sfx_bad: AudioStreamPlayer
var _minus: Button
var _plus: Button
var _ok: Button


func begin() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.seed = hash("count:%d:%d" % [Game.day, Time.get_ticks_msec()])
	_sfx_good = _player("res://assets/audio/blip_good.wav")
	_sfx_bad = _player("res://assets/audio/blip_bad.wav")
	_minus = _button("−", func(): nudge(-1))
	_plus = _button("+", func(): nudge(1))
	_ok = _button("OK", func(): answer())
	_new_round()
	visible = true


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(64, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	add_child(b)
	return b


func _player(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	if ResourceLoader.exists(path):
		p.stream = load(path)
	add_child(p)
	return p


func _new_round() -> void:
	n = _rng.randi_range(int(cfg.get("min", 6)), int(cfg.get("max", 17)))
	guess = 0
	t = 0.0
	state = "run"
	_sheep.clear()
	var span := float(cfg.get("run_secs", 6.0)) - 2.2
	for i in n:
		var bunch := _rng.randi_range(0, 2)
		_sheep.append([bunch * span / 3.0 + _rng.randf_range(0.0, span / 3.0), _rng.randf_range(0.1, 0.9), _rng.randf_range(0.8, 1.25)])


func nudge(d: int) -> void:
	if state == "guess":
		guess = clampi(guess + d, 0, 40)


func answer() -> void:
	if state != "guess":
		return
	var off := absi(guess - n)
	if off == 0:
		score += 2
		_sfx_good.play()
		last_said = "Spot on: %d!" % n
	elif off == 1:
		score += 1
		_sfx_good.play()
		last_said = "Close: it was %d." % n
	else:
		_sfx_bad.play()
		last_said = "It was %d." % n
	state = "shown"
	t = 0.0


func key(kc: int) -> void:
	match kc:
		KEY_ESCAPE:
			q.mini_done("")
		KEY_LEFT, KEY_MINUS, KEY_DOWN:
			nudge(-1)
		KEY_RIGHT, KEY_EQUAL, KEY_PLUS, KEY_UP:
			nudge(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			answer()


func _finish() -> void:
	var rounds := int(cfg.get("rounds", 3))
	result = "great" if score >= rounds * 2 else ("good" if score >= rounds else "poor")
	q.mini_done(result)


func _process(delta: float) -> void:
	if result != "":
		return
	t += delta
	total_t += delta
	if total_t >= float(cfg.get("secs", 55.0)):
		_finish()
		return
	if state == "run" and t >= float(cfg.get("run_secs", 6.0)):
		state = "guess"
	elif state == "shown" and t >= 1.4:
		round_i += 1
		if round_i >= int(cfg.get("rounds", 3)):
			_finish()
			return
		_new_round()
	var on_guess := state == "guess"
	for b in [_minus, _plus, _ok]:
		b.visible = on_guess
	queue_redraw()


func _draw() -> void:
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
	var w := 720.0
	var box := Rect2((vs.x - w) * 0.5, vs.y * 0.5 - 220, w, 440)
	draw_rect(box, Color(0.2, 0.32, 0.18, 0.97))
	draw_rect(box, Color(0.85, 0.7, 0.4), false, 2.0)
	var f := get_theme_default_font()
	draw_string(f, box.position + Vector2(24, 40), str(cfg.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.95, 0.8))
	draw_string(f, box.position + Vector2(24, 66), str(cfg.get("help", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.9, 0.9, 0.8))
	var field := Rect2(box.position.x + 20, box.position.y + 86, w - 40, 240)
	draw_rect(field, Color(0.38, 0.6, 0.3))
	if state == "run":
		var span := float(cfg.get("run_secs", 6.0))
		for s in _sheep:
			var k := (t - float(s[0])) * 0.55 * float(s[2])
			if k < 0.0 or k > 1.1:
				continue
			var p := Vector2(field.position.x - 30 + k * (field.size.x + 60), field.position.y + 20 + float(s[1]) * (field.size.y - 40))
			if p.x > field.position.x + 18 and p.x < field.end.x - 18: # only inside the field
				_sheep_at(p)
		draw_string(f, field.position + Vector2(10, field.size.y - 10), "%.0fs" % maxf(0.0, span - t), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.7))
	elif state == "guess":
		draw_string(f, field.get_center() + Vector2(-140, -10), "How many?", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
		draw_string(f, field.get_center() + Vector2(-20, 50), str(guess), HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(1, 0.95, 0.6))
		var by := box.position.y + 350
		_minus.position = Vector2(box.position.x + w * 0.5 - 150, by)
		_plus.position = Vector2(box.position.x + w * 0.5 - 32, by)
		_ok.position = Vector2(box.position.x + w * 0.5 + 86, by)
	else:
		draw_string(f, field.get_center() + Vector2(-120, 10), last_said, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
	draw_string(f, box.position + Vector2(24, 425), "Round %d / %d   ·   score %d" % [mini(round_i + 1, int(cfg.get("rounds", 3))), int(cfg.get("rounds", 3)), score], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.92, 0.8))


func _sheep_at(p: Vector2) -> void:
	draw_circle(p, 13.0, Color(0.97, 0.96, 0.92))
	draw_circle(p + Vector2(-9, -4), 9.0, Color(0.97, 0.96, 0.92))
	draw_circle(p + Vector2(9, -5), 9.0, Color(0.97, 0.96, 0.92))
	draw_circle(p + Vector2(16, 2), 6.0, Color(0.15, 0.13, 0.12))
	draw_line(p + Vector2(-6, 10), p + Vector2(-6, 18), Color(0.15, 0.13, 0.12), 2.5)
	draw_line(p + Vector2(6, 10), p + Vector2(6, 18), Color(0.15, 0.13, 0.12), 2.5)
