extends SceneTree
## Builds textures/hd/grassblades_c.png: a tuft of grass blades with alpha.
## godot --headless -s tools/make_grass.gd
func _init() -> void:
	var W := 512
	var H := 256
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.28, 0.1, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for b in 150:
		var x0 := rng.randf_range(W * 0.04, W * 0.96)
		var h := rng.randf_range(H * 0.35, H * 0.98)
		var lean := rng.randf_range(-0.45, 0.45) * h
		var w0 := rng.randf_range(3.0, 6.5)
		var dark := Color(0.1, 0.16, 0.05).lerp(Color(0.16, 0.2, 0.06), rng.randf())
		var tip := Color(0.42, 0.5, 0.2).lerp(Color(0.55, 0.52, 0.26), rng.randf() * rng.randf())
		var n := int(h)
		for i in n:
			var f := float(i) / n
			var x := x0 + lean * f * f
			var y := H - 1 - i
			var w := w0 * (1.0 - f * 0.92)
			var c := dark.lerp(tip, pow(f, 0.7))
			for dx in range(int(-w), int(w) + 1):
				var px := int(x) + dx
				if px < 0 or px >= W or y < 0:
					continue
				var edge := 1.0 - absf(float(dx)) / maxf(w, 1.0) * 0.35
				img.set_pixel(px, y, Color(c.r * edge, c.g * edge, c.b * edge, 1.0))
	img.save_png("res://textures/hd/grassblades_c.png")
	print("grass written")
	quit()
