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
var gun_light: SpotLight3D
# warden rifle handling
const UPPER_ARM := 0.3
const FOREARM := 0.31
var gun_rig: Node3D
var elbows := {}
var aim_k := 0.0
var recoil := 0.0
var aim_pitch := 0.0
## the corpse, once dead (so a spear can pin it)
var ragdoll: Ragdoll
var cur_layer := 0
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
	cs_body = cs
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
	_merge_parts()
	if kind == "warden":
		_pose_warden(0.0, 0.0)
	model.rotation.y = randf() * TAU
	fire_t = randf_range(0.8, 1.6)
	G.enemies.append(self)
	_relight()


# -------------------------------------------------------------- models ----

## Every model part is tagged with the ragdoll bone it belongs to:
## [mesh, bone, box size (null for glow-only parts with no collision)].
var parts: Array = []
# --- dismemberment
const BONES_OF := {"arm_l": ["arm_l"], "arm_r": ["arm_r"], "leg_l": ["thigh_l", "shin_l"],
	"leg_r": ["thigh_r", "shin_r"], "head": ["head"]}
const SEVER_COST := {"arm_l": 25.0, "arm_r": 25.0, "leg_l": 30.0, "leg_r": 30.0, "head": 999.0}
const STUMP := {"arm_l": "shoulder_l", "arm_r": "shoulder_r", "leg_l": "hip_l", "leg_r": "hip_r", "head": "neck"}
var lost := {}
var crawling := false
var armed := true
var melee_mult := 1.0
var aim_mult := 1.0
var bleed: Array = []
var cs_body: CollisionShape3D
## Joint anchor markers placed inside the model, by joint name.
var markers := {}


func _part(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, bone := "chest", texn := "armor", bev := 0.02) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, bev, 5.0)
	mi.set_meta("tex", texn)
	mi.set_meta("col", col)
	# draw distance: small details first (lots of parts = lots of draw calls on phones)
	var vol := size.x * size.y * size.z
	mi.visibility_range_end = 34.0 if vol > 0.004 else 16.0
	# only the big pieces cast shadows (each caster is a draw per shadowed lamp)
	if vol < 0.012:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	parts.append([mi, bone, size])
	return mi


func _glow(parent: Node3D, size: Vector3, pos: Vector3, col: Color, bone := "head") -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, 0.004, 5.0)
	mi.set_meta("glow", col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	mi.position = pos
	parent.add_child(mi)
	parts.append([mi, bone, null])


## The model is built from ~40 boxes. To keep draw calls down they are merged
## into one mesh per (parent pivot, bone, texture); the original boxes stay as
## invisible proxies so ragdolls and dismemberment still know every piece.
func _merge_parts() -> void:
	var groups := {}
	for p in parts:
		var mi: MeshInstance3D = p[0]
		var glow := mi.has_meta("glow")
		var key := "%d|%s|%s" % [mi.get_parent().get_instance_id(), p[1], "#glow" if glow else str(mi.get_meta("tex"))]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(p)
	var merged: Array = []
	for key in groups:
		var list: Array = groups[key]
		var first: MeshInstance3D = list[0][0]
		var parent := first.get_parent()
		var glow := first.has_meta("glow")
		var items: Array = []
		var vol := 0.0
		for p in list:
			var mi: MeshInstance3D = p[0]
			var col: Color = mi.get_meta("glow") if glow else mi.get_meta("col")
			items.append([mi.mesh, mi.transform, col, glow])
			if p[2] != null:
				vol += (p[2] as Vector3).x * (p[2] as Vector3).y * (p[2] as Vector3).z
			mi.mesh = null
		var out := MeshInstance3D.new()
		out.mesh = TexGen.merge(items)
		if glow:
			var gm := StandardMaterial3D.new()
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gm.vertex_color_use_as_albedo = true
			out.material_override = gm
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.visibility_range_end = 30.0
		else:
			var m := TexGen.lit_mat(str(first.get_meta("tex")), Color.WHITE)
			m.set_shader_parameter("vshade", 1.0)
			out.material_override = m
			mats.append([m, Color.WHITE])
			out.visibility_range_end = 34.0
			if vol < 0.012:
				out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(out)
		merged.append([out, list[0][1], null])
	parts.append_array(merged)


## Rifle pose (low ready on patrol, shouldered and aimed in a fight, recoil)
## and two-bone IK that keeps both hands on it.
func _pose_warden(dt: float, step: float) -> void:
	if gun_rig == null:
		return
	if not armed:
		# disarmed: fists up (the melee swing drives arm_r.rotation.x)
		for side in ["l", "r"]:
			if lost.has("arm_" + side):
				continue
			var arm: Node3D = arm_l if side == "l" else arm_r
			if side == "l" or wind < 0.0:
				arm.rotation = Vector3(0.9, 0, -0.15 if side == "l" else 0.15)
			(elbows[side] as Node3D).rotation = Vector3(1.1, 0, 0)
		return
	var want := 1.0 if alerted else 0.0
	aim_k = move_toward(aim_k, want, dt * 3.0) if dt > 0.0 else want
	recoil = move_toward(recoil, 0.0, dt * 9.0)
	if alerted and G.alive_player():
		var pp: Vector3 = G.player.global_position + Vector3(0, 1.3, 0)
		var gp := gun_rig.global_position
		var flat := Vector2(pp.x - gp.x, pp.z - gp.z).length()
		var tp := clampf(atan2(pp.y - gp.y, flat), -0.7, 0.7)
		aim_pitch = lerpf(aim_pitch, tp, minf(1.0, dt * 6.0)) if dt > 0.0 else tp
	var low_pos := Vector3(0.1, 1.3, -0.16)
	var low_rot := Vector3(-0.6, 0.55, 0.25)
	var aim_pos := Vector3(0.14, 1.47, -0.1)
	var aim_rot := Vector3(aim_pitch, 0.03, 0)
	gun_rig.position = low_pos.lerp(aim_pos, aim_k) + Vector3(0, absf(step) * 0.015, 0.05 * recoil)
	gun_rig.rotation = low_rot.lerp(aim_rot, aim_k) + Vector3(0.12 * recoil, 0, 0)
	var gt := gun_rig.transform
	if not lost.has("arm_r"):
		_ik(arm_r, elbows["r"], gt * Vector3(0, -0.1, -0.14), 1.0)
	if not lost.has("arm_l"):
		_ik(arm_l, elbows["l"], gt * Vector3(0, -0.03, -0.5), -1.0)


## Two-bone IK in model space: shoulder pivot -> elbow -> hand on target.
## Elbows bend down, outward and back.
func _ik(arm: Node3D, el: Node3D, target: Vector3, side: float) -> void:
	var s := arm.position
	var d := target - s
	var reach := UPPER_ARM + FOREARM - 0.005
	var l := clampf(d.length(), 0.08, reach)
	var n := d.normalized()
	var pole := Vector3(side * 0.7, -1.0, 0.35).normalized()
	var pv := pole - n * pole.dot(n)
	if pv.length() < 0.01:
		pv = Vector3(side, 0, 0)
	pv = pv.normalized()
	var ca := clampf((UPPER_ARM * UPPER_ARM + l * l - FOREARM * FOREARM) / (2.0 * UPPER_ARM * l), -1.0, 1.0)
	var e := s + n * (UPPER_ARM * ca) + pv * (UPPER_ARM * sqrt(1.0 - ca * ca))
	var t := s + n * l
	var ub := _limb_basis(e - s)
	arm.transform.basis = ub
	el.transform.basis = ub.inverse() * _limb_basis(t - e)


## A basis whose -Y runs along `dir` (limbs hang along -Y).
func _limb_basis(dir: Vector3) -> Basis:
	var y := -dir.normalized()
	var hint := Vector3(0, 0, 1)
	var z := hint - y * hint.dot(y)
	if z.length() < 0.05:
		z = Vector3(1, 0, 0) - y * y.x
	z = z.normalized()
	return Basis(y.cross(z), y, z)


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


## Warden: armoured security trooper.
func _build_warden() -> void:
	var plate := Color(0.66, 0.72, 0.8)
	var suit := Color(0.42, 0.46, 0.4)
	var dark := Color(0.26, 0.27, 0.3)
	var boot := Color(0.28, 0.25, 0.22)
	leg_l = _pivot(Vector3(-0.13, 0.95, 0))
	leg_r = _pivot(Vector3(0.13, 0.95, 0))
	for side in ["l", "r"]:
		var leg: Node3D = leg_l if side == "l" else leg_r
		var th: String = "thigh_" + side
		var sh: String = "shin_" + side
		_part(leg, Vector3(0.19, 0.47, 0.21), Vector3(0, -0.23, 0), suit, Vector3.ZERO, th, "fabric", 0.03)
		_part(leg, Vector3(0.16, 0.26, 0.05), Vector3(0, -0.2, -0.12), plate, Vector3(0.08, 0, 0), th, "armor", 0.015)
		_part(leg, Vector3(0.17, 0.13, 0.09), Vector3(0, -0.48, -0.11), plate, Vector3.ZERO, sh, "armor", 0.03)
		_part(leg, Vector3(0.2, 0.36, 0.22), Vector3(0, -0.7, 0), plate, Vector3.ZERO, sh, "armor", 0.04)
		_part(leg, Vector3(0.21, 0.12, 0.32), Vector3(0, -0.9, -0.04), boot, Vector3.ZERO, sh, "fabric", 0.03)
		_marker(leg, "hip_" + side, Vector3.ZERO)
		_marker(leg, "knee_" + side, Vector3(0, -0.48, 0))
	# pelvis + belt
	_part(model, Vector3(0.42, 0.2, 0.27), Vector3(0, 1.02, 0), suit, Vector3.ZERO, "pelvis", "fabric", 0.04)
	_part(model, Vector3(0.46, 0.07, 0.3), Vector3(0, 1.1, 0), dark, Vector3.ZERO, "pelvis", "gunmetal", 0.015)
	for px in [-0.14, 0.14]:
		_part(model, Vector3(0.1, 0.12, 0.07), Vector3(px, 1.03, -0.16), suit, Vector3.ZERO, "pelvis", "fabric", 0.02)
	# torso
	_part(model, Vector3(0.48, 0.5, 0.3), Vector3(0, 1.38, 0), suit, Vector3.ZERO, "chest", "fabric", 0.05)
	_part(model, Vector3(0.5, 0.36, 0.08), Vector3(0, 1.44, -0.16), plate, Vector3.ZERO, "chest", "armor", 0.035)
	_part(model, Vector3(0.36, 0.14, 0.06), Vector3(0, 1.18, -0.14), plate, Vector3.ZERO, "chest", "armor", 0.02)
	_part(model, Vector3(0.38, 0.42, 0.18), Vector3(0, 1.4, 0.24), dark, Vector3.ZERO, "chest", "gunmetal", 0.04)
	_part(model, Vector3(0.025, 0.42, 0.025), Vector3(0.14, 1.8, 0.28), dark, Vector3.ZERO, "chest", "gunmetal", 0.005)
	_glow(model, Vector3(0.05, 0.03, 0.02), Vector3(0.12, 1.52, 0.335), Color(1.0, 0.7, 0.25), "chest")
	_part(model, Vector3(0.3, 0.08, 0.26), Vector3(0, 1.63, 0), dark, Vector3.ZERO, "chest", "gunmetal", 0.02)
	# head
	_part(model, Vector3(0.14, 0.1, 0.14), Vector3(0, 1.66, 0), suit, Vector3.ZERO, "head", "fabric", 0.02)
	_part(model, Vector3(0.3, 0.3, 0.32), Vector3(0, 1.84, 0.01), plate, Vector3.ZERO, "head", "armor", 0.07)
	_glow(model, Vector3(0.24, 0.06, 0.03), Vector3(0, 1.86, -0.155), Color(0.35, 1.0, 0.85), "head")
	_part(model, Vector3(0.18, 0.12, 0.06), Vector3(0, 1.74, -0.15), dark, Vector3.ZERO, "head", "gunmetal", 0.02)
	_part(model, Vector3(0.08, 0.08, 0.09), Vector3(0.1, 1.72, -0.17), dark, Vector3(0, 0.5, 0), "head", "gunmetal", 0.015)
	_marker(model, "waist", Vector3(0, 1.12, 0))
	_marker(model, "neck", Vector3(0, 1.64, 0))
	# arms: upper arm on the shoulder pivot, forearm on an elbow pivot. Both
	# halves belong to the same ragdoll bone; _pose_warden() bends them with
	# two-bone IK every frame so the hands stay on the rifle.
	arm_l = _pivot(Vector3(-0.29, 1.55, 0))
	arm_r = _pivot(Vector3(0.29, 1.55, 0))
	for side in ["l", "r"]:
		var arm: Node3D = arm_l if side == "l" else arm_r
		var ab: String = "arm_" + side
		_part(arm, Vector3(0.19, 0.12, 0.21), Vector3(0, 0.02, 0), plate, Vector3.ZERO, ab, "armor", 0.04)
		_part(arm, Vector3(0.12, 0.3, 0.13), Vector3(0, -0.15, 0), suit, Vector3.ZERO, ab, "fabric", 0.03)
		var el := Node3D.new()
		el.position = Vector3(0, -UPPER_ARM, 0)
		arm.add_child(el)
		elbows[side] = el
		_part(el, Vector3(0.115, 0.1, 0.125), Vector3(0, -0.02, 0), suit, Vector3.ZERO, ab, "fabric", 0.025)
		_part(el, Vector3(0.13, 0.2, 0.14), Vector3(0, -0.13, 0), plate, Vector3.ZERO, ab, "armor", 0.03)
		_part(el, Vector3(0.1, 0.1, 0.11), Vector3(0, -FOREARM + 0.03, 0), dark, Vector3.ZERO, ab, "fabric", 0.025)
		_marker(arm, "shoulder_" + side, Vector3.ZERO)
	# rifle on its own rig (stock in the right shoulder), so it can aim and kick
	gun_rig = _pivot(Vector3(0.14, 1.44, -0.12))
	var gm := Color(0.36, 0.37, 0.4)
	_part(gun_rig, Vector3(0.06, 0.13, 0.05), Vector3(0, -0.02, 0.11), dark, Vector3.ZERO, "gun", "gunmetal", 0.012)
	_part(gun_rig, Vector3(0.05, 0.08, 0.2), Vector3(0, 0.0, 0.0), gm, Vector3.ZERO, "gun", "gunmetal", 0.012)
	_part(gun_rig, Vector3(0.07, 0.1, 0.3), Vector3(0, 0.02, -0.24), gm, Vector3.ZERO, "gun", "gunmetal", 0.015)
	_part(gun_rig, Vector3(0.05, 0.06, 0.12), Vector3(0, 0.1, -0.22), dark, Vector3.ZERO, "gun", "gunmetal", 0.01)
	_glow(gun_rig, Vector3(0.03, 0.03, 0.01), Vector3(0, 0.1, -0.285), Color(1.0, 0.4, 0.2), "gun")
	_part(gun_rig, Vector3(0.05, 0.16, 0.07), Vector3(0, -0.1, -0.3), dark, Vector3(0.15, 0, 0), "gun", "gunmetal", 0.01)
	_part(gun_rig, Vector3(0.045, 0.12, 0.06), Vector3(0, -0.08, -0.13), dark, Vector3(-0.3, 0, 0), "gun", "gunmetal", 0.01)
	_part(gun_rig, Vector3(0.075, 0.08, 0.26), Vector3(0, 0.02, -0.52), dark, Vector3.ZERO, "gun", "gunmetal", 0.012)
	for k in 3:
		_part(gun_rig, Vector3(0.078, 0.012, 0.03), Vector3(0, 0.066, -0.44 - k * 0.07), gm, Vector3.ZERO, "gun", "gunmetal", 0.004)
	_part(gun_rig, Vector3(0.035, 0.035, 0.2), Vector3(0, 0.03, -0.74), dark, Vector3.ZERO, "gun", "gunmetal", 0.008)
	_part(gun_rig, Vector3(0.05, 0.05, 0.06), Vector3(0, 0.03, -0.86), gm, Vector3.ZERO, "gun", "gunmetal", 0.01)
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.03, -0.9)
	gun_rig.add_child(muzzle)
	# rifle-mounted light: you see Wardens coming in the dark
	gun_light = SpotLight3D.new()
	gun_light.light_color = Color(0.75, 0.95, 1.0)
	gun_light.spot_range = 13.0
	gun_light.spot_angle = 17.0
	gun_light.spot_attenuation = 0.8
	gun_light.light_energy = 2.2
	gun_light.distance_fade_enabled = true
	gun_light.distance_fade_begin = 22.0
	gun_light.distance_fade_length = 6.0
	muzzle.add_child(gun_light)
	gun_light.position = Vector3(0, -0.06, 0.12)
	var lens := MeshInstance3D.new()
	lens.mesh = TexGen.box(Vector3(0.05, 0.05, 0.02))
	lens.material_override = TexGen.glow_mat(Color(0.85, 1.0, 1.0))
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.position = Vector3(0, -0.06, 0.12)
	muzzle.add_child(lens)


## Husk: a mutated lab worker. Hunched, ribs showing, long claws.
func _build_husk() -> void:
	var skin := Color(0.98, 0.9, 0.82)
	var rag := Color(0.6, 0.63, 0.57)
	var wound := Color(0.62, 0.2, 0.18)
	var bone := Color(0.95, 0.9, 0.78)
	leg_l = _pivot(Vector3(-0.14, 0.82, 0))
	leg_r = _pivot(Vector3(0.14, 0.82, 0))
	for side in ["l", "r"]:
		var leg: Node3D = leg_l if side == "l" else leg_r
		_part(leg, Vector3(0.18, 0.42, 0.2), Vector3(0, -0.205, 0), rag, Vector3.ZERO, "thigh_" + side, "fabric", 0.03)
		_part(leg, Vector3(0.13, 0.38, 0.14), Vector3(0, -0.6, 0), skin, Vector3.ZERO, "shin_" + side, "skin", 0.03)
		_part(leg, Vector3(0.15, 0.07, 0.25), Vector3(0, -0.79, -0.05), skin, Vector3.ZERO, "shin_" + side, "skin", 0.02)
		_marker(leg, "hip_" + side, Vector3.ZERO)
		_marker(leg, "knee_" + side, Vector3(0, -0.41, 0))
	_part(model, Vector3(0.4, 0.2, 0.25), Vector3(0, 0.88, 0), rag, Vector3.ZERO, "pelvis", "fabric", 0.04)
	var torso := _pivot(Vector3(0, 0.95, 0))
	torso.rotation.x = -0.55
	_part(torso, Vector3(0.44, 0.58, 0.3), Vector3(0, 0.32, 0), skin, Vector3.ZERO, "chest", "skin", 0.07)
	_part(torso, Vector3(0.47, 0.2, 0.33), Vector3(0, 0.08, 0), rag, Vector3.ZERO, "chest", "fabric", 0.04)
	for k in 3:
		_part(torso, Vector3(0.38, 0.035, 0.04), Vector3(0, 0.3 + 0.09 * k, -0.155), bone, Vector3.ZERO, "chest", "skin", 0.01)
	for k in 4:
		_part(torso, Vector3(0.06, 0.06, 0.05), Vector3(0, 0.18 + 0.13 * k, 0.16), bone, Vector3.ZERO, "chest", "skin", 0.015)
	_part(torso, Vector3(0.2, 0.18, 0.04), Vector3(0.1, 0.46, -0.16), wound, Vector3.ZERO, "chest", "skin", 0.01)
	_glow(torso, Vector3(0.06, 0.06, 0.04), Vector3(-0.15, 0.42, -0.15), Color(0.6, 1.0, 0.3), "chest")
	_glow(torso, Vector3(0.05, 0.05, 0.04), Vector3(0.17, 0.2, 0.12), Color(0.6, 1.0, 0.3), "chest")
	# head
	_part(torso, Vector3(0.27, 0.3, 0.32), Vector3(0, 0.82, -0.05), skin, Vector3.ZERO, "head", "skin", 0.06)
	_part(torso, Vector3(0.29, 0.05, 0.08), Vector3(0, 0.91, -0.18), skin, Vector3.ZERO, "head", "skin", 0.02)
	_part(torso, Vector3(0.2, 0.08, 0.16), Vector3(0, 0.65, -0.17), skin, Vector3(0.45, 0, 0), "head", "skin", 0.02)
	_part(torso, Vector3(0.16, 0.04, 0.02), Vector3(0, 0.7, -0.24), wound, Vector3.ZERO, "head", "skin", 0.005)
	_glow(torso, Vector3(0.06, 0.04, 0.02), Vector3(-0.07, 0.84, -0.22), Color(1.0, 0.75, 0.2), "head")
	_glow(torso, Vector3(0.06, 0.04, 0.02), Vector3(0.07, 0.84, -0.22), Color(1.0, 0.75, 0.2), "head")
	_marker(torso, "waist", Vector3(0, 0.0, 0))
	_marker(torso, "neck", Vector3(0, 0.63, -0.03))
	arm_l = _pivot(Vector3(-0.34, 1.32, -0.25))
	arm_r = _pivot(Vector3(0.34, 1.32, -0.25))
	for side in ["l", "r"]:
		var arm: Node3D = arm_l if side == "l" else arm_r
		var ab: String = "arm_" + side
		_part(arm, Vector3(0.12, 0.5, 0.12), Vector3(0, -0.25, 0), skin, Vector3.ZERO, ab, "skin", 0.03)
		_part(arm, Vector3(0.11, 0.45, 0.11), Vector3(0, -0.68, 0), skin, Vector3(0.1, 0, 0), ab, "skin", 0.03)
		_part(arm, Vector3(0.12, 0.1, 0.02), Vector3(0, -0.6, -0.06), wound, Vector3.ZERO, ab, "skin", 0.005)
		for cx in [-0.04, 0.0, 0.04]:
			_part(arm, Vector3(0.025, 0.2, 0.035), Vector3(cx, -0.98, -0.04), bone, Vector3(-0.3, 0, 0), ab, "skin", 0.006)
		_marker(arm, "shoulder_" + side, Vector3.ZERO)
	arm_l.rotation.x = 0.5
	arm_r.rotation.x = 0.5
	muzzle = _pivot(Vector3(0, 1.4, -0.6))


func _relight() -> void:
	if G.level == null:
		return
	var p := global_position if is_inside_tree() else position
	var l: Color = G.level.ambient_at(p)
	for m in mats:
		TexGen.set_amb(m[0], l)
	var lay: int = G.level.layer_at(p)
	if lay != cur_layer:
		cur_layer = lay
		Lighting.apply_layer(model, lay)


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
	if not G.alive_player() or G.ai_off:
		velocity = Vector3(0, velocity.y - 15.0 * dt, 0)
		move_and_slide()
		if kind == "warden":
			_pose_warden(dt, 0.0)
		return
	light_t -= dt
	if light_t <= 0.0:
		light_t = 0.25
		_relight()
	flinch = maxf(0.0, flinch - dt)
	_bleed(dt)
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
				var pher: bool = G.player.has_mut("pheromone")
				if dist < (2.5 if pher else 6.0) or (dist < (12.0 if pher else 26.0) and fwd.dot(dir_p) > 0.2):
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
	if not armed:
		# gun arm is gone: close in and brawl
		return _husk_think(dt, dist, dir_p)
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
				G.player.take_damage(randf_range(11.0, 15.0) * melee_mult, global_position)
				if G.alive_player() and G.player.has_mut("toxic"):
					# Toxic Blood: biting the player poisons the attacker
					G.fx.blood(global_position + Vector3(0, 1.2, 0), -dir_p, true)
					take_damage(30.0, global_position + Vector3(0, 1.0, 0), -dir_p)
	elif dist < 1.2:
		move = Vector3.ZERO
	return move


## Kinetic Shield: an orbiting object swats the shot out of the air.
func _shielded() -> bool:
	var p: Player = G.player
	if not p.has_mut("kinetic_shield"):
		return false
	var n := p.held_count()
	if n == 0 or randf() > minf(0.18 * n, 0.65):
		return false
	var blocker = p.orbit[randi() % p.orbit.size()] if not p.orbit.is_empty() else p.held_body
	if blocker and is_instance_valid(blocker):
		var bp: Vector3 = (blocker as Node3D).global_position
		G.fx.sparks(bp, (muzzle.global_position - bp).normalized(), 6)
		G.fx.tracer(muzzle.global_position, bp)
		G.sfx.play("impact", bp, -2.0, 0.2)
	return true


func _shoot(dist: float) -> void:
	var m := muzzle.global_position
	var pp: Vector3 = G.player.global_position + Vector3(0, 1.25, 0)
	var chance := clampf(0.8 - dist * 0.035, 0.15, 0.8) * aim_mult
	var pv: Vector3 = G.player.velocity
	if Vector2(pv.x, pv.z).length() > 5.0:
		chance *= 0.7
	G.sfx.play("eshot", m, -1.0)
	G.fx.muzzle(m)
	recoil = 1.0
	var target := pp
	var hit := randf() < chance
	if hit and _shielded():
		return
	if hit:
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
	if kind == "warden":
		_pose_warden(dt, s)
	if kind == "husk" and wind < 0.0:
		arm_l.rotation.x = 0.5 - s * 0.5
		arm_r.rotation.x = 0.5 + s * 0.5


# -------------------------------------------------------------- damage ----

# -------------------------------------------------------- dismemberment ----

func top_height() -> float:
	return 0.9 if crawling else 1.95


## A flying sawblade passed through us at world point `pos`. Work out what it
## hit from the height and side, cut that off, and keep living if we can.
func saw_hit(pos: Vector3, dir: Vector3, speed: float) -> void:
	if not alive:
		return
	if not alerted:
		alert()
	var h := pos.y - global_position.y
	var lat := (pos - global_position).dot(model.global_transform.basis.x)
	var side := "r" if lat > 0.0 else "l"
	var head_y := 1.6 if kind == "warden" else 1.36
	var leg_y := 0.85 if kind == "warden" else 0.75
	var limb := ""
	if crawling:
		var options := ["arm_l", "arm_r", "leg_l", "leg_r", "head"].filter(func(x): return not lost.has(x))
		if not options.is_empty():
			limb = options[randi() % options.size()]
	elif h > head_y:
		limb = "head"
	elif h < leg_y:
		limb = "leg_" + side
	elif absf(lat) > 0.14 and h > 1.0:
		limb = "arm_" + side
	if limb == "" or lost.has(limb):
		# straight through the torso
		take_damage(50.0, pos, dir)
		return
	sever(limb, dir, speed)
	hp -= SEVER_COST[limb]
	G.fx.blood(pos, dir, kind == "husk")
	if limb == "head" or hp <= 0.0:
		_die(dir, 120.0)
	else:
		flinch = 0.7
		G.sfx.play("warden_pain" if kind == "warden" else "husk_pain", global_position + Vector3(0, 1.2, 0))


func sever(limb: String, dir: Vector3, speed: float) -> void:
	lost[limb] = true
	var bones: Array = (BONES_OF[limb] as Array).duplicate()
	if limb == "arm_r" and kind == "warden":
		bones.append("gun")
	var gibs := {}
	var keep: Array = []
	for p in parts:
		if bones.has(p[1]):
			if not gibs.has(p[1]):
				gibs[p[1]] = []
			gibs[p[1]].append(p)
		else:
			keep.append(p)
	parts = keep
	for b in gibs:
		_spawn_gib(b, gibs[b], dir, speed)
	bleed.append([STUMP[limb], 4.0, 0.0])
	G.sfx.play("gib", global_position + Vector3(0, 1.0, 0), 0.0, 0.1)
	_update_abilities()


## The cut-off piece becomes a loose physics object.
func _spawn_gib(bone: String, list: Array, dir: Vector3, speed: float) -> void:
	var body := RagdollPart.new()
	body.bone = bone
	body.goo = kind == "husk"
	get_parent().add_child(body)
	body.global_transform = (list[0][0] as MeshInstance3D).global_transform
	body.collision_layer = G.L_DEBRIS
	body.collision_mask = G.L_WORLD | G.L_PROP | G.L_DEBRIS
	body.mass = 3.0 if bone == "gun" else 4.0
	body.linear_damp = 0.3
	body.angular_damp = 1.0
	body.radius = 0.4
	body.add_to_group("physics")
	for p in list:
		var mi: MeshInstance3D = p[0]
		var gt := mi.global_transform
		mi.get_parent().remove_child(mi)
		body.add_child(mi)
		mi.global_transform = gt
		if p[2] != null and ((p[2] as Vector3).x * (p[2] as Vector3).y * (p[2] as Vector3).z > 0.0015 or list.size() == 1):
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = p[2]
			cs.shape = bs
			cs.transform = mi.transform
			body.add_child(cs)
	body.linear_velocity = dir * speed * 0.45 + Vector3(randf_range(-1, 1), 2.5, randf_range(-1, 1))
	body.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))


func _update_abilities() -> void:
	var legs_lost := int(lost.has("leg_l")) + int(lost.has("leg_r"))
	var arms_lost := int(lost.has("arm_l")) + int(lost.has("arm_r"))
	crawling = legs_lost > 0
	if legs_lost > 0:
		speed = 0.9 if legs_lost == 1 else 0.6
	if kind == "warden":
		armed = not lost.has("arm_r")
		if not armed and gun_light:
			gun_light.get_parent().visible = false
		aim_mult = 0.5 if lost.has("arm_l") else 1.0
		melee_mult = [0.6, 0.45, 0.3][arms_lost]
	else:
		melee_mult = [1.0, 0.55, 0.25][arms_lost]
	if crawling:
		# drop to the floor and drag itself along
		model.rotation.x = -1.25
		model.position.y = 0.12
		var cap := cs_body.shape as CapsuleShape3D
		cap.height = 0.9
		cs_body.position.y = 0.45


func _bleed(dt: float) -> void:
	for b in bleed:
		b[1] -= dt
		b[2] -= dt
		if b[2] <= 0.0 and b[1] > 0.0 and markers.has(b[0]):
			b[2] = 0.12
			var at: Vector3 = (markers[b[0]] as Node3D).global_position
			G.fx.blood(at, Vector3(randf_range(-0.5, 0.5), 1.0, randf_range(-0.5, 0.5)), kind == "husk")
	bleed = bleed.filter(func(b): return b[1] > 0.0)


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
		TexGen.set_amb(m[0], Color(1.6, 1.25, 1.15))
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
	ragdoll = rd
	set_physics_process(false)
	# gene samples: husks are already half-mutated and carry more
	for i in (2 if kind == "husk" else 1):
		var gp := global_position + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		G.main.spawn_pickup("gene", Vector3(gp.x, 0.0, gp.z))
	if kind == "warden" and randf() < 0.6:
		G.main.spawn_pickup("ammo", Vector3(global_position.x, 0.0, global_position.z) - away.normalized() * 0.6)
