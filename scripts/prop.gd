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
		"tex": "concrete", "tint": Color(1.1, 1.1, 1.1), "mat": "concrete"},
	"can": {"shape": "cyl", "r": 0.12, "h": 0.26, "mass": 2.0, "hp": -1.0,
		"tex": "paintcan", "tint": Color(1, 1, 1), "mat": "metal"},
	"pipe": {"shape": "box", "size": Vector3(0.1, 0.1, 1.8), "mass": 7.0, "hp": -1.0,
		"tex": "metal", "tint": Color(1.2, 1.1, 1.0), "mat": "metal"},
	"cabinet": {"shape": "box", "size": Vector3(0.5, 1.3, 0.6), "mass": 55.0, "hp": -1.0,
		"tex": "cabinet", "tint": Color(1, 1, 1), "mat": "metal"},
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
		"mass": 8.0, "hp": -1.0, "tex": "grain", "tint": Color(0.25, 0.27, 0.3), "mat": "metal"},
}

var kind := "crate"
var def: Dictionary
var hp := 30.0
var dead := false
var mat: StandardMaterial3D
var lt := 0.0
var last_speed := 0.0
var snd_cd := 0.0
var held := false
## approximate radius, used by the tether to know how far in front to hold it
var radius := 0.5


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
	mat = TexGen.lit_mat(def.tex)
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
			bottom = h * 0.5
			radius = Vector2(r * 2.0, h).length() * 0.5
		"parts":
			var lo := Vector3(INF, INF, INF)
			var hi := -lo
			for part in def.parts:
				var ps: Vector3 = part[0]
				var po: Vector3 = part[1]
				_add_box(ps, po)
				lo = lo.min(po - ps * 0.5)
				hi = hi.max(po + ps * 0.5)
			# centre the parts on the body origin so the centre of mass is sane
			var c := (lo + hi) * 0.5
			for ch in get_children():
				(ch as Node3D).position -= c
			bottom = c.y - lo.y
			radius = (hi - lo).length() * 0.5
	position = pos + Vector3(randf_range(-0.35, 0.35), bottom + 0.02, randf_range(-0.35, 0.35))
	rotation.y = randf() * TAU if k != "crate" else randf_range(-0.4, 0.4)
	_relight()


func _add_box(s: Vector3, off: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	cs.position = off
	add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.box(s)
	mi.material_override = mat
	mi.position = off
	add_child(mi)


func _relight() -> void:
	if G.level:
		var l: Color = G.level.sample_light(global_position if is_inside_tree() else position)
		mat.albedo_color = (def.tint as Color) * l * 1.25


func _physics_process(dt: float) -> void:
	snd_cd -= dt
	if sleeping:
		last_speed = 0.0
		return
	last_speed = linear_velocity.length()
	lt -= dt
	if lt <= 0.0:
		lt = 0.3
		_relight()
	if global_position.y < -5.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if dead:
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
