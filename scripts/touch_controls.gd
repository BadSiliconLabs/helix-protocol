class_name TouchControls
extends Control
## Multi-touch controls: floating move stick on the left, drag-to-look on the
## right, and buttons. Both FIRE buttons (left and right thumb) can also be
## dragged to aim while firing. RESTART needs a second tap to confirm.

const JOY_R := 90.0
const CONFIRM_TIME := 2.5

var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_pos := Vector2.ZERO
var look_ids := {}
var fire_ids := {}
var btn_ids := {}
var buttons := {}
var restart_armed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _layout() -> void:
	var s := get_viewport_rect().size
	buttons = {
		"fire": [Vector2(s.x - 160, s.y - 170), 80.0, "FIRE"],
		"fire_l": [Vector2(120, s.y - 360), 62.0, "FIRE"],
		"jump": [Vector2(s.x - 310, s.y - 85), 50.0, "JUMP"],
		"reload": [Vector2(s.x - 85, s.y - 340), 44.0, "RELOAD"],
		"switch": [Vector2(s.x - 210, s.y - 345), 44.0, "SWAP"],
		"restart": [Vector2(s.x - 135, 50), 34.0, "SURE?" if restart_armed > 0.0 else "RESTART"],
		"pause": [Vector2(s.x - 50, 50), 34.0, "II"],
	}


func _player() -> Player:
	if G.alive_player():
		return G.player
	return null


func _process(dt: float) -> void:
	if restart_armed > 0.0:
		restart_armed -= dt
		if restart_armed <= 0.0:
			queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_down(t.index, t.position)
		else:
			_up(t.index)
		queue_redraw()
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		_drag(d.index, d.position, d.relative)


func _down(i: int, p: Vector2) -> void:
	_layout()
	var pl := _player()
	for bname in buttons:
		var b: Array = buttons[bname]
		if p.distance_to(b[0]) <= float(b[1]) * 1.2:
			btn_ids[i] = bname
			match bname:
				"fire", "fire_l":
					fire_ids[i] = true
					look_ids[i] = p
					if pl:
						pl.touch_fire = true
				"jump":
					if pl:
						pl.want_jump = true
				"reload":
					if pl:
						pl.want_reload = true
				"switch":
					if pl:
						pl.want_switch = true
				"restart":
					if restart_armed > 0.0:
						restart_armed = 0.0
						G.main.start_game.call_deferred()
					else:
						restart_armed = CONFIRM_TIME
						if G.hud:
							G.hud.message("TAP RESTART AGAIN TO CONFIRM")
				"pause":
					G.main.toggle_pause()
			return
	if p.x < get_viewport_rect().size.x * 0.42 and joy_id == -1:
		joy_id = i
		joy_origin = p
		joy_pos = p
	else:
		look_ids[i] = p


func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	var pl := _player()
	if i == joy_id:
		joy_pos = p
		var v := (joy_pos - joy_origin) / JOY_R
		if pl:
			pl.touch_move = v.limit_length(1.0)
		queue_redraw()
	elif look_ids.has(i):
		if pl:
			pl.add_look(rel * 0.0045 * float(G.settings.sens))


func _up(i: int) -> void:
	var pl := _player()
	if i == joy_id:
		joy_id = -1
		if pl:
			pl.touch_move = Vector2.ZERO
	if fire_ids.has(i):
		fire_ids.erase(i)
		if pl:
			pl.touch_fire = not fire_ids.is_empty()
	look_ids.erase(i)
	btn_ids.erase(i)


func release_all() -> void:
	joy_id = -1
	fire_ids.clear()
	look_ids.clear()
	btn_ids.clear()
	restart_armed = 0.0
	var pl := _player()
	if pl:
		pl.touch_move = Vector2.ZERO
		pl.touch_fire = false
	queue_redraw()


func _draw() -> void:
	_layout()
	var font := ThemeDB.fallback_font
	var teal := Color(0.55, 0.95, 0.85)
	var warn := Color(1.0, 0.45, 0.3)
	# move stick
	var s := get_viewport_rect().size
	var o := joy_origin if joy_id != -1 else Vector2(170, s.y - 170)
	draw_circle(o, JOY_R, Color(0, 0, 0, 0.22))
	draw_arc(o, JOY_R, 0, TAU, 48, Color(teal, 0.35), 3.0)
	var k := o
	if joy_id != -1:
		k = o + (joy_pos - joy_origin).limit_length(JOY_R)
	draw_circle(k, 34, Color(teal, 0.35))
	# buttons
	for bname in buttons:
		var b: Array = buttons[bname]
		var held := btn_ids.values().has(bname)
		var c: Vector2 = b[0]
		var r: float = b[1]
		var col := warn if bname == "restart" and restart_armed > 0.0 else teal
		draw_circle(c, r, Color(col, 0.3) if held else Color(0, 0, 0, 0.28))
		draw_arc(c, r, 0, TAU, 40, Color(col, 0.55), 3.0)
		var fs := 22 if r > 60 else (12 if bname == "restart" else 15)
		var label: String = b[2]
		draw_string(font, c + Vector2(-r, fs * 0.35), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(col, 0.9))
