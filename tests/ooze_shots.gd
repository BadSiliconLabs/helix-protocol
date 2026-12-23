extends Node
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch4")
	await wait(1.0)
	G.god = true
	G.ghost = true
	G.hud.visible = false
	for e in G.enemies.duplicate():
		e.queue_free()
	var base: Vector3 = G.level.cell_center(31, 41)
	var os: Array = []
	for i in 3:
		var o := Ooze.new()
		G.main.world.add_child(o)
		o.setup("ooze", base + Vector3(-2.6 + i * 2.6, 0, 0))
		os.append(o)
	await wait(0.4)
	os[1].exposed_t = 30.0
	os[1].body_hp = 0.0
	os[2].dye_with(Color(0.9, 0.2, 0.15))
	var p: Player = G.player
	p.vm.visible = false
	p.global_position = base + Vector3(0, 0.2, 4.2)
	p.yaw = 0.0
	p.rotation.y = 0.0
	p.head.rotation.x = -0.28
	await wait(0.8)
	p.vm.visible = false
	await snap("z1_oozes")
	p.global_position = base + Vector3(-2.6, 0.0, 2.0)
	p.head.rotation.x = -0.4
	os[0]._lash(G.player)
	await wait(0.25)
	await snap("z2_close")
	# spitter and armoured, and one crawling along (drops pinch off)
	var sp := Ooze.new()
	G.main.world.add_child(sp)
	sp.setup("ooze_spit", base + Vector3(-2.0, 0, -3.0))
	var ar := Ooze.new()
	G.main.world.add_child(ar)
	ar.setup("ooze_armor", base + Vector3(2.0, 0, -3.0))
	for o in os:
		o.queue_free()
	var mv := Ooze.new()
	G.main.world.add_child(mv)
	mv.setup("ooze_big", base + Vector3(0, 0, -1.0))
	p.global_position = base + Vector3(0, 0.2, 3.5)
	p.head.rotation.x = -0.3
	for i in 50:
		mv.velocity = Vector3(1.6, mv.velocity.y, 0)
		await get_tree().physics_frame
	await snap("z3_variants")
	get_tree().quit()
