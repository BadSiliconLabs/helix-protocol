extends Node
## Chapter 3 with the AI running: player (ghost) parked in each arena for a while.
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch3")
	await wait(2.0)
	var lv: Level = G.level
	var p: Player = G.player
	G.ghost = true
	for spot in [Vector2i(11, 12), Vector2i(11, 27), Vector2i(29, 8), Vector2i(32, 26), Vector2i(41, 14)]:
		p.global_position = lv.cell_center(spot.x, spot.y) + Vector3(0, 0.2, 0)
		var before := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive).size()
		await wait(12.0)
		var alive := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive)
		var states := {}
		for e in alive:
			states[e.state] = int(states.get(e.state, 0)) + 1
		var below := 0
		for e in alive:
			if e.global_position.y < -0.5:
				below += 1
		print("LIVE at %s: alive %d -> %d, states %s, under floor %d" % [spot, before, alive.size(), states, below])
	get_tree().quit()
