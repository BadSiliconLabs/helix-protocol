extends Node
## Desktop controls + paint cans: godot --headless res://tests/desktop.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
	await get_tree().physics_frame

func wheel(up: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
	await get_tree().physics_frame

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.touch_mode = false
	G.main.start_game("sandbox")
	await wait(0.5)
	var p: Player = G.player
	p.switch_t = 0.0
	ok(p.inv.size() >= 4, "sandbox gives 4 weapons (%s)" % str(p.inv))
	# number keys pick weapons
	var W := Player.ORDER
	await key(KEY_3)
	await wait(0.4)
	ok(p.cur == W[2], "key 3 selects weapon 3 (%s)" % p.cur)
	await key(KEY_1)
	await wait(0.4)
	ok(p.cur == W[0], "key 1 selects weapon 1")
	# wheel with nothing held: up = next weapon, down = previous, wraps
	await wheel(true)
	await wait(0.4)
	ok(p.cur == W[1], "wheel up -> next weapon (%s)" % p.cur)
	await wheel(false)
	await wait(0.4)
	ok(p.cur == W[0], "wheel down -> previous weapon (%s)" % p.cur)
	await wheel(false)
	await wait(0.4)
	ok(p.cur == W[3], "wheel down from weapon 1 wraps to weapon 4 (%s)" % p.cur)
	# Q always switches weapons
	await key(KEY_Q)
	await wait(0.4)
	ok(p.cur == W[0], "Q -> next weapon (%s)" % p.cur)
	# with the tether out and 2+ things held, the wheel cycles the orbit
	p._select("tether")
	await wait(0.5)
	var fw := -p.global_transform.basis.z
	var held_things: Array = []
	for k in 2:
		var pr := Prop.new()
		G.main.world.add_child(pr)
		pr.setup("block", p.global_position + fw * 1.5 + Vector3(0, 0.5 + k * 0.3, 0))
		held_things.append(pr)
	await get_tree().physics_frame
	p._take(held_things[0], true)
	p._take(held_things[1], true)
	await wait(0.3)
	var front := p.held_body
	await wheel(true)
	await wait(0.2)
	ok(p.cur == "tether" and p.held_body != front and p.held_count() == 2, "tether + 2 held: the wheel cycles the orbit, not weapons")
	p.release_all()
	for pr in held_things:
		pr.queue_free()
	p._select("pistol")
	await wait(0.4)
	# ctrl crouches, doesn't fire
	var mag: int = p.weapons[p.cur].mag
	Input.action_press("crouch")
	await wait(0.6)
	ok(p.crouching and p.head.position.y < 1.1, "ctrl crouches (eye %.2f)" % p.head.position.y)
	ok(int(p.weapons[p.cur].mag) == mag, "ctrl doesn't fire")
	Input.action_release("crouch")
	await wait(0.6)
	ok(not p.crouching and p.head.position.y > 1.5, "standing back up")
	# tab toggles the inventory
	await key(KEY_TAB)
	await wait(0.1)
	ok(G.hud.inventory_open(), "tab opens the inventory")
	await key(KEY_TAB)
	await wait(0.1)
	ok(not G.hud.inventory_open(), "tab closes it again")
	# paint cans
	var fwd := -p.global_transform.basis.z
	var c := p.global_position + fwd * 3.0
	G.main.spawn_thing("can", c, 0.0)
	G.main.spawn_thing("can", c + p.global_transform.basis.x * 1.2, 0.0)
	await wait(0.5)
	var cans: Array = get_tree().get_nodes_in_group("props").filter(func(x): return x.kind == "can" and x.global_position.distance_to(c) < 2.0)
	ok(cans.size() == 2, "two cans spawned")
	var a: Prop = cans[0]
	var b: Prop = cans[1]
	var before: int = G.fx.splats.filter(func(x): return x.visible).size()
	a.take_damage(12.0, a.global_position + Vector3(0, 0.05, 0) - fwd * 0.12, fwd)
	ok(not a.dead and a.leaks.size() == 1, "a bullet punctures a can (leaks %d)" % a.leaks.size())
	await wait(2.0)
	ok(a.paint < 1.0 and a.puddle != null and a.puddle_size > 0.3, "it leaks into a growing puddle (paint %.2f, puddle %.2f)" % [a.paint, a.puddle_size])
	b.global_position = p.global_position + Vector3(0, 1.0, 0) + fwd * 1.0
	b.linear_velocity = fwd * 14.0
	b.sleeping = false
	await wait(1.0)
	ok(not is_instance_valid(b) or b.dead, "a thrown can bursts on impact")
	var after: int = G.fx.splats.filter(func(x): return x.visible).size()
	ok(after >= before + 3, "the burst splashes paint around (%d -> %d splats)" % [before, after])
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
