class_name Elevator
extends Node3D
## A lift car, its shaft doors and its call logic. Origin: centre of the shaft, ground floor.

const SPEED := 4.0
const HALF := 1.85

var floors := 1                  # number of stops
var gap := 4.4                   # metres between stops
var car := AnimatableBody3D.new()
var doors: Array[StaticBody3D] = []
var target := 0
var calm := 0.0                  # seconds since it last stopped
var out := Vector3.LEFT          # side the doors are on

func setup(stops: int, height: float) -> void:
	floors = stops
	gap = height
	car.sync_to_physics = false
	add_child(car)
	part(car, Vector3(3.7, .2, 3.7), Vector3(0, -.1, 0), Color(.35, .35, .4), true)
	part(car, Vector3(3.7, .1, 3.7), Vector3(0, 2.9, 0), Color(1, .9, .6), false, 1.5)
	for x in [-1.75, 1.75]:
		part(car, Vector3(.08, 2.9, .08), Vector3(x, 1.45, 1.75), Color(.6, .5, .2), false)
		part(car, Vector3(.08, 2.9, .08), Vector3(x, 1.45, -1.75), Color(.6, .5, .2), false)
	# In the car, over the doors and opposite.
	for x in [-1.6, 1.6]:
		part(car, Vector3(.06, .5, 1.3), Vector3(x, 2.55, 0), Color(.07, .06, .05), false)
		display(car, Vector3(x * .975, 2.55, 0), PI / 2 if x < 0 else -PI / 2, 80)
	for f in floors:
		var d := StaticBody3D.new()
		add_child(d)
		d.position = Vector3(out.x * 2.0, f * gap, 0)
		part(d, Vector3(.12, 2.9, 3.8), Vector3(0, 1.45, 0), Color(.65, .5, .15), true)
		doors.append(d)
		signs(f)

static var font: Font               # for the signs
static var word := ""               # "lift" in the language being learnt

var shows: Array[Label3D] = []     # floor displays: over every door, and in the car
var shown := ""

## The floor the car is at or passing, named as on the map, with the way it is going.
func reading() -> String:
	var f := clampi(roundi(car.position.y / gap), 0, floors - 1)
	var way := signf(target * gap - car.position.y) if not at_floor(target) else 0.0
	return ("▲ " if way > 0 else ("▼ " if way < 0 else "")) + ("RF" if f == floors - 1 else "%dF" % (f + 1))

func display(on: Node3D, at: Vector3, turn: float, big: int) -> void:
	var l := Label3D.new()
	if font:
		l.font = font
	l.font_size = big
	l.pixel_size = .005
	l.outline_size = 0
	l.modulate = Color(1, .3, .15)
	l.position = at
	l.rotation.y = turn
	on.add_child(l)
	shows.append(l)

## Lit signs on all four sides of the shaft; those round the corner point to the doors.
func signs(f: int) -> void:
	for side in [["LIFT", -PI / 2, Vector3(-2.24, 0, 0)], ["LIFT ▶", PI, Vector3(0, 0, -2.24)], ["◀ LIFT", 0.0, Vector3(0, 0, 2.24)], ["LIFT", PI / 2, Vector3(2.24, 0, 0)]]:
		var board := Node3D.new()
		add_child(board)
		board.position = side[2] + Vector3(0, f * gap + 3.42, 0)
		board.rotation.y = side[1]
		part(board, Vector3(2.5, 1.06, .08), Vector3.ZERO, Color(.07, .06, .05), false)
		for row in [[side[0], 96, .2 if word != "" else 0.0, Color(1, .82, .3)], [word, 72, -.27, Color(1, .95, .85)]]:
			if row[0] == "":
				continue
			var l := Label3D.new()
			l.text = row[0]
			if font:
				l.font = font
			l.font_size = row[1]
			l.pixel_size = .005
			l.outline_size = 0
			l.modulate = row[3]
			l.position = Vector3(0, row[2], .05)
			board.add_child(l)
		if side[2].x < 0:
			# Over the doors: the words move left to make room for the floor.
			for n in board.get_children():
				if n is Label3D:
					n.position.x = -.52
			display(board, Vector3(.68, 0, .05), 0, 110)
		for n in board.get_children():
			n.visibility_range_end = 48.0     # unreadable from further away, so not drawn

func part(to: Node3D, size: Vector3, at: Vector3, colour: Color, solid: bool, glow := 0.0) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = colour
		mat.emission_energy_multiplier = glow
	b.material = mat
	m.mesh = b
	m.position = at
	to.add_child(m)
	if solid:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		c.shape = s
		c.position = at
		to.add_child(c)

func at_floor(f: int) -> bool:
	return absf(car.position.y - f * gap) < .03

func request(f: int) -> void:
	f = clampi(f, 0, floors - 1)
	# Let whoever just arrived step out first.
	if f != target and at_floor(target) and calm > 1.2:
		target = f

func holds(p: Vector3) -> bool:
	var l := p - global_position
	return absf(l.x) < HALF and absf(l.z) < HALF and absf(l.y - car.position.y) < 1.5

func deck() -> float:
	return global_position.y + car.position.y

static var still := false           # the game is paused

func _physics_process(dt: float) -> void:
	if still:
		return
	car.position.y = move_toward(car.position.y, target * gap, SPEED * dt)
	calm = calm + dt if at_floor(target) else 0.0
	var now := reading()
	if now != shown:
		shown = now
		for l in shows:
			l.text = now
	for f in floors:
		var open := at_floor(f) and target == f
		doors[f].position.y = move_toward(doors[f].position.y, f * gap + (2.85 if open else 0.0), dt * 5)
