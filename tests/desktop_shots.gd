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
	get_tree().quit()
