extends Node
## Game feel: landing impact, enemy hit flash, blast flash and shockwave,
## low-health colour drain, near-miss crack, room reverb. godot --headless res://tests/juice_test.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.5)
	G.ai_off = true
	var p: Player = G.player
	var lv: Level = G.level
	# a hard landing
	p.global_position = lv.cell_center(12, 5) + Vector3(0, 7.0, 0)
	p.velocity = Vector3.ZERO
	var peak := 0.0
	for i in 120:
		await get_tree().physics_frame
		peak = maxf(peak, p.land_k)
	ok(peak > 0.5, "a hard landing dips the camera (%.2f)" % peak)
	# a small hop barely registers
	p.global_position = lv.cell_center(12, 5) + Vector3(0, 0.4, 0)
	p.land_k = 0.0
	peak = 0.0
	for i in 60:
		await get_tree().physics_frame
		peak = maxf(peak, p.land_k)
	ok(peak < 0.3, "a small drop doesn't (%.2f)" % peak)
	# enemy hit flash
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup("warden", lv.cell_center(12, 2))
	await wait(0.5)
	e.take_damage(5.0, e.global_position + Vector3(0, 1.0, 0), Vector3.FORWARD)
	ok(e.flash_t > 0.0, "an enemy flashes when hit")
	await wait(0.2)
	ok(e.flash_t <= 0.0, "...and the flash is brief")
	# a blast nearby: white flash, shake, a shockwave ring
	G.god = true
	G.main.explode(p.global_position + Vector3(2.5, 0.5, 0), 4.0, 0.0)
	await get_tree().process_frame
	ok(G.hud.white_a > 0.1, "a close blast flashes the screen (%.2f)" % G.hud.white_a)
	ok(p.shake > 0.3, "...and shakes the camera (%.2f)" % p.shake)
	ok(G.fx.rings.size() > 0, "...and throws out a shockwave ring")
	await wait(0.6)
	ok(G.fx.rings.is_empty(), "the ring fades away")
	# low health drains the colour
	G.god = false
	p.health = 12.0
	await wait(1.5)
	ok(G.main.desat.visible and G.main.desat_amt > 0.3, "low health drains the colour")
	p.health = 100.0
	await wait(1.5)
	ok(not G.main.desat.visible, "...and it comes back when healed")
	# reverb: indoors there's more echo
	ok(G.main.reverb != null and G.main.reverb.wet > 0.08, "room reverb indoors (%.2f)" % G.main.reverb.wet)
	# sprint pose
	p.sprinting = true
	p.velocity = Vector3(0, 0, -7)
	for i in 30:
		p.sprinting = true
		p.velocity = Vector3(0, p.velocity.y, -7)
		await get_tree().process_frame
	ok(p.sprint_k > 0.3, "sprinting swings the gun down (%.2f)" % p.sprint_k)
	# recorded sounds are loaded (several takes each) and replace the synth ones
	ok(G.sfx.takes.size() >= 30 and (G.sfx.takes["pistol"] as Array).size() >= 1 and (G.sfx.takes["step"] as Array).size() >= 4, "recorded sounds loaded (%d sounds)" % G.sfx.takes.size())
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
