class_name Enemy
extends CharacterBody3D
## "warden": armoured security soldier, keeps distance and fires bursts.
## "husk":   mutated lab worker, charges and claws at close range.

var kind := "warden"
var hp := 55.0
var alive := true
var alerted := false
var sees := false
var los_t := 0.0
var fire_t := 1.5
var burst := 0
var burst_t := 0.0
var wind := -1.0
var strafe := 1.0
var strafe_t := 1.0
var speed := 3.0
var phase := 0.0
var death_t := 0.0
var light_t := 0.0
var flinch := 0.0
var idle_t := 0.0
var last_known := Vector3.ZERO
var model: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var muzzle: Node3D
var mats: Array = []
var last_hit_head := false
var hit_flash := 0.0


func setup(k: String, pos: Vector3) -> void:
	kind = k
	position = pos + Vector3(0, 0.05, 0)
	collision_layer = G.L_ENEMY
	collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY | G.L_PLAYER
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.95
	cs.shape = cap
	cs.position.y = 0.975
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	if kind == "warden":
		hp = 55.0
		speed = 3.0
		_build_warden()
	else:
		hp = 70.0
		speed = 4.6
		_build_husk()
	model.rotation.y = randf() * TAU
	fire_t = randf_range(0.8, 1.6)
	G.enemies.append(self)
	_relight()


# -------------------------------------------------------------- models ----

## Every model part is tagged with the ragdoll bone it belongs to:
## [mesh, bone, box size (null for glow-only parts with no collision)].
var parts: Array = []
## Joint anchor markers placed inside the model, by joint name.
var markers := {}


func _part(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, bone := "chest") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.box(size)
	var m := TexGen.lit_mat("grain", col)
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	mats.append([m, col])
	parts.append([mi, bone, size])
	return mi


func _glow(parent: Node3D, size: Vector3, pos: Vector3, col: Color, bone := "head") -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.box(size)
	mi.material_override = TexGen.glow_mat(col)
	mi.position = pos
	parent.add_child(mi)
	parts.append([mi, bone, null])


func _pivot(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	model.add_child(n)
	return n


func _marker(parent: Node3D, jname: String, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	markers[jname] = n


func _build_warden() -> void:
	var armor := Color(0.27, 0.3, 0.33)
	var suit := Color(0.16, 0.18, 0.17)
	var dark := Color(0.1, 0.1, 0.11)
	leg_l = _pivot(Vector3(-0.13, 0.95, 0))
	leg_r = _pivot(Vector3(0.13, 0.95, 0))
	for side in ["l", "r"]:
		var leg: Node3D = leg_l if side == "l" else leg_r
		_part(leg, Vector3(0.18, 0.5, 0.2), Vector3(0, -0.25, 0), suit, Vector3.ZERO, "thigh_" + side)
		_part(leg, Vector3(0.19, 0.45, 0.21), Vector3(0, -0.7, 0), armor, Vector3.ZERO, "shin_" + side)
		_part(leg, Vector3(0.2, 0.1, 0.3), Vector3(0, -0.92, -0.04), dark, Vector3.ZERO, "shin_" + side)
		_marker(leg, "hip_" + side, Vector3.ZERO)
		_marker(leg, "knee_" + side, Vector3(0, -0.48, 0))
	_part(model, Vector3(0.42, 0.22, 0.26), Vector3(0, 1.02, 0), suit, Vector3.ZERO, "pelvis")
	_part(model, Vector3(0.52, 0.5, 0.32), Vector3(0, 1.38, 0), armor, Vector3.ZERO, "chest")
	_part(model, Vector3(0.44, 0.3, 0.06), Vector3(0, 1.42, -0.18), dark, Vector3.ZERO, "chest")
	_part(model, Vector3(0.14, 0.1, 0.14), Vector3(0, 1.66, 0), suit, Vector3.ZERO, "head")
	_part(model, Vector3(0.28, 0.3, 0.3), Vector3(0, 1.82, 0), armor, Vector3.ZERO, "head")
	_glow(model, Vector3(0.22, 0.06, 0.03), Vector3(0, 1.84, -0.16), Color(0.35, 1.0, 0.85), "head")
	_marker(model, "waist", Vector3(0, 1.12, 0))
	_marker(model, "neck", Vector3(0, 1.64, 0))
	arm_l = _pivot(Vector3(-0.32, 1.55, 0))
	arm_r = _pivot(Vector3(0.32, 1.55, 0))
	for side in ["l", "r"]:
		var arm: Node3D = arm_l if side == "l" else arm_r
		_part(arm, Vector3(0.14, 0.55, 0.15), Vector3(0, -0.27, 0), armor, Vector3.ZERO, "arm_" + side)
		_marker(arm, "shoulder_" + side, Vector3.ZERO)
	arm_l.rotation = Vector3(1.25, 0, -0.45)
	arm_r.rotation = Vector3(1.35, 0, 0.1)
	_part(model, Vector3(0.08, 0.13, 0.62), Vector3(0.04, 1.42, -0.5), dark, Vector3.ZERO, "gun")
	_part(model, Vector3(0.05, 0.16, 0.06), Vector3(0.04, 1.3, -0.42), dark, Vector3.ZERO, "gun")
	muzzle = _pivot(Vector3(0.04, 1.44, -0.84))


func _build_husk() -> void:
	var skin := Color(0.62, 0.55, 0.47)
	var rag := Color(0.42, 0.44, 0.42)
	var wound := Color(0.38, 0.12, 0.1)
	leg_l = _pivot(Vector3(-0.14, 0.82, 0))
	leg_r = _pivot(Vector3(0.14, 0.82, 0))
	for side in ["l", "r"]:
		var leg: Node3D = leg_l if side == "l" else leg_r
		_part(leg, Vector3(0.17, 0.41, 0.19), Vector3(0, -0.205, 0), rag, Vector3.ZERO, "thigh_" + side)
		_part(leg, Vector3(0.16, 0.41, 0.18), Vector3(0, -0.615, 0), rag, Vector3.ZERO, "shin_" + side)
		_marker(leg, "hip_" + side, Vector3.ZERO)
		_marker(leg, "knee_" + side, Vector3(0, -0.41, 0))
	_part(model, Vector3(0.4, 0.2, 0.25), Vector3(0, 0.88, 0), rag, Vector3.ZERO, "pelvis")
	var torso := _pivot(Vector3(0, 0.95, 0))
	torso.rotation.x = -0.55
	_part(torso, Vector3(0.48, 0.6, 0.32), Vector3(0, 0.32, 0), rag, Vector3.ZERO, "chest")
	_part(torso, Vector3(0.3, 0.25, 0.05), Vector3(0.05, 0.38, -0.17), wound, Vector3.ZERO, "chest")
	_part(torso, Vector3(0.3, 0.3, 0.32), Vector3(0, 0.8, -0.05), skin, Vector3.ZERO, "head")
	_part(torso, Vector3(0.2, 0.1, 0.1), Vector3(0, 0.68, -0.2), wound, Vector3.ZERO, "head")
	_glow(torso, Vector3(0.06, 0.04, 0.02), Vector3(-0.07, 0.84, -0.22), Color(1.0, 0.75, 0.2), "head")
	_glow(torso, Vector3(0.06, 0.04, 0.02), Vector3(0.07, 0.84, -0.22), Color(1.0, 0.75, 0.2), "head")
	_marker(torso, "waist", Vector3(0, 0.0, 0))
	_marker(torso, "neck", Vector3(0, 0.63, -0.03))
	arm_l = _pivot(Vector3(-0.34, 1.32, -0.25))
	arm_r = _pivot(Vector3(0.34, 1.32, -0.25))
	for side in ["l", "r"]:
		var arm: Node3D = arm_l if side == "l" else arm_r
		_part(arm, Vector3(0.12, 0.85, 0.12), Vector3(0, -0.42, 0), skin, Vector3.ZERO, "arm_" + side)
		_part(arm, Vector3(0.16, 0.18, 0.06), Vector3(0, -0.9, -0.04), wound, Vector3.ZERO, "arm_" + side)
		_marker(arm, "shoulder_" + side, Vector3.ZERO)
	arm_l.rotation.x = 0.5
	arm_r.rotation.x = 0.5
	muzzle = _pivot(Vector3(0, 1.4, -0.6))


func _relight() -> void:
	if G.level == null:
		return
	var l: Color = G.level.sample_light(global_position if is_inside_tree() else position)
	l = l * 1.3 + Color(0.05, 0.05, 0.05)
	for m in mats:
		(m[0] as StandardMaterial3D).albedo_color = (m[1] as Color) * l


# ------------------------------------------------------------------ AI ----

func _los() -> bool:
	var a := global_position + Vector3(0, 1.6, 0)
	var b: Vector3 = G.player.global_position + Vector3(0, 1.5, 0)
	var q := PhysicsRayQueryParameters3D.create(a, b, G.L_WORLD | G.L_PROP)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func alert() -> void:
	if alerted or not alive:
		return
	alerted = true
	if G.alive_player():
		last_known = G.player.global_position
	G.sfx.play("radio" if kind == "warden" else "husk_alert", global_position + Vector3(0, 1.5, 0))
	G.main.noise(global_position, 9.0)


func _face(dir: Vector3, dt: float) -> void:
	if dir.length() < 0.01:
		return
	var target := atan2(-dir.x, -dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, dt * 9.0))


func _flow_move() -> Vector3:
	var d: Vector3 = G.level.flow_dir(global_position)
	if d != Vector3.ZERO:
		return d
	var t := last_known - global_position
	t.y = 0.0
	if t.length() > 0.6:
		return t.normalized()
	return Vector3.ZERO


func _physics_process(dt: float) -> void:
	if hit_flash > 0.0:
		hit_flash -= dt
		if hit_flash <= 0.0:
			_relight()
	if not alive:
		return
	if not G.alive_player():
		velocity = Vector3(0, velocity.y - 15.0 * dt, 0)
		move_and_slide()
		return
	light_t -= dt
	if light_t <= 0.0:
		light_t = 0.25
		_relight()
	flinch = maxf(0.0, flinch - dt)
	var pp: Vector3 = G.player.global_position
	var to_p := pp - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir_p := to_p / maxf(dist, 0.001)
	los_t -= dt
	if los_t <= 0.0:
		los_t = randf_range(0.18, 0.3)
		sees = dist < 38.0 and _los()
		if sees:
			last_known = pp
			if not alerted:
				var fwd := -model.global_transform.basis.z
				if dist < 6.0 or (dist < 26.0 and fwd.dot(dir_p) > 0.2):
					alert()
	var move := Vector3.ZERO
	if alerted:
		G.level.update_flow(pp)
		if kind == "warden":
			move = _warden_think(dt, dist, dir_p)
		else:
			move = _husk_think(dt, dist, dir_p)
		if sees:
			_face(dir_p, dt)
		else:
			_face(move, dt)
	else:
		idle_t -= dt
		if idle_t <= 0.0:
			idle_t = randf_range(2.0, 5.0)
			model.rotation.y += randf_range(-0.8, 0.8)
	var spd := speed * (0.35 if flinch > 0.0 else 1.0)
	var hv := move.normalized() * spd if move.length() > 0.01 else Vector3.ZERO
	var k := minf(1.0, dt * 8.0)
	velocity.x = lerpf(velocity.x, hv.x, k)
	velocity.z = lerpf(velocity.z, hv.z, k)
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0)
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o is RigidBody3D:
			(o as RigidBody3D).apply_central_impulse(-c.get_normal() * 0.8)
	_animate(dt)


func _warden_think(dt: float, dist: float, dir_p: Vector3) -> Vector3:
	var move := Vector3.ZERO
	if sees:
		var side := Vector3(-dir_p.z, 0, dir_p.x) * strafe
		if dist > 14.0:
			move = dir_p
		elif dist < 6.0:
			move = -dir_p * 0.8 + side * 0.5
		else:
			move = side * 0.7
		strafe_t -= dt
		if strafe_t <= 0.0:
			strafe = -strafe
			strafe_t = randf_range(1.0, 2.5)
		fire_t -= dt
		if fire_t <= 0.0 and burst == 0:
			burst = 3
			burst_t = 0.2
			fire_t = randf_range(1.6, 2.8)
	else:
		move = _flow_move()
	if burst > 0:
		move *= 0.3
		burst_t -= dt
		if burst_t <= 0.0:
			burst_t = 0.11
			burst -= 1
			if sees:
				_shoot(dist)
	return move


func _husk_think(dt: float, dist: float, dir_p: Vector3) -> Vector3:
	var move := Vector3.ZERO
	if sees and dist < 16.0:
		move = dir_p
	else:
		move = _flow_move()
	fire_t -= dt
	if wind < 0.0 and dist < 1.9 and fire_t <= 0.0 and sees:
		wind = 0.45
		G.sfx.play("swipe", global_position + Vector3(0, 1.2, 0))
	if wind >= 0.0:
		move = Vector3.ZERO if dist < 1.3 else dir_p * 0.4
		wind -= dt
		arm_r.rotation.x = lerpf(0.5, 2.6, clampf(1.0 - wind / 0.45, 0.0, 1.0))
		if wind < 0.0:
			arm_r.rotation.x = 0.5
			fire_t = 0.6
			if dist < 2.4 and sees:
				G.player.take_damage(randf_range(11.0, 15.0), global_position)
	elif dist < 1.2:
		move = Vector3.ZERO
	return move


func _shoot(dist: float) -> void:
	var m := muzzle.global_position
	var pp: Vector3 = G.player.global_position + Vector3(0, 1.25, 0)
	var chance := clampf(0.8 - dist * 0.035, 0.15, 0.8)
	var pv: Vector3 = G.player.velocity
	if Vector2(pv.x, pv.z).length() > 5.0:
		chance *= 0.7
	G.sfx.play("eshot", m, -1.0)
	G.fx.muzzle(m)
	var target := pp
	if randf() < chance:
		G.player.take_damage(randf_range(4.0, 7.0), global_position)
	else:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.8), randf_range(-1, 1)).normalized() * randf_range(0.7, 1.4)
		var dir := (pp + off - m).normalized()
		var q := PhysicsRayQueryParameters3D.create(m, m + dir * 60.0, G.L_WORLD | G.L_PROP)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if r.is_empty():
			target = m + dir * 60.0
		else:
			target = r.position
			G.fx.sparks(target, r.normal, 3)
			if not (r.collider is Prop):
				G.fx.decal(target, r.normal)
	G.fx.tracer(m, target)


func _animate(dt: float) -> void:
	var hs := Vector2(velocity.x, velocity.z).length()
	if hs > 0.3:
		phase += dt * hs * 2.6
	else:
		phase = move_toward(phase, roundf(phase / PI) * PI, dt * 4.0)
	var s := sin(phase) * minf(hs / 3.0, 1.0)
	leg_l.rotation.x = s * 0.6
	leg_r.rotation.x = -s * 0.6
	if kind == "husk" and wind < 0.0:
		arm_l.rotation.x = 0.5 - s * 0.5
		arm_r.rotation.x = 0.5 + s * 0.5


# -------------------------------------------------------------- damage ----

func take_damage(dmg: float, hit_pos: Vector3, dir: Vector3) -> void:
	if not alive:
		return
	var head_y := 1.62 if kind == "warden" else 1.4
	last_hit_head = hit_pos.y - global_position.y > head_y
	if last_hit_head:
		dmg *= 2.0
	hp -= dmg
	hit_flash = 0.07
	for m in mats:
		(m[0] as StandardMaterial3D).albedo_color = Color(1.0, 0.8, 0.75)
	flinch = 0.12
	G.fx.blood(hit_pos, -dir, kind == "husk")
	if G.alive_player():
		last_known = G.player.global_position
	if not alerted:
		alert()
	if hp <= 0.0:
		_die(dir, dmg)
	elif randf() < 0.35:
		G.sfx.play("warden_pain" if kind == "warden" else "husk_pain", global_position + Vector3(0, 1.5, 0))


func _die(dir: Vector3, dmg: float) -> void:
	alive = false
	collision_layer = 0
	collision_mask = 0
	G.kills += 1
	G.sfx.play("warden_die" if kind == "warden" else "husk_die", global_position + Vector3(0, 1.2, 0))
	var away := Vector3(dir.x, 0, dir.z)
	# hand the model over to a rigid-body corpse that the killing blow knocks over
	hit_flash = 0.0
	_relight()
	var rd := Ragdoll.new()
	get_parent().add_child(rd)
	rd.build(self, dir, clampf(dmg * 0.07, 2.0, 5.0))
	set_physics_process(false)
	if kind == "warden" and randf() < 0.6:
		G.main.spawn_pickup("ammo", Vector3(global_position.x, 0.0, global_position.z) - away.normalized() * 0.6)
