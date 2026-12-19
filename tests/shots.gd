extends Node
## Renders screenshots: godot res://tests/shots.tscn -- <out_dir>

var out := "user://shots"

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("saved ", n)

func place(cell: Vector2i, yaw: float, pitch := 0.0) -> void:
	var p: Player = G.player
	p.global_position = G.level.cell_center(cell.x, cell.y) + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	p.yaw = yaw
	p.pitch = pitch

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	G.touch_mode = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(1.0)
	await snap("01_menu")
	G.main.start_game()
	await wait(2.5)
	await snap("02_start_room")
	for e in G.enemies:
		e.set_physics_process(false)
	place(Vector2i(16, 22), -PI * 0.5)
	await wait(0.6)
	await snap("03_corridor_to_warehouse")
	place(Vector2i(21, 23), -PI * 0.35, 0.05)
	await wait(0.6)
	await snap("04_warehouse")
	place(Vector2i(23, 6), -PI * 0.5, 0.1)
	await wait(0.6)
	await snap("05_courtyard")
	place(Vector2i(10, 7), PI * 0.5)
	await wait(0.6)
	await snap("06_offices")
	# combat shot: face a warden and fire
	var w: Enemy = null
	for e in G.enemies:
		if e.kind == "warden":
			w = e
			break
	var p: Player = G.player
	p.try_pickup("smg")
	p.global_position = w.global_position + Vector3(0, 0, 6)
	p.yaw = 0.0
	p.pitch = -0.02
	w.model.rotation.y = PI
	await wait(0.5)
	p.touch_fire = true
	await wait(0.13)
	await snap("07_firing")
	p.touch_fire = false
	G.hud.hitmarker(true, true)
	await wait(0.02)
	await snap("08_hitmarker")
	# grenade explosion in the warehouse
	place(Vector2i(22, 22), -PI * 0.5, -0.1)
	p.grenades = 1
	await wait(0.3)
	p.want_throw = true
	await wait(2.3)
	await snap("09_grenade")
	# options screen
	G.main.toggle_pause()
	G.main._open_options("pause")
	await wait(0.3)
	await snap("10_options")
	get_tree().quit()
