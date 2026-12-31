class_name Hero
extends Node3D
## Another survivor. Has one thing to teach, then has your back for the next hit.

var who: Dictionary
var lesson: Array
var met := false
var anim: AnimationPlayer
var home := Vector3.INF           # stays near here
var goal := Vector3.INF           # walking to here
var idle_for := randf_range(1, 6)
var stepping := 0.0
var greeting := 0.0               # seconds left of moving its hands as it speaks

const PACE := 1.15                # metres a second, for a player's own model; the game's have their own (Wardrobe.stroll)
const RANGE := 6.0

func setup(person: Dictionary, teaches: Array, font: Font) -> void:
	who = person
	lesson = teaches
	var m: Node3D = Wardrobe.model(who.id)
	add_child(m)
	Gaze.follow(m, null, true)
	anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ["idle", "cheer", "talk", "walk"]:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	rest()
	anim.seek(randf() * anim.current_animation_length)      # no two breathe in step
	var l := Label3D.new()
	l.text = who.name
	l.font = font
	l.font_size = 60
	l.pixel_size = .006
	l.outline_size = 14
	l.modulate = Color(.6, 1, .7)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.25
	add_child(l)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(.6, 1, .7)
	lamp.omni_range = 6
	lamp.position.y = 2
	add_child(lamp)

## A few steps now and then, never far from home. Stands still for a player who comes near.
func stroll(dt: float, player: Vector3, city: City) -> void:
	if home == Vector3.INF:
		home = position
	if position.distance_to(player) < 9 or "walk" in anim.get_meta("lent", []):
		goal = Vector3.INF
		return
	if goal == Vector3.INF:
		idle_for -= dt
		if idle_for <= 0:
			idle_for = randf_range(3, 9)
			goal = somewhere(city)
		return
	var to := goal - position
	to.y = 0
	if to.length() < .15:
		goal = Vector3.INF
		return
	var pace := PACE if Wardrobe.own(who.id) else Wardrobe.stroll(who.id)
	position = city.settle(position + to.normalized() * minf(pace * dt, to.length()))
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1, dt * 6))
	stepping = .2
	if anim.current_animation != "walk":
		anim.play("walk", .3, 1.0 / anim.speed_scale)      # the feet keep to the ground

## A place nearby with a free straight way to it.
func somewhere(city: City) -> Vector3:
	if city.tower_at(position):
		# Indoors from room to room, by way of the doors.
		var rooms := city.neighbours_of(position).filter(func(p): return city.tower_at(p) != null and not city.in_shaft(p) and absf(p.y - position.y) < .3 and p.distance_to(home) < RANGE)
		return rooms[randi() % rooms.size()] if not rooms.is_empty() else Vector3.INF
	for attempt in 8:
		var p := city.settle(home + Vector3(randf_range(1.5, RANGE), 0, 0).rotated(Vector3.UP, randf() * TAU))
		var steps := ceili(position.distance_to(p) / .5)
		if city.tower_at(p) == null and range(steps + 1).all(func(i):
			var q := city.settle(position.lerp(p, float(i) / maxi(1, steps)))
			return city.touching(q, .6).is_empty() and not city.wet(q) and city.tower_at(q) == null and city.has_room(q, .45, City.WALL | City.CLUTTER)):
			return p
	return Vector3.INF

func _process(dt: float) -> void:
	stepping -= dt
	greeting -= dt
	if anim.current_animation != "idle" and (greeting <= 0 if anim.current_animation != "walk" else stepping <= 0):
		rest()

func rest() -> void:
	anim.play("idle", .3)

## Speaks with its hands for a moment, then stands quietly again. The game's own "cheer" is a dance,
## so only players' own models use theirs.
func greet() -> void:
	greeting = 5.0
	idle_for = maxf(idle_for, 7)
	var own: bool = Wardrobe.own(who.id) and not "cheer" in anim.get_meta("lent", [])
	anim.play("cheer" if own else "talk", .3)

func face(p: Vector3) -> void:
	rotation.y = atan2(p.x - global_position.x, p.z - global_position.z)
