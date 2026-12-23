class_name ArenaDirector
extends Node
## Spectator arena: keeps the battle going. When a side runs low, a fresh
## squad (or pack) comes in from its edge of the map.

const SOLDIER_GATES := [Vector2i(1, 8), Vector2i(1, 9), Vector2i(1, 18), Vector2i(1, 19), Vector2i(5, 1), Vector2i(5, 26)]
const MONSTER_GATES := [Vector2i(38, 6), Vector2i(38, 7), Vector2i(38, 13), Vector2i(38, 14), Vector2i(38, 20), Vector2i(38, 21)]
const SOLDIER_MIX := ["warden", "warden", "warden", "shield", "marksman"]
const MONSTER_MIX := ["husk", "husk", "crawler", "crawler", "crawler", "brute", "ooze"]
const MIN_SOLDIERS := 5
const MIN_MONSTERS := 6

var t := 3.0
var wave := 0


func _physics_process(dt: float) -> void:
	t -= dt
	if t > 0.0:
		return
	t = 4.0
	var soldiers := 0
	var monsters := 0
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			if e.kind == "warden":
				soldiers += 1
			else:
				monsters += 1
	if soldiers < MIN_SOLDIERS:
		_send(SOLDIER_GATES, SOLDIER_MIX, 4, Vector2i(8, 14))
		_tell("SOLDIER REINFORCEMENTS")
	if monsters < MIN_MONSTERS:
		_send(MONSTER_GATES, MONSTER_MIX, 5, Vector2i(20, 14))
		_tell("MORE CREATURES")


func _send(gates: Array, mix: Array, n: int, rally: Vector2i) -> void:
	wave += 1
	var g0: int = randi() % gates.size()
	for i in n:
		var c: Vector2i = gates[(g0 + i) % gates.size()]
		var k: String = mix[randi() % mix.size()]
		var e: Enemy = Ooze.new() if k == "ooze" else Enemy.new()
		G.main.world.add_child(e)
		e.setup(k, G.level.cell_center(c.x, c.y) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)))
		e.alert()
		e.disturbance = G.level.cell_center(rally.x, rally.y)


func _tell(s: String) -> void:
	if G.hud:
		G.hud.message(s)
