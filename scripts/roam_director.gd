class_name RoamDirector
extends Node
## Open world: keeps the island alive. When it gets quiet around the player,
## a patrol or a pack turns up somewhere out of sight (never close, never
## in the sea) and goes looking for trouble near them.

const MIX := [["warden", "warden", "shield"], ["husk", "husk", "crawler"], ["crawler", "crawler", "crawler"],
	["warden", "marksman"], ["husk", "brute"], ["ooze"], ["hunter"]]
const NEAR := 45.0
const WANT_NEAR := 5
const MAX_ALIVE := 72

var t := 20.0
var sleep_t := 0.0
## the next supply drop (first one after a minute and a half)
var drop_t := 90.0
var drops := 0
## far from the player, enemies stop thinking (and far, far away aren't drawn)
const SLEEP := 75.0
const WAKE := 65.0
const HIDE := 105.0


func _physics_process(dt: float) -> void:
	sleep_t -= dt
	if sleep_t <= 0.0:
		sleep_t = 0.5
		_sleep()
	drop_t -= dt
	if drop_t <= 0.0:
		drop_t = randf_range(170.0, 240.0)
		supply_drop()
	t -= dt
	if t > 0.0:
		return
	t = 9.0
	if not G.alive_player() or G.level == null:
		return
	var near := 0
	var alive := 0
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			alive += 1
			if e.global_position.distance_to(G.player.global_position) < NEAR:
				near += 1
	if near >= WANT_NEAR or alive >= MAX_ALIVE:
		return
	var lv: Level = G.level
	var pp: Vector3 = G.player.global_position
	for tries in 30:
		var a := randf() * TAU
		var d := randf_range(32.0, 55.0)
		var p := pp + Vector3(cos(a), 0, sin(a)) * d
		var c := lv.world_to_cell(p)
		if not lv.walkable(c) or lv.deep_water(c) or lv.ground_blocked.has(c) or not lv.is_out(c.x, c.y):
			continue
		var at := lv.cell_center(c.x, c.y)
		if at.y < -0.2:
			continue
		# out of sight
		var q := PhysicsRayQueryParameters3D.create(pp + Vector3(0, 1.6, 0), at + Vector3(0, 1.2, 0), G.L_WORLD)
		if lv.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		var mix: Array = MIX[randi() % MIX.size()]
		for i in mix.size():
			var k: String = mix[i]
			var e: Enemy = Ooze.new() if k == "ooze" else Enemy.new()
			G.main.world.add_child(e)
			e.setup(k, at + Vector3(randf_range(-1.0, 1.0), 0.05, randf_range(-1.0, 1.0)))
			e.goto = pp + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		return


func _sleep() -> void:
	if not G.alive_player():
		return
	var pp: Vector3 = G.player.global_position
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d: float = (e as Node3D).global_position.distance_to(pp)
		# (on their way to a supply drop: they keep going, seen or not)
		if e.has_meta("errand"):
			var et: float = e.get_meta("errand")
			if Time.get_ticks_msec() / 1000.0 < et and e.goto != Vector3.INF:
				e.process_mode = Node.PROCESS_MODE_INHERIT
				e.visible = d < HIDE
				continue
			e.remove_meta("errand")
		if e.process_mode == Node.PROCESS_MODE_DISABLED:
			if d < WAKE:
				e.process_mode = Node.PROCESS_MODE_INHERIT
		elif d > SLEEP:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		e.visible = d < HIDE


## A supply crate parachutes in somewhere 35-75 m away, out on open ground;
## a squad and a pack are sent for it too.
func supply_drop() -> bool:
	if not G.alive_player() or G.level == null:
		return false
	var lv: Level = G.level
	var pp: Vector3 = G.player.global_position
	for tries in 60:
		var a := randf() * TAU
		var p := pp + Vector3(cos(a), 0, sin(a)) * randf_range(35.0, 75.0)
		var c := lv.world_to_cell(p)
		if not lv.walkable(c) or lv.deep_water(c) or lv.ground_blocked.has(c) or lv.house_cells.has(c) or lv.decks.has(c) or not lv.is_out(c.x, c.y):
			continue
		var at := lv.cell_center(c.x, c.y)
		if at.y < -0.1 or lv.water_at(at + Vector3(0, 0.2, 0)) != null:
			continue
		var sd := SupplyDrop.new()
		G.main.world.add_child(sd)
		sd.setup(at)
		drops += 1
		if G.hud:
			G.hud.message("SUPPLY DROP INBOUND  -  RED SMOKE, CHECK THE MAP")
		if G.sfx:
			G.sfx.play("radio")
		# others want it too: from the far side, out of sight
		var away := (at - pp)
		away.y = 0.0
		away = away.normalized()
		for mix in [["warden", "warden", "shield"], ["husk", "crawler", "crawler"]]:
			# (the far side may be sea or a wall: fan out until there's ground to
			# come from, but never from where you're standing)
			var fc := Vector2i(-1, -1)
			for ft in 40:
				var spread := minf(PI * 0.75, 0.3 + ft * 0.06)
				var from := at + away.rotated(Vector3.UP, randf_range(-spread, spread)) * randf_range(20.0, 30.0)
				var c2 := lv.world_to_cell(from)
				if lv.walkable(c2) and not lv.deep_water(c2) and not lv.ground_blocked.has(c2) and from.distance_to(pp) > 25.0 \
						and lv.find_path(lv.cell_center(c2.x, c2.y), at).size() > 1:
					fc = c2
					break
			if fc.x < 0:
				continue
			var fp := lv.cell_center(fc.x, fc.y)
			for k in mix:
				var e: Enemy = Enemy.new()
				G.main.world.add_child(e)
				e.setup(k, fp + Vector3(randf_range(-1.2, 1.2), 0.05, randf_range(-1.2, 1.2)))
				e.goto = at + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
				e.set_meta("errand", Time.get_ticks_msec() / 1000.0 + 90.0)
		return true
	return false
