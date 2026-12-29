class_name Footfall
extends Node3D
## The steps of everybody but the player, heard from where they are. Worked out from the ground
## they cover, so whoever moves them, and at whatever speed, it fits.

const FAR := 22.0
const FLOATS := ["gazer", "wraith", "boss"]      # nothing touches the ground
const AT_ONCE := 5

var pool: Array[AudioStreamPlayer3D] = []
var walked := {}                   # who -> [last place, metres since the last step, speed]
var turn := 0
var steps := 0                     # heard so far, for the tests

func _ready() -> void:
	for i in AT_ONCE:
		var p := AudioStreamPlayer3D.new()
		p.stream = load("res://assets/sounds/tread.wav")
		p.max_distance = FAR
		p.unit_size = 3.5
		p.attenuation_filter_cutoff_hz = 3000      # duller with the distance
		add_child(p)
		pool.append(p)

func listen(all: Array, dt: float, ear: Vector3, hush: bool) -> void:
	var now := {}
	for who in all:
		if not is_instance_valid(who):
			continue
		var d := who as Demon
		if d and (d.kind in FLOATS or d.giant() or d.rising > 0):
			continue                    # a giant's steps shake the ground instead
		var at: Vector3 = who.global_position
		var was: Array = walked.get(who, [at, 0.0, 0.0])
		var gone := Vector2(at.x - was[0].x, at.z - was[0].z).length()
		if gone > 1.0 or dt <= 0:
			gone = 0                    # put somewhere else
		var pace := lerpf(was[2], gone / maxf(dt, .001), .15)
		var far: float = was[1] + gone
		var size := d.big if d else 1.0
		if far > (.42 + .17 * pace) * size * (.7 if d and d.kind == "hound" else 1.0):
			far = 0
			if at.distance_to(ear) < FAR:
				sound(at, size, d, pace, hush)
		now[who] = [at, far, pace]
	walked = now

func sound(at: Vector3, size: float, d: Demon, pace: float, hush: bool) -> void:
	var p := pool[turn]
	if p.playing and p.get_playback_position() < .08:
		return                         # a crowd is not a drum roll
	turn = (turn + 1) % AT_ONCE
	steps += 1
	var heavy: float = {"brute": .72, "knight": .78, "hound": 1.35, "imp": 1.1, "bones": 1.25}.get(d.kind, 1.0) if d else 1.1
	p.pitch_scale = randf_range(.92, 1.08) * heavy / sqrt(size)
	p.volume_db = (-9.0 if d else -13.0) + minf(pace, 6) * .6 - (7.0 if hush else 0.0)
	p.position = at
	p.play()
