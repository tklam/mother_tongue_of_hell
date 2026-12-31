class_name Player
extends CharacterBody3D
## Free first-person movement: WASD + mouse on PC, thumb joystick + drag on a touchscreen.

const SPEED := 6.5
const EYE := 1.7

var camera := Camera3D.new()
var yaw := 0.0
var pitch := 0.0
var active := false
var stick_id := -1
var look_id := -1
var stick_from := Vector2.ZERO
var stick := Vector2.ZERO
var guided := false              # led along a path: any finger looks around
var lead := Vector3.ZERO         # which way, on the map; walked just like a free walk
var looked := 99.0               # seconds since a finger or the mouse turned the view
var bob := 0.0                   # half a turn for each step; a foot lands at every whole PI
var tread := 0.0                 # how much of the walk is in the body: 0 standing, 1 at full pace
var kick := 0.0
var shake := 0.0
var pace := 1.0                  # speed multiplier: boots, deep water
var zoom := false                # looking through binoculars

signal stepped
var lift: Elevator               # the one the player is standing in

func _ready() -> void:
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = .45
	cap.height = 1.8
	c.shape = cap
	c.position.y = .9
	add_child(c)
	collision_layer = 8
	collision_mask = City.WALL | City.CLUTTER | City.SEAL
	floor_max_angle = deg_to_rad(62)  # some roads run along steep banks: whoever slips off must get back up
	floor_snap_length = .6
	add_child(camera)
	camera.position.y = EYE
	camera.far = 140
	camera.current = true

func stop() -> void:
	active = false
	stick_id = -1
	look_id = -1
	stick = Vector2.ZERO
	lead = Vector3.ZERO

func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	var size := get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		if e.pressed and e.position.x < size.x / 2 and stick_id < 0 and not guided:
			stick_id = e.index
			stick_from = e.position
			stick = Vector2.ZERO
		elif e.pressed and look_id < 0:
			look_id = e.index
		elif not e.pressed and e.index == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
		elif not e.pressed and e.index == look_id:
			look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == stick_id:
			stick = ((e.position - stick_from) / 80.0).limit_length()
		elif e.index == look_id:
			turn(e.relative * .006)
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn(e.relative * .0028)

func turn(d: Vector2) -> void:
	looked = 0
	if zoom:
		d *= .3
	yaw -= d.x
	pitch = clampf(pitch - d.y, -1.2, 1.2)

func keys() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): v.y += 1
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	if Input.is_physical_key_pressed(KEY_LEFT): yaw += .035
	if Input.is_physical_key_pressed(KEY_RIGHT): yaw -= .035
	return v

func _physics_process(dt: float) -> void:
	var want := Vector2.ZERO
	if active:
		want = (keys() + stick).limit_length()
	var dir := Basis(Vector3.UP, yaw) * Vector3(want.x, 0, want.y)
	looked += dt
	if active and guided and want == Vector2.ZERO:
		dir = lead
	var fall := 0.0 if is_on_floor() else velocity.y - 22 * dt
	velocity.y = 0
	velocity = velocity.lerp(dir * SPEED * pace * (.4 if zoom else 1.0), minf(1, dt * 12))
	velocity.y = fall
	move_and_slide()
	if lift:
		position.y = lift.deck()
	var was := bob
	var gone := Vector2(velocity.x, velocity.z).length()
	bob += gone * dt * 1.6
	tread = lerpf(tread, clampf(gone / SPEED, 0, 1) if is_on_floor() or lift else 0.0, 1 - exp(-8 * dt))
	if floorf(bob / PI) != floorf(was / PI):
		stepped.emit()
	shake = move_toward(shake, 0, dt * 1.6)
	kick = move_toward(kick, 0, dt * 5)

## The view goes with the steps, led along or free: lowest as a foot lands, then up and over that foot,
## with a small roll to its side and a nod as the weight comes down.
func apply_camera(yaw_off: float, pitch_off: float) -> void:
	var jolt := shake * shake * .06
	var felt := tread * (.25 if zoom else 1.0)
	var over := sin(bob) * felt
	var nod := -cos(bob * 2 - .5) * felt
	camera.rotation = Vector3(pitch + pitch_off + kick * .05 + nod * .0045 + randf_range(-jolt, jolt), yaw + yaw_off - over * .006 + randf_range(-jolt, jolt), -over * .012 + randf_range(-jolt, jolt))
	camera.position = Vector3(0, EYE - cos(bob * 2) * .035 * felt, 0) + Basis(Vector3.UP, yaw) * Vector3(over * .05, 0, 0)
