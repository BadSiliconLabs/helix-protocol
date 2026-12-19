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
var shown_nades := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _k() -> float:
	return float(G.settings.ui)


func _layout() -> void:
	var s := get_viewport_rect().size
	var k := _k()
	var pl := _player()
	shown_nades = pl.grenades if pl else 0
	buttons = {
		"fire": [Vector2(s.x - 160 * k, s.y - 170 * k), 80.0 * k, "FIRE"],
		"fire_l": [Vector2(120 * k, s.y - 360 * k), 62.0 * k, "FIRE"],
		"jump": [Vector2(s.x - 310 * k, s.y - 85 * k), 50.0 * k, "JUMP"],
		"nade": [Vector2(s.x - 335 * k, s.y - 232 * k), 42.0 * k, "NADE %d" % shown_nades],
		"reload": [Vector2(s.x - 85 * k, s.y - 340 * k), 44.0 * k, _reload_label(pl)],
		"switch": [Vector2(s.x - 210 * k, s.y - 345 * k), 44.0 * k, "SWAP"],
		"restart": [Vector2(s.x - 135, 50), 34.0, "SURE?" if restart_armed > 0.0 else "RESTART"],
		"pause": [Vector2(s.x - 50, 50), 34.0, "II"],
	}
	buttons["inv"] = [Vector2(s.x - 220, 50), 34.0, "INV"]
	if G.main and G.main.level_def.sandbox:
		buttons["spawn"] = [Vector2(s.x - 305, 50), 34.0, "SPAWN"]
	# active mutations get their own buttons
	if pl:
		var slots_pos := [Vector2(s.x - 330 * k, s.y - 345 * k), Vector2(s.x - 450 * k, s.y - 300 * k), Vector2(s.x - 455 * k, s.y - 180 * k)]
		var n := 0
		for id in ["graft", "lance", "slow"]:
			if pl.has_mut(id):
				buttons["ab_" + id] = [slots_pos[n], 42.0 * k, str(Mutations.DEFS[id].button)]
				n += 1
		# context button: sequence at a Helix station / swap weapons
		if pl.context != "":
			buttons["use"] = [Vector2(s.x * 0.5, s.y - 150), 58.0 * k, {"helix": "SEQUENCE", "swap": "SWAP", "store": "STORE", "pickup": "PICK UP", "stow": "PUT AWAY"}.get(pl.context, "USE")]


func _reload_label(pl: Player) -> String:
	if pl and pl.cur == "tether":
		return "DROP" if pl.held_body != null else "GRAB"
	return "RELOAD"


func pl2_armed() -> bool:
	var p := _player()
	return p != null and p.lance_armed


func _player() -> Player:
	if G.alive_player():
		return G.player
	return null


func _process(dt: float) -> void:
	var pl := _player()
	# redraw every frame while anything on the pad is dynamic (cooldowns, context button)
	if pl and (pl.grenades != shown_nades or _reload_label(pl) != str(buttons.get("reload", [0, 0, ""])[2]) \
			or pl.context != "" or buttons.has("use") or not pl.mutations.is_empty()):
		queue_redraw()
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
				"nade":
					if pl:
						pl.want_throw = true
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
				"spawn":
					if G.hud:
						G.hud.toggle_spawn_menu()
				"use":
					if pl:
						pl.want_use = true
				"inv":
					if G.hud:
						G.hud.toggle_inventory()
				"ab_graft", "ab_lance", "ab_slow":
					if pl:
						pl.want_ability = str(bname).substr(3)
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
		var v := (joy_pos - joy_origin) / (JOY_R * _k())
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
	var sc := _k()
	var jr := JOY_R * sc
	var o := joy_origin if joy_id != -1 else Vector2(170 * sc, s.y - 170 * sc)
	draw_circle(o, jr, Color(0, 0, 0, 0.22))
	draw_arc(o, jr, 0, TAU, 48, Color(teal, 0.35), 3.0)
	var k := o
	if joy_id != -1:
		k = o + (joy_pos - joy_origin).limit_length(jr)
	draw_circle(k, 34 * sc, Color(teal, 0.35))
	# buttons
	for bname in buttons:
		var b: Array = buttons[bname]
		var held := btn_ids.values().has(bname)
		var c: Vector2 = b[0]
		var r: float = b[1]
		var col := warn if bname == "restart" and restart_armed > 0.0 else teal
		if str(bname).begins_with("ab_"):
			col = Color(0.75, 0.6, 1.0)
		elif bname == "use":
			col = Color(0.6, 1.0, 0.75)
		var lit: bool = held or (bname == "ab_lance" and pl2_armed())
		draw_circle(c, r, Color(col, 0.35) if lit else Color(0, 0, 0, 0.28))
		draw_arc(c, r, 0, TAU, 40, Color(col, 0.55), 3.0)
		# ability cooldown: dark wedge + shrinking ring
		var pl2 := _player()
		if pl2 and str(bname).begins_with("ab_"):
			var aid := str(bname).substr(3)
			var cdv: float = pl2.ability_cd.get(aid, 0.0)
			var full := {"graft": 0.3, "lance": Player.LANCE_CD, "slow": Player.SLOW_CD}[aid] as float
			if cdv > 0.0:
				draw_circle(c, r, Color(0, 0, 0, 0.45))
				draw_arc(c, r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - cdv / full), 32, Color(col, 0.9), 4.0)
		var fs := int((22 if r > 60 * sc else 15) * sc)
		if bname == "restart" or bname == "pause" or bname == "spawn" or bname == "inv":
			fs = 15 if bname == "pause" else 12
		var label: String = b[2]
		draw_string(font, c + Vector2(-r, fs * 0.35), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(col, 0.9))
