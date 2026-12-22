class_name Npc
extends CharacterBody3D
## A friendly survivor. Talk to them (USE), they walk where the story sends
## them, follow you, step out of your way, and the armed ones shoot monsters
## and Wardens. Story characters can't be killed (bullets just make them
## flinch and complain), so a quest can never break.

const LOOKS := {
	"labcoat": {"top": Color(0.9, 0.9, 0.87), "legs": Color(0.24, 0.26, 0.31), "skin": Color(0.5, 0.34, 0.24), "hair": Color(0.12, 0.1, 0.09), "coat": true},
	"mechanic": {"top": Color(0.86, 0.47, 0.16), "legs": Color(0.3, 0.3, 0.33), "skin": Color(0.78, 0.6, 0.47), "hair": Color(0.3, 0.22, 0.15)},
	"guard": {"top": Color(0.3, 0.36, 0.29), "legs": Color(0.22, 0.24, 0.21), "skin": Color(0.4, 0.28, 0.2), "hair": Color(0.06, 0.06, 0.06), "vest": true},
	"survivor": {"top": Color(0.46, 0.3, 0.5), "legs": Color(0.3, 0.32, 0.42), "skin": Color(0.85, 0.7, 0.6), "hair": Color(0.55, 0.34, 0.14)},
	"survivor2": {"top": Color(0.28, 0.46, 0.55), "legs": Color(0.36, 0.3, 0.24), "skin": Color(0.66, 0.48, 0.36), "hair": Color(0.2, 0.14, 0.1)},
}
const HURT_LINES := ["HEY! WATCH IT!", "WHOA! SAME SIDE!", "STOP SHOOTING ME!", "OW! WHAT'S WRONG WITH YOU?"]
const SPOT_LINES := ["CONTACT!", "HERE THEY COME!", "I SEE ONE!", "TAKE THAT!"]

var def: Dictionary
var id := ""
var display := ""
var col := Color(0.55, 0.9, 1.0)
## idle | goto | follow | cower
var mode := "idle"
var goal := Vector3.INF
var path := PackedVector3Array()
var path_i := 0
var repath_t := 0.0
var path_to := Vector3.INF
var armed := false
var fire_t := 1.0
var aim_at: Node3D = null
var talk_t := 0.0
var hurt_cd := 0.0
var spot_cd := 0.0
var speed := 3.6
var walk_ph := 0.0
var light_t := 0.0
var cur_layer := 0
var model: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var gun: Node3D
var mats: Array = []
var stuck_t := 0.0
var side_t := 0.0
var side_dir := Vector3.ZERO


func setup(d: Dictionary) -> void:
	def = d
	id = str(d.id)
	display = str(d.name)
	col = d.get("col", col)
	armed = d.get("armed", false)
	mode = str(d.get("mode", "idle"))
	position = G.level.cell_center(int(d.x), int(d.z)) + Vector3(0, float(d.get("h", 0.0)) + 0.05, 0)
	collision_layer = G.L_ENEMY
	collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_build(LOOKS.get(str(d.get("look", "survivor")), LOOKS["survivor"]))
	model.rotation.y = float(d.get("yaw", 0.0))
	add_to_group("npcs")
	add_to_group("interact")
	_relight()


func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, tex := "fabric") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, minf(0.05, minf(size.x, minf(size.y, size.z)) * 0.35), 4.0)
	return _finish(mi, parent, pos, Vector3.ZERO, c, tex)


## Rounded part: "cap" / "cyl" / "sph" / "blob" (see TexGen.prim).
func _r(parent: Node3D, kind: String, size: Vector3, pos: Vector3, c: Color, tex := "fabric", rot := Vector3.ZERO, taper := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.prim(kind, size, taper, 5)
	return _finish(mi, parent, pos, rot, c, tex)


func _finish(mi: MeshInstance3D, parent: Node3D, pos: Vector3, rot: Vector3, c: Color, tex: String) -> MeshInstance3D:
	var m := TexGen.lit_mat(tex, c)
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.visibility_range_end = 70.0
	if mi.mesh.get_aabb().size.length() < 0.25:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mats.append(m)
	return mi


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _build(lk: Dictionary) -> void:
	model = Node3D.new()
	add_child(model)
	var top: Color = lk.top
	var legs: Color = lk.legs
	var skin: Color = lk.skin
	var hair: Color = lk.hair
	var shoe := Color(0.13, 0.12, 0.11)
	var X := PI * 0.5
	# legs and shoes
	leg_l = _pivot(model, Vector3(-0.1, 0.94, 0))
	leg_r = _pivot(model, Vector3(0.1, 0.94, 0))
	for lg in [leg_l, leg_r]:
		_r(lg, "cap", Vector3(0.16, 0.5, 0.17), Vector3(0, -0.24, 0), legs)
		_r(lg, "cap", Vector3(0.13, 0.46, 0.14), Vector3(0, -0.62, 0), legs)
		_box(lg, Vector3(0.12, 0.09, 0.26), Vector3(0, -0.89, -0.05), shoe, "armor")
	# hips, torso, shoulders
	_box(model, Vector3(0.38, 0.2, 0.24), Vector3(0, 0.98, 0), legs)
	_box(model, Vector3(0.4, 0.04, 0.25), Vector3(0, 1.07, 0), Color(0.15, 0.12, 0.1), "armor")
	_box(model, Vector3(0.42, 0.52, 0.25), Vector3(0, 1.33, 0), top)
	_r(model, "sph", Vector3(0.46, 0.18, 0.25), Vector3(0, 1.53, 0), top)
	_r(model, "cyl", Vector3(0.14, 0.08, 0.14), Vector3(0, 1.63, 0), skin, "skin")
	if lk.get("coat", false):
		# open lab coat: long tails, lapels, a pocket with pens
		for sx in [-1.0, 1.0]:
			_box(model, Vector3(0.21, 0.78, 0.04), Vector3(sx * 0.11, 1.07, -0.13), top)
			_box(model, Vector3(0.07, 0.24, 0.03), Vector3(sx * 0.08, 1.48, -0.145), top * 0.92)
		_box(model, Vector3(0.44, 0.7, 0.04), Vector3(0, 1.1, 0.13), top)
		_box(model, Vector3(0.12, 0.36, 0.02), Vector3(0, 1.38, -0.135), Color(0.55, 0.62, 0.75))
		_box(model, Vector3(0.09, 0.08, 0.02), Vector3(0.12, 1.4, -0.15), top * 0.9)
		_r(model, "cyl", Vector3(0.012, 0.09, 0.012), Vector3(0.1, 1.45, -0.155), Color(0.2, 0.3, 0.8), "armor")
	if lk.get("vest", false):
		_box(model, Vector3(0.46, 0.44, 0.31), Vector3(0, 1.36, 0), Color(0.17, 0.19, 0.17), "armor")
		for px in [-0.12, 0.0, 0.12]:
			_box(model, Vector3(0.09, 0.11, 0.05), Vector3(px, 1.25, -0.17), Color(0.24, 0.25, 0.2))
	if not lk.get("coat", false) and not lk.get("vest", false):
		# collar and a hood / overall straps
		_r(model, "cyl", Vector3(0.24, 0.06, 0.2), Vector3(0, 1.6, 0.01), top * 0.85)
		_box(model, Vector3(0.36, 0.14, 0.12), Vector3(0, 1.56, 0.16), top * 0.85)
	# head: skull, jaw, ears, nose, eyes with pupils, brows, mouth, hair
	head = _pivot(model, Vector3(0, 1.66, 0))
	_r(head, "sph", Vector3(0.22, 0.26, 0.25), Vector3(0, 0.17, 0), skin, "skin")
	_r(head, "sph", Vector3(0.18, 0.12, 0.17), Vector3(0, 0.08, -0.03), skin, "skin")
	for sx in [-1.0, 1.0]:
		_r(head, "sph", Vector3(0.03, 0.07, 0.05), Vector3(sx * 0.112, 0.16, 0.01), skin, "skin")
		_r(head, "sph", Vector3(0.042, 0.026, 0.02), Vector3(sx * 0.048, 0.19, -0.112), Color(0.95, 0.94, 0.9), "armor")
		_r(head, "sph", Vector3(0.018, 0.018, 0.012), Vector3(sx * 0.048, 0.19, -0.122), Color(0.12, 0.09, 0.07), "armor")
		_box(head, Vector3(0.055, 0.014, 0.02), Vector3(sx * 0.05, 0.225, -0.115), hair)
	_r(head, "cyl", Vector3(0.035, 0.06, 0.04), Vector3(0, 0.15, -0.125), skin, "skin", Vector3(0.25, 0, 0), 0.7)
	_box(head, Vector3(0.06, 0.012, 0.012), Vector3(0, 0.095, -0.115), Color(0.45, 0.22, 0.2))
	_r(head, "blob", Vector3(0.24, 0.12, 0.27), Vector3(0, 0.29, 0.01), hair)
	_r(head, "blob", Vector3(0.23, 0.18, 0.08), Vector3(0, 0.2, 0.11), hair)
	# arms: sleeve, forearm, hand with a thumb
	arm_l = _pivot(model, Vector3(-0.27, 1.54, 0))
	arm_r = _pivot(model, Vector3(0.27, 1.54, 0))
	for am in [arm_l, arm_r]:
		_r(am, "cap", Vector3(0.12, 0.34, 0.13), Vector3(0, -0.15, 0), top)
		_r(am, "cap", Vector3(0.1, 0.3, 0.1), Vector3(0, -0.42, 0), skin if not lk.get("coat", false) else top, "skin" if not lk.get("coat", false) else "fabric")
		_r(am, "sph", Vector3(0.08, 0.1, 0.05), Vector3(0, -0.6, 0), skin, "skin")
		_r(am, "cap", Vector3(0.03, 0.06, 0.03), Vector3(0.035, -0.58, -0.02), skin, "skin", Vector3(0, 0, 0.5))
	if armed:
		_arm()


func _arm() -> void:
	if gun:
		return
	gun = _pivot(arm_r, Vector3(0, -0.62, -0.06))
	_box(gun, Vector3(0.05, 0.09, 0.22), Vector3(0, 0, -0.08), Color(0.16, 0.16, 0.17), "gunmetal")
	_box(gun, Vector3(0.04, 0.11, 0.05), Vector3(0, -0.06, 0.0), Color(0.1, 0.1, 0.1), "gunmetal")
	_r(gun, "cyl", Vector3(0.025, 0.12, 0.025), Vector3(0, 0.02, -0.24), Color(0.12, 0.12, 0.13), "gunmetal", Vector3(PI * 0.5, 0, 0))
	armed = true


func _relight() -> void:
	var a: Color = G.level.sample_light(global_position + Vector3(0, 1.0, 0)) * 1.2
	for m in mats:
		TexGen.set_amb(m, a)
	var lay: int = G.level.layer_at(global_position + Vector3(0, 1.0, 0))
	if lay != cur_layer:
		cur_layer = lay
		Lighting.apply_layer(self, lay)


# ----------------------------------------------------------- the story ----

func command(c: Array) -> void:
	match str(c[0]):
		"goto":
			mode = "goto"
			goal = G.level.cell_center(int(c[1]), int(c[2]))
			path_to = Vector3.INF
		"follow":
			mode = "follow"
			path_to = Vector3.INF
		"stay":
			mode = "idle"
		"cower":
			mode = "cower"
		"arm":
			_arm()
		"face":
			if G.alive_player():
				_face_to(G.player.global_position, 1.0)


func interact_label() -> String:
	return "TALK TO " + display


func interact_short() -> String:
	return "TALK"


func interact() -> void:
	if G.story:
		G.story.talk(id)


func can_interact() -> bool:
	return G.story != null and not G.story.busy


## Shot by the player (or caught in crossfire): flinch, complain.
func take_damage(_dmg: float, pos: Vector3, dir: Vector3) -> void:
	G.fx.blood(pos, -dir, false)
	if hurt_cd <= 0.0 and G.hud:
		hurt_cd = 3.0
		talk_t = 1.5
		G.hud.subtitle(display, HURT_LINES[randi() % HURT_LINES.size()], col, 2.0)


# ------------------------------------------------------------ movement ----

func _nav(target: Vector3, dt: float) -> Vector3:
	repath_t -= dt
	if path_to == Vector3.INF or path_to.distance_to(target) > 1.5 or repath_t <= 0.0:
		path_to = target
		repath_t = 1.2
		path = G.level.find_path(global_position, target)
		path_i = 0
	if path.is_empty():
		var d := target - global_position
		d.y = 0.0
		return d.normalized() if d.length() > 0.6 else Vector3.ZERO
	while path_i < path.size() - 1 and Vector2(path[path_i].x - global_position.x, path[path_i].z - global_position.z).length() < 0.7:
		path_i += 1
	var to := path[path_i] - global_position
	to.y = 0.0
	if path_i == path.size() - 1 and to.length() < 0.6:
		return Vector3.ZERO
	return to.normalized()


func _face_to(p: Vector3, k: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-d.x, -d.z), clampf(k, 0.0, 1.0))


func _physics_process(dt: float) -> void:
	talk_t -= dt
	hurt_cd -= dt
	spot_cd -= dt
	light_t -= dt
	if light_t <= 0.0:
		light_t = 0.3
		_relight()
	var move := Vector3.ZERO
	var pp: Vector3 = G.player.global_position if G.alive_player() else global_position
	var dp := Vector2(pp.x - global_position.x, pp.z - global_position.z).length()
	var spd := speed
	match mode:
		"goto":
			move = _nav(goal, dt)
			if move == Vector3.ZERO and Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 1.0:
				mode = "idle"
		"follow":
			if dp > 2.8:
				move = _nav(pp, dt)
				if dp > 7.0:
					spd = 5.6
				if dp > 18.0:
					_catch_up(pp)
	# make room when you walk into them
	if mode != "cower" and dp < 0.95 and G.alive_player():
		var away := global_position - pp
		away.y = 0.0
		move = (move + away.normalized() * 0.9).normalized() * 0.8
	if armed and mode != "cower":
		_combat(dt)
	if side_t > 0.0:
		side_t -= dt
		if move.length() > 0.1:
			move = (move.normalized() * 0.35 + side_dir).normalized()
	velocity.x = move.x * spd
	velocity.z = move.z * spd
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0) if not is_on_floor() else -0.5
	move_and_slide()
	_check_stuck(move * spd, dt)
	# where to look: who they're shooting, whoever is talking to them, where they go
	if aim_at != null and is_instance_valid(aim_at) and fire_t < 0.6:
		_face_to(aim_at.global_position, dt * 10.0)
	elif move.length() > 0.1:
		_face_to(global_position + move, dt * 8.0)
	elif talk_t > 0.0 or dp < 4.0:
		_face_to(pp, dt * 4.0)
	_animate(dt, Vector2(velocity.x, velocity.z).length())


## Left far behind: while you're not looking, close the gap along the path
## (a follower never gets lost for good).
func _catch_up(pp: Vector3) -> void:
	var pl: Player = G.player
	if not pl.cam.is_position_behind(global_position + Vector3(0, 1, 0)):
		var q := PhysicsRayQueryParameters3D.create(pl.cam.global_position, global_position + Vector3(0, 1.2, 0), G.L_WORLD)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return
	var route: PackedVector3Array = G.level.find_path(global_position, pp)
	if route.size() < 3:
		return
	# the waypoint ~8 m short of the player, out of their sight
	for i in range(route.size() - 1, -1, -1):
		var wp: Vector3 = route[i]
		if wp.distance_to(pp) < 8.0:
			continue
		if not pl.cam.is_position_behind(wp + Vector3(0, 1, 0)):
			var q2 := PhysicsRayQueryParameters3D.create(pl.cam.global_position, wp + Vector3(0, 1.2, 0), G.L_WORLD)
			if get_world_3d().direct_space_state.intersect_ray(q2).is_empty():
				continue
		global_position = wp + Vector3(0, 0.1, 0)
		path_to = Vector3.INF
		return


## Walking into furniture and going nowhere: shove it, step around it.
func _check_stuck(want: Vector3, dt: float) -> void:
	if want.length() > 1.0 and Vector2(velocity.x, velocity.z).length() < 0.35 * want.length():
		stuck_t += dt
	else:
		stuck_t = maxf(0.0, stuck_t - dt * 2.0)
	if stuck_t < 0.5:
		return
	stuck_t = 0.0
	var fwd := Vector3(want.x, 0, want.z).normalized()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o = c.get_collider()
		if o is RigidBody3D and not (o as RigidBody3D).freeze and o.get("held") != true:
			var rb := o as RigidBody3D
			rb.sleeping = false
			rb.apply_central_impulse((fwd - c.get_normal()).normalized() * minf(rb.mass, 60.0) * 3.5 + Vector3(0, minf(rb.mass, 60.0), 0))
	side_dir = Vector3(-fwd.z, 0, fwd.x) * (1.0 if randf() < 0.5 else -1.0)
	side_t = 0.7
	repath_t = 0.0


func _combat(dt: float) -> void:
	fire_t -= dt
	if fire_t > 0.0:
		return
	fire_t = 0.25
	var eye := global_position + Vector3(0, 1.55, 0)
	var best: Enemy = null
	var bd := 24.0
	var space := get_world_3d().direct_space_state
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive or e.state in ["downed", "carried", "thrown", "dragged"]:
			continue
		var d := global_position.distance_to(e.global_position)
		if d >= bd:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, e.global_position + Vector3(0, 1.1 * e.bs, 0), G.L_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue
		bd = d
		best = e
	aim_at = best
	if best == null:
		return
	if spot_cd <= 0.0 and G.hud and randf() < 0.5:
		spot_cd = 9.0
		G.hud.subtitle(display, SPOT_LINES[randi() % SPOT_LINES.size()], col, 1.8)
	fire_t = randf_range(0.4, 0.75)
	var target := best.global_position + Vector3(randf_range(-0.2, 0.2), randf_range(0.9, 1.5) * best.bs, randf_range(-0.2, 0.2))
	var muzzle := gun.global_position if gun else eye
	G.sfx.play("pistol", muzzle, -5.0, 0.1)
	G.fx.muzzle(muzzle)
	if randf() < 0.7:
		G.fx.tracer(muzzle, target)
		best.take_damage(9.0, target, (target - muzzle).normalized())
	else:
		G.fx.tracer(muzzle, target + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)))


func _animate(dt: float, spd: float) -> void:
	if mode == "cower":
		model.position.y = lerpf(model.position.y, -0.5, dt * 5.0)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 1.4, dt * 5.0)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 1.4, dt * 5.0)
		arm_l.rotation.x = 2.6 + sin(Time.get_ticks_msec() * 0.02) * 0.08
		arm_r.rotation.x = 2.6
		head.rotation.x = 0.4
		return
	model.position.y = lerpf(model.position.y, 0.0, dt * 5.0)
	if spd > 0.3:
		walk_ph += dt * spd * 2.6
		var s := sin(walk_ph)
		leg_l.rotation.x = s * 0.6
		leg_r.rotation.x = -s * 0.6
		arm_l.rotation.x = -s * 0.45
		if not (armed and aim_at != null):
			arm_r.rotation.x = s * 0.45
		model.position.y = absf(cos(walk_ph)) * 0.04
	else:
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, dt * 8.0)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, dt * 8.0)
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.05, dt * 6.0)
		if not (armed and aim_at != null):
			arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.05, dt * 6.0)
	# arm up to shoot
	if armed and aim_at != null and is_instance_valid(aim_at):
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 1.5, dt * 10.0)
	# talking: little nods and hand gestures
	if talk_t > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		head.rotation.x = sin(t * 7.0) * 0.08
		arm_l.rotation.x = 0.5 + sin(t * 4.0) * 0.25
		arm_l.rotation.z = -0.2
	else:
		head.rotation.x = lerpf(head.rotation.x, 0.0, dt * 4.0)
		arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.0, dt * 4.0)
