class_name Bolt
extends Node3D
## A thrown fireball. Flies straight at where the player was, so it can be dodged. It dies with a
## wall, or when the demon that threw it is hit by a word.

signal struck(bolt: Bolt)

var owner_demon: Demon
var way := Vector3.ZERO
var target: Player
var damage := 6
var life := 5.0

func launch(from: Demon, at: Player) -> void:
	owner_demon = from
	target = at
	damage = from.stats.bolt
	global_position = from.global_position + Vector3.UP * from.height() * .65
	way = (at.global_position + Vector3.UP * 1.3 - global_position).normalized() * 8.5
	var tint: Color = {"gazer": Color(.3, 1, .4), "necromancer": Color(.35, 1, .45), "witch": Color(.5, .5, 1), "boss": Color(.3, .7, 1)}.get(from.kind, Color(1, .4, .08))
	var m := MeshInstance3D.new()
	m.mesh = Effects.sprite(Effects.light_mat("flame", tint), 3.4 if from.giant() else 1.9)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.omni_range = 7
	lamp.light_energy = 2.2
	add_child(lamp)
	Effects.trail(self, tint)

func _physics_process(dt: float) -> void:
	life -= dt
	var next := global_position + way * dt
	var q := PhysicsRayQueryParameters3D.create(global_position, next, City.WALL)
	var gone := life <= 0 or not is_instance_valid(owner_demon) or owner_demon.dead
	if gone or not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		fizzle()
		return
	global_position = next
	var gap := target.global_position + Vector3.UP * 1.2 - next
	if Vector2(gap.x, gap.z).length() < .75 and absf(gap.y) < 1.3:
		struck.emit(self)
		Effects.blast(get_parent(), global_position, 1.0)
		queue_free()

func fizzle() -> void:
	set_physics_process(false)
	Effects.blast(get_parent(), global_position, .5)
	var t := create_tween()
	t.tween_property(self, "scale", Vector3.ONE * .01, .15)
	t.tween_callback(queue_free)
