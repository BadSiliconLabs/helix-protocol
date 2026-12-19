extends Node
## Touch input test: godot --headless res://tests/touch.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

## Tests use canvas coordinates; real devices send window pixels, so convert.
func win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	e.relative = get_tree().root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)

func frames(n: int) -> void:
	for k in n:
		await get_tree().physics_frame

func _ready() -> void:
	G.touch_mode = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await frames(10)
	G.main.start_game()
	await frames(10)
	for e in G.enemies:
		e.set_physics_process(false)
	var p: Player = G.player
	var tc: TouchControls = G.hud.touch
	var vs := get_viewport().get_visible_rect().size
	print("viewport ", vs, "  touch control size ", tc.size)
	# joystick: touch bottom-left, drag up (= forward)
	var start := p.global_position
	var o := Vector2(180, vs.y - 180)
	touch(0, o, true)
	await frames(2)
	for k in 10:
		drag(0, o + Vector2(0, -9.0 * (k + 1)), Vector2(0, -9))
		await frames(1)
	ok(tc.joy_id == 0, "joystick grabbed the touch")
	ok(p.touch_move.length() > 0.9, "joystick sets move vector %s" % p.touch_move)
	await frames(60)
	ok(p.global_position.distance_to(start) > 2.0, "player walked %.1f m" % p.global_position.distance_to(start))
	touch(0, o, false)
	await frames(2)
	ok(p.touch_move == Vector2.ZERO, "release stops movement")
	# look: drag on right side
	var yaw0 := p.yaw
	touch(1, Vector2(vs.x * 0.6, vs.y * 0.4), true)
	drag(1, Vector2(vs.x * 0.6 + 50, vs.y * 0.4), Vector2(50, 0))
	await frames(2)
	touch(1, Vector2(vs.x * 0.6 + 50, vs.y * 0.4), false)
	ok(p.yaw < yaw0, "look drag turns view")
	# fire button
	var mag: int = p.weapons["pistol"].mag
	touch(2, Vector2(vs.x - 160, vs.y - 170), true)
	await frames(30)
	touch(2, Vector2(vs.x - 160, vs.y - 170), false)
	ok(p.weapons["pistol"].mag < mag, "fire button shoots")
	# joystick + fire at the same time (multitouch)
	start = p.global_position
	touch(0, o, true)
	drag(0, o + Vector2(90, 0), Vector2(90, 0))
	touch(1, Vector2(vs.x - 160, vs.y - 170), true)
	await frames(40)
	ok(p.touch_fire and p.touch_move.length() > 0.9, "move + fire together")
	ok(p.global_position.distance_to(start) > 1.0, "strafed while firing")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
