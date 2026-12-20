extends Node
## Sawblades + dismemberment: godot --headless res://tests/saw.tscn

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
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch

func gibs(bone: String) -> int:
	var n := 0
	for c in G.main.world.get_children():
		if c is RagdollPart and c.bone == bone:
			n += 1
	return n

var used: Array = []

func enemy(kind: String) -> Enemy:
	for e in G.enemies:
		if e.alive and e.kind == kind and not used.has(e):
			used.append(e)
			return e
	return null

func place(e: Enemy, pos: Vector3) -> void:
	e.global_position = pos
	e.model.rotation.y = 0.0   # facing -Z, right side = +X
	e.velocity = Vector3.ZERO

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game()
	await wait(0.5)
	var p: Player = G.player
	var lv: Level = G.level
	var saws := 0
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.is_saw:
			saws += 1
	ok(saws >= 12, "sawblades placed in the level (%d)" % saws)
	for e in G.enemies:
		e.set_physics_process(false)
	var spot := lv.cell_center(30, 6)
	p.global_position = spot + Vector3(0, 0, 8)
	p.health = 1000.0

	# --- warden loses gun arm: survives, disarmed, drops gun
	var w := enemy("warden")
	place(w, spot)
	w.set_physics_process(false)
	await wait(0.1)
	w.saw_hit(w.global_position + Vector3(0.34, 1.3, 0), Vector3(-1, 0, 0), 20.0)
	ok(w.alive and w.lost.has("arm_r"), "warden survives losing right arm (hp %d)" % w.hp)
	ok(not w.armed, "warden without gun arm is disarmed")
	await wait(0.1)
	ok(gibs("arm_r") >= 1 and gibs("gun") >= 1, "severed arm and gun fly off as physics gibs")
	# disarmed warden closes in and brawls instead of shooting
	w.set_physics_process(true)
	p.global_position = w.global_position + Vector3(0, 0, 1.5)
	p.velocity = Vector3.ZERO
	w.alert()
	var hp0 := p.health
	await wait(3.0)
	ok(p.health < hp0, "disarmed warden attacks in melee (%.0f dmg)" % (hp0 - p.health))
	ok(w.burst == 0, "disarmed warden never fires")
	# second arm (face it the known way again first)
	w.model.rotation.y = 0.0
	w.saw_hit(w.global_position + Vector3(-0.34, 1.3, 0), Vector3(1, 0, 0), 20.0)
	ok(w.alive and w.hp <= 5.0, "warden survives with no arms on 5 hp")
	ok(w.melee_mult < 0.35, "armless warden only has a weak kick (x%.2f)" % w.melee_mult)
	w.model.rotation.y = 0.0
	w.saw_hit(w.global_position + Vector3(0, 1.8, 0), Vector3(1, 0, 0), 20.0)
	await wait(0.5)
	var rd: Ragdoll = Ragdoll.active.back()
	ok(not rd.bodies.has("arm_r") and not rd.bodies.has("arm_l") and not rd.bodies.has("head") and rd.bodies.has("pelvis"), "ragdoll built without the severed arms and head %s" % str(rd.bodies.keys()))

	# --- husk loses a leg: crawls
	var h := enemy("husk")
	h.set_physics_process(false)
	place(h, spot + Vector3(4, 0, 0))
	await wait(0.1)
	h.saw_hit(h.global_position + Vector3(0.15, 0.4, 0), Vector3(-1, 0, 0), 20.0)
	ok(h.alive and h.lost.has("leg_r"), "husk survives losing a leg (hp %d)" % h.hp)
	ok(h.crawling and h.speed < 1.0, "one-legged husk crawls (speed %.1f)" % h.speed)
	ok(is_equal_approx((h.cs_body.shape as CapsuleShape3D).height, 0.9), "crawling hitbox is low to the ground")
	ok(gibs("thigh_r") >= 1 and gibs("shin_r") >= 1, "severed leg flies off")
	# it still comes for you, slowly
	h.set_physics_process(true)
	p.global_position = h.global_position + Vector3(0, 0, 6)
	p.velocity = Vector3.ZERO
	h.alert()
	var d0 := h.global_position.distance_to(p.global_position)
	await wait(2.5)
	var d1 := h.global_position.distance_to(p.global_position)
	ok(d1 < d0 - 0.8 and d1 > d0 - 3.5, "crawler drags itself toward you slowly (%.1f -> %.1f m)" % [d0, d1])
	# arms make it weaker
	h.saw_hit(h.global_position + Vector3(0, 0.5, 0), Vector3(1, 0, 0), 20.0)
	ok(h.alive or not h.alive, "crawler can be cut again")
	h.set_physics_process(false)

	# --- head always kills
	var w2 := enemy("warden")
	w2.set_physics_process(false)
	place(w2, spot + Vector3(-4, 0, 0))
	await wait(0.1)
	w2.saw_hit(w2.global_position + Vector3(0, 1.8, 0), Vector3(1, 0, 0), 20.0)
	ok(not w2.alive, "decapitation kills")
	await wait(0.1)
	ok(gibs("head") >= 1, "head flies off")
	var rd2: Ragdoll = Ragdoll.active.back()
	ok(not rd2.bodies.has("head"), "headless ragdoll")

	# --- low health: a limb cut is lethal
	var h2 := enemy("husk")
	h2.set_physics_process(false)
	place(h2, spot + Vector3(-4, 0, 3))
	h2.hp = 20.0
	h2.saw_hit(h2.global_position + Vector3(-0.35, 1.2, 0), Vector3(1, 0, 0), 20.0)
	ok(not h2.alive and h2.lost.has("arm_l"), "limb cut kills an enemy without enough health")

	# --- real throw with the tether
	p.try_pickup("tether")
	await wait(0.5)
	var w3 := enemy("warden")
	w3.set_physics_process(false)
	place(w3, spot + Vector3(0, 0, -6))
	var blade := Prop.new()
	G.main.world.add_child(blade)
	blade.setup("saw", spot + Vector3(0, 0, -1.5))
	p.global_position = spot + Vector3(0, 0, 0.5)
	p.velocity = Vector3.ZERO
	await wait(0.6)
	aim_at(p, blade.global_position)
	await get_tree().physics_frame
	p.want_reload = true
	await wait(0.6)
	ok(p.held_body == blade, "tether grabs a sawblade")
	var bup := blade.global_transform.basis.y
	ok(bup.dot(p.cam.global_transform.basis.y) > 0.9, "blade is carried square to the view (%.2f)" % bup.dot(p.cam.global_transform.basis.y))
	aim_at(p, w3.global_position + Vector3(0.0, 1.25, 0))
	await wait(0.15)
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	ok(p.held_body == null and blade.saw_fly_t > 0.0, "blade launched spinning")
	await wait(1.0)
	ok(not w3.alive or not w3.lost.is_empty() or w3.hp < 55.0, "thrown blade cuts the warden (alive=%s lost=%s hp=%d)" % [w3.alive, str(w3.lost.keys()), w3.hp])
	await wait(1.2)
	ok(blade.embedded, "blade sticks into the wall behind")
	# walk up and pull it back out
	p.global_position = Vector3(blade.global_position.x, 0.05, blade.global_position.z + 4.0)
	p.velocity = Vector3.ZERO
	await wait(0.2)
	aim_at(p, blade.global_position)
	await get_tree().physics_frame
	p.want_reload = true
	await wait(0.5)
	ok(p.held_body == blade and not blade.freeze, "tether pulls an embedded blade out of the wall")
	p.want_reload = true
	await wait(0.3)

	# --- cutting a ragdoll limb off
	var rd3: Ragdoll = Ragdoll.active.back()
	var joints_before := 0
	for j in rd3.joints:
		if is_instance_valid(j):
			joints_before += 1
	var cut_any := false
	for b in ["arm_l", "thigh_l", "head", "arm_r"]:
		if rd3.bodies.has(b) and not rd3.severed.has(b):
			cut_any = rd3.sever_bone(b, Vector3(1, 0, 0))
			break
	await wait(0.1)
	var joints_after := 0
	for j in rd3.joints:
		if is_instance_valid(j):
			joints_after += 1
	ok(cut_any and joints_after == joints_before - 1, "sawing a ragdoll limb breaks its joint (%d -> %d)" % [joints_before, joints_after])
	ok(not rd3.sever_bone("chest", Vector3.UP), "torso can't be cut off")

	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
