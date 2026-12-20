extends Node
## Physics + Kinetic Tether test: godot --headless res://tests/physics.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func aim_at(p: Player, target: Vector3) -> void:
	var d := target - p.cam.global_position
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	# apply immediately (the player's _process would only do it next frame)
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch

func new_prop(kind: String, pos: Vector3) -> Prop:
	var pr := Prop.new()
	G.main.world.add_child(pr)
	pr.setup(kind, pos)
	pr.global_position = pos + Vector3(0, 0.6, 0)
	return pr

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game()
	await wait(0.3)
	var p: Player = G.player
	var lv: Level = G.level
	var props := get_tree().get_nodes_in_group("props")
	ok(props.size() > 90, "level has lots of physics props (%d)" % props.size())
	var kinds := {}
	for pr in props:
		kinds[pr.kind] = true
	ok(kinds.size() >= 8, "8 prop kinds present %s" % str(kinds.keys()))
	# settle: nothing falls through the floor, everything comes to rest
	await wait(4.0)
	var fallen := 0
	var moving := 0
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.global_position.y < -0.5:
			fallen += 1
		if pr.linear_velocity.length() > 0.3:
			moving += 1
	ok(fallen == 0, "no props fell through the floor")
	ok(moving <= 2, "clutter settles (%d still moving)" % moving)
	# freeze enemies for the controlled tests
	for e in G.enemies:
		e.set_physics_process(false)

	# --- tether pickup
	ok(p.try_pickup("tether") and p.cur == "tether", "tether pickup equips it")
	await wait(0.5)
	# open spot in the courtyard
	var spot := lv.cell_center(30, 6)
	p.global_position = spot
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.pitch = -0.2
	var crate := new_prop("crate", spot + Vector3(0, 0, -4))
	await wait(0.6)
	aim_at(p, crate.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.want_reload = true   # GRAB
	await wait(0.6)
	ok(p.held_body == crate, "grab crate")
	var hold := p.hold_point()
	ok(crate.global_position.distance_to(hold) < 0.6, "crate floats at hold point (%.2f)" % crate.global_position.distance_to(hold))
	# carry it while turning
	p.yaw += 1.2
	await wait(0.6)
	hold = p.hold_point()
	ok(crate.global_position.distance_to(hold) < 0.8, "crate follows view")
	# drop
	p.want_reload = true
	await wait(0.2)
	ok(p.held_body == null and crate.gravity_scale == 1.0, "drop restores gravity")
	await wait(0.6)
	ok(crate.global_position.y < 1.0, "dropped crate falls")

	# --- launch a held crate into a warden: impact damage kills
	var w: Enemy = null
	for e in G.enemies:
		if e.kind == "warden" and e.alive:
			w = e
			break
	w.global_position = spot + Vector3(0, 0.05, -7)
	w.set_physics_process(true)
	w.speed = 0.0
	var crate2 := new_prop("crate", spot + Vector3(0, 0, -2))
	await wait(0.5)
	aim_at(p, crate2.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.want_reload = true
	await wait(0.5)
	ok(p.held_body == crate2, "grab second crate")
	aim_at(p, w.global_position + Vector3(0, 1.0, 0))
	await wait(0.2)
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	ok(p.held_body == null, "fire launches held object")
	await wait(1.0)
	ok(not w.alive, "launched crate kills warden by impact")
	# --- jointed ragdoll
	ok(Ragdoll.active.size() >= 1, "ragdoll spawned")
	var rd: Ragdoll = Ragdoll.active[0]
	ok(rd.bodies.size() == 10, "10 bodies (9 bones + dropped gun): %s" % str(rd.bodies.keys()))
	ok(rd.joints.size() == 8, "8 joints")
	await wait(2.5)
	var pel: RigidBody3D = rd.bodies["pelvis"]
	ok(pel.global_transform.basis.y.angle_to(Vector3.UP) > 0.7 or rd.bodies["chest"].global_position.y < 0.6, "ragdoll fell down")
	# limbs actually bend: relative pose of bone pairs differs from the rest pose
	var bent := 0
	for pair in [["pelvis", "chest"], ["chest", "head"], ["pelvis", "thigh_l"], ["thigh_l", "shin_l"], ["chest", "arm_r"]]:
		var a: RigidBody3D = rd.bodies[pair[0]]
		var b: RigidBody3D = rd.bodies[pair[1]]
		var rel := a.global_transform.basis.inverse() * b.global_transform.basis
		var rel0: Basis = rd.get_meta("rest_" + pair[0] + pair[1], rel)
		if rel.get_euler().distance_to(rel0.get_euler()) > 0.15:
			bent += 1
	ok(bent >= 2, "limbs bend at the joints (%d of 5 pairs moved)" % bent)
	# joints hold together
	var worst := 0.0
	for ji in rd.joint_info:
		var ga: Vector3 = (ji[0] as RigidBody3D).global_transform * (ji[2] as Vector3)
		var gb: Vector3 = (ji[1] as RigidBody3D).global_transform * (ji[3] as Vector3)
		worst = maxf(worst, ga.distance_to(gb))
	ok(worst < 0.12, "all joints stay attached (max gap %.3f m)" % worst)
	# knees only bend backwards (flexion angle about the lateral axis <= 0)
	var knee_ok := true
	for side in ["l", "r"]:
		var th: RigidBody3D = rd.bodies["thigh_" + side]
		var sh: RigidBody3D = rd.bodies["shin_" + side]
		var r := th.global_transform.basis.inverse() * sh.global_transform.basis
		var flex := atan2(r.y.z, r.y.y)
		print("  knee_%s flex %.2f rad" % [side, flex])
		if flex > 0.3 or flex < -2.2:
			knee_ok = false
	ok(knee_ok, "knees stay within their hinge limits")
	# push one shin backward and the other forward: only the backward one may bend
	for side in ["l", "r"]:
		var th2: RigidBody3D = rd.bodies["thigh_" + side]
		var sh2: RigidBody3D = rd.bodies["shin_" + side]
		var back := th2.global_transform.basis.z.normalized()
		var dirv := back if side == "l" else -back
		th2.freeze = true
		# lift the leg clear of the floor so only the joint limits matter
		th2.global_position += Vector3(0, 2.0, 0)
		sh2.global_position += Vector3(0, 2.0, 0)
		sh2.linear_velocity = Vector3.ZERO
		sh2.angular_velocity = Vector3.ZERO
		await get_tree().physics_frame
		for k in 20:
			sh2.apply_impulse(dirv * 6.0, -sh2.global_transform.basis.y * 0.4)
			await get_tree().physics_frame
		var r2 := th2.global_transform.basis.inverse() * sh2.global_transform.basis
		var flex2 := atan2(r2.y.z, r2.y.y)
		print("  pushed %s knee %s: flex %.2f rad" % [side, "backward" if side == "l" else "forward", flex2])
		th2.freeze = false
		if side == "l":
			ok(absf(flex2) > 0.5, "knee bends when pushed backward (%.2f rad)" % flex2)
		else:
			ok(absf(flex2) < 0.25, "knee won't bend forward (%.2f rad)" % flex2)
	# shoot the ragdoll's chest in the open: bullets push limbs
	var chest: RigidBody3D = rd.bodies["chest"]
	p._select("pistol")
	p.global_position = Vector3(chest.global_position.x, 0.05, chest.global_position.z) + Vector3(0, 0, 3.5)
	p.velocity = Vector3.ZERO
	await wait(0.6)
	var cp0 := chest.global_position
	aim_at(p, chest.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	var o := p.cam.global_position
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - p.cam.global_transform.basis.z * 20.0, G.L_WORLD | G.L_ENEMY | G.L_PROP | G.L_DEBRIS))
	ok(hit.get("collider") is RagdollPart, "crosshair ray hits a ragdoll part")
	p.fire_cd = 0.0
	p.touch_fire = true
	var peak := 0.0
	for k in 8:
		await get_tree().physics_frame
		if k == 2:
			p.touch_fire = false
		for part in rd.bodies.values():
			peak = maxf(peak, (part as RigidBody3D).linear_velocity.length())
	ok(peak > 0.5, "bullets jolt the ragdoll (peak %.2f m/s)" % peak)
	p._select("tether")
	await wait(0.5)
	# drag the ragdoll by a limb with the tether: the rest of the body follows
	var arm: RigidBody3D = rd.bodies["arm_r"]
	p.global_position = arm.global_position + Vector3(0, 0, 3)
	p.velocity = Vector3.ZERO
	await wait(0.2)
	aim_at(p, arm.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.want_reload = true
	await wait(0.3)
	ok(p.held_body is RagdollPart, "tether grabs a ragdoll limb (%s)" % str(p.held_body))
	var pel0 := pel.global_position
	p.yaw += 1.0
	p.pitch = 0.3
	await wait(1.2)
	ok(pel.global_position.distance_to(pel0) > 0.8, "body dangles and follows the held limb (%.2f m)" % pel.global_position.distance_to(pel0))
	worst = 0.0
	for ji in rd.joint_info:
		var ga: Vector3 = (ji[0] as RigidBody3D).global_transform * (ji[2] as Vector3)
		var gb: Vector3 = (ji[1] as RigidBody3D).global_transform * (ji[3] as Vector3)
		worst = maxf(worst, ga.distance_to(gb))
	ok(worst < 0.25, "joints hold while being dragged (max gap %.3f m)" % worst)
	p.want_reload = true
	await wait(0.2)
	p._select("tether")
	await wait(0.5)

	# --- punt a loose paint can without holding it
	var can := new_prop("can", spot + Vector3(2, 0, 0))
	p.global_position = spot
	p.velocity = Vector3.ZERO
	await wait(0.5)
	aim_at(p, can.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	await get_tree().physics_frame
	ok(can.linear_velocity.length() > 8.0, "punt sends can flying (%.1f m/s)" % can.linear_velocity.length())

	# --- too heavy (clear leftovers first so the tether can only find the cabinet)
	for pr in get_tree().get_nodes_in_group("props"):
		if (pr as Node3D).global_position.distance_to(spot) < 4.5:
			pr.queue_free()
	var cab := new_prop("cabinet", spot + Vector3(-2, 0, 0))
	cab.mass = 200.0
	await wait(0.5)
	aim_at(p, cab.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.want_reload = true
	await wait(0.2)
	ok(p.held_body == null, "too-heavy object can't be grabbed (%s)" % [str(p.held_body.get("kind")) + " " + str(p.held_body) if p.held_body else "none"])

	# --- barrel launched into a wall explodes on impact
	var barrel := new_prop("barrel", spot + Vector3(0, 0, 2))
	p.health = 100
	await wait(0.5)
	aim_at(p, barrel.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.want_reload = true
	await wait(0.5)
	ok(p.held_body == barrel, "grab barrel")
	# face the courtyard's north wall and throw
	p.yaw = 0.0
	p.pitch = 0.0
	await wait(0.3)
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	await wait(1.5)
	ok(not is_instance_valid(barrel) or barrel.dead, "thrown barrel explodes on impact")

	# --- crate thrown at a standing barrel sets it off
	var tgt_barrel := new_prop("barrel", spot + Vector3(0, 0, -6))
	var ammo_crate := new_prop("crate", spot + Vector3(0, 0, -2))
	p.global_position = spot + Vector3(0, 0, 0.5)
	p.velocity = Vector3.ZERO
	p.health = 100
	await wait(0.8)
	aim_at(p, ammo_crate.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.want_reload = true
	await wait(0.5)
	ok(p.held_body == ammo_crate, "grab crate to throw at barrel")
	aim_at(p, tgt_barrel.global_position + Vector3(0, 0.3, 0))
	await wait(0.2)
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	await wait(1.2)
	ok(not is_instance_valid(tgt_barrel) or tgt_barrel.dead, "crate thrown at a standing barrel makes it explode")
	# --- catch a live grenade
	p.grenades = 1
	p._select("pistol")
	await wait(0.5)
	p.yaw = PI * 0.5
	p.pitch = -0.6
	p.want_throw = true
	await wait(0.4)
	var gr := get_tree().root.find_children("*", "Grenade", true, false)
	ok(gr.size() == 1, "grenade thrown")
	p._select("tether")
	await wait(0.45)
	aim_at(p, (gr[0] as Node3D).global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.want_reload = true
	await wait(0.2)
	ok(p.held_body == gr[0], "tether catches a live grenade")
	p.yaw = -PI * 0.5
	p.pitch = 0.1
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	await wait(2.5)
	ok(p.alive, "survived throwing it away")

	# --- bullets push loose props
	var can2 := new_prop("can", spot + Vector3(-3, 0, 2))
	p.global_position = spot
	p._select("pistol")
	await wait(0.6)
	aim_at(p, can2.global_position)
	await get_tree().physics_frame
	await get_tree().process_frame
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	await wait(0.1)
	ok(can2.linear_velocity.length() > 1.0 or can2.global_position.distance_to(spot + Vector3(-3, 0.13, 2)) > 0.3, "bullet knocks can")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
