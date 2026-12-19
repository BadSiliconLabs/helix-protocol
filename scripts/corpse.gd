class_name Corpse
extends RigidBody3D
## Rigid-body corpse. The dead enemy's model is moved into this body, which is
## knocked over by the killing blow and can then be shot, blasted or carried
## around with the Kinetic Tether.

var goo := false
var held := false
var radius := 0.9
var last_speed := 0.0
var snd_cd := 0.0
var mats: Array = []
var light_t := 0.0


func setup(enemy: Node3D, model: Node3D, dir: Vector3, force: float, is_husk: bool) -> void:
	goo = is_husk
	mats = enemy.get("mats")
	collision_layer = G.L_DEBRIS
	collision_mask = G.L_WORLD | G.L_PROP | G.L_DEBRIS
	add_to_group("physics")
	mass = 60.0
	linear_damp = 0.3
	angular_damp = 1.2
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.0
	physics_material_override = pm
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)
	# body origin sits at the torso so the automatic centre of mass is right
	# (a custom centre of mass set before the shape exists gives the body
	# infinite inertia, so it could never tip over)
	continuous_cd = true
	global_transform = Transform3D(Basis(Vector3.UP, model.global_rotation.y), enemy.global_position + Vector3(0, 0.9, 0))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.55, 1.75, 0.4)
	cs.shape = bs
	add_child(cs)
	var t := model.global_transform
	model.get_parent().remove_child(model)
	add_child(model)
	model.global_transform = t
	# knock it over, pushed from the upper body so it topples
	var flat := Vector3(dir.x, 0.05, dir.z).normalized()
	if flat.length() < 0.1:
		flat = -global_transform.basis.z
	# Set velocities directly: a freshly added body has no valid mass/inertia
	# until its first simulation step, so impulses applied now go wrong.
	var speed := force / mass
	linear_velocity = flat * speed
	var tip_axis := Vector3.UP.cross(flat).normalized()
	angular_velocity = tip_axis * clampf(speed * 0.8, 1.5, 3.5) + Vector3(0, randf_range(-1.0, 1.0), 0)


func _physics_process(dt: float) -> void:
	snd_cd -= dt
	last_speed = 0.0 if sleeping else linear_velocity.length()
	light_t -= dt
	if light_t <= 0.0 and not sleeping:
		light_t = 0.3
		var l: Color = G.level.sample_light(global_position)
		l = l * 1.3 + Color(0.05, 0.05, 0.05)
		for m in mats:
			(m[0] as StandardMaterial3D).albedo_color = (m[1] as Color) * l
	if last_speed > 25.0:
		linear_velocity = linear_velocity.normalized() * 25.0


func _on_body_entered(_body: Node) -> void:
	if last_speed > 2.5 and snd_cd <= 0.0:
		snd_cd = 0.2
		G.sfx.play("thud_flesh", global_position, clampf(-20.0 + last_speed * 2.0, -18.0, 0.0), 0.15)


func take_damage(dmg: float, pos: Vector3, dir: Vector3) -> void:
	sleeping = false
	apply_impulse(dir * minf(dmg, 40.0) * 2.5, pos - global_position)
	G.fx.blood(pos, -dir, goo)
