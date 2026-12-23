extends Node
## Enemies vault waist-high cover. godot --headless res://tests/vault_test.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch3")
	await wait(1.0)
	G.god = true
	for e in G.enemies.duplicate():
		e.queue_free()
	await wait(0.2)
	var lv: Level = G.level
	var path := lv.find_path(lv.cell_center(11, 23), lv.cell_center(11, 19))
	var crosses := false
	for i in range(1, path.size()):
		if lv.world_to_cell(path[i - 1]).y >= 22 and lv.world_to_cell(path[i]).y <= 20:
			crosses = true
	ok(crosses, "the route goes straight over the half-wall (%d waypoints)" % path.size())
	var h := Enemy.new()
	G.main.world.add_child(h)
	h.setup("husk", lv.cell_center(11, 23))
	G.player.global_position = lv.cell_center(11, 18)
	h.alert()
	h.threat = G.player
	var vaulted := false
	for i in 80:
		await wait(0.1)
		if h.vault_t > 0.0:
			vaulted = true
		if lv.world_to_cell(h.global_position).y <= 20:
			break
	ok(vaulted, "the husk vaults")
	ok(lv.world_to_cell(h.global_position).y <= 20, "...and gets over (now at %s)" % lv.world_to_cell(h.global_position))
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
