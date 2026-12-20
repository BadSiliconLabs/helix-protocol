extends Node
## Keyboard-mode HUD + paint: godot --resolution 1600x720 res://tests/desktop_shots.tscn -- <out>
var out := "user://shots"

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.touch_mode = false
	G.main.start_game("sandbox")
	await wait(3.5)
	G.ai_off = true
	var p: Player = G.player
	for id in ["graft", "lance", "slow"]:
		if not p.has_mut(id):
			p.apply_mutation(id)
	p.ability_cd.slow = 12.0
	p.lance_armed = true
	await wait(0.2)
	await snap("d1_hud")
	# paint: burst one can, shoot another
	var fwd := -p.global_transform.basis.z
	var c := p.global_position + fwd * 3.0
	G.main.spawn_thing("can", c + p.global_transform.basis.x * -1.0, 0.0)
	G.main.spawn_thing("can", c + p.global_transform.basis.x * 1.0, 0.0)
	await wait(0.6)
	var cans: Array = get_tree().get_nodes_in_group("props").filter(func(x): return x.kind == "can" and x.global_position.distance_to(c) < 1.6)
	print("CANS ", cans.size())
	if cans.size() >= 2:
		cans[0].take_damage(60.0, cans[0].global_position, fwd)
		cans[1].take_damage(12.0, cans[1].global_position + Vector3(0, 0.05, 0) - fwd * 0.12, fwd)
	await wait(2.5)
	await snap("d2_paint")
	# echo sense markers over enemies
	if not p.has_mut("echo"):
		p.apply_mutation("echo")
	for k in 2:
		var en := Enemy.new()
		G.main.world.add_child(en)
		en.setup("warden" if k == 0 else "husk", p.global_position + fwd * 6.0 + p.global_transform.basis.x * (k * 3.0 - 1.5))
	await wait(0.5)
	await snap("d3_echo")
	# warden close-ups: patrol (low ready) and alerted (aiming)
	var wl: Array = []
	for k in 2:
		var en := Enemy.new()
		G.main.world.add_child(en)
		en.setup("warden", p.global_position + fwd * 2.6 + p.global_transform.basis.x * (k * 1.7 - 0.85))
		wl.append(en)
	await wait(0.2)
	wl[1].alerted = true
	for en in wl:
		var to: Vector3 = p.global_position - en.global_position
		en.model.rotation.y = atan2(-to.x, -to.z) + (0.5 if en == wl[0] else -0.4)
	p.toggle_flashlight()
	await wait(0.8)
	await snap("d5_wardens")
	for en in wl:
		var to: Vector3 = p.global_position - en.global_position
		en.model.rotation.y = atan2(-to.x, -to.z) + PI * 0.5
	await wait(0.5)
	await snap("d6_wardens_side")
	p.toggle_flashlight()
	# viewmodels
	for wn in ["pistol", "smg", "shotgun", "tether"]:
		p._select(wn)
		await wait(0.5)
		await snap("d4_vm_" + wn)
	get_tree().quit()
