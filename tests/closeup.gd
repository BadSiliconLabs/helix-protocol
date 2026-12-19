extends Node
## Close-up renders of the viewmodels and pickups: godot res://tests/closeup.tscn -- <out_dir>

var out := "user://shots"

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("saved ", n)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	G.main.start_game()
	await wait(0.5)
	for e in G.enemies:
		e.set_physics_process(false)
	var p: Player = G.player
	p.try_pickup("smg")
	p.try_pickup("shotgun")
	# warehouse, looking at a lit area with a row of pickups in front
	var c: Vector3 = G.level.cell_center(23, 18)
	p.global_position = c
	p.yaw = -PI * 0.5
	p.pitch = -0.35
	var x := 1.6
	for k in ["health", "armor", "ammo", "smg", "shotgun"]:
		G.main.spawn_pickup(k, c + Vector3(x, 0, -1.6 + (x - 1.6)))
		x += 0.8
	await wait(1.0)
	for w in ["pistol", "smg", "shotgun"]:
		p._select(w)
		await wait(0.6)
		await snap("vm_" + w)
	# face pressed against a wall: the viewmodel must not clip into it
	p.global_position = G.level.cell_center(20, 18) + Vector3(-0.85, 0, 0)
	p.yaw = PI * 0.5
	p.pitch = 0.0
	await wait(0.5)
	await snap("vm_wall")
	get_tree().quit()
