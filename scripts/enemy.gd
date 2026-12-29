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
var pounce_wind := 0.0
## a leg was cut off: toppling forward onto the floor (seconds left)
var cut_fall_t := 0.0
var cut_from := Vector2.ZERO
## downed with a wall right behind: sitting slumped against it
var slumped := false
var skitter := randf() * 1.3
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
var knees := {}
var husk_torso: Node3D
var step_phase_prev := 0.0
var yaw_prev := 0.0
var twitch_t := 0.0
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
# --- AI (humans: HumanBrain + Squad; monsters: _monster_think)
const MAG := 24
## normal | pinned (alive on a spear) | downed (human, out of the fight) | dragged
var state := "normal"
var brain: HumanBrain
var id := 0
var time := 0.0
## working memory: what we're fighting and where we last saw things
var threat: Node3D = null
var threat_visible := false
## Node3D -> {"pos": Vector3, "t": seconds}
var mem := {}
var disturbance := Vector3.INF
## somewhere to go when there's nothing better to do (a patrol's
## destination, a supply drop): walked to over the nav graph
var goto := Vector3.INF
var under_fire_t := 0.0
var squad_order := {}
var mag := MAG
var grenades := 1
var crouched := false
var reload_pose := -1.0
# navigation (A* over the level grid)
var nav_path := PackedVector3Array()
var nav_i := 0
var nav_goal := Vector3.INF
var nav_arrived := true
var nav_failed := false
var nav_repath_t := 0.0
# pinned alive on a spear
var pin_spear: Prop
var pin_local := Vector3.ZERO
var pin_limb := ""
var rip_t := 0.0
var pin_loose_t := 0.0
var pin_settled := false
## more spears through other limbs: [spear, limb]
var extra_pins: Array = []
var settle_t := 0.0
# humans: wounded
var conscious := true
var faint_t := 0.0
var bleedout_t := 0.0
var scream_t := 0.0
var dragger: Enemy = null
var sense_t := 0.0
## Personality: rolled per individual, so no two of the same kind act alike.
##   strength  (monsters) can it tear a pinned limb off / pull free
##   stalker   (monsters) creeps in, then sprints the last few metres
##   hunger    (monsters) gets distracted by downed humans
##   bravery   (humans)   cover vs. pushing, rescuing under fire, panic
##   aim       both: accuracy multiplier; reaction: how fast it reacts
##   toughness (humans)   fights on after losing a limb, lasts on a wall
##   chatty    (humans)   how often it talks on the radio
var traits := {}
var panic_t := 0.0
var speed_mul := 1.0
var lunge_cd := 0.0
var self_free_t := INF
var cur_layer := 0
var mats: Array = []
## "", "brute", "crawler", "shield", "marksman"
var variant := ""
## body build scale (brutes are huge, crawlers small)
var bs := 1.0
var has_shield := false
var shield_node: Node3D
var pins_taken := 0
var throw_t := 0.0
## the body as one skinned, textured mesh (see SkinnedBody / CharDefs)
var skin: SkinnedBody
## while building: parts made now are visible accessories (gun, claws, pack...),
## otherwise body parts are invisible proxies (ragdoll / gib collision only)
var acc := false
# transition animations: falling over (0..1), getting up (seconds left), crawling
var fall_t := 1.0
var getup_t := 0.0
var crawl_left := 0.0
# a hard hit: stagger back for a moment
var stagger_t := 0.0
## electrocuted (seconds left): rooted, convulsing, can't shoot
var shock_t := 0.0
var stagger_dir := Vector3.ZERO
## how hard he's being pushed while he staggers (a kick pushes harder)
const STAGGER_SP := 2.8
var stagger_sp := STAGGER_SP
## recently shoved: walls, other bodies and long drops hurt
var shoved_t := 0.0
var fall_vy := 0.0
# dying: a short crumple before the ragdoll takes over
var dying_t := 0.0
## vaulting over waist-high cover
var vault_t := 0.0
## the Hunter: armour plates that only the tether can tear off
var plates := 0
var plate_nodes: Array = []
var hp_max := 0.0
var taunt_t := 6.0
const HUNTER_LINES := ["SUBJECT SEVEN. YOU WILL COME WITH ME.", "YOU CANNOT HIDE FROM WHAT MADE YOU.", "I WAS BUILT FOR YOU.", "THERE IS NOWHERE LEFT TO RUN.", "COME HOME, SEVEN."]
var vault_v := Vector3.ZERO
var die_dir := Vector3.ZERO
var die_dmg := 0.0
## story levels: which scripted group this one belongs to
var tag := ""
## walking into something and not moving: kick it aside / step around it
var stuck_t := 0.0
var sidestep_t := 0.0
var sidestep_dir := Vector3.ZERO
var carried: Prop
## Brute: a body held overhead (a downed soldier, or a soldier's corpse = Ragdoll)
var carry_body: Node = null
## who the Brute means to throw it at
var throw_at: Node3D = null
## carried / thrown by a Brute
var carrier: Enemy = null
var hurl_t := 0.0
var hurl_hits := {}
var leap_t := 0.0
var shots_here := 0
var laser: MeshInstance3D
var aim_t := 0.0
var last_hit_head := false
var hit_flash := 0.0


## Variants within the two families. `kind` stays the family ("warden" =
## human, "husk" = monster), so all the shared behaviour applies; `variant`
## adds the type's own body and tricks.
const VARIANTS := {"brute": "husk", "crawler": "husk", "shield": "warden", "marksman": "warden", "hunter": "warden"}


func setup(k: String, pos: Vector3) -> void:
	variant = k if VARIANTS.has(k) else ""
	kind = VARIANTS.get(k, k)
	bs = {"brute": 1.45, "crawler": 0.86, "hunter": 1.22}.get(variant, 1.0)
	position = pos + Vector3(0, 0.05, 0)
	collision_layer = G.L_ENEMY
	collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY | G.L_PLAYER
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38 * maxf(bs, 1.0)
	cap.height = 1.95 * bs
	cs.shape = cap
	cs.position.y = 0.975 * bs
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
	_variant_body()
	_build_skin()
	_snap_accessories()
	_merge_parts()
	_make_blob()
	_roll_traits()
	_variant_stats()
	hp_max = hp
	if kind == "warden":
		_pose_warden(0.0, 0.0)
	model.rotation.y = randf() * TAU
	fire_t = randf_range(0.8, 1.6)
	if kind == "warden":
		brain = HumanBrain.new(self)
	if G.squad:
		id = G.squad.register(self)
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
	size *= bs
	pos *= bs
	var mi := MeshInstance3D.new()
	if acc or bone == "gun" or bone == "shield":
		mi.mesh = TexGen.bevel_box(size, bev, 5.0)
	mi.set_meta("tex", texn)
	mi.set_meta("col", col)
	# draw distance: small details first (lots of parts = lots of draw calls on phones)
	var vol := size.x * size.y * size.z
	mi.visibility_range_end = 80.0 if vol > 0.004 else 40.0
	# only the big pieces cast shadows (each caster is a draw per shadowed lamp)
	if vol < 0.012:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	parts.append([mi, bone, size])
	return mi


## A rounded part (see TexGen.prim): capsule / cylinder / ellipsoid / blob.
## `size` is the full extent (for ragdoll and dismemberment it counts as a box).
func _rp(parent: Node3D, kind: String, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, bone := "chest", texn := "armor", taper := 1.0, seed_i := 0) -> MeshInstance3D:
	size *= bs
	pos *= bs
	var mi := MeshInstance3D.new()
	if acc or bone == "gun" or bone == "shield":
		mi.mesh = TexGen.prim(kind, size, taper, seed_i)
	mi.set_meta("tex", texn)
	mi.set_meta("col", col)
	var vol := size.x * size.y * size.z
	mi.visibility_range_end = 80.0 if vol > 0.004 else 40.0
	if vol < 0.012:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	parts.append([mi, bone, size])
	return mi


## A rounded glowing bit (eye lenses, lamps).
func _rglow(parent: Node3D, kind: String, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, bone := "head") -> void:
	size *= bs
	pos *= bs
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.prim(kind, size)
	mi.set_meta("glow", col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	parts.append([mi, bone, null])


func _glow(parent: Node3D, size: Vector3, pos: Vector3, col: Color, bone := "head") -> void:
	size *= bs
	pos *= bs
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, 0.004, 5.0)
	mi.set_meta("glow", col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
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
		if mi.mesh == null:
			continue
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
			out.visibility_range_end = 70.0
		else:
			var m := TexGen.lit_mat(str(first.get_meta("tex")), Color.WHITE)
			m.set_shader_parameter("vshade", 1.0)
			out.material_override = m
			mats.append([m, Color.WHITE])
			out.visibility_range_end = 90.0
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
	var want := (0.25 if reload_pose >= 0.0 else 1.0) if alerted else 0.0
	aim_k = move_toward(aim_k, want, dt * 3.0) if dt > 0.0 else want
	recoil = move_toward(recoil, 0.0, dt * 9.0)
	if alerted and threat != null and is_instance_valid(threat):
		var pp: Vector3 = target_pos(threat)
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
	if reload_pose >= 0.0:
		# reload / working on something: rifle canted, hands busy
		gun_rig.rotation += Vector3(0.2, 0, 0.7 * sin(minf(reload_pose / 1.8, 1.0) * PI))
	var gt := gun_rig.transform
	if not lost.has("arm_r"):
		_ik(arm_r, elbows["r"], gt * Vector3(0, -0.1, -0.14), 1.0)
	if not lost.has("arm_l"):
		if has_shield and shield_node:
			_ik(arm_l, elbows["l"], shield_node.position + Vector3(0.12, -0.05, 0.12), -1.0)
		else:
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
	n.position = pos * bs
	model.add_child(n)
	return n


func _marker(parent: Node3D, jname: String, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos * bs
	parent.add_child(n)
	markers[jname] = n


## Warden: armoured security trooper.
func _build_warden() -> void:
	var plate := Color(0.36, 0.41, 0.48)
	var suit := Color(0.3, 0.33, 0.3)
	var dark := Color(0.2, 0.21, 0.23)
	var boot := Color(0.22, 0.2, 0.18)
	var strap := Color(0.27, 0.26, 0.22)
	var X := PI * 0.5
	leg_l = _pivot(Vector3(-0.12, 0.95, 0))
	leg_r = _pivot(Vector3(0.12, 0.95, 0))
	for side in ["l", "r"]:
		var leg: Node3D = leg_l if side == "l" else leg_r
		var th: String = "thigh_" + side
		var sh: String = "shin_" + side
		var sx := -1.0 if side == "l" else 1.0
		# thigh: padded trouser, armour plate, a leg pouch on one side
		_rp(leg, "cap", Vector3(0.19, 0.52, 0.2), Vector3(0, -0.23, 0), suit, Vector3.ZERO, th, "fabric")
		_part(leg, Vector3(0.15, 0.24, 0.05), Vector3(0, -0.19, -0.105), plate, Vector3(0.06, 0, 0), th, "armor", 0.02)
		if side == "r":
			_part(leg, Vector3(0.07, 0.13, 0.12), Vector3(sx * 0.1, -0.22, 0.0), strap, Vector3.ZERO, th, "fabric", 0.02)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.48, 0)
		leg.add_child(knee)
		knees[side] = knee
		_rp(knee, "sph", Vector3(0.15, 0.13, 0.12), Vector3(0, 0.0, -0.08), plate, Vector3.ZERO, sh, "armor")
		_rp(knee, "cap", Vector3(0.16, 0.42, 0.17), Vector3(0, -0.2, 0), suit, Vector3.ZERO, sh, "fabric")
		_part(knee, Vector3(0.13, 0.26, 0.05), Vector3(0, -0.2, -0.085), plate, Vector3(-0.05, 0, 0), sh, "armor", 0.02)
		# boot: shaft, sole, rounded toe
		_rp(knee, "cyl", Vector3(0.17, 0.14, 0.17), Vector3(0, -0.38, 0), boot, Vector3.ZERO, sh, "fabric")
		_part(knee, Vector3(0.17, 0.08, 0.28), Vector3(0, -0.45, -0.05), boot, Vector3.ZERO, sh, "fabric", 0.035)
		_rp(knee, "sph", Vector3(0.16, 0.1, 0.12), Vector3(0, -0.43, -0.15), boot, Vector3.ZERO, sh, "fabric")
		_marker(leg, "hip_" + side, Vector3.ZERO)
		_marker(leg, "knee_" + side, Vector3(0, -0.48, 0))
	# pelvis, belt with pouches and a holster
	_part(model, Vector3(0.4, 0.2, 0.26), Vector3(0, 1.02, 0), suit, Vector3.ZERO, "pelvis", "fabric", 0.07)
	_part(model, Vector3(0.44, 0.06, 0.29), Vector3(0, 1.1, 0), strap, Vector3.ZERO, "pelvis", "fabric", 0.02)
	for px in [-0.15, -0.05, 0.05]:
		_part(model, Vector3(0.08, 0.1, 0.06), Vector3(px, 1.06, -0.16), strap, Vector3.ZERO, "pelvis", "fabric", 0.02)
	_part(model, Vector3(0.07, 0.16, 0.1), Vector3(0.23, 1.0, 0.0), dark, Vector3.ZERO, "pelvis", "gunmetal", 0.02)
	# torso: rounded body, armoured vest with magazine pouches, collar, pack
	_part(model, Vector3(0.44, 0.5, 0.27), Vector3(0, 1.37, 0), suit, Vector3.ZERO, "chest", "fabric", 0.1)
	_part(model, Vector3(0.48, 0.4, 0.09), Vector3(0, 1.42, -0.145), plate, Vector3.ZERO, "chest", "armor", 0.045)
	_part(model, Vector3(0.46, 0.38, 0.07), Vector3(0, 1.42, 0.14), plate, Vector3.ZERO, "chest", "armor", 0.04)
	for k in 3:
		_part(model, Vector3(0.11, 0.13, 0.06), Vector3(-0.13 + k * 0.13, 1.27, -0.2), strap, Vector3.ZERO, "chest", "fabric", 0.025)
	_part(model, Vector3(0.09, 0.07, 0.05), Vector3(0.14, 1.53, -0.2), dark, Vector3.ZERO, "chest", "gunmetal", 0.015)
	_rp(model, "cyl", Vector3(0.26, 0.08, 0.26), Vector3(0, 1.63, 0), dark, Vector3.ZERO, "chest", "gunmetal")
	acc = true
	_part(model, Vector3(0.34, 0.4, 0.16), Vector3(0, 1.4, 0.25), dark, Vector3.ZERO, "chest", "gunmetal", 0.05)
	_rp(model, "cyl", Vector3(0.1, 0.32, 0.1), Vector3(-0.1, 1.32, 0.34), strap, Vector3(X, 0, 0) * 0.0, "chest", "fabric")
	_rp(model, "cyl", Vector3(0.018, 0.45, 0.018), Vector3(0.13, 1.8, 0.28), dark, Vector3.ZERO, "chest", "gunmetal", 0.5)
	_rglow(model, "sph", Vector3(0.04, 0.04, 0.03), Vector3(0.12, 1.5, 0.335), Color(1.0, 0.7, 0.25), Vector3.ZERO, "chest")
	acc = false
	# head: neck, rounded helmet, gas-mask face with round lenses and a filter snout
	_rp(model, "cyl", Vector3(0.13, 0.12, 0.13), Vector3(0, 1.67, 0), suit, Vector3.ZERO, "head", "fabric")
	_rp(model, "sph", Vector3(0.29, 0.29, 0.31), Vector3(0, 1.85, 0.015), plate, Vector3.ZERO, "head", "armor")
	_rp(model, "cyl", Vector3(0.31, 0.04, 0.31), Vector3(0, 1.83, 0.02), dark, Vector3.ZERO, "head", "gunmetal")
	_rp(model, "sph", Vector3(0.22, 0.2, 0.14), Vector3(0, 1.79, -0.1), dark, Vector3.ZERO, "head", "gunmetal")
	for ex in [-0.055, 0.055]:
		_rp(model, "cyl", Vector3(0.075, 0.03, 0.075), Vector3(ex, 1.84, -0.165), dark, Vector3(X, 0, 0), "head", "gunmetal")
		_rglow(model, "cyl", Vector3(0.06, 0.012, 0.06), Vector3(ex, 1.84, -0.182), Color(0.35, 1.0, 0.85), Vector3(X, 0, 0), "head")
	acc = true
	_rp(model, "cyl", Vector3(0.09, 0.09, 0.09), Vector3(0, 1.73, -0.19), dark, Vector3(X, 0, 0), "head", "gunmetal", 0.8)
	_rp(model, "cyl", Vector3(0.1, 0.05, 0.1), Vector3(0.11, 1.73, -0.15), strap, Vector3(0, 0, X), "head", "fabric")
	acc = false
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
		var sx := -1.0 if side == "l" else 1.0
		_rp(arm, "sph", Vector3(0.21, 0.15, 0.22), Vector3(sx * 0.02, 0.02, 0), plate, Vector3.ZERO, ab, "armor")
		_rp(arm, "cap", Vector3(0.12, 0.32, 0.13), Vector3(0, -0.15, 0), suit, Vector3.ZERO, ab, "fabric")
		var el := Node3D.new()
		el.position = Vector3(0, -UPPER_ARM, 0)
		arm.add_child(el)
		elbows[side] = el
		_rp(el, "sph", Vector3(0.11, 0.1, 0.11), Vector3(0, 0.0, 0), suit, Vector3.ZERO, ab, "fabric")
		_rp(el, "cap", Vector3(0.115, 0.26, 0.12), Vector3(0, -0.12, 0), suit, Vector3.ZERO, ab, "fabric")
		_part(el, Vector3(0.12, 0.16, 0.13), Vector3(0, -0.12, -0.01), plate, Vector3.ZERO, ab, "armor", 0.04)
		_rp(el, "sph", Vector3(0.1, 0.11, 0.11), Vector3(0, -FOREARM + 0.03, 0), dark, Vector3.ZERO, ab, "fabric")
		# gloved fingers and a thumb
		acc = true
		for k in 4:
			_rp(el, "cap", Vector3(0.02, 0.075, 0.022), Vector3(-0.03 + k * 0.02, -0.44, -0.018), dark, Vector3(-0.35, 0, 0), ab, "fabric")
		_rp(el, "cap", Vector3(0.022, 0.06, 0.022), Vector3(-sx * 0.04, -0.38, -0.03), dark, Vector3(-0.6, 0, sx * 0.5), ab, "fabric")
		acc = false
		_marker(arm, "shoulder_" + side, Vector3.ZERO)
	# rifle on its own rig (stock in the right shoulder), so it can aim and kick
	gun_rig = _pivot(Vector3(0.14, 1.44, -0.12))
	var gm := Color(0.36, 0.37, 0.4)
	# the carbine is a modelled mesh (GunModels); merged like any other part
	var carb := MeshInstance3D.new()
	carb.mesh = GunModels.carbine()
	carb.set_meta("tex", "gunmetal")
	carb.set_meta("col", Color.WHITE)
	carb.scale = Vector3.ONE * bs
	carb.visibility_range_end = 80.0
	gun_rig.add_child(carb)
	parts.append([carb, "gun", Vector3(0.08, 0.22, 1.0) * bs])
	_glow(gun_rig, Vector3(0.03, 0.03, 0.01), Vector3(0, 0.12, -0.317), Color(1.0, 0.4, 0.2), "gun")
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


## Husk: a mutated lab worker. Hunched, wasted, ribs and spine showing,
## a split jaw and long claws; lumpy flesh, shreds of a lab uniform.
func _build_husk() -> void:
	var skin := Color(0.95, 0.86, 0.78)
	var rag := Color(0.58, 0.62, 0.56)
	var wound := Color(0.6, 0.18, 0.16)
	var bone := Color(0.93, 0.88, 0.76)
	var X := PI * 0.5
	leg_l = _pivot(Vector3(-0.13, 0.82, 0))
	leg_r = _pivot(Vector3(0.13, 0.82, 0))
	for side in ["l", "r"]:
		var leg: Node3D = leg_l if side == "l" else leg_r
		var th: String = "thigh_" + side
		var sh: String = "shin_" + side
		_rp(leg, "cap", Vector3(0.16, 0.46, 0.17), Vector3(0, -0.2, 0), rag, Vector3.ZERO, th, "fabric")
		_rp(leg, "blob", Vector3(0.12, 0.16, 0.12), Vector3(0.02, -0.3, -0.04), skin, Vector3.ZERO, th, "skin", 1.0, 3)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.41, 0) * bs
		leg.add_child(knee)
		knees[side] = knee
		_rp(knee, "sph", Vector3(0.11, 0.1, 0.1), Vector3(0, 0.0, -0.03), bone, Vector3.ZERO, sh, "skin")
		_rp(knee, "cap", Vector3(0.1, 0.4, 0.11), Vector3(0, -0.19, 0), skin, Vector3.ZERO, sh, "skin")
		_rp(knee, "blob", Vector3(0.13, 0.07, 0.24), Vector3(0, -0.39, -0.05), skin, Vector3.ZERO, sh, "skin", 1.0, 5)
		acc = true
		for tx in [-0.04, 0.0, 0.04]:
			_rp(knee, "cyl", Vector3(0.025, 0.07, 0.025), Vector3(tx, -0.4, -0.18), bone, Vector3(X, 0, 0), sh, "skin", 0.2)
		acc = false
		_marker(leg, "hip_" + side, Vector3.ZERO)
		_marker(leg, "knee_" + side, Vector3(0, -0.41, 0))
	_rp(model, "blob", Vector3(0.38, 0.22, 0.25), Vector3(0, 0.88, 0), rag, Vector3.ZERO, "pelvis", "fabric", 1.0, 7)
	var torso := _pivot(Vector3(0, 0.95, 0))
	torso.rotation.x = -0.55
	husk_torso = torso
	# wasted torso: ribcage, spine, shoulder blades, a torn shirt, a festering wound
	_rp(torso, "blob", Vector3(0.4, 0.6, 0.27), Vector3(0, 0.32, 0), skin, Vector3.ZERO, "chest", "skin", 1.0, 11)
	_rp(torso, "blob", Vector3(0.44, 0.22, 0.3), Vector3(0, 0.07, 0), rag, Vector3.ZERO, "chest", "fabric", 1.0, 13)
	for k in 4:
		_rp(torso, "cap", Vector3(0.03, 0.34 - k * 0.03, 0.03), Vector3(0, 0.27 + 0.085 * k, -0.135), bone, Vector3(0, 0, X), "chest", "skin")
	for k in 5:
		_rp(torso, "sph", Vector3(0.055, 0.05, 0.05), Vector3(0, 0.12 + 0.12 * k, 0.15), bone, Vector3.ZERO, "chest", "skin")
	for sx in [-1.0, 1.0]:
		_rp(torso, "blob", Vector3(0.14, 0.17, 0.06), Vector3(sx * 0.11, 0.5, 0.13), skin, Vector3.ZERO, "chest", "skin", 1.0, 17)
		_part(torso, Vector3(0.04, 0.24, 0.01), Vector3(sx * 0.16, 0.12, -0.16), rag, Vector3(0, 0, sx * 0.2), "chest", "fabric", 0.004)
	_rp(torso, "blob", Vector3(0.17, 0.16, 0.05), Vector3(0.1, 0.46, -0.14), wound, Vector3.ZERO, "chest", "skin", 1.0, 19)
	_rglow(torso, "sph", Vector3(0.06, 0.06, 0.04), Vector3(-0.14, 0.42, -0.14), Color(0.6, 1.0, 0.3), Vector3.ZERO, "chest")
	_rglow(torso, "sph", Vector3(0.05, 0.05, 0.04), Vector3(0.16, 0.2, 0.12), Color(0.6, 1.0, 0.3), Vector3.ZERO, "chest")
	# head: long lumpy skull, brow, sunken glowing eyes, a hanging split jaw with teeth
	_rp(torso, "cyl", Vector3(0.1, 0.14, 0.1), Vector3(0, 0.66, -0.02), skin, Vector3(-0.3, 0, 0), "head", "skin")
	_rp(torso, "blob", Vector3(0.25, 0.3, 0.31), Vector3(0, 0.83, -0.05), skin, Vector3.ZERO, "head", "skin", 1.0, 23)
	_rp(torso, "blob", Vector3(0.27, 0.07, 0.09), Vector3(0, 0.9, -0.17), skin, Vector3.ZERO, "head", "skin", 1.0, 29)
	_rp(torso, "blob", Vector3(0.19, 0.08, 0.15), Vector3(0, 0.66, -0.17), skin, Vector3(0.5, 0, 0), "head", "skin", 1.0, 31)
	_rp(torso, "sph", Vector3(0.15, 0.05, 0.03), Vector3(0, 0.71, -0.23), wound, Vector3.ZERO, "head", "skin")
	acc = true
	for tx in [-0.05, -0.017, 0.017, 0.05]:
		_rp(torso, "cyl", Vector3(0.015, 0.035, 0.015), Vector3(tx, 0.74, -0.225), bone, Vector3(PI, 0, 0), "head", "skin", 0.3)
		_rp(torso, "cyl", Vector3(0.014, 0.03, 0.014), Vector3(tx, 0.68, -0.22), bone, Vector3.ZERO, "head", "skin", 0.3)
	acc = false
	for ex in [-0.065, 0.065]:
		_rp(torso, "sph", Vector3(0.07, 0.05, 0.03), Vector3(ex, 0.78, -0.2), Color(0.25, 0.08, 0.06), Vector3.ZERO, "head", "skin")
		_rglow(torso, "sph", Vector3(0.035, 0.025, 0.02), Vector3(ex * 0.82, 0.78, -0.21), Color(1.0, 0.75, 0.2), Vector3.ZERO, "head")
	_marker(torso, "waist", Vector3(0, 0.0, 0))
	_marker(torso, "neck", Vector3(0, 0.63, -0.03))
	arm_l = _pivot(Vector3(-0.29, 1.32, -0.25))
	arm_r = _pivot(Vector3(0.29, 1.32, -0.25))
	for side in ["l", "r"]:
		var arm: Node3D = arm_l if side == "l" else arm_r
		var ab: String = "arm_" + side
		_rp(arm, "blob", Vector3(0.14, 0.14, 0.14), Vector3(0, -0.02, 0), skin, Vector3.ZERO, ab, "skin", 1.0, 37)
		_rp(arm, "cap", Vector3(0.1, 0.5, 0.1), Vector3(0, -0.25, 0), skin, Vector3.ZERO, ab, "skin")
		_rp(arm, "sph", Vector3(0.09, 0.08, 0.09), Vector3(0, -0.48, 0), bone, Vector3.ZERO, ab, "skin")
		_rp(arm, "cap", Vector3(0.09, 0.46, 0.09), Vector3(0, -0.68, 0), skin, Vector3(0.1, 0, 0), ab, "skin")
		_rp(arm, "blob", Vector3(0.1, 0.09, 0.03), Vector3(0, -0.6, -0.05), wound, Vector3.ZERO, ab, "skin", 1.0, 41)
		_rp(arm, "blob", Vector3(0.12, 0.1, 0.07), Vector3(0, -0.92, -0.01), skin, Vector3.ZERO, ab, "skin", 1.0, 43)
		acc = true
		if side == "r" and variant == "":
			# one arm ends in a long bone blade
			_rp(arm, "cyl", Vector3(0.05, 0.5, 0.03), Vector3(0.0, -1.18, -0.08), bone, Vector3(PI - 0.25, 0, 0), ab, "skin", 0.05)
		for cx in [-0.04, -0.013, 0.013, 0.04]:
			_rp(arm, "cyl", Vector3(0.024, 0.22, 0.024), Vector3(cx, -1.08, -0.05), bone, Vector3(-0.35 + PI, 0, 0), ab, "skin", 0.15)
		acc = false
		_marker(arm, "shoulder_" + side, Vector3.ZERO)
	arm_l.rotation.x = 0.5
	arm_r.rotation.x = 0.5
	muzzle = _pivot(Vector3(0, 1.4, -0.6))


## One skinned mesh for the body, driven by the animation pivots.
func _build_skin() -> void:
	var drv := {}
	if kind == "warden":
		drv["pelvis"] = _drv(model, Vector3(0, 1.0, 0) * bs)
		drv["chest"] = _drv(model, Vector3(0, 1.12, 0) * bs)
		drv["head"] = _drv(model, Vector3(0, 1.64, 0) * bs)
		for side in ["l", "r"]:
			drv["upper_" + side] = _drv(arm_l if side == "l" else arm_r, Vector3.ZERO)
			drv["fore_" + side] = _drv(elbows[side], Vector3.ZERO)
	else:
		drv["pelvis"] = _drv(model, Vector3(0, 0.88, 0) * bs)
		drv["chest"] = _drv(husk_torso, Vector3.ZERO)
		drv["head"] = _drv(husk_torso, Vector3(0, 0.63, -0.03) * bs)
		for side in ["l", "r"]:
			var arm: Node3D = arm_l if side == "l" else arm_r
			drv["upper_" + side] = _drv(arm, Vector3.ZERO)
			drv["fore_" + side] = _drv(arm, Vector3(0, -0.48, 0) * bs)
	for side in ["l", "r"]:
		drv["thigh_" + side] = _drv(leg_l if side == "l" else leg_r, Vector3.ZERO)
		drv["shin_" + side] = _drv(knees[side], Vector3.ZERO)
	skin = SkinnedBody.new()
	model.add_child(skin)
	if kind == "warden":
		var visor := Color(1.0, 0.3, 0.2) if variant == "marksman" else Color(0.35, 1.0, 0.85)
		skin.setup(CharDefs.warden_spec(bs), drv, CharDefs.warden_atlas(Color(0.36, 0.41, 0.48), Color(0.3, 0.33, 0.3), visor, randi() % 3), "fabric", 0.45)
	else:
		match variant:
			"brute":
				skin.setup(CharDefs.brute_spec(bs), drv, CharDefs.brute_atlas(randi()), "", 0.0)
			"crawler":
				skin.setup(CharDefs.crawler_spec(bs), drv, CharDefs.crawler_atlas(randi()), "", 0.0)
			_:
				skin.setup(CharDefs.husk_spec(bs), drv, CharDefs.husk2_atlas(randi()), "", 0.0)
	mats.append([skin.mat, Color.WHITE])


func _drv(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Contact shadow: a soft dark patch on the ground under the feet (grounds
## them even where real shadows are off or far away).
var _blob: MeshInstance3D
static var _blob_mat: StandardMaterial3D


func _make_blob() -> void:
	if _blob_mat == null:
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0, 0.55))
		gr.set_color(1, Color(0, 0, 0, 0.0))
		gt.gradient = gr
		gt.width = 64
		gt.height = 64
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.albedo_texture = gt
		_blob_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_blob = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var r := 1.15 * bs if not crawling else 1.6 * bs
	pm.size = Vector2(r, r)
	_blob.mesh = pm
	_blob.material_override = _blob_mat
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob.top_level = true
	_blob.visibility_range_end = 40.0
	add_child(_blob)


func _process(dt: float) -> void:
	if _blob:
		_blob.visible = alive and state != "thrown" and state != "carried"
		if _blob.visible and is_on_floor():
			_blob.global_position = global_position + Vector3(0, 0.035, 0)
	if skin and (alive or dying_t > 0.0) and (_need_sync or not lod_far):
		skin.sync()
		_need_sync = false
	_flash_tick(dt)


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

func _eye() -> Vector3:
	return global_position + Vector3(0, 0.6 if crawling or state == "downed" else (1.1 if crouched else 1.6), 0)


func _sees_point(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_eye(), p, G.L_WORLD | G.L_PROP)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _sees_point_from(a: Vector3, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, p, G.L_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _los() -> bool:
	return G.alive_player() and _sees_point(G.player.global_position + Vector3(0, 1.5, 0))


func flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


static func target_pos(t: Node3D) -> Vector3:
	if t is Enemy:
		return t.global_position + Vector3(0, 0.5 if (t.crawling or t.state == "downed") else 1.2, 0)
	return t.global_position + Vector3(0, 1.3, 0)


func threat_pos() -> Vector3:
	return target_pos(threat) if threat != null and is_instance_valid(threat) else global_position


func mem_pos(t) -> Vector3:
	if t != null and mem.has(t):
		return mem[t].pos
	return threat_pos()


func threat_seen_t() -> float:
	return float(mem[threat].t) if threat != null and mem.has(threat) else -99.0


func lose_threat() -> void:
	if threat != null and mem.has(threat):
		disturbance = mem[threat].pos
		mem.erase(threat)
	threat = null
	threat_visible = false
	say("lost")


func say(key: String) -> void:
	if kind == "warden" and G.squad:
		G.squad.say(self, key)


func alert() -> void:
	if alerted or not alive:
		return
	alerted = true
	if G.alive_player() and threat == null:
		last_known = G.player.global_position
	if kind == "warden" or not trt("silent", false):
		G.sfx.play("radio" if kind == "warden" else "husk_alert", global_position + Vector3(0, 1.5, 0))
	G.main.noise(global_position, 9.0)


func _face(dir: Vector3, dt: float) -> void:
	if dir.length() < 0.01:
		return
	var target := atan2(-dir.x, -dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, dt * 9.0))


var _face_req := Vector3.INF


func face_point(p: Vector3) -> void:
	_face_req = p


func _flow_move() -> Vector3:
	var d: Vector3 = G.level.flow_dir(global_position)
	if d != Vector3.ZERO:
		return d
	var t := last_known - global_position
	t.y = 0.0
	if t.length() > 0.6:
		return t.normalized()
	return Vector3.ZERO


# ------------------------------------------------------------ navigation ----

## Walk towards goto (cleared on arrival, or if there's no way there).
func _goto_move() -> Vector3:
	if flat_dist(goto) < 2.0:
		goto = Vector3.INF
		return Vector3.ZERO
	move_to(goto)
	if nav_failed:
		var d := goto - global_position
		d.y = 0.0
		return d.normalized()
	return nav_move()


## Head for p along an A* path over the level grid (repaths as p moves).
func move_to(p: Vector3) -> void:
	nav_repath_t -= get_physics_process_delta_time()
	if nav_goal != Vector3.INF and nav_goal.distance_to(p) < 1.0 and (nav_repath_t > 0.0 or nav_arrived):
		return
	nav_goal = p
	nav_repath_t = 0.8
	nav_path = G.level.find_path(global_position, p)
	nav_i = 0
	# the path starts at the centre of the cell we're in: if that's behind us
	# (we're past it, heading for the next), don't turn back for it
	if nav_path.size() >= 2:
		var a := nav_path[0] - global_position
		var b := nav_path[1] - nav_path[0]
		if Vector2(a.x, a.z).dot(Vector2(b.x, b.z)) < 0.0:
			nav_i = 1

	nav_arrived = flat_dist(p) < 0.5
	nav_failed = nav_path.is_empty() and not nav_arrived and flat_dist(p) > 2.0


## Close to a waypoint (and on its level: a catwalk above doesn't count).
func _reached(wp: Vector3, r: float) -> bool:
	return flat_dist(wp) < r and absf(wp.y - global_position.y) < 1.5


func nav_move() -> Vector3:
	if nav_goal == Vector3.INF or nav_arrived:
		return Vector3.ZERO
	if nav_path.is_empty():
		var d := nav_goal - global_position
		d.y = 0.0
		if d.length() < 0.5:
			nav_arrived = true
			return Vector3.ZERO
		return d.normalized()
	while nav_i < nav_path.size() - 1 and _reached(nav_path[nav_i], 0.7):
		nav_i += 1
	var wp: Vector3 = nav_path[nav_i]
	var to := wp - global_position
	to.y = 0.0
	if nav_i == nav_path.size() - 1 and to.length() < 0.5:
		nav_arrived = true
		return Vector3.ZERO
	return to.normalized()


# --------------------------------------------------------------- senses ----

## Sensors -> working memory: who can we see, who do we go after.
func _sense() -> void:
	var cands: Array = []
	if G.alive_player() and not G.ghost:
		cands.append(G.player)
	# monsters and humans only start fighting each other near the player
	# (so you see it happen, instead of walking into rooms full of corpses);
	# a fight that has started carries on
	var bubble := G.spectator or (G.player != null and is_instance_valid(G.player) and global_position.distance_to(G.player.global_position) < 32.0)
	for e in G.enemies:
		if e == self or not is_instance_valid(e) or not e.alive:
			continue
		# monsters go for humans; humans shoot monsters
		if e.kind != kind and global_position.distance_to(e.global_position) < 30.0 and (bubble or mem.has(e)):
			cands.append(e)
	var best: Node3D = null
	var bscore := INF
	for c in cands:
		var cp := target_pos(c)
		var d := global_position.distance_to(cp)
		if d > 40.0:
			continue
		var vis := _sees_point(cp)
		if vis and not alerted:
			var fwd := -model.global_transform.basis.z
			var dirc := (cp - global_position).normalized()
			var pher: bool = c == G.player and G.player.has_mut("pheromone")
			if d < (2.5 if pher else 6.0) or (d < (12.0 if pher else 26.0) and fwd.dot(dirc) > 0.2):
				alert()
				if kind == "warden":
					say("creature" if c is Enemy else "contact")
		if vis and alerted:
			if not mem.has(c) and kind == "warden" and alerted:
				say("creature" if c is Enemy else "contact")
			mem[c] = {"pos": cp, "t": time}
			# humans prefer the player unless a creature is right on them
			var score := d + (0.0 if c == G.player else (12.0 if kind == "warden" and d > 7.0 else 0.0))
			if c is Enemy and c.state == "downed":
				# most ignore the fallen; hungry monsters go for them first
				score += -5.0 if float(trt("hunger", 0.0)) > 0.7 else 6.0
			if score < bscore:
				bscore = score
				best = c
	# forget stale memories
	for k in mem.keys():
		if not is_instance_valid(k) or (k is Enemy and not k.alive) or (k == G.player and (not G.alive_player() or G.ghost)) or time - float(mem[k].t) > 14.0:
			mem.erase(k)
	# spectator arena: monsters smell the nearest soldier and go hunting
	if best == null and G.spectator and kind == "husk":
		var hd := INF
		var prey: Enemy = null
		for h in G.enemies:
			if is_instance_valid(h) and h.alive and h.kind == "warden":
				var dh := global_position.distance_to(h.global_position)
				if dh < hd:
					hd = dh
					prey = h
		if prey:
			if not alerted:
				alert()
			mem[prey] = {"pos": target_pos(prey), "t": time}
			threat = prey
	if best != null:
		threat = best
		threat_visible = true
	else:
		threat_visible = false
		if threat == null or not mem.has(threat):
			threat = null
			var newest := -1.0
			for k in mem:
				if float(mem[k].t) > newest:
					newest = mem[k].t
					threat = k
	if variant == "hunter" and G.alive_player() and not G.ghost and alerted:
		# it was built to find you
		mem[G.player] = {"pos": G.player.global_position + Vector3(0, 1.2, 0), "t": time}
		if threat == null:
			threat = G.player
	if threat != null and threat == G.player:
		last_known = mem_pos(threat)


func _physics_process(dt: float) -> void:
	if hit_flash > 0.0:
		hit_flash -= dt
		if hit_flash <= 0.0:
			_relight()
	if not alive:
		if dying_t > 0.0:
			_throe(dt)
		return
	time += dt
	if cut_fall_t > 0.0:
		_cut_fall(dt)
	if not G.alive_player() or G.ai_off:
		if state == "pinned":
			_pin_follow(dt)
			return
		velocity = Vector3(0, velocity.y - 15.0 * dt, 0)
		if state == "normal":
			move_and_slide()
		if kind == "warden":
			_pose_warden(dt, 0.0)
		return
	light_t -= dt
	if light_t <= 0.0:
		light_t = 0.25
		_relight()
	flinch = maxf(0.0, flinch - dt)
	under_fire_t = maxf(0.0, under_fire_t - dt)
	panic_t = maxf(0.0, panic_t - dt)
	if kind == "warden":
		speed_mul = 1.2 if panic_t > 0.0 else 1.0
	_bleed(dt)
	sense_t -= dt
	if sense_t <= 0.0:
		var rt: float = trt("reaction", 0.25)
		sense_t = randf_range(rt * 0.8, rt * 1.2)
		_sense()
	sees = threat_visible and threat == G.player
	match state:
		"pinned":
			_pinned_tick(dt)
			return
		"downed":
			_downed_tick(dt)
			return
		"dragged":
			_dragged_tick(dt)
			return
		"carried":
			_carried_tick(dt)
			return
		"thrown":
			_thrown_tick(dt)
			return
	if getup_t > 0.0:
		_getup_pose(dt)
		velocity = Vector3(0, velocity.y - 15.0 * dt, 0)
		move_and_slide()
		return
	_fall_tick(dt)
	if not alive or state != "normal":
		return
	if shock_t > 0.0:
		_shocked(dt)
		return
	if stagger_t > 0.0:
		_stagger(dt)
		return
	if variant == "hunter" and alerted and G.hud and G.alive_player():
		taunt_t -= dt
		if taunt_t <= 0.0 and global_position.distance_to(G.player.global_position) < 30.0:
			taunt_t = randf_range(9.0, 15.0)
			G.hud.subtitle("THE HUNTER", HUNTER_LINES[randi() % HUNTER_LINES.size()], Color(1.0, 0.35, 0.3), 3.0)
	_face_req = Vector3.INF
	_update_laser()
	leap_t -= dt
	var move := Vector3.ZERO
	if alerted:
		G.level.update_flow(G.player.global_position if G.alive_player() else global_position)
		if kind == "warden":
			move = brain.update(dt)
		else:
			move = _monster_think(dt)
		if _face_req != Vector3.INF:
			_face(_face_req - global_position, dt)
		elif threat_visible and threat != null:
			_face(threat_pos() - global_position, dt)
		else:
			_face(move, dt)
	else:
		idle_t -= dt
		if goto != Vector3.INF:
			move = _goto_move() * 0.7
			if move.length() > 0.01:
				_face(move, dt)
		elif idle_t <= 0.0:
			idle_t = randf_range(2.0, 5.0)
			model.rotation.y += randf_range(-0.8, 0.8)
		# hearing: humans investigate noises (G.main.noise alerts us directly)
	var spd := speed * speed_mul * (0.35 if flinch > 0.0 else 1.0) * (0.55 if crouched else 1.0) * _wade_mul()
	if burst > 0 or fire_t < 0.0:
		_burst_tick(dt)
	var hv := move.normalized() * spd * minf(move.length(), 1.0) if move.length() > 0.01 else Vector3.ZERO
	if sidestep_t > 0.0:
		sidestep_t -= dt
		if hv.length() > 0.1:
			hv = (hv.normalized() * 0.35 + sidestep_dir).normalized() * hv.length()
	_try_vault(hv)
	# (in the air after a leap: keep the momentum)
	var k := minf(1.0, dt * (0.6 if not is_on_floor() else 8.0))
	if vault_t > 0.0:
		vault_t -= dt
		hv = vault_v
		k = 1.0
	velocity.x = lerpf(velocity.x, hv.x, k)
	velocity.z = lerpf(velocity.z, hv.z, k)
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0)
	move_and_slide()
	_check_stuck(hv, dt)
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o is RigidBody3D:
			if variant == "brute" and Vector2(velocity.x, velocity.z).length() > 1.0:
				# brutes plough through: crates burst, everything flies
				(o as RigidBody3D).apply_central_impulse(-c.get_normal() * minf((o as RigidBody3D).mass, 60.0) * 4.0 + Vector3(0, 30, 0))
				if o is Prop and not (o as Prop).held:
					(o as Prop).take_damage(40.0, c.get_position(), -c.get_normal())
			else:
				(o as RigidBody3D).apply_central_impulse(-c.get_normal() * 0.8)
	_animate_lod(dt)


# ------------------------------------------------------------------ LOD ----
## Far from the camera (and just walking about) an enemy animates at a third
## of the rate and casts no shadow; close, or in trouble, it's full detail.
const LOD_FAR := 35.0
var lod_far := false
var _lod_t := randf() * 0.5
var _anim_acc := 0.0
var _anim_n := 0
var _lod_meshes: Array = []
var _need_sync := true


func _animate_lod(dt: float) -> void:
	_lod_t -= dt
	if _lod_t <= 0.0:
		_lod_t = 0.5
		_update_lod()
	if not lod_far:
		_animate(dt)
		_need_sync = true
		return
	_anim_acc += dt
	_anim_n += 1
	if _anim_n < 3:
		return
	_anim_n = 0
	_animate(_anim_acc)
	_anim_acc = 0.0
	_need_sync = true


func _update_lod() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var far := false
	if cam and alive and state == "normal" and not (self is Ooze):
		far = cam.global_position.distance_to(global_position) > LOD_FAR
	if far == lod_far:
		return
	lod_far = far
	if _lod_meshes.is_empty() and model:
		for g in model.find_children("*", "GeometryInstance3D", true, false):
			if (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_lod_meshes.append(g)
	for g in _lod_meshes:
		if is_instance_valid(g):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# --------------------------------------------------------------- combat ----

## Start a 3-shot burst at the threat when the gun is ready.
func try_burst() -> void:
	fire_t -= get_physics_process_delta_time()
	if fire_t <= 0.0 and burst == 0 and mag > 0 and armed:
		burst = 3
		burst_t = 0.15
		fire_t = randf_range(1.4, 2.6)


func _burst_tick(dt: float) -> void:
	if burst <= 0:
		return
	burst_t -= dt
	if burst_t <= 0.0:
		burst_t = 0.11
		burst -= 1
		if threat != null and is_instance_valid(threat) and threat_visible and mag > 0:
			mag -= 1
			_shoot_at(threat)


## Melee swipe / rifle-butt: wind up, then hit if still in reach.
## Returns 1 when the swing is over, 0 while winding up.
func melee_tick(t: Node3D, dt: float) -> int:
	if wind < 0.0:
		wind = 0.45
		G.sfx.play("swipe", global_position + Vector3(0, 1.2, 0))
	wind -= dt
	if kind == "husk" or not armed:
		arm_r.rotation.x = lerpf(0.5, 2.6, clampf(1.0 - wind / 0.45, 0.0, 1.0))
	if wind > 0.0:
		return 0
	wind = -1.0
	if kind == "husk" or not armed:
		arm_r.rotation.x = 0.5
	if is_instance_valid(t) and global_position.distance_to(t.global_position) < 2.4:
		var dmg := randf_range(11.0, 15.0) * melee_mult
		if t == G.player:
			G.player.take_damage(dmg, global_position)
			if G.alive_player() and G.player.has_mut("toxic"):
				# Toxic Blood: biting the player poisons the attacker
				G.fx.blood(global_position + Vector3(0, 1.2, 0), Vector3.UP, true)
				take_damage(30.0, global_position + Vector3(0, 1.0, 0), Vector3.UP)
		elif t is Enemy:
			var dir := (t.global_position - global_position).normalized()
			t.take_damage(dmg * (1.6 if kind == "husk" else 1.0), target_pos(t), dir)
	return 1


func throw_grenade(at: Vector3) -> void:
	if grenades <= 0:
		return
	grenades -= 1
	var g := Grenade.new()
	get_parent().add_child(g)
	var from := global_position + Vector3(0, 1.7, 0)
	var to := at - from
	var flat := Vector2(to.x, to.z).length()
	var t := clampf(flat / 11.0, 0.5, 1.4)
	var vel := Vector3(to.x / t, (to.y + 4.9 * t * t) / t, to.z / t)
	g.setup(from, vel)


# ------------------------------------------------------------- monsters ----

## Monsters: go for the nearest thing they can see, player or human, and
## tear into it. They keep coming however much of them is left.
func _monster_think(dt: float) -> Vector3:
	var t = threat
	if wind >= 0.0 and t != null and is_instance_valid(t):
		melee_tick(t, dt)
		return Vector3.ZERO
	if t == null or not is_instance_valid(t):
		fire_t -= dt
		if goto != Vector3.INF:
			return _goto_move()
		return _flow_move() if G.alive_player() and not G.ghost and disturbance == Vector3.INF else Vector3.ZERO
	var tp := target_pos(t)
	var d := flat_dist(tp)
	if variant == "brute" and _brute_throw(dt, t):
		return Vector3.ZERO
	if variant == "crawler":
		# a pounce is telegraphed: it stops, hisses and shivers, then leaps
		if pounce_wind > 0.0:
			pounce_wind -= dt
			model.position.x = sin(time * 70.0) * 0.02
			if pounce_wind <= 0.0:
				model.position.x = 0.0
				var ld := (tp - global_position)
				ld.y = 0.0
				velocity = ld.normalized() * minf(7.5, d * 1.9) + Vector3(0, 3.6, 0)
			return Vector3.ZERO
		if threat_visible and leap_t <= 0.0 and d > 2.2 and d < 5.5 and is_on_floor():
			leap_t = randf_range(2.4, 3.6)
			pounce_wind = 0.4
			G.sfx.play("husk_alert", global_position + Vector3(0, 0.6, 0), -2.0, 0.2)
			return Vector3.ZERO
		# skitter: dart, freeze, dart (the freezes are your chance)
		skitter += dt
		if d > 2.6 and fmod(skitter, 1.3) > 0.85:
			return Vector3.ZERO
	fire_t -= dt
	# stalkers creep up, then rush; the rest just charge
	speed_mul = (0.5 if d > 6.5 else 1.4) if trt("stalker", false) else 1.0
	if d < 1.9 and fire_t <= 0.0 and threat_visible:
		fire_t = float(trt("swing_cd", 0.6))
		melee_tick(t, dt)
		return Vector3.ZERO
	if d < 1.2:
		return Vector3.ZERO
	if threat_visible and d < 14.0:
		var to := tp - global_position
		to.y = 0.0
		var mv := to.normalized()
		if variant == "crawler" and t == G.player and G.alive_player():
			# in the player's sights: zig-zag
			var aimv: Vector3 = -G.player.cam.global_transform.basis.z
			if aimv.dot((global_position - G.player.cam.global_position).normalized()) > 0.97:
				mv = (mv + Vector3(-mv.z, 0, mv.x) * sin(time * 7.0) * 1.3).normalized()
		return mv
	move_to(mem_pos(t))
	return nav_move()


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


func _shoot_at(t: Node3D, power := 1.0) -> void:
	var m := muzzle.global_position
	# never fire from inside a wall
	if not G.level.walkable(G.level.world_to_cell(m)) or not _sees_point_from(m, target_pos(t)):
		return
	var tp := target_pos(t)
	var dist := global_position.distance_to(tp)
	var chance := clampf(0.8 - dist * 0.035, 0.15, 0.8) * aim_mult * (0.5 if state == "pinned" else 1.0)
	if variant == "marksman":
		# deadly at range, clumsy up close
		chance = clampf(0.45 + dist * 0.02, 0.4, 0.85) * aim_mult
	if t == G.player:
		var pv: Vector3 = G.player.velocity
		if Vector2(pv.x, pv.z).length() > 5.0:
			chance *= 0.7
	G.sfx.play("eshot", m, -1.0)
	G.fx.muzzle(m)
	recoil = 1.0
	var target := tp
	var hit := randf() < chance
	if hit and t == G.player and _shielded():
		return
	if hit:
		if t == G.player:
			G.player.take_damage(randf_range(4.0, 7.0) * power, global_position)
		elif t is Enemy:
			if not t.shield_blocks(tp, (tp - m).normalized()):
				t.take_damage(randf_range(6.0, 9.0) * power, tp, (tp - m).normalized())
	else:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.8), randf_range(-1, 1)).normalized() * randf_range(0.7, 1.4)
		var dir := (tp + off - m).normalized()
		var q := PhysicsRayQueryParameters3D.create(m, m + dir * 60.0, G.L_WORLD | G.L_PROP)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if r.is_empty():
			target = m + dir * 60.0
		else:
			target = r.position
			G.fx.sparks(target, r.normal, 3)
			if not (r.collider is Prop):
				G.fx.decal(target, r.normal)
		# a near miss: the crack of a round going past your head
		if t == G.player and G.alive_player():
			var eye: Vector3 = G.player.cam.global_position
			var cp := Geometry3D.get_closest_point_to_segment(eye, m, target)
			if cp.distance_to(eye) < 1.6 and cp.distance_to(m) > 2.0:
				G.sfx.play("whoosh", cp, -4.0, 0.25)
				G.player.shake = minf(1.0, G.player.shake + 0.08)
	G.fx.tracer(m, target)


## Procedural locomotion: hips swing, the lifting leg bends at the knee, the
## body bobs and leans into the walk; husks lurch, hunch and reach.
## A leg is gone: the body pitches forward, accelerating like a falling
## tree, hits the floor, bounces a little and lies there.
func _cut_fall(dt: float) -> void:
	cut_fall_t -= dt
	var k := 1.0 - clampf(cut_fall_t / 0.65, 0.0, 1.0)
	var g := k * k
	var bounce := sin(clampf((k - 0.82) / 0.18, 0.0, 1.0) * PI) * 0.12
	model.rotation.x = lerpf(cut_from.x, -1.25, g) + bounce
	model.position.y = lerpf(cut_from.y, 0.12 * bs, g)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.6 * g, minf(1.0, dt * 10.0))
	arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.4 * g, minf(1.0, dt * 10.0))
	if cut_fall_t <= 0.0:
		model.rotation.x = -1.25
		model.position.y = 0.12 * bs
		G.sfx.play("thud_flesh", global_position, -2.0, 0.1)
		G.fx.debris(global_position + Vector3(0, 0.1, 0), 3)


func _animate(dt: float) -> void:
	if cut_fall_t > 0.0:
		return
	var hs := Vector2(velocity.x, velocity.z).length()
	var husk := kind == "husk"
	# turning on the spot still shuffles the feet
	var turn := absf(wrapf(model.rotation.y - yaw_prev, -PI, PI)) / maxf(dt, 0.001)
	yaw_prev = model.rotation.y
	var drive := hs + minf(turn * 0.4, 1.2)
	if drive > 0.3:
		phase += dt * drive * (2.2 if husk else 2.6)
	else:
		phase = move_toward(phase, roundf(phase / PI) * PI, dt * 4.0)
	var amt := clampf(drive / 3.0, 0.0, 1.0)
	var sw := sin(phase) * amt
	var cw := cos(phase)
	leg_l.rotation.x = sw * 0.6
	leg_r.rotation.x = -sw * 0.6
	if knees.has("l"):
		# the leg swinging forward lifts its foot: knee bends back
		(knees["l"] as Node3D).rotation.x = -(maxf(0.0, cw) * 1.05 + 0.08) * amt
		(knees["r"] as Node3D).rotation.x = -(maxf(0.0, -cw) * 1.05 + 0.08) * amt
	var lean := 0.0
	if not crawling:
		var bob := absf(sin(phase)) * 0.045 * amt
		if kind == "warden":
			model.position.y = lerpf(model.position.y, (-0.36 if crouched else 0.0) + bob, minf(1.0, dt * 10.0))
			lean = -0.07 * clampf(hs / 3.0, 0.0, 1.0)
			if crouched:
				# kneel: left foot planted forward, right knee down
				leg_l.rotation.x = 1.25
				leg_r.rotation.x = 0.35
				if knees.has("l"):
					(knees["l"] as Node3D).rotation.x = -1.45
					(knees["r"] as Node3D).rotation.x = -1.85
		else:
			model.position.y = bob * 1.4
			lean = -0.12 * amt
		if flinch > 0.0:
			lean += 0.22 * (flinch / 0.12)
		model.rotation.x = lerpf(model.rotation.x, lean, minf(1.0, dt * 10.0))
		model.rotation.z = sw * (0.06 if husk else 0.025)
	if kind == "warden":
		_pose_warden(dt, sw)
	if vault_t > 0.0:
		_vault_pose(dt)
	if husk and crawling and wind < 0.0:
		# hand over hand along the floor
		arm_l.rotation.x = 1.55 + sw * 0.7
		arm_r.rotation.x = 1.55 - sw * 0.7
	elif husk and wind < 0.0 and carried == null and carry_body == null:
		# arms: swinging when wandering, reaching out when closing on prey
		var reach := 0.0
		if threat != null and threat_visible and is_instance_valid(threat):
			reach = clampf(1.0 - (flat_dist(threat.global_position) - 2.0) / 8.0, 0.0, 1.0)
		arm_l.rotation.x = lerpf(0.5 - sw * 0.6, 1.35 + sin(time * 7.0) * 0.12, reach)
		arm_r.rotation.x = lerpf(0.5 + sw * 0.6, 1.25 + cos(time * 6.0) * 0.12, reach)
		arm_l.rotation.z = lerpf(0.0, -0.25, reach)
		arm_r.rotation.z = lerpf(0.0, 0.25, reach)
	if husk and husk_torso:
		# twitchy head and hunched lurch
		twitch_t -= dt
		var tw := 0.0
		if twitch_t <= 0.0:
			twitch_t = randf_range(0.6, 2.5)
			husk_torso.rotation.z = randf_range(-0.18, 0.18)
		husk_torso.rotation.z = lerpf(husk_torso.rotation.z, 0.0, dt * 4.0)
		husk_torso.rotation.x = -0.55 - absf(sw) * 0.12 + tw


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
	var head_y := (1.6 if kind == "warden" else 1.36) * bs
	var leg_y := (0.85 if kind == "warden" else 0.75) * bs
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
		# humans go down screaming (the toughest fight on); monsters keep coming
		if kind == "warden" and state != "pinned":
			if float(trt("toughness")) > 0.72 and not crawling:
				say("tough")
			else:
				go_down()


func sever(limb: String, dir: Vector3, speed: float) -> void:
	lost[limb] = true
	if state == "pinned":
		_release_limb_pin(limb)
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
	if skin:
		skin.hide_bone(CharDefs.LIMB_BONE[limb])
	bleed.append([STUMP[limb], 4.0, 0.0])
	# losing an arm spins them back a step; losing a leg drops them (below)
	if alive and state == "normal" and limb.begins_with("arm") and stagger_t <= 0.0:
		stagger_t = 0.5
		stagger_dir = Vector3(dir.x, 0, dir.z).normalized()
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
	if skin:
		for sb in CharDefs.BODY_OF:
			if CharDefs.BODY_OF[sb] == bone:
				for m in skin.limb_meshes(sb, false):
					body.add_child(m[0])
					m[0].global_transform = m[1]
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
		# topple to the floor (animated in _cut_fall), then drag itself along
		if cut_fall_t <= 0.0 and model.rotation.x > -1.0:
			cut_fall_t = 0.65
			cut_from = Vector2(model.rotation.x, model.position.y)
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
	var head_y := (1.62 if kind == "warden" else 1.4) * bs
	last_hit_head = hit_pos.y - global_position.y > head_y
	if last_hit_head:
		dmg *= 2.0
	if plates > 0:
		# rings off the armour: tear the plates off with the tether first
		dmg *= 0.06
		G.fx.sparks(hit_pos, -dir, 5)
		G.sfx.play("thud_metal", hit_pos, -4.0, 0.15)
	hp -= dmg
	_hit_flash()
	hit_flash = 0.07
	for m in mats:
		TexGen.set_amb(m[0], Color(1.6, 1.25, 1.15))
	flinch = 0.12
	G.fx.blood(hit_pos, -dir, kind == "husk")
	if G.alive_player():
		last_known = G.player.global_position
	under_fire_t = 2.5
	if not alerted:
		alert()
	if hp <= 0.0:
		_die(dir, dmg)
		return
	if dmg >= 22.0 and state == "normal" and variant != "brute" and variant != "hunter":
		stagger_t = 0.45
		stagger_dir = Vector3(dir.x, 0, dir.z).normalized()
	if randf() < 0.35:
		G.sfx.play("warden_pain" if kind == "warden" else "husk_pain", global_position + Vector3(0, 1.5, 0))
	if kind == "warden" and state == "normal" and hp < 14.0 and randf() < 0.1 + 0.5 * (1.0 - float(trt("toughness"))):
		go_down()


func _die(dir: Vector3, dmg: float) -> void:
	alive = false
	if lod_far:
		_update_lod()   # (full detail for the death and the body)
	collision_layer = 0
	collision_mask = 0
	G.kills += 1
	G.sfx.play("warden_die" if kind == "warden" else "husk_die", global_position + Vector3(0, 1.2, 0))
	var away := Vector3(dir.x, 0, dir.z)
	# hand the model over to a rigid-body corpse that the killing blow knocks over
	hit_flash = 0.0
	_relight()
	var was_pinned := state == "pinned" and is_instance_valid(pin_spear)
	if dragger and is_instance_valid(dragger):
		dragger.squad_order = {}
	_brute_release()
	var flying := state == "thrown" or state == "carried"
	var fly_v := velocity
	if carrier and is_instance_valid(carrier):
		remove_collision_exception_with(carrier)
	var was_standing := state == "normal" and not crawling
	state = "normal"
	if was_standing and not was_pinned and not flying and dmg < 40.0 and randf() < 0.65:
		dying_t = 0.5
		die_dir = dir
		die_dmg = dmg
		return
	_finish_death(dir, dmg, was_pinned, flying, fly_v)


func _finish_death(dir: Vector3, dmg: float, was_pinned: bool, flying: bool, fly_v: Vector3) -> void:
	var away := Vector3(dir.x, 0, dir.z)
	var rd := Ragdoll.new()
	get_parent().add_child(rd)
	rd.build(self, dir, clampf(dmg * 0.07, 2.0, 5.0))
	ragdoll = rd
	if flying:
		# killed in the air: the corpse keeps flying (and keeps hitting people)
		rd.hurl(fly_v, carrier, hurl_hits)
	if was_pinned and pin_spear.pinned == null:
		# dead on the spear: the body stays skewered
		pin_spear.pinned_enemy = null
		pin_spear._pin_ragdoll(rd, global_position + Vector3(0, 1.2, 0))
	if kind == "warden":
		var said := false
		for e in G.enemies:
			if is_instance_valid(e) and e != self and e.alive and e.kind == "warden" and e.global_position.distance_to(global_position) < 18.0:
				if not said:
					e.say("man_down")
					said = true
				# cowards lose their nerve for a while
				if float(e.trt("bravery")) < 0.3 and e.state == "normal":
					e.panic_t = randf_range(3.0, 6.0)
					e.say("panic")
	set_physics_process(false)
	# gene samples: husks are already half-mutated and carry more
	for i in (2 if kind == "husk" else 1):
		var gp := global_position + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		G.main.drop_pickup("gene", gp)
	if kind == "warden" and randf() < 0.6:
		G.main.drop_pickup("ammo", global_position - away.normalized() * 0.6)


# --------------------------------------------------------- wounded states ----

## Which part a hit at world point `pos` lands on ("" = torso).
func limb_at(pos: Vector3) -> String:
	var h := pos.y - global_position.y
	var lat := (pos - global_position).dot(model.global_transform.basis.x)
	var side := "r" if lat > 0.0 else "l"
	if h > (1.6 if kind == "warden" else 1.36) * bs:
		return "head"
	if h < (0.85 if kind == "warden" else 0.75) * bs:
		return "leg_" + side if not lost.has("leg_" + side) else ""
	if absf(lat) > 0.14 and h > 1.0:
		return "arm_" + side if not lost.has("arm_" + side) else ""
	return ""


## Skewered alive by a spear (it carries us until it hits something).
func pin_to(spear: Prop, at: Vector3, limb: String) -> void:
	if state == "dragged" and dragger and is_instance_valid(dragger):
		dragger.squad_order = {}
	state = "pinned"
	pin_loose_t = 0.0
	pin_settled = false
	settle_t = 0.0
	pin_spear = spear
	pin_limb = limb
	pin_local = spear.global_transform.affine_inverse() * global_position
	collision_mask = 0
	velocity = Vector3.ZERO
	nav_path = PackedVector3Array()
	crouched = false
	burst = 0
	if not alerted:
		alert()
	if kind == "husk":
		# pinned by an arm or leg: strong ones tear it off soon, weak ones
		# can't (until something walks into reach); through the body, only
		# the very strongest ever work themselves off the pipe
		rip_t = _rip_time() if limb != "" else INF
		self_free_t = randf_range(25.0, 50.0) if limb == "" and float(trt("strength")) > 0.85 else INF
		lunge_cd = 1.5
		G.sfx.play("husk_alert", global_position + Vector3(0, 1.4, 0), 2.0, 0.1)
	else:
		conscious = true
		var tough: float = trt("toughness")
		faint_t = lerpf(5.0, 24.0, tough) * randf_range(0.8, 1.2)
		bleedout_t = 45.0
		# the hardest of them pull the pipe out themselves
		self_free_t = randf_range(6.0, 14.0) if tough > 0.78 else INF
		say("pinned")


## Off the spear: pulled free by a teammate, torn loose, or the spear gave way.
func unpin(by_helper := false) -> void:
	if state != "pinned":
		return
	for ep in extra_pins:
		var sp = ep[0]
		if is_instance_valid(sp):
			sp.remove_collision_exception_with(self)
			if by_helper:
				sp.freeze = false
				sp.sleeping = false
	extra_pins.clear()
	if is_instance_valid(pin_spear):
		pin_spear.pinned_enemy = null
		pin_spear.remove_collision_exception_with(self)
		if by_helper:
			# the pipe is yanked out and dropped
			pin_spear.freeze = false
			pin_spear.sleeping = false
			pin_spear.linear_velocity = Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1))
	pin_spear = null
	collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY
	global_position.y = maxf(0.0, global_position.y)
	_unstick()
	_find_free_spot()
	if kind == "warden":
		if by_helper and conscious:
			state = "normal"
			hp = maxf(hp, 20.0)
			getup_t = 1.1
			say("freed")
		else:
			state = "normal"
			go_down()
	else:
		state = "normal"


## Ride the spear (physics only: runs even with the AI switched off).
## Returns false if we came off it.
func _pin_follow(dt: float) -> bool:
	# the spear came loose: grabbed, or it stopped without sticking in anything
	# (give it a moment: sticking into a wall is applied a frame later)
	var loose := is_instance_valid(pin_spear) and not pin_spear.freeze and pin_spear.spear_t <= 0.0 and pin_spear.linear_velocity.length() < 1.5
	pin_loose_t = pin_loose_t + dt if loose else 0.0
	if not is_instance_valid(pin_spear) or pin_spear.held or pin_loose_t > 0.25:
		unpin(false)
		return false
	global_position = pin_spear.global_transform * pin_local
	global_position.y = maxf(global_position.y, 0.0)
	# once the spear has stuck, settle against the surface for a few frames
	# (the spear's own last nudge into the wall lands a frame later)
	if pin_spear.freeze:
		settle_t += dt
		if settle_t < 0.3:
			_settle_on_wall()
	return true


func _pinned_tick(dt: float) -> void:
	if not _pin_follow(dt):
		return
	velocity = Vector3.ZERO
	var t = threat
	if kind == "husk":
		# still dangerous: claws at anything in reach, and tears itself loose
		_pinned_pose(dt, false)
		arm_l.rotation.x = 0.8 + sin(time * 13.0) * 0.9
		if wind < 0.0:
			arm_r.rotation.x = 0.8 + cos(time * 11.0) * 0.9
		if t != null and is_instance_valid(t):
			_face(target_pos(t) - global_position, dt)
			fire_t -= dt
			if (wind >= 0.0 or (fire_t <= 0.0 and global_position.distance_to(t.global_position) < 2.0)):
				fire_t = 0.7
				melee_tick(t, dt)
		rip_t -= dt
		lunge_cd -= dt
		if rip_t <= 0.0 and pin_limb != "" and not lost.has(pin_limb):
			_tear_free(Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)).normalized(), null)
			return
		# too weak to pull free... unless prey comes close enough to lunge at:
		# the effort of the lunge tears the limb off
		if pin_limb != "" and rip_t == INF and lunge_cd <= 0.0 and t != null and is_instance_valid(t) and threat_visible:
			var to := target_pos(t) - global_position
			to.y = 0.0
			var fwd := -model.global_transform.basis.z
			if to.length() < 2.8 and fwd.dot(to.normalized()) > 0.4:
				lunge_cd = 1.2
				if randf() < 0.55:
					_tear_free(to.normalized(), t)
					return
				# straining at it: not this time
				G.sfx.play("husk_pain", global_position + Vector3(0, 1.4, 0), 0.0, 0.2)
				model.position = Vector3(to.normalized().x, 0, to.normalized().z) * 0.12
		self_free_t -= dt
		if self_free_t <= 0.0:
			# the strongest work themselves off the pipe
			hp -= 20.0
			G.fx.blood(global_position + Vector3(0, 1.1, 0), Vector3.UP, true)
			G.sfx.play("husk_alert", global_position + Vector3(0, 1.4, 0), 4.0, 0.0)
			unpin(true)
			if hp <= 0.0:
				_die(Vector3.DOWN, 20.0)
		return
	# humans: fire support from the wall, then pass out, then bleed out
	if conscious:
		faint_t -= dt
		self_free_t -= dt
		if self_free_t <= 0.0:
			hp -= 12.0
			G.fx.blood(global_position + Vector3(0, 1.2, 0), Vector3.UP, false)
			G.sfx.play("warden_pain", global_position + Vector3(0, 1.5, 0), 2.0, 0.0)
			say("self_free")
			unpin(true)
			if hp <= 0.0:
				_die(Vector3.DOWN, 12.0)
			return
		if armed and pin_limb != "arm_r" and t != null and threat_visible:
			_face(threat_pos() - global_position, dt)
			try_burst()
			_burst_tick(dt)
			if randf() < dt * 0.15:
				say("pinned_fire")
		elif randf() < dt * 0.2:
			say("pinned")
		var firing := armed and pin_limb != "arm_r" and t != null and threat_visible
		if firing:
			_pose_warden(dt, 0.0)
		_pinned_pose(dt, firing)
		if faint_t <= 0.0:
			conscious = false
			say("passout")
	else:
		_pinned_pose(dt, false)
	bleedout_t -= dt
	if bleedout_t <= 0.0:
		_die(Vector3.DOWN, 10.0)


## The spear has stuck in a wall: hang the body against the surface, not
## inside it (inside, it could see and shoot through the wall).
func _settle_on_wall() -> void:
	pin_settled = true
	var dir := -pin_spear.global_transform.basis.z
	var tail := pin_spear.global_position - dir * 0.9
	var chest := global_position + Vector3(0, 1.1, 0)
	var from := Vector3(tail.x, chest.y, tail.z)
	var q := PhysicsRayQueryParameters3D.create(from - dir * 1.5, from + dir * 3.0, G.L_WORLD)
	q.exclude = [pin_spear.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var wall: Vector3 = r.position
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() < 0.2:
		# nailed to the floor: just keep them above it
		global_position.y = maxf(global_position.y, 0.0)
	else:
		# hang off the wall along its surface normal (not the spear's angle)
		var nrm: Vector3 = r.normal
		nrm.y = 0.0
		if nrm.length() < 0.3:
			nrm = -flat
		var want := wall + nrm.normalized() * 0.46
		global_position = Vector3(want.x, global_position.y, want.z)
	global_position.y = maxf(global_position.y, 0.0)
	_unstick()
	pin_local = pin_spear.global_transform.affine_inverse() * global_position


## Another spear through a limb of an already pinned body.
func add_pin(spear: Prop, limb: String) -> void:
	extra_pins.append([spear, limb])
	spear.add_collision_exception_with(self)
	if kind == "husk":
		# a spear through the body: no tearing loose any more
		if limb == "":
			rip_t = INF
	else:
		say("pinned")


## A limb holding a spear was cut off: that spear lets go. With nothing
## else holding the body, it drops free.
func _release_limb_pin(limb: String) -> void:
	for ep in extra_pins.duplicate():
		if ep[1] == limb:
			extra_pins.erase(ep)
			if is_instance_valid(ep[0]):
				ep[0].remove_collision_exception_with(self)
	if limb != pin_limb:
		return
	# the main spear was through that limb: hand over to another, or drop
	var nxt = null
	for ep in extra_pins:
		if is_instance_valid(ep[0]):
			nxt = ep
			break
	if nxt == null:
		unpin(false)
		return
	extra_pins.erase(nxt)
	if is_instance_valid(pin_spear):
		pin_spear.pinned_enemy = null
		pin_spear.remove_collision_exception_with(self)
	pin_spear = nxt[0]
	pin_limb = nxt[1]
	pin_spear.pinned_enemy = self
	pin_local = pin_spear.global_transform.affine_inverse() * global_position


## Push the body out of any wall it overlaps (the physics engine's own
## depenetration), and if its centre is still inside a wall cell, move it to
## the nearest open cell.
func _unstick() -> void:
	# walls take priority: overlapping a console or a sequencer is acceptable,
	# being squeezed into a wall by one is not
	var fixtures := get_tree().get_nodes_in_group("fixtures")
	for f in fixtures:
		add_collision_exception_with(f)
	var m := collision_mask
	collision_mask = G.L_WORLD
	for i in 6:
		move_and_collide(Vector3.ZERO, false, 0.02, true)
	collision_mask = m
	for f in fixtures:
		remove_collision_exception_with(f)
	var c: Vector2i = G.level.world_to_cell(global_position)
	if not G.level.walkable(c):
		var n: Vector2i = G.level._nearest_walkable(c)
		var p: Vector3 = G.level.cell_center(n.x, n.y)
		# step out toward the open cell, keeping close to the wall
		var out := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
		global_position += out.normalized() * minf(out.length(), maxf(0.5, out.length() - 0.8))
		collision_mask = G.L_WORLD
		for i in 4:
			move_and_collide(Vector3.ZERO, false, 0.02, true)
		collision_mask = m


func _overlaps_at(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36 * maxf(bs, 1.0)
	cap.height = 1.7 * bs
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.15 + cap.height * 0.5, 0))
	q.collision_mask = G.L_WORLD
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Coming off a spear wedged between a wall and something solid: step to
## the nearest spot where the body actually fits.
func _find_free_spot() -> void:
	var here := global_position
	if not _overlaps_at(here):
		return
	for r in [0.5, 0.9, 1.3, 1.8, 2.4]:
		for k in 12:
			var a := TAU * k / 12.0
			var p: Vector3 = here + Vector3(cos(a), 0, sin(a)) * float(r)
			if not G.level.walkable(G.level.world_to_cell(p)) or _overlaps_at(p):
				continue
			if not G.level._sees(here + Vector3(0, 0.6, 0), p + Vector3(0, 0.6, 0)):
				continue
			global_position = p
			return


## A pinned monster tears the pinned limb off and is free (lunging at
## `prey` if it did it to get at something).
func _tear_free(dir: Vector3, prey) -> void:
	sever(pin_limb, -dir, 2.0)
	hp -= 10.0
	G.fx.blood(global_position + Vector3(0, 1.0, 0), dir, true)
	G.sfx.play("husk_alert", global_position + Vector3(0, 1.4, 0), 4.0, 0.0)
	model.position = Vector3.ZERO
	if hp <= 0.0:
		_die(dir, 30.0)
		return
	if state == "pinned":
		# another spear still holds it: work on that one next
		rip_t = _rip_time() if pin_limb != "" else INF
		return
	if prey != null and is_instance_valid(prey):
		velocity = Vector3(dir.x, 0, dir.z) * 8.0 + Vector3(0, 3.0, 0)
		fire_t = 0.0
		wind = -1.0
		melee_tick(prey, 0.0)


## Humans only: out of the fight. Screaming first, then unconscious; they
## bleed out unless... well, they bleed out anyway, but slower if dragged
## to cover.
func go_down() -> void:
	if state == "downed" or kind != "warden":
		return
	state = "downed"
	conscious = true
	# some black out on the spot, some scream for a long time
	var tough: float = trt("toughness")
	scream_t = 0.4 if tough < 0.12 else randf_range(2.0, 4.0) + (1.0 - tough) * 5.0
	bleedout_t = randf_range(35.0, 50.0)
	crouched = false
	burst = 0
	nav_path = PackedVector3Array()
	velocity = Vector3.ZERO
	if gun_light:
		gun_light.get_parent().visible = false
	say("scream")
	# fall over: knees buckle, then a topple onto the back (see _fall_pose)
	fall_t = 0.0
	crawl_left = 6.0 if float(trt("toughness")) > 0.25 else 0.0
	model.position.x = 0.0
	model.position.z = 0.0
	var cap := cs_body.shape as CapsuleShape3D
	cap.height = 0.9
	cs_body.position.y = 0.45
	_lie_clear()


## Falling over (on the back, head behind): pick a direction with room for
## the body, so someone pinned with his back to a wall doesn't collapse into
## it, and shuffle off the wall if there's no full length free anywhere.
func _lie_clear() -> void:
	var space := get_world_3d().direct_space_state
	var base := global_position + Vector3(0, 0.3, 0)
	var need := 1.9 * bs
	var best_yaw := model.rotation.y
	var best_len := -1.0
	for k in 8:
		var yaw := model.rotation.y + TAU * float(k) / 8.0
		var hd := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		var q := PhysicsRayQueryParameters3D.create(base, base + hd * need, G.L_WORLD)
		q.exclude = [get_rid()]
		var r := space.intersect_ray(q)
		var free := need if r.is_empty() else base.distance_to(r.position)
		if free > best_len + 0.05:
			best_len = free
			best_yaw = yaw
		if free >= need:
			break
	# a wall within reach: sit back against it instead of falling (into it)
	if true:
		var wall_d := 9.0
		var wall_dir := Vector3.ZERO
		for k in 12:
			var hd2 := Basis(Vector3.UP, TAU * float(k) / 12.0) * Vector3(0, 0, 1)
			var q2 := PhysicsRayQueryParameters3D.create(base, base + hd2 * 1.6, G.L_WORLD)
			q2.exclude = [get_rid()]
			var r2 := space.intersect_ray(q2)
			if not r2.is_empty() and base.distance_to(r2.position) < wall_d:
				wall_d = base.distance_to(r2.position)
				wall_dir = hd2
		if wall_dir != Vector3.ZERO and wall_d < 1.05 * bs + 0.3:
			slumped = true
			# the model's back is +Z: point it at the wall
			model.rotation.y = atan2(wall_dir.x, wall_dir.z)
			var gap := 0.32 * bs
			if wall_d > gap:
				var p2 := global_position + wall_dir * (wall_d - gap)
				p2.y = global_position.y
				global_position = p2
			return
	model.rotation.y = best_yaw
	if best_len < need:
		# feet away from the wall: slide along the head direction's opposite
		var hd := Basis(Vector3.UP, best_yaw) * Vector3(0, 0, 1)
		var p := global_position - hd * (need - best_len)
		if G.level.walkable(G.level.world_to_cell(p)) and G.level._sees(base, p + Vector3(0, 0.3, 0)):
			global_position = p


func _downed_tick(dt: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if slumped:
		_slump_pose(dt)
		crawl_left = 0.0
	elif fall_t < 1.0:
		_fall_pose(dt)
	elif conscious and crawl_left > 0.0:
		_crawl_away(dt)
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0)
	move_and_slide()
	if fall_t >= 1.0 and not slumped and not (conscious and crawl_left > 0.0 and velocity.length() > 0.1):
		_writhe(dt)
	if conscious:
		scream_t -= dt
		if randf() < dt * 0.8:
			say("scream")
			G.sfx.play("warden_pain", global_position + Vector3(0, 0.5, 0), -2.0, 0.2)
		if scream_t <= 0.0:
			conscious = false
			say("passout")
	bleedout_t -= dt
	if bleedout_t <= 0.0:
		_die(Vector3.DOWN, 10.0)


## Going down: the knees give, the body folds forward a little, then it
## topples back and lands with a small bounce.
## Slumped against a wall: knees buckle, the back slides down the wall, and
## they end up sitting, legs out, head lolling, a hand pressed to the wound.
func _slump_pose(dt: float) -> void:
	fall_t = minf(1.0, fall_t + dt * 1.4)
	var a := clampf(fall_t / 0.45, 0.0, 1.0)
	var b := clampf((fall_t - 0.3) / 0.7, 0.0, 1.0)
	var e := b * b * (3.0 - 2.0 * b)
	# (unconscious: the whole body sags sideways a little)
	model.rotation.x = lerpf(0.0, 0.2, e)
	model.rotation.z = lerpf(model.rotation.z, 0.0 if conscious else 0.18, minf(1.0, dt * 1.5))
	model.position.y = lerpf(-0.3 * a, -0.58, e) * bs
	leg_l.rotation.x = lerpf(1.0 * a, 1.45, e)
	leg_r.rotation.x = lerpf(0.8 * a, 1.25, e)
	if knees.has("l"):
		(knees["l"] as Node3D).rotation.x = lerpf(-1.6 * a, -0.25, e)
		(knees["r"] as Node3D).rotation.x = lerpf(-1.4 * a, -0.55, e)
	var breath := sin(time * 2.2) * 0.04
	if conscious:
		arm_l.rotation = arm_l.rotation.lerp(Vector3(0.9 + breath, 0, -0.35), minf(1.0, dt * 4.0))
		arm_r.rotation = arm_r.rotation.lerp(Vector3(0.2, 0, 0.45), minf(1.0, dt * 4.0))
	else:
		arm_l.rotation = arm_l.rotation.lerp(Vector3(0.05, 0, -0.25), minf(1.0, dt * 2.0))
		arm_r.rotation = arm_r.rotation.lerp(Vector3(0.05, 0, 0.25), minf(1.0, dt * 2.0))
	if fall_t >= 1.0 and fall_t - dt * 1.4 < 1.0:
		G.sfx.play("thud_flesh", global_position, -6.0, 0.1)


func _fall_pose(dt: float) -> void:
	fall_t = minf(1.0, fall_t + dt * 1.5)
	var a := clampf(fall_t / 0.38, 0.0, 1.0)
	var b := clampf((fall_t - 0.38) / 0.62, 0.0, 1.0)
	var bb := b * b
	var land := sin(clampf((fall_t - 0.85) / 0.15, 0.0, 1.0) * PI) * 0.08
	model.rotation.x = lerpf(0.28 * a, 1.45, bb) - land
	model.position.y = lerpf(-0.42 * a, 0.2, bb)
	leg_l.rotation.x = lerpf(1.1 * a, 0.25, bb)
	leg_r.rotation.x = lerpf(0.8 * a, 0.1, bb)
	if knees.has("l"):
		(knees["l"] as Node3D).rotation.x = lerpf(-1.9 * a, -0.5, bb)
		(knees["r"] as Node3D).rotation.x = lerpf(-1.6 * a, -0.2, bb)
	# arms fly out as they go over
	arm_l.rotation = Vector3(lerpf(0.4, 2.4, b), 0, lerpf(-0.2, -0.9, b))
	arm_r.rotation = Vector3(lerpf(0.4, 2.2, b), 0, lerpf(0.2, 0.9, b))
	if fall_t >= 1.0:
		G.sfx.play("thud_flesh", global_position, -4.0, 0.1)


## Downed but conscious (and tough): scoot away from the danger on the back,
## pushing with the heels and digging in with the elbows, until out of sight.
func _crawl_away(dt: float) -> void:
	var t = threat
	if t == null or not is_instance_valid(t) or (t is Enemy and not t.alive):
		crawl_left = 0.0
		return
	var away := global_position - (t as Node3D).global_position
	away.y = 0.0
	if away.length() > 26.0 or not _sees_point((t as Node3D).global_position + Vector3(0, 1.2, 0)):
		# out of sight: stay put and keep quiet
		crawl_left = minf(crawl_left, 0.5)
	away = away.normalized()
	var ahead := global_position + away * 0.9
	if not G.level.walkable(G.level.world_to_cell(ahead)):
		away = away.rotated(Vector3.UP, 1.2)
	# head first: the head lies along the model's +Z
	model.rotation.y = lerp_angle(model.rotation.y, atan2(away.x, away.z), dt * 3.0)
	var push := maxf(0.0, sin(time * 5.0))
	velocity.x = away.x * (0.25 + push * 0.6)
	velocity.z = away.z * (0.25 + push * 0.6)
	crawl_left -= dt * (0.25 + push * 0.6)
	var s1 := sin(time * 5.0)
	model.rotation.x = lerpf(model.rotation.x, 1.35, dt * 4.0)
	model.rotation.z = s1 * 0.06
	leg_l.rotation.x = 0.6 + s1 * 0.45
	leg_r.rotation.x = 0.6 - s1 * 0.45
	if knees.has("l"):
		(knees["l"] as Node3D).rotation.x = -1.3 - s1 * 0.5
		(knees["r"] as Node3D).rotation.x = -1.3 + s1 * 0.5
	arm_l.rotation = Vector3(2.5 + s1 * 0.35, 0, -0.55)
	arm_r.rotation = Vector3(2.5 - s1 * 0.35, 0, 0.55)
	if randf() < dt * 0.6:
		say("scream")


## Hanging on a spear: the pinned limb stretched up the pipe, the free hand
## clawing at it, legs kicking and the body twisting while there's fight
## left; limp when they black out.
func _pinned_pose(dt: float, firing: bool) -> void:
	var live := conscious or kind == "husk"
	var k := clampf(dt * 6.0, 0.0, 1.0)
	var s1 := sin(time * 6.5)
	var s2 := sin(time * 4.3 + 1.0)
	if live:
		model.rotation.x = lerpf(model.rotation.x, 0.18 + s2 * 0.05, k)
		model.rotation.z = lerpf(model.rotation.z, s1 * 0.09, k)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.35 + s1 * 0.45, k)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.3 - s2 * 0.45, k)
		if knees.has("l"):
			(knees["l"] as Node3D).rotation.x = lerpf((knees["l"] as Node3D).rotation.x, -0.7 - maxf(0.0, s1) * 0.7, k)
			(knees["r"] as Node3D).rotation.x = lerpf((knees["r"] as Node3D).rotation.x, -0.7 - maxf(0.0, -s2) * 0.7, k)
	else:
		model.rotation.x = lerpf(model.rotation.x, 0.42, dt * 2.0)
		model.rotation.z = lerpf(model.rotation.z, 0.12, dt * 2.0)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.12, dt * 2.0)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.05, dt * 2.0)
		if knees.has("l"):
			(knees["l"] as Node3D).rotation.x = lerpf((knees["l"] as Node3D).rotation.x, -0.35, dt * 2.0)
			(knees["r"] as Node3D).rotation.x = lerpf((knees["r"] as Node3D).rotation.x, -0.2, dt * 2.0)
	if pin_limb == "leg_l" or pin_limb == "leg_r":
		var lg: Node3D = leg_l if pin_limb == "leg_l" else leg_r
		lg.rotation.x = lerpf(lg.rotation.x, 1.0, k)
	if firing or kind == "husk":
		return
	var pinned_arm: Node3D = arm_l if pin_limb == "arm_l" else (arm_r if pin_limb == "arm_r" else null)
	var free_arm: Node3D = arm_r if pin_limb == "arm_l" else (arm_l if pin_limb == "arm_r" else null)
	if not live:
		arm_l.rotation = arm_l.rotation.lerp(Vector3(0.1, 0, -0.2), dt * 3.0)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(0.1, 0, 0.2), dt * 3.0)
		if pinned_arm:
			pinned_arm.rotation = pinned_arm.rotation.lerp(Vector3(2.3, 0, -0.6 if pinned_arm == arm_l else 0.6), dt * 3.0)
		return
	if pinned_arm:
		pinned_arm.rotation = pinned_arm.rotation.lerp(Vector3(2.35 + s2 * 0.08, 0, -0.65 if pinned_arm == arm_l else 0.65), k)
		free_arm.rotation = free_arm.rotation.lerp(Vector3(2.0 + s1 * 0.25, 0, 0.75 if free_arm == arm_l else -0.75), k)
	else:
		# through the body: both hands clutch at the pipe
		arm_l.rotation = arm_l.rotation.lerp(Vector3(1.05 + s1 * 0.15, 0, 0.45), k)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(1.05 - s1 * 0.15, 0, -0.45), k)


## Freed (pulled off the wall, or tore free): get up off the floor before
## fighting again.
func _getup_pose(dt: float) -> void:
	getup_t -= dt
	var k := clampf(getup_t / 1.1, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	model.position.y = -0.45 * e
	model.rotation.x = 0.45 * e
	leg_l.rotation.x = 1.2 * e
	leg_r.rotation.x = 0.5 * e
	if knees.has("l"):
		(knees["l"] as Node3D).rotation.x = -1.6 * e
		(knees["r"] as Node3D).rotation.x = -1.9 * e
	arm_l.rotation = Vector3(0.9 * e, 0, -0.3 * e)
	arm_r.rotation = Vector3(0.6 * e, 0, 0.3 * e)


## Waist-high cover in the way (and room above it): vault over.
func _try_vault(hv: Vector3) -> void:
	if vault_t > 0.0 or hv.length() < 1.0 or not is_on_floor() or crawling or variant == "brute":
		return
	var dir := Vector3(hv.x, 0, hv.z).normalized()
	var space := get_world_3d().direct_space_state
	var p := global_position
	var low := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, 0.5, 0) + dir * 0.85, G.L_WORLD | G.L_PROP)
	low.exclude = [get_rid()]
	if space.intersect_ray(low).is_empty():
		return
	var high := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, 1.5, 0) + dir * 1.6, G.L_WORLD)
	high.exclude = [get_rid()]
	if not space.intersect_ray(high).is_empty():
		return
	vault_t = 0.55
	vault_v = dir * 3.6
	velocity.y = 6.4
	G.sfx.play("step", p, 0.0, 0.1)


## Mid-vault: one hand on the cover, legs tucked to the side.
func _vault_pose(dt: float) -> void:
	var k := clampf(vault_t / 0.55, 0.0, 1.0)
	var s := sin(k * PI)
	model.rotation.x = lerpf(model.rotation.x, 0.35 * s, dt * 14.0)
	model.rotation.z = lerpf(model.rotation.z, -0.25 * s, dt * 14.0)
	leg_l.rotation.x = 1.3 * s
	leg_r.rotation.x = 0.9 * s
	if knees.has("l"):
		(knees["l"] as Node3D).rotation.x = -1.9 * s
		(knees["r"] as Node3D).rotation.x = -1.6 * s
	arm_l.rotation = Vector3(1.0 * s, 0, -0.35 * s)


## Staggered by a hard hit: knocked back a step, arms thrown out.
## A shock cell's lightning: stunned where they stand for a few seconds.
func shock(secs: float) -> void:
	if not alive or state != "normal":
		return
	shock_t = maxf(shock_t, secs)
	burst = 0
	alert()


func _shocked(dt: float) -> void:
	shock_t -= dt
	velocity.x *= 0.85
	velocity.z *= 0.85
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0)
	move_and_slide()
	# every muscle at once
	var j := 0.25 if shock_t > 0.3 else 0.08
	model.rotation.z = randf_range(-0.07, 0.07) * j * 4.0
	model.rotation.x = lerpf(model.rotation.x, -0.15, dt * 10.0)
	arm_l.rotation = Vector3(randf_range(0.6, 1.6), randf_range(-0.3, 0.3), randf_range(-1.2, -0.4))
	arm_r.rotation = Vector3(randf_range(0.6, 1.6), randf_range(-0.3, 0.3), randf_range(0.4, 1.2))
	if randf() < dt * 8.0:
		G.fx.sparks(global_position + Vector3(randf_range(-0.3, 0.3), randf_range(0.6, 1.6), randf_range(-0.3, 0.3)), Vector3.UP, 3)
	_need_sync = true


func _stagger(dt: float) -> void:
	stagger_t -= dt
	var k := clampf(stagger_t / 0.45, 0.0, 1.0)
	velocity.x = stagger_dir.x * stagger_sp * k
	velocity.z = stagger_dir.z * stagger_sp * k
	velocity.y = maxf(velocity.y - 15.0 * dt, -20.0)
	move_and_slide()
	if stagger_sp > STAGGER_SP:
		_shove_hits(k)
		if not alive or state != "normal":
			return
	if stagger_t <= 0.0:
		stagger_sp = STAGGER_SP
	var s1 := sin(time * 18.0)
	model.rotation.x = lerpf(model.rotation.x, -0.32 * k, dt * 14.0)
	model.rotation.z = s1 * 0.06 * k
	arm_l.rotation = arm_l.rotation.lerp(Vector3(1.3 + s1 * 0.4, 0, -0.9), dt * 14.0)
	arm_r.rotation = arm_r.rotation.lerp(Vector3(1.1 - s1 * 0.4, 0, 0.9), dt * 14.0)
	leg_l.rotation.x = lerpf(leg_l.rotation.x, -0.3 * k, dt * 10.0)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.35 * k, dt * 10.0)


## Shot dead: a hand to the wound, the knees go, the body folds... then the
## ragdoll takes over from that pose.
func _throe(dt: float) -> void:
	dying_t -= dt
	var k := 1.0 - clampf(dying_t / 0.5, 0.0, 1.0)
	var e := k * k
	model.position.y = -0.35 * e
	model.rotation.x = lerpf(model.rotation.x, 0.55 * e, dt * 10.0)
	leg_l.rotation.x = 1.0 * e
	leg_r.rotation.x = 0.6 * e
	if knees.has("l"):
		(knees["l"] as Node3D).rotation.x = -1.5 * e
		(knees["r"] as Node3D).rotation.x = -1.2 * e
	arm_l.rotation = arm_l.rotation.lerp(Vector3(1.2, 0, 0.65), dt * 9.0)
	arm_r.rotation = arm_r.rotation.lerp(Vector3(0.3, 0, 0.5 * e), dt * 6.0)
	if dying_t <= 0.0:
		dying_t = 0.0
		_finish_death(die_dir, die_dmg, false, false, Vector3.ZERO)


func _writhe(dt: float) -> void:
	if conscious:
		arm_l.rotation.x = 0.4 + sin(time * 9.0) * 0.7
		arm_r.rotation.x = 0.4 + cos(time * 7.0) * 0.7
		leg_l.rotation.x = 0.6 + sin(time * 6.0) * 0.4
		leg_r.rotation.x = 0.2 + cos(time * 5.0) * 0.25
		if knees.has("l"):
			(knees["l"] as Node3D).rotation.x = -1.1 - sin(time * 6.0) * 0.4
			(knees["r"] as Node3D).rotation.x = -0.4
	else:
		arm_l.rotation = arm_l.rotation.lerp(Vector3(0.0, 0, -0.5), dt * 2.0)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(0.0, 0, 0.5), dt * 2.0)


## A teammate drags us by the collar to safety.
func start_drag(by: Enemy) -> void:
	if state != "downed":
		return
	state = "dragged"
	dragger = by
	collision_mask = 0


func end_drag() -> void:
	if state != "dragged":
		return
	state = "downed"
	dragger = null
	collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY
	_unstick()
	# safe behind cover, they last a lot longer
	bleedout_t += 30.0


func _dragged_tick(dt: float) -> void:
	if dragger == null or not is_instance_valid(dragger) or not dragger.alive or dragger.state != "normal":
		end_drag()
		return
	var back := dragger.model.global_transform.basis.z
	back.y = 0.0
	var want := dragger.global_position + back.normalized() * 0.9
	var nxt := global_position.lerp(Vector3(want.x, global_position.y, want.z), minf(1.0, dt * 8.0))
	# (the dragger turning by a wall must not shove the body into it)
	if G.level.walkable(G.level.world_to_cell(nxt)) and G.level._sees(dragger.global_position + Vector3(0, 0.5, 0), nxt + Vector3(0, 0.5, 0)):
		global_position = nxt
	# pulled by the collar: head towards the rescuer, half sitting, arms up
	# over the head, legs trailing behind
	var to_d := dragger.global_position - global_position
	model.rotation.y = lerp_angle(model.rotation.y, atan2(to_d.x, to_d.z), dt * 6.0)
	var bob := sin(time * 7.0) * 0.04
	model.rotation.x = lerpf(model.rotation.x, 1.12 + bob, dt * 5.0)
	model.position.y = lerpf(model.position.y, 0.32, dt * 5.0)
	arm_l.rotation = arm_l.rotation.lerp(Vector3(2.75, 0, -0.25), dt * 6.0)
	arm_r.rotation = arm_r.rotation.lerp(Vector3(2.75, 0, 0.25), dt * 6.0)
	leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.08 + bob, dt * 4.0)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.02 - bob, dt * 4.0)
	if knees.has("l"):
		(knees["l"] as Node3D).rotation.x = lerpf((knees["l"] as Node3D).rotation.x, -0.25, dt * 4.0)
		(knees["r"] as Node3D).rotation.x = lerpf((knees["r"] as Node3D).rotation.x, -0.45, dt * 4.0)
	bleedout_t -= dt * 0.5
	if bleedout_t <= 0.0:
		_die(Vector3.DOWN, 10.0)


# ---------------------------------------------------------- personality ----

func _roll_traits() -> void:
	var tint := Color.WHITE
	if kind == "husk":
		traits = {
			"strength": randf(),
			"stalker": randf() < 0.3,
			"hunger": randf(),
			"aim": 1.0,
			"reaction": randf_range(0.12, 0.35),
			"silent": randf() < 0.25,
			"claw": randf_range(0.8, 1.3),
			"swing_cd": randf_range(0.45, 0.95),
		}
		speed *= randf_range(0.82, 1.22)
		hp *= randf_range(0.85, 1.25)
		# skin: pale, grey-green, flushed
		tint = [Color(1.0, 1.0, 1.0), Color(0.82, 0.92, 0.8), Color(1.05, 0.86, 0.82), Color(0.9, 0.88, 0.95)][randi() % 4]
		melee_mult *= float(traits.claw)
	else:
		traits = {
			"bravery": randf(),
			"aim": randf_range(0.65, 1.3),
			"reaction": randf_range(0.15, 0.45),
			"toughness": randf(),
			"chatty": randf_range(0.3, 1.0),
		}
		grenades = [0, 1, 1, 2][randi() % 4]
		aim_mult *= float(traits.aim)
		speed *= randf_range(0.9, 1.12)
		var v := randf_range(0.82, 1.1)
		tint = Color(v, v, v * randf_range(0.95, 1.06))
	for m in mats:
		TexGen.set_tint(m[0], tint)


func trt(k: String, def := 0.5):
	return traits.get(k, def)


## Monsters: can it tear the limb it's pinned by off right away?
func _rip_time() -> float:
	var st: float = trt("strength")
	if st > 0.45:
		return lerpf(8.0, 2.5, (st - 0.45) / 0.55)
	# too weak: stuck until something walks into reach (see _pinned_tick)
	return INF


# -------------------------------------------------------------- variants ----

## Extra body parts for the variants (added before the parts are merged).
func _variant_body() -> void:
	acc = true
	_variant_body_parts()
	acc = false


func _variant_body_parts() -> void:
	match variant:
		"hunter":
			# heavy black armour: three plates (chest, both shoulders), red sensor eyes, a cape of cables
			var arm := Color(0.13, 0.13, 0.15)
			var trim := Color(1.0, 0.2, 0.12)
			for spec in [[model, Vector3(0, 1.42, -0.2), Vector3(0.5, 0.42, 0.08)], [arm_l, Vector3(-0.04, 0.03, 0), Vector3(0.24, 0.2, 0.26)], [arm_r, Vector3(0.04, 0.03, 0), Vector3(0.24, 0.2, 0.26)]]:
				var pv := Node3D.new()
				(spec[0] as Node3D).add_child(pv)
				pv.position = (spec[1] as Vector3) * bs
				var bone := "chest" if spec[0] == model else ("arm_l" if spec[0] == arm_l else "arm_r")
				_part(pv, spec[2], Vector3.ZERO, arm, Vector3.ZERO, bone, "gunmetal", 0.04)
				_glow(pv, Vector3((spec[2] as Vector3).x * 0.8, 0.02, 0.02), Vector3(0, -(spec[2] as Vector3).y * 0.42, -(spec[2] as Vector3).z * 0.55), trim, bone)
				plate_nodes.append(pv)
			plates = 3
			for ex in [-0.055, 0.055]:
				_rglow(model, "cyl", Vector3(0.062, 0.012, 0.062), Vector3(ex, 1.84, -0.186), trim, Vector3(PI * 0.5, 0, 0), "head")
			for k in 5:
				_rp(model, "cyl", Vector3(0.03, 0.7, 0.03), Vector3(-0.16 + k * 0.08, 1.1, 0.27), arm, Vector3(0.12, 0, 0), "chest", "gunmetal")
		"crawler":
			var bone := Color(0.25, 0.23, 0.2)
			for k in 5:
				_rp(husk_torso, "cyl", Vector3(0.04, 0.16, 0.04), Vector3(0, 0.12 + k * 0.11, 0.13), bone, Vector3(-0.7, 0, 0), "chest", "skin", 0.1)
		"brute":
			var hide := Color(0.8, 0.74, 0.6)
			var bone := Color(0.95, 0.9, 0.78)
			# hunched shoulder hump, bone spurs along the spine, swollen arms, club fists
			_rp(husk_torso, "blob", Vector3(0.66, 0.36, 0.46), Vector3(0, 0.55, 0.06), hide, Vector3.ZERO, "chest", "skin", 1.0, 51)
			for k in 5:
				_rp(husk_torso, "cyl", Vector3(0.06, 0.18, 0.06), Vector3(-0.2 + k * 0.1, 0.64, 0.25), bone, Vector3(-0.6, 0, 0), "chest", "skin", 0.15)
			for arm in [arm_l, arm_r]:
				var ab: String = "arm_l" if arm == arm_l else "arm_r"
				_rp(arm, "blob", Vector3(0.24, 0.3, 0.24), Vector3(0, -0.88, 0), hide, Vector3.ZERO, ab, "skin", 1.0, 53)
				_rp(arm, "blob", Vector3(0.22, 0.32, 0.22), Vector3(0, -0.3, 0), hide, Vector3.ZERO, ab, "skin", 1.0, 57)
				for k in 3:
					_rp(arm, "cyl", Vector3(0.05, 0.12, 0.05), Vector3(-0.06 + k * 0.06, -1.02, -0.06), bone, Vector3(PI - 0.4, 0, 0), ab, "skin", 0.15)
		"shield":
			# a riot shield held out in front, with a view slit
			shield_node = _pivot(Vector3(-0.05, 1.12, -0.52))
			# (the modelled riot shield, the same one that drops when it's torn away)
			var sm := MeshInstance3D.new()
			sm.mesh = PropModels.build("shield")
			sm.set_meta("tex", "metal")
			sm.set_meta("col", Color.WHITE)
			sm.rotation = Vector3(0.05, 0, 0)
			sm.scale = Vector3.ONE * bs
			shield_node.add_child(sm)
			parts.append([sm, "shield", Vector3(0.78, 1.2, 0.07) * bs])
			_glow(shield_node, Vector3(0.4, 0.09, 0.01), Vector3(0, 0.34, -0.043), Color(0.3, 0.9, 1.0), "shield")
			has_shield = true
		"marksman":
			# long barrel, scope, red visor
			var dark := Color(0.2, 0.21, 0.23)
			_rp(gun_rig, "cyl", Vector3(0.028, 0.44, 0.028), Vector3(0, 0.03, -1.05), dark, Vector3(PI * 0.5, 0, 0), "gun", "gunmetal")
			_rp(gun_rig, "cyl", Vector3(0.05, 0.26, 0.05), Vector3(0, 0.16, -0.3), dark, Vector3(PI * 0.5, 0, 0), "gun", "gunmetal")
			_rp(gun_rig, "cyl", Vector3(0.065, 0.05, 0.065), Vector3(0, 0.16, -0.44), dark, Vector3(PI * 0.5, 0, 0), "gun", "gunmetal")
			_rglow(gun_rig, "cyl", Vector3(0.045, 0.01, 0.045), Vector3(0, 0.16, -0.468), Color(1.0, 0.2, 0.15), Vector3(PI * 0.5, 0, 0), "gun")
			for ex in [-0.055, 0.055]:
				_rglow(model, "cyl", Vector3(0.062, 0.012, 0.062), Vector3(ex, 1.84, -0.186), Color(1.0, 0.25, 0.2), Vector3(PI * 0.5, 0, 0), "head")
			muzzle.position = Vector3(0, 0.03, -1.28)
			laser = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.012, 0.012, 1.0)
			laser.mesh = bm
			var lm := StandardMaterial3D.new()
			lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lm.albedo_color = Color(1.0, 0.15, 0.1, 0.8)
			lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			laser.material_override = lm
			laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			laser.top_level = true
			laser.visible = false
			add_child(laser)


func _variant_stats() -> void:
	match variant:
		"brute":
			hp = 260.0 * randf_range(0.9, 1.15)
			speed = 3.3
			melee_mult *= 2.2
			traits.strength = maxf(float(traits.strength), 0.8)
			traits.stalker = false
			traits.swing_cd = 1.1
		"crawler":
			hp = 28.0
			speed = 4.2 * randf_range(0.92, 1.1)
			melee_mult *= 0.7
			traits.stalker = false
			traits.swing_cd = 0.45
			crawling = true
			_crawl_pose()
		"shield":
			hp = 70.0
			speed = 2.6
			traits.bravery = 0.95
			grenades = 0
		"hunter":
			hp = 340.0
			speed = 3.7
			traits.bravery = 1.0
			traits.aim = 1.15
			traits.toughness = 1.0
			aim_mult = 1.15
			grenades = 2
		"marksman":
			hp = 45.0
			traits.bravery = 0.5
			traits.aim = 1.0
			aim_mult = 1.0
			mag = 5


func _crawl_pose() -> void:
	model.rotation.x = -1.25
	model.position.y = 0.12 * bs
	var cap := cs_body.shape as CapsuleShape3D
	cap.height = 0.9 * bs
	cs_body.position.y = 0.45 * bs


## Shield troopers: does the shield stop a hit coming along `dir` at `pos`?
func shield_blocks(pos: Vector3, dir: Vector3) -> bool:
	# (stumbling from a kick, his guard is open)
	if not has_shield or state != "normal" or not alive or stagger_t > 0.0:
		return false
	var fwd := -model.global_transform.basis.z
	var h := pos.y - global_position.y
	return fwd.dot(-dir.normalized()) > 0.35 and h > 0.2 and h < 1.85


## The tether tears the shield out of his hands: it becomes a prop (held).
func _rip_plate() -> Prop:
	var pv: Node3D = null
	for n in plate_nodes:
		if is_instance_valid(n) and (n as Node3D).visible:
			pv = n
			break
	if pv == null:
		plates = 0
		return null
	plates -= 1
	var at := pv.global_position
	var rot := pv.global_transform.basis
	pv.visible = false
	stagger_t = 0.6
	stagger_dir = -model.global_transform.basis.z
	G.sfx.play("thud_metal", at, 4.0, 0.1)
	G.fx.sparks(at, Vector3.UP, 16)
	if G.hud:
		G.hud.subtitle("THE HUNTER", ["ARMOUR BREACH.", "IRRELEVANT.", "YOU ONLY DELAY IT."][randi() % 3], Color(1.0, 0.35, 0.3), 2.5)
	var pr := Prop.new()
	get_parent().add_child(pr)
	pr.setup("plate", at)
	pr.global_transform = Transform3D(rot.orthonormalized(), at)
	return pr


## The armour plate the tether would grab next (the Hunter).
func plate_pos() -> Vector3:
	for pv in plate_nodes:
		if is_instance_valid(pv) and (pv as Node3D).visible:
			return (pv as Node3D).global_position
	return global_position + Vector3(0, 1.4, 0)


func rip_shield() -> Prop:
	if plates > 0:
		return _rip_plate()
	if not has_shield:
		return null
	has_shield = false
	var at := shield_node.global_position
	var rot := shield_node.global_transform.basis
	shield_node.visible = false
	for p in parts:
		if p[1] == "shield" and is_instance_valid(p[0]):
			(p[0] as Node3D).visible = false
	traits.bravery = 0.35
	flinch = 0.8
	say("shield_lost")
	var pr := Prop.new()
	get_parent().add_child(pr)
	pr.setup("shield", at)
	pr.global_transform = Transform3D(rot, at)
	return pr


## Brutes shrug off the first spear.
func absorb_pin() -> bool:
	if variant == "brute" and pins_taken == 0:
		pins_taken += 1
		G.sfx.play("husk_alert", global_position + Vector3(0, 2.0, 0), 4.0, 0.0)
		flinch = 0.4
		return true
	return false


## Brutes: rip a prop off the floor and hurl it at the target.
func _brute_throw(dt: float, t: Node3D) -> bool:
	throw_t -= dt
	if carry_body != null:
		return _brute_carry_body(dt, t)
	if carried != null:
		if not is_instance_valid(carried) or carried.dead:
			carried = null
			return false
		var hold := global_position + Vector3(0, 3.0, 0) - model.global_transform.basis.z * 0.3
		carried.linear_velocity = (hold - carried.global_position) * 8.0
		carried.angular_velocity = Vector3.ZERO
		aim_t += dt
		arm_l.rotation.x = 2.9
		arm_r.rotation.x = 2.9
		_face(target_pos(t) - global_position, dt)
		if aim_t > 0.75:
			var from := carried.global_position
			var to := target_pos(t) - from
			var flat := Vector2(to.x, to.z).length()
			var tt := clampf(flat / 22.0, 0.35, 1.0)
			carried.held = false
			carried.gravity_scale = 1.0
			carried.linear_velocity = Vector3(to.x / tt, (to.y + 4.9 * tt * tt) / tt, to.z / tt)
			carried.hostile_t = 2.0
			carried.trail_t = 0.8
			remove_collision_exception_with(carried)
			G.sfx.play("swipe", global_position + Vector3(0, 2.0, 0), 4.0, 0.1)
			carried = null
			aim_t = 0.0
			throw_t = randf_range(5.0, 8.0)
		return true
	if throw_t > 0.0 or not threat_visible:
		return false
	# a helpless soldier (or a corpse) in reach and someone to throw it at
	if _body_in_reach():
		var alt := _throw_target(null)
		if alt and _brute_pick_body():
			throw_at = alt
			return true
	var d := flat_dist(t.global_position)
	if d < 5.0 or d > 18.0:
		return false
	# soldiers (downed or dead) make the best missiles, at their friends
	if _brute_pick_body():
		return true
	var best: Prop = null
	var bd := 3.5
	for n in get_tree().get_nodes_in_group("props"):
		var pr := n as Prop
		if pr == null or pr.dead or pr.held or pr.mass > 45.0 or pr.freeze:
			continue
		var pd := global_position.distance_to(pr.global_position)
		if pd < bd:
			bd = pd
			best = pr
	if best == null:
		throw_t = 1.5
		return false
	carried = best
	carried.held = true
	carried.gravity_scale = 0.0
	carried.sleeping = false
	add_collision_exception_with(carried)
	aim_t = 0.0
	G.sfx.play("husk_alert", global_position + Vector3(0, 2.0, 0), 2.0, 0.1)
	return true


## Someone worth throwing a body at (5..18 m, in sight), other than `not_this`.
func _throw_target(not_this: Node3D) -> Node3D:
	var best: Node3D = null
	var bd := 18.0
	var eye := global_position + Vector3(0, 2.2, 0)
	var cands: Array = G.enemies.filter(func(o): return is_instance_valid(o) and o != self and o != not_this and o.alive and o.kind == "warden" and o.state == "normal")
	if G.alive_player() and not G.ghost:
		cands.append(G.player)
	for o in cands:
		var od := flat_dist(o.global_position)
		if od < 5.0 or od > bd:
			continue
		if not _clear_throw(eye + Vector3(0, 0.8, 0), o.global_position + Vector3(0, 1.0, 0)):
			continue
		bd = od
		best = o
	return best


## Nothing solid (walls, containers, decks) between here and there?
func _clear_throw(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, G.L_WORLD)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _body_in_reach() -> bool:
	for o in G.enemies:
		if is_instance_valid(o) and o != self and o.alive and o.kind == "warden" and o.state == "downed" \
				and global_position.distance_to(o.global_position) < 4.0:
			return true
	for n in get_tree().get_nodes_in_group("ragdolls"):
		var rd := n as Ragdoll
		if rd and rd.bodies.has("chest") and is_instance_valid(rd.bodies["chest"]) \
				and global_position.distance_to((rd.bodies["chest"] as Node3D).global_position) < 4.0 and rd.grabbable():
			return true
	return false


## Trying to walk but going nowhere (a barrel wedged against a pillar, a
## corner): shove whatever is in the way and step to the side for a moment.
func _check_stuck(hv: Vector3, dt: float) -> void:
	if hv.length() > 1.0 and Vector2(velocity.x, velocity.z).length() < 0.35 * hv.length():
		stuck_t += dt
	else:
		stuck_t = maxf(0.0, stuck_t - dt * 2.0)
	if stuck_t < 0.5:
		return
	stuck_t = 0.0
	var fwd := Vector3(hv.x, 0, hv.z).normalized()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o = c.get_collider()
		if o is RigidBody3D and not (o as RigidBody3D).freeze and o.get("held") != true:
			var rb := o as RigidBody3D
			rb.sleeping = false
			rb.apply_central_impulse((fwd - c.get_normal()).normalized() * minf(rb.mass, 60.0) * 3.5 + Vector3(0, minf(rb.mass, 60.0) * 1.0, 0))
	var side := Vector3(-fwd.z, 0, fwd.x) * (1.0 if randf() < 0.5 else -1.0)
	sidestep_dir = side
	sidestep_t = 0.7
	nav_repath_t = 0.0


## Brute: grab a downed soldier or a soldier's corpse within reach.
func _brute_pick_body() -> bool:
	var best: Node = null
	var bd := 4.0
	for o in G.enemies:
		if is_instance_valid(o) and o != self and o.alive and o.kind == "warden" and o.state == "downed":
			var od := global_position.distance_to(o.global_position)
			if od < bd:
				bd = od
				best = o
	for n in get_tree().get_nodes_in_group("ragdolls"):
		var rd := n as Ragdoll
		if rd == null or not rd.grabbable():
			continue
		var od := global_position.distance_to((rd.bodies["chest"] as Node3D).global_position)
		if od < bd:
			bd = od
			best = rd
	if best == null:
		return false
	carry_body = best
	aim_t = 0.0
	if best is Enemy:
		var e: Enemy = best
		e.state = "carried"
		e.carrier = self
		e.hurl_t = 6.0
		e.conscious = true
		e.collision_mask = 0
		add_collision_exception_with(e)
		e.say("grabbed")
		G.sfx.play("warden_pain", e.global_position + Vector3(0, 0.5, 0), 2.0, 0.2)
	else:
		(best as Ragdoll).lift(self)
	G.sfx.play("husk_alert", global_position + Vector3(0, 2.0, 0), 4.0, 0.1)
	# the soldiers see it coming
	for o in G.enemies:
		if is_instance_valid(o) and o != best and o.alive and o.kind == "warden" and o.state == "normal" \
				and o.global_position.distance_to(global_position) < 22.0:
			o.say("body")
			break
	return true


func _brute_carry_body(dt: float, t: Node3D) -> bool:
	var b = carry_body
	# the soldier died up there: keep hold of the corpse
	if b is Enemy and is_instance_valid(b) and not b.alive and b.ragdoll and is_instance_valid(b.ragdoll):
		b = b.ragdoll
		carry_body = b
		(b as Ragdoll).lift(self)
	var ok := is_instance_valid(b)
	if ok and b is Enemy:
		ok = b.alive and b.state == "carried" and b.carrier == self
	elif ok and b is Ragdoll:
		ok = (b as Ragdoll).lifted_by == self and b.bodies.has("chest") and is_instance_valid(b.bodies["chest"])
	if not ok:
		_brute_release()
		return false
	if throw_at != null and is_instance_valid(throw_at) and (throw_at == G.player or throw_at.alive):
		t = throw_at
	else:
		throw_at = null
		if t == carry_body or (b is Enemy and t == b):
			var alt := _throw_target(b)
			if alt:
				t = alt
				throw_at = alt
	var hold := global_position + Vector3(0, 3.0, 0) - model.global_transform.basis.z * 0.3
	if b is Enemy:
		(b as Enemy).global_position = hold - Vector3(0, 0.45, 0)
		(b as Enemy).model.rotation.y = model.rotation.y + PI * 0.5
	else:
		(b as Ragdoll).hold_at(hold)
	aim_t += dt
	arm_l.rotation.x = 2.9
	arm_r.rotation.x = 2.9
	_face(target_pos(t) - global_position, dt)
	if aim_t > 0.9 and not _clear_throw(hold, target_pos(t)):
		# no clear line: hold on to it a little longer (until a new target comes)
		aim_t = 0.6
		if b is Enemy:
			(b as Enemy).hurl_t = minf((b as Enemy).hurl_t, 4.0)
		throw_at = null
	if aim_t > 0.9:
		var to := target_pos(t) - hold
		var flat := Vector2(to.x, to.z).length()
		var tt := clampf(flat / 20.0, 0.35, 1.0)
		# lead a moving target
		if t is CharacterBody3D:
			var tv: Vector3 = (t as CharacterBody3D).velocity
			to += Vector3(tv.x, 0.0, tv.z) * tt * 0.85
		var g := 15.0 if b is Enemy else 9.8
		var v := Vector3(to.x / tt, (to.y + 0.5 * g * tt * tt) / tt, to.z / tt)
		if b is Enemy:
			(b as Enemy).start_hurl(v, self)
		else:
			(b as Ragdoll).hurl(v, self, {})
		carry_body = null
		throw_at = null
		G.sfx.play("swipe", global_position + Vector3(0, 2.0, 0), 6.0, 0.1)
		aim_t = 0.0
		throw_t = randf_range(5.0, 8.0)
	return true


## Drop whatever a Brute is holding (it died, or lost its grip).
func _brute_release() -> void:
	if carried != null and is_instance_valid(carried):
		carried.held = false
		carried.gravity_scale = 1.0
		remove_collision_exception_with(carried)
	carried = null
	var b = carry_body
	carry_body = null
	if b == null or not is_instance_valid(b):
		return
	if b is Enemy and b.state == "carried":
		(b as Enemy).start_hurl(Vector3.ZERO, self)
	elif b is Ragdoll and (b as Ragdoll).lifted_by == self:
		(b as Ragdoll).lifted_by = null


## Downed soldier up in a Brute's hands: kicking and screaming.
func _carried_tick(dt: float) -> void:
	if carrier == null or not is_instance_valid(carrier) or not carrier.alive or carrier.carry_body != self:
		start_hurl(Vector3.ZERO, carrier)
		return
	hurl_t -= dt
	if hurl_t <= 0.0:
		# held too long without a target: dropped
		carrier.carry_body = null
		start_hurl(Vector3.ZERO, carrier)
		return
	global_position = carrier.global_position + Vector3(0, 2.55, 0) - carrier.model.global_transform.basis.z * 0.3
	model.rotation.y = carrier.model.rotation.y + PI * 0.5
	_writhe(dt)
	if randf() < dt * 1.2:
		say("grabbed")
		G.sfx.play("warden_pain", global_position + Vector3(0, 0.5, 0), -2.0, 0.2)
	bleedout_t -= dt


func start_hurl(v: Vector3, by: Enemy) -> void:
	if not alive:
		return
	state = "thrown"
	velocity = v
	hurl_t = 3.0
	hurl_hits = {}
	if by:
		hurl_hits[by] = true
	carrier = by
	collision_mask = G.L_WORLD | G.L_PROP
	conscious = true


## Flying through the air: whoever it hits goes down with it.
func _thrown_tick(dt: float) -> void:
	_writhe(dt)
	hurl_t -= dt
	velocity.y = maxf(velocity.y - 15.0 * dt, -25.0)
	var sp := velocity.length()
	if Enemy.body_strike(global_position + Vector3(0, 0.45, 0), velocity, hurl_hits):
		velocity *= 0.55
		take_damage(clampf(sp * 1.2, 6.0, 25.0), global_position + Vector3(0, 0.5, 0), -velocity.normalized())
		if not alive:
			return
	var col := move_and_collide(velocity * dt)
	if col == null and hurl_t > 0.0:
		return
	var n := col.get_normal() if col else Vector3.UP
	var impact := absf(velocity.dot(n))
	if impact > 7.0:
		G.sfx.play("thud_flesh", global_position, clampf(-14.0 + impact, -10.0, 4.0), 0.1)
		take_damage(clampf((impact - 6.0) * 3.0, 4.0, 45.0), global_position + Vector3(0, 0.4, 0), -n)
		if not alive:
			return
	if n.y > 0.55 or hurl_t <= 0.0:
		# landed: back on the floor, worse off than before
		state = "downed"
		velocity = Vector3.ZERO
		collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY
		if carrier and is_instance_valid(carrier):
			carrier.remove_collision_exception_with(self)
		carrier = null
		_unstick()
	else:
		velocity = velocity.bounce(n) * 0.3


## A flying body (thrown soldier or corpse) at p, moving at v, bowls over
## whoever it reaches. hits: who has already been hit. True if it hit anyone.
static func body_strike(p: Vector3, v: Vector3, hits: Dictionary) -> bool:
	var sp := v.length()
	if sp < 5.0:
		return false
	var dir := v / sp
	var hit := false
	for o in G.enemies:
		if not is_instance_valid(o) or not o.alive or hits.has(o) or o.state == "carried" or o.state == "thrown":
			continue
		if (o.global_position + Vector3(0, 0.9 * o.bs, 0)).distance_to(p) > 1.0 + 0.4 * o.bs:
			continue
		hits[o] = true
		hit = true
		o.knock(dir, sp)
	if G.alive_player() and not G.ghost and not hits.has(G.player) \
			and (G.player.global_position + Vector3(0, 0.9, 0)).distance_to(p) < 1.2:
		hits[G.player] = true
		hit = true
		G.player.take_damage(clampf(sp * 1.6, 10.0, 35.0), p)
		G.player.velocity += Vector3(dir.x, 0.3, dir.z) * sp * 0.45
	return hit


## Hit by a flying body: hurts, staggers, may knock a soldier off his feet.
func knock(dir: Vector3, sp: float) -> void:
	G.sfx.play("thud_flesh", global_position + Vector3(0, 1.0, 0), 2.0, 0.1)
	take_damage(clampf(sp * 2.0, 10.0, 40.0) / bs, global_position + Vector3(0, 1.0, 0), dir)
	if not alive or state != "normal":
		return
	flinch = 0.6
	velocity += Vector3(dir.x, 0.0, dir.z) * sp * 0.45 / bs + Vector3(0, 3.0, 0)
	if kind == "warden" and variant != "shield" and randf() < 0.5 - 0.35 * float(trt("toughness")):
		go_down()


## Shoved by the player (a kick, a slide): a little damage and a long stumble.
## Brutes, the Hunter and Oozes don't budge.
func shove(dir: Vector3, sp: float, dmg: float) -> void:
	if not alive:
		return
	var d := Vector3(dir.x, 0, dir.z).normalized()
	take_damage(dmg, global_position + Vector3(0, 1.0 * bs, 0), d)
	if not alive or state != "normal" or variant in ["brute", "hunter"] or self is Ooze:
		return
	stagger_t = 0.6
	stagger_dir = d
	stagger_sp = sp
	shoved_t = 3.0
	fall_vy = 0.0
	burst = 0
	wind = -1.0


## Stumbling hard into something: a wall hurts, another body goes too.
func _shove_hits(k: float) -> void:
	var sp := stagger_sp * k
	if sp < 3.0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if stagger_dir.dot(-c.get_normal()) < 0.6:
			continue
		var o := c.get_collider()
		if o is Enemy:
			var other: Enemy = o
			stagger_sp = STAGGER_SP
			if other.shoved_t <= 0.0:
				other.shove(stagger_dir, sp * 0.75, 10.0)
			G.sfx.play("thud_flesh", c.get_position(), 0.0, 0.1)
		elif o is RigidBody3D:
			(o as RigidBody3D).apply_central_impulse(stagger_dir * minf((o as RigidBody3D).mass, 40.0) * 2.0)
			continue
		else:
			stagger_sp = STAGGER_SP
			G.sfx.play("thud_concrete", c.get_position(), 0.0, 0.1)
			take_damage(6.0 + sp * 2.0, global_position + Vector3(0, 1.0, 0), stagger_dir)
		return


## After a shove, a long drop does what a long drop does.
func _fall_tick(dt: float) -> void:
	if shoved_t <= 0.0:
		return
	if not is_on_floor():
		fall_vy = minf(fall_vy, velocity.y)
		return
	shoved_t -= dt
	if fall_vy < -9.0:
		var hurt := (-fall_vy - 7.0) * 16.0
		fall_vy = 0.0
		shoved_t = 0.0
		G.sfx.play("thud_concrete", global_position, 2.0, 0.1)
		G.fx.debris(global_position, 4)
		take_damage(hurt, global_position + Vector3(0, 0.5, 0), Vector3.DOWN)
	else:
		fall_vy = 0.0


## Marksman: aim with the laser, then one heavy shot.
func snipe_tick(t: Node3D, dt: float) -> int:
	face_point(target_pos(t))
	aim_t += dt
	if aim_t < 1.3:
		return 0
	aim_t = -1.0
	shots_here += 1
	mag -= 1
	_shoot_at(t, 3.2)
	recoil = 2.0
	return 1


func _update_laser() -> void:
	if laser == null:
		return
	var on := alive and state == "normal" and aim_t > 0.0 and threat != null and is_instance_valid(threat)
	laser.visible = on
	if not on:
		return
	var a := muzzle.global_position
	var b := target_pos(threat)
	var q := PhysicsRayQueryParameters3D.create(a, a + (b - a).normalized() * 80.0, G.L_WORLD | G.L_PROP)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = r.position if not r.is_empty() and a.distance_to(r.position) < a.distance_to(b) else b
	var dist := a.distance_to(end)
	if dist < 0.1:
		laser.visible = false
		return
	laser.global_transform = Transform3D(Basis.looking_at((end - a) / dist, Vector3.UP), (a + end) * 0.5)
	laser.scale = Vector3(1, 1, dist)


## Slower through water (hip-deep halves it).
func _wade_mul() -> float:
	var gel := 1.0 if self is Ooze else Ooze.slow_at(global_position)
	if gel < 1.0:
		return gel
	var wt: Water = G.level.water_at(global_position) if G.level else null
	if wt == null:
		return 1.0
	return lerpf(1.0, 0.5, clampf((wt.y - global_position.y - 0.2) / 0.8, 0.0, 1.0))


## Hit: the body flashes bright for a moment (you see every bullet land).
var flash_t := 0.0


func _hit_flash() -> void:
	flash_t = 0.07
	for m in mats:
		TexGen.set_amb(m[0], Color(2.4, 2.1, 2.0))
	if skin and skin.mat:
		skin.mat.set_shader_parameter("amb", Color(2.4, 2.1, 2.0))


func _flash_tick(dt: float) -> void:
	if flash_t > 0.0:
		flash_t -= dt
		if flash_t <= 0.0:
			_relight()
			if skin and skin.mat and G.level:
				skin.mat.set_shader_parameter("amb", G.level.ambient_at(global_position))


## Eyes, goggle lenses, teeth, pustules, spurs were placed for the old
## part-built bodies; the skinned body's surface is a little elsewhere, so
## small ones floating just off it are pressed onto it (along its normal),
## half sunk in, before the parts are merged.
func _snap_accessories() -> void:
	if skin == null or skin.mi == null or skin.mi.mesh == null:
		return
	var arr := skin.mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var sk := skin.skel.global_transform
	var inv := sk.affine_inverse()
	for p in parts:
		var mi: MeshInstance3D = p[0]
		if mi == null or mi.mesh == null or str(p[1]) in ["gun", "shield"]:
			continue
		var ext := mi.mesh.get_aabb().size * mi.scale
		if maxf(ext.x, maxf(ext.y, ext.z)) > 0.14 * bs:
			continue
		var lp := inv * mi.global_position
		var best := INF
		var bi := -1
		for i in verts.size():
			var dd := lp.distance_squared_to(verts[i])
			if dd < best:
				best = dd
				bi = i
		if bi < 0:
			continue
		var v := verts[bi]
		var n := norms[bi].normalized()
		var h := (lp - v).dot(n)
		# inside the body already, or part of gear that stands off it
		if h <= 0.004 * bs or sqrt(best) > 0.12 * bs:
			continue
		mi.global_position = sk * (lp - n * (h - 0.004 * bs))
