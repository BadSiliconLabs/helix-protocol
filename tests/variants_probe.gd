extends Node
## New enemy types in the sandbox: logs + screenshots. godot --resolution 1400x700 res://tests/variants_probe.tscn -- <out>
var out := "user://shots"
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
	G.main.start_game("sandbox")
	await wait(3.5)
	G.god = true
	G.hud.visible = false
	var p: Player = G.player
	var lv: Level = G.level
	var es := {}
	var i := 0
	for k in ["brute", "crawler", "shield", "marksman"]:
		var e := Enemy.new()
		G.main.world.add_child(e)
		e.setup(k, lv.cell_center(7 + i * 4, 7))
		es[k] = e
		i += 1
	p.global_position = lv.cell_center(12, 2)
	p.yaw = PI
	p.rotation.y = PI
	p.pitch = -0.12
	G.ai_off = true
	await wait(0.4)
	p.vm.visible = false
	await snap("v1_lineup")
	print("HP brute %d crawler %d shield %d marksman %d | brute scale %.2f crawler crawling %s shield %s" % [es.brute.hp, es.crawler.hp, es.shield.hp, es.marksman.hp, es.brute.bs, es.crawler.crawling, es.shield.has_shield])
	# shield blocks a bullet from the front, not from behind
	var sh: Enemy = es.shield
	sh.model.rotation.y = 0.0
	var front_dir: Vector3 = sh.model.global_transform.basis.z
	print("SHIELD front blocks=%s back blocks=%s" % [sh.shield_blocks(sh.global_position + Vector3(0, 1.0, 0), front_dir), sh.shield_blocks(sh.global_position + Vector3(0, 1.0, 0), -front_dir)])
	var pr: Prop = sh.rip_shield()
	print("RIP shield prop=%s has_shield=%s" % [pr != null and pr.kind == "shield", sh.has_shield])
	print("BRUTE absorbs first spear=%s second=%s" % [es.brute.absorb_pin(), es.brute.absorb_pin()])
	G.ai_off = false
	for e in es.values():
		e.alert()
	for t in 5:
		await wait(1.0)
		print("t=%d marksman goal=%s plan=%s aim=%.2f laser=%s | brute carrying=%s | crawler pos=%s" % [t, es.marksman.brain.goal_name, str(es.marksman.brain.plan.map(func(x): return x.name)), es.marksman.aim_t, es.marksman.laser.visible, es.brute.carried != null, str(es.crawler.global_position.snapped(Vector3.ONE * 0.1))])
		if t == 2:
			p.vm.visible = false
			await snap("v2_action")
	get_tree().quit()
