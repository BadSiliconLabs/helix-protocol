extends Node
## Level select + sandbox: godot --headless res://tests/sandbox.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func count_props(kind: String) -> int:
	var n := 0
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.kind == kind and not pr.is_queued_for_deletion():
			n += 1
	return n

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	# --- level select via the real menu buttons
	var play_btn: Button = null
	for b in G.main.menu_box.get_children():
		if b is Button and b.text == "PLAY":
			play_btn = b
	ok(play_btn != null, "main menu has PLAY")
	play_btn.pressed.emit()
	await wait(0.1)
	ok(G.main.level_box.visible and not G.main.menu_box.visible, "PLAY opens level select")
	var names := []
	for b in G.main.level_box.get_children():
		if b is Button:
			names.append(b.text)
	ok(names.has("CHAPTER 1:  CONTAINMENT BREACH") and names.has("SANDBOX:  TEST CHAMBER"), "level list %s" % str(names))
	(G.main.level_box.get_node("level_sandbox") as Button).pressed.emit()
	await wait(0.6)
	ok(G.main.state == "play" and G.main.current_level == "sandbox", "sandbox starts from level select")
	var lv: Level = G.level
	ok(lv.w == 26 and lv.h == 20, "sandbox map loaded (%dx%d)" % [lv.w, lv.h])
	ok(G.enemies.is_empty(), "sandbox starts without enemies")
	var p: Player = G.player
	var all_owned := true
	for k in Player.ORDER:
		all_owned = all_owned and p.weapons[k].owned
	ok(all_owned and p.grenades == Player.MAX_GRENADES, "sandbox loadout: every weapon + grenades")
	var consoles: Array = G.main.world.get_children().filter(func(n): return n is Spawner)
	ok(consoles.size() == 8, "8 spawner consoles")

	# --- shoot a console button: it spawns on its pad
	var wcon: Spawner = null
	var ccon: Spawner = null
	for c in consoles:
		if c.thing == "warden":
			wcon = c
		elif c.thing == "crate":
			ccon = c
	p._select("pistol")
	p.global_position = Vector3(ccon.global_position.x, 0.05, ccon.global_position.z + 4.0)
	p.velocity = Vector3.ZERO
	await wait(0.6)
	var crates0 := count_props("crate")
	var tgt := ccon.global_position + Vector3(0, 0.6, 0)
	var d := tgt - (p.global_position + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
	await get_tree().physics_frame
	p.fire_cd = 0.0
	p.touch_fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.touch_fire = false
	await wait(0.3)
	ok(count_props("crate") == crates0 + 1, "shooting the CRATE console spawns a crate (%d -> %d)" % [crates0, count_props("crate")])
	wcon.activate()
	await wait(0.2)
	ok(G.enemies.size() == 1 and G.enemies[0].kind == "warden", "WARDEN console spawns a warden")
	var w: Enemy = G.enemies[0]
	ok(w.global_position.distance_to(wcon.spawn_point()) < 1.0, "spawned on the console's pad")
	wcon.activate()
	await wait(0.05)
	ok(G.enemies.size() == 1, "console has a cooldown")

	# --- spawn menu
	p.global_position = lv.cell_center(12, 14)
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.pitch = -0.1
	await wait(0.3)
	G.hud.toggle_spawn_menu()
	ok(G.hud.spawn_menu_open() and get_tree().paused, "spawn menu opens and pauses")
	var grid: GridContainer = G.hud.spawn_panel.get_node("box/grid")
	ok(grid.get_child_count() == 16, "16 spawnable things")
	var husk_btn: Button = null
	var saw_btn: Button = null
	for b in grid.get_children():
		if b.text == "HUSK":
			husk_btn = b
		elif b.text == "SAWBLADE":
			saw_btn = b
	var saws0 := count_props("saw")
	husk_btn.pressed.emit()
	saw_btn.pressed.emit()
	saw_btn.pressed.emit()
	ok(G.enemies.size() == 2 and count_props("saw") == saws0 + 2, "menu spawns a husk and two sawblades")
	var husk: Enemy = G.enemies[1]
	var fwd := Vector3(0, 0, -1)
	ok((husk.global_position - p.global_position).dot(fwd) > 1.0, "menu spawns in front of the player")
	# toggles
	(G.hud.spawn_panel.get_node("box").find_child("toggle_god", true, false) as CheckButton).button_pressed = true
	(G.hud.spawn_panel.get_node("box").find_child("toggle_ai_off", true, false) as CheckButton).button_pressed = true
	(G.hud.spawn_panel.get_node("box").find_child("toggle_inf_ammo", true, false) as CheckButton).button_pressed = true
	ok(G.god and G.ai_off and G.inf_ammo, "sandbox toggles set")
	G.main.toggle_pause()   # pause/back while the menu is open just closes it
	ok(not G.hud.spawn_menu_open() and not get_tree().paused, "pause key closes the spawn menu")
	# god mode + AI off
	var hp0 := p.health
	p.take_damage(50.0, p.global_position)
	ok(p.health == hp0, "god mode: no damage")
	var hpos := husk.global_position
	husk.alert()
	await wait(1.5)
	ok(husk.global_position.distance_to(hpos) < 0.3, "AI off: enemies stand still")
	# infinite ammo
	p._select("smg")
	await wait(0.5)
	var mag: int = p.weapons["smg"].mag
	p.touch_fire = true
	await wait(0.6)
	p.touch_fire = false
	ok(p.weapons["smg"].mag == mag, "infinite ammo")
	# clear all
	G.main.clear_all()
	await wait(0.2)
	ok(G.enemies.is_empty() and get_tree().get_nodes_in_group("props").filter(func(n): return not n.is_queued_for_deletion()).is_empty(), "CLEAR ALL removes enemies and props")
	# restart keeps the selected level, menu goes back to chapter 1 backdrop
	G.main.start_game()
	await wait(0.4)
	ok(G.main.current_level == "sandbox" and not G.god, "restart reloads the sandbox with cheats reset")
	G.main.to_menu()
	await wait(0.3)
	G.main.start_game("ch1")
	await wait(0.4)
	ok(G.enemies.size() == 16 and G.level.w == 48, "chapter 1 still loads normally")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
