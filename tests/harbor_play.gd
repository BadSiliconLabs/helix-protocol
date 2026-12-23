extends Node
## Chapter 4 "Harbor": scripted run through the whole story.
## godot --resolution 1600x720 res://tests/harbor_play.tscn -- <shots dir>   (headless works too, no shots)
var fails := 0
var out := ""
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func tp(c: Vector2i, h := 0.0) -> void:
	G.player.global_position = G.level.cell_center(c.x, c.y) + Vector3(0, h + 0.1, 0)
	G.player.velocity = Vector3.ZERO
func look_at_pt(p: Vector3) -> void:
	var pl: Player = G.player
	var d := p - (pl.global_position + Vector3(0, 1.62, 0))
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	pl.rotation.y = pl.yaw
	pl.head.rotation.x = pl.pitch
func talk(id: String) -> void:
	G.story.talk(id)
	await get_tree().physics_frame
	while G.story.busy:
		await get_tree().physics_frame
func flag(f: String) -> bool:
	return G.story.flags.has(f)
func quest_done(id: String) -> bool:
	for q in G.story.quests:
		if q.id == id:
			return q.done
	return false
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch4")
	await wait(1.0)
	G.god = true
	var st: Story = G.story
	ok(st != null and st.npcs.size() == 5, "story + 5 NPCs (%d)" % (st.npcs.size() if st else 0))
	ok(G.level.door_at(Vector2i(31, 35)).locked and G.level.door_at(Vector2i(42, 46)).locked, "north door and lift door start locked")
	await wait(4.5)
	ok(st.quests.size() >= 1, "intro gives a quest (%s)" % str(st.quests.map(func(q): return q.text)))
	look_at_pt(st.npcs.okafor.global_position + Vector3(0, 1.4, 0))
	tp(Vector2i(34, 42))
	look_at_pt(st.npcs.okafor.global_position + Vector3(0, 1.4, 0))
	G.hud.visible = true
	await wait(0.3)
	ok(G.player.context == "interact", "facing Okafor: TALK prompt (%s)" % G.player.context)
	await snap("h1_camp")
	# --- briefing, the cutter
	await talk("okafor")
	ok(flag("briefed") and quest_done("talk_okafor"), "Okafor briefs you")
	await talk("tomas")
	ok(G.player.secondary == "cutter", "Tomas's cutter takes the secondary slot (%s)" % G.player.secondary)
	var dropped := get_tree().get_nodes_in_group("pickups").filter(func(p): return p.kind == "pistol")
	ok(dropped.size() >= 1, "...and the pistol drops on the floor")
	ok(not G.level.door_at(Vector2i(31, 35)).locked, "north door unlocked")
	# --- side quest: Pell
	await talk("ana")
	ok(flag("pell_quest"), "Ana asks you to find Pell")
	tp(Vector2i(10, 33))
	await wait(0.5)
	var welds := get_tree().get_nodes_in_group("welds").filter(func(w): return w.group == "pelldoor")
	ok(welds.size() == 2, "Pell's door has 2 welds")
	for w in welds:
		G.player.cur = "cutter"
		G.player._show_weapon()
		var t := 0.0
		while is_instance_valid(w) and t < 4.0:
			tp(Vector2i(9, 33))
			look_at_pt(w.global_position)
			G.player.touch_fire = true
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		G.player.touch_fire = false
	await wait(0.6)
	ok(flag("pelldoor_cut") and not G.level.door_at(Vector2i(8, 33)).locked, "cutting the welds (aiming the real cutter) opens Pell's door")
	await talk("pell")
	ok(flag("pell_follow") and st.npcs.pell.mode == "follow", "Pell follows you")
	tp(Vector2i(14, 43))
	await wait(8.0)
	tp(Vector2i(24, 43))
	await wait(4.0)
	ok(st.npcs.pell.global_position.distance_to(G.player.global_position) < 16.0, "Pell kept up (%.1f m)" % st.npcs.pell.global_position.distance_to(G.player.global_position))
	await wait(9.0)
	ok(flag("pell_home") and quest_done("pell"), "bringing Pell home completes the side quest")
	# --- medical supplies
	for c in [Vector2i(3, 49), Vector2i(37, 30), Vector2i(92, 3)]:
		tp(c)
		await wait(0.3)
	ok(int(st.items.get("medcase", 0)) == 3, "picked up 3 medical cases (%d)" % int(st.items.get("medcase", 0)))
	tp(Vector2i(33, 43))
	await talk("okafor")
	ok(flag("meds_done") and quest_done("meds"), "medical supplies delivered")
	# --- side quest: the cistern oozes (and the disposal log)
	await talk("tomas")
	ok(flag("cistern_quest"), "Tomas asks you to clear the cistern")
	var oz: Array = G.enemies.filter(func(e): return is_instance_valid(e) and e.tag == "cistern")
	# (cistern Oozes may have merged before you get there)
	ok(oz.size() >= 1, "oozes in the cistern (%d)" % oz.size())
	tp(Vector2i(10, 53))
	await wait(1.0)
	for e in oz:
		if is_instance_valid(e) and e.alive:
			e.take_damage(999.0, e.core_world() + Vector3(0, 0, 0.5), Vector3(0, 0, -1))
	await wait(4.0)
	ok(quest_done("cistern"), "clearing the cistern completes the side quest")
	# --- tunnels: collapse
	tp(Vector2i(31, 33))
	await wait(0.5)
	tp(Vector2i(31, 28))
	await wait(4.5)
	ok(get_tree().get_nodes_in_group("breakwalls").any(func(b): return b.kind == "rubble"), "tunnel collapses behind you")
	ok(G.level.find_path(G.level.cell_center(31, 28), G.level.cell_center(31, 36)).is_empty(), "...and the way back is cut off")
	# --- pump station door
	var pw := get_tree().get_nodes_in_group("welds").filter(func(w): return w.group == "pumpdoor")
	ok(pw.size() == 4, "pump door has 4 welds")
	for w in pw:
		w.cut(5.0)
	await wait(0.6)
	ok(not G.level.door_at(Vector2i(31, 19)).locked, "pump door opens after the welds")
	tp(Vector2i(31, 15))
	await wait(1.0)
	look_at_pt(G.level.cell_center(31, 5) + Vector3(0, 3, 0))
	await snap("h2_pump")
	# --- take the cell
	var cell: Prop = null
	for p in get_tree().get_nodes_in_group("props"):
		if p.kind == "cell":
			cell = p
	ok(cell != null and cell.freeze, "power cell sits in its cradle")
	tp(Vector2i(31, 13))
	look_at_pt(cell.global_position)
	G.player.cur = ""
	G.player._select("tether")
	await wait(0.5)
	G.player._tether_grab()
	await wait(1.5)
	ok(flag("cradle_out"), "grabbing the cell with the tether sets off the alarm")
	await wait(9.0)
	ok(G.level.door_at(Vector2i(31, 19)).locked, "...the south door slams shut")
	ok(G.enemies.filter(func(e): return is_instance_valid(e) and e.tag == "team2").size() == 4, "...and Warden team two comes in")
	# --- charges + remote on the cracked wall
	var charges := get_tree().get_nodes_in_group("charges")
	ok(charges.size() == 3, "3 breach charges with the recon team (%d)" % charges.size())
	var wallp: Vector3 = G.level.cell_center(46, 12)
	for i in 2:
		var ch: Prop = charges[i]
		ch.global_position = wallp + Vector3(0.6, 1.0 + i * 0.5, 0.3)
		ch.linear_velocity = Vector3(12, 0, 0)
	await wait(1.0)
	ok(charges[0].freeze, "a thrown charge sticks to the wall")
	tp(Vector2i(40, 13))
	await wait(0.2)
	tp(Vector2i(24, 13))
	await wait(0.4)
	G.player.give_item("detonator")
	ok(G.player.secondary == "detonator", "remote detonator swapped in (%s)" % G.player.secondary)
	tp(Vector2i(38, 12))
	await wait(0.3)
	look_at_pt(charges[0].global_position)
	G.player._toggle_mark()
	ok(charges[0].armed, "right click arms the charge you point at")
	G.player._toggle_mark()
	ok(not charges[0].armed, "...again disarms it")
	G.player._toggle_mark()
	look_at_pt(charges[1].global_position)
	G.player._toggle_mark()
	ok(G.player.marked_count() == 2, "two charges armed")
	look_at_pt(wallp)
	await snap("h3_charges")
	G.player._detonate()
	await wait(1.0)
	ok(flag("eastwall"), "the armed charges blow the cracked wall")
	ok(is_instance_valid(charges[2]) and not charges[2].dead, "the unarmed charge is still there")
	ok(not G.level.find_path(G.level.cell_center(40, 12), G.level.cell_center(52, 12)).is_empty(), "the hole is walkable")
	# --- the park, home
	tp(Vector2i(55, 4))
	await wait(1.0)
	look_at_pt(G.level.cell_center(75, 12) + Vector3(0, 2.0, 0))
	await snap("h3b_park")
	tp(Vector2i(72, 21))
	await wait(0.5)
	look_at_pt(G.level.cell_center(88, 8) + Vector3(0, 2.0, 0))
	await snap("h3c_woods")
	ok(not G.level.find_path(G.level.cell_center(49, 12), G.level.cell_center(50, 34)).is_empty(), "the park route leads from the breach to the east gate")
	var hgt := 0.0
	for x in range(55, 94):
		hgt = maxf(hgt, G.level.terrain_h((x + 0.5) * 2.5, 20.0 * 2.5))
	ok(hgt > 0.8, "the park ground rolls (max %.1f m along a line)" % hgt)
	tp(Vector2i(80, 30))
	await wait(1.5)
	ok(flag("spawned_drainbrute"), "a brute drops into the drain")
	tp(Vector2i(50, 34))
	await wait(0.5)
	ok(not G.level.door_at(Vector2i(50, 35)).locked, "drain gate unlocked after the breach")
	tp(Vector2i(48, 38))
	await wait(1.0)
	ok(G.story.quests.any(func(q): return q.id == "gen"), "back home: put the cell in the generator")
	# the cell travelled with you (it's on the tether); drop it at the socket
	if cell.held:
		G.player.release_all()
	cell.global_position = G.level.cell_center(38, 39) + Vector3(0, 0.6, 0)
	cell.linear_velocity = Vector3.ZERO
	await wait(1.0)
	ok(flag("gen_in") and flag("power_on"), "the cell powers the generator")
	await wait(22.0)
	ok(st.countdown > 0.0, "lift countdown running (%.0f s)" % st.countdown)
	ok(G.enemies.filter(func(e): return is_instance_valid(e) and e.tag == "w1").size() == 4, "first assault wave")
	tp(Vector2i(32, 45))
	look_at_pt(G.level.cell_center(42, 39) + Vector3(0, 1.0, 0))
	await snap("h4_siege")
	st.countdown = 0.5
	await wait(6.0)
	ok(flag("lift_here") and not G.level.door_at(Vector2i(42, 46)).locked, "lift arrives, door opens")
	tp(Vector2i(45, 46))
	await wait(1.0)
	ok(G.level.door_at(Vector2i(42, 46)).locked, "lift doors close for the ending")
	look_at_pt(st.npcs.okafor.global_position + Vector3(0, 1.4, 0))
	await snap("h5_lift")
	var t2 := 0.0
	while G.main.state != "done" and t2 < 60.0:
		await wait(1.0)
		t2 += 1.0
	ok(G.main.state == "done", "the ending plays and the chapter completes (%.0f s)" % t2)
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
