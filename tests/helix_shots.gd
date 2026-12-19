extends Node
## Helix screenshots: godot res://tests/helix_shots.tscn -- <out_dir>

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
	await wait(0.5)
	G.main.start_game("ch1")
	await wait(7.0)
	for e in G.enemies:
		e.set_physics_process(false)
	var p: Player = G.player
	# station in the start room
	var st: HelixStation = get_tree().get_nodes_in_group("helix_station")[0]
	p.global_position = st.global_position + Vector3(-0.4, 0.05, -2.0)
	var d := st.global_position + Vector3(0, 1.2, 0) - (p.global_position + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.genes = 9
	await wait(0.6)
	await snap("h1_station")
	G.hud.open_helix(st)
	await wait(0.3)
	await snap("h2_sequencer")
	G.hud.close_helix()
	# kit out: abilities + echo, then aim at the warehouse
	for m in ["graft", "lance", "slow", "echo", "storage"]:
		p.apply_mutation(m)
	p.try_pickup("shotgun")
	p.try_pickup("smg")
	p.global_position = G.level.cell_center(16, 22)
	p.yaw = -PI * 0.5
	p.pitch = 0.0
	await wait(2.6)
	await snap("h3_abilities_echo")
	# ocular lance down the warehouse
	p.global_position = G.level.cell_center(22, 22)
	p.yaw = -PI * 0.5
	await wait(0.3)
	p.want_ability = "lance"
	await wait(0.05)
	await snap("h4_lance")
	p.want_ability = "slow"
	await wait(0.4)
	await snap("h5_overclock")
	Engine.time_scale = 1.0
	get_tree().quit()
