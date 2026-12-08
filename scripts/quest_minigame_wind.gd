extends Control
## Winding a ball of wool for Rosa (quests.gd, data/quests.json "minigames" "wind", 2026-12-08). A needle
## swings across a bar; Space, Enter or a click when it is in the gold winds a neat turn, anywhere else a
## lumpy one. `turns` turns or `secs` seconds, whichever comes first. Esc quits (nothing counted). Drawn with
## _draw: no art. Every line and number is a DRAFT.

var q # quests.gd
var cfg: Dictionary = {}
var game_id := ""
var host
var turns_done := 0
var good := 0
var t := 0.0 # seconds since it began
var phase := 0.0
var zone := 0.5 # the gold's middle, 0..1
var result := ""
var _flash := 0.0
var _flash_good := false
var _sfx_good: AudioStreamPlayer
var _sfx_bad: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func begin() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.seed = hash("wind:%d:%d" % [Game.day, turns_done])
	zone = _rng.randf_range(0.2, 0.8)
	_sfx_good = _player("res://assets/audio/blip_good.wav")
	_sfx_bad = _player("res://assets/audio/blip_bad.wav")
	visible = true


func _player(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	if ResourceLoader.exists(path):
		p.stream = load(path)
	add_child(p)
	return p


## Where the needle is now, 0..1.
func needle() -> float:
	return 0.5 + 0.5 * sin(phase)


func in_zone() -> bool:
	return absf(needle() - zone) <= float(cfg.get("zone", 0.2)) * 0.5


func wind() -> void:
	if result != "":
		return
	var ok := in_zone()
	turns_done += 1
	if ok:
		good += 1
		_sfx_good.play()
	else:
		_sfx_bad.play()
	_flash = 0.35
	_flash_good = ok
	zone = _rng.randf_range(0.15, 0.85)
	if turns_done >= int(cfg.get("turns", 12)):
		_finish()


func _finish() -> void:
	var n := int(cfg.get("turns", 12))
	var frac := float(good) / float(maxi(1, n))
	result = "great" if frac >= 0.8 else ("good" if frac >= 0.5 else "poor")
	q.mini_done(result)


func key(kc: int) -> void:
	if kc == KEY_ESCAPE:
		q.mini_done("")
	elif kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_KP_ENTER:
		wind()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		wind()
		accept_event()


func _process(delta: float) -> void:
	if result != "":
		return
	t += delta
	phase += delta * (float(cfg.get("speed", 1.1)) + float(cfg.get("speedup", 0.06)) * turns_done) * TAU * 0.5
	_flash = maxf(0.0, _flash - delta)
	if t >= float(cfg.get("secs", 45.0)):
		_finish()
		return
	queue_redraw()


func _draw() -> void:
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
	var w := 620.0
	var box := Rect2((vs.x - w) * 0.5, vs.y * 0.5 - 200, w, 400)
	draw_rect(box, Color(0.16, 0.11, 0.08, 0.96))
	draw_rect(box, Color(0.85, 0.7, 0.4), false, 2.0)
	var f := get_theme_default_font()
	draw_string(f, box.position + Vector2(24, 40), str(cfg.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.92, 0.75))
	draw_string(f, box.position + Vector2(24, 68), str(cfg.get("help", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.85, 0.8, 0.7))
	# the ball: bigger each turn, lumpier for every bad one
	var c := box.position + Vector2(w * 0.5, 190)
	var r := 22.0 + turns_done * 4.0
	var bad := turns_done - good
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		var lump := 1.0 + 0.05 * bad * sin(a * 5.0 + bad)
		pts.append(c + Vector2(cos(a), sin(a)) * r * lump)
	draw_colored_polygon(pts, Color(0.86, 0.36, 0.3))
	for i in turns_done:
		var a := float(i) * 0.7
		draw_arc(c, r * (0.55 + 0.04 * float(i % 4)), a, a + 2.4, 18, Color(1, 0.6, 0.5, 0.6), 2.0)
	# the bar, the gold and the needle
	var bar := Rect2(box.position.x + 40, box.position.y + 300, w - 80, 26)
	draw_rect(bar, Color(0.3, 0.24, 0.2))
	var zw := float(cfg.get("zone", 0.2)) * bar.size.x
	draw_rect(Rect2(bar.position.x + zone * bar.size.x - zw * 0.5, bar.position.y, zw, bar.size.y), Color(0.95, 0.75, 0.25))
	var nx := bar.position.x + needle() * bar.size.x
	draw_line(Vector2(nx, bar.position.y - 12), Vector2(nx, bar.end.y + 12), Color(1, 1, 1), 4.0)
	if _flash > 0.0:
		draw_rect(bar.grow(4), (Color(0.4, 1, 0.5) if _flash_good else Color(1, 0.35, 0.3)) * Color(1, 1, 1, _flash * 2.0), false, 3.0)
	draw_string(f, box.position + Vector2(24, 372), "Turns %d / %d   ·   neat %d   ·   %ds left" % [turns_done, int(cfg.get("turns", 12)), good, int(ceil(float(cfg.get("secs", 45.0)) - t))], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.85, 0.75))
