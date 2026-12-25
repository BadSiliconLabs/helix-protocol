extends Node
## The scoped rifle and the Poly Haven models.
## godot --headless res://tests/rifle_test.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.0)
	G.god = true
	G.ai_off = true
	var lv: Level = G.level
	var p: Player = G.player
	for e in G.enemies.duplicate():
		e.queue_free()
	# props and pickups use the scans
	var poly := 0
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.kind in ["crate", "barrel", "cardboard"]:
			for c in pr.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).get_surface_override_material(0) != null:
					poly += 1
	ok(poly > 0, "props use the Poly Haven models (%d)" % poly)
	# the rifle: pick it up, scope in, one shot one kill
	p.give_item("rifle")
	await wait(0.2)
	p._select("rifle")
	await wait(0.4)
	ok(p.cur == "rifle", "the rifle is in hand (%s)" % p.cur)
	var base_fov := p.cam.fov
	p.touch_scope = true
	await wait(0.8)
	ok(p.scope_k > 0.95 and p.cam.fov < 20.0, "scoped in (fov %.1f -> %.1f)" % [base_fov, p.cam.fov])
	ok(not (p.vm_guns["rifle"] as Node3D).visible, "the gun is out of the way while scoped")
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup("warden", lv.cell_center(21, 2))
	p.global_position = lv.cell_center(10, 2) + Vector3(0, 0.1, 0)
	e.hp = 100.0
	await wait(0.3)
	var aim := e.global_position + Vector3(0, 1.1, 0) - p.cam.global_position
	p.yaw = atan2(-aim.x, -aim.z)
	p.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
	await wait(0.2)
	var o := p.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(o, o + (-p.cam.global_transform.basis.z) * 150.0, G.L_WORLD | G.L_ENEMY | G.L_OOZE | G.L_PROP | G.L_DEBRIS)
	var r: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	print("  ray hits %s at %s (enemy at %s, cam %s)" % [r.get("collider"), r.get("position"), e.global_position, o])
	p.touch_fire = true
	await wait(0.1)
	p.touch_fire = false
	await wait(0.4)
	ok(not e.alive, "one round drops a soldier down the hall (hp %.0f, state %s)" % [e.hp, e.state])
	ok(p.weapons["rifle"].mag == 4, "it took one round (%d left)" % p.weapons["rifle"].mag)
	p.touch_scope = false
	await wait(0.6)
	ok(p.scope_k < 0.05 and p.cam.fov > 50.0, "scoped out (fov %.1f)" % p.cam.fov)
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
