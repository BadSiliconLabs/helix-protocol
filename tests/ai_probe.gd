extends Node
## AI probe: wardens + a husk in the sandbox, logs goals/plans/states.
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(0.5)
	G.god = true
	var p: Player = G.player
	var lv: Level = G.level
	var ws: Array = []
	for k in 3:
		var e := Enemy.new()
		G.main.world.add_child(e)
		e.setup("warden", lv.cell_center(6 + k * 4, 14))
		ws.append(e)
	var h := Enemy.new()
	G.main.world.add_child(h)
	h.setup("husk", lv.cell_center(20, 16))
	p.global_position = lv.cell_center(12, 6)
	await wait(1.0)
	for e in ws:
		e.alert()
	h.alert()
	for i in 6:
		await wait(2.0)
		for e in ws:
			if not is_instance_valid(e):
				continue
			var plan: Array = e.brain.plan.map(func(x): return x.name) if e.brain else []
			print("t=%d W%d alive=%s state=%s hp=%d goal=%s plan=%s step=%d threat=%s vis=%s order=%s pos=%s" % [i * 2, e.id, e.alive, e.state, e.hp, e.brain.goal_name, str(plan), e.brain.step, (e.threat.name if e.threat else "-"), e.threat_visible, str(e.squad_order.get("type", "")), str(e.global_position.snapped(Vector3.ONE * 0.1))])
		if is_instance_valid(h):
			print("   husk alive=%s state=%s hp=%d threat=%s" % [h.alive, h.state, h.hp, (h.threat.name if h.threat else "-")])
	# pin one warden with a spear and watch the squad react
	var live: Array = ws.filter(func(x): return is_instance_valid(x) and x.alive)
	if live.size() > 0:
		var w: Enemy = live[0]
		var pipe := Prop.new()
		G.main.world.add_child(pipe)
		pipe.setup("pipe", w.global_position + Vector3(0, 1.3, 2.0))
		await get_tree().physics_frame
		pipe.global_position = w.global_position + Vector3(0, 1.3, 2.0)
		pipe.launch_spear(Vector3(0, 0, -1), 40.0)
		await wait(0.8)
		print("PIN W%d state=%s alive=%s spear_frozen=%s" % [w.id, w.state, w.alive, pipe.freeze])
		for i in 5:
			await wait(1.5)
			for e in live:
				if is_instance_valid(e):
					print("  t+%.1f W%d state=%s conscious=%s goal=%s plan=%s order=%s" % [i * 1.5, e.id, e.state, e.conscious, e.brain.goal_name, str(e.brain.plan.map(func(x): return x.name)), str(e.squad_order.get("type", ""))])
	print("SUBS ", G.hud.subs.size())
	get_tree().quit()
