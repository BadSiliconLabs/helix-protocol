class_name RagdollPart
extends RigidBody3D
## One limb / bone of a ragdoll. Grabbable by the Kinetic Tether (the rest of
## the body dangles from it through the joints), pushed by bullets and blasts.

var held := false
var radius := 0.3
var goo := false
var bone := ""
var last_speed := 0.0
var snd_cd := 0.0


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)


func _physics_process(dt: float) -> void:
	snd_cd -= dt
	last_speed = 0.0 if sleeping else linear_velocity.length()
	if last_speed > 25.0:
		linear_velocity = linear_velocity.normalized() * 25.0


func _on_body_entered(body: Node) -> void:
	if body is RagdollPart:
		return
	if last_speed > 3.0 and snd_cd <= 0.0:
		snd_cd = 0.25
		G.sfx.play("thud_flesh" if bone != "gun" else "thud_metal", global_position, clampf(-22.0 + last_speed * 2.0, -20.0, -2.0), 0.15)


func take_damage(dmg: float, pos: Vector3, dir: Vector3) -> void:
	sleeping = false
	# exaggerated (Source-style) so bodies visibly jolt when shot; scaled by
	# part mass so light parts like the head don't fly off
	apply_impulse(dir * minf(dmg, 40.0) * clampf(mass * 0.25, 1.0, 4.0), pos - global_position)
	if bone != "gun":
		G.fx.blood(pos, -dir, goo)
	else:
		G.fx.sparks(pos, -dir, 3)
