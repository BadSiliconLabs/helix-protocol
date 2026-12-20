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
	"tether": {"name": "KINETIC TETHER", "dmg": 0.0, "rate": 0.55, "mag": -1, "max": 0,
		"spread": 0.0, "pellets": 0, "reload": 0.0, "kick": 0.05, "snd": "tether_punt"},
}
const ORDER := ["pistol", "smg", "shotgun", "tether"]
const TETHER_GRAB_RANGE := 12.0
const TETHER_PUNT_RANGE := 7.0
const TETHER_MAX_MASS := 90.0
const AMMO_GIVE := {"pistol": 15, "smg": 36, "shotgun": 6}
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
var fire_cd := 0.0
var reloading := 0.0
var switch_t := 0.0
var punch := 0.0
var kick := 0.0
var shake := 0.0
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
const EYE_STAND := 1.62
const EYE_CROUCH := 0.95
var body_shape: CollisionShape3D
var crouching := false
var touch_crouch := false
var wheel_dir := 0
const WHEEL_SLOTS := 4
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
const BASE_SLOTS := 4
## small physics objects that fit in the inventory
const STORABLE := {"can": "PAINT CAN", "block": "CINDER BLOCK", "pipe": "PIPE", "cardboard": "BOX", "saw": "SAWBLADE"}
const WEAPON_KINDS := ["pistol", "smg", "shotgun", "tether"]
const SHORT := {"pistol": "P-9", "smg": "SMG", "shotgun": "BREACHER", "tether": "TETHER"}
const LANCE_CD := 8.0
const SLOW_CD := 25.0
const SLOW_SECS := 7.0
var slots := BASE_SLOTS
## extra slots granted outside the Helix (the sandbox loadout)
var bonus_slots := 0
var inv: Array = ["pistol"]
var genes := 0
var mutations := {}
var ability_cd := {"graft": 0.0, "lance": 0.0, "slow": 0.0}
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
var item_out := -1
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
		weapons[k] = {"owned": k == "pistol", "mag": 15 if k == "pistol" else 0, "reserve": 45 if k == "pistol" else 0}
	inv = ["pistol"]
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
	var x := side
	_vp(h, Vector3(0.03, 0.088, 0.088), Vector3(0.031 * x, 0.0, 0.004), GLOVE, Vector3.ZERO, false, "fabric")
	_vp(h, Vector3(0.07, 0.078, 0.03), Vector3(-0.004 * x, -0.004, -0.04), GLOVE, Vector3.ZERO, false, "fabric")
	_vp(h, Vector3(0.022, 0.072, 0.036), Vector3(-0.031 * x, -0.004, -0.022), GLOVE, Vector3.ZERO, false, "fabric")
	# knuckle ridges
	for k in 3:
		_vp(h, Vector3(0.074, 0.008, 0.033), Vector3(-0.004 * x, 0.026 - k * 0.025, -0.043), GLOVE * 0.78, Vector3.ZERO, false, "fabric")
	_vp(h, Vector3(0.022, 0.024, 0.062), Vector3(-0.024 * x, 0.046, -0.016), GLOVE, Vector3(0, 0.25 * x, 0), false, "fabric")
	_vp(h, Vector3(0.068, 0.07, 0.06), Vector3(0.026 * x, -0.03, 0.062), GLOVE * 0.92, Vector3.ZERO, false, "fabric")
	var arm := Node3D.new()
	arm.position = Vector3(0.03 * x, -0.045, 0.08)
	# right forearm runs back-right; the left one swings out to the left so
	# the two arms never cross
	# (+yaw swings the forearm, which runs along +Z, toward +X = right)
	arm.rotation = Vector3(0.5 - tilt, 0.3 if x > 0.0 else -0.95, 0)
	h.add_child(arm)
	_vp(arm, Vector3(0.088, 0.088, 0.065), Vector3(0, 0, 0.02), CUFF, Vector3.ZERO, false, "armor")
	_vp(arm, Vector3(0.094, 0.094, 0.46), Vector3(0, 0, 0.27), SLEEVE, Vector3.ZERO, false, "fabric")
	_vp(arm, Vector3(0.1, 0.05, 0.12), Vector3(0, 0.03, 0.2), CUFF * 0.9, Vector3.ZERO, false, "armor")
	return h


## Support hand cupping a horizontal handguard/pump from below.
func _vm_under_hand(parent: Node3D, pos: Vector3) -> Node3D:
	var h := Node3D.new()
	h.position = pos
	parent.add_child(h)
	_vp(h, Vector3(0.078, 0.026, 0.1), Vector3(0, -0.034, 0), GLOVE, Vector3.ZERO, false, "fabric")
	_vp(h, Vector3(0.022, 0.05, 0.094), Vector3(-0.045, -0.008, 0), GLOVE, Vector3.ZERO, false, "fabric")
	for k in 3:
		_vp(h, Vector3(0.026, 0.008, 0.096), Vector3(-0.046, 0.018 - k * 0.016, 0), GLOVE * 0.78, Vector3.ZERO, false, "fabric")
	_vp(h, Vector3(0.02, 0.032, 0.075), Vector3(0.042, -0.008, -0.005), GLOVE, Vector3.ZERO, false, "fabric")
	_vp(h, Vector3(0.07, 0.066, 0.06), Vector3(-0.022, -0.05, 0.06), GLOVE * 0.92, Vector3.ZERO, false, "fabric")
	var arm := Node3D.new()
	arm.position = Vector3(-0.03, -0.065, 0.08)
	arm.rotation = Vector3(0.3, -1.0, 0)
	h.add_child(arm)
	_vp(arm, Vector3(0.088, 0.088, 0.065), Vector3(0, 0, 0.02), CUFF, Vector3.ZERO, false, "armor")
	_vp(arm, Vector3(0.094, 0.094, 0.5), Vector3(0, 0, 0.29), SLEEVE, Vector3.ZERO, false, "fabric")
	_vp(arm, Vector3(0.1, 0.05, 0.12), Vector3(0, 0.03, 0.2), CUFF * 0.9, Vector3.ZERO, false, "armor")
	return h


## Each gun is built in "grip space": origin in the firing hand, -Z forward.
func _build_vm() -> void:
	var dark := Color(0.27, 0.28, 0.3)
	var steel := Color(0.6, 0.63, 0.67)
	var poly := Color(0.24, 0.25, 0.24)
	var wood := Color(0.78, 0.5, 0.28)
	var brass := Color(1.0, 0.78, 0.35)
	var red := Color(0.78, 0.18, 0.13)
	var black := Color(0.1, 0.1, 0.11)

	# ---- P-9 sidearm: polymer frame, steel slide that kicks back
	var g := Node3D.new()
	vm.add_child(g)
	vm_guns["pistol"] = g
	g.position = Vector3(-0.025, 0.0, 0.0)
	g.rotation = Vector3(-0.02, 0.07, 0)
	_vp(g, Vector3(0.03, 0.105, 0.046), Vector3(0, -0.012, 0.004), poly, Vector3(0.25, 0, 0), false, "fabric")
	_vp(g, Vector3(0.032, 0.012, 0.05), Vector3(0, -0.066, 0.02), dark)
	_vp(g, Vector3(0.03, 0.032, 0.17), Vector3(0, 0.05, -0.05), poly, Vector3.ZERO, false, "fabric")
	_vp(g, Vector3(0.012, 0.008, 0.052), Vector3(0, 0.024, -0.07), poly)
	_vp(g, Vector3(0.012, 0.03, 0.008), Vector3(0, 0.036, -0.095), poly)
	_vp(g, Vector3(0.006, 0.022, 0.008), Vector3(0, 0.04, -0.062), dark)
	_vp(g, Vector3(0.018, 0.018, 0.014), Vector3(0, 0.074, -0.152), black)
	var slide := Node3D.new()
	slide.position = Vector3(0, 0.078, -0.05)
	g.add_child(slide)
	vm_parts["slide"] = slide
	_vp(slide, Vector3(0.034, 0.034, 0.19), Vector3.ZERO, steel)
	for k in 4:
		_vp(slide, Vector3(0.036, 0.024, 0.005), Vector3(0, 0, 0.06 + k * 0.009), dark)
	_vp(slide, Vector3(0.004, 0.012, 0.042), Vector3(0.017, 0.008, -0.01), black)
	_vp(slide, Vector3(0.006, 0.01, 0.008), Vector3(0, 0.021, -0.088), dark)
	_vp(slide, Vector3(0.026, 0.01, 0.008), Vector3(0, 0.021, 0.086), dark)
	_vp(slide, Vector3(0.004, 0.004, 0.004), Vector3(0, 0.027, -0.088), Color(0.5, 1.2, 0.9), Vector3.ZERO, true)
	_vm_grip_hand(g, Vector3.ZERO, 1.0)
	muzzles["pistol"] = Vector3(0, 0.078, -0.165)

	# ---- Kestrel SMG: upper receiver, shroud, curved mag, wire stock, foregrip
	g = Node3D.new()
	vm.add_child(g)
	vm_guns["smg"] = g
	g.rotation = Vector3(-0.02, 0.06, 0)
	_vp(g, Vector3(0.032, 0.1, 0.045), Vector3(0, -0.012, 0.005), poly, Vector3(0.22, 0, 0), false, "fabric")
	_vp(g, Vector3(0.044, 0.045, 0.21), Vector3(0, 0.055, -0.05), dark)
	_vp(g, Vector3(0.05, 0.056, 0.27), Vector3(0, 0.1, -0.065), steel)
	_vp(g, Vector3(0.004, 0.02, 0.05), Vector3(0.026, 0.1, -0.04), black)
	_vp(g, Vector3(0.022, 0.012, 0.23), Vector3(0, 0.134, -0.065), dark)
	for k in 6:
		_vp(g, Vector3(0.024, 0.005, 0.006), Vector3(0, 0.142, -0.16 + k * 0.035), black)
	_vp(g, Vector3(0.03, 0.024, 0.022), Vector3(0, 0.15, 0.04), dark)
	_vp(g, Vector3(0.01, 0.03, 0.01), Vector3(0, 0.15, -0.19), dark)
	_vp(g, Vector3(0.042, 0.042, 0.15), Vector3(0, 0.092, -0.26), dark)
	for k in 3:
		_vp(g, Vector3(0.044, 0.012, 0.018), Vector3(0, 0.1, -0.22 - k * 0.035), black)
	_vp(g, Vector3(0.032, 0.032, 0.13), Vector3(0, 0.092, -0.39), black)
	_vp(g, Vector3(0.028, 0.08, 0.048), Vector3(0, 0.0, -0.12), dark, Vector3(-0.15, 0, 0))
	_vp(g, Vector3(0.028, 0.07, 0.046), Vector3(0, -0.07, -0.135), dark, Vector3(-0.35, 0, 0))
	_vp(g, Vector3(0.03, 0.09, 0.036), Vector3(0, 0.02, -0.28), poly, Vector3(0.1, 0, 0), false, "fabric")
	for sx in [-0.018, 0.018]:
		_vp(g, Vector3(0.008, 0.01, 0.2), Vector3(sx, 0.085, 0.16), dark)
	_vp(g, Vector3(0.046, 0.075, 0.014), Vector3(0, 0.07, 0.265), dark)
	_vp(g, Vector3(0.022, 0.012, 0.02), Vector3(-0.03, 0.112, 0.0), dark)
	_vm_grip_hand(g, Vector3.ZERO, 1.0, 0.22)
	_vm_grip_hand(g, Vector3(0, 0.02, -0.28), -1.0, 0.1)
	muzzles["smg"] = Vector3(0, 0.092, -0.46)

	# ---- Breacher pump shotgun: hand on the stock wrist, other on the pump
	g = Node3D.new()
	vm.add_child(g)
	vm_guns["shotgun"] = g
	g.position = Vector3(0.01, -0.01, 0.02)
	g.rotation = Vector3(-0.03, 0.05, 0)
	_vp(g, Vector3(0.052, 0.072, 0.2), Vector3(0, 0.072, -0.07), steel)
	_vp(g, Vector3(0.004, 0.024, 0.06), Vector3(0.027, 0.08, -0.06), black)
	_vp(g, Vector3(0.042, 0.065, 0.13), Vector3(0, 0.025, 0.06), wood, Vector3(0.3, 0, 0), false, "desk")
	_vp(g, Vector3(0.05, 0.095, 0.26), Vector3(0, -0.01, 0.24), wood, Vector3(0.14, 0, 0), false, "desk")
	_vp(g, Vector3(0.054, 0.104, 0.022), Vector3(0, -0.03, 0.375), black, Vector3(0.14, 0, 0))
	_vp(g, Vector3(0.012, 0.008, 0.06), Vector3(0, 0.026, -0.045), dark)
	_vp(g, Vector3(0.007, 0.022, 0.008), Vector3(0, 0.04, -0.04), dark)
	for k in 4:
		_vp(g, Vector3(0.012, 0.022, 0.044), Vector3(-0.033, 0.075, -0.13 + k * 0.03), red, Vector3(0.5 * PI, 0, 0), false, "fabric")
		_vp(g, Vector3(0.013, 0.024, 0.01), Vector3(-0.033, 0.075, -0.108 + k * 0.03), brass, Vector3(0.5 * PI, 0, 0))
	_vp(g, Vector3(0.034, 0.034, 0.52), Vector3(0, 0.106, -0.42), dark)
	_vp(g, Vector3(0.03, 0.03, 0.44), Vector3(0, 0.068, -0.38), dark)
	_vp(g, Vector3(0.042, 0.072, 0.022), Vector3(0, 0.088, -0.63), dark)
	_vp(g, Vector3(0.008, 0.008, 0.008), Vector3(0, 0.127, -0.66), brass)
	var pump := Node3D.new()
	pump.position = Vector3(0, 0.068, -0.37)
	g.add_child(pump)
	vm_parts["pump"] = pump
	_vp(pump, Vector3(0.058, 0.052, 0.17), Vector3.ZERO, wood, Vector3.ZERO, false, "desk")
	for k in 5:
		_vp(pump, Vector3(0.06, 0.054, 0.008), Vector3(0, 0, -0.06 + k * 0.03), wood * 0.6, Vector3.ZERO, false, "desk")
	_vm_under_hand(pump, Vector3(0, -0.005, 0.01))
	_vm_grip_hand(g, Vector3(0, 0.02, 0.06), 1.0, 0.35)
	muzzles["shotgun"] = Vector3(0, 0.106, -0.66)

	# ---- Kinetic Tether: the v1 emitter model, re-seated in the new hand
	g = Node3D.new()
	vm.add_child(g)
	vm_guns["tether"] = g
	g.rotation = Vector3(-0.02, 0.06, 0)
	var tg := Node3D.new()
	tg.scale = Vector3.ONE * 0.62
	tg.position = Vector3(0, 0.075, -0.08) * 0.62
	g.add_child(tg)
	var coil := Color(0.3, 0.85, 0.75)
	_vp(tg, Vector3(0.05, 0.12, 0.07), Vector3(0, -0.08, 0.06), poly, Vector3(0.25, 0, 0), false, "fabric")
	_vp(tg, Vector3(0.13, 0.12, 0.28), Vector3(0, 0.02, -0.04), Color(0.72, 0.76, 0.8), Vector3.ZERO, false, "armor")
	_vp(tg, Vector3(0.09, 0.05, 0.22), Vector3(0, 0.1, -0.02), dark)
	_vp(tg, Vector3(0.03, 0.02, 0.14), Vector3(0.066, 0.03, -0.03), Color(0.4, 1.1, 0.95), Vector3.ZERO, true)
	_vp(tg, Vector3(0.06, 0.06, 0.12), Vector3(0, 0.02, -0.22), dark)
	_vp(tg, Vector3(0.02, 0.02, 0.2), Vector3(-0.05, -0.04, 0.05), Color(0.15, 0.15, 0.16), Vector3(0.3, 0, 0))
	for rz in [-0.21, -0.28]:
		_vp(tg, Vector3(0.18, 0.022, 0.022), Vector3(0, 0.105, rz), coil, Vector3.ZERO, true)
		_vp(tg, Vector3(0.18, 0.022, 0.022), Vector3(0, -0.065, rz), coil, Vector3.ZERO, true)
		_vp(tg, Vector3(0.022, 0.17, 0.022), Vector3(0.08, 0.02, rz), coil, Vector3.ZERO, true)
		_vp(tg, Vector3(0.022, 0.17, 0.022), Vector3(-0.08, 0.02, rz), coil, Vector3.ZERO, true)
	_vp(tg, Vector3(0.035, 0.035, 0.035), Vector3(0, 0.02, -0.3), Color(0.6, 1.2, 1.1), Vector3.ZERO, true)
	# side handle for the support hand
	_vp(tg, Vector3(0.03, 0.12, 0.04), Vector3(-0.1, -0.02, -0.12), poly, Vector3(0.15, 0, 0), false, "fabric")
	_vm_grip_hand(g, Vector3.ZERO, 1.0)
	_vm_grip_hand(g, Vector3(-0.062, 0.062, -0.155), -1.0, 0.15)
	muzzles["tether"] = Vector3(0, 0.087, -0.27)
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
	if assist_target != null and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		d *= 1.0 - 0.5 * float(G.settings.assist)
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

	var inp := (Input.get_vector("move_left", "move_right", "move_forward", "move_back") + touch_move).limit_length(1.0)
	_update_crouch(dt)
	var sprint := (Input.is_action_pressed("sprint") or touch_move.length() > 0.92) and not crouching
	sprinting = sprint
	rotation.y = yaw
	var wish := global_transform.basis * Vector3(inp.x, 0, inp.y)
	wish.y = 0.0
	# (Reflex Overclock slows the world, not you)
	var tc := 1.0 / Engine.time_scale
	var sprint_speed := 9.5 if has_mut("adrenal") else 7.0
	var wish_speed := wish.length() * (sprint_speed if sprint else (2.3 if crouching else 4.6)) * tc
	var jump_v := 7.6 if has_mut("high_jump") else 5.2
	var wish_dir := wish.normalized() if wish.length() > 0.01 else Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z)
	var jump := want_jump or Input.is_action_just_pressed("jump")
	want_jump = false
	if is_on_floor():
		if was_air:
			was_air = false
			G.sfx.play("step", null, -2.0, 0.1)
		var sp := hv.length()
		if sp > 0.0:
			var drop := maxf(sp, 2.0) * 7.0 * dt
			hv *= maxf(sp - drop, 0.0) / sp
		hv = _accel(hv, wish_dir, wish_speed, 11.0, dt)
		air_jumps = 1 if has_mut("double_jump") else 0
		if jump:
			velocity.y = jump_v
			G.sfx.play("step", null, -4.0, 0.2)
		var spd := hv.length()
		if spd > 1.0 and not crouching:
			step_acc += spd * dt
			if step_acc > (2.6 if sprint else 2.2):
				step_acc = 0.0
				G.sfx.play("step", null, -9.0, 0.15)
	else:
		was_air = true
		hv = _accel(hv, wish_dir, minf(wish_speed, 1.4 * tc), 30.0, dt)
		if jump and air_jumps > 0:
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

	var cc: Vector2i = G.level.world_to_cell(global_position)
	if not exit_done and G.level.ch(cc.x, cc.y) == "X":
		exit_done = true
		G.main.level_complete()
		return
	G.main.check_checkpoint(cc)
	_update_assist(dt)
	_context()
	_abilities(dt)
	_weapons(dt)
	_update_held(dt)


## Touch aim assist: find an enemy near the crosshair. Look input is slowed
## over it (friction) and the view is nudged toward it while firing/moving.
func _update_assist(dt: float) -> void:
	assist_target = null
	var s: float = G.settings.assist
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
	assist_target = best_e
	if touch_fire or touch_move.length() > 0.1:
		var to := best_p - o
		var rate := 1.8 * s * dt
		yaw += clampf(wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI), -rate, rate)
		pitch += clampf(atan2(to.y, Vector2(to.x, to.z).length()) - pitch, -rate, rate)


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
		wheel_dir = 1
	if Input.is_action_just_pressed("prev_weapon"):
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
	for i in 8:
		if Input.is_action_just_pressed("slot%d" % (i + 1)):
			equip_slot(i)
	if wheel_dir != 0:
		# the wheel / Q only step through the first WHEEL_SLOTS slots;
		# the rest are reached with their number keys
		_cycle(wheel_dir, WHEEL_SLOTS)
		wheel_dir = 0
	if want_switch:
		want_switch = false
		_cycle()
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
	# holding something (however you picked it up): FIRE releases it, the
	# tether's GRAB button sets it down; guns don't fire while your hands are full
	if held_body:
		var grab_pressed := want_reload or Input.is_action_just_pressed("grab")
		want_reload = false
		if grab_pressed and cur == "tether":
			_release_held(false)
		elif firing:
			_release_held(can_launch())
		return
	if cur == "tether":
		if Input.is_action_just_pressed("grab"):
			want_reload = true
		_tether(firing)
		return
	var w: Dictionary = weapons[cur]
	var d: Dictionary = WDEF[cur]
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
	G.main.noise(global_position, 10.0 if has_mut("pheromone") else 20.0)
	var space := get_world_3d().direct_space_state
	var o := cam.global_position
	var b := cam.global_transform.basis
	var mv := Vector2(velocity.x, velocity.z).length()
	var spread: float = float(d.spread) * (1.0 + mv * 0.08) * (1.0 if is_on_floor() else 1.6)
	var hit_any := false
	var head_any := false
	var kill_any := false
	for i in int(d.pellets):
		var ang := randf() * TAU
		var rr := sqrt(randf()) * spread
		var dir := (-b.z + b.x * cos(ang) * rr + b.y * sin(ang) * rr).normalized()
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 150.0, G.L_WORLD | G.L_ENEMY | G.L_PROP | G.L_DEBRIS)
		var r := space.intersect_ray(q)
		if r.is_empty():
			continue
		var col = r.collider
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
			G.fx.sparks(r.position, r.normal, 4)
			if i == 0:
				G.sfx.play("impact", r.position, -6.0, 0.2)
	if hit_any:
		G.sfx.play("headshot" if head_any else "hit", null, -4.0 if head_any else -10.0, 0.05)
		if G.hud:
			G.hud.hitmarker(kill_any, head_any)
	if cur == "shotgun":
		G.vibrate(30)
	elif cur == "pistol" or cur == "smg":
		var cb := cam.global_transform.basis
		var port := vm.transform * ((vm_guns[cur] as Node3D).transform * Vector3(0.03, 0.09, -0.04))
		G.fx.shell(cam.global_transform * _vm_view(port),
			cb.x * randf_range(1.6, 2.4) + cb.y * randf_range(1.2, 2.0) + velocity * 0.8)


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


## Step to the next (dir 1) or previous (dir -1) filled slot among the
## first `limit` slots (0 = all of them).
func _cycle(dir := 1, limit := 0) -> void:
	var n := inv.size() if limit <= 0 else mini(limit, inv.size())
	if n <= 0:
		return
	var i := item_out if item_out >= 0 else inv.find(cur)
	if i < 0 or i >= n:
		i = -1 if dir > 0 else n
	equip_slot(posmod(i + dir, n))


func is_obj(entry: String) -> bool:
	return entry.begins_with("obj:")


func slot_name(entry: String) -> String:
	return STORABLE.get(obj_kind(entry), "?") if is_obj(entry) else str(SHORT[entry])


## "obj:can|ff2010|0.85" -> "can" (the rest is the object's saved state)
func obj_kind(entry: String) -> String:
	return entry.substr(4).get_slice("|", 0)


## Make a prop for an inventory object entry, with its saved state restored.
func _prop_from_entry(entry: String, at: Vector3) -> Prop:
	var kind := obj_kind(entry)
	var pr := Prop.new()
	get_parent().add_child(pr)
	pr.setup(kind, at)
	pr.load_tag(entry.substr(4 + kind.length()))
	return pr


## Put the thing in inventory slot j in your hands.
func equip_slot(j: int) -> void:
	if j < 0 or j >= inv.size():
		return
	var e: String = inv[j]
	if is_obj(e):
		_equip_item(j)
		return
	if item_out >= 0:
		_stow()
	if e != cur:
		_select(e)


func _equip_item(j: int) -> void:
	if j == item_out:
		return
	_empty_hands()
	# with the tether owned, objects come out held by the tether, ready to launch
	var powered: bool = weapons.tether.owned
	if powered and cur != "tether":
		cur = "tether"
		switch_t = 0.3
		reloading = 0.0
		G.sfx.play("switch", null, -6.0)
		_show_weapon()
	var pr := _prop_from_entry(inv[j], global_position)
	pr.global_position = cam.global_position - cam.global_transform.basis.z * 0.9 - cam.global_transform.basis.y * 0.2
	_take(pr, powered)
	if powered:
		hum.play()
	item_out = j


func can_launch() -> bool:
	return cur == "tether" or has_mut("graft")


func is_small(b) -> bool:
	return b is Prop and STORABLE.has((b as Prop).kind)


## Every way of picking something up ends here (by hand, tether or graft):
## one held state, one hold point, the same STORE / PUT AWAY / set-down.
func _take(b: RigidBody3D, powered: bool) -> void:
	_empty_hands()
	_grab(b)
	if not powered:
		hum.stop()
	hand_carry = true
	item_prop = b
	lance_armed = false
	_refresh_vm()


## Guns hide while your hands are full, unless the tether is doing the holding.
func _refresh_vm() -> void:
	if vm:
		var was := vm.visible
		vm.visible = alive and (held_body == null or cur == "tether")
		if vm.visible and not was:
			switch_t = maxf(switch_t, 0.25)
			_show_weapon()


## Put an inventory object back in its slot (it stays in the inventory).
func _stow() -> void:
	if item_out < 0:
		return
	var pr := held_body
	var j := item_out
	item_out = -1
	_drop(true)
	if is_instance_valid(pr):
		# its slot remembers how it is now (a can that leaked has less paint)
		if pr is Prop and j < inv.size():
			inv[j] = "obj:" + (pr as Prop).kind + (pr as Prop).store_tag()
		pr.queue_free()


## Hands free: stow inventory objects, set anything else down.
func _empty_hands() -> void:
	if item_out >= 0:
		_stow()
	elif held_body:
		_release_held(false)


## Let go of the held object. It's launched if you can (tether in hand or the
## graft), otherwise just set down in front of you.
func _release_held(launch: bool) -> void:
	var pr := held_body
	var j := item_out
	item_out = -1
	_drop(true)
	if j >= 0 and j < inv.size():
		inv.remove_at(j)
	fire_latch = true
	var fwd := -cam.global_transform.basis.z
	if not is_instance_valid(pr):
		return
	if launch:
		# fly from where it's held toward whatever the crosshair is on
		var o := cam.global_position
		var ex: Array[RID] = [pr.get_rid()]
		var q := PhysicsRayQueryParameters3D.create(o, o + fwd * 60.0, G.L_WORLD | G.L_ENEMY | G.L_PROP | G.L_DEBRIS, ex)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		var aim: Vector3 = r.position if not r.is_empty() else o + fwd * 60.0
		if aim.distance_to(pr.global_position) > 1.0:
			fwd = (aim - pr.global_position).normalized()
		kick = 1.0
		punch += 0.04
		if pr is Prop and (pr as Prop).is_saw:
			(pr as Prop).launch_saw(fwd, 26.0, cam.global_transform.basis.y)
		elif pr is Prop and (pr as Prop).kind == "pipe":
			(pr as Prop).launch_spear(fwd, 30.0)
		else:
			pr.apply_central_impulse(fwd * pr.mass * 24.0 * minf(1.0, 60.0 / pr.mass))
		G.sfx.play("tether_punt", null, -2.0, 0.05)
		G.vibrate(25)
		G.main.noise(global_position, 12.0)
		fire_cd = WDEF.tether.rate
	else:
		# inertia is kept: it carries on with the motion it had in your hands
		# (walking, turning), capped so a flick can't stand in for a launch
		pr.linear_velocity = pr.linear_velocity.limit_length(DROP_MAX_SPEED)
		if pr is Prop and (pr as Prop).is_saw:
			pr.angular_velocity = pr.global_transform.basis.y * 14.0
		G.sfx.play("tether_drop", null, -12.0, 0.1)
		if not can_launch() and not launch_hint_shown and G.hud:
			launch_hint_shown = true
			G.hud.message("SET DOWN  -  LAUNCHING NEEDS THE KINETIC TETHER OR GRAFT")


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


## Store a small physics object (the one you're holding, or the one you look at).
func store_object(pr: Prop) -> bool:
	if inv.size() >= slots or not is_instance_valid(pr) or not STORABLE.has(pr.kind):
		return false
	if held_body == pr:
		_drop(true)
	inv.append("obj:" + pr.kind + pr.store_tag())
	pr.dead = true
	pr.queue_free()
	_picked("STORED " + str(STORABLE[pr.kind]) + "  (%d/%d)" % [inv.size(), slots], "pickup")
	return true


## Drop whatever is in slot j onto the floor in front of you.
func drop_slot(j: int) -> void:
	if j < 0 or j >= inv.size():
		return
	var e: String = inv[j]
	var fwd := -global_transform.basis.z
	var at := global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 1.2
	if is_obj(e):
		if j == item_out:
			_stow()
		elif item_out > j:
			item_out -= 1
		inv.remove_at(j)
		var pr := _prop_from_entry(e, at)
		pr.global_position = at + Vector3(0, 0.4, 0)
		G.fx.sparks(at + Vector3(0, 0.6, 0), Vector3.UP, 10)
		return
	# weapons: always keep at least one
	var weapons_left := inv.filter(func(x): return not is_obj(x)).size()
	if weapons_left <= 1:
		if G.hud:
			G.hud.message("YOU NEED AT LEAST ONE WEAPON")
		return
	if item_out > j:
		item_out -= 1
	inv.remove_at(j)
	weapons[e].owned = false
	var pk = G.main.spawn_pickup(e, at)
	if pk:
		pk.delay = 1.5
	if e == cur:
		for x in inv:
			if not is_obj(x):
				_drop(false)
				cur = ""
				_select(x)
				break


func _select(k: String) -> void:
	if not weapons[k].owned or k == cur:
		return
	if item_out >= 0:
		_stow()
	elif held_body and not is_small(held_body) and k != "tether" and not has_mut("graft"):
		_release_held(false)
	cur = k
	switch_t = 0.35
	reloading = 0.0
	G.sfx.play("switch", null, -6.0)
	_show_weapon()
	# something carried by hand passes to the tether (and back): the gun has
	# to reappear / hide to match
	if held_body and is_instance_valid(held_body):
		if k == "tether":
			hum.play()
		elif not has_mut("graft"):
			hum.stop()
	_refresh_vm()


# ------------------------------------------------------------ feedback ----

func _process(dt: float) -> void:
	if cam == null:
		return
	punch = move_toward(punch, 0.0, dt * (0.3 + absf(punch) * 8.0))
	head.rotation.x = pitch + punch
	kick = move_toward(kick, 0.0, dt * 8.0)
	shake = move_toward(shake, 0.0, dt * 2.5)
	cam.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.08
	var spd := Vector2(velocity.x, velocity.z).length()
	var fov_target := float(G.settings.fov) + (7.0 if sprinting and spd > 5.0 else 0.0)
	cam.fov = lerpf(cam.fov, fov_target, minf(1.0, dt * 6.0))
	if is_on_floor():
		bob_t += dt * spd * 1.7
	var bob := clampf(spd / 6.0, 0.0, 1.0)
	sway = sway.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))
	var pos := VM_BASE + Vector3(sin(bob_t) * 0.014 * bob, -absf(cos(bob_t)) * 0.012 * bob, 0)
	pos += Vector3(-sway.x * 0.25, sway.y * 0.25, 0).limit_length(0.04)
	pos.z += kick * 0.04
	if switch_t > 0.0:
		pos.y -= switch_t * 0.9
	var rx := kick * 0.12
	if reloading > 0.0:
		var d: Dictionary = WDEF[cur]
		var k := 1.0 - reloading / maxf(reload_total, 0.01)
		var r := sin(k * PI)
		rx -= r * 0.6
		pos.y -= r * 0.12
	vm.position = pos
	vm.rotation = Vector3(rx, 0, 0)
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
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * reach, G.L_WORLD | G.L_PROP | G.L_DEBRIS | G.L_BLADE)
	var r := space.intersect_ray(q)
	if not r.is_empty() and r.collider is RigidBody3D and r.collider.get("dead") != true:
		return r.collider
	var best: RigidBody3D = null
	var best_c := cos(0.15)
	for n in get_tree().get_nodes_in_group("physics"):
		var rb := n as RigidBody3D
		if rb == null or rb.get("dead") == true:
			continue
		var to := rb.global_position - o
		var d := to.length()
		if d > reach or d < 0.3:
			continue
		var c := fwd.dot(to / d)
		if c <= best_c:
			continue
		var lq := PhysicsRayQueryParameters3D.create(o, rb.global_position, G.L_WORLD | G.L_PROP | G.L_DEBRIS)
		var lr := space.intersect_ray(lq)
		# (an object half-buried in a wall, like a stuck blade, still counts as visible)
		var rr = rb.get("radius")
		var tol: float = float(rr) if rr != null else 0.3
		if lr.is_empty() or lr.collider == rb or (lr.position as Vector3).distance_to(rb.global_position) < tol:
			best = rb
			best_c = c
	return best


func _tether(firing: bool) -> void:
	var fwd := -cam.global_transform.basis.z
	if want_reload:
		want_reload = false
		var b := _tether_find(TETHER_GRAB_RANGE)
		if b == null:
			G.sfx.play("tether_dry", null, -6.0)
		elif b.mass > TETHER_MAX_MASS:
			G.sfx.play("tether_dry", null, -6.0)
			if G.hud:
				G.hud.message("TOO HEAVY")
		else:
			_take(b, true)
	if not firing or fire_cd > 0.0:
		return
	fire_cd = WDEF.tether.rate
	kick = 1.0
	punch += 0.04
	G.vibrate(25)
	G.main.noise(global_position, 12.0)
	var b := _tether_find(TETHER_PUNT_RANGE)
	if b and b is Prop and (b as Prop).is_saw:
		(b as Prop).launch_saw(fwd, 20.0, cam.global_transform.basis.y)
		G.sfx.play("tether_punt", null, -2.0, 0.05)
		return
	if b and b is Prop and (b as Prop).kind == "pipe":
		(b as Prop).launch_spear(fwd, 26.0)
		G.sfx.play("tether_punt", null, -2.0, 0.05)
		return
	if b:
		b.sleeping = false
		var speed := 18.0 * minf(1.0, 60.0 / b.mass)
		# don't drive things into the floor when aiming down at them
		var pdir := fwd
		pdir.y = maxf(pdir.y, -0.15) + 0.12
		b.apply_central_impulse(pdir.normalized() * b.mass * speed)
		G.fx.sparks(b.global_position, -fwd, 5)
		G.sfx.play("tether_punt", null, -2.0, 0.05)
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
	# pull embedded sawblades out of the wall
	if b.freeze:
		b.freeze = false
		b.set("embedded", false)
	b.sleeping = false
	b.gravity_scale = 0.0
	b.set("held", true)
	add_collision_exception_with(b)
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
	hum.stop()
	if is_instance_valid(b):
		b.gravity_scale = 1.0
		b.set("held", false)
		remove_collision_exception_with(b)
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


## Carry the held object in front of the camera by steering its velocity.
func _update_held(dt: float) -> void:
	if held_body == null:
		return
	if not is_instance_valid(held_body) or held_body.get("dead") == true:
		held_body = null
		hand_carry = false
		item_prop = null
		hum.stop()
		# it broke: if it came out of the inventory, it's gone from there too
		if item_out >= 0 and item_out < inv.size():
			inv.remove_at(item_out)
		item_out = -1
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
		saw_spin += dt * 14.0
		var want := cb * Basis(Vector3.UP, saw_spin)
		held_body.global_transform.basis = held_body.global_transform.basis.slerp(want.orthonormalized(), 0.35).orthonormalized()
		held_body.angular_velocity = Vector3.ZERO
	elif held_body is Prop and (held_body as Prop).kind == "pipe":
		# pipes are carried like spears, pointing where you look
		held_body.global_transform.basis = held_body.global_transform.basis.slerp(cb.orthonormalized(), 0.3).orthonormalized()
		held_body.angular_velocity = Vector3.ZERO
	else:
		held_body.angular_velocity = held_body.angular_velocity.lerp(Vector3.ZERO, 0.25)


func _update_beam(dt: float) -> void:
	hint_t -= dt
	var tether_ready := cur == "tether" or has_mut("graft")
	if tether_ready and held_body == null and hint_t <= 0.0 and alive:
		hint_t = 0.12
		tether_hint = _tether_find(TETHER_GRAB_RANGE) != null
	elif not tether_ready or held_body != null:
		tether_hint = false
	var pulse := 1.0
	if held_body != null and is_instance_valid(held_body) and (cur == "tether" or has_mut("graft")):
		pulse = 1.35 + 0.25 * sin(Time.get_ticks_msec() * 0.03)
		var a := flash.global_position
		var b := held_body.global_position
		var dist := a.distance_to(b)
		if dist > 0.2:
			var dir := (b - a) / dist
			var up := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
			beam.global_transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
			beam.scale = Vector3(randf_range(0.6, 1.4), randf_range(0.6, 1.4), dist)
			beam.visible = true
	else:
		beam.visible = false
	for m in glow_mats:
		(m[0] as ShaderMaterial).set_shader_parameter("tint", (m[1] as Color) * pulse)


## Sandbox loadout: every weapon, full ammo, max grenades.
func give_all() -> void:
	inv = ORDER.duplicate()
	bonus_slots = ORDER.size()
	_apply_stats()
	for k in ORDER:
		var w: Dictionary = weapons[k]
		w.owned = true
		w.mag = max(0, int(WDEF[k].mag))
		w.reserve = WDEF[k].max
	grenades = MAX_GRENADES
	_show_weapon()


func take_damage(amount: float, from: Vector3) -> void:
	if not alive or frozen or G.god:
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
		_empty_hands()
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
			for k in ORDER:
				var w: Dictionary = weapons[k]
				if w.owned and w.reserve < WDEF[k].max:
					w.reserve = mini(int(WDEF[k].max), int(w.reserve) + int(AMMO_GIVE[k]))
					got = true
			if not got:
				return false
			_picked("AMMUNITION", "pickup")
		"gene":
			genes += 1
			_picked("+1 GENE SAMPLE  (%d)" % genes, "armor")
		"grenade":
			if grenades >= MAX_GRENADES:
				return false
			grenades = mini(MAX_GRENADES, grenades + 2)
			_picked("+2 GRENADES", "pickup")
		"pistol", "smg", "shotgun", "tether":
			var w: Dictionary = weapons[kind]
			var d: Dictionary = WDEF[kind]
			if w.owned:
				if kind == "tether" or w.reserve >= d.max:
					return false
				w.reserve = mini(int(d.max), int(w.reserve) + int(d.mag))
				_picked("AMMUNITION", "pickup")
			elif inv.size() < slots:
				inv.append(kind)
				_give_weapon(kind)
				_picked(d.name, "switch")
				_select(kind)
				if kind == "tether" and G.hud:
					G.hud.message("KINETIC TETHER  -  GRAB to carry, FIRE to launch")
			else:
				# inventory full: the SWAP prompt handles it
				return false
	return true


func _give_weapon(kind: String) -> void:
	var w: Dictionary = weapons[kind]
	var d: Dictionary = WDEF[kind]
	w.owned = true
	w.mag = maxi(int(d.mag), 0)
	w.reserve = maxi(int(d.mag), 0)


## Inventory full: trade the weapon in your hands for the one on the floor.
func swap_for(kind: String) -> void:
	var old := cur
	_empty_hands()
	var idx := inv.find(old)
	if idx < 0:
		idx = inv.size() - 1
		old = inv[idx]
	inv[idx] = kind
	weapons[old].owned = false
	_give_weapon(kind)
	var fwd := -global_transform.basis.z
	var pk = G.main.spawn_pickup(old, global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 1.1)
	if pk:
		pk.delay = 1.5
	cur = kind
	switch_t = 0.35
	reloading = 0.0
	_show_weapon()
	_picked("SWAPPED %s FOR %s" % [WDEF[old].name, WDEF[kind].name], "switch")


## What the USE button would do here: sequence at a Helix station, or swap
## for a weapon on the floor when the inventory is full.
func _context() -> void:
	context = ""
	context_target = null
	var me := global_position
	for st in get_tree().get_nodes_in_group("helix_station"):
		var sp: Vector3 = st.global_position
		if Vector2(sp.x - me.x, sp.z - me.z).length() < 2.4:
			context = "helix"
			context_target = st
			break
	if context == "" and item_out < 0:
		if held_body is Prop and STORABLE.has((held_body as Prop).kind):
			# holding a small object (by hand or tether): put it in the inventory
			if inv.size() < slots:
				context = "store"
				context_target = held_body
		elif held_body == null:
			# PICK UP: a small object in front of you goes into your hands
			var sp := _storable_in_view()
			if sp:
				context = "pickup"
				context_target = sp
	if context == "" and hand_carry and item_out >= 0:
		context = "stow"
		context_target = item_prop
	if context == "" and inv.size() >= slots:
		for pk in get_tree().get_nodes_in_group("pickups"):
			if not WEAPON_KINDS.has(pk.kind) or weapons[pk.kind].owned or pk.delay > 0.0:
				continue
			var pp: Vector3 = pk.global_position
			if Vector2(pp.x - me.x, pp.z - me.z).length() < 1.4 and absf(pp.y - me.y) < 1.6:
				context = "swap"
				context_target = pk
				break
	var use := want_use or Input.is_action_just_pressed("use")
	want_use = false
	if not use or context == "":
		return
	var what := context
	var target = context_target
	# the target may be consumed below: don't keep pointing at it
	context = ""
	context_target = null
	match what:
		"helix":
			if G.hud:
				G.hud.open_helix(target)
		"swap":
			swap_for(target.kind)
			target.queue_free()
		"store":
			store_object(target)
		"pickup":
			if is_instance_valid(target):
				_take(target, false)
		"stow":
			_stow()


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
	slots = BASE_SLOTS + bonus_slots + int(mutations.get("storage", 0))
	max_armor = 150.0 if has_mut("chitin") else 100.0


func capture_state() -> Dictionary:
	return {"health": health, "armor": armor, "weapons": weapons.duplicate(true), "cur": cur,
		"grenades": grenades, "inv": inv.duplicate(), "genes": genes,
		"mutations": mutations.duplicate(), "bonus_slots": bonus_slots}


func restore_state(s: Dictionary) -> void:
	weapons = (s.weapons as Dictionary).duplicate(true)
	inv = (s.inv as Array).duplicate()
	item_out = -1
	mutations = (s.mutations as Dictionary).duplicate()
	genes = s.genes
	grenades = s.grenades
	bonus_slots = s.get("bonus_slots", 0)
	cur = s.cur
	health = maxf(float(s.health), 60.0)
	armor = s.armor
	second_heart_used = false
	_apply_stats()
	_show_weapon()


func _abilities(dt: float) -> void:
	var rdt := dt / Engine.time_scale
	for k in ability_cd:
		ability_cd[k] = maxf(0.0, float(ability_cd[k]) - rdt)
	calm_t += rdt
	if has_mut("regen") and calm_t > 4.0 and health < 60.0:
		health = minf(60.0, health + 6.0 * rdt)
	var req := want_ability
	want_ability = ""
	for id in ["graft", "lance", "slow"]:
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


## Kinetic Graft: tap to grab what you look at, tap again to launch it.
func _graft() -> void:
	ability_cd.graft = 0.3
	var fwd := -cam.global_transform.basis.z
	kick = 0.6
	if held_body:
		_release_held(true)
		return
	var b := _tether_find(TETHER_GRAB_RANGE)
	if b == null:
		G.sfx.play("tether_dry", null, -6.0)
	elif b.mass > TETHER_MAX_MASS:
		b.sleeping = false
		b.apply_central_impulse(fwd * b.mass * 6.0)
		G.sfx.play("tether_punt", null, -4.0, 0.05)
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
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 150.0, G.L_WORLD | G.L_ENEMY | G.L_PROP | G.L_DEBRIS, exclude)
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
