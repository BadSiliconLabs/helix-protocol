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
	buttons["light"] = [Vector2(s.x - 50, 135), 34.0, "LIGHT"]
	if G.main and G.main.level_def.sandbox:
		buttons["spawn"] = [Vector2(s.x - 305, 50), 34.0, "SPAWN"]
	# active mutations get their own buttons
	if pl:
		var slots_pos := [Vector2(s.x - 330 * k, s.y - 345 * k), Vector2(s.x - 450 * k, s.y - 300 * k), Vector2(s.x - 455 * k, s.y - 180 * k),
			Vector2(s.x - 570 * k, s.y - 250 * k), Vector2(s.x - 560 * k, s.y - 370 * k)]
		var n := 0
		# the tether's orbit: cycle which object is in front
		if pl.powered() and pl.held_count() >= 2:
			buttons["orbit"] = [Vector2(s.x - 210 * k, s.y - 470 * k), 40.0 * k, "ORBIT"]
		for id in Mutations.ACTIVE:
			if pl.has_mut(id):
				buttons["ab_" + id] = [slots_pos[n], 42.0 * k, str(Mutations.DEFS[id].button)]
				n += 1
		# context button: sequence at a Helix station / swap weapons
		if pl.context != "":
			buttons["use"] = [Vector2(s.x * 0.5, s.y - 150), 58.0 * k, (pl.context_target.interact_short() if pl.context == "interact" and is_instance_valid(pl.context_target) else {"helix": "SEQUENCE", "orbit": "ORBIT", "pickup": "PICK UP", "putdown": "PUT DOWN", "swap": "SWAP"}.get(pl.context, "USE"))]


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
				"light":
					if pl:
						pl.toggle_flashlight()
						queue_redraw()
				"orbit":
					if pl:
						pl.want_cycle = true
				"ab_graft", "ab_lance", "ab_slow", "ab_barrage", "ab_repulse":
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


const ICON_OF := {"fire": "fire", "fire_l": "fire", "jump": "jump", "reload": "reload", "switch": "swap",
	"nade": "nade", "restart": "restart", "pause": "pause", "inv": "inv", "spawn": "spawn", "light": "flashlight",
	"ab_graft": "graft", "ab_lance": "lance", "ab_slow": "slow", "ab_barrage": "barrage", "ab_repulse": "repulse",
	"orbit": "orbit"}
const USE_ICON := {"helix": "helix", "orbit": "grabber", "pickup": "hand", "putdown": "store", "swap": "swap", "interact": "talk"}


func _draw() -> void:
	_layout()
	var font := Ui.font()
	var s := get_viewport_rect().size
	var sc := _k()
	var pl := _player()
	# move stick: pixel ring + knob
	var jr := JOY_R * sc
	var o := joy_origin if joy_id != -1 else Vector2(170 * sc, s.y - 170 * sc)
	var ring := Ui.button_tex(jr, Ui.TEAL, false)
	draw_texture_rect(ring, Rect2((o - ring.get_size() * Ui.P * 0.5).floor(), ring.get_size() * Ui.P), false, Color(1, 1, 1, 0.75))
	var k := o
	if joy_id != -1:
		k = o + (joy_pos - joy_origin).limit_length(jr)
	var knob := Ui.button_tex(34 * sc, Ui.TEAL, true)
	draw_texture_rect(knob, Rect2((k - knob.get_size() * Ui.P * 0.5).floor(), knob.get_size() * Ui.P), false, Color(1, 1, 1, 0.85))
	# buttons
	for bname in buttons:
		var b: Array = buttons[bname]
		var c: Vector2 = b[0]
		var r: float = b[1]
		var held := btn_ids.values().has(bname)
		var col := Ui.TEAL
		var bn := str(bname)
		if bn.begins_with("ab_"):
			col = Ui.VIOLET
		elif bn == "use":
			col = Ui.BONE
		elif bn == "restart" and restart_armed > 0.0:
			col = Ui.RED
		elif bn == "nade":
			col = Ui.AMBER
		var lit: bool = held or (bn == "ab_lance" and pl2_armed()) or (bn == "light" and pl != null and pl.flashlight.visible)
		var tex := Ui.button_tex(r, col, lit)
		var tsz := tex.get_size() * Ui.P
		draw_texture_rect(tex, Rect2((c - tsz * 0.5).floor(), tsz), false)
		# icon
		var iname: String = ICON_OF.get(bn, "")
		if bn == "use" and pl:
			iname = USE_ICON.get(pl.context, "hand")
		if bn == "reload" and pl and pl.cur == "tether":
			iname = "hand"
		var label: String = b[2]
		var iscale := 3 if r < 60 * sc else 4
		if iname != "":
			var it := Ui.icon(iname)
			var isz := it.get_size() * iscale
			var show_label := r >= 55 * sc or bn == "use"
			var ip := (c - isz * 0.5 - Vector2(0, 10 if show_label else 0)).floor()
			draw_texture_rect(it, Rect2(ip, isz), false, Color(col, 0.95))
			if show_label:
				draw_string(font, (c + Vector2(-r, 26)).floor(), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, Ui.XS, Color(Ui.BONE, 0.9))
		else:
			draw_string(font, (c + Vector2(-r, 6)).floor(), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, Ui.XS, Color(Ui.BONE, 0.9))
		if bn == "nade" and pl:
			draw_string(font, (c + Vector2(r * 0.25, r * 0.85)).floor(), str(pl.grenades), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.XS, Ui.AMBER)
		if bn == "restart" and restart_armed > 0.0:
			draw_string(font, (c + Vector2(-r, r + 18)).floor(), "SURE?", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, Ui.XS, Ui.RED)
		# ability cooldown: dim the button and draw a pixel ring that fills back up
		if pl and bn.begins_with("ab_"):
			var aid := bn.substr(3)
			var cdv: float = pl.ability_cd.get(aid, 0.0)
			var full := {"graft": 0.3, "lance": Player.LANCE_CD, "slow": Player.SLOW_CD,
				"barrage": Player.BARRAGE_CD, "repulse": Player.REPULSE_CD}[aid] as float
			if cdv > 0.0:
				draw_texture_rect(Ui.button_tex(r, Color(0, 0, 0), true), Rect2((c - tsz * 0.5).floor(), tsz), false, Color(0, 0, 0, 0.55))
				var steps := 24
				var done := int(steps * (1.0 - cdv / full))
				for i in done:
					var aa := -PI * 0.5 + TAU * i / steps
					draw_rect(Rect2((c + Vector2(cos(aa), sin(aa)) * (r + 6)).floor() - Vector2(2, 2), Vector2(4, 4)), col)
