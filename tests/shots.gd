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
	# offices full of furniture
	await wait(2.5)
	place(Vector2i(10, 8), -PI * 0.35, -0.12)
	await wait(0.8)
	await snap("11_offices_physics")
	# tether carrying a crate in the warehouse
	p.try_pickup("tether")
	place(Vector2i(22, 23), -PI * 0.4, -0.15)
	await wait(0.6)
	var best: Prop = null
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.kind == "crate" and (best == null or pr.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = pr
	var d := best.global_position - p.cam.global_position
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await wait(0.1)
	p.want_reload = true
	await wait(0.8)
	p.pitch = -0.05
	await wait(0.6)
	await snap("12_tether_carry")
	# ragdolls: a warden and a husk, killed side by side in the courtyard
	p.want_reload = true
	await wait(0.2)
	var w2: Enemy = null
	var h2: Enemy = null
	for e in G.enemies:
		if e.alive and e.kind == "warden" and w2 == null:
			w2 = e
		elif e.alive and e.kind == "husk" and h2 == null:
			h2 = e
	var base: Vector3 = G.level.cell_center(30, 5)
	w2.global_position = base
	h2.global_position = base + Vector3(1.6, 0, 0.4)
	w2.model.rotation.y = 0.3
	h2.model.rotation.y = -0.5
	p.global_position = base + Vector3(0.8, 0, 4.2)
	p.yaw = 0.0
	p.pitch = -0.38
	await wait(0.3)
	w2.take_damage(200.0, w2.global_position + Vector3(0, 1.5, 0), Vector3(0.2, 0, -1).normalized())
	h2.take_damage(200.0, h2.global_position + Vector3(0, 1.3, 0), Vector3(-0.3, 0, -1).normalized())
	await wait(0.25)
	await snap("13a_ragdoll_falling")
	await wait(3.0)
	await snap("13b_ragdolls")
	# dangle the warden from the tether by its arm
	var rd: Ragdoll = null
	for r in Ragdoll.active:
		if r.bodies.has("gun"):
			rd = r
	var arm: RigidBody3D = rd.bodies["arm_l"]
	var d2 := arm.global_position - p.cam.global_position
	p.yaw = atan2(-d2.x, -d2.z)
	p.pitch = atan2(d2.y, Vector2(d2.x, d2.z).length())
	p.head.rotation.x = p.pitch
	p.rotation.y = p.yaw
	await wait(0.05)
	p.want_reload = true
	await wait(0.6)
	p.pitch = 0.25
	await wait(1.5)
	await snap("14_ragdoll_tether")
	p.want_reload = true
	await wait(0.2)
	# dismemberment: a crawling husk and a disarmed warden in the courtyard
	var used: Array = []
	var hk: Enemy = null
	var wd: Enemy = null
	for e in G.enemies:
		if e.alive and e.kind == "husk" and hk == null:
			hk = e
		elif e.alive and e.kind == "warden" and wd == null:
			wd = e
	var c2: Vector3 = G.level.cell_center(34, 8)
	hk.set_physics_process(false)
	wd.set_physics_process(false)
	hk.global_position = c2 + Vector3(-1.2, 0, 0)
	wd.global_position = c2 + Vector3(1.0, 0, -0.8)
	hk.model.rotation.y = 0.0
	wd.model.rotation.y = 0.0
	await wait(0.1)
	hk.saw_hit(hk.global_position + Vector3(0.15, 0.4, 0), Vector3(1, 0, 0), 14.0)
	wd.saw_hit(wd.global_position + Vector3(0.34, 1.3, 0), Vector3(1, 0, 0), 14.0)
	hk.model.rotation.y = 0.4
	wd.model.rotation.y = -0.3
	p.global_position = c2 + Vector3(0, 0, 4.0)
	p.yaw = 0.0
	p.pitch = -0.22
	await wait(1.0)
	await snap("15_dismember")
	# a blade stuck in the courtyard wall
	var blade := Prop.new()
	G.main.world.add_child(blade)
	blade.setup("saw", G.level.cell_center(30, 4))
	blade.global_position = G.level.cell_center(30, 4) + Vector3(0, 1.3, 0)
	blade.launch_saw(Vector3(0, 0, -1), 24.0)
	await wait(1.0)
	p.global_position = G.level.cell_center(31, 3)
	p.yaw = 0.6
	p.pitch = -0.05
	await wait(0.3)
	await snap("16_blade_in_wall")
	# options screen
	G.main.toggle_pause()
	G.main._open_options("pause")
	await wait(0.3)
	await snap("10_options")
	get_tree().quit()
