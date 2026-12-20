extends Node
## UI screenshots at a phone aspect: godot --resolution 2000x900 res://tests/ui_shots.tscn -- <out_dir>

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
	await wait(1.5)
	await snap("u1_menu")
	G.main._show_levels()
	await wait(0.3)
	await snap("u2_levels")
	G.main._open_options("menu")
	await wait(0.3)
	await snap("u3_options")
	G.main._close_options()
	G.main.start_game("ch1")
	await wait(1.2)
	await snap("u4_boot")
	await wait(2.5)
	for e in G.enemies:
		e.set_physics_process(false)
	var p: Player = G.player
	p.genes = 12
	p.try_pickup("smg")
	p.apply_mutation("lance")
	p.apply_mutation("graft")
	p.take_damage(35.0, p.global_position + Vector3(3, 0, 0))
	G.hud.message("+1 GENE SAMPLE (12)")
	await wait(0.6)
	await snap("u5_hud")
	G.main.toggle_pause()
	await wait(0.3)
	await snap("u6_pause")
	G.main.toggle_pause()
	var st: HelixStation = get_tree().get_nodes_in_group("helix_station")[0]
	G.hud.open_helix(st)
	await wait(0.3)
	await snap("u7_sequencer")
	G.hud.close_helix()
	G.hud.toggle_inventory()
	await wait(0.3)
	await snap("u8_inventory")
	G.hud.close_inventory()
	p.take_damage(999.0, p.global_position)
	await wait(2.6)
	await snap("u9_death")
	get_tree().quit()
