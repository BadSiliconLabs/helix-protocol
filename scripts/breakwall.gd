class_name BreakWall
extends StaticBody3D
## A cell-sized blockage: a cracked wall (a breach charge blows it open, story
## flag "<id>") or a pile of rubble from a collapse (permanent).

var id := ""
var kind := "cracked"
var cell := Vector2i.ZERO


func setup(c: Vector2i, k: String, ident: String) -> void:
	cell = c
	kind = k
	id = ident
	position = G.level.cell_center(c.x, c.y)
	collision_layer = G.L_WORLD
	collision_mask = 0
	add_to_group("breakwalls")
	var hgt: float = G.level.ceil_h(c.x, c.y) - position.y
	var amb: Color = G.level.sample_light(position + Vector3(0, 1, 0)) * 1.1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(Level.CELL, hgt, Level.CELL)
	cs.shape = bs
	cs.position.y = hgt * 0.5
	add_child(cs)
	if kind == "rubble":
		# a heap of broken slabs
		for i in 9:
			var s := Vector3(randf_range(0.8, 1.6), randf_range(0.4, 0.9), randf_range(0.8, 1.6))
			var mi := MeshInstance3D.new()
			mi.mesh = TexGen.bevel_box(s, 0.05, 2.0)
			mi.material_override = TexGen.lit_mat("concrete", Color(0.8, 0.78, 0.74), amb)
			mi.position = Vector3(randf_range(-0.7, 0.7), randf_range(0.2, hgt - 0.3), randf_range(-0.7, 0.7))
			mi.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))
			add_child(mi)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = TexGen.box(Vector3(Level.CELL, hgt, Level.CELL))
		mi.material_override = TexGen.lit_mat("brick", Color(0.85, 0.8, 0.72), amb)
		mi.position.y = hgt * 0.5
		add_child(mi)
		# cracks and a sprayed hazard mark on both faces
		for sgn in [-1.0, 1.0]:
			for i in 5:
				var cr := MeshInstance3D.new()
				cr.mesh = TexGen.bevel_box(Vector3(0.04, randf_range(0.5, 1.2), 0.03), 0.005, 4.0)
				cr.material_override = TexGen.lit_mat("gunmetal", Color(0.08, 0.08, 0.08), amb)
				var o := Vector3(Level.CELL * 0.5 + 0.01, randf_range(0.6, hgt - 0.6), randf_range(-0.9, 0.9))
				cr.position = Vector3(o.x * sgn, o.y, o.z)
				cr.rotation.x = randf_range(-0.9, 0.9)
				add_child(cr)
				var cr2 := cr.duplicate() as MeshInstance3D
				cr2.position = Vector3(o.z, o.y, o.x * sgn)
				cr2.rotation = Vector3(0, 0, randf_range(-0.9, 0.9))
				add_child(cr2)
			var mark := MeshInstance3D.new()
			mark.mesh = TexGen.bevel_box(Vector3(0.03, 0.5, 0.5), 0.005, 4.0)
			mark.material_override = TexGen.lit_mat("hazard", Color.WHITE, amb)
			mark.position = Vector3(Level.CELL * 0.5 * sgn, 1.3, 0)
			add_child(mark)
			var mark2 := mark.duplicate() as MeshInstance3D
			mark2.rotation.y = PI * 0.5
			mark2.position = Vector3(0, 1.3, Level.CELL * 0.5 * sgn)
			add_child(mark2)
	Lighting.apply_layer(self, G.level.layer_at(position + Vector3(0, 1, 0)))
	G.level.set_blocked(cell, true)


func breach() -> void:
	if kind != "cracked":
		return
	G.level.set_blocked(cell, false)
	for i in 10:
		var pr := Prop.new()
		G.main.world.add_child(pr)
		var p := global_position + Vector3(randf_range(-0.8, 0.8), randf_range(0.4, 2.2), randf_range(-0.8, 0.8))
		pr.setup("block", p)
		pr.global_position = p
		pr.linear_velocity = Vector3(randf_range(-5, 5), randf_range(1, 5), randf_range(-5, 5))
	G.fx.debris(global_position + Vector3(0, 1.2, 0), 30)
	G.sfx.play("break", global_position, 4.0, 0.1)
	if G.story and id != "":
		G.story.set_flag(id)
	queue_free()


func take_damage(_dmg: float, pos: Vector3, dir: Vector3) -> void:
	G.fx.sparks(pos, -dir, 3)
	G.fx.decal(pos, -dir)
