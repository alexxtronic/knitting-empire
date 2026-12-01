extends Node
## Challenges, not locks (Alex, 2026-12-01: "every area should be accessible to Nora but some present
## challenges. For example, the winter area ... makes her cold quickly so she needs a higher quality
## sweater to explore"). Nothing on the map is shut by an item or a wall of water; these make the far
## places cost something instead:
##
## - Wading: the swamp's pools and the Deep Mire's moat (regions.water_depth()) are walked through.
##   In the water she is slow, it tires her and it chills her; Steve's waders take nearly all of
##   that away. On her horse the horse does the wading. Numbers: data/explore.json "wading".
## - Cold: a land with "cold" in data/regions.json (Frostfell Vale) and a hamlet with "cold" in
##   data/hamlets.json (Rimefall, measured from its node, so it follows the world editor) take
##   `cold` off her warmth's target, less `per_grade` for each grade of the sweater she wears above
##   the plainest (on top of what a sweater always gives, main.warmth_target()). There her warmth
##   also moves `rate` times as fast, and being cold costs `bite` times the energy. A bonfire still
##   warms her (bonfire.gd), so a night in the snow is a fire, a tent and a good sweater.
##
## main.warmth_target() asks drop(); everything else happens here each frame. Every line is a DRAFT.

const Data = preload("res://scripts/data.gd")

var main
var cfg := {}
var depth := 0.0 # how deep she stands in water now (metres)
var cold: Array = [0.0, "", 1.0, 1.0] # regions.cold_at()'s answer where she stands
var _told := {} # which toasts were shown, and the day


func setup(m) -> void:
	main = m
	name = "Hazards"
	cfg = Data.load_json("explore").get("wading", {})


## How cold `p` is for someone in a sweater of `grade`: [drop, the place's name, rate, bite].
func cold_at(p: Vector3, grade: int) -> Array:
	var out: Array = [0.0, "", 1.0, 1.0]
	if main.regions != null:
		out = main.regions.cold_at(p.x, p.z, grade)
	if main.hamlets != null:
		for h in main.hamlets.hamlets:
			var c: Variant = (h["cfg"] as Dictionary).get("cold", null)
			var n: Variant = h.get("node", null)
			if not (c is Dictionary) or not is_instance_valid(n):
				continue
			var d := Vector2(p.x - (n as Node3D).position.x, p.z - (n as Node3D).position.z).length()
			var r := float(c.get("radius", 20.0))
			var k := 1.0 - smoothstep(r, r + float(c.get("fade", 12.0)), d)
			if k <= 0.0:
				continue
			var drop := maxf(0.0, float(c.get("cold", 30.0)) - float(c.get("per_grade", 0.0)) * float(maxi(grade, 1) - 1)) * k
			if drop >= float(out[0]):
				out = [drop, str((h["cfg"] as Dictionary).get("name", "")) if k > 0.5 else str(out[1]),
					maxf(float(out[2]), lerpf(1.0, float(c.get("rate", 1.0)), k)), maxf(float(out[3]), lerpf(1.0, float(c.get("bite", 1.0)), k))]
	return out


## What the place she stands in takes off her warmth's target right now (main.warmth_target()).
func drop() -> float:
	if main == null or main.player == null:
		return 0.0
	var p: Vector3 = main.player.position
	var d := float(cold_at(p, Game.worn_quality)[0])
	if main.regions != null and not main.player.riding and not Game.has_item("waders"):
		d += float(cfg.get("cold", 14.0)) * clampf(main.regions.water_depth(p.x, p.z) / main.regions.MOAT_DEPTH, 0.0, 1.0)
	return d


func _once(id: String, text: String) -> void:
	if int(_told.get(id, -1)) == Game.day:
		return
	_told[id] = Game.day
	main.hud.show_toast(text)


func _process(delta: float) -> void:
	if main == null or main.player == null or main.regions == null:
		return
	var pl = main.player
	var p: Vector3 = pl.position
	var busy: bool = main.story != null and main.story.is_playing()
	# --- wading
	depth = main.regions.water_depth(p.x, p.z)
	var mult := 1.0
	if depth > 0.03:
		var k := clampf(depth / main.regions.MOAT_DEPTH, 0.0, 1.0)
		if pl.riding:
			mult = lerpf(1.0, float(cfg.get("horse_speed", 0.8)), k)
		elif Game.has_item("waders"):
			mult = lerpf(1.0, float(cfg.get("waders_speed", 0.9)), k)
		else:
			mult = lerpf(1.0, float(cfg.get("speed", 0.45)), k)
			if Game.time_running and pl.speed > 0.1 and not busy:
				Game.energy = maxf(0.0, Game.energy - delta * float(cfg.get("energy_per_sec", 1.2)) * k)
			if not busy and k > 0.5:
				_once("wade", str(cfg.get("toast", "Wading. The water is slow going, and it tires and chills her.")))
	pl.wade_mult = move_toward(pl.wade_mult, mult, delta * 2.5)
	# --- the cold
	cold = cold_at(p, Game.worn_quality)
	Game.warmth_rate = float(cold[2])
	Game.cold_bite = float(cold[3])
	if busy or str(cold[1]) == "":
		return
	var by_fire: bool = main.bonfire != null and main.bonfire.warms(p)
	if Game.warmth_target < 25.0 and not by_fire:
		_once("cold_" + str(cold[1]), "%s is bitterly cold, and the sweater you have on won't keep it out for long. A better hand-knit, or a bonfire, will." % str(cold[1]))
		if Game.warmth < 25.0:
			_once("freeze", "You're freezing, and it's wearing you out. Head back down, light a bonfire, or come back in a warmer sweater.")
	else:
		_once("cold_" + str(cold[1]), "%s is bitterly cold, but you're dressed for it." % str(cold[1]))
