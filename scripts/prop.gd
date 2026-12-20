class_name Prop
extends RigidBody3D
## Physics prop. Every kind is a rigid body that reacts to bullets, explosions,
## the player, enemies and the Kinetic Tether. Fast impacts make material
## sounds, hurt enemies, smash breakables and set off explosive barrels.

## shape: "box" (size) | "cyl" (r, h) | "parts" (list of [size, offset])
const KINDS := {
	"crate": {"shape": "box", "size": Vector3(1.1, 1.1, 1.1), "mass": 18.0, "hp": 30.0,
		"tex": "crate", "tint": Color(1, 1, 1), "mat": "wood", "breaks": true},
	"barrel": {"shape": "cyl", "r": 0.4, "h": 1.15, "mass": 30.0, "hp": 14.0,
		"tex": "barrel", "tint": Color(1, 1, 1), "mat": "metal", "explodes": true},
	"cardboard": {"shape": "box", "size": Vector3(0.55, 0.42, 0.5), "mass": 3.0, "hp": 6.0,
		"tex": "cardboard", "tint": Color(1, 1, 1), "mat": "soft", "breaks": true},
	"block": {"shape": "box", "size": Vector3(0.4, 0.2, 0.2), "mass": 10.0, "hp": -1.0,
		"tex": "concrete", "tint": Color(1.25, 1.25, 1.25), "mat": "concrete"},
	"can": {"shape": "cyl", "r": 0.12, "h": 0.26, "mass": 2.0, "hp": -1.0,
		"tex": "paintcan", "tint": Color(1, 1, 1), "mat": "metal"},
	"pipe": {"shape": "box", "size": Vector3(0.1, 0.1, 1.8), "mass": 7.0, "hp": -1.0,
		"tex": "gunmetal", "tint": Color(0.75, 0.7, 0.62), "mat": "metal"},
	"cabinet": {"shape": "box", "size": Vector3(0.5, 1.3, 0.6), "mass": 55.0, "hp": -1.0,
		"tex": "cabinet", "tint": Color(1, 1, 1), "mat": "metal"},
	"saw": {"shape": "saw", "r": 0.36, "h": 0.05, "mass": 6.0, "hp": -1.0,
		"tex": "grain", "tint": Color(1.35, 1.35, 1.4), "mat": "metal", "saw": true},
	"desk": {"shape": "parts", "parts": [
			[Vector3(1.4, 0.06, 0.7), Vector3(0, 0.72, 0)],
			[Vector3(0.06, 0.69, 0.66), Vector3(-0.65, 0.345, 0)],
			[Vector3(0.06, 0.69, 0.66), Vector3(0.65, 0.345, 0)],
			[Vector3(1.24, 0.4, 0.04), Vector3(0, 0.5, 0.3)]],
		"mass": 30.0, "hp": -1.0, "tex": "desk", "tint": Color(1, 1, 1), "mat": "wood"},
	"chair": {"shape": "parts", "parts": [
			[Vector3(0.46, 0.07, 0.46), Vector3(0, 0.46, 0)],
			[Vector3(0.46, 0.5, 0.06), Vector3(0, 0.74, 0.21)],
			[Vector3(0.06, 0.42, 0.06), Vector3(0, 0.21, 0)],
			[Vector3(0.5, 0.05, 0.08), Vector3(0, 0.03, 0)],
			[Vector3(0.08, 0.05, 0.5), Vector3(0, 0.03, 0)]],
		"mass": 8.0, "hp": -1.0, "tex": "fabric", "tint": Color(0.36, 0.38, 0.44), "mat": "metal"},
}

var kind := "crate"
var def: Dictionary
var hp := 30.0
var dead := false
var mat: ShaderMaterial
## every lit material on this prop (ambient follows the prop around)
var lit_mats: Array = []
var cur_layer := 0
var lt := 0.0
var last_speed := 0.0
var snd_cd := 0.0
var held := false
## approximate radius, used by the tether to know how far in front to hold it
var radius := 0.5
# sawblade state
var is_saw := false
var saw_fly_t := 0.0
var saw_hits := {}
var embedded := false
const SAW_CUT_SPEED := 7.0


func setup(k: String, pos: Vector3) -> void:
	kind = k
	def = KINDS[k]
	collision_layer = G.L_PROP
	collision_mask = G.L_WORLD | G.L_PROP | G.L_PLAYER | G.L_ENEMY | G.L_DEBRIS
	add_to_group("props")
	add_to_group("physics")
	mass = def.mass
	hp = def.hp
	linear_damp = 0.15
	angular_damp = 0.6
	var pm := PhysicsMaterial.new()
	pm.friction = 0.75
	pm.bounce = 0.05 if def.mat != "metal" else 0.15
	physics_material_override = pm
	contact_monitor = true
	max_contacts_reported = 3
	body_entered.connect(_on_body_entered)
	mat = TexGen.lit_mat(def.tex, def.tint)
	var bottom := 0.0
	match def.shape:
		"box":
			var s: Vector3 = def.size
			_add_box(s, Vector3.ZERO)
			bottom = s.y * 0.5
			radius = s.length() * 0.5
		"cyl":
			var r: float = def.r
			var h: float = def.h
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = r
			cyl.height = h
			cs.shape = cyl
			add_child(cs)
			var mi := MeshInstance3D.new()
			mi.mesh = TexGen.cylinder(r, h, 12)
			mi.material_override = mat
			add_child(mi)
			if k == "barrel":
				# raised ribs + lid
				var rib_mat := TexGen.lit_mat("gunmetal", Color(0.45, 0.12, 0.08))
				for ry in [-0.33, 0.33]:
					var rib := MeshInstance3D.new()
					rib.mesh = TexGen.cylinder(r * 1.04, 0.045, 12)
					rib.material_override = rib_mat
					rib.position.y = ry
					add_child(rib)
				var lid := MeshInstance3D.new()
				lid.mesh = TexGen.cylinder(r * 0.98, 0.03, 12)
				lid.material_override = TexGen.lit_mat("gunmetal", Color(0.5, 0.5, 0.52))
				lid.position.y = h * 0.5
				add_child(lid)
			bottom = h * 0.5
			radius = Vector2(r * 2.0, h).length() * 0.5
		"saw":
			is_saw = true
			var r: float = def.r
			var h: float = def.h
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = r * 0.92
			cyl.height = h
			cs.shape = cyl
			add_child(cs)
			var mi := MeshInstance3D.new()
			mi.mesh = TexGen.sawblade(r, h)
			mat.shader = TexGen._lit_shader("cull_disabled")
			mi.material_override = mat
			add_child(mi)
			bottom = h * 0.5
			radius = r
			# enemies don't block a flying blade; it cuts through them instead
			collision_mask = G.L_WORLD | G.L_PROP | G.L_PLAYER | G.L_DEBRIS
		"parts":
			var lo := Vector3(INF, INF, INF)
			var hi := -lo
			for part in def.parts:
				var ps: Vector3 = part[0]
				var po: Vector3 = part[1]
				lo = lo.min(po - ps * 0.5)
				hi = hi.max(po + ps * 0.5)
			# centre the parts on the body origin so the centre of mass is sane;
			# one collision shape per part, but all parts merged into ONE mesh
			var c := (lo + hi) * 0.5
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for part in def.parts:
				var ps: Vector3 = part[0]
				var po: Vector3 = (part[1] as Vector3) - c
				var cs2 := CollisionShape3D.new()
				var bs2 := BoxShape3D.new()
				bs2.size = ps
				cs2.shape = bs2
				cs2.position = po
				add_child(cs2)
				st.append_from(TexGen.bevel_box(ps, minf(0.035, minf(ps.x, minf(ps.y, ps.z)) * 0.25), 2.0), 0, Transform3D(Basis(), po))
			var pm_i := MeshInstance3D.new()
			pm_i.mesh = st.commit()
			pm_i.material_override = mat
			pm_i.visibility_range_end = 40.0
			add_child(pm_i)
			bottom = c.y - lo.y
			radius = (hi - lo).length() * 0.5
	if k == "cabinet":
		# drawer handles
		var hm := TexGen.lit_mat("gunmetal", Color(0.75, 0.76, 0.78))
		for dy in [0.38, 0.0, -0.38]:
			var hd := MeshInstance3D.new()
			hd.mesh = TexGen.bevel_box(Vector3(0.18, 0.04, 0.04), 0.01, 8.0)
			hd.material_override = hm
			hd.position = Vector3(0, dy, -0.31)
			add_child(hd)
	position = pos + Vector3(randf_range(-0.35, 0.35), bottom + 0.02, randf_range(-0.35, 0.35))
	rotation.y = randf() * TAU if k != "crate" else randf_range(-0.4, 0.4)
	if is_saw and randf() < 0.4:
		# some blades lean against things / stand on edge
		rotation.x = randf_range(-0.5, 0.5)
	for c in get_children():
		# small things and trims don't cast shadows (each caster costs a draw per shadow)
		if c is MeshInstance3D and (radius < 0.3 or c.material_override != mat):
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial:
			if not lit_mats.has(c.material_override):
				lit_mats.append(c.material_override)
	_relight()


func _add_box(s: Vector3, off: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	cs.position = off
	add_child(cs)
	var mi := MeshInstance3D.new()
	# crates keep full-face UVs (their texture has its own frame); the rest
	# get chamfered edges with planar texturing
	if kind == "crate":
		mi.mesh = TexGen.box(s)
	elif kind == "pipe":
		mi.mesh = TexGen.cylinder(s.x * 0.55, s.z, 10)
		mi.rotation.x = PI * 0.5
	else:
		mi.mesh = TexGen.bevel_box(s, minf(0.035, minf(s.x, minf(s.y, s.z)) * 0.25), 2.0)
	mi.material_override = mat
	mi.position = off
	mi.visibility_range_end = 40.0
	add_child(mi)


func _relight() -> void:
	if G.level:
		var p := global_position if is_inside_tree() else position
		var a: Color = G.level.sample_light(p) * 1.25
		for m in lit_mats:
			TexGen.set_amb(m, a)
		var lay: int = G.level.layer_at(p)
		if lay != cur_layer:
			cur_layer = lay
			Lighting.apply_layer(self, lay)


## Throw a sawblade flat and spinning, with a flatter arc than normal objects.
func launch_saw(dir: Vector3, speed: float) -> void:
	freeze = false
	sleeping = false
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	global_transform.basis = Basis(Vector3.UP, atan2(-flat.x, -flat.z))
	linear_velocity = dir * speed
	angular_velocity = Vector3(0, 32, 0)
	angular_damp = 0.0
	gravity_scale = 0.25
	saw_fly_t = 1.2
	# slice through enemies, bodies and gibs instead of bouncing off them
	collision_layer = G.L_BLADE
	collision_mask = G.L_WORLD | G.L_PROP
	saw_hits.clear()


func _end_flight() -> void:
	saw_fly_t = 0.0
	gravity_scale = 1.0
	angular_damp = 0.6
	collision_layer = G.L_PROP
	collision_mask = G.L_WORLD | G.L_PROP | G.L_PLAYER | G.L_DEBRIS


func _physics_process(dt: float) -> void:
	snd_cd -= dt
	if is_saw and saw_fly_t > 0.0:
		saw_fly_t -= dt
		if saw_fly_t <= 0.0:
			_end_flight()
	if sleeping or freeze:
		last_speed = 0.0
		return
	last_speed = linear_velocity.length()
	if is_saw and not held and last_speed > SAW_CUT_SPEED:
		_saw_cut(dt)
	lt -= dt
	if lt <= 0.0:
		lt = 0.3
		_relight()
	if global_position.y < -5.0:
		queue_free()


## A fast blade slices through any enemy (or ragdoll limb) it passes.
func _saw_cut(dt: float) -> void:
	for k in saw_hits.keys():
		saw_hits[k] -= dt
		if saw_hits[k] <= 0.0:
			saw_hits.erase(k)
	var p := global_position
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive or saw_hits.has(e):
			continue
		var ep: Vector3 = e.global_position
		var h := p.y - ep.y
		var top: float = e.top_height()
		if h < -0.2 or h > top + 0.3:
			continue
		if Vector2(p.x - ep.x, p.z - ep.z).length() < 0.62:
			saw_hits[e] = 0.5
			e.saw_hit(p, linear_velocity.normalized(), last_speed)
			G.sfx.play("saw_cut", p, 0.0, 0.1)
			# keeps going, a little slower, like it cut straight through
			linear_velocity *= 0.8
	for r in Ragdoll.active:
		if not is_instance_valid(r):
			continue
		for b in r.bodies:
			var part: RigidBody3D = r.bodies[b]
			if saw_hits.has(part) or not is_instance_valid(part):
				continue
			if part.global_position.distance_to(p) < 0.45 and r.sever_bone(b, linear_velocity.normalized()):
				saw_hits[part] = 1.0
				G.sfx.play("saw_cut", p, -3.0, 0.1)


func _on_body_entered(body: Node) -> void:
	if dead:
		return
	# a flying blade bites into walls and sticks there
	# (only when flying roughly level: a blade hitting the floor skids instead)
	if is_saw and not held and last_speed > 8.0 and (body is StaticBody3D) and not (body is Door) \
			and absf(linear_velocity.y) < last_speed * 0.6 and global_position.y > 0.12:
		# bite in at a slight tilt so the blade's face is visible
		var travel := linear_velocity.normalized()
		var tilt_axis := Vector3.UP.cross(travel)
		if tilt_axis.length() > 0.1:
			global_transform.basis = Basis(tilt_axis.normalized(), randf_range(0.25, 0.45)) * Basis(Vector3.UP, rotation.y)
		set_deferred("freeze", true)
		embedded = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_end_flight()
		G.sfx.play("saw_embed", global_position, -2.0, 0.1)
		G.fx.sparks(global_position, Vector3.UP, 6)
		return
	# impact speed counts whichever side was moving: a crate thrown at a
	# standing barrel must set it off just like a thrown barrel hitting a wall
	var other_speed := 0.0
	if body is RigidBody3D:
		var ls = body.get("last_speed")
		other_speed = float(ls) if ls != null else (body as RigidBody3D).linear_velocity.length()
	var impact := maxf(last_speed, other_speed)
	var sp := maxf(last_speed, other_speed * 0.5)
	if sp > 2.2 and snd_cd <= 0.0:
		snd_cd = 0.12
		G.sfx.play("thud_" + str(def.mat), global_position, clampf(-22.0 + sp * 2.2, -20.0, 2.0), 0.12)
	# a fast object hitting a breakable/explosive prop damages it directly
	# (the struck prop may be asleep and not report the contact itself)
	if body is Prop and last_speed > 9.0 and not held:
		var other: Prop = body
		if not other.dead and (other.def.get("breaks", false) or other.def.get("explodes", false)):
			other.take_damage(last_speed * 2.5, other.global_position, linear_velocity.normalized())
	# thrown objects hurt enemies
	if body is Enemy and last_speed > 6.0:
		var e: Enemy = body
		var dmg := minf(mass * (last_speed - 5.0) * 0.35, 160.0)
		e.take_damage(dmg, e.global_position + Vector3(0, 1.1, 0), linear_velocity.normalized())
		linear_velocity *= 0.5
	# hard hits smash breakables / set off barrels
	if impact > 9.0 and not held:
		if def.get("breaks", false) or def.get("explodes", false):
			var push := linear_velocity if last_speed >= other_speed else (body as RigidBody3D).linear_velocity
			take_damage(impact * 2.5, global_position, push.normalized())


func take_damage(dmg: float, pos: Vector3, dir: Vector3) -> void:
	if dead:
		return
	sleeping = false
	apply_impulse(dir * dmg * 0.45, pos - global_position)
	if def.mat == "wood" or def.mat == "soft":
		G.fx.debris(pos, 2)
	else:
		G.fx.sparks(pos, -dir, 3)
	if hp < 0.0:
		return
	hp -= dmg
	if hp <= 0.0:
		_destroy()


func _destroy() -> void:
	dead = true
	var p := global_position
	if def.get("explodes", false):
		queue_free()
		G.main.explode(p + Vector3(0, 0.3, 0), 5.0, 110.0)
		return
	G.sfx.play("break", p)
	G.fx.debris(p, 14 if kind == "crate" else 6)
	if kind == "crate" and randf() < 0.35:
		G.main.spawn_pickup("ammo" if randf() < 0.6 else "health", Vector3(p.x, 0.0, p.z))
	queue_free()
