extends Node
## Multiple spears / cutting a pinned limb free. godot --headless res://tests/multipin.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func spear(e: Enemy, h: float, side: float) -> Prop:
	var pipe := Prop.new()
	G.main.world.add_child(pipe)
	var at := e.global_position + Vector3(side * 0.3, h, 2.2)
	pipe.setup("pipe", at)
	await get_tree().physics_frame
	pipe.global_position = at
	pipe.launch_spear(Vector3(0, 0, -1), 45.0)
	return pipe
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(0.4)
	G.ai_off = true
	var lv: Level = G.level
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup("husk", lv.cell_center(12, 3))
	e.hp = 500.0
	e.model.rotation.y = 0.0
	await wait(0.2)
	# arm-height spears, one per side
	await spear(e, 1.25, 1.0)
	await wait(0.8)
	ok(e.state == "pinned", "first spear pins (limb %s)" % e.pin_limb)
	var hp0 := e.hp
	await spear(e, 1.25, -1.0)
	await wait(0.8)
	ok(e.hp < hp0, "a second spear hurts a pinned enemy (%.0f -> %.0f)" % [hp0, e.hp])
	ok(e.extra_pins.size() == 1, "...and pins another limb (%s)" % str(e.extra_pins.map(func(x): return x[1])))
	var first := e.pin_limb
	e.sever(first, Vector3.FORWARD, 2.0)
	ok(e.state == "pinned" and e.pin_limb != first, "cutting off the pinned limb: the other spear still holds (%s)" % e.pin_limb)
	e.sever(e.pin_limb, Vector3.FORWARD, 2.0)
	await wait(0.3)
	ok(e.state != "pinned", "cutting the last pinned limb frees it (%s)" % e.state)
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
