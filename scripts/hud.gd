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

	title = _label(54, Color(0.85, 0.92, 0.9, 0.0))
	sub = _label(24, Color(0.55, 0.95, 0.85, 0.0))
	msg = _label(22, Color(0.55, 0.95, 0.85, 0.0))
	for l in [title, sub, msg]:
		root.add_child(l)

	if G.touch_mode:
		touch = TouchControls.new()
		root.add_child(touch)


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
		am_val.text = str(w.mag)
		am_res.text = str(w.reserve)
		am_name.text = Player.WDEF[p.cur].name
		am_val.add_theme_color_override("font_color", WARN if int(w.mag) == 0 else TEAL)
	var m := 22.0
	if G.touch_mode:
		hp_panel.position = Vector2(m, 14)
		ar_panel.position = Vector2(m + hp_panel.size.x + 10, 14)
		am_panel.position = Vector2(vs.x - am_panel.size.x - 190, 14)
	else:
		hp_panel.position = Vector2(m, vs.y - hp_panel.size.y - m)
		ar_panel.position = Vector2(m + hp_panel.size.x + 12, vs.y - ar_panel.size.y - m)
		am_panel.position = Vector2(vs.x - am_panel.size.x - m, vs.y - am_panel.size.y - m)

	dmg_rect.color.a = move_toward(dmg_rect.color.a, 0.0, dt * 0.9)
	white_rect.color.a = move_toward(white_rect.color.a, 0.0, dt * 1.6)
	for h in hits:
		h[1] = float(h[1]) - dt * 0.9
	hits = hits.filter(func(h): return float(h[1]) > 0.0)
	cross.visible = p != null and p.alive and overlay == null
	cross.queue_redraw()

	title_t = maxf(0.0, title_t - dt)
	var ta := clampf(minf(title_t, 6.0 - title_t) / 1.2, 0.0, 1.0)
	title.add_theme_color_override("font_color", Color(0.85, 0.92, 0.9, ta))
	sub.add_theme_color_override("font_color", Color(0.55, 0.95, 0.85, ta))
	var ty := vs.y * (0.2 if G.touch_mode else 0.62)
	title.position = Vector2(70, ty)
	sub.position = Vector2(74, ty + 66)
	msg_t = maxf(0.0, msg_t - dt)
	msg.add_theme_color_override("font_color", Color(0.55, 0.95, 0.85, clampf(msg_t, 0.0, 1.0)))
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
		["RESTART", func(): G.main.start_game()],
		["MAIN MENU", func(): G.main.to_menu()],
	])


func show_complete(kills: int, total: int, secs: float) -> void:
	var mins := int(secs) / 60
	var s := int(secs) % 60
	var body := "Hostiles neutralised: %d / %d\nTime: %d:%02d\n\nEvac lift engaged. To be continued..." % [kills, total, mins, s]
	_screen("SECTOR CLEARED", body, Color(0.0, 0.08, 0.08, 0.7), [
		["PLAY AGAIN", func(): G.main.start_game()],
		["MAIN MENU", func(): G.main.to_menu()],
	])
