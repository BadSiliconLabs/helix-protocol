class_name Prop
extends RigidBody3D
## Physics prop: breakable crate or explosive barrel.

var kind := "crate"
var hp := 30.0
var dead := false
var mat: StandardMaterial3D
var lt := 0.0


func setup(k: String, pos: Vector3) -> void:
	kind = k
	collision_layer = G.L_PROP
	collision_mask = G.L_WORLD | G.L_PROP | G.L_PLAYER | G.L_ENEMY
	add_to_group("props")
	linear_damp = 0.4
	angular_damp = 1.0
	var cs := CollisionShape3D.new()
	var mi := MeshInstance3D.new()
	if k == "crate":
		var s := 1.1
		var bs := BoxShape3D.new()
		bs.size = Vector3(s, s, s)
		cs.shape = bs
		mi.mesh = TexGen.box(Vector3(s, s, s))
		mat = TexGen.lit_mat("crate")
		mass = 18.0
		hp = 30.0
		position = pos + Vector3(randf_range(-0.3, 0.3), s * 0.5 + 0.01, randf_range(-0.3, 0.3))
		rotation.y = randf_range(-0.4, 0.4)
	else:
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.4
		cyl.height = 1.15
		cs.shape = cyl
		mi.mesh = TexGen.cylinder(0.4, 1.15, 12)
		mat = TexGen.lit_mat("barrel")
		mass = 30.0
		hp = 14.0
		position = pos + Vector3(randf_range(-0.4, 0.4), 0.58, randf_range(-0.4, 0.4))
	mi.material_override = mat
	add_child(cs)
	add_child(mi)
	_relight()


func _relight() -> void:
	if G.level:
		mat.albedo_color = (G.level.sample_light(global_position if is_inside_tree() else position) as Color) * 1.25


func _physics_process(dt: float) -> void:
	if sleeping:
		return
	lt -= dt
	if lt <= 0.0:
		lt = 0.3
		_relight()
	if global_position.y < -5.0:
		queue_free()


func take_damage(dmg: float, pos: Vector3, dir: Vector3) -> void:
	if dead:
		return
	sleeping = false
	apply_impulse(dir * dmg * 0.45, pos - global_position)
	hp -= dmg
	if kind == "crate":
		G.fx.debris(pos, 3)
	else:
		G.fx.sparks(pos, -dir, 4)
	if hp <= 0.0:
		_destroy()


func _destroy() -> void:
	dead = true
	var p := global_position
	if kind == "crate":
		G.sfx.play("break", p)
		G.fx.debris(p, 14)
		if randf() < 0.35:
			G.main.spawn_pickup("ammo" if randf() < 0.6 else "health", Vector3(p.x, 0.0, p.z))
		queue_free()
	else:
		queue_free()
		G.main.explode(p + Vector3(0, 0.3, 0), 5.0, 110.0)
