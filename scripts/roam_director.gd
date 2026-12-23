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
## far from the player, enemies stop thinking (and far, far away aren't drawn)
const SLEEP := 75.0
const WAKE := 65.0
const HIDE := 105.0


func _physics_process(dt: float) -> void:
	sleep_t -= dt
	if sleep_t <= 0.0:
		sleep_t = 0.5
		_sleep()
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
			e.disturbance = pp + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		return


func _sleep() -> void:
	if not G.alive_player():
		return
	var pp: Vector3 = G.player.global_position
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d: float = (e as Node3D).global_position.distance_to(pp)
		if e.process_mode == Node.PROCESS_MODE_DISABLED:
			if d < WAKE:
				e.process_mode = Node.PROCESS_MODE_INHERIT
		elif d > SLEEP:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		e.visible = d < HIDE
