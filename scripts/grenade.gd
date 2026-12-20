class_name Grenade
extends RigidBody3D
## Thrown frag grenade: bounces around, blinks faster as the fuse runs down,
## then explodes (and can chain into barrels).

const FUSE := 2.2

var t := 0.0
var lamp: MeshInstance3D
var blink_t := 0.0
var bounce_cd := 0.0


func setup(pos: Vector3, vel: Vector3) -> void:
	position = pos
	linear_velocity = vel
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	mass = 0.6
	collision_layer = G.L_PROP
	collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.35
	mat.friction = 0.8
	physics_material_override = mat
	linear_damp = 0.2
	angular_damp = 1.5
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.12
	cs.shape = sh
	add_child(cs)
	var body := MeshInstance3D.new()
	body.mesh = TexGen.box(Vector3(0.17, 0.2, 0.17))
	var light: Color = G.level.sample_light(pos)
	body.material_override = TexGen.lit_mat("grain", Color(0.3, 0.36, 0.22), light * 1.4 + Color(0.2, 0.2, 0.2))
	add_child(body)
	var cap := MeshInstance3D.new()
	cap.mesh = TexGen.box(Vector3(0.08, 0.06, 0.08))
	cap.material_override = TexGen.lit_mat("grain", Color(0.35, 0.35, 0.35), light * 1.4 + Color(0.2, 0.2, 0.2))
	cap.position.y = 0.12
	add_child(cap)
	lamp = MeshInstance3D.new()
	lamp.mesh = TexGen.box(Vector3(0.05, 0.03, 0.05))
	lamp.material_override = TexGen.glow_mat(Color(1.0, 0.15, 0.1))
	lamp.position.y = 0.16
	add_child(lamp)
	Lighting.apply_layer(self, G.level.layer_at(pos))
	body_entered.connect(_on_hit)


func _on_hit(_b: Node) -> void:
	if bounce_cd <= 0.0 and linear_velocity.length() > 1.5:
		bounce_cd = 0.12
		G.sfx.play("bounce", global_position, -4.0, 0.15)


func _physics_process(dt: float) -> void:
	t += dt
	bounce_cd -= dt
	blink_t -= dt
	if blink_t <= 0.0:
		blink_t = lerpf(0.4, 0.06, t / FUSE)
		lamp.visible = not lamp.visible
	if t >= FUSE:
		var p := global_position
		queue_free()
		G.main.explode(p + Vector3(0, 0.2, 0), 5.5, 130.0)
