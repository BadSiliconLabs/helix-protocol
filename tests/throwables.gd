extends Node
## Natural spears, brute body-throwing, unpinned bodies not falling into walls.
## godot --headless res://tests/throwables.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func mk(k: String, c: Vector2i, yaw := 0.0) -> Enemy:
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup(k, G.level.cell_center(c.x, c.y))
	e.model.rotation.y = yaw
	return e
func pipe_at(p: Vector3) -> Prop:
	var pr := Prop.new()
	G.main.world.add_child(pr)
	pr.setup("pipe", p)
	await get_tree().physics_frame
	pr.global_position = p
	return pr
func body_in_wall(e: Enemy) -> bool:
	for y in [0.5, 1.0, 1.5]:
		var p: Vector3 = e.model.global_transform * Vector3(0, y, 0)
		if not G.level.walkable(G.level.world_to_cell(p)):
			return true
	return false
func _ready() -> void:
	seed(7)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch3")
	await wait(1.0)
	for e in G.enemies.duplicate():
		e.queue_free()
	for n in get_tree().get_nodes_in_group("props"):
		n.queue_free()
	await wait(0.2)
	G.ghost = true
	G.player.global_position = G.level.cell_center(30, 33)
	var lv: Level = G.level
	G.ai_off = true
	# --- 1. pinned to the pit's west wall, pipe pulled out: lies on the floor, not in the wall
	for yaw in [-PI * 0.5, PI * 0.5, 0.0]:
		var w := mk("warden", Vector2i(24, 30), yaw)
		w.hp = 500.0
		w.traits["toughness"] = 0.0
		await wait(0.2)
		var sp := await pipe_at(w.global_position + Vector3(2.2, 1.1, 0))
		sp.launch_spear(Vector3(-1, 0, 0), 45.0)
		await wait(1.0)
		var pinned := w.state == "pinned"
		sp.held = true
		await wait(0.6)
		ok(pinned and w.state == "downed" and not body_in_wall(w), "unpinned (facing %.1f): down on the floor, not in the wall (state %s, in wall %s)" % [yaw, w.state, body_in_wall(w)])
		w.queue_free()
		sp.queue_free()
		await wait(0.1)
	# --- 2. a pipe dropped from high up, end first, onto a soldier
	var w2 := mk("warden", Vector2i(30, 26))
	w2.hp = 500.0
	await wait(0.2)
	var dp := await pipe_at(w2.global_position + Vector3(0.1, 12.0, 0))
	dp.global_transform.basis = Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	dp.linear_velocity = Vector3.ZERO
	dp.angular_velocity = Vector3.ZERO
	await wait(2.0)
	ok(not w2.alive or w2.hp < 500.0, "dropped pipe impales (alive %s, hp %.0f, state %s)" % [w2.alive, w2.hp, w2.state])
	# a pipe dropped flat does not
	var w3 := mk("warden", Vector2i(34, 26))
	w3.hp = 500.0
	await wait(0.2)
	var fp := await pipe_at(w3.global_position + Vector3(0, 6.0, 0))
	await wait(2.0)
	ok(w3.state != "pinned", "flat-falling pipe doesn't pin (state %s)" % w3.state)
	# --- 3. a blast throws a pipe into a soldier
	var w4 := mk("warden", Vector2i(35, 23))
	w4.hp = 500.0
	await wait(0.2)
	var bp := await pipe_at(lv.cell_center(35, 26) + Vector3(0, 1.0, 0))
	bp.blast_spear(Vector3(0, 0, -1), 0.8)
	for i in 6:
		await wait(0.1)
	ok(w4.hp < 500.0 or not w4.alive, "blast-launched pipe skewers (hp %.0f, state %s)" % [w4.hp, w4.state])
	for x in [w2, w3, w4, dp, fp, bp]:
		if is_instance_valid(x):
			x.queue_free()
	await wait(0.2)
	# --- 4. a brute throws a downed soldier, then a corpse, at the others
	G.ai_off = false
	var br := mk("brute", Vector2i(35, 31), 0.0)
	var dn := mk("warden", Vector2i(36, 32))
	var dead := mk("warden", Vector2i(34, 32))
	var tgt := mk("warden", Vector2i(35, 24), PI)
	tgt.hp = 3000.0
	br.hp = 5000.0
	await wait(0.3)
	dn.hp = 300.0
	dn.go_down()
	dead.take_damage(999.0, dead.global_position + Vector3(0, 1, 0), Vector3.FORWARD)
	var seen := {}
	var hp0 := tgt.hp
	var closest := INF
	for i in 900:
		await get_tree().physics_frame
		if is_instance_valid(dn) and dn.alive:
			seen[dn.state] = true
		if is_instance_valid(dn) and dn.alive and dn.state == "thrown":
			closest = minf(closest, (dn.global_position + Vector3(0, 0.45, 0)).distance_to(tgt.global_position + Vector3(0, 0.9, 0)))
		if br.carry_body is Ragdoll:
			seen["corpse_lifted"] = true
		if is_instance_valid(dead.ragdoll) and dead.ragdoll.hurl_t > 0.0:
			seen["corpse_thrown"] = true
		if seen.has("corpse_thrown") and seen.has("thrown"):
			break
	await wait(1.5)
	ok(seen.has("carried") and seen.has("thrown"), "brute picks up and throws the downed soldier (%s)" % str(seen.keys()))
	ok(tgt.hp < hp0 or tgt.state != "normal", "thrown bodies hit the other soldier (hp %.0f -> %.0f, state %s)" % [hp0, tgt.hp, tgt.state])
	if is_instance_valid(dn) and dn.alive:
		ok(dn.state in ["downed", "dragged"] and not body_in_wall(dn), "thrown soldier lands downed (%s)" % dn.state)
	# --- 5. a corpse on its own
	for x in [br, dn, tgt]:
		if is_instance_valid(x):
			x.queue_free()
	await wait(0.3)
	var br2 := mk("brute", Vector2i(35, 31), 0.0)
	br2.hp = 5000.0
	var c2 := mk("warden", Vector2i(34, 32))
	var tg2 := mk("warden", Vector2i(35, 24), PI)
	tg2.hp = 3000.0
	await wait(0.3)
	c2.take_damage(999.0, c2.global_position + Vector3(0, 1, 0), Vector3.FORWARD)
	var lifted := false
	var thrown := false
	var held_rd: Ragdoll = null
	var hp2 := tg2.hp
	for i in 600:
		await get_tree().physics_frame
		if br2.carry_body is Ragdoll:
			lifted = true
			held_rd = br2.carry_body
		if held_rd and is_instance_valid(held_rd) and held_rd.hurl_t > 0.0:
			thrown = true
	ok(lifted and thrown, "brute picks up a soldier's corpse and throws it (lifted %s, thrown %s)" % [lifted, thrown])
	print("corpse target hp %.0f -> %.0f, state %s" % [hp2, tg2.hp, tg2.state])
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
