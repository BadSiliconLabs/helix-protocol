extends Node
## Level select on a phone-sized screen: it fits, it scrolls by dragging,
## every level can be reached, a drag doesn't start a level, a tap does.
## godot --resolution 1560x720 res://tests/levels_scroll.tscn -- <out>
var fails := 0
var out := ""
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func touch(p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.position = p
	t.pressed = down
	Input.parse_input_event(t)
func drag(p: Vector2, rel: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.position = p
	d.relative = rel
	Input.parse_input_event(d)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else ""
	G.touch_mode = true
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(1.0)
	var m = G.main
	m._show_levels()
	await wait(0.4)
	var vs := get_viewport().get_visible_rect().size
	var lb: VBoxContainer = m.level_box
	var sc: ScrollContainer = m.level_scroll
	ok(lb.get_global_rect().end.y <= vs.y + 1.0, "the level menu fits the screen (%.0f <= %.0f)" % [lb.get_global_rect().end.y, vs.y])
	ok(sc.get_v_scroll_bar().max_value > sc.size.y, "the list is longer than its window, so it scrolls")
	await snap("l1_top")
	# drag up with a finger, starting on a level button
	var c := sc.get_global_rect().get_center()
	touch(c, true)
	for i in 30:
		drag(c - Vector2(0, i * 20), Vector2(0, -20))
		await get_tree().process_frame
	touch(c - Vector2(0, 600), false)
	await wait(0.3)
	ok(sc.scroll_vertical > 200, "dragging scrolls the list (%d)" % sc.scroll_vertical)
	ok(m.state == "menu", "a drag doesn't start a level")
	sc.scroll_vertical = 100000
	await wait(0.3)
	var last: Button = lb.find_child("level_" + Levels.ORDER[-1], true, false)
	var r := last.get_global_rect()
	ok(r.position.y >= sc.get_global_rect().position.y - 1.0 and r.end.y <= vs.y, "the last level is reachable on screen")
	await snap("l2_bottom")
	# a tap picks a level
	m.level_drag = 0.0
	last.pressed.emit()
	await wait(1.5)
	ok(m.state != "menu", "a tap starts the level")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
