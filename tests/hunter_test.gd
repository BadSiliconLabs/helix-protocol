extends Node
## The Hunter and the Ooze variants. godot --headless res://tests/hunter_test.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch4")
	await wait(1.0)
	G.god = true
	G.ai_off = true
	for e in G.enemies.duplicate():
		e.queue_free()
	await wait(0.2)
	var lv: Level = G.level
	var h := Enemy.new()
	G.main.world.add_child(h)
	h.setup("hunter", lv.cell_center(31, 44))
	h.model.rotation.y = PI
	await wait(0.3)
	ok(h.plates == 3 and h.hp >= 300.0, "the Hunter: 3 armour plates, %.0f hp" % h.hp)
	var hp0 := h.hp
	for i in 10:
		h.take_damage(14.0, h.global_position + Vector3(0, 1.3, 0), Vector3(0, 0, -1))
	ok(hp0 - h.hp < 15.0, "bullets barely scratch the armour (%.0f -> %.0f)" % [hp0, h.hp])
	var p: Player = G.player
	p.cur = ""
	p._select("tether")
	await wait(0.4)
	for i in 3:
		p.global_position = h.global_position + Vector3(0, 0, 4.0)
		var d: Vector3 = h.plate_pos() - p.cam.global_position
		p.yaw = atan2(-d.x, -d.z)
		p.rotation.y = p.yaw
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		p.head.rotation.x = p.pitch
		await get_tree().physics_frame
		p.release_all()
		p._tether_grab()
		await wait(0.2)
	ok(h.plates == 0, "the tether tears all three plates off (%d left)" % h.plates)
	var hp1 := h.hp
	h.take_damage(30.0, h.global_position + Vector3(0, 1.3, 0), Vector3(0, 0, -1))
	ok(h.hp < hp1 - 25.0, "then it can be hurt")
	h.queue_free()
	# armoured ooze: bullets bounce, a heavy hit cracks, then it is an ooze
	var a := Ooze.new()
	G.main.world.add_child(a)
	a.setup("ooze_armor", lv.cell_center(30, 44))
	await wait(0.3)
	var c0 := a.core_hp
	a.take_damage(14.0, a.core_world() + Vector3(0, 0, 0.6), Vector3(0, 0, -1))
	ok(a.core_hp == c0 and a.shell_hp > 0.0, "bullets bounce off the crystal shell")
	for i in 4:
		a.take_damage(40.0, a.center() + Vector3(0.6, 0, 0.6), Vector3(0, 0, -1))
	ok(a.shell_hp <= 0.0 and a.crystals.is_empty(), "heavy hits shatter the shell")
	# spitter: lobs acid at the player
	G.ai_off = false
	var s := Ooze.new()
	G.main.world.add_child(s)
	s.setup("ooze_spit", lv.cell_center(30, 38))
	p.global_position = lv.cell_center(30, 43)
	var h0 := p.health
	s.alert()
	s.threat = p
	var globs := 0
	for i in 60:
		await wait(0.1)
		globs = maxi(globs, get_tree().get_nodes_in_group("globs").size())
	ok(globs > 0, "the spitter lobs acid")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
