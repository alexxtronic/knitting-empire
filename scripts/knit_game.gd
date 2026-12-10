extends Control
## The knitting game: a rhythm game played to a song. Balls of yarn roll down four lanes towards four
## knitting needles; press the lane's key (D F G H, or the arrow keys) as one reaches its needle, and
## hold the key down along a strand of yarn until it ends. Every stitch you make is knitted into a
## swatch beside the playfield, and how well you do decides the knit's stars (Alex, 2026-12-03: "the
## knit game doesn't influence the rarity of the sweater, it influences the star quality based on how
## well you play the game"). The rarity comes from the yarn (knit_craft.gd).
##
## Stars (1..5) come from your accuracy (THRESHOLDS by the song's difficulty). How hard it is comes from
## the yarn: main.gd opens it with the knit's level (knit_craft.gd level(), data/knit.json
## "difficulty"), which picks the song's difficulty and scales the timing windows and how fast the
## yarn falls; better needles take the level down. Songs are charts in data/songs/*.json made by
## tools/make_chart.py from the audio.
##
## The game is optional (Alex, 2026-12-01): opened with opts "ask", it first asks whether to play
## for the stars or "Skip the game and settle for <settle> stars?", what the knit is on autopilot
## (the yarn's average stars). Skipped, she just knits: a bar fills over opts "skip_seconds" real
## seconds (longer for a rarer knit, never over SKIP_MAX) and `finished` carries
## {"skipped": true, "stars": settle}. Esc on either screen is a cancel.
##
## Nora is in her chair behind it the whole time (Alex, 2026-12-01): everything is drawn on a dark
## panel down the left (PANEL_W) and a narrow readout on the right, the middle is left clear, and
## main.gd frames her there (main._knit_camera()).
##
## main.gd opens it (open), and gets `finished` with the result. The tests play it by itself
## (opts "auto") and fast (opts "fast": the clock runs that many times quicker and there's no sound).

signal finished(result: Dictionary) # {"song", "difficulty", "accuracy", "stars", "score", "max_combo", "counts", "cancelled"}
signal stitched(grade: int) # a stitch was made: 0 perfect, 1 great, 2 good
signal skip_started # she skipped the game and knits by herself: her own needles click again

const Keys = preload("res://scripts/keybinds.gd")
const LANES := 4
const LANE_KEYS := [[KEY_D, KEY_LEFT], [KEY_F, KEY_DOWN], [KEY_G, KEY_UP], [KEY_H, KEY_RIGHT]] # D F G H (Alex, 2026-11-20; it was D F J K)
const LANE_LETTERS := ["D", "F", "G", "H"]
const YARN_ICON: Texture2D = preload("res://assets/icons/wool.png") # the falling notes are balls of our yarn
const LANE_COLORS := [Color("a12b26"), Color("596b8c"), Color("9eae8f"), Color("e8b23a")] # plaid, denim, sage, sunflower
const CREAM := Color("edddbd")
const CHARCOAL := Color("2b2826")
const BRASS := Color("d9a84d")
const Stars = preload("res://scripts/stars.gd")
## How close to the beat counts: perfect, great, good (seconds either side).
const WINDOW := [0.05, 0.095, 0.14]
const CREDIT := [1.0, 0.7, 0.4] # how much of a full hit each grade is worth to the accuracy
const GRADE_NAMES := ["Perfect", "Great", "Good"]
## The accuracy needed for one to five stars on each difficulty.
const THRESHOLDS := {
	1: [0.0, 0.60, 0.80, 0.90, 0.97],
	2: [0.0, 0.60, 0.78, 0.90, 0.96],
	3: [0.0, 0.58, 0.76, 0.88, 0.95],
	4: [0.0, 0.55, 0.72, 0.85, 0.93],
}
const LEAD_IN := 2.5
const FIELD_X := 70.0 # the playfield, in a 1280 x 720 design space
const LANE_W := 104.0
const HIT_Y := 590.0
const TOP_Y := 110.0
const PANEL_W := 560.0 # the dark panel down the left that everything is drawn on; right of it is Nora
const SIDE_X := 1030.0 # the readout's column on the right: score, progress, the swatch
const SIDE_R := 1250.0
const SWATCH := Rect2(1030, 176, 220, 200)
const NORA_X := 795.0 # where main.gd frames her: the middle of the clear part
const SKIP_MAX := 20.0 # the skip bar never takes longer than this, whatever the data says (Alex, 2026-12-01)
const ASK_CARDS := [Rect2(40, 220, 480, 104), Rect2(40, 344, 480, 104)]
const SKIP_BAR := Rect2(60, 360, 440, 18)

enum State { SELECT, PLAYING, PAUSED, RESULT, ASK, SKIP }

var active := false
var state := State.SELECT
var songs: Array = []
var sel := 0
var best := {} # song id -> best stars so far (set by main)
var auto := false # plays itself perfectly (the tests)
var fast := 1.0 # clock speed: the tests run it many times faster
var silent := false # no song plays (the tests)
var offset_ms := 0 # your timing offset, kept in settings.cfg
var asked := false # opened with the "play or skip?" question first
var ask_sel := 0 # 0 play the game, 1 skip it
var settle := 0 # the stars this knit has on autopilot (0: not told)
var least := 1 # the fewest stars the game can give this knit (a star under the yarn's average): the screens never show less
var level := 1 # how hard: 1 (Common yarn) .. 6 (Fabled), less her needles (knit_craft.gd level())
var window_scale := 1.0 # the timing windows, scaled by the level
var approach_scale := 1.0 # how long a ball takes to fall, scaled by the level
var what := "sweater" # what's on the needles, for the words on screen
var skip_len := 6.0 # how long the skip bar takes, real seconds
var skip_t := 0.0
var tier_text := "" # the knit's rarity as she reads it, when it is already rolled or certain ("" if not)

var song: Dictionary = {}
var notes: Array = []
var lane_notes: Array = [[], [], [], []] # note indices per lane, in time order
var ptr: Array = [0, 0, 0, 0] # the first note in each lane not yet hit or missed
var holding: Array = [-1, -1, -1, -1]
var down: Array = [false, false, false, false]
var glow: Array = [0.0, 0.0, 0.0, 0.0]
var now := 0.0 # song time in seconds; negative during the lead-in
var events := 0 # stitches to make in all: a tap is one, a hold is two (start and end)
var credit := 0.0
var score := 0
var combo := 0
var max_combo := 0
var counts: Array = [0, 0, 0, 0] # perfect, great, good, dropped
var stitches: Array = [] # {lane, grade} in the order made; grade -1 is a dropped stitch
var popups: Array = [] # {text, lane, t, color}
var result: Dictionary = {}
var _player: AudioStreamPlayer
var _started := false
var _clock := 0.0
var _result_t := 0.0
var _new_best := false
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_font = ThemeDB.fallback_font
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	add_child(_player)
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		offset_ms = int(cfg.get_value("knit", "offset_ms", 0))


# --- stars ----------------------------------------------------------------------

## 1..5 stars for an accuracy (0..1) on a difficulty: the most stars whose bar you cleared.
static func stars_for(accuracy: float, difficulty: int) -> int:
	var th: Array = THRESHOLDS.get(difficulty, THRESHOLDS[1])
	var r := 1
	for i in th.size():
		if accuracy >= float(th[i]):
			r = i + 1
	return clampi(r, 1, 5)


## A colour for so many stars, dull to gold.
## A knit's stars as text, for the checks' lines ("★★★"). Not a rarity: that is tiers.gd's.
static func rarity_name(s: int) -> String:
	return "★".repeat(clampi(s, 1, 5))


static func star_color(s: int) -> Color:
	return Color("c2b8a6").lerp(Color("f2cc75"), float(clampi(s, 1, 5) - 1) / 4.0)


## The timing window i (0 perfect, 1 great, 2 good), scaled for the level.
func _win(i: int) -> float:
	return float(WINDOW[i]) * window_scale


## Every song with a chart in data/songs, easiest first.
static func load_songs() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at("res://data/songs"):
		if not f.ends_with(".json"):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/songs/" + f))
		if d is Dictionary and d.has("notes"):
			out.append(d)
	out.sort_custom(func(a, b): return int(a["difficulty"]) < int(b["difficulty"]) or (int(a["difficulty"]) == int(b["difficulty"]) and str(a["name"]) < str(b["name"])))
	return out


# --- opening and closing ----------------------------------------------------------

## Shows the song list (or starts opts.song at once). opts: best {song id: stars}, auto, fast, song;
## ask (the "play or skip?" question first, unless a song is named), settle (the stars on autopilot,
## 1..5), least (the fewest the game can give), what ("sweater", "scarf"), skip_seconds, tier_text,
## and the level's opts (knit_craft.gd level_opts(): level, song_difficulty, window_scale,
## approach_scale): the song list holds the songs of that difficulty only.
func open(opts: Dictionary = {}) -> void:
	songs = load_songs()
	best = opts.get("best", {})
	auto = bool(opts.get("auto", false))
	fast = float(opts.get("fast", 1.0))
	silent = bool(opts.get("silent", auto))
	settle = clampi(int(opts.get("settle", 0)), 0, 5)
	least = clampi(int(opts.get("least", 1)), 1, 5)
	level = clampi(int(opts.get("level", 1)), 1, 6)
	window_scale = clampf(float(opts.get("window_scale", 1.0)), 0.3, 3.0)
	approach_scale = clampf(float(opts.get("approach_scale", 1.0)), 0.3, 3.0)
	tier_text = str(opts.get("tier_text", ""))
	if opts.has("song_difficulty") and not opts.has("song"): # the yarn picks how hard: the songs of that difficulty
		var want := int(opts["song_difficulty"])
		var near := 99
		for sg in songs:
			near = mini(near, absi(int(sg["difficulty"]) - want))
		songs = songs.filter(func(sg): return absi(int(sg["difficulty"]) - want) == near)
	what = str(opts.get("what", "sweater"))
	skip_len = clampf(float(opts.get("skip_seconds", 6.0)), 0.5, SKIP_MAX)
	skip_t = 0.0
	asked = bool(opts.get("ask", false)) and not opts.has("song")
	ask_sel = 1 if least >= 5 else 0 # nothing left to play for: Skip is the one under her finger
	active = true
	visible = true
	state = State.SELECT
	sel = 0
	if asked:
		state = State.ASK
		queue_redraw()
		return
	if bool(opts.get("skip_now", false)): # the knit menu's autopilot: straight to the bar
		state = State.SKIP
		result = {"skipped": true, "stars": maxi(settle, 1), "cancelled": false}
		skip_started.emit()
		queue_redraw()
		return
	if opts.has("song"):
		for i in songs.size():
			if songs[i]["id"] == opts["song"]:
				sel = i
	if songs.is_empty():
		_finish(true)
		return
	if opts.has("song"):
		_start(songs[sel])
	queue_redraw()


func _finish(cancelled: bool) -> void:
	active = false
	visible = false
	_player.stop()
	if cancelled:
		result = {"cancelled": true}
	finished.emit(result)


## Her answer to "play or skip?": 0 goes on to the song list, 1 skips the game.
func answer(choice: int) -> void:
	if state != State.ASK:
		return
	if choice == 1:
		state = State.SKIP
		skip_t = 0.0
		result = {"skipped": true, "stars": maxi(settle, 1), "cancelled": false}
		skip_started.emit()
	elif songs.is_empty():
		_finish(true)
		return
	else:
		state = State.SELECT
	queue_redraw()


func _start(s: Dictionary) -> void:
	song = s
	notes = []
	lane_notes = [[], [], [], []]
	ptr = [0, 0, 0, 0]
	holding = [-1, -1, -1, -1]
	down = [false, false, false, false]
	events = 0
	for n in s["notes"]:
		var d := {"t": float(n[0]), "lane": int(n[1]), "hold": float(n[2]), "state": 0}
		lane_notes[d["lane"]].append(notes.size())
		notes.append(d)
		events += 2 if d["hold"] > 0.0 else 1
	credit = 0.0
	score = 0
	combo = 0
	max_combo = 0
	counts = [0, 0, 0, 0]
	stitches = []
	popups = []
	now = -LEAD_IN
	_started = false
	_clock = 0.0
	state = State.PLAYING
	var stream = load(str(s["audio"])) if (not silent and ResourceLoader.exists(str(s["audio"]))) else null
	_player.stream = stream as AudioStream
	queue_redraw()


# --- input -------------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if not active or not (e is InputEventKey) or auto:
		return
	var k := e as InputEventKey
	var kc := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
	var lane := _lane_of(Keys.map(kc, ["knit"])) # the lanes' keys as the player bound them
	match state:
		State.ASK:
			if k.pressed and not k.echo:
				match kc:
					KEY_UP, KEY_W, KEY_DOWN, KEY_S:
						ask_sel = 1 - ask_sel
					KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
						answer(ask_sel)
					KEY_ESCAPE:
						_finish(true)
			get_viewport().set_input_as_handled()
			queue_redraw()
		State.SKIP:
			if k.pressed and not k.echo and kc == KEY_ESCAPE:
				_finish(true) # she puts it down: nothing is knitted and no yarn is used
			get_viewport().set_input_as_handled()
		State.SELECT:
			if not k.pressed:
				return
			match kc:
				KEY_UP, KEY_W:
					sel = (sel + songs.size() - 1) % songs.size()
				KEY_DOWN, KEY_S:
					sel = (sel + 1) % songs.size()
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_start(songs[sel])
				KEY_ESCAPE:
					if asked:
						state = State.ASK # back to the question
					else:
						_finish(true)
				KEY_BRACKETLEFT, KEY_MINUS:
					_set_offset(offset_ms - 10)
				KEY_BRACKETRIGHT, KEY_EQUAL:
					_set_offset(offset_ms + 10)
				_:
					return
			get_viewport().set_input_as_handled()
			queue_redraw()
		State.PLAYING:
			if kc == KEY_ESCAPE and k.pressed and not k.echo:
				_pause(true)
			elif lane >= 0 and not k.echo:
				if k.pressed:
					press(lane)
				else:
					release(lane)
			get_viewport().set_input_as_handled()
		State.PAUSED:
			if k.pressed and not k.echo:
				if kc in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
					_pause(false)
				elif kc in [KEY_ESCAPE, KEY_Q]:
					_finish(true)
			get_viewport().set_input_as_handled()
		State.RESULT:
			if k.pressed and not k.echo and kc in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
				_finish(false)
			get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if not active or auto or mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if state == State.ASK:
		var pa := _to_design(mb.position)
		for i in ASK_CARDS.size():
			if (ASK_CARDS[i] as Rect2).has_point(pa):
				ask_sel = i
				answer(i)
		queue_redraw()
	elif state == State.SELECT:
		var p := _to_design(mb.position)
		for i in songs.size():
			if _song_card(i).has_point(p):
				if sel == i:
					_start(songs[i])
				sel = i
		queue_redraw()
	elif state == State.RESULT:
		_finish(false)


func _lane_of(kc: int) -> int:
	for l in LANES:
		if kc in LANE_KEYS[l]:
			return l
	return -1


func _set_offset(v: int) -> void:
	offset_ms = clampi(v, -200, 200)
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("knit", "offset_ms", offset_ms)
	cfg.save("user://settings.cfg")


func _pause(on: bool) -> void:
	state = State.PAUSED if on else State.PLAYING
	_player.stream_paused = on
	for l in LANES:
		down[l] = false
	queue_redraw()


# --- playing ---------------------------------------------------------------------------

## A key goes down in a lane: hit the nearest note that's close enough to its needle.
func press(lane: int) -> void:
	down[lane] = true
	glow[lane] = 1.0
	if state != State.PLAYING:
		return
	var i := _pending(lane)
	if i < 0:
		return
	var n: Dictionary = notes[i]
	var err := absf(float(n["t"]) - now)
	if err > _win(2):
		return # too early to count: it's still on its way
	var g := 0 if err <= _win(0) else (1 if err <= _win(1) else 2)
	ptr[lane] += 1
	_make_stitch(lane, g)
	if float(n["hold"]) > 0.0:
		n["state"] = 2
		holding[lane] = i
	else:
		n["state"] = 1


## A key comes up: it ends a hold.
func release(lane: int) -> void:
	down[lane] = false
	if state != State.PLAYING or holding[lane] < 0:
		return
	var n: Dictionary = notes[holding[lane]]
	var end := float(n["t"]) + float(n["hold"])
	var err := absf(end - now)
	holding[lane] = -1
	if now < end and err > _win(2) * 1.2:
		n["state"] = 4 # let go too soon: the strand breaks
		_drop(lane)
	else:
		n["state"] = 1
		_make_stitch(lane, 0 if err <= _win(0) else (1 if err <= _win(1) else 2))


func _pending(lane: int) -> int:
	var list: Array = lane_notes[lane]
	return int(list[ptr[lane]]) if ptr[lane] < list.size() else -1


func _make_stitch(lane: int, grade: int) -> void:
	credit += CREDIT[grade]
	counts[grade] += 1
	combo += 1
	max_combo = maxi(max_combo, combo)
	score += int(round(300.0 * CREDIT[grade] * (1.0 + minf(combo, 40) * 0.025)))
	stitches.append({"lane": lane, "grade": grade})
	popups.append({"text": GRADE_NAMES[grade], "lane": lane, "t": _clock, "color": CREAM if grade == 0 else (Color("c9d8b0") if grade == 1 else Color("c2b8a6"))})
	stitched.emit(grade)


func _drop(lane: int) -> void:
	counts[3] += 1
	combo = 0
	stitches.append({"lane": lane, "grade": -1})
	popups.append({"text": "Dropped", "lane": lane, "t": _clock, "color": Color("d98a7a")})


func _process(delta: float) -> void:
	if not active:
		return
	for l in LANES:
		glow[l] = maxf(0.0, glow[l] - delta * 4.0)
	if state == State.PLAYING:
		var left := delta * fast
		_clock += left
		while state == State.PLAYING: # in small steps, so a fast clock still judges every note on time
			var step := minf(left, 0.016)
			_advance(step)
			_judge_missed()
			if auto:
				_autoplay()
			if now >= _song_end():
				_end_song()
			left -= step
			if left <= 0.0:
				break
	elif state == State.RESULT:
		_result_t += delta
		if auto and _result_t > 0.2:
			_finish(false)
	elif state == State.SKIP:
		skip_t += delta * fast
		if skip_t >= skip_len:
			_finish(false)
	queue_redraw()


## When the song ends: its audio's length, or 1.6 s after the last note when that comes first.
func _song_end() -> float:
	return minf(float(song.get("length", 1.0)) + 0.8, _last_time() + 1.6)


func _last_time() -> float:
	var t := 0.0
	for n in notes:
		t = maxf(t, float(n["t"]) + float(n["hold"]))
	return t


func _advance(step: float) -> void:
	if not _started and now + step >= 0.0:
		_started = true
		if _player.stream != null and not silent and fast <= 1.0:
			_player.play()
	if _started and _player.playing:
		# follow the sound itself, so the notes line up with what you hear
		var ap := _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() - offset_ms / 1000.0
		now = lerpf(now + step, ap, 0.3)
	else:
		now += step


func _judge_missed() -> void:
	for lane in LANES:
		var list: Array = lane_notes[lane]
		while ptr[lane] < list.size():
			var n: Dictionary = notes[list[ptr[lane]]]
			if float(n["t"]) + _win(2) >= now:
				break
			ptr[lane] += 1
			n["state"] = 4
			_drop(lane)
			if float(n["hold"]) > 0.0:
				_drop(lane) # a hold is two stitches: start and end
		var h: int = holding[lane]
		if h >= 0:
			var hn: Dictionary = notes[h]
			var end := float(hn["t"]) + float(hn["hold"])
			if now >= end + 0.1 or (auto and now >= end):
				holding[lane] = -1
				hn["state"] = 1
				_make_stitch(lane, 0)
			elif not down[lane] and now < end - _win(2):
				holding[lane] = -1 # the key is up before the end
				hn["state"] = 4
				_drop(lane)


func _autoplay() -> void:
	for lane in LANES:
		var i := _pending(lane)
		if i >= 0 and float(notes[i]["t"]) <= now:
			press(lane)
		if holding[lane] >= 0:
			down[lane] = true


func _end_song() -> void:
	var accuracy := credit / float(maxi(events, 1))
	var diff := int(song["difficulty"])
	var r := stars_for(accuracy, diff)
	_new_best = r > int(best.get(str(song["id"]), 0))
	result = {
		"song": song["id"], "name": song["name"], "difficulty": diff, "accuracy": accuracy, "stars": r, "score": score,
		"max_combo": max_combo, "counts": counts.duplicate(), "cancelled": false, "new_best": _new_best,
	}
	_player.stop()
	state = State.RESULT
	_result_t = 0.0


## What the screens show for the stars the game gave: never fewer than the knit can come out with.
func shown(r: int) -> int:
	return maxi(r, least)


## The stars you're on course for right now (from your accuracy so far).
func stars_now() -> int:
	var played := 0
	for n in notes:
		if n["state"] != 0:
			played += 2 if float(n["hold"]) > 0.0 else 1
	if played == 0:
		return 5
	return stars_for(credit / float(played), int(song["difficulty"]))


# --- drawing -----------------------------------------------------------------------------

func _scale() -> float:
	return minf(size.x / 1280.0, size.y / 720.0)


func _to_design(p: Vector2) -> Vector2:
	var s := _scale()
	return (p - (size - Vector2(1280, 720) * s) * 0.5) / s


## Where the 1280 x 720 design space sits on the screen.
func _origin() -> Vector2:
	return (size - Vector2(1280, 720) * _scale()) * 0.5


## The dark panel down the left, in the screen's own pixels so it reaches every edge, with a soft
## edge towards Nora. `a` is how dark; drawn again over the playfield it dims it (paused, the result).
func _panel(a: float) -> void:
	var s := _scale()
	var edge := _origin().x + PANEL_W * s
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var strips := 24
	var w := maxf(1.0, roundf(2.0 * s))
	edge = roundf(edge)
	draw_rect(Rect2(0, 0, edge, size.y), Color(0.1, 0.08, 0.075, a))
	for i in strips: # the soft edge: whole pixels, side by side, so no seam shows
		draw_rect(Rect2(edge + i * w, 0, w, size.y), Color(0.1, 0.08, 0.075, a * (1.0 - (i + 1.0) / (strips + 1.0))))
	draw_set_transform(_origin(), 0.0, Vector2(s, s))


func _draw() -> void:
	if not active:
		return
	var s := _scale()
	_panel(0.94)
	draw_set_transform(_origin(), 0.0, Vector2(s, s))
	match state:
		State.ASK:
			_draw_ask()
		State.SKIP:
			_draw_skip()
		State.SELECT:
			_draw_select()
		State.RESULT:
			_draw_play()
			_panel(0.6)
			_draw_result()
		_:
			_draw_play()
			if state == State.PAUSED:
				_panel(0.55)
				_text("Paused", Vector2(PANEL_W * 0.5, 330), 52, CREAM, 1)
				_text("Enter to carry on · Esc to put it down", Vector2(PANEL_W * 0.5, 390), 20, Color(0.85, 0.8, 0.7), 1)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _text(t: String, pos: Vector2, fs: int, c: Color, align := 0) -> void:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := pos - Vector2(w * (0.5 if align == 1 else (1.0 if align == 2 else 0.0)), 0)
	draw_string(_font, p + Vector2(2, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5))
	draw_string(_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _felt(r: Rect2, c: Color, border: Color) -> void:
	draw_rect(r, c)
	draw_rect(r, border, false, 3.0)
	var x := r.position.x + 8.0
	while x < r.end.x - 8.0: # a running stitch just inside the edge
		draw_line(Vector2(x, r.position.y + 7), Vector2(x + 7, r.position.y + 7), border.lightened(0.2), 1.5)
		draw_line(Vector2(x, r.end.y - 7), Vector2(x + 7, r.end.y - 7), border.lightened(0.2), 1.5)
		x += 14.0


## A ball of our own yarn (the inventory's wool icon, assets/icons/wool.png, tinted to `col`) with
## its ball centred on `c`, `r` its radius; the flat painted ball if the icon is missing.
func _yarn_ball(c: Vector2, r: float, col: Color, a := 1.0) -> void:
	if YARN_ICON != null:
		var s := r * 2.0 / 0.7 # the ball fills about 70% of the icon's width, its strand hangs below
		draw_texture_rect(YARN_ICON, Rect2(c - Vector2(0.5 * s, 0.37 * s), Vector2(s, s)), false, Color(col.r, col.g, col.b, a) * Color(1.12, 1.12, 1.12, 1.0))
		return
	var base := Color(col.r, col.g, col.b, a)
	draw_circle(c, r, base)
	draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.45, Color(1, 1, 1, 0.16 * a))
	var dark := Color(col.darkened(0.35).r, col.darkened(0.35).g, col.darkened(0.35).b, a)
	for k in 3: # the strands wound round it
		draw_arc(c, r * (0.78 - k * 0.2), 0.35 + k * 1.1, 2.6 + k * 1.1, 14, dark, 2.2)
	draw_arc(c, r, 0.0, TAU, 24, dark, 2.5)


func _draw_play() -> void:
	var diff := int(song.get("difficulty", 1))
	_text(str(song.get("name", "")), Vector2(FIELD_X, 62), 34, CREAM)
	_text("%d BPM · difficulty %s" % [int(song.get("bpm", 0)), "●".repeat(diff) + "○".repeat(4 - diff)], Vector2(FIELD_X, 92), 16, Color(0.85, 0.8, 0.7))
	var field := Rect2(FIELD_X - 20, TOP_Y - 10, LANE_W * LANES + 40, HIT_Y - TOP_Y + 90)
	_felt(field, Color(0.2, 0.16, 0.14), Color("5c1717"))
	var approach := float(song.get("approach", 1.6)) * approach_scale
	for l in LANES:
		var cx := FIELD_X + LANE_W * (l + 0.5)
		var lane_col: Color = LANE_COLORS[l]
		draw_rect(Rect2(cx - LANE_W * 0.5 + 4, TOP_Y, LANE_W - 8, HIT_Y - TOP_Y + 20), Color(lane_col.r, lane_col.g, lane_col.b, 0.07 + 0.2 * glow[l]))
		var y := TOP_Y # a dashed stitch line down the middle of the lane
		while y < HIT_Y:
			draw_line(Vector2(cx, y), Vector2(cx, minf(y + 8, HIT_Y)), Color(CREAM.r, CREAM.g, CREAM.b, 0.16), 2.0)
			y += 18.0
	# the notes
	for n in notes:
		var t := float(n["t"])
		if t - now > approach + 0.3 or t + float(n["hold"]) < now - 0.4:
			continue
		var lane := int(n["lane"])
		var cx := FIELD_X + LANE_W * (lane + 0.5)
		var col: Color = LANE_COLORS[lane]
		var st := int(n["state"])
		var a := 0.3 if st == 4 else 1.0
		var y_of := func(tt: float) -> float: return HIT_Y - (tt - now) / approach * (HIT_Y - TOP_Y)
		var y_head: float = y_of.call(t)
		if float(n["hold"]) > 0.0:
			var y_tail: float = maxf(TOP_Y, y_of.call(t + float(n["hold"])))
			var y_low: float = minf(y_head, HIT_Y) if st != 2 else HIT_Y
			if y_low > y_tail:
				draw_rect(Rect2(cx - 13, y_tail, 26, y_low - y_tail), Color(col.r, col.g, col.b, 0.8 * a))
				var yy := y_tail + 4
				while yy < y_low - 4:
					draw_line(Vector2(cx - 9, yy), Vector2(cx + 9, yy + 5), Color(1, 1, 1, 0.22 * a), 2.0)
					yy += 11.0
		if st == 1:
			continue # a tap that's been knitted is gone
		var py := y_head if st != 2 else HIT_Y
		if py > TOP_Y - 30 and py < HIT_Y + 60:
			_yarn_ball(Vector2(cx, py), 27.0, col, a)
	# the needles
	for l in LANES:
		var cx := FIELD_X + LANE_W * (l + 0.5)
		var c: Color = LANE_COLORS[l].lightened(0.35) if down[l] else BRASS
		draw_rect(Rect2(cx - 46, HIT_Y + 22, 92, 12), c)
		draw_circle(Vector2(cx - 46, HIT_Y + 28), 8.0, c.lightened(0.15))
		draw_circle(Vector2(cx + 46, HIT_Y + 28), 8.0, c.lightened(0.15))
		draw_arc(Vector2(cx, HIT_Y), 34.0, 0.0, TAU, 28, Color(CREAM.r, CREAM.g, CREAM.b, 0.35 + 0.5 * glow[l]), 3.0)
		_text(Keys.key_name(Keys.bound("lane_%d" % (l + 1))), Vector2(cx, HIT_Y + 78), 24, LANE_COLORS[l].lightened(0.3), 1)
	# what you've just done, over each needle
	for p in popups:
		var age: float = (_clock - float(p["t"])) / fast_div()
		if age < 0.0 or age > 0.7:
			continue
		var cx := FIELD_X + LANE_W * (int(p["lane"]) + 0.5)
		var col: Color = p["color"]
		_text(str(p["text"]), Vector2(cx, HIT_Y - 44 - age * 40), 18, Color(col.r, col.g, col.b, 1.0 - age / 0.7), 1)
	while popups.size() > 12:
		popups.pop_front()
	if state == State.PLAYING and now < 0.0:
		_text(str(ceili(-now)), Vector2(FIELD_X + LANE_W * 2, 340), 96, Color(CREAM.r, CREAM.g, CREAM.b, 0.9), 1)
	# the readout and the swatch, in a narrow column on the right: Nora is between it and the lanes
	# (solid, and up past the top of the design space: the minimap and the coins are under it)
	draw_rect(Rect2(SIDE_X - 18, -400, 400, 400 + 436), Color(0.1, 0.08, 0.075, 0.94))
	var acc := credit / float(maxi(1, _played_events()))
	_text("%d" % score, Vector2(SIDE_R, 62), 40, CREAM, 2)
	_text("%.1f%% accuracy" % (acc * 100.0 if _played_events() > 0 else 100.0), Vector2(SIDE_R, 92), 18, Color(0.85, 0.8, 0.7), 2)
	if combo >= 3:
		_text("%d in a row" % combo, Vector2(FIELD_X + LANE_W * 2, 200), 30, Color(CREAM.r, CREAM.g, CREAM.b, 0.85), 1)
	# by when the song really ends (its last note), not its audio's length: the bar stopped at about 61%
	var prog := clampf(now / maxf(_song_end(), 1.0), 0.0, 1.0)
	draw_rect(Rect2(SIDE_X, 108, SIDE_R - SIDE_X, 12), Color(0.22, 0.18, 0.15))
	draw_rect(Rect2(SIDE_X, 108, (SIDE_R - SIDE_X) * prog, 12), BRASS)
	var rn := shown(stars_now())
	# one line between the progress bar and the swatch, so nothing sits on the knitting
	_text("Heading for", Vector2(SIDE_X, 148), 15, Color(0.85, 0.8, 0.7))
	_text(Stars.text(rn), Vector2(SIDE_X + _font.get_string_size("Heading for", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 8.0, 148), 20, star_color(rn))
	_draw_swatch()
	_text("level %d of 6 · %s" % [level, tier_text if tier_text != "" else "the yarn sets how hard"], Vector2(SIDE_R, SWATCH.end.y + 34), 13, Color(0.7, 0.66, 0.58), 2)


func fast_div() -> float:
	return maxf(fast, 1.0)


func _played_events() -> int:
	return counts[0] + counts[1] + counts[2] + counts[3]


## The knit: a stitch for each one you make, row on row, in the lane's colour; a dropped one leaves a hole.
func _draw_swatch() -> void:
	_felt(SWATCH.grow(10), Color(0.93, 0.87, 0.74, 0.1), Color("5c1717"))
	var cols := 14
	var rows := maxi(ceili(float(maxi(events, 1)) / cols), 1)
	var cell := minf(SWATCH.size.x / cols, SWATCH.size.y / rows)
	var origin := SWATCH.position + Vector2((SWATCH.size.x - cell * cols) * 0.5, 0)
	for i in stitches.size():
		var s: Dictionary = stitches[i]
		var c := origin + Vector2((i % cols + 0.5) * cell, (i / cols + 0.5) * cell)
		if int(s["grade"]) < 0:
			draw_circle(c, cell * 0.14, Color(0.05, 0.04, 0.04, 0.8))
			continue
		var col: Color = LANE_COLORS[int(s["lane"])]
		if int(s["grade"]) == 0:
			col = col.lightened(0.18)
		var w := cell * 0.3
		draw_line(c + Vector2(-w * 0.9, -cell * 0.3), c + Vector2(0, cell * 0.32), col, cell * 0.26)
		draw_line(c + Vector2(w * 0.9, -cell * 0.3), c + Vector2(0, cell * 0.32), col, cell * 0.26)
		draw_line(c + Vector2(-w * 0.9, -cell * 0.3), c + Vector2(0, cell * 0.32), Color(1, 1, 1, 0.18), cell * 0.07)


## The i-th song's card on the list (in the left panel).
func _song_card(i: int) -> Rect2:
	return Rect2(40, 150 + i * 116, 480, 102)


func _draw_select() -> void:
	var mid := PANEL_W * 0.5
	_text("Choose a pattern", Vector2(mid, 90), 40, CREAM, 1)
	_text("Level %d of 6: the rarer the yarn, the harder the pattern" % level, Vector2(mid, 122), 16, Color(0.85, 0.8, 0.7), 1)
	for i in songs.size():
		var s: Dictionary = songs[i]
		var r := _song_card(i)
		var diff := int(s["difficulty"])
		_felt(r, Color(0.24, 0.19, 0.16) if i != sel else Color(0.33, 0.24, 0.18), BRASS if i == sel else Color("5c1717"))
		_text(str(s["name"]), Vector2(r.position.x + 22, r.position.y + 42), 26, CREAM)
		_text("%d BPM · %d stitches" % [int(s["bpm"]), s["notes"].size()], Vector2(r.position.x + 22, r.position.y + 64), 13, Color(0.8, 0.75, 0.66))
		for k in 4:
			_yarn_ball(Vector2(r.position.x + 32 + k * 26, r.position.y + 82), 9.0, LANE_COLORS[k] if k < diff else Color(0.35, 0.3, 0.27), 1.0 if k < diff else 0.5)
		var b := int(best.get(str(s["id"]), 0))
		_text("Your best: %s" % (Stars.text(b) if b > 0 else "not yet"), Vector2(r.end.x - 22, r.position.y + 64), 13, star_color(b) if b > 0 else Color(0.7, 0.66, 0.58), 2)
	_text("↑ ↓ choose · Enter to knit · Esc to go back", Vector2(mid, 650), 16, Color(0.85, 0.8, 0.7), 1)
	_text("Keys D F G H, or the arrows · timing %+d ms ( [ ] to change )" % offset_ms, Vector2(mid, 678), 13, Color(0.7, 0.66, 0.58), 1)


## "Play, or skip?" (Alex, 2026-12-01). Every line is a DRAFT until he approves it.
func ask_lines() -> Array:
	var q := Stars.text(maxi(settle, 1))
	# a risk and a reward (Alex, 2026-12-11: "fewer stars ... if they do bad"): say both ends plainly
	var play := "Play well for up to %s." % Stars.text(5)
	if least < maxi(settle, 1):
		play = "A risk: play well for up to %s, badly and it's %s." % [Stars.text(5), Stars.text(least)]
	return [["Play the knitting game", play], ["Skip the game and settle for %s?" % q, "She knits it by herself: about %d seconds." % roundi(skip_len)]]


func _draw_ask() -> void:
	var mid := PANEL_W * 0.5
	_text("Knit a %s" % what, Vector2(mid, 130), 40, CREAM, 1)
	_text("On autopilot, with this yarn, it will be", Vector2(mid, 166), 16, Color(0.85, 0.8, 0.7), 1)
	_text("%s%s" % [(tier_text + " ") if tier_text != "" else "", Stars.text(maxi(settle, 1))], Vector2(mid, 194), 22, star_color(maxi(settle, 1)), 1)
	var lines := ask_lines()
	for i in ASK_CARDS.size():
		var r: Rect2 = ASK_CARDS[i]
		_felt(r, Color(0.24, 0.19, 0.16) if i != ask_sel else Color(0.33, 0.24, 0.18), BRASS if i == ask_sel else Color("5c1717"))
		_text(str(lines[i][0]), Vector2(r.position.x + 22, r.position.y + 46), 26 if i == 0 else 20, CREAM)
		_text(str(lines[i][1]), Vector2(r.position.x + 22, r.position.y + 76), 15, Color(0.8, 0.75, 0.66))
	_text("↑ ↓ choose · Enter · Esc to go back", Vector2(mid, 490), 16, Color(0.85, 0.8, 0.7), 1)


## She knits it by herself: the bar, on the same panel as the game, with her beside it.
func _draw_skip() -> void:
	var q := maxi(settle, 1)
	var mid := PANEL_W * 0.5
	_text("Knitting…", Vector2(mid, 290), 40, CREAM, 1)
	_text("A %s on autopilot: %s" % [what, Stars.text(q)], Vector2(mid, 330), 22, star_color(q), 1)
	draw_rect(SKIP_BAR, Color(0.22, 0.18, 0.15))
	draw_rect(Rect2(SKIP_BAR.position, Vector2(SKIP_BAR.size.x * clampf(skip_t / maxf(skip_len, 0.01), 0.0, 1.0), SKIP_BAR.size.y)), BRASS)
	draw_rect(SKIP_BAR, Color("5c1717"), false, 2.0)
	_text("Esc to put it down", Vector2(mid, 420), 15, Color(0.7, 0.66, 0.58), 1)


func _draw_result() -> void:
	var mid := PANEL_W * 0.5
	var r := Rect2(30, 130, PANEL_W - 60, 470)
	_felt(r, Color(0.24, 0.19, 0.16), BRASS)
	var got := int(result.get("stars", 1))
	var rar := shown(got) # what she really gets: never fewer than a star under her yarn's average
	var col := star_color(rar)
	_text("%s %s" % [Stars.text(rar), what], Vector2(mid, 215), 44, col, 1)
	if rar == 5:
		for k in 9: # a little shine for a Legendary
			var a := TAU * k / 9.0 + _result_t
			draw_circle(Vector2(mid, 190) + Vector2(cos(a), sin(a)) * (212.0 + 10.0 * sin(_result_t * 3 + k)), 5.0, Color(col.r, col.g, col.b, 0.7))
	_text("%s · difficulty %d" % [result.get("name", ""), int(result.get("difficulty", 1))], Vector2(mid, 252), 18, Color(0.85, 0.8, 0.7), 1)
	_text("%.1f%% accuracy" % (float(result.get("accuracy", 0.0)) * 100.0), Vector2(mid, 320), 36, CREAM, 1)
	var c: Array = result.get("counts", [0, 0, 0, 0])
	_text("Perfect %d   Great %d   Good %d   Dropped %d" % [c[0], c[1], c[2], c[3]], Vector2(mid, 368), 18, Color(0.9, 0.85, 0.76), 1)
	_text("Score %d   ·   Longest run %d" % [int(result.get("score", 0)), int(result.get("max_combo", 0))], Vector2(mid, 404), 18, Color(0.9, 0.85, 0.76), 1)
	if rar > got:
		_text("Her yarn's own stars make it %s all the same." % Stars.text(rar), Vector2(mid, 462), 15, col, 1)
	elif bool(result.get("new_best", false)):
		_text("A new best on this pattern", Vector2(mid, 462), 16, col, 1)
	_text("Press Enter", Vector2(mid, 560), 24, BRASS, 1)
