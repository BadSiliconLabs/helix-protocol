extends SceneTree
## Builds textures/hd/needles_c.png: a pine bough (twig + needles) with alpha.
## godot --headless -s tools/make_needles.gd
func _init() -> void:
	var S := 512
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.2, 0.1, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var twigs: Array = [[Vector2(S * 0.5, S), Vector2(S * 0.5, 0.0)]]
	for k in 9:
		var y := S * (0.92 - k * 0.1)
		for side in [-1.0, 1.0]:
			twigs.append([Vector2(S * 0.5, y), Vector2(S * 0.5 + side * S * rng.randf_range(0.28, 0.45) * (1.0 - k * 0.05), y - S * rng.randf_range(0.06, 0.12))])
	for t in twigs:
		var a: Vector2 = t[0]
		var b: Vector2 = t[1]
		var n := int(a.distance_to(b))
		var dir := (b - a).normalized()
		for i in n:
			var p := a.lerp(b, float(i) / n)
			for d in range(-1, 2):
				_px(img, Vector2i(p) + Vector2i(d, 0), Color(0.3, 0.22, 0.14, 1.0))
			# needles every few px, both sides, angled forward
			if i % 3 == 0:
				for side in [-1.0, 1.0]:
					var nd := dir.rotated(side * rng.randf_range(0.5, 0.9))
					var ln := rng.randf_range(16.0, 30.0)
					var c := Color(0.12, 0.3, 0.12).lerp(Color(0.22, 0.42, 0.18), rng.randf())
					for j in int(ln):
						_px(img, Vector2i(p + nd * j), c)
						_px(img, Vector2i(p + nd * j + Vector2(1, 0)), c * 0.85)
	img.save_png("res://textures/hd/needles_c.png")
	print("needles written")
	quit()


func _px(img: Image, q: Vector2i, c: Color) -> void:
	if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
		img.set_pixelv(q, Color(c.r, c.g, c.b, 1.0))
