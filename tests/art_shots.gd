extends Node
## Art showcase: godot res://tests/art_shots.tscn -- <out_dir>

var out := "user://shots"

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("saved ", n)

func look(p: Player, from: Vector3, at: Vector3) -> void:
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - (from + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	G.touch_mode = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	G.main.start_game("ch1")
	await wait(4.0)
	G.ai_off = true
	var p: Player = G.player
	var lv: Level = G.level
	var w: Enemy = null
	var h: Enemy = null
	for e in G.enemies:
		if e.kind == "warden" and w == null:
			w = e
		elif e.kind == "husk" and h == null:
			h = e
	# enemies posed in the warehouse light
	var c := lv.cell_center(26, 23)
	w.global_position = c + Vector3(-0.7, 0, 0)
	h.global_position = c + Vector3(0.9, 0, 0.2)
	w.model.rotation.y = 0.3
	h.model.rotation.y = -0.4
	await wait(0.4)
	look(p, c + Vector3(0, 0, 3.4), c + Vector3(0, 1.0, 0))
	await wait(0.6)
	await snap("a1_enemies")
	# start lab (cold), offices, warehouse wide, exit (red)
	look(p, lv.cell_center(2, 21), lv.cell_center(10, 24) + Vector3(0, 1.4, 0))
	await wait(0.5)
	await snap("a2_lab")
	look(p, lv.cell_center(21, 15), lv.cell_center(32, 25) + Vector3(0, 1.2, 0))
	await wait(0.5)
	await snap("a3_warehouse")
	look(p, lv.cell_center(42, 17), lv.cell_center(42, 23) + Vector3(0, 1.2, 0))
	await wait(0.5)
	await snap("a4_exit")
	# viewmodels
	p.give_all()
	look(p, lv.cell_center(23, 20), lv.cell_center(32, 20) + Vector3(0, 1.5, 0))
	for wn in ["pistol", "smg", "shotgun", "tether"]:
		p._select(wn)
		await wait(0.6)
		await snap("a5_vm_" + wn)
	get_tree().quit()
