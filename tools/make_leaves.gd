extends SceneTree
## Builds textures/hd/leaves_c.png: a branch of leaves with alpha, from the
## CC0 ambientCG LeafSet024 atlas (3x3 leaves). godot --headless -s tools/make_leaves.gd -- <color.png> <opacity.png>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var col := Image.load_from_file(a[0])
	var op := Image.load_from_file(a[1])
	col.convert(Image.FORMAT_RGBA8)
	op.convert(Image.FORMAT_RGBA8)
	var S := 512
	var out := Image.create(S, S, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.18, 0.24, 0.1, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var cell := col.get_width() / 3.0
	# twigs: a stem up the middle with side branches
	var twigs: Array = [[Vector2(S * 0.5, S), Vector2(S * 0.5, S * 0.08)]]
	for k in 7:
		var y := S * (0.85 - k * 0.11)
		var side := -1.0 if k % 2 == 0 else 1.0
		twigs.append([Vector2(S * 0.5, y), Vector2(S * 0.5 + side * rng.randf_range(S * 0.25, S * 0.42), y - rng.randf_range(S * 0.08, S * 0.16))])
	for t in twigs:
		var p0: Vector2 = t[0]
		var p1: Vector2 = t[1]
		for i in 200:
			var p := p0.lerp(p1, i / 199.0)
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var q := Vector2i(p) + Vector2i(dx, dy)
					if q.x >= 0 and q.y >= 0 and q.x < S and q.y < S:
						out.set_pixelv(q, Color(0.28, 0.2, 0.12, 1.0))
	# leaves along the twigs, pointing outwards
	for n in 58:
		var t: Array = twigs[rng.randi() % twigs.size()]
		var base: Vector2 = (t[0] as Vector2).lerp(t[1], rng.randf_range(0.15, 1.0))
		var dir := ((t[1] as Vector2) - (t[0] as Vector2)).normalized().rotated(rng.randf_range(-1.1, 1.1))
		var ang := atan2(dir.y, dir.x) + PI * 0.5
		var sc := rng.randf_range(0.2, 0.32)
		var ci := rng.randi() % 9
		var src0 := Vector2((ci % 3) * cell, (ci / 3) * cell)
		var tint := rng.randf_range(0.75, 1.1)
		var half := cell * sc * 0.5
		var ctr := base + dir * half * 0.9
		var r := int(half * 1.5)
		for y in range(-r, r):
			for x in range(-r, r):
				var q := Vector2i(int(ctr.x) + x, int(ctr.y) + y)
				if q.x < 0 or q.y < 0 or q.x >= S or q.y >= S:
					continue
				# to source cell coordinates
				var lp := Vector2(x, y).rotated(-ang) / sc + Vector2(cell, cell) * 0.5
				if lp.x < 0 or lp.y < 0 or lp.x >= cell or lp.y >= cell:
					continue
				var sp := Vector2i(src0 + lp)
				if op.get_pixelv(sp).r < 0.5:
					continue
				var c := col.get_pixelv(sp)
				out.set_pixelv(q, Color(c.r * tint, c.g * tint, c.b * tint, 1.0))
	out.save_png("res://textures/hd/leaves_c.png")
	print("leaves written")
	quit()
