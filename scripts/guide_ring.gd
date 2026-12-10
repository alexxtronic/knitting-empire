extends Control
## The tutorial's pointer at the HUD: a pulsing gold ring round one Control and a small arrow bobbing
## beside it (onboarding.md section 8). It covers the screen, takes no mouse, and draws nothing when
## its target is gone or hidden. tutorial.gd sets `target` every frame from the step's "point".

var target: Control
var _t := 0.0
var pulse := 0.0 # seconds of a stronger pulse ("?" on the card)


func _init() -> void:
	name = "GuideRing"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 50


func _process(delta: float) -> void:
	_t += delta
	pulse = maxf(0.0, pulse - delta)
	queue_redraw()


## The ringed Control's rect on screen, or an empty one.
func rect() -> Rect2:
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		return Rect2()
	var r := target.get_global_rect()
	return r if r.size.x > 1.0 and r.size.y > 1.0 else Rect2()


func _draw() -> void:
	var r := rect()
	if r.size == Vector2.ZERO:
		return
	r = Rect2(r.position - get_global_rect().position, r.size)
	var s := 0.5 + 0.5 * sin(_t * 5.0)
	var grow := 5.0 + 4.0 * s + (6.0 * pulse)
	var col := Color(0.95, 0.80, 0.46, 0.65 + 0.35 * s)
	var g := r.grow(grow)
	draw_rect(g, Color(col, 0.10 + 0.08 * s), true)
	draw_rect(g, col, false, 3.0)
	draw_rect(g.grow(4.0), Color(col, 0.25), false, 2.0)
	# the arrow: above the target if there's room, else below, bobbing toward it
	var bob := 6.0 * sin(_t * 4.0)
	var c := Vector2(g.get_center().x, g.position.y)
	var dir := 1.0
	if c.y < 60.0:
		c = Vector2(g.get_center().x, g.end.y)
		dir = -1.0
	var tip := c - Vector2(0, dir * (8.0 - bob))
	var pts := PackedVector2Array([tip, tip + Vector2(-11, -dir * 16.0), tip + Vector2(11, -dir * 16.0)])
	draw_colored_polygon(pts, col)
	draw_rect(Rect2(tip.x - 4.0, tip.y - dir * 16.0 - (14.0 if dir > 0.0 else 0.0), 8.0, 14.0), col, true)
