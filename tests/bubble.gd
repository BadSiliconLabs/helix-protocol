extends Node
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch1")
	await wait(0.5)
	G.god = true
	var n0 := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive).size()
	await wait(25.0)
	var n1 := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive).size()
	print("BUBBLE alive at start %d, after 25 s idle at spawn %d" % [n0, n1])
	G.main.start_game("ch2")
	await wait(0.5)
	G.god = true
	n0 = G.enemies.filter(func(e): return is_instance_valid(e) and e.alive).size()
	await wait(25.0)
	n1 = G.enemies.filter(func(e): return is_instance_valid(e) and e.alive).size()
	print("BUBBLE foundry alive at start %d, after 25 s %d" % [n0, n1])
	get_tree().quit()
