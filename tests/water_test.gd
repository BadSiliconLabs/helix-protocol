extends Node
## Water: swimming, wading, air, buoyancy, ooze dissolving, the lock dive.
## godot --headless res://tests/water_test.tscn
var fails := 0
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch6")
	await wait(1.5)
	G.god = true
	G.ai_off = true
	var lv: Level = G.level
	var p: Player = G.player
	check(lv.waters.size() == 1, "the river exists")
	# the river centre is deep, the bank is dry
	var mid := lv.cell_center(20, 39)
	check(mid.y < -2.0, "river bed is carved (%.2f)" % mid.y)
	check(lv.deep_water(Vector2i(20, 39)), "river centre is too deep to wade")
	check(not lv.deep_water(Vector2i(20, 30)), "the bank is dry")
	check(lv.nav_cells.has(Vector2i(20, 30)) and not lv.nav_cells.has(Vector2i(20, 39)), "walkers keep out of deep water")
	# drop the player into the river: swims, floats up to breathe
	p.global_position = mid + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	await wait(0.3)
	check(p.swimming, "swimming in deep water")
	check(p.under, "starts under water")
	var air0 := p.air
	await wait(3.0)
	check(not p.under and p.global_position.y > -2.2, "bobs up to the surface (y %.2f)" % p.global_position.y)
	check(p.air <= Player.AIR_MAX and air0 < Player.AIR_MAX, "air was used under water")
	# the current carries you downstream (west)
	var x0 := p.global_position.x
	await wait(2.0)
	check(p.global_position.x < x0 - 0.5, "the current drifts you west (%.2f)" % (p.global_position.x - x0))
	# dive: hold crouch
	Input.action_press("crouch")
	await wait(1.5)
	Input.action_release("crouch")
	check(p.under, "crouch dives")
	# drowning
	G.god = false
	p.health = 100.0
	p.air = 0.5
	Input.action_press("crouch")
	await wait(2.6)
	Input.action_release("crouch")
	check(p.health < 100.0, "drowning hurts (%.0f)" % p.health)
	G.god = true
	p.health = 100.0
	# wading at the edge is slower but walking
	var bank := lv.cell_center(20, 34)
	var wt: Water = lv.water_at(bank)
	print("bank h %.2f" % bank.y)
	# buoyancy: a crate floats, a pipe sinks
	var crate := Prop.new()
	G.main.world.add_child(crate)
	crate.setup("crate", mid + Vector3(0, 0.5, 0))
	var pipe := Prop.new()
	G.main.world.add_child(pipe)
	pipe.setup("pipe", mid + Vector3(2, 0.5, 0))
	await wait(4.0)
	check(crate.global_position.y > -1.0, "a crate floats (%.2f)" % crate.global_position.y)
	check(pipe.global_position.y < -1.5, "a pipe sinks (%.2f)" % pipe.global_position.y)
	# an ooze in deep water dissolves until its brain is exposed
	var oz := Ooze.new()
	G.main.world.add_child(oz)
	oz.setup("ooze", lv.cell_center(30, 41) + Vector3(0, 0.5, 0))
	await wait(4.5)
	check(oz.body_hp < oz.body_max * 0.5 or oz.exposed_t > 0.0, "an ooze dissolves in the river (%.0f / %.0f)" % [oz.body_hp, oz.body_max])
	# the lock: the cradle at the bottom holds a cell that floats when pulled
	var cradle: Socket = null
	for n in get_tree().get_nodes_in_group("fixtures"):
		if n is Socket and (n as Socket).id == "cradle":
			cradle = n
	check(cradle != null and cradle.holds != null, "the lock cradle holds a cell")
	if cradle and cradle.holds:
		check(cradle.global_position.y < -3.0, "the cradle is on the lock floor (%.2f)" % cradle.global_position.y)
		var cell: Prop = cradle.holds
		cell.freeze = false
		cell.global_position += Vector3(0, 1.3, 0)
		await wait(4.0)
		check(cell.global_position.y > -1.2, "the cell floats up (%.2f)" % cell.global_position.y)
	# climbing out of the flooded lock: swim at the wall, pull up onto the rim
	var lp := lv.cell_center(47, 23)
	p.global_position = Vector3(lp.x, -2.2, lp.z)
	p.velocity = Vector3.ZERO
	p.yaw = -PI * 0.5
	p.pitch = 0.0
	p.rotation.y = p.yaw
	p.head.rotation.x = 0.0
	await wait(1.5)
	Input.action_press("move_forward")
	var t := 0.0
	while t < 6.0 and p.global_position.y < -0.3:
		await wait(0.25)
		t += 0.25
	Input.action_release("move_forward")
	await wait(0.6)
	check(p.global_position.y > -0.3 and not p.swimming, "climbs out of the lock onto the rim (y %.2f after %.1f s)" % [p.global_position.y, t])
	print("FAILURES: %d" % fails)
	get_tree().quit()
