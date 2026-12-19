class_name Hud
extends CanvasLayer
## In-game HUD: health / suit / ammo readouts, crosshair, damage direction,
## messages, chapter title, and death / completion screens.

const TEAL := Color(0.55, 0.95, 0.85)
const WARN := Color(1.0, 0.38, 0.25)

var root: Control
var hp_panel: PanelContainer
var hp_val: Label
var ar_panel: PanelContainer
var ar_val: Label
var am_panel: PanelContainer
var am_val: Label
var am_res: Label
var am_name: Label
var cross: Crosshair
var dmg_rect: ColorRect
var white_rect: ColorRect
var title: Label
var sub: Label
var title_t := 0.0
var msg: Label
var msg_t := 0.0
var touch: TouchControls
var overlay: Control
var hits: Array = []
var gr_val: Label
var fps_label: Label
var hm_t := 0.0
var hm_kill := false
var hm_head := false
var heart_t := 0.0
# sandbox spawn menu
const SPAWN_ITEMS := [["WARDEN", "warden"], ["HUSK", "husk"], ["CRATE", "crate"], ["BARREL", "barrel"],
	["SAWBLADE", "saw"], ["CARDBOARD", "cardboard"], ["CABINET", "cabinet"], ["DESK", "desk"],
	["CHAIR", "chair"], ["PIPE", "pipe"], ["CINDER BLOCK", "block"], ["PAINT CAN", "can"],
	["MEDKIT", "health"], ["SUIT CELL", "armor"], ["AMMO", "ammo"], ["GRENADES", "grenade"]]
var spawn_panel: Control
var spawn_at := Vector3.ZERO
var spawn_yaw := 0.0
var spawn_n := 0


class Crosshair extends Control:
	var hud: Hud

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.6, 1.0, 0.9, 0.85)
		draw_circle(c, 1.6, col)
		for o in [Vector2(11, 0), Vector2(-11, 0), Vector2(0, 11), Vector2(0, -11)]:
			draw_rect(Rect2(c + (o as Vector2) - Vector2(1, 1), Vector2(2, 2)), col)
		for h in hud.hits:
			var a: float = h[0]
			var t: float = h[1]
			draw_arc(c, 120.0, a - 0.35, a + 0.35, 16, Color(1, 0.15, 0.1, clampf(t, 0.0, 1.0)), 9.0)
		# tether: brackets when something grabbable is under the crosshair
		var pl = G.player
		if pl != null and is_instance_valid(pl) and (pl.tether_hint or pl.held_body != null):
			var bc := Color(0.45, 1.0, 0.9, 0.9)
			var bs := 26.0 if pl.held_body != null else 20.0
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var corner := c + Vector2(sx, sy) * bs
					draw_line(corner, corner - Vector2(sx * 8.0, 0), bc, 2.0)
					draw_line(corner, corner - Vector2(0, sy * 8.0), bc, 2.0)
		# hit marker
		if hud.hm_t > 0.0:
			var k := clampf(hud.hm_t / 0.18, 0.0, 1.0)
			var hc := Color(1.0, 0.25, 0.2, k) if hud.hm_kill else Color(1, 1, 1, k)
			var r0 := 9.0
			var r1 := 22.0 if hud.hm_head or hud.hm_kill else 17.0
			var wdt := 4.0 if hud.hm_kill else 3.0
			for dv in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var dd: Vector2 = (dv as Vector2).normalized()
				draw_line(c + dd * (r0 - 1.5), c + dd * (r1 + 1.5), Color(0, 0, 0, 0.6 * k), wdt + 3.0)
				draw_line(c + dd * r0, c + dd * r1, hc, wdt)


static func style_button(b: Button, fsize := 30) -> void:
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", Color(0.75, 0.88, 0.84))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", TEAL)
	b.custom_minimum_size = Vector2(260, fsize + 22)


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	dmg_rect = ColorRect.new()
	dmg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dmg_rect.color = Color(0.7, 0.0, 0.0, 0.0)
	dmg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dmg_rect)
	white_rect = ColorRect.new()
	white_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white_rect.color = Color(1, 0.9, 0.7, 0.0)
	white_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(white_rect)

	cross = Crosshair.new()
	cross.hud = self
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)

	var r := _panel("HEALTH")
	hp_panel = r[0]
	hp_val = r[1]
	r = _panel("SUIT")
	ar_panel = r[0]
	ar_val = r[1]
	r = _panel("")
	am_panel = r[0]
	am_val = r[1]
	var hb: HBoxContainer = am_panel.get_child(0)
	am_name = hb.get_child(0)
	am_res = _label(22, TEAL)
	hb.add_child(am_res)
	gr_val = _label(15, TEAL)
	gr_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(gr_val)
	fps_label = _label(16, Color(0.8, 0.9, 0.85))
	root.add_child(fps_label)

	title = _label(54, Color(0.85, 0.92, 0.9))
	sub = _label(24, TEAL)
	msg = _label(22, TEAL)
	for l in [title, sub, msg]:
		l.modulate.a = 0.0
		root.add_child(l)

	if G.touch_mode:
		touch = TouchControls.new()
		root.add_child(touch)
	if G.main and G.main.level_def.sandbox:
		_build_spawn_menu()


func _label(fsize: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel(caption: String) -> Array:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.03, 0.04, 0.5)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(hb)
	var t := _label(15, TEAL)
	t.text = caption
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var v := _label(44, TEAL)
	hb.add_child(t)
	hb.add_child(v)
	root.add_child(pc)
	return [pc, v]


# ------------------------------------------------------------- events ----

func damage(from: Vector3, amount: float) -> void:
	dmg_rect.color.a = minf(0.55, dmg_rect.color.a + 0.12 + amount * 0.02)
	if G.alive_player() or G.player != null:
		var p: Player = G.player
		var local := p.global_transform.basis.inverse() * (from - p.global_position)
		hits.append([atan2(local.z, local.x), 1.0])


# --------------------------------------------------------- spawn menu ----

func _build_spawn_menu() -> void:
	spawn_panel = Control.new()
	spawn_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spawn_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	spawn_panel.visible = false
	root.add_child(spawn_panel)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.03, 0.04, 0.82)
	spawn_panel.add_child(bg)
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.position = Vector2(50, 24)
	vb.add_theme_constant_override("separation", 6)
	spawn_panel.add_child(vb)
	var t := _label(34, Color(0.9, 0.95, 0.93))
	t.text = "SPAWN  -  tap to place where you're aiming"
	vb.add_child(t)
	var grid := GridContainer.new()
	grid.name = "grid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for it in SPAWN_ITEMS:
		var b := _spawn_button(it[0])
		var kind: String = it[1]
		b.pressed.connect(func(): spawn(kind))
		grid.add_child(b)
	var tg := GridContainer.new()
	tg.columns = 3
	tg.add_theme_constant_override("h_separation", 24)
	vb.add_child(tg)
	for opt in [["GOD MODE", "god"], ["INFINITE AMMO", "inf_ammo"], ["ENEMY AI OFF", "ai_off"]]:
		var c := CheckButton.new()
		c.text = opt[0]
		c.name = "toggle_" + str(opt[1])
		c.focus_mode = Control.FOCUS_NONE
		c.button_pressed = bool(G.get(opt[1]))
		c.add_theme_font_size_override("font_size", 20)
		c.add_theme_color_override("font_color", Color(0.75, 0.88, 0.84))
		c.add_theme_color_override("font_pressed_color", TEAL)
		c.add_theme_color_override("font_hover_pressed_color", TEAL)
		var key: String = opt[1]
		c.toggled.connect(func(on: bool): G.set(key, on))
		tg.add_child(c)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	for act in [["GIVE ALL WEAPONS", func():
			if G.alive_player():
				G.player.give_all()
				message("ALL WEAPONS")],
			["CLEAR ALL", func():
				G.main.clear_all()
				message("CLEARED")],
			["CLOSE", func(): toggle_spawn_menu()]]:
		var b := _spawn_button(act[0])
		b.pressed.connect(act[1])
		row.add_child(b)


func _spawn_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(250, 52)
	b.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.12, 0.13, 0.9)
	sb.border_color = Color(0.35, 0.7, 0.62)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", sb)
	var sh := sb.duplicate() as StyleBoxFlat
	sh.bg_color = Color(0.12, 0.26, 0.26, 0.95)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_color_override("font_color", Color(0.8, 0.95, 0.9))
	return b


func spawn_menu_open() -> bool:
	return spawn_panel != null and spawn_panel.visible


func toggle_spawn_menu() -> void:
	if spawn_panel == null or not G.alive_player():
		return
	var open := not spawn_panel.visible
	if open:
		# remember where the player is aiming: things spawn there
		var p: Player = G.player
		var o := p.cam.global_position
		var fwd := -p.cam.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(o, o + fwd * 25.0, G.L_WORLD | G.L_PROP | G.L_DEBRIS)
		var r := p.get_world_3d().direct_space_state.intersect_ray(q)
		spawn_at = (r.position as Vector3) - fwd * 0.7 if not r.is_empty() else o + fwd * 8.0
		var flat := Vector3(spawn_at.x - p.global_position.x, 0, spawn_at.z - p.global_position.z)
		if flat.length() < 1.5:
			spawn_at = p.global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 1.5
		spawn_yaw = atan2(fwd.x, fwd.z)
		spawn_n = 0
	spawn_panel.visible = open
	get_tree().paused = open
	if touch:
		touch.release_all()
		touch.visible = not open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Spawn one thing at the aim point; repeated spawns spiral outwards a bit.
func spawn(kind: String) -> void:
	var a := spawn_n * 2.4
	var off := Vector3(cos(a), 0, sin(a)) * minf(0.45 * spawn_n, 2.5)
	spawn_n += 1
	G.main.spawn_thing(kind, spawn_at + off, spawn_yaw)
	message("SPAWNED " + kind.to_upper())


func hitmarker(kill: bool, head: bool) -> void:
	hm_t = 0.22 if kill else 0.14
	hm_kill = kill
	hm_head = head


func close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	if touch:
		touch.release_all()
		touch.visible = true


func flash_white(a: float) -> void:
	white_rect.color.a = maxf(white_rect.color.a, a)


func message(text: String) -> void:
	msg.text = text
	msg_t = 2.5


func chapter(t1: String, t2: String) -> void:
	title.text = t1
	sub.text = t2
	title_t = 6.0


# --------------------------------------------------------------- frame ----

func _process(dt: float) -> void:
	var vs := root.get_viewport_rect().size
	var p: Player = G.player if G.player != null and is_instance_valid(G.player) else null
	if p:
		hp_val.text = str(int(ceilf(p.health)))
		hp_val.add_theme_color_override("font_color", WARN if p.health < 25.0 else TEAL)
		ar_val.text = str(int(p.armor))
		var w: Dictionary = p.weapons[p.cur]
		am_val.text = "--" if p.cur == "tether" else str(w.mag)
		am_res.text = "" if p.cur == "tether" else str(w.reserve)
		am_name.text = Player.WDEF[p.cur].name
		am_val.add_theme_color_override("font_color", WARN if int(w.mag) == 0 and p.cur != "tether" else TEAL)
		gr_val.text = "  NADES %d" % p.grenades
		# low-health heartbeat + pulsing red edge
		if p.alive and p.health < 25.0:
			heart_t -= dt
			if heart_t <= 0.0:
				heart_t = 0.85
				G.sfx.play("heart", null, -2.0, 0.0)
			dmg_rect.color.a = maxf(dmg_rect.color.a, 0.1 + 0.08 * sin(Time.get_ticks_msec() * 0.007))
	var m := 22.0
	if G.touch_mode:
		hp_panel.position = Vector2(m, 14)
		ar_panel.position = Vector2(m + hp_panel.size.x + 10, 14)
		am_panel.position = Vector2(vs.x - am_panel.size.x - (275 if spawn_panel else 190), 14)
	else:
		hp_panel.position = Vector2(m, vs.y - hp_panel.size.y - m)
		ar_panel.position = Vector2(m + hp_panel.size.x + 12, vs.y - ar_panel.size.y - m)
		am_panel.position = Vector2(vs.x - am_panel.size.x - m, vs.y - am_panel.size.y - m)

	hm_t = maxf(0.0, hm_t - dt)
	fps_label.visible = bool(G.settings.fps)
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
		fps_label.position = Vector2((vs.x - fps_label.size.x) * 0.5, 8)
	dmg_rect.color.a = move_toward(dmg_rect.color.a, 0.0, dt * 0.9)
	white_rect.color.a = move_toward(white_rect.color.a, 0.0, dt * 1.6)
	for h in hits:
		h[1] = float(h[1]) - dt * 0.9
	hits = hits.filter(func(h): return float(h[1]) > 0.0)
	cross.visible = p != null and p.alive and overlay == null and not spawn_menu_open()
	cross.queue_redraw()

	title_t = maxf(0.0, title_t - dt)
	var ta := clampf(minf(title_t, 6.0 - title_t) / 1.2, 0.0, 1.0)
	title.modulate.a = ta
	sub.modulate.a = ta
	var ty := vs.y * (0.2 if G.touch_mode else 0.62)
	title.position = Vector2(70, ty)
	sub.position = Vector2(74, ty + 66)
	msg_t = maxf(0.0, msg_t - dt)
	msg.modulate.a = clampf(msg_t, 0.0, 1.0)
	msg.position = Vector2((vs.x - msg.size.x) * 0.5, vs.y * 0.7)


# ------------------------------------------------------------- screens ----

func _screen(head: String, body: String, tint: Color, buttons: Array) -> void:
	if overlay:
		overlay.queue_free()
	if touch:
		touch.release_all()
		touch.visible = false
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = tint
	overlay.add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	vb.position = Vector2(80, root.get_viewport_rect().size.y * 0.3)
	vb.add_theme_constant_override("separation", 10)
	overlay.add_child(vb)
	var h := _label(52, Color(0.9, 0.95, 0.93))
	h.text = head
	vb.add_child(h)
	var b := _label(22, TEAL)
	b.text = body
	vb.add_child(b)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	vb.add_child(spacer)
	for bt in buttons:
		var btn := Button.new()
		btn.text = bt[0]
		style_button(btn, 30)
		btn.pressed.connect(bt[1])
		vb.add_child(btn)


func show_death() -> void:
	_screen("YOU HAVE DIED", "Subject vitals lost.", Color(0.25, 0.0, 0.0, 0.55), [
		["RESPAWN AT CHECKPOINT", func(): G.main.respawn()],
		["RESTART LEVEL", func(): G.main.start_game()],
		["MAIN MENU", func(): G.main.to_menu()],
	])


func show_complete(kills: int, total: int, secs: float, deaths: int) -> void:
	var mins := int(secs) / 60
	var s := int(secs) % 60
	var body := "Hostiles neutralised: %d / %d\nTime: %d:%02d\nDeaths: %d\n\nEvac lift engaged. To be continued..." % [kills, total, mins, s, deaths]
	_screen("SECTOR CLEARED", body, Color(0.0, 0.08, 0.08, 0.7), [
		["PLAY AGAIN", func(): G.main.start_game()],
		["MAIN MENU", func(): G.main.to_menu()],
	])
