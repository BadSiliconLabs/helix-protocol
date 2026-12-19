extends Node
## Sandbox screenshots: godot res://tests/sandbox_shots.tscn -- <out_dir>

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
	G.touch_mode = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.8)
	G.main._show_levels()
	await wait(0.3)
	await snap("s1_level_select")
	G.main.start_game("sandbox")
	await wait(0.8)
	var p: Player = G.player
	# look at the console wall from the middle of the hall
	p.global_position = G.level.cell_center(9, 6)
	p.yaw = 0.35
	p.pitch = -0.08
	await wait(0.5)
	# spawn a few things from the consoles
	for c in G.main.world.get_children():
		if c is Spawner and c.thing in ["warden", "barrel", "crate", "saw"]:
			c.activate()
	for e in G.enemies:
		e.set_physics_process(false)
	await wait(1.5)
	await snap("s2_consoles")
	G.hud.toggle_spawn_menu()
	await wait(0.3)
	await snap("s3_spawn_menu")
	get_tree().quit()
