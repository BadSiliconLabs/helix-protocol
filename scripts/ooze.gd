class_name Ooze
extends Enemy
## The Ooze: a third faction. A mass of living jelly that flows across the
## floor, with a pulsing brain floating inside it. Only the brain (the core)
## can kill it: bullets and spears must reach it through the jelly; hits on
## the body just splash it, and the body regrows. Batter the body down and
## the core is exposed for a few seconds. Big blasts split it in two.
## It lashes out with a pseudopod, eats corpses to grow, and engulfs the
## helpless. It attacks Wardens, Husks and you alike.

const JELLY_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, ambient_light_disabled;
uniform vec4 col : source_color = vec4(0.4, 0.95, 0.6, 0.5);
uniform vec3 vel = vec3(0.0);
uniform float wob = 1.0;
uniform float hurt = 0.0;
uniform float thin = 0.0;
uniform vec4 amb : source_color = vec4(0.5, 0.5, 0.5, 1.0);
void vertex() {
	vec3 p = VERTEX;
	float w = sin(TIME * 3.1 + p.y * 7.0 + p.x * 5.0) * 0.06 + sin(TIME * 4.7 + p.z * 8.0 + p.y * 3.0) * 0.05;
	VERTEX += NORMAL * w * wob;
	// it sags onto the floor
	if (VERTEX.y < -0.25) {
		VERTEX.y = -0.25 + (VERTEX.y + 0.25) * 0.25;
		VERTEX.xz *= 1.12;
	}
	// and smears out in the direction it flows
	float s = dot(normalize(p + vec3(0.0001)), normalize(vel + vec3(0.0001)));
	VERTEX += vel * max(s, 0.0) * 0.35;
	VERTEX.y -= length(vel) * 0.08;
}
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = col.rgb * 0.35;
	EMISSION = col.rgb * (0.12 + fres * 0.9) * (amb.rgb + 0.35) + vec3(hurt, hurt * 0.15, 0.0);
	ALPHA = clamp(col.a * (1.0 - thin * 0.6) + fres * 0.35, 0.05, 0.92);
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
}
"""
static var _jelly_shader: Shader

var radius := 0.8
var core_hp := 60.0
var core_max := 60.0
var body_hp := 120.0
var body_max := 120.0
var exposed_t := 0.0
var jelly: MeshInstance3D
var jmat: ShaderMaterial
var core: MeshInstance3D
var core_pos := Vector3.ZERO
var blobs: Array = []        # [mesh, mat, lag position, offset]
var pod: Array = []          # pseudopod segments
var pod_t := 0.0             # >0: extending / retracting (seconds left)
var pod_target: Node3D = null
var pod_hit := false
var attack_cd := 0.0
var hurt_flash := 0.0
var melt_t := 0.0
var flow := Vector3.ZERO
var eat_t := 0.0
var split_gen := 0
var bs0 := 1.0
var spat := 0
## things caught in the jelly: [body, local offset, seconds until spat out]
var swallowed: Array = []
var swallow_cd := 0.0
## paint: dyed and gummed up for a while (slower, leaves a trail)
var dye := Color(0, 0, 0, 0)
var dye_t := 0.0
var trail_t := 0.0
const BASE_COL := Color(0.35, 0.95, 0.6, 0.48)
## variants: a spitter (lobs acid) and an armoured one (a crystal shell)
var spitter := false
var shell_hp := 0.0
var crystals: Array = []
var base_col := BASE_COL
var spit_cd := 2.0


func setup(k: String, pos: Vector3) -> void:
	kind = "ooze"
	variant = ""
	bs = {"ooze_small": 0.55, "ooze_big": 1.45}.get(k, 1.0)
	spitter = k == "ooze_spit"
	if spitter:
		base_col = Color(0.75, 0.95, 0.2, 0.5)
	_init_body(pos)
	if k == "ooze_armor":
		_grow_shell()
	for m in [jmat] + blobs.map(func(b): return b[1]):
		(m as ShaderMaterial).set_shader_parameter("col", base_col)


func _init_body(pos: Vector3) -> void:
	kind = "ooze"
	bs0 = bs
	radius = 0.8 * bs
	core_max = 60.0 * bs
	core_hp = core_max
	body_max = 120.0 * bs
	body_hp = body_max
	hp = core_hp
	speed = 2.3
	armed = false
	position = pos + Vector3(0, 0.05, 0)
	collision_layer = G.L_OOZE
	collision_mask = G.L_WORLD
	cs_body = CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius * 0.9
	cs_body.shape = sh
	cs_body.position.y = radius * 0.8
	add_child(cs_body)
	model = Node3D.new()
	add_child(model)
	if _jelly_shader == null:
		_jelly_shader = Shader.new()
		_jelly_shader.code = JELLY_SHADER
	# the brain inside (drawn first, through the jelly)
	core = MeshInstance3D.new()
	core.mesh = TexGen.prim("blob", Vector3(0.36, 0.3, 0.32) * bs, 1.0, 61)
	var cm := TexGen.lit_mat("skin", Color(0.95, 0.55, 0.62), Color(0.9, 0.5, 0.55))
	core.material_override = cm
	mats.append([cm, Color.WHITE])
	model.add_child(core)
	for k in 3:
		var vein := MeshInstance3D.new()
		vein.mesh = TexGen.prim("cyl", Vector3(0.025, 0.28, 0.025) * bs, 0.3)
		vein.material_override = TexGen.glow_mat(Color(0.5, 1.0, 0.75))
		vein.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		core.add_child(vein)
	# the jelly body and a few lagging lobes
	jelly = _jelly(radius * 2.0, Vector3(0, radius * 0.8, 0))
	jmat = jelly.material_override
	for k in 3:
		var r := radius * randf_range(0.55, 0.8)
		var m := _jelly(r * 2.0, Vector3.ZERO)
		m.top_level = true
		blobs.append([m, m.material_override, global_position, Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)) * radius])
	for k in 7:
		var seg := _jelly(radius * lerpf(0.5, 0.18, k / 6.0), Vector3.ZERO)
		seg.top_level = true
		seg.visible = false
		pod.append(seg)
	traits = {"reaction": randf_range(0.2, 0.4), "hunger": 1.0}
	# fluid rendering: one SDF volume replaces the jelly spheres (which keep
	# moving, invisibly, as the metaballs' skeleton)
	if bool(G.settings.get("ooze_sdf", true)):
		sdf_mode = true
		jelly.visible = false
		for b in blobs:
			(b[0] as MeshInstance3D).visible = false
	G.enemies.append(self)
	alive = true
	_relight()


func _jelly(d: float, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = d * 0.5
	sm.height = d
	sm.radial_segments = 20
	sm.rings = 12
	mi.mesh = sm
	var m := ShaderMaterial.new()
	m.shader = _jelly_shader
	m.set_shader_parameter("col", Color(0.35, 0.95, 0.6, 0.48))
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi)
	mats.append([m, Color.WHITE])
	return mi


func core_world() -> Vector3:
	return core.global_position


# ------------------------------------------------------------- damage ----

## Bullets and spears go through the jelly: only a line that passes the
## brain hurts it. Everything else splashes the body (which regrows).
func take_damage(dmg: float, hit_pos: Vector3, dir: Vector3) -> void:
	if not alive:
		return
	if shell_hp > 0.0:
		# the crystal shell: bullets just chip it; heavy hits and blasts crack it
		G.fx.sparks(hit_pos, -dir, 6)
		G.sfx.play("thud_metal", hit_pos, -2.0, 0.2)
		if dmg >= 20.0:
			shell_hp -= dmg
			if shell_hp <= 0.0:
				_shatter_shell(dir)
		if not alerted:
			alert()
		return
	var c := core_world()
	var to := c - hit_pos
	var along := to.dot(dir)
	var miss := (to - dir * along).length()
	var cr := 0.22 * bs
	var core_hit := along > -0.2 and miss < cr * 1.35
	if not alerted:
		alert()
	under_fire_t = 2.5
	G.fx.blood(hit_pos, -dir, true)
	if core_hit or exposed_t > 0.0:
		var k := 1.0 if core_hit else 0.5
		core_hp -= dmg * k * (1.5 if exposed_t > 0.0 else 1.0)
		hurt_flash = 0.25
		G.sfx.play("husk_pain", c, 2.0, 0.3)
		last_hit_head = core_hit
		if core_hp <= 0.0:
			_die(dir, dmg)
			return
	if not core_hit:
		var before := body_hp
		body_hp -= dmg
		G.sfx.play("splat", hit_pos, -4.0, 0.2)
		if body_hp <= 0.0 and before > 0.0:
			exposed_t = 3.0
			body_hp = 0.0
		_try_bud(dir)
		# a big blast splits it
		if dmg > 55.0 and bs > 0.75 and split_gen < 2:
			_split(dir)
	hp = core_hp


func _split(dir: Vector3) -> void:
	for k in 2:
		var o := Ooze.new()
		get_parent().add_child(o)
		o.split_gen = split_gen + 1
		o.tag = tag
		o.bs = bs * 0.6
		var side := Vector3(-dir.z, 0, dir.x).normalized() * (1.0 if k == 0 else -1.0)
		o._init_body(global_position + side * radius)
		o.velocity = side * 4.0 + Vector3(0, 3, 0)
		o.alert()
		o.threat = threat
	G.sfx.play("splat", global_position, 4.0, 0.1)
	G.fx.blood(global_position + Vector3(0, radius, 0), Vector3.UP, true)
	# the original keeps the brain, shrunk
	bs *= 0.75
	_rescale()


func _rescale() -> void:
	radius = 0.8 * bs
	(cs_body.shape as SphereShape3D).radius = radius * 0.9
	cs_body.position.y = radius * 0.8
	body_max = 120.0 * bs
	body_hp = minf(body_hp, body_max)


func _die(dir: Vector3, dmg: float) -> void:
	alive = false
	collision_layer = 0
	collision_mask = 0
	G.kills += 1
	G.sfx.play("husk_die", core_world(), 2.0)
	G.fx.blood(core_world(), Vector3.UP, true)
	G.fx.blood(core_world(), -dir, true)
	melt_t = 1.6
	for p in pod:
		p.visible = false
	if sdf_mode:
		# the brain bursts; drops fly; the jelly slumps into a puddle
		melt_t = MELT
		core.visible = false
		G.sfx.play("gib", core_world(), 2.0, 0.1)
		G.sfx.play("splat", core_world(), 4.0, 0.1)
		for i in 4:
			G.fx.blood(core_world(), Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)), true)
		for i in 9:
			var a := randf() * TAU
			drops.append([core_world(), Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 4.5) + Vector3(0, randf_range(2.5, 4.5), 0), radius * randf_range(0.1, 0.18), randf_range(1.8, 2.6)])
		var c: Color = jmat.get_shader_parameter("col")
		G.fx.paint_splat(global_position + Vector3(0, 0.02, 0), Vector3.UP, Color(c.r * 0.55, c.g * 0.55, c.b * 0.55), radius * 2.6)
	for s in swallowed:
		if is_instance_valid(s[0]):
			(s[0] as RigidBody3D).freeze = false
			remove_collision_exception_with(s[0])
	swallowed.clear()


## It sees from the top of its jelly, past whatever it has swallowed.
func _sees_point(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(center() + Vector3(0, radius * 0.6, 0), p, G.L_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func limb_at(_p: Vector3) -> String:
	return ""


## A spear sinks into the jelly instead of pinning it (unless it hits the brain).
func absorb_pin() -> bool:
	return true


func sever(_limb: String, _dir: Vector3, _speed: float) -> void:
	pass


func go_down() -> void:
	pass


func knock(dir: Vector3, sp: float) -> void:
	take_damage(sp * 1.5, global_position + Vector3(0, radius, 0), dir)
	velocity += Vector3(dir.x, 0, dir.z) * sp * 0.3


func shield_blocks(_p: Vector3, _d: Vector3) -> bool:
	return false


func top_height() -> float:
	return radius * 1.6


func _process(dt: float) -> void:
	if sdf_mode:
		_field_tick(dt)
		_gel_contact(dt)


var sdf_mode := false
# merging: two Oozes flow together into one (guest -> host)
var fuse_partner: Ooze = null
var guest: Ooze = null
var absorbing_into: Ooze = null
var absorb_t := 0.0
var fuse_cd := 6.0
# splitting: a bud pinches off while it's hurt
var bud: Ooze = null
var bud_from: Ooze = null
var bud_t := 0.0
var bud_cd := 4.0
var drops: Array = []   # [pos, vel, radius, life]
var drop_t := 0.0


## Feed the metaballs: the body (a main mass and a wider base that spreads
## on the floor), the lagging lobes, the pseudopod while it lashes, and
## drops that pinch off and fall as it moves.
func _own_balls(dt: float) -> PackedVector4Array:
	var b := PackedVector4Array()
	if not alive:
		return _death_balls(dt)
	var sc := jelly.scale
	var jp := jelly.global_position
	var r_main := radius * (sc.x + sc.y + sc.z) / 3.0 * 0.9
	b.append(Vector4(jp.x, jp.y, jp.z, r_main))
	var hv := Vector3(velocity.x, 0, velocity.z)
	var base := global_position + Vector3(0, radius * 0.32 * clampf(sc.y, 0.1, 1.0), 0) + hv * 0.12
	b.append(Vector4(base.x, base.y, base.z, radius * sc.x * 0.82))
	for lb in blobs:
		var mi: MeshInstance3D = lb[0]
		var rr: float = (mi.mesh as SphereMesh).radius * mi.scale.x
		if rr > 0.01:
			b.append(Vector4(mi.global_position.x, mi.global_position.y, mi.global_position.z, rr))
	for seg in pod:
		(seg as MeshInstance3D).visible = false
	# drops: pinch off the underside while it moves (or now and then at rest)
	drop_t -= dt
	var moving := hv.length() > 0.5
	if alive and drop_t <= 0.0 and drops.size() < 3:
		drop_t = randf_range(0.3, 0.6) if moving else randf_range(1.5, 3.0)
		var a := randf() * TAU
		var at := global_position + Vector3(cos(a), 0, sin(a)) * radius * 0.7 + Vector3(0, radius * 0.5, 0) - hv * 0.15
		drops.append([at, Vector3(cos(a), 0.6, sin(a)) * 0.6 - hv * 0.3, radius * randf_range(0.12, 0.2), randf_range(1.0, 1.6)])
	var fy := global_position.y - 0.02
	for d in drops:
		d[3] = float(d[3]) - dt
		var v: Vector3 = d[1]
		var p: Vector3 = d[0]
		v.y -= 9.0 * dt
		p += v * dt
		if p.y - float(d[2]) * 0.5 < fy:
			# landed: a bead on the floor that slowly soaks away
			p.y = fy + float(d[2]) * 0.5
			v = Vector3.ZERO
			d[2] = float(d[2]) * (1.0 - dt * 0.9)
		d[0] = p
		d[1] = v
		b.append(Vector4(p.x, p.y, p.z, float(d[2])))
	drops = drops.filter(func(d): return float(d[3]) > 0.0 and float(d[2]) > 0.02)
	return b


# ---------------------------------------------------------------- life ----

func _physics_process(dt: float) -> void:
	time += dt
	hurt_flash = maxf(0.0, hurt_flash - dt)
	if not alive:
		_melt(dt)
		return
	fuse_cd -= dt
	bud_cd -= dt
	if absorbing_into != null:
		_absorb_tick(dt)
		return
	if bud_from != null:
		bud_t -= dt
		if bud_t <= 0.0 or not is_instance_valid(bud_from):
			if is_instance_valid(bud_from):
				bud_from.bud = null
			bud_from = null
	light_t -= dt
	if light_t <= 0.0:
		light_t = 0.25
		_relight()
	exposed_t = maxf(0.0, exposed_t - dt)
	under_fire_t = maxf(0.0, under_fire_t - dt)
	attack_cd -= dt
	var wt: Water = G.level.water_at(global_position)
	var soak := (wt.y - global_position.y) if wt != null else 0.0
	if soak > 0.55:
		# it dissolves in open water: the jelly thins out and the brain shows
		body_hp -= dt * 32.0
		if randf() < dt * 8.0:
			G.fx.spawn("goo", global_position + Vector3(randf_range(-radius, radius), soak, randf_range(-radius, radius)), Vector3(0, 0.6, 0), 0.6, 0.12, 0.0, 1.2)
		if body_hp <= 0.0:
			body_hp = 0.0
			if exposed_t <= 0.0:
				exposed_t = 2.5
				G.sfx.play("splat", global_position, -2.0, 0.2)
	elif exposed_t <= 0.0:
		body_hp = minf(body_max, body_hp + dt * 14.0 * bs)
	var move := Vector3.ZERO
	if G.alive_player() and not G.ai_off:
		sense_t -= dt
		if sense_t <= 0.0:
			sense_t = randf_range(0.25, 0.4)
			_sense()
		move = _flock(_think(dt))
	_swallow_tick(dt)
	_dye_tick(dt)
	var spd := speed * (0.5 if exposed_t > 0.0 else 1.0) * (0.0 if pod_t > 0.0 else 1.0) * (0.55 if dye_t > 0.0 else 1.0) * (0.6 if soak > 0.55 else 1.0)
	var hv := move.normalized() * spd if move.length() > 0.01 else Vector3.ZERO
	velocity.x = lerpf(velocity.x, hv.x, minf(1.0, dt * 3.0))
	velocity.z = lerpf(velocity.z, hv.z, minf(1.0, dt * 3.0))
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0)
	move_and_slide()
	_check_stuck(hv, dt)
	_visuals(dt)


func _think(dt: float) -> Vector3:
	var fm := _fuse_think()
	if fm != Vector3.INF:
		return fm
	var t = threat
	if t != null and is_instance_valid(t) and not (t is Enemy and not t.alive):
		var d := global_position.distance_to((t as Node3D).global_position)
		# engulf the helpless
		if t is Enemy and (t.state == "downed" or t.state == "pinned") and d < radius + 0.9:
			t.take_damage(40.0 * dt * 4.0, t.global_position + Vector3(0, 0.6, 0), Vector3.UP)
			_grow(dt * 0.05)
			return Vector3.ZERO
		if d < 3.6 * maxf(bs, 0.7) and attack_cd <= 0.0 and threat_visible:
			_lash(t)
			return Vector3.ZERO
		if spitter and threat_visible and d > 4.5 and d < 20.0:
			spit_cd -= dt
			if spit_cd <= 0.0:
				_spit_acid(t)
			if d < 10.0:
				# keeps its distance
				return Vector3.ZERO
		move_to(target_pos(t))
		return nav_move()
	# nothing to fight: eat the dead
	eat_t -= dt
	for n in get_tree().get_nodes_in_group("ragdolls"):
		var rd := n as Ragdoll
		if rd == null or not rd.bodies.has("chest") or not is_instance_valid(rd.bodies["chest"]):
			continue
		var cp: Vector3 = (rd.bodies["chest"] as Node3D).global_position
		var dd := global_position.distance_to(cp)
		if dd < radius + 0.6:
			if eat_t <= 0.0:
				eat_t = 2.5
				G.sfx.play("splat", cp, 0.0, 0.2)
				G.fx.blood(cp, Vector3.UP, true)
				rd.queue_free()
				_grow(0.12)
			return Vector3.ZERO
		if dd < 14.0:
			move_to(cp)
			return nav_move()
	return Vector3(sin(time * 0.3), 0, cos(time * 0.23)) * 0.3


## Armoured: violet crystal plates grown all over the jelly.
func _grow_shell() -> void:
	shell_hp = 90.0 * bs
	base_col = Color(0.65, 0.4, 1.0, 0.45)
	var gm := TexGen.lit_mat("rock", Color(0.6, 0.45, 0.9), Color(0.7, 0.6, 1.0))
	mats.append([gm, Color.WHITE])
	for k in 9:
		var cr := MeshInstance3D.new()
		cr.mesh = TexGen.prim("cyl", Vector3(0.22, 0.42, 0.22) * bs, 0.1)
		cr.material_override = gm
		var th := TAU * k / 9.0
		var ph := randf_range(0.15, 1.2)
		var n := Vector3(cos(th) * sin(ph), cos(ph), sin(th) * sin(ph))
		cr.position = Vector3(0, radius * 0.8, 0) + n * radius * 0.9
		cr.basis = Basis.looking_at(-n, Vector3.FORWARD if absf(n.y) > 0.9 else Vector3.UP) * Basis(Vector3.RIGHT, -PI * 0.5)
		model.add_child(cr)
		crystals.append(cr)


func _shatter_shell(dir: Vector3) -> void:
	shell_hp = 0.0
	G.sfx.play("break", center(), 4.0, 0.1)
	for cr in crystals:
		var pr := Prop.new()
		get_parent().add_child(pr)
		pr.setup("block", (cr as Node3D).global_position)
		pr.global_position = (cr as Node3D).global_position
		pr.linear_velocity = ((cr as Node3D).global_position - center()).normalized() * 5.0 + dir * 2.0
		(cr as Node).queue_free()
	crystals.clear()
	base_col = BASE_COL
	jmat.set_shader_parameter("col", base_col)
	if G.hud:
		G.hud.message("SHELL SHATTERED")


## Spitter: lobs a glob of acid that splashes and leaves a burning pool.
func _spit_acid(t: Node3D) -> void:
	spit_cd = randf_range(2.2, 3.2)
	var from := center() + Vector3(0, radius * 0.5, 0)
	var to := (t as Node3D).global_position + Vector3(0, 0.4, 0)
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var tt := clampf(flat / 14.0, 0.4, 1.1)
	var v := Vector3((to.x - from.x) / tt, (to.y - from.y + 0.5 * 15.0 * tt * tt) / tt, (to.z - from.z) / tt)
	var g := OozeGlob.new()
	get_parent().add_child(g)
	g.launch(from, v, self)
	G.sfx.play("splat", from, 2.0, 0.3)


func _grow(k: float) -> void:
	if bs >= 1.6:
		return
	bs = minf(1.6, bs + k)
	core_max = 60.0 * bs
	core_hp = minf(core_max, core_hp + 15.0 * k * 10.0)
	_rescale()


## A pseudopod shoots out at the target and slaps it.
func _lash(t: Node3D) -> void:
	attack_cd = randf_range(1.4, 2.2)
	pod_t = 0.55
	pod_target = t
	pod_hit = false
	G.sfx.play("swipe", global_position + Vector3(0, radius, 0), 0.0, 0.2)
	for p in pod:
		p.visible = true


func _visuals(dt: float) -> void:
	# flow: the jelly smears along its motion; lobes trail behind it
	var hv := Vector3(velocity.x, 0, velocity.z)
	flow = flow.lerp(model.global_transform.basis.inverse() * hv * 0.25, minf(1.0, dt * 4.0))
	jmat.set_shader_parameter("vel", flow)
	jmat.set_shader_parameter("hurt", hurt_flash * 2.0)
	jmat.set_shader_parameter("thin", 1.0 if exposed_t > 0.0 else clampf(1.0 - body_hp / body_max, 0.0, 1.0) * 0.6)
	var squash := 1.0 + sin(time * 2.4) * 0.05
	jelly.scale = Vector3(squash, 1.0 / squash, squash) * (bs / bs0)
	for b in blobs:
		var want: Vector3 = global_position + (b[3] as Vector3) * bs + Vector3(0, radius * 0.45, 0) - hv * 0.25
		b[2] = (b[2] as Vector3).lerp(want, minf(1.0, dt * 3.5))
		(b[0] as MeshInstance3D).global_position = b[2]
		(b[0] as MeshInstance3D).scale = Vector3.ONE * (bs / bs0)
		(b[1] as ShaderMaterial).set_shader_parameter("vel", (want - (b[2] as Vector3)) * 0.5)
	# the brain bobs and pulses inside, drifting towards whatever it hunts
	var pulse := 1.0 + sin(time * 5.0) * 0.06 + hurt_flash * 0.5
	core_pos = core_pos.lerp(Vector3(sin(time * 0.9) * 0.12, radius * 0.85 + sin(time * 1.7) * 0.06, cos(time * 0.7) * 0.1) * 1.0, minf(1.0, dt * 2.0))
	core.position = core_pos
	core.scale = Vector3.ONE * pulse
	core.rotation.y += dt * 0.6
	if threat != null and is_instance_valid(threat):
		var to := (threat as Node3D).global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), dt * 2.0)
	# pseudopod
	if pod_t > 0.0:
		pod_t -= dt
		var ext := sin(clampf(1.0 - pod_t / 0.55, 0.0, 1.0) * PI)
		var from := global_position + Vector3(0, radius * 0.9, 0)
		var tgt: Vector3 = from - model.global_transform.basis.z * 3.0
		if pod_target != null and is_instance_valid(pod_target):
			tgt = pod_target.global_position + Vector3(0, 1.0, 0)
		var tip := from.lerp(tgt, ext)
		for i in pod.size():
			var f := float(i + 1) / pod.size()
			var p: Vector3 = from.lerp(tip, f) + Vector3(0, sin(f * PI) * 0.4 * ext, 0)
			(pod[i] as MeshInstance3D).global_position = p
		if not pod_hit and ext > 0.9 and pod_target != null and is_instance_valid(pod_target) and tip.distance_to(tgt) < 1.0:
			pod_hit = true
			var dir := (tgt - from).normalized()
			if pod_target == G.player:
				G.player.take_damage(15.0, global_position)
				G.player.velocity += dir * 5.0
			elif pod_target.has_method("take_damage"):
				pod_target.take_damage(22.0, tgt, dir)
			G.sfx.play("splat", tgt, 2.0, 0.2)
		if pod_t <= 0.0:
			for p in pod:
				p.visible = false


# ------------------------------------------------------ interactions ----

func center() -> Vector3:
	return global_position + Vector3(0, radius * 0.8, 0)


## Thrown things sink into the jelly and hang there... then get spat back.
## Paint cans burst inside and dye it; grenades go off inside (see inner_blast).
func _swallow_tick(dt: float) -> void:
	swallow_cd -= dt
	var c := center()
	if swallowed.size() < 3:
		for n in get_tree().get_nodes_in_group("physics"):
			var rb := n as RigidBody3D
			if rb == null or rb.freeze or rb.mass > 35.0 or rb.get("held") == true or rb is RagdollPart:
				continue
			if rb.global_position.distance_to(c) > radius * 1.2:
				continue
			if swallowed.any(func(s): return s[0] == rb):
				continue
			if rb is Prop and (rb as Prop).kind == "can":
				dye_with((rb as Prop).paint_col)
				(rb as Prop)._burst(Vector3.UP)
				continue
			rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			rb.set_deferred("freeze", true)
			add_collision_exception_with(rb)
			var off := (rb.global_position - c).limit_length(radius * 0.45)
			swallowed.append([rb, off, randf_range(1.8, 3.0)])
			G.sfx.play("splat", rb.global_position, -2.0, 0.2)
			break
	for i in range(swallowed.size() - 1, -1, -1):
		var s: Array = swallowed[i]
		var rb = s[0]
		if not is_instance_valid(rb):
			swallowed.remove_at(i)
			continue
		s[2] = float(s[2]) - dt
		var off: Vector3 = (s[1] as Vector3).rotated(Vector3.UP, dt * 0.8)
		s[1] = off
		(rb as Node3D).global_position = c + off + Vector3(0, sin(time * 2.0 + i) * 0.05, 0)
		(rb as Node3D).rotate_y(dt * 0.5)
		if float(s[2]) <= 0.0:
			swallowed.remove_at(i)
			_spit(rb)


func _spit(rb: RigidBody3D) -> void:
	spat += 1
	rb.freeze = false
	remove_collision_exception_with(rb)
	var tgt: Vector3 = (threat as Node3D).global_position + Vector3(0, 1.1, 0) if threat != null and is_instance_valid(threat) else center() - model.global_transform.basis.z * 6.0
	var dir := (tgt - rb.global_position).normalized()
	rb.global_position = center() + dir * (radius + 0.3)
	if rb is Prop and (rb as Prop).kind == "pipe":
		(rb as Prop).launch_spear(dir, 24.0)
	else:
		rb.linear_velocity = dir * 17.0 + Vector3(0, 1.5, 0)
	if rb is Prop:
		(rb as Prop).hostile_t = 2.0
		(rb as Prop).trail_t = 0.6
	G.sfx.play("whoosh", rb.global_position, 0.0, 0.1)
	G.sfx.play("splat", rb.global_position, 0.0, 0.2)


## A blast INSIDE the jelly (a swallowed grenade or barrel): nowhere for it to
## go but through the brain.
func inner_blast(dmg: float) -> void:
	exposed_t = 3.0
	body_hp = 0.0
	G.fx.blood(center(), Vector3.UP, true)
	take_damage(dmg * 3.0, core_world() + Vector3(0, 0, 0.3), Vector3(0, 0, -1))


## Paint dyes the jelly and gums it up: slower, leaves coloured tracks,
## and you can see it coming.
func dye_with(c: Color) -> void:
	dye = c if dye_t <= 0.0 else dye.lerp(c, 0.5)
	dye_t = 25.0
	G.sfx.play("splat", center(), 2.0, 0.1)


func _dye_tick(dt: float) -> void:
	if dye_t <= 0.0:
		return
	dye_t -= dt
	var k := clampf(dye_t / 3.0, 0.0, 1.0)
	var col := base_col.lerp(Color(dye.r, dye.g, dye.b, 0.8), 0.85 * k)
	for m in [jmat] + blobs.map(func(b): return b[1]) + pod.map(func(p): return p.material_override):
		(m as ShaderMaterial).set_shader_parameter("col", col)
	trail_t -= dt
	if trail_t <= 0.0 and Vector2(velocity.x, velocity.z).length() > 0.4:
		trail_t = 0.45
		G.fx.paint_splat(global_position + Vector3(0, 0.02, 0), Vector3.UP, dye, randf_range(0.5, 0.9) * bs)


## The tether can rip an exposed brain right out of the jelly.
func rip_core() -> Prop:
	if not alive or exposed_t <= 0.0:
		return null
	var p := core_world()
	core.visible = false
	core_hp = 0.0
	_die(Vector3.UP, 999.0)
	var pr := Prop.new()
	get_parent().add_child(pr)
	pr.setup("brain", p)
	pr.global_position = p
	G.sfx.play("gib", p, 4.0, 0.1)
	return pr


const MELT := 3.0


func _melt(dt: float) -> void:
	if sdf_mode:
		melt_t -= dt
		if melt_t <= 0.0:
			G.enemies.erase(self)
			for b in blobs:
				(b[0] as Node).queue_free()
			for p in pod:
				(p as Node).queue_free()
			queue_free()
		return
	melt_t -= dt
	var k := clampf(melt_t / 1.6, 0.0, 1.0)
	jelly.scale = Vector3(1.0 + (1.0 - k) * 0.8, k * 0.9 + 0.05, 1.0 + (1.0 - k) * 0.8) * (bs / bs0)
	jelly.position.y = radius * 0.8 * k
	core.position.y = lerpf(0.1, core_pos.y, k)
	jmat.set_shader_parameter("thin", 1.0 - k)
	for b in blobs:
		(b[0] as MeshInstance3D).scale = Vector3.ONE * (bs / bs0) * k
	if melt_t <= 0.0:
		G.enemies.erase(self)
		for b in blobs:
			(b[0] as Node).queue_free()
		for p in pod:
			(p as Node).queue_free()
		queue_free()


func _relight() -> void:
	if G.level == null:
		return
	var l: Color = G.level.ambient_at(global_position + Vector3(0, 0.6, 0))
	for m in mats:
		TexGen.set_amb(m[0], l)


# --------------------------------------------------- merging / budding ----

## Two Oozes that meet merge into one bigger one (now and then, more often
## when nothing is fighting them). Returns a move, or INF to carry on.
func _fuse_think() -> Vector3:
	return Vector3.INF
	if variant != "" or guest != null or bud != null or split_gen > 1:
		return Vector3.INF
	if fuse_partner != null:
		if not is_instance_valid(fuse_partner) or not fuse_partner.alive or fuse_partner.absorbing_into != null:
			fuse_partner = null
			return Vector3.INF
		var d := global_position.distance_to(fuse_partner.global_position)
		if d < (radius + fuse_partner.radius) * 0.95:
			# touching: the bigger one takes the smaller one in
			var host: Ooze = self if bs >= fuse_partner.bs else fuse_partner
			var g: Ooze = fuse_partner if host == self else self
			host.guest = g
			g.absorbing_into = host
			g.absorb_t = 1.1
			host.fuse_partner = null
			g.fuse_partner = null
			G.sfx.play("splat", host.center(), 2.0, 0.1)
			return Vector3.ZERO
		move_to(fuse_partner.global_position)
		return nav_move()
	if fuse_cd > 0.0:
		return Vector3.INF
	fuse_cd = randf_range(2.0, 4.0)
	var fighting := threat != null and is_instance_valid(threat) and threat_visible
	if randf() > (0.2 if fighting else 0.55):
		return Vector3.INF
	for e in G.enemies:
		if not is_instance_valid(e) or not (e is Ooze):
			continue
		var o: Ooze = e
		if o == self or not o.alive or o.variant != "" or o.fuse_partner != null or o.guest != null \
				or o.absorbing_into != null or o.bud_from != null or o.bud != null:
			continue
		if global_position.distance_to(o.global_position) > 8.0 or pow(pow(bs, 3) + pow(o.bs, 3), 1.0 / 3.0) > 1.7:
			continue
		fuse_partner = o
		o.fuse_partner = self
		return Vector3.INF
	return Vector3.INF


## Being taken in: slide into the host's body (its liquid draws ours), then
## be gone; the host grows by our volume and takes some of our strength.
func _absorb_tick(dt: float) -> void:
	var h := absorbing_into
	if not is_instance_valid(h) or not h.alive:
		absorbing_into = null
		return
	absorb_t -= dt
	var to := h.global_position - global_position
	velocity = Vector3(to.x, 0, to.z) * 2.2
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0)
	move_and_slide()
	_visuals(dt)
	jelly.scale = Vector3.ONE * (bs / bs0) * clampf(absorb_t / 1.1, 0.3, 1.0)
	if absorb_t <= 0.0:
		var nb := pow(pow(h.bs, 3) + pow(bs, 3), 1.0 / 3.0)
		h.core_max += core_hp * 0.6
		h.core_hp += core_hp * 0.6
		h.bs = nb
		h._rescale()
		h.body_hp = h.body_max
		h.guest = null
		G.sfx.play("splat", h.center(), 4.0, 0.1)
		G.fx.blood(h.center(), Vector3.UP, true)
		alive = false
		G.enemies.erase(self)
		for bb in blobs:
			(bb[0] as Node).queue_free()
		for pp in pod:
			(pp as Node).queue_free()
		queue_free()


## Badly hurt: a bud of jelly pinches off (a neck stretches and snaps) and
## crawls away to come at you from the side.
func _try_bud(dir: Vector3) -> void:
	if not alive or variant != "" or bs < 0.8 or split_gen > 1 or bud_cd > 0.0 or bud != null or absorbing_into != null:
		return
	if body_hp > body_max * 0.45 or randf() > 0.35:
		return
	bud_cd = 7.0
	var o := Ooze.new()
	get_parent().add_child(o)
	o.split_gen = split_gen + 1
	o.tag = tag
	o.bs = bs * 0.62
	var side := Vector3(-dir.z, 0, dir.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
	o._init_body(global_position + side * radius * 0.4)
	o.velocity = side * 3.2 + Vector3(0, 1.5, 0)
	o.bud_from = self
	o.bud_t = 0.75
	o.alert()
	o.threat = threat
	bud = o
	bs *= 0.84
	_rescale()
	G.sfx.play("splat", center(), 2.0, 0.1)


# ------------------------------------------------- the shared gel mass ----

## All Oozes are drawn together: those near each other share ONE volume,
## so their jelly flows together and apart as they move. Ran once a frame.
static var _pool: Array = []
static var _frame := -1
## which shared gel volume this Ooze is part of this frame
var cluster := -1


func _field_tick(dt: float) -> void:
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	var oz: Array = []
	for e in G.enemies:
		if is_instance_valid(e) and e is Ooze and (e as Ooze).sdf_mode and (e as Ooze).is_inside_tree():
			oz.append(e)
	var data := {}
	for o in oz:
		data[o] = [(o as Ooze)._own_balls(dt), (o as Ooze)._own_caps()]
	# clusters: close enough for their jelly to touch
	var seen := {}
	var clusters: Array = []
	for o in oz:
		if seen.has(o):
			continue
		var group: Array = [o]
		seen[o] = true
		var i := 0
		while i < group.size():
			var a: Ooze = group[i]
			for q in oz:
				if seen.has(q):
					continue
				var bq: Ooze = q
				var reach := (a.radius + bq.radius) * 2.2 + 1.2
				if a.global_position.distance_to(bq.global_position) < reach:
					seen[q] = true
					group.append(q)
			i += 1
		clusters.append(group)
	_pool = _pool.filter(func(n): return is_instance_valid(n))
	for ci in clusters.size():
		if ci >= _pool.size():
			var n := OozeSDF.new()
			G.main.world.add_child(n)
			_pool.append(n)
		var node: OozeSDF = _pool[ci]
		var group: Array = clusters[ci]
		for o in group:
			(o as Ooze).cluster = ci
		# each brain's main mass first, then lobes and drops, within budget
		var balls := PackedVector4Array()
		var extra := PackedVector4Array()
		var caps: Array = []
		var fy := INF
		var hurt := 0.0
		var lead: Ooze = group[0]
		for o in group:
			var ob: PackedVector4Array = data[o][0]
			for k in ob.size():
				if k < 2:
					balls.append(ob[k])
				else:
					extra.append(ob[k])
			caps.append_array(data[o][1])
			fy = minf(fy, (o as Ooze).global_position.y - 0.02)
			var hv = (o as Ooze).jmat.get_shader_parameter("hurt")
			hurt = maxf(hurt, float(hv) if hv != null else 0.0)
			if (o as Ooze).alive and not lead.alive:
				lead = o
		for x in extra:
			if balls.size() >= OozeSDF.MAXB:
				break
			balls.append(x)
		node.balls = balls
		node.caps = caps
		var m := node.mat
		for key in ["col", "thin"]:
			var val = lead.jmat.get_shader_parameter(key)
			if val != null:
				m.set_shader_parameter(key, val)
		m.set_shader_parameter("hurt", hurt)
		m.set_shader_parameter("amb", G.level.ambient_at(lead.global_position + Vector3(0, 0.6, 0)))
		node.commit(fy, maxf(lead.radius, 0.3) * 0.6)
	for ci in range(clusters.size(), _pool.size()):
		(_pool[ci] as Node3D).visible = false


## The pseudopod as tapered capsules: a rope of jelly out of the body.
func _own_caps() -> Array:
	var caps: Array = []
	for seg in pod:
		(seg as MeshInstance3D).visible = false
	if pod_t > 0.0 and alive:
		var pts: Array = [jelly.global_position]
		for i in [1, 3, 5, 6]:
			pts.append((pod[i] as MeshInstance3D).global_position)
		var rr := [0.5, 0.33, 0.24, 0.17, 0.11]
		for i in 4:
			var a: Vector3 = pts[i]
			var c: Vector3 = pts[i + 1]
			caps.append([Vector4(a.x, a.y, a.z, radius * rr[i]), Vector4(c.x, c.y, c.z, radius * rr[i + 1])])
	return caps


## Dead: the mass sags, spreads into a puddle on the floor and soaks away,
## while the drops flung out by the burst fall and bead.
func _death_balls(dt: float) -> PackedVector4Array:
	var b := PackedVector4Array()
	var k := clampf(1.0 - melt_t / MELT, 0.0, 1.0)
	var fy := global_position.y - 0.02
	var pop := sin(clampf(k / 0.08, 0.0, 1.0) * PI) * 0.15
	var sag := clampf(k * 3.0, 0.0, 1.0)
	var soak := clampf((k - 0.4) / 0.6, 0.0, 1.0)
	var spread := 1.0 + sag * 1.2
	var r := radius * spread * (1.0 - soak * 0.92) * (1.0 + pop)
	var gp := global_position
	b.append(Vector4(gp.x, lerpf(gp.y + radius * 0.8, fy - r * 0.8, sag), gp.z, r))
	for lb in blobs:
		var off: Vector3 = (lb[3] as Vector3) * (1.0 + sag * 1.6)
		var rr := radius * 0.6 * spread * (1.0 - soak)
		if rr > 0.02:
			b.append(Vector4(gp.x + off.x, fy - rr * 0.75 * sag, gp.z + off.z, rr))
	for d in drops:
		d[3] = float(d[3]) - dt
		var v: Vector3 = d[1]
		var p: Vector3 = d[0]
		v.y -= 9.0 * dt
		p += v * dt
		if p.y - float(d[2]) * 0.5 < fy:
			p.y = fy + float(d[2]) * 0.4
			v = Vector3.ZERO
			d[2] = float(d[2]) * (1.0 - dt * 0.7)
		d[0] = p
		d[1] = v
		b.append(Vector4(p.x, p.y, p.z, float(d[2])))
	drops = drops.filter(func(d): return float(d[3]) > 0.0 and float(d[2]) > 0.02)
	return b


## Brains in a colony move like a flock: keep apart inside the shared
## mass (separation), stay together (cohesion), go the same way (alignment).
func _flock(move: Vector3) -> Vector3:
	var sep := Vector3.ZERO
	var coh := Vector3.ZERO
	var ali := Vector3.ZERO
	var n := 0
	for e in G.enemies:
		if not is_instance_valid(e) or e == self or not (e is Ooze) or not (e as Ooze).alive:
			continue
		var o: Ooze = e
		var to := o.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > 7.0:
			continue
		n += 1
		coh += to
		ali += Vector3(o.velocity.x, 0, o.velocity.z)
		var keep := (radius + o.radius) * 1.15
		if d < keep:
			sep -= to.normalized() * (1.0 - d / keep) * 2.0
	if n == 0:
		return move
	coh /= n
	ali /= n
	var steer := sep + coh.normalized() * clampf(coh.length() / 6.0, 0.0, 1.0) * 0.35 + ali * 0.12
	if move.length() < 0.01:
		return steer * 0.6 if sep.length() > 0.05 else Vector3.ZERO
	return (move.normalized() + steer).limit_length(1.0)


## Anything wading in the jelly is slowed (see slow_at) and burned by it.
var gel_t := 0.0


func _gel_contact(dt: float) -> void:
	if not alive:
		return
	gel_t -= dt
	if gel_t > 0.0:
		return
	gel_t = 0.5
	var c := global_position
	if G.alive_player() and G.player.global_position.distance_to(c) < radius * 1.05 + 0.2 and G.player.global_position.y < c.y + radius * 1.6:
		G.player.take_damage(4.0 * bs, c)
		G.sfx.play("splat", G.player.global_position, -10.0, 0.2)
	for e in G.enemies:
		if is_instance_valid(e) and e is Enemy and not (e is Ooze) and (e as Enemy).alive and (e as Enemy).global_position.distance_to(c) < radius * 1.05 + 0.2:
			(e as Enemy).take_damage(5.0 * bs, (e as Enemy).global_position + Vector3(0, 0.5, 0), Vector3.UP)


## How much the jelly at p slows whoever is wading there (1 = not at all).
static func slow_at(p: Vector3) -> float:
	for e in G.enemies:
		if is_instance_valid(e) and e is Ooze and (e as Ooze).alive:
			var o: Ooze = e
			if p.distance_to(o.global_position) < o.radius * 1.05 + 0.2 and p.y < o.global_position.y + o.radius * 1.6:
				return 0.5
	return 1.0
