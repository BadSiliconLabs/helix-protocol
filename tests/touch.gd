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
	touch(0, o, false)
	touch(1, Vector2(vs.x - 160, vs.y - 170), false)
	await frames(5)
	# left-hand fire button (+ releasing one fire touch keeps the other firing)
	var mag2: int = p.weapons["pistol"].mag
	touch(3, Vector2(120, vs.y - 360), true)
	await frames(2)
	ok(p.touch_fire, "left fire button pressed")
	touch(4, Vector2(vs.x - 160, vs.y - 170), true)
	touch(4, Vector2(vs.x - 160, vs.y - 170), false)
	await frames(2)
	ok(p.touch_fire, "still firing after other fire touch released")
	await frames(30)
	touch(3, Vector2(120, vs.y - 360), false)
	await frames(2)
	ok(not p.touch_fire, "left fire release stops firing")
	ok(p.weapons["pistol"].mag < mag2 or p.reloading > 0.0, "left fire button shoots")
	ok(tc.joy_id == -1, "left fire button does not grab the joystick")
	# restart button: one tap arms, second tap restarts
	var old_player = G.player
	touch(5, Vector2(vs.x - 135, 50), true)
	touch(5, Vector2(vs.x - 135, 50), false)
	await frames(5)
	ok(G.player == old_player and tc.restart_armed > 0.0, "first restart tap only arms")
	touch(5, Vector2(vs.x - 135, 50), true)
	touch(5, Vector2(vs.x - 135, 50), false)
	await frames(10)
	ok(G.player != old_player and G.main.state == "play", "second restart tap restarts")
	# pause menu buttons respond to a finger
	p = G.player
	tc = G.hud.touch
	touch(0, Vector2(vs.x - 50, 50), true)
	touch(0, Vector2(vs.x - 50, 50), false)
	await frames(5)
	ok(get_tree().paused, "pause button pauses")
	var resume: Button = G.main.pause_box.get_child(0)
	var rc := resume.get_global_rect().get_center()
	touch(0, rc, true)
	await frames(2)
	touch(0, rc, false)
	await frames(5)
	ok(not get_tree().paused, "RESUME tapped with a finger")
	# death screen restart responds to a finger
	p.take_damage(999.0, p.global_position)
	await get_tree().create_timer(2.3).timeout
	var vb: VBoxContainer = G.hud.overlay.get_child(1)
	var rb: Button = vb.get_child(3)
	ok(rb.text == "RESPAWN AT CHECKPOINT", "death screen offers checkpoint respawn")
	await frames(3)
	var vrect := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var all_on := true
	for bi in range(3, vb.get_child_count()):
		var r2: Rect2 = (vb.get_child(bi) as Control).get_global_rect()
		all_on = all_on and vrect.encloses(r2)
	ok(all_on, "every death-screen button is fully on screen")
	var dc := rb.get_global_rect().get_center()
	touch(0, dc, true)
	await frames(2)
	touch(0, dc, false)
	await frames(10)
	ok(G.main.state == "play" and G.alive_player(), "death-screen RESPAWN tapped with a finger")
	ok(G.hud.touch.visible and G.hud.overlay == null, "touch controls back after respawn")
	# NADE button throws a grenade
	p = G.player
	p.grenades = 2
	await frames(30)
	var nade_pos := Vector2(vs.x - 335, vs.y - 232)
	touch(6, nade_pos, true)
	touch(6, nade_pos, false)
	await frames(3)
	ok(p.grenades == 1, "NADE button throws a grenade")
	# button size setting scales the layout
	G.settings.ui = 1.3
	tc = G.hud.touch
	tc._layout()
	ok(is_equal_approx(float(tc.buttons["fire"][1]), 80.0 * 1.3), "button size setting scales buttons")
	G.settings.ui = 1.0
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
