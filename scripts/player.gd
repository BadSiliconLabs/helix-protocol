class_name Player
extends CharacterBody3D
## First-person player with Source-style ground/air acceleration,
## hitscan weapons and a boxy viewmodel.

const WDEF := {
	"pistol": {"name": "P-9 SIDEARM", "dmg": 14.0, "rate": 0.24, "mag": 15, "max": 150,
		"spread": 0.012, "pellets": 1, "reload": 1.3, "kick": 0.025, "snd": "pistol"},
	"smg": {"name": "KESTREL SMG", "dmg": 9.0, "rate": 0.08, "mag": 36, "max": 216,
		"spread": 0.035, "pellets": 1, "reload": 1.6, "kick": 0.014, "snd": "smg"},
	"shotgun": {"name": "BREACHER", "dmg": 8.0, "rate": 0.9, "mag": 6, "max": 36,
		"spread": 0.085, "pellets": 9, "reload": 2.1, "kick": 0.08, "snd": "shotgun"},
	# bolt-action, scoped (right mouse / SCOPE): one shot, one body
	"rifle": {"name": "LONGBOW RIFLE", "dmg": 110.0, "rate": 1.2, "mag": 5, "max": 35,
		"spread": 0.04, "pellets": 1, "reload": 2.6, "kick": 0.14, "snd": "shotgun"},
	"tether": {"name": "KINETIC TETHER", "dmg": 0.0, "rate": 0.55, "mag": -1, "max": 0,
		"spread": 0.0, "pellets": 0, "reload": 0.0, "kick": 0.05, "snd": "tether_punt"},
	# special tools for special jobs (story levels): they take the secondary slot
	"cutter": {"name": "ARC CUTTER", "dmg": 0.0, "rate": 0.1, "mag": -1, "max": 0,
		"spread": 0.0, "pellets": 0, "reload": 0.0, "kick": 0.0, "snd": "saw_cut"},
	"detonator": {"name": "REMOTE DETONATOR", "dmg": 0.0, "rate": 0.4, "mag": -1, "max": 0,
		"spread": 0.0, "pellets": 0, "reload": 0.0, "kick": 0.0, "snd": "click"},
}
const ORDER := ["pistol", "smg", "shotgun", "rifle", "tether", "cutter", "detonator"]
const TOOLS := ["cutter", "detonator"]
const CUTTER_RANGE := 2.8
## the detonator marks the charge closest to where you point, within this cone
const MARK_RANGE := 40.0
const MARK_DOT := 0.93
const TETHER_GRAB_RANGE := 12.0
const TETHER_PUNT_RANGE := 7.0
const TETHER_MAX_MASS := 90.0
const AMMO_GIVE := {"pistol": 15, "smg": 36, "shotgun": 6, "rifle": 5}
const VM_BASE := Vector3(0.1, -0.112, -0.29)

var head: Node3D
var cam: Camera3D
var vm: Node3D
var vm_guns := {}
var vm_mats: Array = []
var muzzles := {}
## animated sub-parts of the viewmodels (pistol slide, shotgun pump)
var vm_parts := {}
var slide_k := 0.0
var saw_spin := 0.0
## fastest a dropped (not launched) object keeps moving
const DROP_MAX_SPEED := 9.0
var pump_t := 0.0
## how far the camera is into its slide lean
var slid_k := 0.0
var flash: MeshInstance3D
var flashlight: SpotLight3D
var muzzle_light: OmniLight3D
var cur_layer := 0
var yaw := 0.0
var pitch := 0.0
var health := 100.0
var armor := 0.0
var alive := true
var frozen := false
var weapons := {}
var cur := "pistol"
## the one gun you carry besides the tether ("" = none)
var secondary := "pistol"
var cut_fx_t := 0.0
var cut_snd_t := 0.0
var cut_dmg_t := 0.0
const GUNS := ["pistol", "smg", "shotgun", "rifle"]
## what can go in the one secondary slot: a gun, or a special tool
const SECONDARIES := ["pistol", "smg", "shotgun", "rifle", "cutter", "detonator"]
var fire_cd := 0.0
var reloading := 0.0
var switch_t := 0.0
var punch := 0.0
var kick := 0.0
var shake := 0.0
# juice: landing dip, sprint carry pose, strafe lean, shake roll
var land_k := 0.0
var air_vy := 0.0
var sprint_k := 0.0
var lean := 0.0
var bob_t := 0.0
var step_acc := 0.0
var flash_t := 0.0
var light_t := 0.0
var sway := Vector2.ZERO
var was_air := false
var exit_done := false
# touch input (written by TouchControls)
var touch_move := Vector2.ZERO
var touch_fire := false
var want_jump := false
var want_reload := false
var want_switch := false
# crouching (hold Ctrl): shorter capsule, lower eyes, slower
const STAND_H := 1.8
const CROUCH_H := 1.1
# water: wading slows you, deep water means swimming; air runs out under it
var swimming := false
var in_gel := false
var wade_d := 0.0
var under := false
var air := 15.0
const AIR_MAX := 15.0
var drown_t := 0.0
var in_water := false
# sliding (crouch while sprinting) and kicking
const SLIDE_SPEED := 10.5
const SLIDE_T := 0.85
const SLIDE_CD := 0.45
const KICK_CD := 0.7
const KICK_REACH := 2.3
var slide_t := 0.0
var slide_cd := 0.0
var slide_dir := Vector3.ZERO
var slide_hits: Array = []
var crouch_was := false
var want_kick := false
var kick_cd := 0.0
var kick_t := 0.0
var boot: Node3D
# jump forgiveness: a press just before landing, or just after a ledge, counts
const JUMP_BUFFER := 0.12
const COYOTE := 0.1
var jump_buf := 0.0
var coyote_t := 0.0
var climb_t := 0.0
const EYE_STAND := 1.62
const EYE_CROUCH := 0.95
var body_shape: CollisionShape3D
var crouching := false
var touch_crouch := false
var wheel_dir := 0
var want_throw := false
# grenades / aim assist / misc
var grenades := 1
var throw_cd := 0.0
var assist_target = null
var sprinting := false
const MAX_GRENADES := 5
# kinetic tether
var held_body: RigidBody3D = null
var held_r := 0.5
var held_t := 0.0
var tether_hint := false
var hint_t := 0.0
var beam: MeshInstance3D
var hum: AudioStreamPlayer
var glow_mats: Array = []
# --- inventory + the Helix
# the Kinetic Tether's orbit: objects held in front + suspended around you
const BASE_ORBIT := 3
const ORBIT_MAX_MASS := 16.0
const LAUNCH_SPEED := 32.0
const SAW_SPEED := 34.0
const SPEAR_SPEED := 55.0
const CHARGE_TIME := 0.7
const BARRAGE_CD := 6.0
const REPULSE_CD := 8.0
## small physics objects that fit in the inventory
const STORABLE := {"can": "PAINT CAN", "block": "CINDER BLOCK", "pipe": "PIPE", "cardboard": "BOX", "saw": "SAWBLADE", "cell": "POWER CELL", "charge": "BREACH CHARGE", "brain": "OOZE BRAIN", "plate": "ARMOUR PLATE"}
const WEAPON_KINDS := ["pistol", "smg", "shotgun", "rifle", "tether"]
const SHORT := {"pistol": "P-9", "smg": "SMG", "shotgun": "BREACHER", "rifle": "LONGBOW", "tether": "TETHER", "cutter": "CUTTER", "detonator": "REMOTE"}
const LANCE_CD := 8.0
const SLOW_CD := 25.0
const SLOW_SECS := 7.0
var orbit_cap := BASE_ORBIT
## suspended objects (RigidBody3D) besides the one in front (held_body)
var orbit: Array = []
var orbit_t := 0.0
var promote_t := 0.0
## Overcharge: 0..1 while FIRE is held on a held object
var charge := 0.0
## Recall: [body, seconds since launch]
var recalls: Array = []
var barrage_q: Array = []
var barrage_t := 0.0
var fov_kick := 0.0
## the rifle's scope: held (right mouse) or toggled (touch), and how far in
const SCOPE_FOV := 14.0
var scoped := false
var scope_k := 0.0
var touch_scope := false
var want_cycle := false
var genes := 0
var mutations := {}
var ability_cd := {"graft": 0.0, "lance": 0.0, "slow": 0.0, "barrage": 0.0, "repulse": 0.0}
var want_ability := ""
var want_use := false
var context := ""
var context_target = null
var air_jumps := 0
var second_heart_used := false
var calm_t := 0.0
var max_armor := 100.0
var graft_hold := false
var reload_total := 1.0
var lance_armed := false
## fire must be released before it fires again (after a lance shot / a throw)
var fire_latch := false
## inventory slot of the object currently held in your hands (-1 = a weapon)
var item_prop: RigidBody3D = null
## carrying a small object by hand (from the world or out of the inventory).
## By hand you can only move/place it; launching needs the Kinetic Graft.
var hand_carry := false
var launch_hint_shown := false


func setup(pos: Vector3, facing: float) -> void:
	position = pos + Vector3(0, 0.05, 0)
	yaw = facing
	rotation.y = yaw
	collision_layer = G.L_PLAYER
	collision_mask = G.L_WORLD | G.L_PROP | G.L_ENEMY
	floor_snap_length = 0.3
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = STAND_H
	cs.shape = cap
	cs.position.y = STAND_H * 0.5
	add_child(cs)
	body_shape = cs
	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	cam = Camera3D.new()
	cam.fov = float(G.settings.fov)
	cam.near = 0.03
	cam.far = 150.0
	head.add_child(cam)
	cam.current = true
	vm = Node3D.new()
	vm.position = VM_BASE
	vm.scale = Vector3.ONE * 0.58
	cam.add_child(vm)
	# flashlight: offset to the right like a shoulder lamp so its shadows show
	flashlight = SpotLight3D.new()
	flashlight.position = Vector3(0.28, -0.12, 0.05)
	flashlight.light_color = Color(1.0, 0.95, 0.85)
	flashlight.spot_range = 24.0
	flashlight.spot_angle = 26.0
	flashlight.spot_angle_attenuation = 0.55
	flashlight.spot_attenuation = 0.7
	flashlight.light_energy = 2.4
	flashlight.light_specular = 0.4
	flashlight.shadow_enabled = Lighting.shadows()
	flashlight.shadow_bias = 0.1
	flashlight.shadow_normal_bias = 2.0
	flashlight.visible = false
	cam.add_child(flashlight)
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.78, 0.45)
	muzzle_light.omni_range = 7.0
	muzzle_light.omni_attenuation = 1.3
	muzzle_light.light_energy = 2.6
	muzzle_light.position = Vector3(0.12, -0.05, -0.7)
	muzzle_light.visible = false
	cam.add_child(muzzle_light)
	for k in ORDER:
		weapons[k] = {"owned": k == "pistol" or k == "tether", "mag": 15 if k == "pistol" else 0, "reserve": 45 if k == "pistol" else 0}
	# the Kinetic Tether is your main weapon: you start with it in hand
	cur = "tether"
	_build_vm()
	_show_weapon()


# ----------------------------------------------------------- viewmodel ----

func _vp(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, glow := false, texn := "gunmetal") -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, minf(0.008, minf(size.x, minf(size.y, size.z)) * 0.3), 16.0)
	var m := TexGen.vm_mat(col, texn)
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	vm_mats.append([m, col, glow])
	if glow:
		m.set_shader_parameter("amb", Color(1.25, 1.25, 1.25))
		glow_mats.append([m, col])


## Rounded viewmodel part ("cap" / "cyl" / "sph", see TexGen.prim).
func _vr(parent: Node3D, kind: String, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, glow := false, texn := "gunmetal", taper := 1.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.prim(kind, size, taper)
	var m := TexGen.vm_mat(col, texn)
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	vm_mats.append([m, col, glow])
	if glow:
		m.set_shader_parameter("amb", Color(1.25, 1.25, 1.25))
		glow_mats.append([m, col])


## The Helix Armlet: a wrist computer on the left forearm. Raised into view
## for the inventory (semi-diegetic: the inventory shows on its screen).
var wrist: Node3D
var wrist_k := 0.0
var wrist_up := false
const WRIST_POSE := Vector3(-0.172, 0.15, -0.09)
const WRIST_SCREEN := Vector2(0.2, 0.14)


func _build_wrist() -> void:
	wrist = Node3D.new()
	vm.add_child(wrist)
	var dark := Color(0.16, 0.17, 0.18)
	var body := Color(0.34, 0.36, 0.38)
	# forearm coming up from the bottom left, glove beyond the device
	var arm := Node3D.new()
	arm.position = Vector3(0.0, 0.0, 0.0)
	arm.rotation = Vector3(0.0, 0.0, 0.0)
	wrist.add_child(arm)
	_vr(arm, "cap", Vector3(0.14, 0.62, 0.14), Vector3(-0.2, -0.17, -0.06), SLEEVE, Vector3(0.0, 0.0, -0.95), false, "fabric")
	_vp(arm, Vector3(0.11, 0.1, 0.1), Vector3(0.18, 0.1, -0.05), GLOVE, Vector3(0, 0, -0.95), false, "fabric")
	# the device: a chunky housing, a recessed screen, knobs, a strap, a lamp
	_vp(wrist, Vector3(0.25, 0.185, 0.055), Vector3(0, 0, 0.0), body, Vector3.ZERO, false, "gunmetal")
	_vp(wrist, Vector3(0.235, 0.17, 0.01), Vector3(0, 0, 0.03), dark, Vector3.ZERO, false, "gunmetal")
	_vp(wrist, WRIST_SCREEN.x * Vector3(1, 0, 0) + WRIST_SCREEN.y * Vector3(0, 1, 0) + Vector3(0, 0, 0.004), Vector3(0, 0, 0.036), Color(0.05, 0.09, 0.06), Vector3.ZERO, true)
	for k in 3:
		_vr(wrist, "cyl", Vector3(0.026, 0.02, 0.026), Vector3(0.137, 0.05 - k * 0.045, 0.01), dark, Vector3(0, 0, PI * 0.5))
	_vp(wrist, Vector3(0.27, 0.05, 0.07), Vector3(0, -0.11, 0.01), Color(0.24, 0.22, 0.19), Vector3.ZERO, false, "fabric")
	_vp(wrist, Vector3(0.27, 0.05, 0.07), Vector3(0, 0.11, 0.01), Color(0.24, 0.22, 0.19), Vector3.ZERO, false, "fabric")
	_vp(wrist, Vector3(0.016, 0.016, 0.01), Vector3(-0.11, 0.08, 0.033), Color(1.2, 0.7, 0.2), Vector3.ZERO, true)
	wrist.scale = Vector3.ONE * 1.45
	wrist.visible = false


## Pose of the armlet: k = 0 lowered out of view, 1 raised.
func wrist_pose(k: float) -> void:
	var e := k * k * (3.0 - 2.0 * k)
	wrist.position = WRIST_POSE + Vector3(-0.08, -0.22, 0.06) * (1.0 - e)
	wrist.rotation = Vector3(0.5 * (1.0 - e), 0.0, 0.35 * (1.0 - e))
	wrist.visible = k > 0.01
	(vm_guns[cur] as Node3D).visible = k < 0.3 and not hand_carry


## The armlet's screen on the real screen (for laying the inventory on it).
func wrist_screen_rect(k := 1.0) -> Rect2:
	var save_p := wrist.position
	var save_r := wrist.rotation
	wrist_pose(k)
	var pts := []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var local := Vector3(c.x * WRIST_SCREEN.x * 0.5, c.y * WRIST_SCREEN.y * 0.5, 0.04)
		var vmp: Vector3 = vm.transform * (wrist.transform * local)
		pts.append(cam.unproject_position(cam.global_transform * _vm_view(vmp)))
	wrist.position = save_p
	wrist.rotation = save_r
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	return r


const GLOVE := Color(0.3, 0.31, 0.29)
const SLEEVE := Color(0.32, 0.46, 0.48)
const CUFF := Color(0.6, 0.66, 0.72)


## Gloved hand wrapped around a (roughly vertical) grip at the node origin,
## wrist cuff and forearm sleeve running back and down out of view.
## side 1 = right hand, -1 = left hand (mirrored, forearm goes left).
func _vm_grip_hand(parent: Node3D, pos: Vector3, side: float, tilt := 0.25) -> Node3D:
	var h := Node3D.new()
	h.position = pos
	h.rotation.x = tilt
	parent.add_child(h)
	_vmesh(h, GunModels.glove("grip", side))
	var arm := Node3D.new()
	arm.position = Vector3(0.025 * side, -0.05, 0.085)
	# right forearm runs back-right; the left one swings out to the left so
	# the two arms never cross
	arm.rotation = Vector3(0.5 - tilt, 0.3 if side > 0.0 else -0.95, 0)
	h.add_child(arm)
	_vmesh(arm, GunModels.sleeve(0.55))
	return h


## Support hand cupping a horizontal handguard/pump from below.
func _vm_under_hand(parent: Node3D, pos: Vector3) -> Node3D:
	var h := Node3D.new()
	h.position = pos
	parent.add_child(h)
	_vmesh(h, GunModels.glove("under", -1.0))
	var arm := Node3D.new()
	arm.position = Vector3(-0.025, -0.07, 0.08)
	arm.rotation = Vector3(0.3, -1.0, 0)
	h.add_child(arm)
	_vmesh(arm, GunModels.sleeve(0.58))
	return h


## A modelled gun in the first-person view: its body, plus its moving parts
## (slide, pump) as child nodes in vm_parts.
func _vmodel(kind: String) -> Node3D:
	var g := Node3D.new()
	vm.add_child(g)
	vm_guns[kind] = g
	var d: Dictionary = GunModels.build(kind)
	_vmesh(g, d.body)
	for part in d.get("parts", {}):
		var n := Node3D.new()
		n.position = d.parts[part]
		g.add_child(n)
		vm_parts[part] = n
		_vmesh(n, d[part])
	return g


func _vmesh(parent: Node3D, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var mats := Mk.apply(mi, true)
	for i in mats.size():
		var glow: bool = mesh.surface_get_name(i) == "glow"
		vm_mats.append([mats[i], Color.WHITE, glow])
		if glow:
			glow_mats.append([mats[i], Color.WHITE])


## The kicking leg, sole first.
func _build_boot() -> void:
	boot = Node3D.new()
	vm.add_child(boot)
	var leather := Color(0.3, 0.24, 0.18)
	# shin and knee running back towards you, the boot's upper, sole and toe
	_vr(boot, "cap", Vector3(0.12, 0.46, 0.12), Vector3(0, -0.12, 0.2), SLEEVE, Vector3(1.05, 0, 0), false, "fabric")
	_vr(boot, "cyl", Vector3(0.118, 0.15, 0.118), Vector3(0, -0.03, 0.05), leather, Vector3(1.05, 0, 0), false, "fabric")
	_vr(boot, "cap", Vector3(0.112, 0.27, 0.1), Vector3(0, 0.05, -0.015), leather, Vector3(-0.3, 0, 0), false, "fabric")
	_vr(boot, "cap", Vector3(0.122, 0.285, 0.05), Vector3(0, 0.05, -0.06), Color(0.16, 0.15, 0.14), Vector3(-0.3, 0, 0), false, "fabric")
	for k in 3:
		_vp(boot, Vector3(0.07, 0.012, 0.012), Vector3(0, 0.03 + k * 0.035, 0.035 - k * 0.011), Color(0.55, 0.5, 0.42), Vector3(-0.3, 0, 0), false, "fabric")
	boot.visible = false


func _build_vm() -> void:
	_build_boot()
	# Guns are modelled meshes (GunModels); hands are still built here.
	var g: Node3D
	if PolyModels.has("pistol"):
		# the Poly Haven service pistol: frame, and the slide on its own node
		# (it runs back on each shot); its muzzle points down -Z
		g = Node3D.new()
		vm.add_child(g)
		vm_guns["pistol"] = g
		var pxf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.005, -0.02))
		var fr := PolyModels.make_vm("pistol_frame", pxf)
		g.add_child(fr)
		var sl := Node3D.new()
		sl.position = Vector3(0, 0.078, -0.05)
		g.add_child(sl)
		vm_parts["slide"] = sl
		sl.add_child(PolyModels.make_vm("pistol_slide", Transform3D(pxf.basis, pxf.origin - sl.position)))
		for mi in [fr, sl.get_child(0)]:
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				vm_mats.append([(mi as MeshInstance3D).get_surface_override_material(si), Color.WHITE, false])
		muzzles["pistol"] = Vector3(0, 0.069, -0.19)
	else:
		g = _vmodel("pistol")
		muzzles["pistol"] = Vector3(0, 0.074, -0.155)
	g.position = Vector3(-0.025, 0.0, 0.0)
	g.rotation = Vector3(-0.02, 0.07, 0)
	_vm_grip_hand(g, Vector3.ZERO, 1.0)

	# the scoped rifle (Poly Haven bolt-action, muzzle down -Z)
	g = Node3D.new()
	vm.add_child(g)
	vm_guns["rifle"] = g
	var rmi := PolyModels.make_vm("rifle", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.04, -0.34)))
	g.add_child(rmi)
	for si in rmi.mesh.get_surface_count():
		vm_mats.append([rmi.get_surface_override_material(si), Color.WHITE, false])
	g.position = Vector3(0.01, -0.02, 0.06)
	g.rotation = Vector3(-0.02, 0.05, 0)
	_vm_grip_hand(g, Vector3.ZERO, 1.0, 0.3)
	_vm_under_hand(g, Vector3(0, -0.02, -0.36))
	muzzles["rifle"] = Vector3(0, 0.07, -0.93)

	g = _vmodel("smg")
	g.rotation = Vector3(-0.02, 0.06, 0)
	_vm_grip_hand(g, Vector3.ZERO, 1.0, 0.22)
	_vm_grip_hand(g, Vector3(0, 0.02, -0.28), -1.0, 0.1)
	muzzles["smg"] = Vector3(0, 0.096, -0.52)

	g = _vmodel("shotgun")
	g.position = Vector3(0.01, -0.01, 0.02)
	g.rotation = Vector3(-0.03, 0.05, 0)
	_vm_under_hand(vm_parts["pump"], Vector3(0, -0.012, 0.01))
	_vm_grip_hand(g, Vector3(0, -0.005, 0.07), 1.0, 0.35)
	muzzles["shotgun"] = Vector3(0, 0.094, -0.72)

	g = _vmodel("tether")
	g.rotation = Vector3(-0.02, 0.06, 0)
	_vm_grip_hand(g, Vector3.ZERO, 1.0)
	_vm_grip_hand(g, Vector3(-0.06, 0.02, -0.15), -1.0, 0.15)
	muzzles["tether"] = Vector3(0, 0.095, -0.35)

	g = _vmodel("cutter")
	g.rotation = Vector3(-0.03, 0.06, 0)
	_vm_grip_hand(g, Vector3.ZERO, 1.0)
	muzzles["cutter"] = Vector3(0, 0.085, -0.41)

	g = _vmodel("detonator")
	g.rotation = Vector3(0.25, 0.2, 0)
	_vm_grip_hand(g, Vector3(0, -0.04, 0.02), 1.0, 0.1)
	muzzles["detonator"] = Vector3(0, 0.128, -0.015)
	_build_wrist()
	# muzzle points were given in each gun's grip space
	for k in muzzles:
		muzzles[k] = (vm_guns[k] as Node3D).transform * (muzzles[k] as Vector3)

	flash = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.17)
	flash.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_texture = TexGen.tex("flash")
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.no_depth_test = true
	fm.render_priority = 20
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	flash.material_override = fm
	flash.visible = false
	vm.add_child(flash)

	beam = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, 1.0)
	beam.mesh = bm
	beam.material_override = TexGen.glow_mat(Color(0.45, 1.0, 0.9))
	beam.top_level = true
	beam.visible = false
	add_child(beam)
	hum = AudioStreamPlayer.new()
	hum.stream = G.sfx.streams["tether_hum"]
	hum.volume_db = -12.0
	add_child(hum)



## Where a camera-space point of the viewmodel appears, as a real camera-space
## point (the viewmodel is drawn with its own FOV, see TexGen.VM_SHADER).
func _vm_view(p: Vector3) -> Vector3:
	var k := tan(deg_to_rad(cam.fov) * 0.5) / TexGen.VM_TAN
	return Vector3(p.x * k, p.y * k, p.z)


func _show_weapon() -> void:
	for k in vm_guns:
		(vm_guns[k] as Node3D).visible = (k == cur)
	flash.position = muzzles[cur]


# --------------------------------------------------------------- input ----

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_look((e as InputEventMouseMotion).relative * 0.0022 * float(G.settings.sens))


func add_look(d: Vector2) -> void:
	if not alive or frozen:
		return
	# (through the scope, the same mouse moves the view as much on screen)
	d *= lerpf(1.0, SCOPE_FOV / maxf(float(G.settings.fov), 1.0), scope_k)
	if assist_target != null and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		d *= 1.0 - 0.45 * float(G.settings.get("aim_slow", 0.0))
	yaw -= d.x
	pitch = clampf(pitch - d.y, -1.5, 1.5)
	sway += d


# ------------------------------------------------------------ movement ----

func _accel(v: Vector3, dir: Vector3, wish_speed: float, a: float, dt: float) -> Vector3:
	var cur_speed := v.dot(dir)
	var add := wish_speed - cur_speed
	if add <= 0.0:
		return v
	return v + dir * minf(a * wish_speed * dt, add)


func _physics_process(dt: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	if not alive:
		head.position.y = lerpf(head.position.y, 0.3, dt * 3.0)
		head.rotation.z = lerpf(head.rotation.z, 0.6, dt * 3.0)
		velocity.x *= 0.9
		velocity.z *= 0.9
		velocity.y -= 15.0 * dt
		move_and_slide()
		return

	if G.ghost:
		_ghost_fly(dt)
		_after_move(dt, false)
		return
	if not mantle.is_empty():
		_mantle_tick(dt)
		_after_move(dt, true)
		return
	var wt: Water = G.level.water_at(global_position) if G.level else null
	_water_tick(wt, dt)
	# (hysteresis: start swimming chest-deep, stop only once you can stand)
	if wt != null and wt.y - global_position.y > (1.05 if swimming else 1.3):
		_swim(wt, dt)
		_after_move(dt, true)
		return
	swimming = false
	var inp := (Input.get_vector("move_left", "move_right", "move_forward", "move_back") + touch_move).limit_length(1.0)
	_update_crouch(dt)
	var sprint := (Input.is_action_pressed("sprint") or touch_move.length() > 0.92) and not crouching and wade_d < 0.7
	sprinting = sprint
	rotation.y = yaw
	var wish := global_transform.basis * Vector3(inp.x, 0, inp.y)
	wish.y = 0.0
	# (Reflex Overclock slows the world, not you)
	var tc := 1.0 / Engine.time_scale
	var sprint_speed := 9.5 if has_mut("adrenal") else 7.0
	var wish_speed := wish.length() * (sprint_speed if sprint else (2.3 if crouching else 4.6)) * tc
	if wade_d > 0.3:
		wish_speed *= lerpf(1.0, 0.55, clampf((wade_d - 0.3) / 0.9, 0.0, 1.0))
	# wading through Ooze jelly
	in_gel = Ooze.slow_at(global_position) < 1.0
	if in_gel:
		wish_speed *= 0.5
	var jump_v := 7.6 if has_mut("high_jump") else 5.2
	var wish_dir := wish.normalized() if wish.length() > 0.01 else Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z)
	var pressed := want_jump or Input.is_action_just_pressed("jump")
	want_jump = false
	var rdt := dt * tc
	jump_buf = JUMP_BUFFER if pressed else maxf(0.0, jump_buf - rdt)
	# (a tap on the touch JUMP button still reaches for the ledge)
	climb_t = 0.7 if pressed else maxf(0.0, climb_t - rdt)
	coyote_t = COYOTE if is_on_floor() else maxf(0.0, coyote_t - rdt)
	var jump := jump_buf > 0.0 and coyote_t > 0.0
	if jump:
		jump_buf = 0.0
		coyote_t = 0.0
		pressed = false
	if is_on_floor():
		if was_air:
			was_air = false
			_land(-air_vy)
			air_vy = 0.0
		if slide_t > 0.0:
			hv = _slide_tick(wish_dir, tc, rdt)
		else:
			var sp := hv.length()
			if sp > 0.0:
				var drop := maxf(sp, 2.0) * 7.0 * dt
				hv *= maxf(sp - drop, 0.0) / sp
			hv = _accel(hv, wish_dir, wish_speed, 11.0, dt)
		air_jumps = 1 if has_mut("double_jump") else 0
		if jump:
			velocity.y = jump_v
			slide_t = 0.0   # (a jump out of a slide keeps its speed)
			G.sfx.play("step", null, -4.0, 0.2)
		var spd := hv.length()
		if spd > 1.0 and not crouching:
			step_acc += spd * dt
			if step_acc > (2.6 if sprint else 2.2):
				step_acc = 0.0
				if wade_d > 0.12:
					G.sfx.play("wade", null, -8.0, 0.2)
					G.fx.splash(Vector3(global_position.x, global_position.y + wade_d, global_position.z) + velocity.normalized() * 0.3, 0.25)
				else:
					G.sfx.play("step", null, -9.0, 0.15)
	else:
		was_air = true
		slide_t = 0.0
		air_vy = minf(air_vy, velocity.y)
		hv = _accel(hv, wish_dir, minf(wish_speed, 1.4 * tc), 30.0, dt)
		if jump:
			# just walked off the edge: the jump still counts
			velocity.y = jump_v
			air_vy = 0.0
			G.sfx.play("step", null, -4.0, 0.2)
		elif pressed and air_jumps > 0:
			jump_buf = 0.0
			air_jumps -= 1
			velocity.y = jump_v * 0.9
			G.sfx.play("tether_grab", null, -10.0, 0.1)
			G.fx.sparks(global_position, Vector3.UP, 4)
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y -= 15.0 * dt
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o is RigidBody3D:
			(o as RigidBody3D).apply_central_impulse(-c.get_normal() * 1.6)
	# in the air, pushing at a ledge with JUMP: pull yourself up
	if not is_on_floor() and inp.y < -0.3 and velocity.y < 3.5 \
			and (climb_t > 0.0 or Input.is_action_pressed("jump")):
		_try_climb()
	_after_move(dt, true)


# --------------------------------------------------------- slide + kick ----

func _start_slide() -> void:
	var tc := 1.0 / Engine.time_scale
	var hv := Vector3(velocity.x, 0, velocity.z)
	slide_t = SLIDE_T
	slide_dir = hv.normalized()
	slide_hits = []
	hv = slide_dir * maxf(hv.length(), SLIDE_SPEED * tc)
	velocity.x = hv.x
	velocity.z = hv.z
	sprinting = false
	G.sfx.play("whoosh", null, -8.0, 0.1)
	G.vibrate(20)
	G.main.noise(global_position, 6.0 if has_mut("pheromone") else 10.0)


## One step of a slide: loses speed steadily, steers a little, and bowls over
## whoever is in the way. Returns the horizontal velocity.
func _slide_tick(wish_dir: Vector3, tc: float, rdt: float) -> Vector3:
	slide_t -= rdt
	var hv := Vector3(velocity.x, 0, velocity.z)
	var sp := hv.length() / tc
	if sp > 0.1:
		slide_dir = hv.normalized()
	if wish_dir != Vector3.ZERO and wish_dir.dot(slide_dir) > -0.2:
		slide_dir = slide_dir.lerp(wish_dir, minf(1.0, rdt * 1.6)).normalized()
	sp = maxf(0.0, sp - 5.0 * rdt)
	if randf() < 0.5:
		G.fx.spawn("dust", global_position + Vector3(randf_range(-0.2, 0.2), 0.06, randf_range(-0.2, 0.2)), -slide_dir * 0.6 + Vector3(0, 0.3, 0), 0.5, 0.16, 0.0, 1.6)
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive or slide_hits.has(e):
			continue
		var to: Vector3 = e.global_position - global_position
		if absf(to.y) > 1.2:
			continue
		to.y = 0.0
		if to.length() < 1.35 and to.normalized().dot(slide_dir) > 0.25:
			slide_hits.append(e)
			e.shove(slide_dir, 6.5, 14.0)
			shake = minf(1.0, shake + 0.2)
			G.sfx.play("thud_flesh", e.global_position + Vector3(0, 0.5, 0), 0.0, 0.1)
			if G.hud:
				G.hud.hitmarker(not e.alive, false)
	if sp < 3.5 or slide_t <= 0.0:
		slide_t = 0.0
	if slide_t <= 0.0:
		slide_cd = SLIDE_CD
	return slide_dir * sp * tc


func _kick_tick(dt: float) -> void:
	var rdt := dt / Engine.time_scale
	kick_cd = maxf(0.0, kick_cd - rdt)
	kick_t = maxf(0.0, kick_t - rdt)
	slide_cd = maxf(0.0, slide_cd - rdt)
	if Input.is_action_just_pressed("kick"):
		want_kick = true
	if not want_kick:
		return
	want_kick = false
	if kick_cd > 0.0 or swimming or G.ghost:
		return
	_kick()


## A boot: little damage, a lot of shove. Off ledges, into walls, into each
## other; it knocks a riot shield aside, and sends props flying.
func _kick() -> void:
	kick_cd = KICK_CD
	kick_t = 0.32
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	G.sfx.play("swipe", null, -3.0, 0.1)
	punch -= 0.02
	var space := get_world_3d().direct_space_state
	var best: Enemy = null
	var bd := KICK_REACH
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var to: Vector3 = e.global_position - global_position
		if absf(to.y) > 1.5:
			continue
		to.y = 0.0
		var d := to.length()
		if d > bd or (d > 0.6 and to.normalized().dot(flat) < 0.7):
			continue
		var q := PhysicsRayQueryParameters3D.create(o, e.global_position + Vector3(0, 1.0, 0), G.L_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue
		best = e
		bd = d
	if best:
		# running into it, or from the air, kicks harder
		var run := clampf(Vector2(velocity.x, velocity.z).length() / 7.0 * Engine.time_scale, 0.0, 1.0)
		best.shove(flat, 8.0 + 2.5 * run + (1.0 if not is_on_floor() else 0.0), 18.0)
		_kick_landed(best.global_position + Vector3(0, 1.0, 0), "thud_flesh")
		if G.hud:
			G.hud.hitmarker(not best.alive, false)
		return
	var bp: RigidBody3D = null
	bd = KICK_REACH
	for n in get_tree().get_nodes_in_group("physics"):
		var rb := n as RigidBody3D
		if rb == null or rb == held_body or orbit.has(rb) or rb.freeze:
			continue
		var to := rb.global_position - global_position
		if to.y < -0.6 or to.y > 1.8:
			continue
		to.y = 0.0
		if to.length() < bd and (to.length() < 0.5 or to.normalized().dot(flat) > 0.75):
			var q := PhysicsRayQueryParameters3D.create(o, rb.global_position, G.L_WORLD)
			if space.intersect_ray(q).is_empty():
				bp = rb
				bd = to.length()
	if bp:
		bp.sleeping = false
		bp.apply_central_impulse((flat + Vector3(0, 0.25, 0)).normalized() * minf(bp.mass, 60.0) * 11.0)
		if bp is Prop:
			(bp as Prop).trail_t = 0.5
		_kick_landed(bp.global_position, "thud_wood")
		return
	var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + fwd * 1.7, G.L_WORLD))
	if not r.is_empty():
		G.fx.impact(r.position, r.normal, G.level.surface_mat(r.position, r.normal))
		_kick_landed(r.position, "thud_concrete")


func _kick_landed(at: Vector3, snd: String) -> void:
	G.sfx.play(snd, at, 0.0, 0.1)
	shake = minf(1.0, shake + 0.25)
	G.vibrate(35)
	G.main.noise(global_position, 8.0)


# --------------------------------------------------------------- ledges ----

## How far above your feet a ledge can be and still be reached: with the jump
## that's about 2.3 m, so crates, rails and low walls, but not containers.
const CLIMB_REACH := 1.45

func _try_climb() -> void:
	var fwd := -global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var mask := G.L_WORLD | G.L_PROP
	var ex: Array[RID] = [get_rid()]
	if held_body and is_instance_valid(held_body):
		ex.append(held_body.get_rid())
	for b in orbit:
		if is_instance_valid(b):
			ex.append((b as RigidBody3D).get_rid())
	var ray := func(a: Vector3, b: Vector3) -> Dictionary:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, ex))
	# something to climb, right in front
	var face := {}
	for hh in [0.35, 0.8, 1.25]:
		face = ray.call(feet + Vector3(0, hh, 0), feet + Vector3(0, hh, 0) + fwd * 0.8)
		if not face.is_empty():
			break
	if face.is_empty() or absf((face.normal as Vector3).y) > 0.4:
		return
	var hit: Vector3 = face.position
	var over := Vector3(hit.x, feet.y + CLIMB_REACH + 0.25, hit.z) + fwd * 0.35
	# clear above you, and clear from there across the edge (else that's a
	# wall, and the "ledge" is a floor on its far side)
	var up := Vector3(feet.x, over.y, feet.z)
	if not (ray.call(feet + Vector3(0, 0.5, 0), up) as Dictionary).is_empty():
		return
	if not (ray.call(up, over) as Dictionary).is_empty():
		return
	var down: Dictionary = ray.call(over, over - Vector3(0, CLIMB_REACH, 0))
	if down.is_empty() or (down.normal as Vector3).y < 0.7:
		return
	var top: Vector3 = down.position
	if top.y - feet.y < 0.35:
		return
	# room to stand up there
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = STAND_H - 0.05
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.transform = Transform3D(Basis(), top + Vector3(0, STAND_H * 0.5 + 0.06, 0))
	sq.collision_mask = mask
	sq.exclude = ex
	if not space.intersect_shape(sq, 1).is_empty():
		return
	mantle_len = 0.3 + 0.12 * (top.y - feet.y)
	mantle = [feet, Vector3(feet.x, top.y + 0.1, feet.z), top + Vector3(0, 0.05, 0), mantle_len]
	mantle_exit = fwd * 3.0
	climb_t = 0.0
	was_air = false
	air_vy = 0.0
	G.sfx.play("step", null, -2.0, 0.1)
	G.sfx.play("swipe", null, -14.0, 0.1)


## Water bookkeeping: depth, splashes on the way in, air while under.
func _water_tick(wt: Water, dt: float) -> void:
	wade_d = (wt.y - global_position.y) if wt != null else 0.0
	var now_in := wt != null and wade_d > 0.05
	if now_in and not in_water and velocity.y < -3.0:
		wt.splash(global_position, clampf(-velocity.y / 7.0, 0.6, 2.0))
	in_water = now_in
	var was_under := under
	under = wt != null and cam.global_position.y < wt.y - 0.05
	if under != was_under and G.main:
		G.main.set_underwater(under)
	if under:
		air -= dt
		if air <= 0.0:
			drown_t -= dt
			if drown_t <= 0.0:
				drown_t = 1.0
				take_damage(10.0, global_position + Vector3(0, 3, 0))
	else:
		if was_under and air < AIR_MAX * 0.55:
			G.sfx.play("gasp", null, -4.0, 0.1)
		air = minf(AIR_MAX, air + dt * 4.0)
		drown_t = 0.0


## Deep water: swim where you look, jump rises, crouch dives; with nothing
## pressed you bob up to breathe. Jump against a bank to climb out.
func _swim(wt: Water, dt: float) -> void:
	swimming = true
	sprinting = false
	if crouching and _can_stand():
		crouching = false
		_set_height(STAND_H)
	rotation.y = yaw
	head.position.y = lerpf(head.position.y, EYE_STAND, minf(1.0, dt * 8.0))
	var inp := (Input.get_vector("move_left", "move_right", "move_forward", "move_back") + touch_move).limit_length(1.0)
	var wish := cam.global_transform.basis * Vector3(inp.x, 0, inp.y)
	var up := Input.is_action_pressed("jump") or want_jump
	var down := Input.is_action_pressed("crouch") or touch_crouch
	want_jump = false
	if up:
		wish.y += 1.0
	if down:
		wish.y -= 1.0
	var spd := 4.3 if Input.is_action_pressed("sprint") else 3.1
	var target := wish.limit_length(1.0) * spd
	# keep the head up unless diving on purpose
	var eye_d := wt.y - (global_position.y + 1.42)
	if not down and pitch > -0.35:
		target.y = maxf(target.y, clampf(eye_d * 2.5, -1.0, 1.6))
	if eye_d < -0.25 and not up:
		target.y = minf(target.y, -0.6)
	target += Vector3(wt.flow.x, 0, wt.flow.y) * 0.9
	velocity = velocity.lerp(target, minf(1.0, dt * 3.0))
	move_and_slide()
	# at the surface, swimming into a ledge: climb out onto it
	if eye_d < 0.7 and (up or inp.length() > 0.3):
		_try_mantle(wt)
	swim_snd -= dt * inp.length()
	if swim_snd <= 0.0:
		swim_snd = 0.9
		if not under:
			G.sfx.play("wade", null, -10.0, 0.25)


var swim_snd := 0.0
## climbing out of the water onto a ledge: [from, over-the-edge point, to, time left]
var mantle: Array = []
const MANTLE_T := 0.55
var mantle_len := MANTLE_T
var mantle_exit := Vector3.ZERO


## Is there a ledge in front, low enough above the water to pull up onto?
func _try_mantle(wt: Water) -> void:
	if not mantle.is_empty():
		return
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(chest, chest + fwd * 0.9, G.L_WORLD | G.L_PROP)
	q.exclude = [get_rid()]
	var r := space.intersect_ray(q)
	if r.is_empty():
		return
	# find the top of the ledge past the edge (a sloped lip: look further in)
	var top := Vector3.INF
	for dd in [0.4, 0.7, 1.0, 1.3]:
		var above: Vector3 = (r.position as Vector3) + fwd * dd
		above.y = wt.y + 2.2
		var q2 := PhysicsRayQueryParameters3D.create(above, above - Vector3(0, 3.0, 0), G.L_WORLD | G.L_PROP)
		q2.exclude = [get_rid()]
		var r2 := space.intersect_ray(q2)
		if not r2.is_empty() and (r2.normal as Vector3).y > 0.7:
			top = r2.position
			break
	if top == Vector3.INF or top.y < wt.y - 0.1 or top.y > wt.y + 1.45:
		return
	# room to stand there?
	var q3 := PhysicsRayQueryParameters3D.create(top + Vector3(0, 0.1, 0), top + Vector3(0, 1.8, 0), G.L_WORLD)
	if not space.intersect_ray(q3).is_empty():
		return
	var lift := Vector3(global_position.x, top.y + 0.15, global_position.z)
	mantle_len = MANTLE_T
	mantle_exit = Vector3.ZERO
	mantle = [global_position, lift, top + fwd * 0.25 + Vector3(0, 0.05, 0), MANTLE_T]
	G.sfx.play("splash", global_position + Vector3(0, 1.0, 0), -8.0, 0.1)
	G.fx.splash(Vector3(global_position.x, wt.y, global_position.z), 0.6)


## The climb itself: up the face, then over onto the top.
func _mantle_tick(dt: float) -> void:
	mantle[3] = float(mantle[3]) - dt
	var k := 1.0 - clampf(float(mantle[3]) / mantle_len, 0.0, 1.0)
	var a: Vector3 = mantle[0]
	var b: Vector3 = mantle[1]
	var c: Vector3 = mantle[2]
	var p := a.lerp(b, clampf(k / 0.6, 0.0, 1.0)) if k < 0.6 else b.lerp(c, (k - 0.6) / 0.4)
	global_position = p
	velocity = Vector3.ZERO
	land_k = maxf(land_k, 0.3 * sin(k * PI))
	if float(mantle[3]) <= 0.0:
		global_position = c
		velocity = mantle_exit
		mantle = []
		swimming = false


## Touching down: the harder the landing, the deeper the camera dips, the
## louder the thud, and big drops kick up dust.
func _land(impact: float) -> void:
	if impact < 2.5:
		G.sfx.play("step", null, -6.0, 0.1)
		return
	var k := clampf((impact - 2.5) / 9.0, 0.0, 1.0)
	land_k = maxf(land_k, 0.25 + k * 0.75)
	G.sfx.play("step", null, -2.0 + k * 6.0, 0.08)
	if k > 0.35:
		G.sfx.play("thud_concrete", null, -10.0 + k * 8.0, 0.1)
		shake = minf(1.0, shake + k * 0.3)
		for i in int(4 + k * 8):
			var a := randf() * TAU
			G.fx.spawn("dust", global_position + Vector3(cos(a), 0.05, sin(a)) * 0.3, Vector3(cos(a), 0.15, sin(a)) * randf_range(1.0, 2.2), randf_range(0.5, 0.9), randf_range(0.15, 0.3), 0.0, 1.6)
		G.vibrate(int(20 + k * 40))


func _after_move(dt: float, can_finish: bool) -> void:
	var cc: Vector2i = G.level.world_to_cell(global_position)
	if can_finish:
		if not exit_done and G.level.ch(cc.x, cc.y) == "X":
			exit_done = true
			G.main.level_complete()
			return
		G.main.check_checkpoint(cc)
	_update_assist(dt)
	_context()
	_abilities(dt)
	_kick_tick(dt)
	_weapons(dt)
	_update_held(dt)


## Ghost mode: free flight where you look, through anything.
func _ghost_fly(dt: float) -> void:
	rotation.y = yaw
	var inp := (Input.get_vector("move_left", "move_right", "move_forward", "move_back") + touch_move).limit_length(1.0)
	var wish := cam.global_transform.basis * Vector3(inp.x, 0, inp.y)
	if Input.is_action_pressed("jump") or want_jump:
		wish.y += 1.0
	if Input.is_action_pressed("crouch") or touch_crouch:
		wish.y -= 1.0
	want_jump = false
	var spd := 18.0 if Input.is_action_pressed("sprint") else 9.0
	velocity = velocity.lerp(wish.limit_length(1.0) * spd, minf(1.0, dt * 8.0))
	global_position += velocity * dt
	head.position.y = EYE_STAND


func apply_ghost() -> void:
	collision_layer = 0 if G.ghost else G.L_PLAYER
	collision_mask = 0 if G.ghost else (G.L_WORLD | G.L_PROP | G.L_ENEMY)
	velocity = Vector3.ZERO
	if G.hud:
		G.hud.message("GHOST MODE " + ("ON  -  FLY: MOVE + JUMP / CROUCH" if G.ghost else "OFF"))


## Touch aim assist: find an enemy near the crosshair. Look input is slowed
## over it (friction) and the view is nudged toward it while firing/moving.
func _update_assist(dt: float) -> void:
	assist_target = null
	var s: float = G.settings.get("aim_slow", 0.0)
	if not G.touch_mode or s <= 0.0:
		return
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best := -1.0
	var best_p := Vector3.ZERO
	var best_e = null
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var ep: Vector3 = e.global_position + Vector3(0, 1.25, 0)
		var to := ep - o
		var dist := to.length()
		if dist > 30.0 or dist < 0.5:
			continue
		var c := fwd.dot(to / dist)
		if c > cos(clampf(1.0 / dist, 0.06, 0.3)) and c > best:
			best = c
			best_p = ep
			best_e = e
	if best_e == null:
		return
	var q := PhysicsRayQueryParameters3D.create(o, best_p, G.L_WORLD | G.L_PROP)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	# no pulling: the view is never turned for you. Only your own look input
	# slows down a little while the crosshair is on someone (see add_look)
	assist_target = best_e


# ------------------------------------------------------------- weapons ----

func _weapons(dt: float) -> void:
	dt /= Engine.time_scale
	fire_cd -= dt
	var firing := touch_fire or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("fire"))
	if Input.is_action_just_pressed("flashlight"):
		toggle_flashlight()
	if Input.is_action_just_pressed("reload"):
		want_reload = true
	if Input.is_action_just_pressed("next_weapon"):
		want_switch = true
	if Input.is_action_just_pressed("wheel_up"):
		wheel_dir = 1
	if Input.is_action_just_pressed("wheel_down"):
		wheel_dir = -1
	throw_cd -= dt
	if Input.is_action_just_pressed("grenade"):
		want_throw = true
	if want_throw:
		want_throw = false
		if grenades <= 0:
			if G.hud:
				G.hud.message("NO GRENADES")
		elif throw_cd <= 0.0:
			_throw()
			return
	if Input.is_action_just_pressed("slot1"):
		_select("tether")
	if Input.is_action_just_pressed("slot2") and secondary != "":
		_select(secondary)

	if wheel_dir != 0:
		# the wheel cycles the orbit while the tether's power is in your hands
		# (and there's something to cycle); otherwise it switches weapons
		if powered() and held_count() >= 2:
			cycle_orbit(wheel_dir)
		else:
			_cycle_weapon(wheel_dir)
		wheel_dir = 0
	if want_cycle:
		want_cycle = false
		cycle_orbit(1)
	if want_switch:
		want_switch = false
		_cycle_weapon(1)
	# releasing FIRE always clears the latch, even mid weapon-switch
	if fire_latch and not firing:
		fire_latch = false
	if fire_latch:
		firing = false
	# the Lance fires from your eye: it doesn't wait for your hands
	if lance_armed and firing:
		lance_armed = false
		fire_latch = true
		_lance()
		return
	if switch_t > 0.0:
		switch_t -= dt
		return
	# holding something: GRAB takes another / sets it down, FIRE launches it
	# (with Overcharge: hold FIRE to charge, release to launch). Carried by
	# hand, FIRE just sets it down.
	if held_body:
		var grab_pressed := want_reload or Input.is_action_just_pressed("grab")
		want_reload = false
		if grab_pressed and powered():
			charge = 0.0
			_tether_grab()
		elif hand_carry:
			if firing:
				_release_held(false)
		elif powered():
			if has_mut("overcharge"):
				if firing and fire_cd <= 0.0:
					charge = minf(1.0, charge + dt / CHARGE_TIME)
				elif charge > 0.0:
					var mult := 1.0 + 0.9 * charge
					charge = 0.0
					_release_held(true, true, mult)
			elif firing and fire_cd <= 0.0:
				_release_held(true)
		return
	if cur == "tether":
		if Input.is_action_just_pressed("grab"):
			want_reload = true
		_tether(firing)
		return
	if cur == "cutter":
		want_reload = false
		_cutter(firing, dt)
		return
	if cur == "detonator":
		var mark := want_reload or Input.is_action_just_pressed("grab")
		want_reload = false
		if mark:
			_toggle_mark()
		if firing and fire_cd <= 0.0:
			fire_cd = 0.5
			fire_latch = true
			_detonate()
		return
	var w: Dictionary = weapons[cur]
	var d: Dictionary = WDEF[cur]
	scoped = cur == "rifle" and reloading <= 0.0 and not sprinting and \
		(touch_scope or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("grab")))
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0:
			var n: int = mini(int(d.mag) - int(w.mag), int(w.reserve))
			w.mag += n
			w.reserve -= n
		return
	if want_reload:
		want_reload = false
		_start_reload()
		return
	if firing and fire_cd <= 0.0:
		if w.mag > 0:
			_fire(w, d)
		elif w.reserve > 0:
			_start_reload()
		else:
			G.sfx.play("empty")
			fire_cd = 0.35


func _fire(w: Dictionary, d: Dictionary) -> void:
	if not G.inf_ammo:
		w.mag -= 1
	fire_cd = d.rate
	G.sfx.play(d.snd, null, -3.0, 0.06)
	kick = 1.0
	punch += float(d.kick)
	flash_t = 0.05
	flash.rotation.z = randf() * TAU
	if cur == "pistol":
		slide_k = 1.0
	elif cur == "shotgun":
		pump_t = 0.55
		get_tree().create_timer(0.22, false).timeout.connect(func(): G.sfx.play("pump", null, -8.0, 0.03))
	G.main.noise(global_position, 10.0 if has_mut("pheromone") else 20.0)
	var space := get_world_3d().direct_space_state
	var o := cam.global_position
	var b := cam.global_transform.basis
	var mv := Vector2(velocity.x, velocity.z).length()
	var spread: float = float(d.spread) * (1.0 + mv * 0.08) * (1.0 if is_on_floor() else 1.6)
	if cur == "rifle":
		# dead on through the scope (if you're still), wild from the hip
		spread *= lerpf(1.0, 0.012 + mv * 0.01, scope_k)
		get_tree().create_timer(0.45, false).timeout.connect(func(): G.sfx.play("pump", null, -6.0, 0.05))
	var hit_any := false
	var head_any := false
	var kill_any := false
	for i in int(d.pellets):
		var ang := randf() * TAU
		var rr := sqrt(randf()) * spread
		var dir := (-b.z + b.x * cos(ang) * rr + b.y * sin(ang) * rr).normalized()
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 150.0, G.L_WORLD | G.L_ENEMY | G.L_OOZE | G.L_PROP | G.L_DEBRIS)
		var r := space.intersect_ray(q)
		var wx = G.level.water_cross(o, r.position if not r.is_empty() else o + dir * 150.0)
		if wx != null:
			G.fx.splash(wx, 0.35)
			if i == 0:
				G.sfx.play("wade", wx, -8.0, 0.3)
		if r.is_empty():
			continue
		var col = r.collider
		if col is Enemy and (col as Enemy).shield_blocks(r.position, dir):
			# rings off the riot shield
			G.fx.sparks(r.position, -dir, 5)
			G.sfx.play("thud_metal", r.position, -4.0, 0.15)
			continue
		if col is Enemy:
			var en: Enemy = col
			var was_alive := en.alive
			en.take_damage(float(d.dmg), r.position, dir)
			hit_any = true
			head_any = head_any or en.last_hit_head
			kill_any = kill_any or (was_alive and not en.alive)
		elif col != null and col.has_method("take_damage"):
			col.take_damage(float(d.dmg), r.position, dir)
		else:
			G.fx.decal(r.position, r.normal)
			var smat: String = G.level.surface_mat(r.position, r.normal)
			G.fx.impact(r.position, r.normal, smat)
			if i == 0:
				G.sfx.play("bounce" if smat == "metal" else ("thud_wood" if smat == "wood" else "impact"), r.position, -6.0 if smat != "wood" else -10.0, 0.2)
	if hit_any:
		G.sfx.play("headshot" if head_any else "hit", null, -4.0 if head_any else -10.0, 0.05)
		if G.hud:
			G.hud.hitmarker(kill_any, head_any)
	# a wisp of smoke at the muzzle
	if muzzles.has(cur):
		var mz: Vector3 = cam.global_transform * _vm_view(vm.transform * (muzzles[cur] as Vector3))
		var fwd := -cam.global_transform.basis.z
		for k in (3 if cur == "shotgun" else 1):
			G.fx.spawn("smoke", mz + fwd * 0.05, fwd * randf_range(0.3, 0.8) + Vector3(0, 0.35, 0) + velocity * 0.6, randf_range(0.5, 0.9), 0.05 if cur != "shotgun" else 0.09, -0.4, 1.8)
	if cur == "shotgun":
		G.vibrate(30)
	elif cur == "pistol" or cur == "smg":
		var cb := cam.global_transform.basis
		var port := vm.transform * ((vm_guns[cur] as Node3D).transform * Vector3(0.03, 0.09, -0.04))
		G.fx.shell(cam.global_transform * _vm_view(port),
			cb.x * randf_range(1.6, 2.4) + cb.y * randf_range(1.2, 2.0) + velocity * 0.8)


## Arc Cutter: a short hot beam. Cuts welds, burns whatever is in front.
func _cutter(firing: bool, dt: float) -> void:
	if not firing:
		return
	cut_fx_t -= dt
	cut_snd_t -= dt
	cut_dmg_t -= dt
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * CUTTER_RANGE, G.L_WORLD | G.L_ENEMY | G.L_OOZE | G.L_PROP | G.L_DEBRIS)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = r.position if not r.is_empty() else o + fwd * CUTTER_RANGE
	var mz: Vector3 = cam.global_transform * _vm_view(vm.transform * (muzzles["cutter"] as Vector3))
	G.fx.tracer(mz, end)
	if cut_snd_t <= 0.0:
		cut_snd_t = 0.16
		G.sfx.play("saw_cut", end, -10.0, 0.15)
	kick = 0.15
	if r.is_empty():
		return
	var col = r.collider
	if cut_fx_t <= 0.0:
		cut_fx_t = 0.05
		G.fx.sparks(end, r.normal, 3)
	if col is Weld:
		(col as Weld).cut(dt)
	elif cut_dmg_t <= 0.0:
		cut_dmg_t = 0.1
		if col is Enemy:
			(col as Enemy).take_damage(7.0, end, fwd)
		elif col != null and col.has_method("take_damage"):
			col.take_damage(4.0, end, fwd)


## Remote detonator: the breach charge closest to where you point (in front
## of you, within MARK_RANGE), or null.
func aimed_charge() -> Prop:
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best: Prop = null
	var bd := MARK_DOT
	for n in get_tree().get_nodes_in_group("charges"):
		var pr := n as Prop
		if pr == null or pr.dead or pr.held:
			continue
		var to := pr.global_position - o
		var dist := to.length()
		if dist > MARK_RANGE or dist < 0.2:
			continue
		var dot := fwd.dot(to / dist)
		if dot > bd:
			bd = dot
			best = pr
	return best


## Right click: mark the charge you point at for detonation (again: disarm it).
func _toggle_mark() -> void:
	var c := aimed_charge()
	if c == null:
		G.sfx.play("tether_dry", null, -8.0, 0.0)
		if G.hud:
			G.hud.message("NO CHARGE THERE - POINT AT ONE")
		return
	c.armed = not c.armed
	G.sfx.play("click" if c.armed else "switch", null, -2.0, 0.0)
	var n := marked_count()
	if G.hud:
		G.hud.message(("CHARGE ARMED" if c.armed else "CHARGE DISARMED") + "  (%d ARMED)" % n)


func marked_count() -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("charges"):
		if c.armed and not c.dead:
			n += 1
	return n


## Left click: every armed charge goes off.
func _detonate() -> void:
	var list: Array = []
	for c in get_tree().get_nodes_in_group("charges"):
		if c.armed and not c.dead:
			list.append(c)
	G.sfx.play("click", null, 0.0, 0.0)
	if list.is_empty():
		if G.hud:
			G.hud.message("NOTHING ARMED - RIGHT CLICK A CHARGE TO ARM IT")
		return
	# a ripple of blasts, not one bang
	for i in list.size():
		var cid: int = (list[i] as Prop).get_instance_id()
		get_tree().create_timer(0.08 * i, false).timeout.connect(func():
			var c = instance_from_id(cid)
			if c != null and is_instance_valid(c) and not c.dead:
				c.detonate())


## Story rewards / tools.
func give_item(what: String) -> void:
	var parts := what.split(":")
	var k := parts[0]
	var n := int(parts[1]) if parts.size() > 1 else 0
	match k:
		"cutter", "detonator", "pistol", "smg", "shotgun", "rifle":
			# one secondary slot: whatever you carried drops at your feet
			if secondary != k:
				swap_gun(k)
		"genes":
			genes += maxi(n, 1)
			_picked("+%d GENE SAMPLES" % maxi(n, 1), "armor")
		"heal":
			health = 100.0
			armor = max_armor
			_picked("FULLY PATCHED UP", "armor")
		"armor":
			armor = max_armor
			_picked("SUIT FULLY CHARGED", "armor")
		_:
			try_pickup(k)


func _throw() -> void:
	if not G.inf_ammo:
		grenades -= 1
	throw_cd = 0.9
	reloading = 0.0
	switch_t = 0.3
	kick = 0.6
	var b := cam.global_transform.basis
	var fwd := -b.z
	var o := cam.global_position
	var start := o + fwd * 0.6 + b.x * 0.15 - b.y * 0.1
	# don't spawn inside a wall when hugging it
	var q := PhysicsRayQueryParameters3D.create(o, start + fwd * 0.2, G.L_WORLD | G.L_PROP)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		start = o + fwd * 0.15
	var g := Grenade.new()
	get_parent().add_child(g)
	g.setup(start, fwd * 13.0 + Vector3(0, 3.0, 0) + velocity * 0.5)
	G.sfx.play("swipe", null, -4.0, 0.1)


func _start_reload() -> void:
	var w: Dictionary = weapons[cur]
	var d: Dictionary = WDEF[cur]
	if w.mag < d.mag and w.reserve > 0:
		reloading = float(d.reload) * (0.7 if has_mut("adrenal") else 1.0)
		reload_total = reloading
		G.sfx.play("reload", null, -4.0, 0.02)


## Your loadout, in bar order: the tether (key 1) and one gun (key 2).
func owned_weapons() -> Array:
	return ["tether"] + ([secondary] if secondary != "" else [])


func _cycle_weapon(dir := 1) -> void:
	var ws := owned_weapons()
	if ws.is_empty():
		return
	var i := ws.find(cur)
	_select(ws[posmod(i + dir, ws.size())])


func tether_owned() -> bool:
	return bool(weapons.tether.owned)


## The tether's power is in your hands: the tether itself, or the graft.
func powered() -> bool:
	return cur == "tether" or has_mut("graft")


func can_launch() -> bool:
	return powered()


func is_small(b) -> bool:
	return b is Prop and STORABLE.has((b as Prop).kind)


## Light things can orbit you; heavy ones can only be held out in front.
func orbitable(b) -> bool:
	return b is RigidBody3D and is_instance_valid(b) and not (b is RagdollPart) and not (b is Grenade) \
		and (b as RigidBody3D).mass <= ORBIT_MAX_MASS


## Everything the tether is holding: the object in front plus the orbit.
func held_count() -> int:
	return orbit.size() + (1 if held_body != null and not hand_carry else 0)


func item_name(b) -> String:
	if b is RagdollPart:
		return "BODY"
	if b is Grenade:
		return "GRENADE"
	if b is Prop:
		return str(STORABLE.get((b as Prop).kind, str((b as Prop).kind).to_upper()))
	return "OBJECT"


## Pick something up. Powered: it becomes the object in front (the one there
## moves back into the orbit, or is set down if it's too heavy to orbit).
## By hand (no tether): one thing at a time.
func _take(b: RigidBody3D, powered_take: bool) -> void:
	if held_body:
		if not (powered_take and not hand_carry and _demote()):
			_release_held(false, false)
	orbit.erase(b)
	_grab(b)
	hand_carry = not powered_take
	item_prop = b if hand_carry else null
	if hand_carry:
		hum.stop()
	lance_armed = false
	_refresh_vm()


## Guns hide while your hands are full; the tether's power holds things
## without hands.
func _refresh_vm() -> void:
	if vm:
		var was := vm.visible
		vm.visible = alive and (held_body == null or not hand_carry)
		if vm.visible and not was:
			switch_t = maxf(switch_t, 0.25)
			_show_weapon()


## Hands free: anything held is set down (the orbit stays).
func _empty_hands() -> void:
	if held_body:
		_release_held(false, false)


## Put the object in front back into the orbit (false if it can't orbit).
func _demote() -> bool:
	var b := held_body
	if b == null or hand_carry or not orbitable(b):
		return false
	held_body = null
	graft_hold = false
	orbit.append(b)
	return true


## The next orbiting object moves up to the front.
func _promote() -> void:
	if held_body != null or not powered():
		return
	while not orbit.is_empty():
		var b = orbit.pop_front()
		if is_instance_valid(b) and b.get("dead") != true:
			_set_active(b)
			return


func _set_active(b: RigidBody3D) -> void:
	held_body = b
	held_t = 0.0
	var r = b.get("radius")
	held_r = float(r) if r != null else 0.3
	hand_carry = false
	item_prop = null
	hum.play()
	_refresh_vm()


## Bring the next (or previous) orbiting object to the front.
func cycle_orbit(dir := 1) -> void:
	if not powered() or held_count() < 2:
		return
	var b := held_body
	held_body = null
	if b != null and not orbitable(b):
		# heavy things can't go round: set it down
		held_body = b
		_release_held(false, false)
		b = null
	var nxt = null
	if dir > 0:
		if b:
			orbit.append(b)
		nxt = orbit.pop_front()
	else:
		nxt = orbit.pop_back()
		if b:
			orbit.push_front(b)
	if nxt and is_instance_valid(nxt):
		_set_active(nxt)
	G.sfx.play("switch", null, -8.0, 0.15)
	kick = maxf(kick, 0.35)


## Pull an object into the orbit (it floats around you until used).
func orbit_add(b: RigidBody3D, quiet := false) -> bool:
	if not tether_owned() or not orbitable(b) or orbit.has(b) or b == held_body or held_count() >= orbit_cap:
		return false
	if b.get("dead") == true:
		return false
	_suspend(b)
	orbit.append(b)
	if not quiet:
		G.sfx.play("tether_grab", null, -6.0, 0.1)
		G.fx.sparks(b.global_position, Vector3.UP, 4)
	return true


## Let an orbiting object go (gently, outward).
func orbit_release(i: int) -> void:
	if i < 0 or i >= orbit.size():
		return
	var b: RigidBody3D = orbit[i]
	orbit.remove_at(i)
	if is_instance_valid(b):
		_unsuspend(b)
		var out := b.global_position - global_position
		out.y = 0.0
		b.linear_velocity = out.normalized() * 2.0 + Vector3(0, 1.0, 0)
		G.sfx.play("tether_drop", null, -8.0, 0.1)


## Drop the whole orbit (death, leaving the level).
func release_all() -> void:
	_empty_hands()
	while not orbit.is_empty():
		orbit_release(0)


## No gravity, no collision with you or the other held things.
func _suspend(b: RigidBody3D) -> void:
	if b.freeze:
		b.freeze = false
		b.set("embedded", false)
	b.sleeping = false
	b.gravity_scale = 0.0
	b.set("held", true)
	add_collision_exception_with(b)
	for o in orbit:
		if is_instance_valid(o) and o != b:
			b.add_collision_exception_with(o)
	if held_body and is_instance_valid(held_body) and held_body != b:
		b.add_collision_exception_with(held_body)


func _unsuspend(b: RigidBody3D) -> void:
	b.gravity_scale = 1.0
	b.set("held", false)
	remove_collision_exception_with(b)
	for o in orbit + [held_body]:
		if o != null and is_instance_valid(o) and o != b:
			b.remove_collision_exception_with(o)


## Let go of the object in front. Launched if the tether's power is in your
## hands, otherwise set down. The next orbiting object then moves up.
func _release_held(launch: bool, promote := true, mult := 1.0) -> void:
	var pr := held_body
	_drop(true)
	fire_latch = true
	if not is_instance_valid(pr):
		return
	if launch:
		_launch_body(pr, mult)
		fire_cd = WDEF.tether.rate * 0.6
	else:
		# inertia is kept: it carries on with the motion it had in your hands
		# (walking, turning), capped so a flick can't stand in for a launch
		pr.linear_velocity = pr.linear_velocity.limit_length(DROP_MAX_SPEED)
		if pr is Prop and (pr as Prop).is_saw:
			pr.angular_velocity = pr.global_transform.basis.y * 14.0
		G.sfx.play("tether_drop", null, -12.0, 0.1)
		if not tether_owned() and not launch_hint_shown and G.hud:
			launch_hint_shown = true
			G.hud.message("SET DOWN  -  LAUNCHING NEEDS THE KINETIC TETHER")
	if promote and powered() and not orbit.is_empty():
		promote_t = 0.12


## Fire an object at whatever the crosshair is on, with all the punch.
func _launch_body(pr: RigidBody3D, mult := 1.0) -> void:
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var ex: Array[RID] = [pr.get_rid()]
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * 80.0, G.L_WORLD | G.L_ENEMY | G.L_OOZE | G.L_PROP | G.L_DEBRIS, ex)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var aim: Vector3 = r.position if not r.is_empty() else o + fwd * 80.0
	if aim.distance_to(pr.global_position) > 1.0:
		fwd = (aim - pr.global_position).normalized()
	_unsuspend(pr)
	if pr is Prop and (pr as Prop).is_saw:
		(pr as Prop).launch_saw(fwd, SAW_SPEED * mult, cam.global_transform.basis.y)
	elif pr is Prop and (pr as Prop).kind == "pipe":
		(pr as Prop).launch_spear(fwd, SPEAR_SPEED * mult)
	elif pr is Prop and (pr as Prop).kind == "canister":
		(pr as Prop).launch_rocket(fwd, 16.0 * mult)
	else:
		pr.linear_velocity = Vector3.ZERO
		pr.apply_central_impulse(fwd * pr.mass * LAUNCH_SPEED * mult * minf(1.0, 60.0 / pr.mass))
		pr.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	if pr is Prop:
		(pr as Prop).trail_t = 0.9
	if has_mut("recall") and orbitable(pr):
		recalls.append([pr, 0.0])
	# juice: kick, punch, FOV pop, flash, sparks, whoosh
	kick = 1.0
	punch += 0.05 + 0.03 * mult
	shake = minf(1.0, shake + 0.12 * mult)
	fov_kick = 5.0 * mult
	G.fx.light(flash.global_position, Color(0.45, 1.0, 0.9), 3.0 * mult, 6.0, 0.12)
	G.fx.sparks(pr.global_position, -fwd, int(6 * mult))
	G.sfx.play("tether_punt", null, -1.0 + 2.0 * (mult - 1.0), 0.08)
	G.sfx.play("whoosh", pr.global_position, -4.0, 0.1)
	G.vibrate(int(30 * mult))
	G.main.noise(global_position, 12.0)


## The storable object you're looking at: forgiving, because small things
## like a sawblade lying flat are only a few centimetres tall.
func _storable_in_view() -> Prop:
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best: Prop = null
	var best_c := 0.0
	for n in get_tree().get_nodes_in_group("props"):
		var pr := n as Prop
		if pr == null or pr.dead or pr.held or not STORABLE.has(pr.kind):
			continue
		var to := pr.global_position - o
		var d := to.length()
		if d > 2.8:
			continue
		var c := fwd.dot(to / d)
		# within ~25 degrees of the crosshair (wider when it's at your feet)
		if c > (0.75 if d > 1.8 else 0.55) and c > best_c:
			var q := PhysicsRayQueryParameters3D.create(o, pr.global_position, G.L_WORLD)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best = pr
				best_c = c
	return best


func _select(k: String) -> void:
	if not (k == "tether" or k == secondary) or k == cur:
		return
	touch_scope = false
	# leaving the tether (no graft): the object in front joins the orbit, or
	# is set down if it's too heavy to orbit
	if held_body and not hand_carry and k != "tether" and not has_mut("graft"):
		if not _demote():
			_release_held(false, false)
	elif held_body and hand_carry and not is_small(held_body):
		_release_held(false, false)
	cur = k
	switch_t = 0.35
	reloading = 0.0
	charge = 0.0
	G.sfx.play("switch", null, -6.0)
	_show_weapon()
	if k == "tether":
		# whatever you were carrying by hand passes to the tether
		if held_body and hand_carry:
			hand_carry = false
			item_prop = null
			hum.play()
		_promote()
	_refresh_vm()


# ------------------------------------------------------------ feedback ----

## Laser sight: a red dot where the gun points (firearms, not while
## sprinting or reloading).
var _laser: MeshInstance3D


func _laser_tick() -> void:
	var on: bool = alive and cur in ["pistol", "smg", "shotgun"] and sprint_k < 0.3 and G.settings.get("laser", true) and not G.ghost
	if _laser == null:
		if not on:
			return
		_laser = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.022
		sm.height = 0.044
		sm.radial_segments = 6
		sm.rings = 3
		_laser.mesh = sm
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(1.0, 0.08, 0.05)
		lm.emission_enabled = true
		lm.emission = Color(1.0, 0.1, 0.05) * 2.0
		_laser.material_override = lm
		_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_laser.top_level = true
		add_child(_laser)
	if not on:
		_laser.visible = false
		return
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * 60.0, G.L_WORLD | G.L_ENEMY | G.L_PROP | G.L_OOZE)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		_laser.visible = false
		return
	_laser.visible = true
	var hp: Vector3 = r.position
	_laser.global_position = hp + (r.normal as Vector3) * 0.01
	# (the dot stays about the same size on screen, a little bigger far off)
	_laser.scale = Vector3.ONE * clampf(o.distance_to(hp) * 0.06, 0.6, 2.5)


func _process(dt: float) -> void:
	if cam == null:
		return
	_laser_tick()
	punch = move_toward(punch, 0.0, dt * (0.3 + absf(punch) * 8.0))
	head.rotation.x = pitch + punch
	kick = move_toward(kick, 0.0, dt * 8.0)
	shake = move_toward(shake, 0.0, dt * 2.5)
	# shake: a jolt plus a smooth roll (trauma squared feels better than linear)
	var tr := shake * shake
	var tt := Time.get_ticks_msec() * 0.001
	cam.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * tr * 0.07
	land_k = move_toward(land_k, 0.0, dt * 3.2)
	var dip := sin(minf(land_k, 1.0) * PI * 0.5)
	cam.position.y -= dip * 0.16
	# lean into strafes a touch
	var side_v := global_transform.basis.x.dot(velocity) if is_on_floor() else 0.0
	lean = lerpf(lean, clampf(-side_v * 0.004, -0.02, 0.02), minf(1.0, dt * 6.0))
	slid_k = move_toward(slid_k, 1.0 if slide_t > 0.0 else 0.0, dt * 6.0)
	cam.rotation.z = (sin(tt * 23.0) * 0.6 + sin(tt * 37.0) * 0.4) * tr * 0.035 + lean - slid_k * 0.05
	var spd := Vector2(velocity.x, velocity.z).length()
	fov_kick = move_toward(fov_kick, 0.0, dt * 30.0)
	var fov_target := float(G.settings.fov) + (7.0 if sprinting and spd > 5.0 else 0.0) + 9.0 * slid_k + fov_kick - 4.0 * charge
	# the rifle's scope: zoom right in (the HUD draws the scope)
	scope_k = move_toward(scope_k, 1.0 if scoped else 0.0, dt * 6.0)
	fov_target = lerpf(fov_target, SCOPE_FOV, scope_k)
	cam.fov = lerpf(cam.fov, fov_target, minf(1.0, dt * (14.0 if scoped else 6.0)))
	if cur == "rifle" and vm_guns.has("rifle"):
		(vm_guns["rifle"] as Node3D).visible = scope_k < 0.6
	if is_on_floor() and slide_t <= 0.0:
		bob_t += dt * spd * 1.7
	var bob := clampf(spd / 6.0, 0.0, 1.0)
	sway = sway.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))
	var pos := VM_BASE + Vector3(sin(bob_t) * 0.014 * bob, -absf(cos(bob_t)) * 0.012 * bob, 0)
	pos += Vector3(-sway.x * 0.25, sway.y * 0.25, 0).limit_length(0.04)
	pos.z += kick * 0.04
	pos.y -= dip * 0.05
	if switch_t > 0.0:
		pos.y -= switch_t * 0.9
	# sprinting: the gun swings down and across (Source style)
	sprint_k = move_toward(sprint_k, 1.0 if (sprinting and spd > 5.0 and is_on_floor() and reloading <= 0.0) else 0.0, dt * 5.0)
	var se := sprint_k * sprint_k * (3.0 - 2.0 * sprint_k)
	pos += Vector3(-0.035, -0.045, 0.02) * se
	var rx := kick * 0.12 - se * 0.25
	if reloading > 0.0:
		var d: Dictionary = WDEF[cur]
		var k := 1.0 - reloading / maxf(reload_total, 0.01)
		var r := sin(k * PI)
		rx -= r * 0.6
		pos.y -= r * 0.12
	# the boot: out fast, back slower; the gun swings aside to make room
	var bk := sin(clampf(kick_t / 0.32, 0.0, 1.0) * PI)
	boot.visible = kick_t > 0.0
	if boot.visible:
		boot.position = Vector3(-0.15, -0.42 + 0.37 * bk, 0.12 - 0.5 * bk)
		boot.rotation.x = -0.5 + 0.75 * bk
	pos += Vector3(0.05, -0.05, 0.03) * bk + Vector3(0.01, 0.015, 0.0) * slid_k
	vm.position = pos
	vm.rotation = Vector3(rx, se * 0.45, se * 0.18 - lean * 2.0 + slid_k * 0.16)
	# pistol slide snaps back and returns; shotgun pump racks after each shot
	slide_k = move_toward(slide_k, 0.0, dt * 9.0)
	if vm_parts.has("slide"):
		(vm_parts["slide"] as Node3D).position.z = -0.05 + 0.035 * slide_k
	if pump_t > 0.0:
		pump_t = maxf(0.0, pump_t - dt)
		var pk := clampf((0.42 - pump_t) / 0.3, 0.0, 1.0)
		if pump_t < 0.42 and pump_t + dt >= 0.42:
			G.sfx.play("switch", null, -4.0, 0.05)
		(vm_parts["pump"] as Node3D).position.z = -0.37 + 0.085 * sin(pk * PI)
	# the flash sits where the muzzle is *drawn* (the gun has its own FOV)
	flash.position = vm.transform.affine_inverse() * _vm_view(vm.transform * (muzzles[cur] as Vector3))
	flash_t -= dt
	flash.visible = flash_t > 0.0
	muzzle_light.visible = flash_t > -0.02
	light_t -= dt
	if light_t <= 0.0:
		light_t = 0.2
		var lc: Color = G.level.sample_light(global_position)
		lc = (lc * 1.15 + Color(0.2, 0.2, 0.21)) * 0.85
		for m in vm_mats:
			if not m[2]:
				(m[0] as ShaderMaterial).set_shader_parameter("amb", lc)
		var lay: int = G.level.layer_at(global_position)
		if lay != cur_layer:
			cur_layer = lay
			Lighting.apply_layer(vm, lay)
	_update_beam(dt)


# ------------------------------------------------------ kinetic tether ----

## Best physics object in front of the camera: direct hit first, then a
## narrow cone so small things are easy to pick on a touchscreen.
func _tether_find(reach: float) -> RigidBody3D:
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	# look past everything the tether already holds
	var mine: Array[RID] = []
	for b in orbit + [held_body]:
		if b != null and is_instance_valid(b):
			mine.append((b as RigidBody3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * reach, G.L_WORLD | G.L_PROP | G.L_DEBRIS | G.L_BLADE, mine)
	var r := space.intersect_ray(q)
	if not r.is_empty() and r.collider is RigidBody3D and r.collider.get("dead") != true:
		return r.collider
	var best: RigidBody3D = null
	var best_c := cos(0.15)
	for n in get_tree().get_nodes_in_group("physics"):
		var rb := n as RigidBody3D
		if rb == null or rb.get("dead") == true or rb == held_body or orbit.has(rb):
			continue
		var to := rb.global_position - o
		var d := to.length()
		if d > reach or d < 0.3:
			continue
		var c := fwd.dot(to / d)
		if c <= best_c:
			continue
		var lq := PhysicsRayQueryParameters3D.create(o, rb.global_position, G.L_WORLD | G.L_PROP | G.L_DEBRIS, mine)
		var lr := space.intersect_ray(lq)
		# (an object half-buried in a wall, like a stuck blade, still counts as visible)
		var rr = rb.get("radius")
		var tol: float = float(rr) if rr != null else 0.3
		if lr.is_empty() or lr.collider == rb or (lr.position as Vector3).distance_to(rb.global_position) < tol:
			best = rb
			best_c = c
	return best


## GRAB: take what you aim at into the front (the current one moves into the
## orbit); aiming at nothing sets the front object down.
func _tether_grab() -> void:
	# an ooze with its core exposed in the beam: rip the brain out (first)
	var oz := _ooze_in_view()
	if oz != null and oz.exposed_t > 0.0 and held_count() < orbit_cap:
		var br: Prop = oz.rip_core()
		if br:
			_take(br, true)
			G.fx.light(br.global_position, Color(0.5, 1.0, 0.75), 2.0, 4.0, 0.2)
			kick = 1.0
			if G.hud:
				G.hud.message("BRAIN RIPPED OUT")
			return
	# a shield trooper or the Hunter squarely in the beam: tear the shield / a plate away
	var sh := _shield_in_view()
	if sh != null and (held_count() < orbit_cap or (held_body != null and not orbitable(held_body))):
		var pr: Prop = sh.rip_shield()
		if pr:
			_take(pr, true)
			G.fx.sparks(pr.global_position, -cam.global_transform.basis.z, 10)
			G.sfx.play("tether_punt", null, 0.0, 0.05)
			kick = 1.0
			return
	var b := _tether_find(TETHER_GRAB_RANGE)
	if b != null and (b == held_body or orbit.has(b)):
		b = null
	if b == null:
		if held_body:
			_release_held(false)
		else:
			G.sfx.play("tether_dry", null, -6.0)
		return
	if b.mass > TETHER_MAX_MASS:
		G.sfx.play("tether_dry", null, -6.0)
		if G.hud:
			G.hud.message("TOO HEAVY")
		return
	var frees_one := held_body != null and not orbitable(held_body)
	if held_count() >= orbit_cap and not frees_one:
		G.sfx.play("tether_dry", null, -6.0)
		if G.hud:
			G.hud.message("ORBIT FULL  (%d/%d)" % [held_count(), orbit_cap])
		return
	_take(b, true)
	kick = maxf(kick, 0.4)
	G.fx.sparks(b.global_position, -cam.global_transform.basis.z, 5)
	G.fx.light(b.global_position, Color(0.45, 1.0, 0.9), 1.5, 3.5, 0.1)


func _ooze_in_view() -> Ooze:
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * TETHER_GRAB_RANGE, G.L_WORLD | G.L_ENEMY | G.L_OOZE)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty() and r.collider is Ooze:
		return r.collider
	return null


func _shield_in_view() -> Enemy:
	var o := cam.global_position
	var fwd := -cam.global_transform.basis.z
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive or not (e.has_shield or e.plates > 0):
			continue
		var sp: Vector3 = e.shield_node.global_position if e.has_shield else e.plate_pos()
		var to := sp - o
		var d := to.length()
		if d > TETHER_GRAB_RANGE or fwd.dot(to / d) < 0.96:
			continue
		var q := PhysicsRayQueryParameters3D.create(o, sp, G.L_WORLD)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return e
	return null


func _tether(firing: bool) -> void:
	var fwd := -cam.global_transform.basis.z
	if want_reload:
		want_reload = false
		_tether_grab()
		return
	if not firing or fire_cd > 0.0:
		return
	fire_cd = WDEF.tether.rate
	kick = 1.0
	punch += 0.04
	G.vibrate(25)
	G.main.noise(global_position, 12.0)
	var b := _tether_find(TETHER_PUNT_RANGE)
	if b and b is Prop and (b as Prop).is_saw:
		(b as Prop).launch_saw(fwd, SAW_SPEED * 0.8, cam.global_transform.basis.y)
		(b as Prop).trail_t = 0.7
		G.sfx.play("tether_punt", null, -2.0, 0.05)
		return
	if b and b is Prop and (b as Prop).kind == "pipe":
		(b as Prop).launch_spear(fwd, SPEAR_SPEED * 0.8)
		(b as Prop).trail_t = 0.7
		G.sfx.play("tether_punt", null, -2.0, 0.05)
		return
	if b and b is Prop and (b as Prop).kind == "canister":
		(b as Prop).launch_rocket(fwd, 14.0)
		G.sfx.play("tether_punt", null, -2.0, 0.05)
		return
	if b:
		b.sleeping = false
		var speed := 22.0 * minf(1.0, 60.0 / b.mass)
		# don't drive things into the floor when aiming down at them
		var pdir := fwd
		pdir.y = maxf(pdir.y, -0.15) + 0.12
		b.apply_central_impulse(pdir.normalized() * b.mass * speed)
		if b is Prop:
			(b as Prop).trail_t = 0.5
		G.fx.sparks(b.global_position, -fwd, 5)
		G.sfx.play("tether_punt", null, -2.0, 0.05)
		fov_kick = 2.5
		return
	# no object: shove an enemy right in front of us
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			var to: Vector3 = e.global_position + Vector3(0, 1.0, 0) - cam.global_position
			if to.length() < 4.0 and fwd.dot(to.normalized()) > 0.8:
				e.velocity += fwd * 9.0
				e.take_damage(20.0, e.global_position + Vector3(0, 1.1, 0), fwd)
				G.sfx.play("tether_punt", null, -2.0, 0.05)
				return
	G.sfx.play("tether_dry", null, -4.0)


func _grab(b: RigidBody3D) -> void:
	held_body = b
	held_t = 0.0
	var r = b.get("radius")
	held_r = float(r) if r != null else 0.3
	_suspend(b)
	G.sfx.play("tether_grab", null, -4.0)
	hum.play()


func _drop(thrown: bool) -> void:
	if held_body == null:
		return
	var b := held_body
	held_body = null
	graft_hold = false
	hand_carry = false
	item_prop = null
	charge = 0.0
	hum.stop()
	if is_instance_valid(b):
		_unsuspend(b)
		if not thrown:
			G.sfx.play("tether_drop", null, -6.0)
	_refresh_vm()


## Where a held object floats: the same whether it was picked up by hand,
## with the tether or with the graft.
func hold_point() -> Vector3:
	var fwd := -cam.global_transform.basis.z
	# ragdolls dangle below the held limb, so keep them further out of the face
	var extra := 1.3 if held_body is RagdollPart else 0.0
	return cam.global_position + fwd * (0.75 + held_r + extra) - cam.global_transform.basis.y * 0.2


## Carry the held object in front of the camera by steering its velocity;
## keep the orbit going round you.
func _update_held(dt: float) -> void:
	_update_orbit(dt)
	_update_recalls(dt)
	_update_barrage(dt)
	if promote_t > 0.0:
		promote_t -= dt
		if promote_t <= 0.0:
			_promote()
	elif held_body == null and powered() and not orbit.is_empty():
		_promote()
	if held_body == null:
		return
	if not is_instance_valid(held_body) or held_body.get("dead") == true:
		held_body = null
		hand_carry = false
		item_prop = null
		hum.stop()
		_refresh_vm()
		return
	held_t += dt
	var to := hold_point() - held_body.global_position
	if to.length() > 5.0 and held_t > 1.0:
		_release_held(false)
		return
	var v := to * 12.0
	if v.length() > 22.0:
		v = v.normalized() * 22.0
	held_body.linear_velocity = v
	var cb := cam.global_transform.basis
	if held_body is Prop and (held_body as Prop).is_saw:
		# carry blades spinning flat to your view (they tilt as you look up
		# or down), so they fly exactly the way you see them
		saw_spin += dt * (14.0 + 30.0 * charge)
		var want := cb * Basis(Vector3.UP, saw_spin)
		held_body.global_transform.basis = held_body.global_transform.basis.slerp(want.orthonormalized(), 0.35).orthonormalized()
		held_body.angular_velocity = Vector3.ZERO
	elif held_body is Prop and (held_body as Prop).kind == "pipe":
		# pipes are carried like spears, pointing where you look
		held_body.global_transform.basis = held_body.global_transform.basis.slerp(cb.orthonormalized(), 0.3).orthonormalized()
		held_body.angular_velocity = Vector3.ZERO
	else:
		held_body.angular_velocity = held_body.angular_velocity.lerp(Vector3.ZERO, 0.25)
	if charge > 0.0:
		# overcharging: it shudders in the beam
		held_body.linear_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * charge * 2.5


## Orbiting objects circle behind and beside you (never across your view).
func _update_orbit(dt: float) -> void:
	orbit_t += dt
	var n := orbit.size()
	if n == 0:
		return
	var c := global_position + Vector3(0, 1.15 if not crouching else 0.7, 0)
	var fwd := -global_transform.basis.z
	var right := global_transform.basis.x
	var i := 0
	for b in orbit.duplicate():
		if not is_instance_valid(b) or b.get("dead") == true:
			orbit.erase(b)
			continue
		var a := deg_to_rad(lerpf(80.0, 280.0, (i + 0.5) / n)) + sin(orbit_t * 0.9 + i * 1.7) * 0.12
		var rr = b.get("radius")
		var rad := 0.95 + clampf(float(rr) if rr != null else 0.3, 0.1, 0.6)
		var tgt := c + (fwd * cos(a) + right * sin(a)) * rad + Vector3(0, sin(orbit_t * 1.3 + i) * 0.08, 0)
		var to: Vector3 = tgt - b.global_position
		if to.length() > 6.0:
			# snagged on something far behind: let it go
			orbit_release(orbit.find(b))
			if G.hud:
				G.hud.message("LOST " + item_name(b))
			continue
		var v := to * 9.0 + Vector3(velocity.x, 0, velocity.z)
		b.linear_velocity = v.limit_length(22.0)
		b.angular_velocity = b.angular_velocity.lerp(Vector3(0, 1.4, 0), 0.1)
		i += 1


## Recall: launched things come back into the orbit once they've hit.
func _update_recalls(dt: float) -> void:
	for rc in recalls.duplicate():
		var b = rc[0]
		rc[1] = float(rc[1]) + dt
		if not is_instance_valid(b) or b.get("dead") == true or b.freeze or float(rc[1]) > 3.0:
			recalls.erase(rc)
			continue
		if b.get("pinned") != null:
			recalls.erase(rc)
			continue
		var slow := (b as RigidBody3D).linear_velocity.length() < 4.0
		if float(rc[1]) > 0.35 and (slow or float(rc[1]) > 1.4):
			recalls.erase(rc)
			if global_position.distance_to(b.global_position) < 35.0 and orbit_add(b, true):
				G.sfx.play("tether_grab", b.global_position, -4.0, 0.2)
				G.fx.sparks(b.global_position, Vector3.UP, 4)


## Barrage: everything you hold goes out at the crosshair, one after another.
func _update_barrage(dt: float) -> void:
	if barrage_q.is_empty():
		return
	barrage_t -= dt
	if barrage_t > 0.0:
		return
	barrage_t = 0.07
	var b = barrage_q.pop_front()
	if not is_instance_valid(b):
		return
	if b == held_body:
		_release_held(true, false)
	elif orbit.has(b):
		orbit.erase(b)
		_launch_body(b, 1.0)


func _update_beam(dt: float) -> void:
	hint_t -= dt
	var tether_ready := cur == "tether" or has_mut("graft")
	if tether_ready and held_body == null and hint_t <= 0.0 and alive:
		hint_t = 0.12
		tether_hint = _tether_find(TETHER_GRAB_RANGE) != null
	elif not tether_ready or held_body != null:
		tether_hint = false
	var pulse := 1.0
	hum.pitch_scale = 1.0 + charge * 0.8
	if held_body != null and is_instance_valid(held_body) and powered() and not hand_carry:
		pulse = 1.35 + 0.25 * sin(Time.get_ticks_msec() * 0.03) + charge * 1.2
		var a := flash.global_position
		var b := held_body.global_position
		var dist := a.distance_to(b)
		if dist > 0.2:
			var dir := (b - a) / dist
			var up := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
			beam.global_transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
			var bw := 1.0 + charge * 1.5
			beam.scale = Vector3(randf_range(0.6, 1.4) * bw, randf_range(0.6, 1.4) * bw, dist)
			beam.visible = true
	else:
		beam.visible = false
	for m in glow_mats:
		(m[0] as ShaderMaterial).set_shader_parameter("tint", (m[1] as Color) * pulse)


## Sandbox loadout: every weapon, full ammo, max grenades.
func give_all() -> void:
	_apply_stats()
	if secondary == "" or secondary == "pistol":
		if secondary != "":
			weapons[secondary].owned = false
		secondary = "smg"
	for k in ["tether", secondary]:
		var w: Dictionary = weapons[k]
		w.owned = true
		w.mag = max(0, int(WDEF[k].mag))
		w.reserve = WDEF[k].max
	grenades = MAX_GRENADES
	_show_weapon()


func take_damage(amount: float, from: Vector3) -> void:
	if not alive or frozen or G.god or G.ghost:
		return
	var a := amount
	if armor > 0.0:
		var ab := minf(armor, a * 0.7)
		armor -= ab
		a -= ab
	if has_mut("chitin"):
		a *= 0.8
	health -= a
	calm_t = 0.0
	if health <= 0.0 and has_mut("second_heart") and not second_heart_used:
		second_heart_used = true
		health = 40.0
		G.sfx.play("heart", null, 4.0, 0.0)
		if G.hud:
			G.hud.flash_white(0.7)
			G.hud.message("SECOND HEART")
	shake = minf(shake + amount * 0.03, 1.0)
	punch += randf_range(-0.03, 0.05)
	G.sfx.play("hurt", null, -4.0, 0.1)
	G.vibrate(int(clampf(amount * 5.0, 25.0, 150.0)))
	if G.hud:
		G.hud.damage(from, amount)
	if health <= 0.0:
		health = 0.0
		alive = false
		touch_fire = false
		lance_armed = false
		release_all()
		vm.visible = false
		G.main.on_player_died()


func try_pickup(kind: String) -> bool:
	match kind:
		"health":
			if health >= 100.0:
				return false
			health = minf(100.0, health + 25.0)
			_picked("+25 HEALTH", "pickup")
		"armor":
			if armor >= max_armor:
				return false
			armor = minf(max_armor, armor + 25.0)
			_picked("+25 SUIT CHARGE", "armor")
		"ammo":
			var got := false
			if secondary != "":
				var w: Dictionary = weapons[secondary]
				if w.reserve < WDEF[secondary].max:
					w.reserve = mini(int(WDEF[secondary].max), int(w.reserve) + int(AMMO_GIVE[secondary]))
					got = true
			if not got:
				return false
			_picked("AMMUNITION", "pickup")
		"gene":
			genes += 1
			_picked("+1 GENE SAMPLE  (%d)" % genes, "armor")
		"medcase":
			if G.story:
				G.story.items["medcase"] = int(G.story.items.get("medcase", 0)) + 1
				G.story.check_t = 0.0
				_picked("MEDICAL SUPPLIES  (%d)" % int(G.story.items.medcase), "armor")
			else:
				health = minf(100.0, health + 25.0)
				_picked("+25 HEALTH", "pickup")

		"grenade":
			if grenades >= MAX_GRENADES:
				return false
			grenades = mini(MAX_GRENADES, grenades + 2)
			_picked("+2 GRENADES", "pickup")
		"pistol", "smg", "shotgun", "rifle", "tether", "cutter", "detonator":
			var w: Dictionary = weapons[kind]
			var d: Dictionary = WDEF[kind]
			if kind == "tether":
				return false
			if kind == secondary and TOOLS.has(kind):
				return false
			if kind == secondary:
				if w.reserve >= d.max:
					return false
				w.reserve = mini(int(d.max), int(w.reserve) + int(d.mag))
				_picked("AMMUNITION", "pickup")
			elif secondary == "":
				secondary = kind
				_give_weapon(kind)
				_picked(d.name, "switch")
			else:
				# one gun at a time: E swaps it for the one you carry
				return false
	return true


## Trade the gun you carry for the one on the floor (the tether stays).
func swap_gun(kind: String) -> void:
	var old := secondary
	var was_out := cur == old
	if old != "":
		weapons[old].owned = false
		var fwd := -global_transform.basis.z
		var pk = G.main.spawn_pickup(old, global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 1.1)
		if pk:
			pk.delay = 1.5
	secondary = kind
	_give_weapon(kind)
	if was_out or cur != "tether":
		cur = ""
		_select(kind)
	_picked("TOOK THE " + WDEF[kind].name + (("  (DROPPED " + SHORT[old] + ")") if old != "" else ""), "switch")


func _give_weapon(kind: String) -> void:
	var w: Dictionary = weapons[kind]
	var d: Dictionary = WDEF[kind]
	w.owned = true
	w.mag = maxi(int(d.mag), 0)
	w.reserve = maxi(int(d.mag), 0)


## What the USE button does here: sequence at a Helix station; pull a small
## object into the orbit (with the tether); or, without the tether, pick it
## up by hand / put it down.
func _context() -> void:
	context = ""
	context_target = null
	var me := global_position
	var look := -cam.global_transform.basis.z
	var best_d := 2.6
	for it in get_tree().get_nodes_in_group("interact"):
		if not it.can_interact():
			continue
		var ip: Vector3 = (it as Node3D).global_position + Vector3(0, 1.0, 0)
		var dv := ip - cam.global_position
		var dd := Vector2(dv.x, dv.z).length()
		if dd < best_d and absf(dv.y) < 2.0 and look.dot(dv.normalized()) > 0.55:
			best_d = dd
			context = "interact"
			context_target = it
	for st in get_tree().get_nodes_in_group("helix_station"):
		if context != "":
			break
		var sp: Vector3 = st.global_position
		if Vector2(sp.x - me.x, sp.z - me.z).length() < 2.4:
			context = "helix"
			context_target = st
			break
	if context == "":
		for pk in get_tree().get_nodes_in_group("pickups"):
			if not SECONDARIES.has(pk.kind) or pk.kind == secondary or pk.delay > 0.0:
				continue
			var pp: Vector3 = pk.global_position
			if Vector2(pp.x - me.x, pp.z - me.z).length() < 1.5 and absf(pp.y - me.y) < 1.6:
				context = "swap"
				context_target = pk
				break
	if context == "":
		if hand_carry and held_body:
			context = "putdown"
			context_target = held_body
		else:
			var sp := _storable_in_view()
			if sp:
				if tether_owned():
					if held_count() < orbit_cap:
						context = "orbit"
						context_target = sp
				elif held_body == null:
					context = "pickup"
					context_target = sp
	var use := want_use or Input.is_action_just_pressed("use")
	want_use = false
	if use and context == "" and G.story and G.story.busy:
		G.story.skip_line()
		return
	if not use or context == "":
		return
	var what := context
	var target = context_target
	# the target may be consumed below: don't keep pointing at it
	context = ""
	context_target = null
	match what:
		"interact":
			if is_instance_valid(target):
				target.interact()
		"helix":
			if G.hud:
				G.hud.open_helix(target)
		"orbit":
			if is_instance_valid(target) and orbit_add(target):
				_picked("%s  -  ORBIT %d/%d" % [item_name(target), held_count(), orbit_cap], "pickup")
		"pickup":
			if is_instance_valid(target):
				_take(target, false)
		"putdown":
			_release_held(false)
		"swap":
			if is_instance_valid(target):
				swap_gun(target.kind)
				target.queue_free()


# ------------------------------------------------------------- the Helix ----

func has_mut(id: String) -> bool:
	return mutations.has(id)


func mutation_count() -> int:
	var n := 0
	for k in mutations:
		n += int(mutations[k])
	return n


func apply_mutation(id: String) -> void:
	mutations[id] = int(mutations.get(id, 0)) + 1
	_apply_stats()
	G.sfx.play("checkpoint", null, -2.0, 0.0)
	G.vibrate(60)
	if G.hud:
		G.hud.flash_white(0.25)
		G.hud.message("MUTATION: " + str(Mutations.DEFS[id].name))


func _apply_stats() -> void:
	orbit_cap = BASE_ORBIT + int(mutations.get("storage", 0))
	max_armor = 150.0 if has_mut("chitin") else 100.0


func capture_state() -> Dictionary:
	# the orbit is saved as object kinds + state, and rebuilt on respawn
	var held: Array = []
	for b in ([held_body] if held_body and not hand_carry else []) + orbit:
		if is_instance_valid(b) and b is Prop:
			held.append((b as Prop).kind + (b as Prop).store_tag())
	return {"health": health, "armor": armor, "weapons": weapons.duplicate(true), "cur": cur,
		"grenades": grenades, "orbit": held, "genes": genes, "secondary": secondary,

		"mutations": mutations.duplicate()}


## What you take into the next level: guns, gear, genes and mutations. The
## job tools (cutter, detonator) and whatever the tether holds stay behind.
func carry_state() -> Dictionary:
	var s := capture_state()
	s.orbit = []
	s.cur = "tether"
	for k in TOOLS:
		s.weapons[k].owned = false
	if not GUNS.has(s.secondary):
		s.secondary = "pistol"
		s.weapons["pistol"] = {"owned": true, "mag": 15, "reserve": 45}
	return s


func restore_state(s: Dictionary) -> void:
	weapons = (s.weapons as Dictionary).duplicate(true)
	secondary = str(s.get("secondary", "pistol"))

	mutations = (s.mutations as Dictionary).duplicate()
	genes = s.genes
	grenades = s.grenades
	cur = s.cur
	health = maxf(float(s.health), 60.0)
	armor = s.armor
	second_heart_used = false
	_apply_stats()
	_show_weapon()
	_restore_orbit.call_deferred(s.get("orbit", []))


func _restore_orbit(entries: Array) -> void:
	var k := 0
	for e in entries:
		var kind: String = str(e).get_slice("|", 0)
		if not Prop.KINDS.has(kind):
			continue
		var pr := Prop.new()
		get_parent().add_child(pr)
		pr.setup(kind, global_position + Vector3(0, 1.2, 0))
		pr.global_position = global_position + Vector3(cos(k) * 0.9, 1.2, sin(k) * 0.9)
		pr.load_tag(str(e).substr(kind.length()))
		orbit_add(pr, true)
		k += 1


func _abilities(dt: float) -> void:
	var rdt := dt / Engine.time_scale
	for k in ability_cd:
		ability_cd[k] = maxf(0.0, float(ability_cd[k]) - rdt)
	calm_t += rdt
	if has_mut("regen") and calm_t > 4.0 and health < 60.0:
		health = minf(60.0, health + 6.0 * rdt)
	var req := want_ability
	want_ability = ""
	for id in ["graft", "lance", "slow", "barrage", "repulse"]:
		if Input.is_action_just_pressed("ability_" + id):
			req = id
	if req == "" or not has_mut(req):
		return
	if float(ability_cd[req]) > 0.0:
		G.sfx.play("tether_dry", null, -8.0)
		return
	match req:
		"graft":
			_graft()
		"lance":
			lance_armed = not lance_armed
			if lance_armed:
				G.sfx.play("tether_grab", null, -2.0, 0.0)
				if G.hud:
					G.hud.message("LANCE ARMED  -  FIRE TO RELEASE")
			else:
				G.sfx.play("tether_drop", null, -6.0, 0.0)
		"slow":
			ability_cd.slow = SLOW_CD
			G.main.start_slowmo(SLOW_SECS)
		"barrage":
			_barrage()
		"repulse":
			_repulse()


## Barrage: fire everything the tether holds, one after another.
func _barrage() -> void:
	if not tether_owned() or held_count() == 0:
		G.sfx.play("tether_dry", null, -6.0)
		if G.hud:
			G.hud.message("NOTHING IN ORBIT")
		return
	ability_cd.barrage = BARRAGE_CD
	barrage_q = ([held_body] if held_body and not hand_carry else []) + orbit.duplicate()
	barrage_t = 0.0
	G.sfx.play("slowmo_in", null, -8.0, 0.1)


## Repulse: a kinetic shockwave that throws everything around you away.
func _repulse() -> void:
	ability_cd.repulse = REPULSE_CD
	var o := global_position + Vector3(0, 1.0, 0)
	var rad := 7.5
	for n in get_tree().get_nodes_in_group("physics"):
		var rb := n as RigidBody3D
		if rb == null or rb == held_body or orbit.has(rb) or not is_instance_valid(rb):
			continue
		var to := rb.global_position - o
		var d := to.length()
		if d > rad or d < 0.01 or rb.freeze:
			continue
		var k := 1.0 - d / rad
		rb.sleeping = false
		rb.apply_central_impulse((to / d + Vector3(0, 0.35, 0)).normalized() * minf(rb.mass, 60.0) * 16.0 * k)
		if rb is Prop:
			(rb as Prop).trail_t = 0.5
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			var to: Vector3 = e.global_position + Vector3(0, 1.0, 0) - o
			var d := to.length()
			if d < rad:
				var k := 1.0 - d / rad
				var dir := to / maxf(d, 0.01)
				e.velocity += Vector3(dir.x, 0, dir.z).normalized() * 16.0 * k + Vector3(0, 4.0 * k, 0)
				e.take_damage(12.0 + 30.0 * k, e.global_position + Vector3(0, 1.1, 0), dir)
	for i in 24:
		var a := TAU * i / 24.0
		G.fx.sparks(o + Vector3(cos(a), -0.6, sin(a)) * 1.2, Vector3(cos(a), 0.2, sin(a)), 2)
	G.fx.light(o, Color(0.45, 1.0, 0.9), 6.0, 10.0, 0.4)
	G.sfx.play("explode", null, -6.0, 0.2)
	G.sfx.play("tether_punt", null, 2.0, 0.0)
	shake = minf(1.0, shake + 0.5)
	punch += 0.06
	fov_kick = 8.0
	G.vibrate(90)
	G.main.noise(global_position, 20.0)


## Kinetic Graft: tap to grab what you look at, tap again to launch it.
func _graft() -> void:
	ability_cd.graft = 0.3
	var fwd := -cam.global_transform.basis.z
	kick = 0.6
	if held_body and not hand_carry:
		_release_held(true)
		return
	var b := _tether_find(TETHER_GRAB_RANGE)
	if b == null:
		G.sfx.play("tether_dry", null, -6.0)
	elif b.mass > TETHER_MAX_MASS:
		b.sleeping = false
		b.apply_central_impulse(fwd * b.mass * 6.0)
		G.sfx.play("tether_punt", null, -4.0, 0.05)
	elif held_count() >= orbit_cap:
		G.sfx.play("tether_dry", null, -6.0)
		if G.hud:
			G.hud.message("ORBIT FULL")
	else:
		_take(b, true)


## Ocular Lance: one enormous piercing beam.
func _lance() -> void:
	ability_cd.lance = LANCE_CD
	var space := get_world_3d().direct_space_state
	var o := cam.global_position
	var dir := -cam.global_transform.basis.z
	var end := o + dir * 150.0
	var exclude: Array[RID] = []
	for i in 6:
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 150.0, G.L_WORLD | G.L_ENEMY | G.L_OOZE | G.L_PROP | G.L_DEBRIS, exclude)
		var r := space.intersect_ray(q)
		if r.is_empty():
			break
		var col = r.collider
		if col is Enemy:
			col.take_damage(200.0, r.position, dir)
			G.fx.blood(r.position, dir, col.kind == "husk")
			if G.hud:
				G.hud.hitmarker(not col.alive, false)
			exclude.append((col as CollisionObject3D).get_rid())
		elif col != null and col.has_method("take_damage") and not (col is Door) and not (col is Spawner):
			col.take_damage(90.0, r.position, dir)
			exclude.append((col as CollisionObject3D).get_rid())
		else:
			if col != null and col.has_method("take_damage"):
				col.take_damage(40.0, r.position, dir)
			end = r.position
			G.fx.decal(r.position, r.normal)
			G.fx.sparks(r.position, r.normal, 12)
			break
	G.fx.beam(cam.global_position - cam.global_transform.basis.y * 0.12, end, Color(0.55, 1.0, 0.9), 0.09, 0.25)
	G.sfx.play("lance", null, 0.0, 0.03)
	shake = minf(1.0, shake + 0.45)
	punch += 0.08
	G.vibrate(70)
	G.main.noise(global_position, 15.0 if has_mut("pheromone") else 30.0)


func _picked(text: String, snd: String) -> void:
	G.sfx.play(snd, null, -2.0, 0.02)
	if G.hud:
		G.hud.message(text)


func toggle_flashlight() -> void:
	flashlight.visible = not flashlight.visible
	G.sfx.play("click", null, -4.0, 0.05)


## Hold crouch to duck; you only stand back up when there's headroom.
func _update_crouch(dt: float) -> void:
	var want := Input.is_action_pressed("crouch") or touch_crouch
	# crouch while running: slide
	if want and not crouch_was and sprinting and is_on_floor() and slide_cd <= 0.0 \
			and Vector2(velocity.x, velocity.z).length() * Engine.time_scale > 5.0:
		_start_slide()
	crouch_was = want
	if slide_t > 0.0 and slide_t > SLIDE_T - 0.4:
		want = true   # (a tap still gives a short slide)
	elif not want:
		slide_t = 0.0
	if want and not crouching:
		crouching = true
		_set_height(CROUCH_H)
	elif not want and crouching and _can_stand():
		crouching = false
		_set_height(STAND_H)
	var eye := EYE_CROUCH if crouching else EYE_STAND
	head.position.y = move_toward(head.position.y, eye, dt * 5.0)


func _set_height(hh: float) -> void:
	var cap := body_shape.shape as CapsuleShape3D
	cap.height = hh
	body_shape.position.y = hh * 0.5


func _can_stand() -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = STAND_H - 0.05
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), global_position + Vector3(0, STAND_H * 0.5 + 0.04, 0))
	q.collision_mask = G.L_WORLD | G.L_PROP
	q.exclude = [get_rid()]
	if held_body and is_instance_valid(held_body):
		q.exclude = [get_rid(), held_body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
