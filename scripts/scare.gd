class_name Scare
extends Node3D
## A few jump scares. They never hurt, never come in a fight or a race, and never twice alike in a row.
## Off in the pause menu.

const MOST := 2                   # in one chapter
const FIRST := 45.0               # seconds of walking before the first can come
const GAP := 100.0                # and between two
const FACES := {"wraith": .4, "gazer": -.3, "knight": -.3}   # how far to sink each, for its face to meet yours
const KINDS := ["behind", "drop", "face"]

var left := MOST
var wait := randf_range(FIRST, FIRST * 2.2)
var last := ""
var player: Player
var city: City
var sound: Callable               # play(name, pitch)
var busy := false
var rush := ""                    # for tests: which face
var acts: Array[Tween] = []

func setup(p: Player, c: City, s: Callable) -> void:
	player = p
	city = c
	sound = s

## Called while walking about. `calm` is false when demons are near or a clock is running out.
func step(dt: float, calm: bool) -> void:
	wait -= dt
	if wait > 0 or left <= 0 or busy or not calm:
		return
	# Only on the move, and not always the moment it may: nobody should learn the timing.
	if player.velocity.length() < 2 or randf() > dt * .12:
		return
	var pool := KINDS.filter(func(k): return k != last)
	strike(pool[randi() % pool.size()])

func ahead(metres: float, side := 0.0) -> Vector3:
	return player.position + Basis(Vector3.UP, player.yaw) * Vector3(side, 0, -metres)

func clear_to(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.position + Vector3.UP * 1.4, p + Vector3.UP * 1.4, City.WALL)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func strike(kind: String) -> void:
	var tall := city.tower_at(player.position) != null
	if kind == "drop" and (tall or not clear_to(ahead(4.5))):
		kind = "face"
	if not clear_to(ahead(2.6)):
		return
	busy = true
	left -= 1
	last = kind
	wait = GAP * randf_range(1, 1.8)
	call(kind)

func act() -> Tween:
	var t := create_tween()
	acts.append(t)
	return t

## A real fight has started: the ghost leaves the stage.
func halt() -> void:
	for t in acts:
		t.kill()
	acts.clear()
	for n in get_children():
		n.queue_free()
	busy = false

## A demon's likeness: no collision, no word, gone in a moment.
func ghost(what: String, at: Vector3) -> Node3D:
	var n: Node3D = Wardrobe.model(what)
	add_child(n)
	n.global_position = at
	n.rotation.y = player.yaw
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1, .35, .2)
	lamp.light_energy = 1.3
	lamp.omni_range = 5
	lamp.position = Vector3(0, 1.6, 1.4)
	n.add_child(lamp)
	var anims := n.find_children("*", "AnimationPlayer", true, false)
	if not anims.is_empty():
		anims[0].play("attack")
	return n

func jolt(pitch: float) -> void:
	sound.call("shriek", pitch)
	player.shake = maxf(player.shake, .7)
	Input.vibrate_handheld(180, .8)

func done(n: Node3D) -> void:
	Effects.blast(get_parent(), n.global_position + Vector3.UP * 1.3, .7)
	n.queue_free()
	busy = false

## Something rushes straight at your face and is gone.
func face() -> void:
	var who: String = FACES.keys()[randi() % FACES.size()] if rush == "" else rush
	var low := Vector3.DOWN * float(FACES[who])
	var n := ghost(who, (ahead(7) if clear_to(ahead(7)) else ahead(2.6)) + low)
	jolt(1.0)
	var t := act()
	t.tween_method(func(k: float):
		n.global_position = n.global_position.lerp(ahead(1.25) + low, k)
		n.rotation.y = player.yaw, .05, .6, .45)
	t.tween_interval(.12)
	t.tween_callback(done.bind(n))

## A body falls from above, right in front of you.
func drop() -> void:
	var at := ahead(3.6)
	at.y = city.ground(at.x, at.z)
	var n := ghost("bones", at + Vector3.UP * 9)
	var t := act()
	t.tween_property(n, "global_position", at, .38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(jolt.bind(.8))
	t.tween_interval(.75)
	t.tween_callback(done.bind(n))

## Slow footsteps behind you that match no one's. It waits until you look, or loses patience.
func behind() -> void:
	var t := act()
	for i in 5:
		t.tween_callback(func(): sound.call("step", .55))
		t.tween_interval(.5)
	t.tween_callback(func():
		var from := player.yaw
		var watch := act()
		watch.tween_method(func(_k: float):
			if busy and absf(angle_difference(from, player.yaw)) > 1.3:
				from = player.yaw
				watch.kill()
				face(), 0.0, 1.0, 6.0)
		watch.tween_callback(face))
