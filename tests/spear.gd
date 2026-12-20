extends Node
## Spears, view-aligned saws, tether equip: godot --headless res://tests/spear.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(0.5)
	G.ai_off = true
	var p: Player = G.player
	var lv: Level = G.level
	# --- objects from the inventory come out on the tether
	p._select("pistol")
	await wait(0.5)
	p.inv.append("obj:pipe")
	p.equip_slot(p.inv.size() - 1)
	await wait(0.4)
	ok(p.cur == "tether" and p.held_body is Prop and p.can_launch(), "inventory object comes out held by the tether (%s)" % p.cur)
	# held pipe points where you look
	p.pitch = -0.3
	await wait(0.6)
	var fwd := -p.cam.global_transform.basis.z
	var pz := -(p.held_body as Node3D).global_transform.basis.z
	ok(absf(pz.dot(fwd)) > 0.95, "held pipe points along the view (%.2f)" % absf(pz.dot(fwd)))
	p._stow()
	p.inv.erase("obj:pipe")
	# --- held saw stays square to the view
	var saw := Prop.new()
	G.main.world.add_child(saw)
	saw.setup("saw", p.global_position + fwd * 1.5)
	p._take(saw, true)
	p.pitch = -0.6
	await wait(0.8)
	var sy := saw.global_transform.basis.y
	ok(sy.dot(p.cam.global_transform.basis.y) > 0.95, "held sawblade tilts with the view (%.2f)" % sy.dot(p.cam.global_transform.basis.y))
	p._release_held(false)
	saw.queue_free()
	p.pitch = 0.0
	# --- a stored paint can keeps its colour and paint
	var pc := Prop.new()
	G.main.world.add_child(pc)
	pc.setup("can", p.global_position + fwd * 1.2)
	await get_tree().physics_frame
	pc.paint = 0.6
	var col0 := pc.paint_col
	ok(p.store_object(pc), "can stored")
	var cj := p.inv.size() - 1
	for k in 3:
		p.equip_slot(cj)
		await wait(0.3)
		var out: Prop = p.held_body
		ok(out != null and out.paint_col.to_html(false) == col0.to_html(false) and absf(out.paint - 0.6) < 0.02, "take-out %d: same colour and paint (%s, %.2f)" % [k + 1, out.paint_col.to_html(false) if out else "-", out.paint if out else -1.0])
		p._stow()
		await wait(0.1)
	p.inv.remove_at(cj)
	# --- picked up by hand, then switch to the tether: the tether shows up
	p._select("pistol")
	await wait(0.5)
	var bx := Prop.new()
	G.main.world.add_child(bx)
	bx.setup("cardboard", p.global_position + fwd * 1.5)
	await get_tree().physics_frame
	p._take(bx, false)
	await wait(0.2)
	ok(not p.vm.visible, "carrying by hand hides the gun")
	p._select("tether")
	await wait(0.4)
	ok(p.held_body == bx and p.vm.visible and p.can_launch(), "switching to the tether shows it and keeps the object, ready to launch")
	p._release_held(false)
	bx.queue_free()
	# --- dropping keeps the object's momentum
	var box := Prop.new()
	G.main.world.add_child(box)
	box.setup("cardboard", p.global_position + fwd * 1.5)
	await get_tree().physics_frame
	p._take(box, true)
	await wait(0.5)
	p.velocity = Vector3.ZERO
	box.linear_velocity = p.global_transform.basis.x * 6.0
	p._release_held(false)
	ok(box.linear_velocity.dot(p.global_transform.basis.x) > 5.0, "a dropped object keeps its momentum (%.1f m/s)" % box.linear_velocity.length())
	box.queue_free()
	# --- spear: warden in front of the north wall (row 1 cells, wall at z=0)
	var wall_cell := Vector2i(12, 1)
	var c := lv.cell_center(wall_cell.x, wall_cell.y + 2)
	var w := Enemy.new()
	G.main.world.add_child(w)
	w.setup("warden", c + Vector3(0, 0, -1.4))
	p.global_position = c + Vector3(0, 0, 4.0)
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.rotation.y = 0.0
	p.pitch = 0.0
	await wait(0.4)
	var pipe := Prop.new()
	G.main.world.add_child(pipe)
	pipe.setup("pipe", p.global_position + Vector3(0, 1.3, -1.6))
	await get_tree().physics_frame
	pipe.global_position = p.global_position + Vector3(0, 1.3, -1.6)
	pipe.launch_spear(Vector3(0, 0, -1), 30.0)
	await wait(1.2)
	ok(not w.alive, "a launched pipe kills the warden")
	ok(pipe.freeze, "the pipe nails into the wall")
	ok(pipe.pinned != null and is_instance_valid(pipe.pinned), "the body is skewered on it")
	if pipe.pinned:
		ok(pipe.pinned.global_position.distance_to(pipe.global_position) < 1.0, "the body hangs on the pipe (%.2f m)" % pipe.pinned.global_position.distance_to(pipe.global_position))
		ok(pipe.global_position.z < c.z - 2.0, "pinned against the wall, not dropped (z %.1f)" % pipe.global_position.z)
	# pulling it back out with the tether releases the body
	if pipe.pinned:
		var pin := pipe.pinned
		pipe.held = true
		await wait(0.1)
		ok(pipe.pinned == null and not pin.freeze, "grabbing the pipe frees the body")
		pipe.held = false
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
