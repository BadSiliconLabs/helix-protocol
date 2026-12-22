class_name Weld
extends StaticBody3D
## A weld bead sealing a door. Cut it with the Arc Cutter (hold FIRE on it);
## when every weld on a door is cut the door opens up (story flag "<group>_cut").

var group := ""
var hp := 1.1
var mi: MeshInstance3D


func setup(grp: String, pos: Vector3, vertical: bool) -> void:
	group = grp
	position = pos
	collision_layer = G.L_WORLD
	collision_mask = 0
	add_to_group("welds")
	add_to_group("fixtures")
	var s := Vector3(0.12, 0.45, 0.12) if vertical else Vector3(0.45, 0.12, 0.12)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s + Vector3(0.1, 0.1, 0.1)
	cs.shape = bs
	add_child(cs)
	mi = MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(s, 0.03, 4.0)
	mi.material_override = TexGen.glow_mat(Color(1.0, 0.55, 0.15))
	add_child(mi)


func cut(dt: float) -> void:
	hp -= dt
	mi.scale = Vector3.ONE * clampf(0.4 + hp, 0.4, 1.0)
	if hp > 0.0:
		return
	G.fx.sparks(global_position, Vector3.UP, 16)
	G.sfx.play("thud_metal", global_position, 0.0, 0.1)
	remove_from_group("welds")
	var left := 0
	for w in get_tree().get_nodes_in_group("welds"):
		if w.group == group:
			left += 1
	if G.hud:
		G.hud.message("WELD CUT" + ("  (%d LEFT)" % left if left > 0 else ""))
	if left == 0 and G.story:
		G.story.set_flag(group + "_cut")
	queue_free()


func take_damage(_dmg: float, pos: Vector3, dir: Vector3) -> void:
	G.fx.sparks(pos, -dir, 4)
