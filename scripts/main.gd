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
var level_scroll: ScrollContainer
## how far the current touch / click has dragged the level list
var level_drag := 0.0
var cp_tier := 0
var deaths := 0


func _ready() -> void:
	Ui.apply_theme(get_viewport())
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
	apply_aa()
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
	_add_action("spawn_menu", [KEY_B])
	_add_action("inventory", [KEY_TAB, KEY_I])
	_add_action("map", [KEY_M])
	_add_action("flashlight", [KEY_L])
	_add_action("ghost", [KEY_F2])
	_add_action("fire", [], MOUSE_BUTTON_LEFT)
	_add_action("crouch", [KEY_CTRL])
	_add_action("kick", [KEY_H], MOUSE_BUTTON_MIDDLE)
	_add_action("next_weapon", [KEY_Q])
	# the wheel cycles the tether's orbit (or weapons when there's nothing to cycle)
	_add_action("wheel_up", [], MOUSE_BUTTON_WHEEL_UP)
	_add_action("wheel_down", [], MOUSE_BUTTON_WHEEL_DOWN)
	_add_action("ability_barrage", [KEY_X])
	_add_action("ability_repulse", [KEY_Z])
	# number keys pick weapons 1..4
	for i in 4:
		_add_action("slot%d" % (i + 1), [KEY_1 + i])
	_add_action("pause", [KEY_ESCAPE, KEY_P])


var world_env: Environment
var desat: ColorRect
var desat_amt := 0.0
var reverb: AudioEffectReverb


## A touch of room sound: more echo indoors, almost none under the sky.
func _setup_reverb() -> void:
	reverb = AudioEffectReverb.new()
	reverb.room_size = 0.55
	reverb.damping = 0.6
	reverb.spread = 0.8
	reverb.hipass = 0.2
	reverb.dry = 1.0
	reverb.wet = 0.1
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), reverb, 0)


func _juice_tick(dt: float) -> void:
	var p: Player = G.player if G.player != null and is_instance_valid(G.player) else null
	var want := 0.0
	if p and p.alive and state == "play":
		want = clampf((35.0 - p.health) / 35.0, 0.0, 1.0) * 0.7
	desat_amt = move_toward(desat_amt, want, dt * 1.5)
	if desat:
		desat.material.set_shader_parameter("amt", desat_amt)
		desat.visible = desat_amt > 0.01
	if reverb and p and G.level:
		var wet := 0.03 if G.level.outdoor_at(p.global_position) else 0.13
		reverb.wet = lerpf(reverb.wet, wet, minf(1.0, dt * 2.0))


## Under water: thick green murk instead of the usual haze.
func set_underwater(on: bool) -> void:
	if world_env == null:
		return
	world_env.fog_light_color = Color(0.05, 0.13, 0.11) if on else fog_col
	world_env.fog_density = 0.16 if on else fog_dens
	world_env.fog_height_density = 0.0 if on else fog_hdens


## this level's haze (restored after being under water)
var fog_col := Color(0.13, 0.14, 0.15)
var fog_dens := 0.011
var fog_hdens := 0.0


## Atmosphere per level: indoors a dark haze; out in the open, air that
## takes on the sky's colour with distance and pools in the low ground.
## Level def "fog": [colour, density, height, height density].
func _level_fog() -> void:
	if world_env == null:
		return
	var f: Array = level_def.get("fog", [])
	if f.is_empty() and level_def.has("terrain"):
		f = [Color(0.5, 0.54, 0.58), 0.004, 0.0, 0.01]
	if f.is_empty():
		f = [Color(0.13, 0.14, 0.15), 0.011, 0.0, 0.0]
	fog_col = f[0]
	fog_dens = float(f[1])
	fog_hdens = float(f[3])
	world_env.fog_light_color = fog_col
	world_env.fog_density = fog_dens
	world_env.fog_height = float(f[2])
	world_env.fog_height_density = fog_hdens


## The sky: a gradient from the horizon up, clouds drifting over it (two
## layers of noise projected on a plane overhead), a glow round the sun.
## Level def "sky": [zenith colour, horizon colour, cloud cover 0..1].
const SKY_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 zenith : source_color = vec4(0.28, 0.5, 0.82, 1.0);
uniform vec4 horizon : source_color = vec4(0.72, 0.8, 0.88, 1.0);
uniform vec4 cloud : source_color = vec4(0.96, 0.97, 1.0, 1.0);
uniform float cover = 0.4;
uniform vec3 sun_dir = vec3(0.45, 0.8, 0.35);
varying vec3 dir;
void vertex() {
	dir = VERTEX;
}
void fragment() {
	vec3 d = normalize(dir);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(horizon.rgb, zenith.rgb, pow(h, 0.55));
	if (d.y < 0.0) {
		c = horizon.rgb * 0.92;
	}
	// clouds on a plane overhead, thinning out towards the horizon
	if (d.y > 0.02) {
		vec2 p = d.xz / (d.y + 0.08) * 0.22;
		float n = texture(noise, p * 0.5 + vec2(TIME * 0.004, TIME * 0.0015)).r;
		n += 0.5 * texture(noise, p * 1.7 - vec2(TIME * 0.006, 0.0)).r;
		n /= 1.5;
		float k = smoothstep(1.0 - cover, 1.0 - cover + 0.22, n) * smoothstep(0.02, 0.25, d.y);
		// lit tops, greyer undersides
		vec3 cc = mix(cloud.rgb * 0.78, cloud.rgb, smoothstep(0.4, 0.9, n));
		c = mix(c, cc, k * 0.95);
	}
	vec3 s = normalize(sun_dir);
	float sd = max(dot(d, s), 0.0);
	c += vec3(1.0, 0.92, 0.75) * (pow(sd, 400.0) * 3.0 + pow(sd, 12.0) * 0.18);
	ALBEDO = c;
}
"""
var sky_mat: ShaderMaterial


func _sky_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = sh
	sky_mat.set_shader_parameter("noise", TexGen.macro_noise())
	sky_mat.set_shader_parameter("sun_dir", Level.SUN)
	var sk: Array = level_def.get("sky", [Color(0.42, 0.45, 0.5), Color(0.56, 0.58, 0.61), 0.85])
	sky_mat.set_shader_parameter("zenith", sk[0])
	sky_mat.set_shader_parameter("horizon", sk[1])
	sky_mat.set_shader_parameter("cover", float(sk[2]))
	sky_mat.set_shader_parameter("cloud", Color(0.96, 0.97, 1.0) if float(sk[2]) < 0.7 else Color(0.66, 0.68, 0.71))
	return sky_mat


## Anti-aliasing (MSAA): smooth edges; "off", "2x", "4x".
func apply_aa() -> void:
	get_viewport().msaa_3d = {"off": Viewport.MSAA_DISABLED, "2x": Viewport.MSAA_2X, "4x": Viewport.MSAA_4X}.get(str(G.settings.get("aa", "4x")), Viewport.MSAA_4X)


func _setup_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	world_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.055, 0.06)
	env.fog_enabled = true
	env.fog_light_color = Color(0.13, 0.14, 0.15)
	env.fog_density = 0.011
	# filmic (ACES) tone mapping: bright things roll off instead of clipping
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.2
	env.tonemap_white = 3.2
	# (ACES pales colours a little: give some back)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.04
	# bloom on glowing things (lamps, visors, helix, beams)
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	we.environment = env
	add_child(we)
	# soft pixel-stepped vignette over the 3D view (under the HUD)
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 1
	add_child(fx_layer)
	var post := ColorRect.new()
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float vig = 0.3;
void fragment() {
	// a smooth, gentle darkening towards the corners
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.42, 0.9, length(uv)) * vig);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	post.material = mat
	fx_layer.add_child(post)
	# hurt badly: the colour drains out of the world
	desat = ColorRect.new()
	desat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsh := Shader.new()
	dsh.code = """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amt = 0.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(mix(c, vec3(l) * vec3(1.05, 0.95, 0.92), amt), 1.0);
}
"""
	var dm := ShaderMaterial.new()
	dm.shader = dsh
	desat.material = dm
	desat.visible = false
	fx_layer.add_child(desat)
	fx_layer.move_child(desat, 0)
	_setup_reverb()


# ---------------------------------------------------------------- world ----

func _load_world(actors: bool, level_id := "ch1") -> void:
	get_tree().paused = false
	_end_slowmo()
	level_def = Levels.get_def(level_id)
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
	_level_fog()
	_clear_t = 0.0
	var fx := Fx.new()
	world.add_child(fx)
	G.fx = fx
	var sq := Squad.new()
	world.add_child(sq)
	G.squad = sq

	sky = MeshInstance3D.new()
	var sm := SphereMesh.new()
	# (inside the camera's far plane, outside anything a level puts in view)
	sm.radius = 140.0
	sm.height = 280.0
	sm.radial_segments = 24
	sm.rings = 12
	sky.mesh = sm
	sky.material_override = _sky_mat()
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
			p2.position = p.position + Vector3(randf_range(-0.1, 0.1), p.height + 0.02, randf_range(-0.1, 0.1))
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
			var en: Enemy = Ooze.new() if str(e[0]).begins_with("ooze") else Enemy.new()
			world.add_child(en)
			en.setup(e[0], e[1])
			en.tag = str(e[2]) if e.size() > 2 else ""
		total_enemies = lvl.spawns.enemies.size()
		var pl := Player.new()
		world.add_child(pl)
		pl.setup(lvl.spawns.player, level_def.start_yaw)
		G.player = pl
		if level_def.sandbox:
			pl.give_all()
		G.spectator = level_def.get("spectator", false)
		G.ghost = G.spectator
		if G.spectator:
			world.add_child(ArenaDirector.new())
		if level_def.get("open_world", false):
			world.add_child(RoamDirector.new())
		if level_def.has("story"):
			var st := Story.new()
			world.add_child(st)
			st.setup(level_def.story)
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


## Something falls out of `pos` (a kill, a broken crate): it lands on the
## floor under it, whatever height that is.
func drop_pickup(kind: String, pos: Vector3) -> Pickup:
	if world == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.8, 0), pos - Vector3(0, 25.0, 0), G.L_WORLD)
	var r := world.get_world_3d().direct_space_state.intersect_ray(q)
	return spawn_pickup(kind, r.position if not r.is_empty() else pos)


## Reflex Overclock: slow the world (sound too) for `secs` of real time.
var slow_real_t := 0.0

func start_slowmo(secs: float) -> void:
	slow_real_t = secs
	Engine.time_scale = 0.2
	AudioServer.playback_speed_scale = 0.5
	G.sfx.play("slowmo_in", null, -2.0, 0.0)


## Hitstop: a split-second freeze on a big hit, so kills land with weight.
var hitstop_t := 0.0


func hitstop(secs: float) -> void:
	if slow_real_t > 0.0 or get_tree().paused or hitstop_t > 0.0:
		return
	hitstop_t = secs
	Engine.time_scale = 0.06


func _end_slowmo() -> void:
	if slow_real_t > 0.0 or Engine.time_scale != 1.0:
		slow_real_t = 0.0
		Engine.time_scale = 1.0
		AudioServer.playback_speed_scale = 1.0


## Sandbox: spawn an enemy, prop or pickup at a point (yaw = which way an enemy faces).
func spawn_thing(kind: String, pos: Vector3, yaw := 0.0) -> void:
	if world == null:
		return
	pos.y = G.level.terrain_h(pos.x, pos.z) if G.level else 0.0
	match kind:
		"warden", "husk", "brute", "crawler", "shield", "marksman", "hunter", "ooze", "ooze_spit", "ooze_armor":
			var en: Enemy = Ooze.new() if kind.begins_with("ooze") else Enemy.new()
			world.add_child(en)
			en.setup(kind, pos)
			en.model.rotation.y = yaw
		"health", "armor", "ammo", "grenade", "pistol", "smg", "shotgun", "rifle":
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
	# a ghost's own noises go unheard
	if G.ghost and G.alive_player() and G.player.global_position.distance_to(pos) < 3.0:
		return
	for e in G.enemies:
		if is_instance_valid(e) and e.alive and e.global_position.distance_to(pos) < radius:
			# they know roughly where it came from: worth a look
			if e.threat == null:
				e.disturbance = pos
			if not e.alerted:
				e.alert()


func explode(pos: Vector3, radius: float, dmg: float) -> void:
	G.fx.explosion(pos)
	G.sfx.play("explode", pos, 4.0, 0.1)
	noise(pos, 30.0)
	for e in G.enemies:
		if is_instance_valid(e) and e.alive and e is Ooze and (e as Ooze).center().distance_to(pos) < (e as Ooze).radius:
			(e as Ooze).inner_blast(dmg)
			continue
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
			if hud and d < radius * 1.6:
				hud.white_a = maxf(hud.white_a, 0.45 * (1.0 - d / (radius * 1.6)))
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
		var prop := rb as Prop
		# pipes near a blast mostly go flying end first: shrapnel spears
		if prop and prop.kind == "pipe" and d < radius * 0.85 and randf() < 0.75:
			prop.blast_spear(dir, 1.0 - d / radius)
			continue
		rb.apply_central_impulse((dir + Vector3(0, 0.6, 0)) * (1.0 - d / radius) * minf(rb.mass, 60.0) * 9.0)
		if prop:
			var amt := dmg * (1.0 - d / radius)
			# delayed so barrels chain-react in sequence
			var pid := prop.get_instance_id()
			get_tree().create_timer(randf_range(0.12, 0.3), false).timeout.connect(func():
				var pr2 = instance_from_id(pid)
				if pr2 != null and is_instance_valid(pr2) and not pr2.dead:
					pr2.take_damage(amt, pr2.global_position, dir))


# ----------------------------------------------------------- game flow ----

## The loadout this level was entered with ({}: the standard one). Restarting
## the level starts from it again.
var entry_state := {}
var progress_path := "user://progress.cfg"


## On to the next level of the campaign, with what you're carrying.
func next_level() -> void:
	var nx := Levels.next_of(current_level)
	if nx != "":
		start_game(nx, entry_next)


## The campaign's saved position: [level id, loadout], or [] when there's none.
func load_progress() -> Array:
	var cf := ConfigFile.new()
	if cf.load(progress_path) != OK:
		return []
	var id := str(cf.get_value("p", "level", ""))
	var st = cf.get_value("p", "state", {})
	if not Levels.CAMPAIGN.has(id) or not st is Dictionary or not (st as Dictionary).has("weapons"):
		return []
	return [id, st]


var entry_next := {}


func _save_progress(id: String, st: Dictionary) -> void:
	var cf := ConfigFile.new()
	cf.set_value("p", "level", id)
	cf.set_value("p", "state", st)
	cf.save(progress_path)


func start_game(level_id := "", carry := {}) -> void:
	set_underwater(false)
	if level_id != "":
		current_level = level_id
		entry_state = carry
	G.god = false
	G.inf_ammo = false
	G.ai_off = false
	_load_world(true, current_level)
	if not entry_state.is_empty():
		G.player.restore_state(entry_state)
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
	var tip := str(level_def.get("tip_touch" if G.touch_mode else "tip", ""))
	if tip != "":
		get_tree().create_timer(12.0, false).timeout.connect(func():
			if hud and state == "play":
				hud.message(tip))


func to_menu() -> void:
	_end_slowmo()
	_load_world(false)
	_show_menu()


func _show_menu() -> void:
	state = "menu"
	if continue_btn:
		var pg := load_progress()
		continue_btn.visible = not pg.is_empty()
		if not pg.is_empty():
			continue_btn.text = "CONTINUE:  " + str(Levels.get_def(pg[0]).title)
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


## Story levels: save right here (the story's own checkpoints).
func story_checkpoint() -> void:
	if state != "play" or not G.alive_player():
		return
	_save_checkpoint(G.player.global_position, G.player.yaw)
	G.sfx.play("checkpoint", null, -6.0, 0.0)
	if hud:
		hud.message("CHECKPOINT")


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
	set_underwater(false)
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
	var nx := Levels.next_of(current_level)
	if nx != "" and G.alive_player():
		entry_next = G.player.carry_state()
		_save_progress(nx, entry_next)
	hud.show_complete(G.kills, total_enemies, play_time, deaths, G.player.mutation_count() if G.player else 0)


func toggle_pause() -> void:
	if state != "play":
		return
	if hud and hud.map_open():
		hud.close_map()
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
	if hud and hud.touch:
		hud.touch.visible = not p
	if hud:
		hud.painter.visible = not p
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
		if state == "play" and not get_tree().paused and not G.no_autopause:
			toggle_pause()


## Inventory is caught before the GUI: Tab would otherwise just move button focus.
func _input(e: InputEvent) -> void:
	if state == "menu" and level_box and level_box.visible:
		_drag_levels(e)
	if state == "play" and e.is_action_pressed("ghost") and not e.is_echo():
		G.ghost = not G.ghost
	if state == "play" and hud and e.is_action_pressed("inventory") and not e.is_echo():
		hud.toggle_inventory()
		get_viewport().set_input_as_handled()
	elif state == "play" and hud and e.is_action_pressed("map") and not e.is_echo():
		hud.toggle_map()
		get_viewport().set_input_as_handled()
	elif state == "play" and hud and hud.map_open() and e is InputEventKey and e.pressed and not e.is_echo():
		# (any key closes the map)
		hud.close_map()
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if state != "play":
		return
	if e.is_action_pressed("spawn_menu") and level_def.sandbox and hud:
		hud.toggle_spawn_menu()
	elif e.is_action_pressed("pause"):
		if opt_layer.visible:
			_close_options()
		else:
			toggle_pause()
	elif e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		if not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Automatic resolution: when frames run slow the 3D render scale drops (to
## 50%), and creeps back up to the chosen scale when there's headroom.
var _ft := 0.0
var _ft_n := 0
var _res_t := 0.0


func _auto_res(dt: float) -> void:
	if not G.settings.get("autores", true) or state != "play" or get_tree().paused:
		return
	_ft += dt
	_ft_n += 1
	_res_t += dt
	if _res_t < 1.5:
		return
	var avg := _ft / maxf(_ft_n, 1)
	_ft = 0.0
	_ft_n = 0
	_res_t = 0.0
	var vp := get_viewport()
	var top := float(G.settings.res)
	var cur := vp.scaling_3d_scale
	if avg > 1.0 / 45.0:
		cur = maxf(0.5, cur - (0.1 if avg > 1.0 / 30.0 else 0.05))
	elif avg < 1.0 / 57.0:
		cur = minf(top, cur + 0.05)
	if absf(cur - vp.scaling_3d_scale) > 0.001:
		vp.scaling_3d_scale = cur


## Challenge levels ("clear_all"): done when the last hostile is down.
var _clear_t := 0.0


func _check_cleared(dt: float) -> void:
	if state != "play" or not level_def.get("clear_all", false):
		return
	_clear_t += dt
	if _clear_t < 2.0 or int(_clear_t * 2.0) == int((_clear_t - dt) * 2.0):
		return
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			return
	if hud:
		hud.message("HOUSE CLEAR")
	level_complete()


func _process(dt: float) -> void:
	_auto_res(dt)
	_check_cleared(dt)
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
	_juice_tick(dt / maxf(Engine.time_scale, 0.01))
	if hitstop_t > 0.0:
		hitstop_t -= dt / Engine.time_scale
		if hitstop_t <= 0.0:
			hitstop_t = 0.0
			Engine.time_scale = 0.2 if slow_real_t > 0.0 else 1.0
	if slow_real_t > 0.0 and not get_tree().paused:
		slow_real_t -= dt / Engine.time_scale
		if slow_real_t <= 0.0:
			G.sfx.play("slowmo_out", null, -4.0, 0.0)
			_end_slowmo()
	if menu_layer.visible:
		var ty := floorf(vs.y * 0.08)
		menu_title.position = Vector2(64, ty)
		menu_sub.position = Vector2(64, ty + 84)
		var tagn: Control = menu_layer.get_node("tag")
		tagn.position = Vector2(68, ty + 172)
		var logo: Control = menu_layer.get_node("logo")
		logo.visible = false
		# the level list is tall: the title steps aside while it's open
		for n in [menu_title, menu_sub, tagn]:
			n.visible = not level_box.visible
		var vern: Control = menu_layer.get_node("ver")
		vern.position = Vector2(vs.x - vern.size.x - 20, vs.y - 34)
		menu_box.position = Vector2(64, floorf(vs.y - menu_box.size.y - 40))
		# the scroll area takes whatever height the screen has left
		var list_h := maxf(120.0, vs.y - 16.0 - 24.0 - 130.0)
		level_scroll.custom_minimum_size = Vector2(minf(600.0, vs.x - 96.0), list_h)
		level_box.size = Vector2.ZERO
		level_box.position = Vector2(64, maxf(16.0, floorf(vs.y - level_box.size.y - 24)))
	if pause_layer.visible:
		pause_box.position = Vector2(64, floorf(vs.y - pause_box.size.y - 40))
	if opt_layer.visible:
		var fr: Control = opt_layer.get_node("frame")
		fr.position = Vector2(floorf((vs.x - fr.size.x) * 0.5), maxf(10.0, floorf((vs.y - fr.size.y) * 0.5)))


# ---------------------------------------------------------------- menus ----

class HelixLogo extends Control:
	## spinning pixel DNA strand beside the title
	var t := 0.0

	func _process(dt: float) -> void:
		t += dt
		queue_redraw()

	func _draw() -> void:
		var cy := size.y * 0.5
		for i in 22:
			var x := float(i * 12)
			var a := t * 1.8 + i * 0.45
			var y1 := sin(a) * 30.0
			var front := cos(a) > 0.0
			var ca := Color(Ui.TEAL, 1.0 if front else 0.35)
			var cb := Color(Ui.VIOLET, 0.35 if front else 1.0)
			if i % 2 == 0:
				var top := minf(y1, -y1)
				draw_rect(Rect2(x + 1, cy + top, 3, absf(y1 * 2.0)), Color(Ui.MUTED, 0.3))
			draw_rect(Rect2(Vector2(x, cy + y1 - 3).floor(), Vector2(6, 6)), ca)
			draw_rect(Rect2(Vector2(x, cy - y1 - 3).floor(), Vector2(6, 6)), cb)


func _menu_label(text: String, fsize: int, col: Color) -> Label:
	return Ui.label(text, fsize, col)


func _shade(parent: Node) -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.02, 0.03, 0.35)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	# darker band behind the menu column
	var band := ColorRect.new()
	band.color = Color(0.0, 0.03, 0.04, 0.55)
	band.position = Vector2.ZERO
	band.size = Vector2(640, 4000)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(band)
	var edge := ColorRect.new()
	edge.color = Color(Ui.TEAL, 0.35)
	edge.position = Vector2(640, 0)
	edge.size = Vector2(3, 4000)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(edge)


func _button(box: VBoxContainer, text: String, cb: Callable, accent := Ui.TEAL) -> Button:
	var b := Ui.make_button(text, accent, Ui.SM, 420)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	box.add_child(b)
	return b


var continue_btn: Button


func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)
	_shade(menu_layer)
	menu_title = _menu_label("HELIX", 80, Ui.TEAL)
	menu_layer.add_child(menu_title)
	menu_sub = _menu_label("PROTOCOL", 80, Ui.BONE)
	menu_layer.add_child(menu_sub)
	var tag := _menu_label("MERIDIAN BIOLABS  //  SECTOR 7 CONTAINMENT", Ui.XS, Ui.MUTED)
	tag.name = "tag"
	menu_layer.add_child(tag)
	var logo := HelixLogo.new()
	logo.name = "logo"
	logo.size = Vector2(270, 90)
	menu_layer.add_child(logo)
	var ver := _menu_label("HELIX OS 3.29", Ui.XS, Color(Ui.MUTED, 0.6))
	ver.name = "ver"
	menu_layer.add_child(ver)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 8)
	menu_layer.add_child(menu_box)
	continue_btn = _button(menu_box, "CONTINUE", func():
		var pg := load_progress()
		if not pg.is_empty():
			start_game(pg[0], pg[1]))
	_button(menu_box, "PLAY", _show_levels)
	_button(menu_box, "OPTIONS", func(): _open_options("menu"))
	if not OS.has_feature("ios") and not OS.has_feature("web"):
		_button(menu_box, "QUIT", func(): get_tree().quit(), Ui.RED)
	# level select
	level_box = VBoxContainer.new()
	level_box.visible = false
	level_box.add_theme_constant_override("separation", 6)
	menu_layer.add_child(level_box)
	level_box.add_child(_menu_label("SELECT LEVEL", Ui.MD, Ui.BONE))
	# the list scrolls (drag it on touch screens); title and BACK stay put
	level_scroll = ScrollContainer.new()
	level_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	level_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	level_scroll.scroll_deadzone = 14
	level_scroll.custom_minimum_size = Vector2(600, 300)
	# a wide, visible bar to grab
	var vb := level_scroll.get_v_scroll_bar()
	vb.custom_minimum_size = Vector2(18, 0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(Ui.MUTED, 0.18)
	track.set_corner_radius_all(6)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(Ui.TEAL, 0.75)
	grab.set_corner_radius_all(6)
	vb.add_theme_stylebox_override("scroll", track)
	vb.add_theme_stylebox_override("grabber", grab)
	vb.add_theme_stylebox_override("grabber_highlight", grab)
	vb.add_theme_stylebox_override("grabber_pressed", grab)
	level_box.add_child(level_scroll)
	var level_list := VBoxContainer.new()
	level_list.add_theme_constant_override("separation", 6)
	level_scroll.add_child(level_list)
	for id in Levels.ORDER:
		var d: Dictionary = Levels.get_def(id)
		var b := Ui.make_button(d.menu_name, Ui.VIOLET if d.sandbox else Ui.TEAL, Ui.SM, 560)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.name = "level_" + id
		# (a drag that started on a button scrolls the list; it doesn't pick)
		b.pressed.connect(func():
			if level_drag < 14.0:
				start_game(id))
		level_list.add_child(b)
		var bl := _menu_label("   " + str(d.blurb), Ui.XS, Ui.MUTED)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD
		bl.custom_minimum_size = Vector2(560, 0)
		level_list.add_child(bl)
	var back := Ui.make_button("BACK", Ui.BONE, Ui.SM, 200)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func():
		level_box.visible = false
		menu_box.visible = true)
	level_box.add_child(back)


## Drag the level list with a finger (or the mouse held down).
func _drag_levels(e: InputEvent) -> void:
	if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed):
		level_drag = 0.0
		return
	var dy := 0.0
	var at := Vector2.ZERO
	if e is InputEventScreenDrag:
		dy = e.relative.y
		at = e.position
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) and not DisplayServer.is_touchscreen_available():
		dy = e.relative.y
		at = e.position
	else:
		return
	if not level_scroll.get_global_rect().grow(40.0).has_point(at):
		return
	level_drag += absf(dy)
	if level_drag >= 14.0:
		level_scroll.scroll_vertical -= int(dy)


func _show_levels() -> void:
	menu_box.visible = false
	level_box.visible = true
	level_scroll.scroll_vertical = 0


func _build_pause() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 15
	pause_layer.visible = false
	add_child(pause_layer)
	_shade(pause_layer)
	var t := _menu_label("PAUSED", Ui.XL, Ui.BONE)
	t.position = Vector2(64, 50)
	pause_layer.add_child(t)
	var st := _menu_label("HELIX OS  //  OVERLAY SUSPENDED", Ui.XS, Ui.MUTED)
	st.position = Vector2(68, 124)
	pause_layer.add_child(st)
	pause_box = VBoxContainer.new()
	pause_box.add_theme_constant_override("separation", 8)
	pause_layer.add_child(pause_box)
	_button(pause_box, "RESUME", toggle_pause)
	_button(pause_box, "OPTIONS", func(): _open_options("pause"))
	var gb := _button(pause_box, "GHOST MODE (DEBUG): OFF", func(): pass, Ui.VIOLET)
	gb.pressed.connect(func():
		G.ghost = not G.ghost
		gb.text = "GHOST MODE (DEBUG): " + ("ON" if G.ghost else "OFF"))
	_button(pause_box, "RESTART LEVEL", func(): start_game(), Ui.AMBER)
	_button(pause_box, "MAIN MENU", to_menu, Ui.RED)


func _slider(label: String, key: String, lo: float, hi: float, step: float, apply: Callable) -> void:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	opt_grid.add_child(cell)
	var l := _menu_label("", Ui.XS, Ui.MUTED)
	cell.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(G.settings[key])
	s.custom_minimum_size = Vector2(400, 36)
	s.focus_mode = Control.FOCUS_NONE
	Ui.style_slider(s)
	cell.add_child(s)
	var refresh := func(v: float):
		l.text = "%s   %s" % [label, str(snappedf(v, step))]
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
	bg.color = Color(0.0, 0.02, 0.03, 0.82)
	opt_layer.add_child(bg)
	var frame := PanelContainer.new()
	frame.name = "frame"
	frame.add_theme_stylebox_override("panel", Ui.frame(Ui.TEAL, Color(0.02, 0.06, 0.07, 0.92), 0.6, true, 16))
	opt_layer.add_child(frame)
	opt_box = VBoxContainer.new()
	opt_box.add_theme_constant_override("separation", 10)
	frame.add_child(opt_box)
	opt_box.add_child(_menu_label("OPTIONS", Ui.MD, Ui.BONE))
	opt_grid = GridContainer.new()
	opt_grid.columns = 2
	opt_grid.add_theme_constant_override("h_separation", 48)
	opt_grid.add_theme_constant_override("v_separation", 10)
	opt_box.add_child(opt_grid)
	_slider("LOOK SENSITIVITY", "sens", 0.2, 3.0, 0.05, func(_v): pass)
	_slider("FIELD OF VIEW", "fov", 60.0, 100.0, 1.0, func(v):
		if G.alive_player():
			G.player.cam.fov = v)
	_slider("RENDER SCALE", "res", 0.4, 1.0, 0.05, func(v): get_viewport().scaling_3d_scale = v)
	_slider("VOLUME", "vol", 0.0, 1.0, 0.05, func(v): G.sfx.set_volume(v))
	_slider("MUSIC", "music", 0.0, 1.0, 0.05, func(v): G.sfx.set_music_volume(v))
	_slider("AIM SLOWDOWN (TOUCH)", "aim_slow", 0.0, 1.0, 0.1, func(_v): pass)
	_slider("HUD SIZE", "hud", 0.5, 1.0, 0.05, func(_v): pass)
	_slider("BUTTON SIZE", "ui", 0.7, 1.4, 0.05, func(_v):
		if hud and hud.touch:
			hud.touch.queue_redraw())
	_toggle("VIBRATION", "vibe")
	_toggle("SHOW FPS", "fps")
	_toggle("FLUID OOZE (SDF)", "ooze_sdf")
	_toggle("AUTO RESOLUTION", "autores")
	_toggle("LASER SIGHT", "laser")
	_aa_button()
	# lighting quality: cycles classic -> dynamic -> high
	var lname := {"classic": "CLASSIC (BAKED)", "dynamic": "DYNAMIC", "high": "DYNAMIC HIGH"}
	var lb := Ui.make_button("LIGHTING: " + str(lname.get(G.settings.light, "DYNAMIC")), Ui.AMBER, Ui.XS, 400)
	lb.name = "lighting"
	opt_grid.add_child(lb)
	var lnote := _menu_label("", Ui.XS, Color(Ui.MUTED, 0.8))
	lnote.name = "lighting_note"
	opt_grid.add_child(lnote)
	lb.pressed.connect(func():
		var order := ["classic", "dynamic", "high"]
		G.settings.light = order[(order.find(G.settings.light) + 1) % order.size()]
		lb.text = "LIGHTING: " + str(lname[G.settings.light])
		lnote.text = "APPLIES WHEN A LEVEL STARTS" if state != "menu" else ""
		if state == "menu":
			# rebuild the menu backdrop so the change shows right away
			_load_world(false))
	var back := Ui.make_button("BACK", Ui.BONE, Ui.SM, 240)
	back.pressed.connect(_close_options)
	opt_box.add_child(back)


func _aa_button() -> void:
	var names := {"off": "OFF", "2x": "2X", "4x": "4X"}
	var b := Ui.make_button("ANTI-ALIASING: " + str(names.get(str(G.settings.aa), "4X")), Ui.AMBER, Ui.XS, 400)
	b.pressed.connect(func():
		var order := ["off", "2x", "4x"]
		G.settings.aa = order[(order.find(str(G.settings.aa)) + 1) % order.size()]
		b.text = "ANTI-ALIASING: " + str(names[G.settings.aa])
		apply_aa()
		G.save_settings())
	opt_grid.add_child(b)


func _toggle(label: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = bool(G.settings[key])
	Ui.style_check(c)
	c.custom_minimum_size = Vector2(400, 44)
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
