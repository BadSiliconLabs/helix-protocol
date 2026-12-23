class_name Ragdoll
extends Node3D
## Jointed ragdoll built from a dead enemy's model. Each bone becomes a rigid
## body made of the model's own box parts; bones are linked with cone-twist
## joints (waist, neck, shoulders, hips) and limited hinges (knees). The
## enemy's weapon drops as a separate loose body.

const MAX_ACTIVE := 8

const BONE_MASS := {"pelvis": 12.0, "chest": 16.0, "head": 5.0, "arm_l": 4.0, "arm_r": 4.0,
	"thigh_l": 6.0, "thigh_r": 6.0, "shin_l": 4.0, "shin_r": 4.0, "gun": 3.0}

## [joint/marker name, parent bone, child bone, type, swing deg (or hinge min), twist deg (or hinge max), limb points up]
const JOINTS := [
	["waist", "pelvis", "chest", "cone", 35.0, 20.0, true],
	["neck", "chest", "head", "cone", 45.0, 30.0, true],
	["shoulder_l", "chest", "arm_l", "cone", 85.0, 45.0, false],
	["shoulder_r", "chest", "arm_r", "cone", 85.0, 45.0, false],
	["hip_l", "pelvis", "thigh_l", "cone", 55.0, 20.0, false],
	["hip_r", "pelvis", "thigh_r", "cone", 55.0, 20.0, false],
	["knee_l", "thigh_l", "shin_l", "hinge", 0.0, 115.0, false],
	["knee_r", "thigh_r", "shin_r", "hinge", 0.0, 115.0, false],
]

## upper-body bones get more of the killing blow so the body folds and topples
const PUSH := {"head": 1.3, "chest": 1.2, "arm_l": 1.1, "arm_r": 1.1, "pelvis": 0.7,
	"thigh_l": 0.45, "thigh_r": 0.45, "shin_l": 0.25, "shin_r": 0.25, "gun": 0.8}

static var active: Array = []

var bodies := {}
var joints: Array = []
## [body_a, body_b, anchor local to a, anchor local to b, name] - used to check joints hold
var joint_info: Array = []
var mats: Array = []
var cur_layer := 0
var light_t := 0.0
var frozen := false
var severed := {}
## a Brute holding this corpse overhead (see Enemy._brute_carry_body)
var lifted_by: Enemy = null
var lift_t := 0.0
## thrown: flying corpses bowl people over
var hurl_t := 0.0
var hurl_hits := {}
var human := true
var skin: SkinnedBody


func build(enemy: Enemy, dir: Vector3, speed: float) -> void:
	mats = enemy.mats
	var goo := enemy.kind == "husk"
	human = not goo
	add_to_group("ragdolls")
	var model_basis := enemy.model.global_transform.basis
	# group parts by bone
	var groups := {}
	for p in enemy.parts:
		var b: String = p[1]
		if not groups.has(b):
			groups[b] = []
		groups[b].append(p)
	for b in groups:
		var list: Array = groups[b]
		var body := RagdollPart.new()
		body.bone = b
		body.goo = goo
		add_child(body)
		body.global_transform = (list[0][0] as MeshInstance3D).global_transform
		body.collision_layer = G.L_DEBRIS
		body.collision_mask = G.L_WORLD | G.L_PROP | G.L_DEBRIS
		body.mass = BONE_MASS.get(b, 4.0)
		body.linear_damp = 0.25
		body.angular_damp = 1.6
		body.continuous_cd = b == "gun" or b == "head"
		var pm := PhysicsMaterial.new()
		pm.friction = 0.9
		pm.bounce = 0.0
		body.physics_material_override = pm
		body.add_to_group("physics")
		var max_extent := 0.15
		for p in list:
			var mi: MeshInstance3D = p[0]
			var gt := mi.global_transform
			mi.get_parent().remove_child(mi)
			body.add_child(mi)
			mi.global_transform = gt
			# tiny details (claws, ribs, lights) get no collision: cheaper physics
			if p[2] != null and ((p[2] as Vector3).x * (p[2] as Vector3).y * (p[2] as Vector3).z > 0.0015 or list.size() == 1):
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = p[2]
				cs.shape = bs
				cs.transform = mi.transform
				body.add_child(cs)
				max_extent = maxf(max_extent, mi.position.length() + (p[2] as Vector3).length() * 0.5)
		body.radius = max_extent
		bodies[b] = body
	# joints, anchored at markers placed inside the model
	for j in JOINTS:
		var jname: String = j[0]
		if not enemy.markers.has(jname) or not bodies.has(j[1]) or not bodies.has(j[2]):
			continue
		var anchor: Vector3 = (enemy.markers[jname] as Node3D).global_position
		var joint: Joint3D
		var basis: Basis
		if j[3] == "hinge":
			var hj := HingeJoint3D.new()
			hj.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			hj.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(j[4]))
			hj.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(j[5]))
			joint = hj
			# hinge axis (joint Z) along the body's left-right axis, oriented so
			# the allowed range is the natural backward knee bend
			basis = model_basis * Basis(Vector3.UP, PI * 0.5)
		else:
			var cj := ConeTwistJoint3D.new()
			cj.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(j[4]))
			cj.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(j[5]))
			joint = cj
			# twist axis (joint X) along the limb
			basis = model_basis * Basis(Vector3.BACK, PI * 0.5 if j[6] else -PI * 0.5)
		add_child(joint)
		joint.global_transform = Transform3D(basis.orthonormalized(), anchor)
		joint.node_a = joint.get_path_to(bodies[j[1]])
		joint.node_b = joint.get_path_to(bodies[j[2]])
		joints.append(joint)
		var ba: RigidBody3D = bodies[j[1]]
		var bb: RigidBody3D = bodies[j[2]]
		joint_info.append([ba, bb, ba.global_transform.affine_inverse() * anchor, bb.global_transform.affine_inverse() * anchor, jname])
	# Knock it down. Velocities are set directly because a body added this
	# frame has no valid mass/inertia until its first simulation step.
	var flat := Vector3(dir.x, 0.05, dir.z).normalized()
	if flat.length() < 0.1:
		flat = model_basis.z
	for b in bodies:
		var rb: RigidBody3D = bodies[b]
		rb.linear_velocity = flat * speed * float(PUSH.get(b, 1.0))
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	for pair in [["pelvis", "chest"], ["chest", "head"], ["pelvis", "thigh_l"], ["thigh_l", "shin_l"], ["chest", "arm_r"]]:
		if bodies.has(pair[0]) and bodies.has(pair[1]):
			var ra: RigidBody3D = bodies[pair[0]]
			var rb2: RigidBody3D = bodies[pair[1]]
			set_meta("rest_" + pair[0] + pair[1], ra.global_transform.basis.inverse() * rb2.global_transform.basis)
	# the skinned body now follows the rigid bodies
	if enemy.skin and is_instance_valid(enemy.skin):
		skin = enemy.skin
		var gt := skin.global_transform
		skin.get_parent().remove_child(skin)
		add_child(skin)
		skin.global_transform = gt
		skin.attach_ragdoll(bodies, CharDefs.BODY_OF)
	enemy.model.visible = false
	active.append(self)
	while active.size() > MAX_ACTIVE:
		var old = active.pop_front()
		if is_instance_valid(old):
			old.freeze_all()


## A sawblade cut a bone off: break the joint(s) holding it to its parent.
func sever_bone(bone: String, dir: Vector3) -> bool:
	if frozen or bone in ["pelvis", "chest", "gun"] or not bodies.has(bone) or severed.has(bone):
		return false
	severed[bone] = true
	var rb: RigidBody3D = bodies[bone]
	if skin:
		# the cut piece (and everything hanging off it: a leg cut at the hip
		# takes the shin and foot too) takes a static copy of its part of the
		# body along, each bit on its own ragdoll body so the knee still bends
		var top := ""
		for sb in CharDefs.BODY_OF:
			if CharDefs.BODY_OF[sb] == bone and (top == "" or skin._is_child_of(top, sb)):
				top = sb
		if top != "":
			for sb in CharDefs.BODY_OF:
				if sb == top or skin._is_child_of(sb, top):
					var host: RigidBody3D = bodies.get(CharDefs.BODY_OF[sb], rb)
					for m in skin.limb_meshes(sb, false):
						host.add_child(m[0])
						m[0].global_transform = m[1]
			skin.hide_bone(top)
	for i in joint_info.size():
		if joint_info[i][1] == rb and is_instance_valid(joints[i]):
			(joints[i] as Joint3D).queue_free()
	rb.sleeping = false
	rb.linear_velocity += dir * 4.0 + Vector3(0, 2.0, 0)
	G.fx.blood(rb.global_position, dir, (rb as RagdollPart).goo)
	G.sfx.play("gib", rb.global_position, -2.0, 0.1)
	return true


## Keep the phone's physics budget bounded: old ragdolls become static.
func freeze_all() -> void:
	frozen = true
	for b in bodies:
		var rb: RigidBody3D = bodies[b]
		if is_instance_valid(rb) and b != "gun":
			rb.freeze = true
			rb.remove_from_group("physics")


func _exit_tree() -> void:
	active.erase(self)


## Can a Brute pick this corpse up? (a soldier's, whole, not on a spear or the tether)
func grabbable() -> bool:
	if not human or lifted_by != null or not bodies.has("chest") or not is_instance_valid(bodies["chest"]):
		return false
	for b in bodies:
		var rb = bodies[b]
		if is_instance_valid(rb) and rb.get("held") == true:
			return false
	for n in get_tree().get_nodes_in_group("props"):
		var pr := n as Prop
		if pr and pr.pinned != null and is_instance_valid(pr.pinned) and pr.pinned.get_parent() == self:
			return false
	return true


## Old corpses are frozen to save physics: bring one back to life.
func wake() -> void:
	if not frozen:
		return
	frozen = false
	for b in bodies:
		var rb: RigidBody3D = bodies[b]
		if is_instance_valid(rb):
			rb.freeze = false
			rb.sleeping = false
			rb.add_to_group("physics")
	active.erase(self)
	active.append(self)
	while active.size() > MAX_ACTIVE:
		var old = active.pop_front()
		if is_instance_valid(old) and old != self and old.lifted_by == null and old.hurl_t <= 0.0:
			old.freeze_all()


func lift(by: Enemy) -> void:
	wake()
	lifted_by = by
	lift_t = 6.0
	hurl_t = 0.0


## Pulled up by the chest; the rest dangles from the joints.
func hold_at(p: Vector3) -> void:
	lift_t = 6.0
	var chest: RigidBody3D = bodies["chest"]
	chest.sleeping = false
	chest.linear_velocity = (p - chest.global_position) * 10.0
	chest.angular_velocity *= 0.5


func hurl(v: Vector3, by: Enemy, hits: Dictionary) -> void:
	wake()
	lifted_by = null
	hurl_t = 2.0
	hurl_hits = hits.duplicate()
	if by:
		hurl_hits[by] = true
	for b in bodies:
		var rb: RigidBody3D = bodies[b]
		if is_instance_valid(rb) and not severed.has(b):
			rb.sleeping = false
			rb.linear_velocity = v
			rb.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))


func _physics_process(dt: float) -> void:
	if frozen or not bodies.has("pelvis"):
		return
	if skin:
		skin.sync()
	if lifted_by != null:
		lift_t -= dt
		if lift_t <= 0.0 or not is_instance_valid(lifted_by) or not lifted_by.alive:
			lifted_by = null
	if hurl_t > 0.0 and bodies.has("chest") and is_instance_valid(bodies["chest"]):
		hurl_t -= dt
		var chest: RigidBody3D = bodies["chest"]
		if Enemy.body_strike(chest.global_position, chest.linear_velocity, hurl_hits):
			for b in bodies:
				if is_instance_valid(bodies[b]):
					(bodies[b] as RigidBody3D).linear_velocity *= 0.5
	var pelvis: RigidBody3D = bodies["pelvis"]
	light_t -= dt
	if light_t <= 0.0 and not pelvis.sleeping:
		light_t = 0.3
		var l: Color = G.level.ambient_at(pelvis.global_position)
		for m in mats:
			TexGen.set_amb(m[0], l)
		var lay: int = G.level.layer_at(pelvis.global_position)
		if lay != cur_layer:
			cur_layer = lay
			for b in bodies:
				if is_instance_valid(bodies[b]):
					Lighting.apply_layer(bodies[b], lay)
