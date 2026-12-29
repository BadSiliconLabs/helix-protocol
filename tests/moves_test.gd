extends Node
## Slide, kick, ledge climbing, forgiving jumps, drops at any height, and the
## campaign carrying your loadout to the next level.
## godot --headless res://tests/moves_test.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
func put(pos: Vector3, yaw: float) -> void:
	var p: Player = G.player
	p.global_position = pos + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	p.yaw = yaw
	p.pitch = 0.0
	p.rotation.y = yaw
	p.touch_move = Vector2.ZERO
	p.touch_crouch = false
	p.mantle = []
	p.kick_cd = 0.0
	p.slide_cd = 0.0
	p.slide_t = 0.0
func clear() -> void:
	for e in G.enemies.duplicate():
		if is_instance_valid(e):
			e.free()
	G.enemies.clear()
func foe(kind: String, pos: Vector3) -> Enemy:
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup(kind, pos)
	return e
func block(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = G.L_WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	G.main.world.add_child(b)
	b.global_position = pos
	return b
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.progress_path = "user://progress_test.cfg"
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.0)
	G.god = true
	var lv: Level = G.level
	var p: Player = G.player
	clear()
	for g in ["props", "physics"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n) and n is Prop:
				n.queue_free()
	await wait(0.2)
	# --- slide (east along the open yard)
	var yd := lv.cell_center(3, 15)
	var east := -PI * 0.5
	put(yd, east)
	p.touch_move = Vector2(0, -1)
	await wait(0.6)
	var run := Vector2(p.velocity.x, p.velocity.z).length()
	p.touch_crouch = true
	await ticks(4)
	var sl := Vector2(p.velocity.x, p.velocity.z).length()
	ok(p.slide_t > 0.0 and sl > run + 2.0, "crouch while sprinting slides (%.1f -> %.1f m/s)" % [run, sl])
	p.touch_crouch = false
	await wait(0.6)
	ok(p.slide_t <= 0.0 and not p.crouching, "a tapped slide ends and you stand up")
	put(yd, east)
	p.touch_crouch = true
	p.touch_move = Vector2(0, -0.5)
	await wait(0.3)
	ok(p.slide_t <= 0.0 and p.crouching, "crouching without a run-up just crouches")
	G.ai_off = true   # (he'd step aside)
	var e := foe("warden", yd + Vector3(7.0, 0, 0))
	e.hp = 300.0
	put(yd, east)
	await ticks(3)
	p.touch_move = Vector2(0, -1)
	await wait(0.45)
	p.touch_crouch = true
	await wait(0.45)
	ok(e.hp < 300.0 and p.slide_hits.has(e), "sliding into a soldier bowls him over (hp %.0f)" % e.hp)
	clear()
	G.ai_off = false
	# --- kick
	put(yd, east)
	e = foe("warden", yd + Vector3(1.5, 0, 0))
	e.hp = 300.0
	await ticks(3)
	var x0 := e.global_position.x
	p.want_kick = true
	await wait(0.5)
	ok(e.global_position.x - x0 > 1.5, "a kick shoves him back (%.1f m)" % (e.global_position.x - x0))
	ok(e.hp < 300.0 and e.hp > 270.0, "but does little damage (hp %.0f)" % e.hp)
	clear()
	# behind you: nothing
	e = foe("warden", yd + Vector3(1.5, 0, 0))
	e.hp = 300.0
	put(yd, -east)
	await ticks(3)
	p.want_kick = true
	await ticks(4)
	ok(e.hp == 300.0, "a kick doesn't reach behind you")
	clear()
	# into a wall
	var wall := block(yd + Vector3(3.2, 1.5, 0), Vector3(0.4, 3.0, 4.0))
	e = foe("warden", yd + Vector3(1.5, 0, 0))
	e.hp = 300.0
	put(yd, east)
	await ticks(3)
	p.want_kick = true
	await wait(0.6)
	ok(e.hp < 280.0, "into a wall it hurts more (hp %.0f)" % e.hp)
	clear()
	wall.free()
	# the riot shield
	e = foe("shield", yd + Vector3(1.6, 0, 0))
	e.hp = 300.0
	e.model.rotation.y = atan2(1.0, 0.0)
	put(yd, east)
	await ticks(3)
	var at := e.global_position + Vector3(0, 1.0, 0)
	var facing := e.shield_blocks(at, Vector3(1, 0, 0))
	p.want_kick = true
	await ticks(5)
	ok(facing and not e.shield_blocks(at, Vector3(1, 0, 0)), "a kick opens a riot shield's guard")
	clear()
	# a brute doesn't care
	e = foe("brute", yd + Vector3(1.6, 0, 0))
	put(yd, east)
	await ticks(3)
	p.want_kick = true
	await ticks(5)
	ok(e.stagger_t <= 0.0, "a brute doesn't budge")
	clear()
	# a prop
	var pr := Prop.new()
	G.main.world.add_child(pr)
	pr.setup("crate", yd + Vector3(1.5, 0, 0))
	put(yd, east)
	await wait(0.4)
	x0 = pr.global_position.x
	p.want_kick = true
	await wait(0.5)
	ok(pr.global_position.x - x0 > 0.8, "a kick sends a crate off (%.1f m)" % (pr.global_position.x - x0))
	pr.queue_free()
	# --- climbing: a 2 m ledge yes, a 3 m wall no, and never through a wall
	for t in [[2.0, true], [3.0, false]]:
		var hh: float = t[0]
		var b := block(yd + Vector3(4.0, hh * 0.5, 0), Vector3(4.0, hh, 4.0))
		put(yd + Vector3(1.3, 0, 0), east)
		await ticks(3)
		p.touch_move = Vector2(0, -1)
		p.want_jump = true
		await wait(1.2)
		var up := p.global_position.y > hh - 0.2
		ok(up == bool(t[1]), "a %.0f m ledge: %s (feet at %.2f)" % [hh, "climbed" if up else "out of reach", p.global_position.y])
		b.free()
	var thin := block(yd + Vector3(2.2, 1.6, 0), Vector3(0.2, 3.2, 6.0))
	var deck := block(yd + Vector3(4.3, 0.5, 0), Vector3(4.0, 1.0, 6.0))
	put(yd + Vector3(1.3, 0, 0), east)
	await ticks(3)
	p.touch_move = Vector2(0, -1)
	p.want_jump = true
	await wait(1.0)
	ok(p.global_position.x < yd.x + 2.2, "no climbing through a wall onto a floor behind it")
	thin.free()
	deck.free()
	# --- jump forgiveness
	put(yd, east)
	await ticks(5)
	p.global_position.y += 0.35
	p.velocity.y = -4.0
	await ticks(1)
	p.want_jump = true
	var peak := 0.0
	for i in 25:
		await get_tree().physics_frame
		peak = maxf(peak, p.velocity.y)
	ok(peak > 3.5, "a jump pressed just before landing counts (%.1f)" % peak)
	await wait(0.8)
	var ledge := block(yd + Vector3(0, 1.0, 0), Vector3(2.0, 2.0, 2.0))
	put(yd + Vector3(0, 2.0, 0), east)
	await ticks(4)
	p.global_position.x += 1.6
	await ticks(3)
	var airborne := not p.is_on_floor()
	p.want_jump = true
	await ticks(2)
	ok(airborne and p.velocity.y > 3.0, "a jump just after the edge counts (%.1f)" % p.velocity.y)
	await wait(1.0)
	p.want_jump = false
	ledge.free()
	# --- touch: there is a crouch button, and letting go stands you up
	var tc := TouchControls.new()
	G.hud.add_child(tc)
	tc._layout()
	ok(tc.buttons.has("crouch") and tc.buttons.has("kick"), "touch has CROUCH and KICK")
	tc._down(3, tc.buttons.crouch[0])
	var held := p.touch_crouch
	tc._up(3)
	ok(held and not p.touch_crouch, "holding CROUCH crouches, releasing stands")
	tc.queue_free()
	# --- drops land on the floor you're fighting on
	G.main.start_game("reactor")
	await wait(1.0)
	G.god = true
	lv = G.level
	p = G.player
	clear()
	var hall := lv.cell_center(15, 20)
	e = foe("husk", hall)
	await ticks(3)
	e.take_damage(500.0, e.global_position + Vector3(0, 1, 0), Vector3(1, 0, 0))
	await wait(1.0)
	var low := 0
	for pk in get_tree().get_nodes_in_group("pickups"):
		if pk.kind == "gene" and pk.global_position.distance_to(hall) < 3.0:
			low += 1
	ok(low >= 2, "a kill in the hall (floor %.0f) drops genes on that floor (%d)" % [hall.y, low])
	var g0 := p.genes
	for pk in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pk) and pk.kind == "gene" and pk.global_position.distance_to(hall) < 3.0:
			p.global_position = pk.global_position
			await wait(0.15)
	ok(p.genes >= g0 + 2, "and they can be collected (%d -> %d)" % [g0, p.genes])
	# --- off a ledge (the hall stair's top, 6 m up)
	clear()
	e = foe("warden", Vector3(56.6, 0.0, 26.0) + Vector3(0, 0.0, 0))
	e.hp = 300.0
	await ticks(2)
	e.global_position = Vector3(56.6, -0.3, 26.0)
	e.shove(Vector3(1, 0, 0), 9.0, 5.0)
	await wait(2.0)
	ok(e.hp < 250.0, "shoved off the stair into the hall, the fall hurts (hp %.0f, y %.1f)" % [e.hp, e.global_position.y])
	# --- on to the next level with your loadout
	p.apply_mutation("adrenal")
	p.genes = 7
	p.swap_gun("shotgun")
	p.grenades = 3
	G.main.level_complete()
	await wait(0.3)
	var pg: Array = G.main.load_progress()
	ok(pg.size() == 2 and pg[0] == "yard7", "finishing saves the next level (%s)" % [pg[0] if pg.size() > 0 else "none"])
	G.main.next_level()
	await wait(1.0)
	p = G.player
	ok(G.main.current_level == "yard7" and p.secondary == "shotgun" and p.genes == 7 and p.has_mut("adrenal") and p.grenades == 3,
		"NEXT LEVEL keeps gun, genes, mutations (%s, %s, %d)" % [G.main.current_level, p.secondary, p.genes])
	p.genes = 0
	G.main.start_game()
	await wait(0.8)
	ok(G.player.genes == 7, "restarting it starts with that loadout again")
	G.main.start_game("ch1")
	await wait(0.8)
	ok(G.player.genes == 0 and G.player.secondary == "pistol", "picking a level from the list starts fresh")
	G.main.start_game(pg[0], pg[1])
	await wait(0.8)
	ok(G.player.genes == 7 and G.player.secondary == "shotgun", "CONTINUE restores the saved loadout")
	ok(Levels.next_of("ch7") == "" and Levels.next_of("island") == "", "the last chapter and side levels have no next")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.progress_path))
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
