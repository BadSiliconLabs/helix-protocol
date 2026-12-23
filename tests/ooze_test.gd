extends Node
## The Ooze. godot [--headless] res://tests/ooze_test.tscn -- <out>
var fails := 0
var out := ""
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else ""
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.0)
	G.god = true
	G.ghost = true
	G.hud.visible = false
	var lv: Level = G.level
	var o := Ooze.new()
	G.main.world.add_child(o)
	o.setup("ooze", lv.cell_center(12, 8))
	await wait(0.5)
	var p: Player = G.player
	p.vm.visible = false
	p.global_position = lv.cell_center(12, 11)
	p.yaw = 0.0
	p.rotation.y = 0.0
	p.head.rotation.x = -0.2
	await wait(0.4)
	p.vm.visible = false
	await snap("o1_idle")
	# a shot through the body that misses the brain: no core damage
	var c := o.core_world()
	var core0 := o.core_hp
	o.take_damage(20.0, c + Vector3(0.6, 0.0, 0.5), Vector3(0, 0, -1))
	ok(o.core_hp == core0 and o.body_hp < o.body_max, "a shot that misses the brain only splashes the body")
	o.take_damage(20.0, c + Vector3(0.0, 0.0, 0.7), Vector3(0, 0, -1))
	ok(o.core_hp < core0, "a shot through the brain hurts the core (%.0f -> %.0f)" % [core0, o.core_hp])
	# batter the body: the core is exposed
	for i in 12:
		if o.exposed_t > 0.0:
			break
		o.take_damage(20.0, c + Vector3(0.6, 0.3, 0.5), Vector3(0, 0, -1))
	ok(o.exposed_t > 0.0, "battering the body exposes the core")
	o.core_hp = o.core_max
	await wait(0.3)
	await snap("o2_exposed")
	# a blast splits it
	var n0 := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive and e.kind == "ooze").size()
	o.exposed_t = 0.0
	o.take_damage(70.0, o.global_position + Vector3(0.6, 0.2, 0.8), Vector3(0, 0, -1))
	await wait(0.6)
	var n1 := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive and e.kind == "ooze").size()
	ok(n1 == n0 + 2, "a big blast splits it (%d -> %d)" % [n0, n1])
	await snap("o3_split")
	# it fights a husk
	var h := Enemy.new()
	G.main.world.add_child(h)
	h.setup("husk", lv.cell_center(12, 5))
	h.hp = 400
	o.alert()
	var hp0 := h.hp
	for i in 60:
		await wait(0.1)
		if o.pod_t > 0.0:
			await snap("o4_lash")
	ok(h.hp < hp0 or not h.alive, "the ooze attacks a husk (hp %.0f -> %.0f)" % [hp0, h.hp])
	# --- interactions (a fresh one, held in place)
	G.ai_off = true
	var o2 := Ooze.new()
	G.main.world.add_child(o2)
	o2.setup("ooze", lv.cell_center(16, 8))
	await wait(0.3)
	# a thrown crate is swallowed, then spat back out
	var cr := Prop.new()
	G.main.world.add_child(cr)
	cr.setup("block", o2.center() + Vector3(0, 0, 2.0))
	await get_tree().physics_frame
	cr.global_position = o2.center() + Vector3(0, 0, 0.3)
	cr.linear_velocity = Vector3(0, 0, -6)
	await wait(0.5)
	ok(o2.swallowed.size() == 1, "a thrown block sinks into the jelly")
	await snap("o5_swallowed")
	G.ai_off = false
	o2.threat = G.player
	G.ghost = false
	await wait(3.5)
	ok(o2.spat >= 1, "...and gets spat back out (%d)" % o2.spat)
	G.ghost = true
	G.ai_off = true
	# paint dyes it
	var can := Prop.new()
	G.main.world.add_child(can)
	can.setup("can", o2.center())
	await get_tree().physics_frame
	can.global_position = o2.center()
	await wait(0.5)
	ok(o2.dye_t > 0.0, "a paint can bursts inside it and dyes it")
	await snap("o6_painted")
	# rip the exposed brain out with the tether
	o2.exposed_t = 3.0
	p.global_position = o2.global_position + Vector3(0, 0, 3.5)
	p.yaw = 0.0
	p.rotation.y = 0.0
	var d := o2.core_world() - p.cam.global_position
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.head.rotation.x = p.pitch
	p.cur = ""
	p._select("tether")
	await wait(0.3)
	p._tether_grab()
	await wait(0.3)
	ok(not o2.alive and p.held_body != null and (p.held_body as Prop).kind == "brain", "the tether rips an exposed brain out")
	# a grenade inside one goes off in the brain
	var o3 := Ooze.new()
	G.main.world.add_child(o3)
	o3.setup("ooze", lv.cell_center(8, 8))
	await wait(0.3)
	G.main.explode(o3.center(), 4.0, 60.0)
	await wait(0.2)
	ok(not o3.alive, "a blast inside the jelly kills it")
	G.ai_off = false
	# kill: through the brain
	for e in G.enemies.duplicate():
		if is_instance_valid(e) and e is Ooze and e.alive:
			var cc: Vector3 = e.core_world()
			for i in 10:
				if e.alive:
					e.take_damage(25.0, cc + Vector3(0, 0, 0.6), Vector3(0, 0, -1))
	await wait(2.0)
	ok(G.enemies.filter(func(e): return is_instance_valid(e) and e is Ooze and e.alive).is_empty(), "shooting the brains kills them, they melt away")
	# a colony: two Oozes side by side share one gel mass; apart, two
	var m1 := Ooze.new()
	G.main.world.add_child(m1)
	m1.setup("ooze", G.player.global_position + Vector3(6, 0, 0))
	var m2 := Ooze.new()
	G.main.world.add_child(m2)
	m2.setup("ooze", G.player.global_position + Vector3(7.4, 0, 0))
	G.ai_off = true
	await wait(0.3)
	ok(m1.cluster == m2.cluster, "two Oozes side by side are one shared gel mass")
	m2.global_position = G.player.global_position + Vector3(14, 0, 0)
	await wait(0.2)
	ok(m1.cluster != m2.cluster, "...and separate again when they part")
	# you wade into the jelly: slowed and burned, not blocked
	G.ghost = false
	G.god = false
	p.health = 100.0
	p.global_position = m1.global_position + Vector3(-3, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.yaw = -PI * 0.5
	p.rotation.y = p.yaw
	Input.action_press("move_forward")
	var inside := false
	var slowed := false
	var tt := 0.0
	while tt < 3.0:
		await wait(0.1)
		tt += 0.1
		slowed = slowed or p.in_gel
		var hd := Vector2(p.global_position.x - m1.global_position.x, p.global_position.z - m1.global_position.z).length()
		if hd < m1.radius * 0.6:
			inside = true
			break
	Input.action_release("move_forward")
	ok(inside, "you can walk right into an Ooze (it's jelly, not a wall)")
	G.ai_off = false
	await wait(1.2)
	ok(slowed and p.health < 100.0, "wading in it slows you and burns (%.0f hp)" % p.health)
	G.god = true
	p.global_position = m1.global_position + Vector3(-6, 0, 0)
	# death: the brain bursts, the jelly slumps into a puddle and soaks away
	m1._die(Vector3.UP, 100.0)
	await wait(0.6)
	ok(is_instance_valid(m1) and not m1.core.visible, "the brain bursts")
	await wait(3.0)
	ok(not is_instance_valid(m1), "the puddle soaks away")
	# badly hurt, it buds off a smaller one
	var mm: Ooze = m2
	if is_instance_valid(mm):
		mm.bud_cd = 0.0
		mm.body_hp = mm.body_max * 0.3
		for i in 30:
			if mm.bud != null or mm.bud_from != null:
				break
			mm.take_damage(1.0, mm.center() + Vector3(mm.radius * 0.75, 0.2, 0.0), Vector3(0, 0, -1))
		var bd: Ooze = mm.bud
		ok(bd != null and bd.bs < mm.bs, "a hurt Ooze buds off a smaller one")
		await wait(1.2)
		ok(bd != null and is_instance_valid(bd) and bd.alive and bd.bud_from == null, "the bud pinches off and goes its own way")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
