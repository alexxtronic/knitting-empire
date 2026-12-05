extends Node
const WorldLabel = preload("res://scripts/world_label.gd")
## Maple Grove's people as people (Alex, 2026-12-02: "talk to one another randomly, talk more to nora
## about other npcs ... random beefs or crushes ... backstory ... their relatives"). Everything they
## say is in data/gossip.json (drafts). Two parts:
##  - Gossip and backstory when Nora talks to someone: `talk_line()` gives, `talk_chance` of the time,
##    a line of their own past or of what they think of someone else, deeper the better she knows them,
##    one she hasn't heard yet first (Game.flags["gossip_told"]).
##  - Chatter: now and then two people near Nora talk to each other in speech bubbles (a townsperson
##    walks over to the other first). Specific pairs have their own words ("chats"), anyone else a
##    bit of small talk ("small"). Stops for a story scene, a party, the title, or when someone leaves.
## Off in the autotest but for --only=gossip (`on`), like the townsfolk.

var main: Node
var on := true
var data: Dictionary = {}
var chat: Dictionary = {} # the one chat now: a, b (nodes), lines, i, next (msec), bubbles, state, walk_until
var _next_chat := 0.0 # msec when the next chat may be picked
var _scan := 0.0


## The little speech-bubble icon over someone who is talking (Alex, 2026-12-04: "a small speech-bubble icon
## over them while they talk"): a billboarded sprite, depth-tested so walls hide it, drawn once.
static var _icon_tex: ImageTexture = null


static func bubble_texture() -> ImageTexture:
	if _icon_tex != null:
		return _icon_tex
	var w := 64
	var h := 56
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ink := Color(0.32, 0.2, 0.12)
	var fill := Color(1.0, 0.97, 0.88)
	for y in h:
		for x in w:
			# a rounded body 4..60 x 4..40, with a tail down-left under it
			var px := float(x) + 0.5
			var py := float(y) + 0.5
			var qx := maxf(absf(px - 32.0) - 22.0, 0.0)
			var qy := maxf(absf(py - 22.0) - 12.0, 0.0)
			var d := sqrt(qx * qx + qy * qy) - 10.0 # distance to the rounded box
			if py > 30.0 and py < 52.0: # the tail: a small triangle down-left under the body
				var half := (52.0 - py) * 0.45
				d = minf(d, absf(px - (20.0 - (py - 30.0) * 0.2)) - half - 1.0 if half > 0.0 else d)
			if d < -2.0:
				img.set_pixel(x, y, fill)
			elif d < 0.8:
				img.set_pixel(x, y, ink)
	for i in 3: # the three dots
		var cx := 20 + i * 12
		for y in range(18, 27):
			for x in range(cx - 4, cx + 5):
				if Vector2(x - cx, y - 22).length() <= 4.2:
					img.set_pixel(x, y, ink)
	_icon_tex = ImageTexture.create_from_image(img)
	return _icon_tex


## Puts the icon over `who` (their head, above the name tag) and returns it; free it to take it away.
static func add_icon(who: Node3D, y := 2.55) -> Sprite3D:
	var s := Sprite3D.new()
	s.name = "TalkIcon"
	s.texture = bubble_texture()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.0055
	s.no_depth_test = false
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.position = Vector3(0, y, 0)
	who.add_child(s)
	return s


func _ready() -> void:
	var txt := FileAccess.get_file_as_string("res://data/gossip.json")
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		data = parsed
	_next_chat = Time.get_ticks_msec() + 8000.0


# --- talking to Nora ---------------------------------------------------------------------------

## How well `vid` knows her, as the depth of line they'll share: 0 anyone's, 1 a little, 2 friends.
func depth_for(vid: String, talks := 0) -> int:
	if vid.begins_with("tf_"):
		return 0 if talks < 2 else (1 if talks < 5 else 2)
	var h := Game.hearts(vid)
	return 0 if h < 1 else (1 if h < 3 else 2)


## A line of gossip or backstory for `vid`, or "" when this talk should be the usual one.
## `n` counts their talks so far (it moves the roll along, so the same day varies).
func talk_line(vid: String, n: int, talks := 0) -> String:
	if not on or data.is_empty():
		return ""
	var chance := float(data.get("talk_chance", 0.45))
	var roll := float(_h("%s|%d|%d" % [vid, Game.day, n]) % 1000) / 1000.0
	if roll >= chance:
		return ""
	var person: Dictionary = data.get("people", {}).get(vid, {})
	if person.is_empty():
		return ""
	var depth := depth_for(vid, talks)
	var pool: Array = []
	for e in person.get("past", []):
		if int(e[0]) <= depth:
			pool.append(str(e[1]))
	for who in person.get("about", {}):
		for e in person["about"][who]:
			if int(e[0]) <= depth:
				pool.append(str(e[1]))
	if pool.is_empty():
		return ""
	var told: Dictionary = Game.flags.get("gossip_told", {})
	var fresh: Array = pool.filter(func(t): return not told.has(_key(t)))
	var pick := ""
	if fresh.is_empty():
		pick = pool[_h("%s|%d|%d" % [vid, Game.day, n * 7]) % pool.size()]
	else:
		pick = fresh[_h("%s|%d" % [vid, n]) % fresh.size()]
	told[_key(pick)] = true
	Game.flags["gossip_told"] = told
	return pick


## A well-spread whole number from text (Godot's hash() of near-identical strings is near-identical).
func _h(text: String) -> int:
	return text.sha256_text().substr(0, 7).hex_to_int()


func _key(text: String) -> String:
	return str(hash(text))


# --- chatter -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not on or data.is_empty() or main == null or not main.town_rounds:
		return
	if not chat.is_empty():
		_step_chat(delta)
		return
	_scan += delta
	if _scan < 1.0:
		return
	_scan = 0.0
	if Time.get_ticks_msec() < _next_chat:
		return
	if main.title_on or main.story.is_playing() or main.cinema.active:
		return
	_try_start()


func _schedule() -> void:
	var iv: Array = data.get("interval", [18, 40])
	_next_chat = Time.get_ticks_msec() + randf_range(float(iv[0]), float(iv[1])) * 1000.0


## Everyone who could stop for a word: visible, near her, not held by anything else.
func _free_people() -> Dictionary:
	var out := {}
	var me: Vector3 = main.player.position
	var range_m := float(data.get("hear_range", 16.0)) + 6.0
	for v in main.villagers:
		if not is_instance_valid(v) or not v.visible or v.anim_override != "" or v.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if v.position.distance_to(me) > range_m or (main.events != null and main.events.holds(v.vid)):
			continue
		out[v.vid] = v
	if main.townsfolk != null and main.townsfolk.built:
		for p in main.townsfolk.people:
			if p.visible and p.state == "idle" and p.anim_override == "" and p.position.distance_to(me) <= range_m:
				out[p.vid] = p
	return out


func _gap() -> float:
	return float(data.get("meet_gap", 1.25))


func _is_tf(n) -> bool:
	return str(n.vid).begins_with("tf_")


func _try_start() -> void:
	var free := _free_people()
	if free.size() < 2:
		_schedule()
		return
	var options: Array = [] # [a, b, lines]
	for c in data.get("chats", []):
		var a = free.get(str(c["a"]))
		var b = free.get(str(c["b"]))
		if a != null and b != null and _can_meet(a, b):
			options.append([a, b, c["lines"]])
	# anyone who happens to be close already can pass the time of day
	var ids: Array = free.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a2 = free[ids[i]]
			var b2 = free[ids[j]]
			if a2.position.distance_to(b2.position) < 4.0 and (_is_tf(a2) or _is_tf(b2)):
				var small: Array = data.get("small", [])
				if not small.is_empty():
					options.append([a2, b2, small[(Game.day + i + j) % small.size()]])
	if options.is_empty():
		_schedule()
		return
	var o: Array = options[randi() % options.size()]
	_begin(o[0], o[1], o[2])


## Two named villagers must already be close; a townsperson can walk over (unless the other is indoors).
func _can_meet(a, b) -> bool:
	var d: float = a.position.distance_to(b.position)
	if d < 4.0:
		return not (main.townsfolk._indoors(a.position) or main.townsfolk._indoors(b.position)) or d < _gap() + 0.6
	var mover = a if _is_tf(a) else (b if _is_tf(b) else null)
	var still = b if mover == a else a
	return mover != null and not main.townsfolk._indoors(still.position) and d < 30.0


func _begin(a, b, lines: Array) -> void:
	chat = {"a": a, "b": b, "lines": lines, "i": 0, "next": 0.0, "bubbles": [], "state": "meeting", "walk_until": Time.get_ticks_msec() + 25000.0}
	var gap := _gap()
	if a.position.distance_to(b.position) > gap + 0.6:
		# one walks up until they stand about `meet_gap` apart (a named villager walks back afterwards)
		var mover = a if _is_tf(a) else (b if _is_tf(b) else (a if a.route.is_empty() else b))
		var still = b if mover == a else a
		var d: Vector3 = (still.position - mover.position)
		d.y = 0.0
		var at: Vector3 = still.position - d.normalized() * gap
		if not _is_tf(mover):
			chat["restore"] = {"who": mover, "home": mover.home, "roam": mover.roam, "route": mover.route.duplicate()}
			mover.walk_to(at, main._find_path(mover.position, at))
		else:
			main.townsfolk._go(mover, at)
			mover.state = "chat"
		chat["mover"] = mover
	else:
		_start_talking()


func _start_talking() -> void:
	var a = chat["a"]
	var b = chat["b"]
	chat["state"] = "talking"
	chat["next"] = 0.0
	if _is_tf(a):
		a.state = "chat"
	if _is_tf(b):
		b.state = "chat"
	a.face_point(b.position, 99.0)
	b.face_point(a.position, 99.0)
	chat["icons"] = [add_icon(a), add_icon(b)]


func _step_chat(delta: float) -> void:
	var a = chat["a"]
	var b = chat["b"]
	if not is_instance_valid(a) or not is_instance_valid(b) or main.title_on or main.story.is_playing() \
			or not a.visible or not b.visible or _taken(a) or _taken(b) \
			or main.player.position.distance_to(a.position) > float(data.get("hear_range", 16.0)) + 18.0:
		_end_chat()
		return
	for n in [a, b]: # something else took them (a clock jump, the café): the chat is off
		if _is_tf(n) and n.state != "chat" and (chat["state"] == "talking" or n == chat.get("mover")):
			_end_chat()
			return
	if chat["state"] == "meeting":
		var mover = chat.get("mover")
		var other = chat["b"] if mover == chat["a"] else chat["a"]
		if mover != null and mover.position.distance_to(other.position) < _gap() + 0.5:
			_start_talking()
		elif Time.get_ticks_msec() > float(chat["walk_until"]) or (mover != null and _is_tf(mover) and not main.townsfolk.should_be_out(mover)):
			_end_chat()
		return
	if Time.get_ticks_msec() < float(chat["next"]):
		return
	var lines: Array = chat["lines"]
	var i: int = chat["i"]
	if i >= lines.size():
		_end_chat()
		return
	var speaker = a if i % 2 == 0 else b
	var listener = b if speaker == a else a
	_clear_bubbles()
	var text := str(lines[i]).format({"a": _name(a), "b": _name(b)})
	_bubble(speaker, text)
	speaker.talk(2.0)
	speaker.face_point(listener.position, 99.0)
	listener.face_point(speaker.position, 99.0)
	var secs := float(data.get("line_secs", 3.4)) + text.length() * 0.035
	chat["next"] = Time.get_ticks_msec() + secs * 1000.0
	chat["i"] = i + 1


func _taken(n) -> bool:
	# Nora's started talking to one of them, or a routine has taken them
	return n.anim_override != "" or (main.events != null and main.events.holds(n.vid))


func _name(n) -> String:
	return str(n.title) if n.title != "" else str(n.vid)


func _bubble(who, text: String) -> void:
	var label := Label3D.new()
	label.name = "GossipBubble"
	label.text = text
	label.font_size = 44
	label.pixel_size = 0.0045
	label.outline_size = 12
	label.width = 520.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	WorldLabel.tame(label, 3.0)
	label.modulate = Color(1.0, 0.97, 0.88)
	label.position = Vector3(0, 3.0 + (0.12 if who.tag != null else 0.0), 0) # over the talk icon
	who.add_child(label)
	chat["bubbles"].append(label)
	label.visible = main.player.position.distance_to(who.position) <= float(data.get("hear_range", 16.0))


func _clear_bubbles() -> void:
	for l in chat.get("bubbles", []):
		if is_instance_valid(l):
			l.queue_free()
	chat["bubbles"] = []


func _end_chat() -> void:
	_clear_bubbles()
	for ic in chat.get("icons", []):
		if is_instance_valid(ic):
			ic.queue_free()
	var rs: Dictionary = chat.get("restore", {})
	if not rs.is_empty() and is_instance_valid(rs["who"]):
		var rv = rs["who"]
		rv.walk_to(rs["home"], main._find_path(rv.position, rs["home"]))
		rv.roam = rs["roam"]
		rv.route = rs["route"]
	for k in ["a", "b"]:
		var n = chat.get(k)
		if n != null and is_instance_valid(n):
			n.hold_time = 0.0
			n._look = null
			if _is_tf(n) and n.state == "chat":
				n.state = "idle"
				n.until = main.townsfolk.now_h() + 0.04
	chat = {}
	_schedule()


## For a story scene or anything else that takes everyone: drop the chat quietly.
func cancel() -> void:
	if not chat.is_empty():
		_end_chat()


## Nora has clicked on one of the two: they stop to talk to her.
func interrupt(v) -> void:
	if not chat.is_empty() and (v == chat.get("a") or v == chat.get("b")):
		_end_chat()
