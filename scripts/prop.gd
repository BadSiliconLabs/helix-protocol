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
	"shield": {"shape": "box", "size": Vector3(0.78, 1.2, 0.07), "mass": 12.0, "hp": -1.0,
		"tex": "metal", "tint": Color(0.8, 0.82, 0.88), "mat": "metal"},
	"cardboard": {"shape": "box", "size": Vector3(0.55, 0.42, 0.5), "mass": 3.0, "hp": 6.0,
		"tex": "cardboard", "tint": Color(1, 1, 1), "mat": "soft", "breaks": true},
	"block": {"shape": "box", "size": Vector3(0.4, 0.2, 0.2), "mass": 10.0, "hp": -1.0,
		"tex": "concrete", "tint": Color(1.25, 1.25, 1.25), "mat": "concrete"},
	"can": {"shape": "cyl", "r": 0.12, "h": 0.26, "mass": 2.0, "hp": -1.0,
		"tex": "paintcan", "tint": Color(1, 1, 1), "mat": "metal"},
	"pipe": {"shape": "box", "size": Vector3(0.1, 0.1, 1.8), "mass": 7.0, "hp": -1.0,
		"tex": "gunmetal", "tint": Color(0.75, 0.7, 0.62), "mat": "metal"},
	"plate": {"shape": "box", "size": Vector3(0.5, 0.42, 0.08), "mass": 9.0, "hp": -1.0,
		"tex": "gunmetal", "tint": Color(0.2, 0.2, 0.22), "mat": "metal"},
	"charge": {"shape": "box", "size": Vector3(0.38, 0.26, 0.14), "mass": 4.0, "hp": -1.0,
		"tex": "fabric", "tint": Color(0.5, 0.48, 0.3), "mat": "soft"},
	"brain": {"shape": "box", "size": Vector3(0.32, 0.26, 0.3), "mass": 3.0, "hp": -1.0,
		"tex": "skin", "tint": Color(0.95, 0.55, 0.62), "mat": "soft"},
	"cell": {"shape": "box", "size": Vector3(0.34, 0.62, 0.34), "mass": 12.0, "hp": -1.0,
		"tex": "metal", "tint": Color(0.75, 0.78, 0.82), "mat": "metal"},
	"cabinet": {"shape": "box", "size": Vector3(0.5, 1.3, 0.6), "mass": 55.0, "hp": -1.0,
		"tex": "cabinet", "tint": Color(1, 1, 1), "mat": "metal"},
	# punted (or shot) its valve snaps: it flies like a rocket and goes off
	"canister": {"shape": "cyl", "r": 0.16, "h": 0.78, "mass": 8.0, "hp": -1.0,
		"tex": "barrel", "tint": Color(0.95, 0.3, 0.22), "mat": "metal", "rocket": true},
	# thrown hard (or shot) it discharges: lightning jumps enemy to enemy
	"shockcell": {"shape": "box", "size": Vector3(0.34, 0.5, 0.34), "mass": 10.0, "hp": -1.0,
		"tex": "metal", "tint": Color(0.42, 0.46, 0.55), "mat": "metal", "shock": true},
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
# pipes thrown by the tether fly point-first and nail bodies to things
var spear_t := 0.0
## streak + kill feedback after being launched by the tether
var trail_t := 0.0
## thrown by a Brute: it hurts the player on impact
var hostile_t := 0.0
var spear_vel := Vector3.ZERO
var spawn_pos := Vector3.ZERO
## breach charges: armed by the remote detonator; where the first ones lay
var armed := false
var lamp: MeshInstance3D
var lamp_t := 0.0
static var charge_homes: Array = []
## flying point-first on its own (blast, fall, a Brute's throw), not tether-launched
var natural := false
## any pipe this fast, travelling end first, is a spear
const NATURAL_SPEED := 11.0
var pinned: RigidBody3D
## a living enemy skewered on this spear (it follows the spear itself)
var pinned_enemy: Enemy
var pin_rel := Transform3D()
# paint cans
const PAINTS := [Color(0.85, 0.12, 0.1), Color(0.12, 0.35, 0.9), Color(0.95, 0.78, 0.1),
	Color(0.15, 0.75, 0.3), Color(0.92, 0.92, 0.9), Color(0.95, 0.45, 0.08), Color(0.6, 0.2, 0.75)]
var paint_col := Color.WHITE
var paint_mats: Array = []
var paint := 1.0
var leaks: Array = []        # [[local hole position, local outward normal]]
var leak_t := 0.0
var puddle_t := 0.0
var drip_t := 0.0
var puddle: MeshInstance3D
var puddle_size := 0.0
var lt := 0.0
var last_speed := 0.0
var snd_cd := 0.0
var held := false
## approximate radius, used by the tether to know how far in front to hold it
var radius := 0.5
# sawblade state
var is_saw := false
## how tall it stands (stacking)
var height := 1.0
## gas canister: burning (seconds left), the way it's going, wild (shot, not aimed)
var rocket_t := 0.0
var rocket_dir := Vector3.ZERO
var rocket_wild := false
var rocket_age := 0.0
## shock cell: recharging (seconds left), coil glow
const SHOCK_COL := Color(0.45, 0.8, 1.0)
var shock_cd := 0.0
var coil_mat: StandardMaterial3D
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
	# modelled props: the shape code below still makes the collision, the
	# placeholder mesh is swapped for the model further down
	var poly := PolyModels.has(k) and PolyModels.FIT.has(k) and str(G.settings.get("tex", "hd")) == "hd"
	var modeled := PropModels.has(k) and not poly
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
			if k == "can":
				# paint-coloured label and a dribble down the side show what's inside
				paint_col = PAINTS[randi() % PAINTS.size()]
				var lbl := MeshInstance3D.new()
				lbl.mesh = TexGen.cylinder(r * 1.03, h * 0.38, 12)
				lbl.material_override = TexGen.lit_mat("grain", paint_col)
				add_child(lbl)
				paint_mats.append(lbl.material_override)
				var lip := MeshInstance3D.new()
				lip.mesh = TexGen.cylinder(r * 0.9, 0.012, 12)
				lip.material_override = TexGen.lit_mat("grain", paint_col * 0.9)
				lip.position.y = h * 0.5 + (0.004 if not modeled else -0.007)
				add_child(lip)
				paint_mats.append(lip.material_override)
			if k == "barrel" and not modeled:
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
			st.generate_tangents()
			pm_i.mesh = st.commit()
			pm_i.material_override = mat
			pm_i.visibility_range_end = 80.0
			add_child(pm_i)
			bottom = c.y - lo.y
			radius = (hi - lo).length() * 0.5
	if k == "charge":
		add_to_group("charges")
		lamp = MeshInstance3D.new()
		lamp.mesh = TexGen.bevel_box(Vector3(0.07, 0.05, 0.05), 0.005, 4.0)
		lamp.material_override = TexGen.glow_mat(Color(0.3, 1.0, 0.4))
		lamp.position = Vector3(0.12, 0.15, 0)
		add_child(lamp)
		lamp.position = Vector3(0.0, 0.185, 0)
	if k == "brain":
		# an ooze's brain, ripped out: lumpy, wet, glowing veins
		for c in get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).mesh = TexGen.prim("blob", def.size, 1.0, 61)
		for v in 3:
			var vein := MeshInstance3D.new()
			vein.mesh = TexGen.prim("cyl", Vector3(0.025, 0.26, 0.025), 0.3)
			vein.material_override = TexGen.glow_mat(Color(0.5, 1.0, 0.75))
			vein.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
			add_child(vein)
	if k == "cell" and not modeled:
		# a power cell: glowing core bands, terminals on top
		var gm := TexGen.glow_mat(Color(0.35, 1.0, 0.7))
		for gy in [-0.16, 0.0, 0.16]:
			var band := MeshInstance3D.new()
			band.mesh = TexGen.bevel_box(Vector3(0.36, 0.04, 0.36), 0.005, 4.0)
			band.material_override = gm
			band.position.y = gy
			add_child(band)
		for tx in [-0.08, 0.08]:
			var term := MeshInstance3D.new()
			term.mesh = TexGen.bevel_box(Vector3(0.06, 0.06, 0.06), 0.01, 4.0)
			term.material_override = TexGen.lit_mat("gunmetal", Color(0.8, 0.6, 0.3))
			term.position = Vector3(tx, 0.34, 0)
			add_child(term)
	if k == "canister" and not poly:
		# a valve on top, a hazard band round the middle
		var vm := TexGen.lit_mat("gunmetal", Color(0.55, 0.55, 0.58))
		var neck := MeshInstance3D.new()
		neck.mesh = TexGen.cylinder(0.05, 0.08, 8)
		neck.material_override = vm
		neck.position.y = 0.43
		add_child(neck)
		var wheel := MeshInstance3D.new()
		wheel.mesh = TexGen.cylinder(0.09, 0.025, 10)
		wheel.material_override = vm
		wheel.position.y = 0.48
		add_child(wheel)
		var band := MeshInstance3D.new()
		band.mesh = TexGen.cylinder(0.165, 0.09, 12)
		band.material_override = TexGen.lit_mat("hazard", Color.WHITE)
		band.position.y = 0.12
		add_child(band)
		lit_mats.append(vm)
	if k == "shockcell":
		# glowing coils (they go dark while it recharges) and two terminals
		coil_mat = StandardMaterial3D.new()
		coil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		coil_mat.albedo_color = SHOCK_COL
		for gy in [-0.14, -0.04, 0.06, 0.16]:
			var ring := MeshInstance3D.new()
			ring.mesh = TexGen.bevel_box(Vector3(0.36, 0.035, 0.36), 0.005, 4.0)
			ring.material_override = coil_mat
			ring.position.y = gy
			add_child(ring)
		for tx in [-0.08, 0.08]:
			var term := MeshInstance3D.new()
			term.mesh = TexGen.cylinder(0.035, 0.09, 8)
			term.material_override = TexGen.lit_mat("gunmetal", Color(0.85, 0.65, 0.3))
			term.position = Vector3(tx, 0.29, 0)
			add_child(term)
	if k == "cabinet" and not modeled:
		# drawer handles
		var hm := TexGen.lit_mat("gunmetal", Color(0.75, 0.76, 0.78))
		for dy in [0.38, 0.0, -0.38]:
			var hd := MeshInstance3D.new()
			hd.mesh = TexGen.bevel_box(Vector3(0.18, 0.04, 0.04), 0.01, 8.0)
			hd.material_override = hm
			hd.position = Vector3(0, dy, -0.31)
			add_child(hd)
	# Poly Haven models (CC0 scans) replace the built ones; the collision
	# follows the model's real shape
	if poly:
		for c in get_children():
			if c is MeshInstance3D or c is CollisionShape3D:
				c.queue_free()
				remove_child(c)
		var kf := PolyModels.fit_scale(k)
		var ab: AABB = PolyModels.get_model(k)[1]
		var sz := ab.size * kf
		var pm2 := PolyModels.make(k, kf)
		pm2.visibility_range_end = 35.0 if sz.length() < 0.6 else 70.0
		pm2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sz.length() > 0.6 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pm2)
		for si in pm2.mesh.get_surface_count():
			lit_mats.append(pm2.get_surface_override_material(si))
		var pcs := CollisionShape3D.new()
		if PolyModels.FIT[k][2] == "cyl":
			var cy := CylinderShape3D.new()
			cy.radius = maxf(sz.x, sz.z) * 0.5
			cy.height = sz.y
			pcs.shape = cy
		else:
			var bx := BoxShape3D.new()
			bx.size = sz
			pcs.shape = bx
		add_child(pcs)
		bottom = sz.y * 0.5
		radius = sz.length() * 0.5
		height = sz.y
	position = pos + Vector3(randf_range(-0.35, 0.35), bottom + 0.02, randf_range(-0.35, 0.35))
	spawn_pos = position
	rotation.y = randf() * TAU if k != "crate" else randf_range(-0.4, 0.4)
	if is_saw and randf() < 0.4:
		# some blades lean against things / stand on edge
		rotation.x = randf_range(-0.5, 0.5)
	for c in get_children():
		# (small things vanish at a distance)
		if c is MeshInstance3D:
			(c as MeshInstance3D).visibility_range_end = 35.0 if radius < 0.3 else 70.0
		# small things and trims don't cast shadows (each caster costs a draw per shadow)
		if c is MeshInstance3D and (radius < 0.3 or c.material_override != mat):
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial:
			if not lit_mats.has(c.material_override):
				lit_mats.append(c.material_override)
	if modeled:
		for c in get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).material_override == mat:
				c.queue_free()
		var mm := MeshInstance3D.new()
		mm.mesh = PropModels.build(k)
		mm.visibility_range_end = 35.0 if radius < 0.3 else 70.0
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if radius >= 0.3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mm)
		for m2 in Mk.apply(mm, false):
			lit_mats.append(m2)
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
	mi.visibility_range_end = 80.0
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
func launch_saw(dir: Vector3, speed: float, up := Vector3.UP) -> void:
	freeze = false
	sleeping = false
	# the blade's face stays square to the thrower's view: edge-first along dir
	var y := (up - dir * up.dot(dir))
	if y.length() < 0.1:
		y = Vector3.UP - dir * dir.y
	y = y.normalized()
	var z := -dir.normalized()
	global_transform.basis = Basis(y.cross(z), y, z).orthonormalized()
	linear_velocity = dir * speed
	angular_velocity = y * 32.0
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
	if rocket_t > 0.0:
		_rocket_tick(dt)
	if shock_cd > 0.0:
		_shock_recharge(dt)
	if kind == "pipe":
		_spear_update(dt)
	elif kind == "charge":
		_charge_lamp(dt)
	hostile_t = maxf(0.0, hostile_t - dt)
	if trail_t > 0.0:
		trail_t -= dt
		# (not right in front of your face: the streak starts a few metres out)
		if linear_velocity.length() > 9.0 and not held and not (G.alive_player() and G.player.cam.global_position.distance_to(global_position) < 3.5):
			G.fx.trail(global_position)
	if not leaks.is_empty() and paint > 0.0:
		_leak(dt)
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
		if kind == "cell":
			# a quest item: comes back where it was first found
			global_position = spawn_pos + Vector3(0, 0.5, 0)
			linear_velocity = Vector3.ZERO
		else:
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
	# a burning canister goes off on whatever it hits
	if rocket_t > 0.0 and rocket_age > 0.12 and (last_speed > 4.0 or body is Enemy):
		if body is Enemy:
			# (a direct hit: the canister itself, then the blast)
			(body as Enemy).take_damage(70.0, global_position, linear_velocity.normalized())
		_rocket_boom()
		return
	# a shock cell thrown hard discharges where it lands
	if kind == "shockcell" and not held and shock_cd <= 0.0 and (last_speed > 6.5 or (body is Enemy and last_speed > 4.0)):
		discharge(global_position)
	# a flying blade bites into walls and sticks there
	# (only when flying roughly level: a blade hitting the floor skids instead)
	# (edge-first: walls, and floors too when thrown downward)
	if is_saw and not held and last_speed > 8.0 and (body is StaticBody3D) and not (body is Door) \
			and saw_fly_t > 0.0 and absf(global_transform.basis.y.dot(linear_velocity.normalized())) < 0.6:
		set_deferred("freeze", true)
		embedded = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_end_flight()
		G.sfx.play("saw_embed", global_position, -2.0, 0.1)
		G.fx.sparks(global_position, Vector3.UP, 6)
		return
	if spear_t > 0.0 and not held and _spear_hit(body):
		return
	# a thrown breach charge sticks to whatever it hits hard enough
	if kind == "charge" and not held and last_speed > 5.0 and body is StaticBody3D and not (body is Door):
		set_deferred("freeze", true)
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		G.sfx.play("thud_soft", global_position, 2.0, 0.1)
		return
	if hostile_t > 0.0 and body is Player and last_speed > 6.0:
		hostile_t = 0.0
		(body as Player).take_damage(clampf(mass * last_speed * 0.12, 10.0, 38.0), global_position)
	# a shield trooper's shield stops thrown things from the front
	if body is Enemy and last_speed > 6.0 and (body as Enemy).shield_blocks(global_position, linear_velocity):
		G.fx.sparks(global_position, -linear_velocity.normalized(), 8)
		G.sfx.play("thud_metal", global_position, 0.0, 0.1)
		linear_velocity = -linear_velocity * 0.3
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
		var was := e.alive
		var dmg := minf(mass * (last_speed - 5.0) * 0.35, 160.0)
		e.take_damage(dmg, e.global_position + Vector3(0, 1.1, 0), linear_velocity.normalized())
		linear_velocity *= 0.5
		if was and not e.alive and trail_t > 0.0:
			_kill_juice()
	# a thrown paint can (or one hit by something thrown) bursts
	if kind == "can" and impact > 7.5 and not held:
		var pv := linear_velocity if last_speed >= other_speed else (body as RigidBody3D).linear_velocity
		_burst(pv.normalized())
		return
	# hard hits smash breakables / set off barrels
	if impact > 9.0 and not held:
		if def.get("breaks", false) or def.get("explodes", false):
			var push := linear_velocity if last_speed >= other_speed else (body as RigidBody3D).linear_velocity
			take_damage(impact * 2.5, global_position, push.normalized())


func _charge_lamp(dt: float) -> void:
	lamp_t += dt
	if armed:
		lamp.material_override = TexGen.glow_mat(Color(1.0, 0.15, 0.1))
		lamp.visible = fmod(lamp_t, 0.5) < 0.3
	else:
		lamp.material_override = TexGen.glow_mat(Color(0.3, 1.0, 0.4))
		lamp.visible = true


## Breach charge: boom. Cracked walls close by give way.
func detonate() -> void:
	if dead:
		return
	dead = true
	var p := global_position
	remove_from_group("charges")
	G.main.explode(p, 4.5, 85.0)
	for bw in get_tree().get_nodes_in_group("breakwalls"):
		if is_instance_valid(bw) and Vector2(bw.global_position.x - p.x, bw.global_position.z - p.z).length() < 3.4:
			bw.breach()
	# never run out while a cracked wall still stands: spares turn up where the first ones were
	var walls := get_tree().get_nodes_in_group("breakwalls").filter(func(b): return is_instance_valid(b) and b.kind == "cracked" and not b.is_queued_for_deletion())
	if not walls.is_empty() and get_tree().get_nodes_in_group("charges").is_empty():
		for h in charge_homes:
			var np := Prop.new()
			G.main.world.add_child(np)
			np.setup("charge", h)
			np.global_position = h + Vector3(0, 0.3, 0)
		if G.hud and not charge_homes.is_empty():
			G.hud.message("MORE CHARGES WHERE YOU FOUND THE FIRST ONES")
	queue_free()


func take_damage(dmg: float, pos: Vector3, dir: Vector3) -> void:
	if dead:
		return
	sleeping = false
	apply_impulse(dir * dmg * 0.45, pos - global_position)
	if def.mat == "wood" or def.mat == "soft":
		G.fx.debris(pos, 2)
	else:
		G.fx.sparks(pos, -dir, 3)
	if kind == "can":
		# big hits (impacts, explosions, the lance) burst it; bullets punch holes
		if dmg >= 35.0:
			_burst(dir)
		else:
			_puncture(pos, dir)
		return
	if kind == "canister" and rocket_t <= 0.0:
		# shot: the valve goes, and off it spins on its own
		ignite(global_transform.basis.y * (1.0 if randf() < 0.5 else -1.0), true)
		if dmg >= 60.0:
			_rocket_boom()
		return
	if kind == "shockcell" and shock_cd <= 0.0 and dmg >= 8.0:
		discharge(global_position)
		return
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


# ---------------------------------------------------------------- paint ----

## A bullet hole: paint squirts out of it until the can runs dry.
func _puncture(pos: Vector3, dir: Vector3) -> void:
	if paint <= 0.0 or leaks.size() >= 4:
		return
	var lp := to_local(pos)
	var h: float = def.h
	var ln := Vector3(lp.x, 0.0, lp.z)
	if absf(lp.y) > h * 0.45 or ln.length() < 0.02:
		ln = Vector3(0, signf(lp.y), 0)
	ln = ln.normalized()
	leaks.append([ln * maxf(ln.dot(lp), 0.0) + Vector3(0, lp.y if ln.y == 0.0 else h * 0.5 * ln.y, 0), ln])
	G.fx.paint_spray(pos, -dir * 1.5 + (global_transform.basis * ln) * 1.5, paint_col, 6, 0.8)
	G.sfx.play("drip", pos, -4.0, 0.1)


func _leak(dt: float) -> void:
	paint -= dt * 0.05 * leaks.size()
	var pressure := clampf(paint * 1.4, 0.25, 1.0)
	leak_t -= dt
	if leak_t <= 0.0:
		leak_t = 0.07
		for L in leaks:
			var gp: Vector3 = global_transform * (L[0] as Vector3)
			var gn: Vector3 = (global_transform.basis * (L[1] as Vector3)).normalized()
			G.fx.paint_spray(gp, gn * 1.8 * pressure, paint_col, 1, 0.12)
	drip_t -= dt
	if drip_t <= 0.0:
		drip_t = randf_range(0.25, 0.5)
		G.sfx.play("drip", global_position, -14.0, 0.25)
	puddle_t -= dt
	if puddle_t <= 0.0:
		puddle_t = 0.3
		_grow_puddle(pressure)


## Paint pools on the floor where the jet lands.
func _grow_puddle(pressure: float) -> void:
	var L: Array = leaks[0]
	var gp: Vector3 = global_transform * (L[0] as Vector3)
	var gn: Vector3 = (global_transform.basis * (L[1] as Vector3)).normalized()
	var land := gp + Vector3(gn.x, 0, gn.z) * 0.35 * pressure
	var q := PhysicsRayQueryParameters3D.create(land + Vector3(0, 0.3, 0), land + Vector3(0, -3.0, 0), G.L_WORLD)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var at: Vector3 = r.position
	if puddle == null or not is_instance_valid(puddle) or not puddle.visible \
			or Vector2(puddle.global_position.x - at.x, puddle.global_position.z - at.z).length() > puddle_size * 0.4 + 0.15:
		puddle_size = 0.22
		puddle = G.fx.paint_splat(at, r.normal, paint_col, puddle_size)
	else:
		puddle_size = minf(puddle_size + 0.07, 1.4)
		puddle.scale = Vector3(puddle_size, puddle_size, 1.0)


## Burst: paint everywhere around, splats on the floor and nearby walls.
func _burst(dir: Vector3) -> void:
	if dead:
		return
	dead = true
	var p := global_position
	var amount := maxf(paint, 0.15)
	G.sfx.play("splat", p, 2.0, 0.1)
	G.fx.paint_spray(p, Vector3(0, 2.2, 0) + dir * 1.5, paint_col, int(34 * amount) + 6, 3.2)
	for e in G.enemies:
		if is_instance_valid(e) and e.alive and e is Ooze and (e as Ooze).center().distance_to(p) < (e as Ooze).radius + 2.5:
			(e as Ooze).dye_with(paint_col)
	G.fx.sparks(p, Vector3.UP, 3)
	var space := get_world_3d().direct_space_state
	# big pool under the can
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.2, 0), p + Vector3(0, -3.0, 0), G.L_WORLD)
	var r := space.intersect_ray(q)
	if not r.is_empty():
		G.fx.paint_splat(r.position, r.normal, paint_col, randf_range(1.1, 1.6) * (0.5 + 0.5 * amount))
	# splashes thrown outward, mostly along the direction it was travelling
	for i in int(12 * amount) + 3:
		var d := (Vector3(randf_range(-1, 1), randf_range(-0.9, 0.5), randf_range(-1, 1)).normalized() + dir * 0.7).normalized()
		var q2 := PhysicsRayQueryParameters3D.create(p, p + d * randf_range(1.5, 3.4), G.L_WORLD)
		var r2 := space.intersect_ray(q2)
		if not r2.is_empty():
			G.fx.paint_splat(r2.position, r2.normal, paint_col, randf_range(0.3, 0.8))
	queue_free()


# ---------------------------------------------------------------- spears ----

## Launch a pipe like a spear: point first, barely tumbling.
func launch_spear(dir: Vector3, speed: float) -> void:
	_unpin()
	freeze = false
	sleeping = false
	dir = dir.normalized()
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD
	global_transform.basis = Basis.looking_at(dir, up)
	linear_velocity = dir * speed
	angular_velocity = Vector3.ZERO
	gravity_scale = 0.3
	continuous_cd = true
	spear_t = 1.6
	natural = false
	spear_vel = linear_velocity


func _spear_update(dt: float) -> void:
	if pinned != null:
		if not is_instance_valid(pinned):
			pinned = null
		elif held:
			# pulled out with the tether: the body drops off
			_unpin()
		else:
			pinned.global_transform = global_transform * pin_rel
	if spear_t <= 0.0:
		_natural_spear()
		return
	spear_t -= dt
	if held or freeze:
		spear_t = 0.0
		natural = false
		return
	var v := linear_velocity
	if v.length() < 6.0 or spear_t <= 0.0:
		_end_spear()
		return
	spear_vel = v
	# keep flying point first, like an arrow (whichever end is leading)
	var f := v.normalized()
	var up := Vector3.UP if absf(f.y) < 0.95 else Vector3.FORWARD
	if global_transform.basis.z.dot(f) > 0.0:
		global_transform.basis = Basis.looking_at(-f, up)
	else:
		global_transform.basis = Basis.looking_at(f, up)
	angular_velocity = Vector3.ZERO


## Any pipe going fast enough, end first, impales whatever it meets: blown
## off the floor by a barrel, dropped off a gantry, hurled by a Brute...
func _natural_spear() -> void:
	if held or freeze or sleeping or pinned != null or pinned_enemy != null:
		return
	var v := linear_velocity
	var sp := v.length()
	if sp < NATURAL_SPEED:
		return
	if absf(global_transform.basis.z.dot(v / sp)) < 0.8:
		return
	spear_t = 0.6
	natural = true
	spear_vel = v
	continuous_cd = true


## A blast sends a nearby pipe flying point first (k: 0..1, how close).
func blast_spear(dir: Vector3, k: float) -> void:
	if held or freeze or dead or pinned != null or pinned_enemy != null:
		return
	launch_spear((dir + Vector3(0, 0.04, 0)).normalized(), lerpf(13.0, 26.0, k))
	natural = true
	trail_t = 0.5


func _end_spear() -> void:
	spear_t = 0.0
	natural = false
	gravity_scale = 1.0
	continuous_cd = false


## A flying spear hit something. Returns true if it handled the contact.
func _spear_hit(body: Node) -> bool:
	var speed := spear_vel.length()
	if speed < 9.0:
		return false
	var dir := spear_vel / speed
	var tip := global_position + dir * 0.9
	if body is Enemy:
		var e: Enemy = body
		if not e.alive:
			return true
		if e.state == "pinned":
			# already on a spear: this one hurts, and pins another limb
			if pinned_enemy == e or e.extra_pins.any(func(ep): return ep[0] == self):
				return true
			var lb := e.limb_at(tip)
			var was2 := e.alive
			e.take_damage(999.0 if lb == "head" else 25.0, tip, dir)
			G.fx.blood(tip, -dir, e.kind == "husk")
			G.sfx.play("gib", tip, 0.0, 0.1)
			if e.alive:
				e.add_pin(self, lb)
			elif was2:
				_kill_juice(0.09)
			linear_velocity = spear_vel * 0.85
			return true
		if e.shield_blocks(tip, dir):
			# glances off the shield
			G.fx.sparks(tip, -dir, 10)
			G.sfx.play("thud_metal", tip, 2.0, 0.1)
			linear_velocity = -spear_vel * 0.25
			_end_spear()
			return true
		# through the head: dead. Anywhere else, if they live through it, they
		# get carried along and nailed to whatever the spear hits
		var limb := e.limb_at(tip)
		var dmg := 999.0 if limb == "head" else (40.0 if e.kind == "warden" else 35.0)
		if pinned_enemy != null or pinned != null:
			dmg = 60.0
		var was := e.alive
		e.take_damage(dmg, tip, dir)
		G.fx.blood(tip, -dir, e.kind == "husk")
		G.sfx.play("gib", tip, 0.0, 0.1)
		if e.alive:
			if e.absorb_pin():
				# too big to nail with one: it goes in, he keeps coming
				pass
			elif pinned_enemy == null and pinned == null:
				add_collision_exception_with(e)
				pinned_enemy = e
				e.pin_to(self, tip, limb)
				for o in G.enemies:
					if is_instance_valid(o) and o != e and o.alive and o.kind == "warden" and o.global_position.distance_to(e.global_position) < 15.0:
						o.say("spear")
						break
		else:
			if was:
				_kill_juice(0.09)
			if e.ragdoll and pinned == null and pinned_enemy == null:
				_pin_ragdoll(e.ragdoll, tip)
		# run straight through, carrying the body
		linear_velocity = spear_vel * 0.85
		return true
	if body is RagdollPart and pinned == null:
		var rp: RagdollPart = body
		var rd := rp.get_parent() as Ragdoll
		if rd:
			_pin_ragdoll(rd, tip)
		else:
			_pin_part(rp)
		G.fx.blood(tip, -dir, rp.goo)
		linear_velocity = spear_vel * 0.8
		return true
	if body is StaticBody3D and not (body is Door):
		# (a pipe that just tumbled in needs real speed to stick in concrete)
		if natural and speed < 14.0:
			_end_spear()
			return false
		# nail into the wall / floor
		set_deferred("freeze", true)
		global_position += dir * 0.28
		linear_velocity = Vector3.ZERO
		_end_spear()
		G.sfx.play("saw_embed", tip, 0.0, 0.1)
		G.fx.sparks(tip, -dir, 6)
		G.fx.decal(tip - dir * 0.02, -dir)
		return true
	return false


## Skewer the corpse: the bone nearest the tip rides on the spear, the rest
## of the body dangles from it through the joints.
func _pin_ragdoll(rd: Ragdoll, at: Vector3) -> void:
	var best: RigidBody3D = null
	var bd := INF
	for b in rd.bodies:
		var rb: RigidBody3D = rd.bodies[b]
		if b == "gun" or not is_instance_valid(rb):
			continue
		var d := rb.global_position.distance_to(at)
		if b == "chest" or b == "pelvis":
			d -= 0.25
		if d < bd:
			bd = d
			best = rb
	for b in rd.bodies:
		if is_instance_valid(rd.bodies[b]):
			add_collision_exception_with(rd.bodies[b])
	if best:
		_pin_part(best)


func _pin_part(rb: RigidBody3D) -> void:
	add_collision_exception_with(rb)
	var local := global_transform.affine_inverse() * rb.global_transform
	# slide it onto the shaft, a little behind the tip
	local.origin = Vector3(0, 0, clampf(local.origin.z, -0.6, 0.2))
	pin_rel = local
	pinned = rb
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	# (we may be inside a physics contact callback)
	rb.set_deferred("freeze", true)
	rb.global_transform = global_transform * pin_rel


func _unpin() -> void:
	if pinned and is_instance_valid(pinned):
		pinned.freeze = false
		pinned.sleeping = false
	pinned = null


# ------------------------------------------------------ inventory state ----

## Extra state saved with an inventory entry ("obj:<kind><tag>"), so a
## stored paint can comes back the same colour with the paint it had left.
func store_tag() -> String:
	if kind == "can":
		return "|%s|%.2f" % [paint_col.to_html(false), paint]
	return ""


func load_tag(tag: String) -> void:
	var f := tag.split("|", false)
	if kind == "can" and f.size() >= 2:
		paint_col = Color.html(f[0])
		paint = clampf(f[1].to_float(), 0.0, 1.0)
		if paint_mats.size() >= 2:
			TexGen.set_tint(paint_mats[0], paint_col)
			TexGen.set_tint(paint_mats[1], paint_col * 0.9)


## A launched object just killed something: freeze-frame, shake, hit marker.
func _kill_juice(secs := 0.06) -> void:
	G.main.hitstop(secs)
	if G.hud:
		G.hud.hitmarker(true, false)
	if G.alive_player():
		G.player.shake = minf(1.0, G.player.shake + 0.25)
		G.vibrate(45)


# -------------------------------------------------------- gas canister ----

## Punted by the tether: the valve snaps and it rockets off that way.
func launch_rocket(dir: Vector3, speed: float) -> void:
	held = false
	linear_velocity = dir * speed
	ignite(dir, false)


func ignite(dir: Vector3, wild: bool) -> void:
	if rocket_t > 0.0 or dead:
		return
	rocket_dir = dir.normalized()
	rocket_wild = wild
	rocket_t = 1.4 if wild else 2.2
	rocket_age = 0.0
	gravity_scale = 0.6 if wild else 0.12
	sleeping = false
	trail_t = rocket_t
	hostile_t = rocket_t
	G.sfx.play("whoosh", global_position, 2.0, 0.1)
	G.fx.sparks(global_position + global_transform.basis.y * 0.42, global_transform.basis.y, 10)


func _rocket_tick(dt: float) -> void:
	rocket_t -= dt
	rocket_age += dt
	if rocket_wild:
		# no one's aiming it: it wanders and tumbles
		rocket_dir = (rocket_dir + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.6), randf_range(-1, 1)) * dt * 5.0).normalized()
		apply_central_force(rocket_dir * mass * 30.0)
		angular_velocity = angular_velocity.lerp(Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12)), dt * 2.0)
	else:
		# it holds its line and picks up speed; nose first
		linear_velocity = linear_velocity.lerp(rocket_dir * 30.0, dt * 2.5)
		var b := Basis.looking_at(rocket_dir, Vector3.UP if absf(rocket_dir.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, -PI * 0.5)
		global_transform.basis = global_transform.basis.slerp(b.orthonormalized(), minf(1.0, dt * 10.0)).orthonormalized()
		angular_velocity = rocket_dir * 10.0
	# gas and flame out of the back
	var back := global_position - linear_velocity.normalized() * 0.45
	G.fx.spawn("smoke", back, -linear_velocity * 0.15 + Vector3(randf_range(-0.5, 0.5), 0.4, randf_range(-0.5, 0.5)), randf_range(0.5, 0.9), randf_range(0.18, 0.3), -0.2, 3.0)
	if randf() < 0.6:
		G.fx.spawn("fire", back, -linear_velocity * 0.1, 0.12, 0.22)
	if snd_cd <= 0.0:
		snd_cd = 0.22
		G.sfx.play("whoosh", global_position, -6.0, 0.15)
	if rocket_t <= 0.0:
		_rocket_boom()


func _rocket_boom() -> void:
	if dead:
		return
	dead = true
	rocket_t = 0.0
	G.main.explode(global_position, 4.2, 110.0)
	queue_free()


# ---------------------------------------------------------- shock cell ----

## Lightning from here to the nearest enemy, from it to the next, and so
## on (up to five): each takes a jolt and is stunned. Then it recharges.
func discharge(at: Vector3) -> void:
	if shock_cd > 0.0 or dead:
		return
	shock_cd = 4.0
	if coil_mat:
		coil_mat.albedo_color = SHOCK_COL * 0.15
	var hit: Array = []
	var from := at + Vector3(0, 0.3, 0)
	for hop in 5:
		var best: Enemy = null
		var bd := 7.0 if hop == 0 else 6.0
		for e in G.enemies:
			if not is_instance_valid(e) or not e.alive or hit.has(e):
				continue
			var d: float = (e.global_position + Vector3(0, 1.0, 0)).distance_to(from)
			if d < bd:
				bd = d
				best = e
		if best == null:
			break
		var to := best.global_position + Vector3(0, 1.1, 0)
		Prop.bolt(from, to)
		best.take_damage(30.0, to, (to - from).normalized())
		if best.alive and best.has_method("shock"):
			best.shock(2.6)
		G.fx.sparks(to, Vector3.UP, 10)
		hit.append(best)
		from = to
	if hit.is_empty():
		# nothing to jump to: it crackles at the ground round it
		for i in 4:
			var a := randf() * TAU
			Prop.bolt(at + Vector3(0, 0.3, 0), at + Vector3(cos(a) * 1.8, -0.1, sin(a) * 1.8))
	G.sfx.play("lance", at, 4.0, 0.1)
	G.sfx.play("eshot", at, 0.0, 0.2)
	G.fx.light(at + Vector3(0, 0.5, 0), SHOCK_COL, 6.0, 9.0, 0.25)
	G.fx.sparks(at, Vector3.UP, 14)
	if G.main:
		G.main.noise(at, 16.0)


func _shock_recharge(dt: float) -> void:
	shock_cd -= dt
	if coil_mat:
		var k := 1.0 - clampf(shock_cd / 4.0, 0.0, 1.0)
		coil_mat.albedo_color = SHOCK_COL * (0.15 + 0.6 * k + (0.25 if fmod(shock_cd, 0.5) < 0.1 else 0.0))
	if shock_cd <= 0.0:
		shock_cd = 0.0
		if coil_mat:
			coil_mat.albedo_color = SHOCK_COL
		G.sfx.play("click", global_position, -6.0, 0.1)


## A jagged lightning bolt from a to b, gone in a blink.
static func bolt(a: Vector3, b: Vector3) -> void:
	if G.main == null or G.main.world == null:
		return
	var root := Node3D.new()
	G.main.world.add_child(root)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.75, 0.92, 1.0)
	var n := 8
	var prev := a
	var side := (b - a).cross(Vector3.UP).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	var up := side.cross(b - a).normalized()
	for i in range(1, n + 1):
		var k := float(i) / n
		var p := a.lerp(b, k)
		if i < n:
			p += (side * randf_range(-1, 1) + up * randf_range(-1, 1)) * 0.28 * sin(k * PI)
		var seg := MeshInstance3D.new()
		seg.mesh = TexGen.box(Vector3(0.085, 0.085, prev.distance_to(p)))
		seg.material_override = gm
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(seg)
		seg.look_at_from_position((prev + p) * 0.5, p, Vector3.UP if absf((p - prev).normalized().y) < 0.95 else Vector3.RIGHT)
		prev = p
	root.get_tree().create_timer(0.18).timeout.connect(root.queue_free)
