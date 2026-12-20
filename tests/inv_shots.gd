extends Node
## Inventory/death screenshots at a phone aspect: godot --resolution 2000x900 res://tests/inv_shots.tscn -- <out_dir>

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
	p.try_pickup("smg")
	var spot: Vector3 = G.level.cell_center(30, 6)
	p.global_position = spot
	p.yaw = 0.0
	p.pitch = -0.35
	var saw := Prop.new()
	G.main.world.add_child(saw)
	saw.setup("saw", spot + Vector3(0, 0, -1.8))
	await wait(1.0)
	await snap("i1_pickup_prompt")
	p.want_use = true
	await wait(0.5)
	p.pitch = -0.1
	await wait(0.4)
	await snap("i1b_carrying_by_hand")
	p.want_use = true
	await wait(0.2)
	var can := Prop.new()
	G.main.world.add_child(can)
	can.setup("can", spot + Vector3(0, 0, -1.6))
	await wait(0.5)
	p.pitch = -0.35
	await wait(0.2)
	p.want_use = true
	await wait(0.3)
	p.want_use = true
	await wait(0.2)
	p.equip_slot(slot_of(p, "saw"))
	p.pitch = 0.0
	for m in ["lance", "graft", "storage"]:
		p.apply_mutation(m)
	await wait(2.6)
	await snap("i2_holding_saw")
	G.hud.toggle_inventory()
	await wait(0.3)
	await snap("i3_inventory")
	G.hud.close_inventory()
	p.equip_slot(0)
	await wait(0.4)
	p.want_ability = "lance"
	await wait(0.2)
	await snap("i4_lance_armed")
	p.take_damage(999.0, p.global_position + Vector3(1, 0, 0))
	await wait(2.6)
	await snap("i5_death_screen")
	get_tree().quit()


## Inventory slot holding an object of this kind (entries carry saved state).
func slot_of(p: Player, kind: String) -> int:
	for i in p.inv.size():
		if p.is_obj(p.inv[i]) and p.obj_kind(p.inv[i]) == kind:
			return i
	return -1
