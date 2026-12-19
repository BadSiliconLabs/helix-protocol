extends Node
## Game flow: main menu, options, pause, level loading, death and completion.

const MENU_CENTER := Vector3(77.5, 0.0, 15.0)

var world: Node3D = null
var sky: MeshInstance3D = null
var menu_cam: Camera3D = null
var hud: Hud = null
var state := "menu"
var menu_layer: CanvasLayer
var menu_box: VBoxContainer
var menu_title: Label
var menu_sub: Label
var pause_layer: CanvasLayer
var pause_box: VBoxContainer
var opt_layer: CanvasLayer
var opt_box: VBoxContainer
var opt_from := "menu"
var menu_t := 0.0
var play_time := 0.0
var total_enemies := 0
var opt_grid: GridContainer
var checkpoint := {}
var current_level := "ch1"
var level_def: Dictionary = Levels.DEFS["ch1"]
var level_box: VBoxContainer
var cp_tier := 0
var deaths := 0


func _ready() -> void:
	G.main = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	var s := Sfx.new()
	s.name = "Sfx"
	add_child(s)
	G.sfx = s
	_setup_env()
	_build_menu()
	_build_pause()
	_build_options()
	get_viewport().scaling_3d_scale = float(G.settings.res)
	_load_world(false)
	_show_menu()


# --------------------------------------------------------------- setup ----

func _add_action(action: String, keys: Array, mouse := MOUSE_BUTTON_NONE) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	if mouse != MOUSE_BUTTON_NONE:
		var mb := InputEventMouseButton.new()
		mb.button_index = mouse
		InputMap.action_add_event(action, mb)


func _setup_input() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_SPACE])
	_add_action("sprint", [KEY_SHIFT])
	_add_action("reload", [KEY_R])
	_add_action("grenade", [KEY_G])
	_add_action("grab", [KEY_T], MOUSE_BUTTON_RIGHT)
	_add_action("use", [KEY_E])
	_add_action("ability_graft", [KEY_F])
	_add_action("ability_lance", [KEY_V])
	_add_action("ability_slow", [KEY_C])
	_add_action("slot4", [KEY_4])
	_add_action("spawn_menu", [KEY_TAB, KEY_B])
	_add_action("inventory", [KEY_I])
	_add_action("fire", [KEY_CTRL], MOUSE_BUTTON_LEFT)
	_add_action("next_weapon", [KEY_Q], MOUSE_BUTTON_WHEEL_UP)
	_add_action("slot1", [KEY_1])
	_add_action("slot2", [KEY_2])
	_add_action("slot3", [KEY_3])
	_add_action("pause", [KEY_ESCAPE, KEY_P])


func _setup_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.055, 0.06)
	env.fog_enabled = true
	env.fog_light_color = Color(0.13, 0.14, 0.15)
	env.fog_density = 0.018
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	add_child(we)


# ---------------------------------------------------------------- world ----

func _load_world(actors: bool, level_id := "ch1") -> void:
	get_tree().paused = false
	_end_slowmo()
	level_def = Levels.DEFS[level_id]
	if world:
		remove_child(world)
		world.queue_free()
		world = null
	if hud:
		hud.queue_free()
		hud = null
		G.hud = null
	G.enemies.clear()
	G.player = null
	G.kills = 0
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	var lvl := Level.new()
	world.add_child(lvl)
	G.level = lvl
	lvl.build(level_def)
	var fx := Fx.new()
	world.add_child(fx)
	G.fx = fx

	sky = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 60.0
	sm.height = 120.0
	sm.radial_segments = 24
	sm.rings = 12
	sky.mesh = sm
	var skm := StandardMaterial3D.new()
	skm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skm.albedo_texture = TexGen.tex("sky")
	skm.cull_mode = BaseMaterial3D.CULL_DISABLED
	skm.set("disable_fog", true)
	sky.material_override = skm
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(sky)

	for pr in lvl.spawns.props:
		var p := Prop.new()
		world.add_child(p)
		p.setup(pr[0], pr[1])
		# occasionally stack a second crate
		if pr[0] == "crate" and randf() < 0.3:
			var p2 := Prop.new()
			world.add_child(p2)
			p2.setup("crate", pr[1])
			p2.position = p.position + Vector3(randf_range(-0.1, 0.1), 1.12, randf_range(-0.1, 0.1))
	for pk in lvl.spawns.pickups:
		spawn_pickup(pk[0], pk[1])
	for sc in level_def.get("stations", []):
		var st := HelixStation.new()
		world.add_child(st)
		st.setup(lvl.cell_center(sc.x, sc.y), level_def.get("free_helix", false))
	for gc in level_def.get("genes", []):
		spawn_pickup("gene", lvl.cell_center(gc.x, gc.y))
	for sp in level_def.spawners:
		var con := Spawner.new()
		world.add_child(con)
		var sc: Vector2i = sp[1]
		con.setup(sp[0], lvl.cell_center(sc.x, sc.y), sp[2])

	if actors:
		for e in lvl.spawns.enemies:
			var en := Enemy.new()
			world.add_child(en)
			en.setup(e[0], e[1])
		total_enemies = lvl.spawns.enemies.size()
		var pl := Player.new()
		world.add_child(pl)
		pl.setup(lvl.spawns.player, level_def.start_yaw)
		G.player = pl
		if level_def.sandbox:
			pl.give_all()
		hud = Hud.new()
		hud.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(hud)
		G.hud = hud
		menu_cam = null
	else:
		menu_cam = Camera3D.new()
		menu_cam.fov = 70.0
		world.add_child(menu_cam)
		menu_cam.current = true


func spawn_pickup(kind: String, pos: Vector3) -> Pickup:
	if world == null:
		return null
	var pk := Pickup.new()
	world.add_child(pk)
	pk.setup(kind, pos)
	return pk


## Reflex Overclock: slow the world (sound too) for `secs` of real time.
var slow_real_t := 0.0

func start_slowmo(secs: float) -> void:
	slow_real_t = secs
	Engine.time_scale = 0.2
	AudioServer.playback_speed_scale = 0.5
	G.sfx.play("slowmo_in", null, -2.0, 0.0)


func _end_slowmo() -> void:
	if slow_real_t > 0.0 or Engine.time_scale != 1.0:
		slow_real_t = 0.0
		Engine.time_scale = 1.0
		AudioServer.playback_speed_scale = 1.0


## Sandbox: spawn an enemy, prop or pickup at a point (yaw = which way an enemy faces).
func spawn_thing(kind: String, pos: Vector3, yaw := 0.0) -> void:
	if world == null:
		return
	pos.y = 0.0
	match kind:
		"warden", "husk":
			var en := Enemy.new()
			world.add_child(en)
			en.setup(kind, pos)
			en.model.rotation.y = yaw
		"health", "armor", "ammo", "grenade":
			spawn_pickup(kind, pos)
		_:
			if not Prop.KINDS.has(kind):
				return
			var p := Prop.new()
			world.add_child(p)
			p.setup(kind, pos)
	G.fx.sparks(pos + Vector3(0, 0.6, 0), Vector3.UP, 10)


## Sandbox: remove every enemy, physics prop, ragdoll, gib and grenade.
func clear_all() -> void:
	for e in G.enemies:
		if is_instance_valid(e):
			e.queue_free()
	G.enemies.clear()
	for n in get_tree().get_nodes_in_group("physics"):
		if n is Prop or n is RagdollPart or n is Grenade:
			n.queue_free()
	for n in world.get_children():
		if n is Ragdoll or n is RagdollPart:
			n.queue_free()


## Wake up enemies within earshot.
func noise(pos: Vector3, radius: float) -> void:
	for e in G.enemies:
		if is_instance_valid(e) and e.alive and not e.alerted and e.global_position.distance_to(pos) < radius:
			e.alert()


func explode(pos: Vector3, radius: float, dmg: float) -> void:
	G.fx.explosion(pos)
	G.sfx.play("explode", pos, 4.0, 0.1)
	noise(pos, 30.0)
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			var d: float = (e.global_position + Vector3(0, 0.9, 0)).distance_to(pos)
			if d < radius:
				var dir: Vector3 = ((e.global_position as Vector3) - pos).normalized()
				e.take_damage(dmg * (1.0 - d / radius), e.global_position + Vector3(0, 1.0, 0), dir)
	if G.alive_player():
		var pl: Player = G.player
		var d := (pl.global_position + Vector3(0, 0.9, 0)).distance_to(pos)
		if d < radius:
			pl.take_damage(dmg * 0.75 * (1.0 - d / radius), pos)
			pl.velocity += (pl.global_position - pos).normalized() * (1.0 - d / radius) * 8.0
		if d < radius * 3.0:
			pl.shake = minf(1.0, pl.shake + (1.0 - d / (radius * 3.0)) * 0.9)
			if hud:
				hud.flash_white((1.0 - d / (radius * 3.0)) * 0.5)
	for pr in get_tree().get_nodes_in_group("physics"):
		var rb := pr as RigidBody3D
		if rb == null or rb.get("dead") == true:
			continue
		var d := rb.global_position.distance_to(pos)
		if d >= radius:
			continue
		var dir := (rb.global_position - pos).normalized()
		rb.sleeping = false
		rb.apply_central_impulse((dir + Vector3(0, 0.6, 0)) * (1.0 - d / radius) * minf(rb.mass, 60.0) * 9.0)
		var prop := rb as Prop
		if prop:
			var amt := dmg * (1.0 - d / radius)
			# delayed so barrels chain-react in sequence
			get_tree().create_timer(randf_range(0.12, 0.3), false).timeout.connect(func():
				if is_instance_valid(prop) and not prop.dead:
					prop.take_damage(amt, prop.global_position, dir))


# ----------------------------------------------------------- game flow ----

func start_game(level_id := "") -> void:
	if level_id != "":
		current_level = level_id
	G.god = false
	G.inf_ammo = false
	G.ai_off = false
	_load_world(true, current_level)
	state = "play"
	play_time = 0.0
	deaths = 0
	cp_tier = 0
	_save_checkpoint(G.player.global_position, G.player.yaw)
	menu_layer.visible = false
	pause_layer.visible = false
	opt_layer.visible = false
	if not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.chapter(level_def.title, level_def.subtitle)
	var objective: String = level_def.objective
	get_tree().create_timer(6.5, false).timeout.connect(func():
		if hud and state == "play":
			hud.message(objective))


func to_menu() -> void:
	_end_slowmo()
	_load_world(false)
	_show_menu()


func _show_menu() -> void:
	state = "menu"
	if level_box:
		level_box.visible = false
		menu_box.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_layer.visible = true
	pause_layer.visible = false
	opt_layer.visible = false


func _save_checkpoint(pos: Vector3, yaw: float) -> void:
	var p: Player = G.player
	checkpoint = p.capture_state()
	checkpoint.pos = pos
	checkpoint.yaw = yaw
	# Second Heart regrows at every checkpoint
	p.second_heart_used = false


func check_checkpoint(c: Vector2i) -> void:
	if state != "play":
		return
	for cp in level_def.checkpoints:
		if int(cp[0]) > cp_tier and (cp[1] as Array).has(c):
			cp_tier = cp[0]
			var sc: Vector2i = cp[2]
			_save_checkpoint(G.level.cell_center(sc.x, sc.y), cp[3])
			G.sfx.play("checkpoint", null, -6.0, 0.0)
			if hud:
				hud.message("CHECKPOINT")
			return


## Bring the player back at the last checkpoint with the loadout they had
## there. The world (dead enemies, used pickups) stays as it is.
func respawn() -> void:
	if checkpoint.is_empty() or world == null:
		start_game()
		return
	if G.player != null and is_instance_valid(G.player):
		G.player.queue_free()
	var pl := Player.new()
	world.add_child(pl)
	pl.setup(checkpoint.pos, checkpoint.yaw)
	pl.restore_state(checkpoint)
	G.player = pl
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			e.alerted = false
			e.sees = false
			e.burst = 0
			e.wind = -1.0
	state = "play"
	hud.close_overlay()
	hud.message("RESPAWNED AT CHECKPOINT")
	if not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func on_player_died() -> void:
	_end_slowmo()
	deaths += 1
	state = "dead"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().create_timer(1.8, false).timeout.connect(func():
		if hud and state == "dead":
			hud.show_death())


func level_complete() -> void:
	if state != "play":
		return
	state = "done"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if G.alive_player():
		G.player.frozen = true
		G.player.touch_fire = false
	hud.show_complete(G.kills, total_enemies, play_time, deaths, G.player.mutation_count() if G.player else 0)


func toggle_pause() -> void:
	if state != "play":
		return
	if hud and hud.spawn_menu_open():
		hud.toggle_spawn_menu()
		return
	if hud and hud.helix_open():
		hud.close_helix()
		return
	if hud and hud.inventory_open():
		hud.close_inventory()
		return
	var p := not get_tree().paused
	get_tree().paused = p
	pause_layer.visible = p
	opt_layer.visible = false
	if hud and hud.touch:
		hud.touch.release_all()
	if p:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	# Android back button / app sent to background -> pause instead of quitting.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == "play":
			if opt_layer.visible:
				_close_options()
			else:
				toggle_pause()
		elif state == "menu" and opt_layer.visible:
			_close_options()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if state == "play" and not get_tree().paused:
			toggle_pause()


func _unhandled_input(e: InputEvent) -> void:
	if state != "play":
		return
	if e.is_action_pressed("spawn_menu") and level_def.sandbox and hud:
		hud.toggle_spawn_menu()
	elif e.is_action_pressed("inventory") and hud:
		hud.toggle_inventory()
	elif e.is_action_pressed("pause"):
		if opt_layer.visible:
			_close_options()
		else:
			toggle_pause()
	elif e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		if not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if sky and cam:
		sky.global_position = cam.global_position
	var vs := get_viewport().get_visible_rect().size
	if state == "menu" and menu_cam:
		menu_t += dt * 0.07
		menu_cam.position = MENU_CENTER + Vector3(cos(menu_t) * 11.0, 2.0, sin(menu_t) * 7.0)
		menu_cam.look_at(MENU_CENTER + Vector3(0, 1.8, 0))
	if state == "play" and not get_tree().paused:
		play_time += dt
	if slow_real_t > 0.0 and not get_tree().paused:
		slow_real_t -= dt / Engine.time_scale
		if slow_real_t <= 0.0:
			G.sfx.play("slowmo_out", null, -4.0, 0.0)
			_end_slowmo()
	if menu_layer.visible:
		menu_title.position = Vector2(70, vs.y * 0.16)
		menu_sub.position = Vector2(78, vs.y * 0.16 + 96)
		menu_box.position = Vector2(64, vs.y - menu_box.size.y - 50)
		level_box.position = Vector2(64, vs.y - level_box.size.y - 40)
	if pause_layer.visible:
		pause_box.position = Vector2(64, vs.y - pause_box.size.y - 50)
	if opt_layer.visible:
		opt_box.position = Vector2(70, maxf(20.0, (vs.y - opt_box.size.y) * 0.5))


# ---------------------------------------------------------------- menus ----

func _menu_label(text: String, fsize: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _shade(parent: Node) -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.02, 0.03, 0.45)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)


func _button(box: VBoxContainer, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	Hud.style_button(b, 30)
	b.pressed.connect(cb)
	box.add_child(b)


func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)
	_shade(menu_layer)
	menu_title = _menu_label("HELIX PROTOCOL", 76, Color(0.88, 0.94, 0.92))
	menu_layer.add_child(menu_title)
	menu_sub = _menu_label("MERIDIAN BIOLABS  //  SECTOR 7 CONTAINMENT", 20, Color(0.55, 0.95, 0.85))
	menu_layer.add_child(menu_sub)
	menu_box = VBoxContainer.new()
	menu_layer.add_child(menu_box)
	_button(menu_box, "PLAY", _show_levels)
	_button(menu_box, "OPTIONS", func(): _open_options("menu"))
	if not OS.has_feature("ios") and not OS.has_feature("web"):
		_button(menu_box, "QUIT", func(): get_tree().quit())
	# level select
	level_box = VBoxContainer.new()
	level_box.visible = false
	level_box.add_theme_constant_override("separation", 2)
	menu_layer.add_child(level_box)
	level_box.add_child(_menu_label("SELECT LEVEL", 30, Color(0.88, 0.94, 0.92)))
	for id in Levels.ORDER:
		var d: Dictionary = Levels.DEFS[id]
		var b := Button.new()
		b.text = d.menu_name
		b.name = "level_" + id
		Hud.style_button(b, 28)
		b.pressed.connect(func(): start_game(id))
		level_box.add_child(b)
		var bl := _menu_label("      " + str(d.blurb), 17, Color(0.55, 0.95, 0.85))
		level_box.add_child(bl)
	var back := Button.new()
	back.text = "BACK"
	Hud.style_button(back, 24)
	back.pressed.connect(func():
		level_box.visible = false
		menu_box.visible = true)
	level_box.add_child(back)


func _show_levels() -> void:
	menu_box.visible = false
	level_box.visible = true


func _build_pause() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 15
	pause_layer.visible = false
	add_child(pause_layer)
	_shade(pause_layer)
	var t := _menu_label("PAUSED", 56, Color(0.88, 0.94, 0.92))
	t.position = Vector2(70, 60)
	pause_layer.add_child(t)
	pause_box = VBoxContainer.new()
	pause_layer.add_child(pause_box)
	_button(pause_box, "RESUME", toggle_pause)
	_button(pause_box, "OPTIONS", func(): _open_options("pause"))
	_button(pause_box, "RESTART LEVEL", func(): start_game())
	_button(pause_box, "MAIN MENU", to_menu)


func _slider(label: String, key: String, lo: float, hi: float, step: float, apply: Callable) -> void:
	var cell := VBoxContainer.new()
	opt_grid.add_child(cell)
	var l := _menu_label("", 20, Color(0.75, 0.88, 0.84))
	cell.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(G.settings[key])
	s.custom_minimum_size = Vector2(380, 40)
	s.focus_mode = Control.FOCUS_NONE
	cell.add_child(s)
	var refresh := func(v: float):
		l.text = "%s:  %s" % [label, str(snappedf(v, step))]
	refresh.call(s.value)
	s.value_changed.connect(func(v: float):
		G.settings[key] = v
		refresh.call(v)
		apply.call(v))


func _build_options() -> void:
	opt_layer = CanvasLayer.new()
	opt_layer.layer = 20
	opt_layer.visible = false
	add_child(opt_layer)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.02, 0.03, 0.85)
	opt_layer.add_child(bg)
	opt_box = VBoxContainer.new()
	opt_box.add_theme_constant_override("separation", 6)
	opt_layer.add_child(opt_box)
	opt_box.add_child(_menu_label("OPTIONS", 40, Color(0.88, 0.94, 0.92)))
	opt_grid = GridContainer.new()
	opt_grid.columns = 2
	opt_grid.add_theme_constant_override("h_separation", 50)
	opt_grid.add_theme_constant_override("v_separation", 8)
	opt_box.add_child(opt_grid)
	_slider("LOOK SENSITIVITY", "sens", 0.2, 3.0, 0.05, func(_v): pass)
	_slider("FIELD OF VIEW", "fov", 60.0, 100.0, 1.0, func(v):
		if G.alive_player():
			G.player.cam.fov = v)
	_slider("RENDER SCALE", "res", 0.4, 1.0, 0.05, func(v): get_viewport().scaling_3d_scale = v)
	_slider("VOLUME", "vol", 0.0, 1.0, 0.05, func(v): G.sfx.set_volume(v))
	_slider("AIM ASSIST (TOUCH)", "assist", 0.0, 1.0, 0.1, func(_v): pass)
	_slider("BUTTON SIZE", "ui", 0.7, 1.4, 0.05, func(_v):
		if hud and hud.touch:
			hud.touch.queue_redraw())
	_toggle("VIBRATION", "vibe")
	_toggle("SHOW FPS", "fps")
	_button(opt_box, "BACK", _close_options)


func _toggle(label: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = bool(G.settings[key])
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_size_override("font_size", 20)
	c.add_theme_color_override("font_color", Color(0.75, 0.88, 0.84))
	c.add_theme_color_override("font_pressed_color", Hud.TEAL)
	c.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	c.add_theme_color_override("font_hover_pressed_color", Hud.TEAL)
	c.custom_minimum_size = Vector2(380, 44)
	c.toggled.connect(func(on: bool): G.settings[key] = on)
	opt_grid.add_child(c)


func _open_options(from: String) -> void:
	opt_from = from
	opt_layer.visible = true
	menu_layer.visible = false
	pause_layer.visible = false


func _close_options() -> void:
	opt_layer.visible = false
	G.save_settings()
	if opt_from == "menu":
		menu_layer.visible = state == "menu"
	else:
		pause_layer.visible = get_tree().paused
