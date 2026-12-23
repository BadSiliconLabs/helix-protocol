class_name OozeGlob
extends Node3D
## A glob of acid from a Spitter Ooze: arcs through the air, splashes on
## impact (hurting whoever is close) and leaves a pool that burns for a while.

var vel := Vector3.ZERO
var owner_ooze: Node = null
var life := 4.0
var pool_t := 0.0
var pool_pos := Vector3.ZERO
var mi: MeshInstance3D


func launch(from: Vector3, v: Vector3, by: Node) -> void:
	add_to_group("globs")
	global_position = from
	vel = v
	owner_ooze = by
	mi = MeshInstance3D.new()
	mi.mesh = TexGen.prim("sph", Vector3(0.22, 0.22, 0.22))
	mi.material_override = TexGen.glow_mat(Color(0.75, 1.0, 0.2))
	add_child(mi)


func _physics_process(dt: float) -> void:
	if pool_t > 0.0:
		pool_t -= dt
		# standing in the pool burns
		if G.alive_player() and not G.ghost and Vector2(G.player.global_position.x - pool_pos.x, G.player.global_position.z - pool_pos.z).length() < 1.1 and absf(G.player.global_position.y - pool_pos.y) < 1.0:
			G.player.take_damage(7.0 * dt, pool_pos)
		if randf() < dt * 6.0:
			G.fx.spawn("spark", pool_pos + Vector3(randf_range(-0.6, 0.6), 0.05, randf_range(-0.6, 0.6)), Vector3(0, 1.2, 0), 0.6, 0.06, -1.0)
		if pool_t <= 0.0:
			queue_free()
		return
	life -= dt
	vel.y -= 15.0 * dt
	var from := global_position
	var to := from + vel * dt
	var q := PhysicsRayQueryParameters3D.create(from, to, G.L_WORLD | G.L_PLAYER | G.L_ENEMY)
	if owner_ooze and is_instance_valid(owner_ooze):
		q.exclude = [(owner_ooze as CollisionObject3D).get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty() or life <= 0.0:
		_splash(r.position if not r.is_empty() else to)
		return
	global_position = to


func _splash(p: Vector3) -> void:
	mi.visible = false
	G.sfx.play("splat", p, 4.0, 0.2)
	G.fx.blood(p, Vector3.UP, true)
	if G.alive_player() and not G.ghost and G.player.global_position.distance_to(p) < 1.8:
		G.player.take_damage(14.0, p)
	for e in G.enemies:
		if is_instance_valid(e) and e.alive and e != owner_ooze and not (e is Ooze) and e.global_position.distance_to(p) < 1.8:
			e.take_damage(16.0, e.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	# a pool on the floor below
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -4.0, 0), G.L_WORLD)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	pool_pos = r.position if not r.is_empty() else p
	G.fx.paint_splat(pool_pos + Vector3(0, 0.02, 0), Vector3.UP, Color(0.6, 0.95, 0.15), 1.3)
	pool_t = 5.0
