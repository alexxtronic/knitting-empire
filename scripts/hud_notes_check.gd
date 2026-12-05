extends RefCounted
## Alex's play-test notes of 2026-12-03 on the HUD (run at the end of --only=hud): the Objectives
## banner never over Build & Buy's panel and cut to two lines with "…", the key guide bottom right
## (from Keys, with its Settings switch), the Horse button, the bag's hover text, and world labels
## depth-tested and gone close to the camera. Saves 46_banner_build.png and 46_hotkeys.png.

const Keys = preload("res://scripts/keybinds.gd")
const WorldLabel = preload("res://scripts/world_label.gd")
const LONG := "Next: Sell your sweater. Offer it to anyone in town: a red pin over someone's head means they want one today and will pay well, everyone else pays a little less. Or rent the market stall in the square after noon: buyers come to you there and offer more."


func run(m: Node) -> void:
	var hud = m.hud
	# --- the banner and Build & Buy's panel
	var goal0: String = hud.goal_text
	var was_build: bool = hud.catalog_panel.visible
	for size in [Vector2i(1280, 800), Vector2i(2560, 1440)]:
		var win: Window = m.get_window()
		var old: Vector2i = win.size
		if win.size != size and not DisplayServer.get_name() == "headless":
			win.size = size
			await m.get_tree().process_frame
			await m.get_tree().process_frame
		hud.set_goal(LONG)
		hud.set_build_mode(true)
		await m._wait(0.3)
		var gp: Rect2 = hud.goal_panel.get_global_rect()
		var cp: Rect2 = hud.catalog_panel.get_global_rect()
		var vw: float = hud.root.size.x
		m._check("banner at %.0f wide: %s never over Build & Buy's panel (banner %s, panel %s) and is at most two lines (%d), with an ellipsis for the rest" % [vw, "it's", str(gp), str(cp), hud.goal_label.get_visible_line_count()],
			hud.goal_panel.visible and not gp.intersects(cp) and hud.goal_label.get_visible_line_count() <= 2 and hud.goal_label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and gp.position.x >= 0.0)
		if size == Vector2i(1280, 800):
			await m._shot("46_banner_build.png")
		hud.set_build_mode(false)
		await m._wait(0.2)
		var gp2: Rect2 = hud.goal_panel.get_global_rect()
		m._check("banner at %.0f wide: back at the top centre once building is over (centre %.0f of %.0f), two lines at most (%d)" % [vw, gp2.get_center().x, vw * 0.5, hud.goal_label.get_visible_line_count()],
			absf(gp2.get_center().x - vw * 0.5) < 4.0 and hud.goal_label.get_visible_line_count() <= 2)
		if win.size != old and not DisplayServer.get_name() == "headless":
			win.size = old
			await m.get_tree().process_frame
	hud.set_goal(goal0)
	if was_build:
		hud.set_build_mode(true)

	# --- the key guide
	hud.hotkeys_on = true
	hud.set_horse(false)
	hud.refresh_hotkeys()
	var t: String = hud.hotkeys.text
	m._check("key guide: lists the main keys from Keys (%s) and no horse keys before she owns one" % t.replace("\n", " | "),
		hud.hotkeys.visible and t.contains("V  First person") and t.contains("B  Build") and t.contains("I  Bag") and t.contains("M  Map") and t.contains("O  Objectives") and t.contains("Tab  Play the dog") and t.contains("P  Photo") and not t.contains("Ride") and not t.contains("Whistle"))
	hud.set_horse(true)
	hud.refresh_hotkeys()
	m._check("key guide: Ride and Whistle appear once she has a horse (%s)" % hud.hotkeys.text.replace("\n", " | "),
		hud.hotkeys.text.contains("G  Ride") and hud.hotkeys.text.contains("J  Whistle"))
	Keys.bind("bag", KEY_K)
	hud.refresh_hotkeys()
	m._check("key guide: a rebound key shows where it went (K  Bag)", hud.hotkeys.text.contains("K  Bag") and not hud.hotkeys.text.contains("I  Bag"))
	Keys.reset()
	var gr: Rect2 = hud.hotkeys.get_global_rect()
	m._check("key guide: small and light (font %d, alpha %.2f), clear of the date chip %s and the hotbar %s (guide %s)" % [hud.hotkeys.get_theme_font_size("font_size"), hud.hotkeys.get_theme_color("font_color").a, str(hud.clock_label.get_global_rect()), str(hud.hotbar.get_global_rect()), str(gr)],
		hud.hotkeys.get_theme_font_size("font_size") <= 12 and hud.hotkeys.get_theme_color("font_color").a < 0.7
		and not gr.intersects(hud.clock_label.get_global_rect()) and not gr.intersects(hud.hotbar.get_global_rect()) and gr.end.x <= hud.root.size.x and gr.end.y <= hud.root.size.y)
	await m._shot("46_hotkeys.png")
	hud.set_option("hotkeys", false)
	m._check("key guide: Settings' switch turns it off (visible %s, switch %s) and back on" % [hud.hotkeys.visible, hud.hotkeys_check.button_pressed],
		not hud.hotkeys.visible and not hud.hotkeys_check.button_pressed)
	hud.set_option("hotkeys", true)
	m._check("key guide: back on (visible %s)" % hud.hotkeys.visible, hud.hotkeys.visible and hud.hotkeys_check.button_pressed)
	var was_open: bool = hud.catalog_panel.visible
	hud.set_build_mode(true)
	hud.refresh_hotkeys()
	m._check("key guide: hidden while Build & Buy's panel is up, so it can't cover it", not hud.hotkeys.visible)
	hud.set_build_mode(was_open)
	hud.refresh_hotkeys()

	# --- the Horse button
	var presses := [0]
	var cb := func(): presses[0] += 1
	hud.horse_pressed.connect(cb)
	hud.set_horse(false)
	var hidden: bool = not hud.horse_btn.visible
	hud.set_horse(true)
	var shown: bool = hud.horse_btn.visible and hud.horse_btn.get_parent() == hud.dog_btn.get_parent()
	hud.horse_btn.pressed.emit()
	hud.horse_pressed.disconnect(cb)
	m._check("Horse button: hidden before she owns a horse (%s), on the bar beside Dog once she does (%s), a press whistles (signal %d, main connected %s)" % [hidden, shown, presses[0], str(hud.horse_pressed.get_connections().size() >= 1)],
		hidden and shown and presses[0] == 1 and hud.horse_pressed.get_connections().size() >= 1)
	hud.set_horse(m.horse != null and m.horse.owned)

	# --- the bag's hover text
	var Slot = hud.Slot
	var missing := []
	for id in Slot.ITEM_INFO.keys() + Slot.extra.keys():
		var d: String = Slot.describe(str(id), 2)
		var parts := d.split("\n")
		if parts.size() < 2 or parts[1].strip_edges() == "" or d.contains("Something she carries"):
			missing.append(str(id))
	m._check("tooltips: every item in the bag (%d) says what it's for%s" % [Slot.ITEM_INFO.size() + Slot.extra.size(), "" if missing.is_empty() else ", missing " + str(missing)], missing.is_empty())
	var sl = hud.slot_btns[0]
	var keep_id: String = sl.id
	var keep_n: int = sl.n
	sl.show_item("sweater", 1, false, false)
	var tip: String = sl._get_tooltip(Vector2.ZERO)
	sl.show_item("hoe", 1, false, false)
	var tip_tool: String = sl._get_tooltip(Vector2.ZERO)
	sl.show_item("", 0, false, false)
	var tip_none: String = sl._get_tooltip(Vector2.ZERO)
	sl.show_item(keep_id, keep_n, false, false)
	m._check("tooltips: hovering a sweater names it and says how it sells; a tool says what a click does; an empty slot says nothing (%s / %s)" % [tip.replace("\n", " / "), tip_tool.replace("\n", " / ")],
		tip.begins_with("Sweater") and tip.contains("Sell it") and tip_tool.begins_with("Hoe") and tip_tool.contains("Till the land") and tip_none == "")

	# --- world labels: depth-tested, and gone right up against the camera
	var bad := []
	var seen := 0
	var stack: Array = [m.get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label3D:
			seen += 1
			var l: Label3D = n
			if l.no_depth_test:
				bad.append(str(l.get_path()))
		stack.append_array(n.get_children())
	m._check("world labels: none of the %d Label3D in the world is drawn through walls (no_depth_test)%s" % [seen, "" if bad.is_empty() else ": " + str(bad.slice(0, 6))], bad.is_empty())
	var v = m.villagers[0] if m.villagers.size() > 0 else null
	if v != null and v.tag != null:
		m._check("world labels: a name tag is depth-tested (%s) and fades out inside %.1f m of the camera (%.1f)" % [str(not v.tag.no_depth_test), WorldLabel.NEAR, v.tag.visibility_range_begin],
			not v.tag.no_depth_test and v.tag.visibility_range_begin >= 1.5 and v.tag.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF)
	var probe := Label3D.new()
	WorldLabel.tame(probe)
	m._check("world labels: WorldLabel.tame depth-tests and near-fades a label", not probe.no_depth_test and probe.visibility_range_begin == WorldLabel.NEAR)
	probe.free()
