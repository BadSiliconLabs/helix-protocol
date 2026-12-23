extends Node
## Transition animations + leaf-card trees. godot --resolution 1600x720 res://tests/anim2_shots.tscn -- <out>
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func view(from: Vector3, at: Vector3) -> void:
	var p: Player = G.player
	p.global_position = from
	var d := at - (from + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func mk(k: String, c: Vector2i, yaw := 0.0) -> Enemy:
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup(k, G.level.cell_center(c.x, c.y))
	e.model.rotation.y = yaw
	e.hp = 900.0
	return e
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch4")
	await wait(1.0)
	G.god = true
	G.hud.visible = false
	for e in G.enemies.duplicate():
		e.queue_free()
	await wait(0.2)
	var p: Player = G.player
	p.vm.visible = false
	# --- falling over (AI off so nothing else moves)
	G.ai_off = false
	var w := mk("warden", Vector2i(30, 44), PI * 0.5)
	await wait(0.3)
	view(G.level.cell_center(30, 44) + Vector3(-3.2, 0, 1.0), w.global_position + Vector3(0, 0.8, 0))
	G.ghost = true
	w.go_down()
	for i in 4:
		await wait([0.12, 0.2, 0.2, 0.5][i])
		p.vm.visible = false
		await snap("a_fall%d" % i)
	# --- crawling away from a visible threat (the player, not a ghost)
	G.ghost = false
	w.threat = p
	w.conscious = true
	w.crawl_left = 6.0
	w.traits["toughness"] = 1.0
	await wait(1.4)
	await snap("a_crawl")
	# --- dragged by a teammate
	var h := mk("warden", Vector2i(33, 44), PI * 0.5)
	await wait(0.2)
	w.state = "downed"
	w.start_drag(h)
	await wait(0.6)
	view(h.global_position + Vector3(-2.5, 0, 2.5), w.global_position + Vector3(0, 0.6, 0))
	await wait(0.2)
	await snap("a_dragged")
	w.queue_free()
	h.queue_free()
	# --- pinned to the camp's south wall by the arm: struggling, then limp
	var pw := mk("warden", Vector2i(26, 49), 0.0)
	await wait(0.3)
	pw.traits["toughness"] = 0.5
	var sp := Prop.new()
	G.main.world.add_child(sp)
	var at := pw.global_position + Vector3(0.3, 1.3, -2.2)
	sp.setup("pipe", at)
	await get_tree().physics_frame
	sp.global_position = at
	sp.launch_spear(Vector3(0, 0, 1), 45.0)
	await wait(1.0)
	pw.armed = false
	view(pw.global_position + Vector3(0.5, -0.1, -3.2), pw.global_position + Vector3(0, 1.0, 0))
	await wait(0.4)
	await snap("a_pinned")
	pw.conscious = false
	await wait(1.5)
	await snap("a_pinned_limp")
	# --- freed by a helper: getting up
	pw.conscious = true
	pw.unpin(true)
	await wait(0.35)
	await snap("a_getup")
	# --- the woods (leaf cards)
	G.ghost = true
	view(G.level.cell_center(72, 21) + Vector3(0, 0.5, 0), G.level.cell_center(84, 12) + Vector3(0, 3.0, 0))
	await wait(0.5)
	await snap("a_trees")
	view(G.level.cell_center(78, 20) + Vector3(0, 1.0, 0), G.level.cell_center(80, 17) + Vector3(0, 4.0, 0))
	await wait(0.3)
	await snap("a_trees2")
	get_tree().quit()
