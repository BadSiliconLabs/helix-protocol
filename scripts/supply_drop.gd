class_name SupplyDrop
extends Node3D
## Open world: a supply crate under a parachute. It drifts down onto the
## island, pops red flare smoke you can see from far off, and spills its
## loot round it. It's on the map until the smoke runs out.

const FALL := 5.5
var target := Vector3.ZERO
var landed := false
var t := 0.0
var smoke_t := 0.0
var life := 150.0
var chute: Node3D
var crate: MeshInstance3D
var beacon: OmniLight3D
var marker: Array = []


func setup(at: Vector3) -> void:
	target = at
	position = at + Vector3(0, 75.0, 0)
	var amb := Color(0.7, 0.7, 0.7)
	crate = MeshInstance3D.new()
	crate.mesh = TexGen.bevel_box(Vector3(1.5, 1.1, 1.5), 0.05, 0.4)
	crate.material_override = TexGen.lit_mat("crate", Color(0.75, 0.85, 0.7), amb)
	crate.position.y = 0.55
	add_child(crate)
	var band := MeshInstance3D.new()
	band.mesh = TexGen.box(Vector3(1.56, 0.16, 1.56))
	band.material_override = TexGen.glow_mat(Color(1.0, 0.35, 0.2))
	band.position.y = 0.85
	add_child(band)
	# the parachute: a dome on four lines
	chute = Node3D.new()
	chute.position.y = 5.5
	add_child(chute)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3.2
	sm.height = 3.2
	sm.is_hemisphere = true
	sm.radial_segments = 16
	sm.rings = 6
	dome.mesh = sm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.95, 0.45, 0.18)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.roughness = 0.9
	# (seen from below against the sky: glow a little so it reads orange)
	dm.emission_enabled = true
	dm.emission = Color(0.95, 0.45, 0.18) * 0.55
	dome.material_override = dm
	dome.scale = Vector3(1, 0.55, 1)
	chute.add_child(dome)
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4.0
		var top := Vector3(cos(a) * 3.0, 0.0, sin(a) * 3.0)
		var bot := Vector3(cos(a) * 0.7, -4.6, sin(a) * 0.7)
		var line := MeshInstance3D.new()
		line.mesh = TexGen.box(Vector3(0.03, 0.03, top.distance_to(bot)))
		line.material_override = TexGen.glow_mat(Color(0.8, 0.8, 0.75))
		line.position = (top + bot) * 0.5
		line.look_at_from_position(line.position, top, Vector3.UP)
		chute.add_child(line)
	beacon = OmniLight3D.new()
	beacon.light_color = Color(1.0, 0.3, 0.2)
	beacon.omni_range = 7.0
	beacon.light_energy = 0.0
	beacon.position.y = 1.6
	add_child(beacon)
	marker = ["SUPPLY DROP", target, Color(1.0, 0.4, 0.25)]
	if G.level:
		G.level.markers.append(marker)


func _process(dt: float) -> void:
	t += dt
	if not landed:
		position.y = maxf(target.y, position.y - FALL * dt)
		chute.rotation.z = sin(t * 0.9) * 0.08
		chute.rotation.x = cos(t * 0.7) * 0.06
		rotation.y += dt * 0.15
		if position.y <= target.y + 0.001:
			_land()
		return
	life -= dt
	# the chute slumps over to one side and goes
	if is_instance_valid(chute):
		chute.rotation.z = minf(chute.rotation.z + dt * 1.2, 1.5)
		chute.position.y = maxf(chute.position.y - dt * 3.0, 0.4)
		if chute.rotation.z >= 1.5 and chute.position.y <= 0.45:
			chute.queue_free()
	beacon.light_energy = 1.4 if fmod(t, 1.0) < 0.5 else 0.2
	if life > 0.0:
		smoke_t -= dt
		if smoke_t <= 0.0 and G.fx:
			smoke_t = 0.1
			var drift := Vector3(0.8, 0, 0.3)
			G.fx.spawn("flare", global_position + Vector3(randf_range(-0.3, 0.3), 1.3, randf_range(-0.3, 0.3)),
				Vector3(randf_range(-0.4, 0.4), 3.4, randf_range(-0.4, 0.4)) + drift, randf_range(4.5, 6.5), randf_range(0.7, 1.1), -0.2, 3.5)
	else:
		beacon.visible = false
		_unmark()


func _land() -> void:
	landed = true
	position = target
	if G.sfx:
		G.sfx.play("thud_metal", global_position, 4.0)
	# something solid to hide behind (and to stand on)
	var body := StaticBody3D.new()
	body.collision_layer = G.L_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.5, 1.1, 1.5)
	cs.shape = bs
	cs.position.y = 0.55
	body.add_child(cs)
	add_child(body)
	# the loot spills out round it
	var loot := ["armor", "health", "ammo", "ammo", "grenade", ["smg", "shotgun", "rifle"].pick_random()]
	if randf() < 0.4:
		loot.append("gene")
	for i in loot.size():
		var a := i * TAU / loot.size() + randf_range(-0.2, 0.2)
		var p := target + Vector3(cos(a), 0, sin(a)) * randf_range(1.6, 2.4)
		if G.level:
			p.y = G.level.terrain_h(p.x, p.z) + 0.1
		G.main.spawn_pickup(loot[i], p)
	if G.fx:
		for i in 10:
			G.fx.spawn("dust", target + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)), Vector3(randf_range(-2, 2), 1.0, randf_range(-2, 2)), 1.2, 0.8, 0.5, 1.5)


func _unmark() -> void:
	if G.level and is_instance_valid(G.level) and marker.size() > 0:
		G.level.markers.erase(marker)
	marker = []


func _exit_tree() -> void:
	_unmark()
