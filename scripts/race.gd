class_name Race
extends Node3D
## Capture the flag against the demons. One prize at a time lies in the street; a runner demon
## heads for it. Touch it first and it is yours. If the runner gets it, it carries it to a rift,
## and can be caught and beaten on the way. First side to `goal` prizes wins.

signal news(good: bool)
signal finished(won: bool)

const PACE := 4.7                # the runner's speed; the player does 6.5
const YOURS := Color(.35, .75, 1)
const THEIRS := Color(1, .22, .1)

var city: City
var horde: Horde
var player: Player
var font: Font
var prize := "book"
var goal := 3
var hurry := 1.0                 # below 1 the runner starts closer
var mine := 0
var theirs := 0
var flag: Node3D
var beam: MeshInstance3D
var home: Rift                   # where the runner takes it
var runner: Demon
var tag: Label3D
var carried := false
var shown := false               # the first runner starts in plain sight, right by the prize
var pause := 3.0                 # before the next prize appears
var again := 0.0                 # before a beaten runner is replaced
var look := 0.0
var my_way := 1.0                # metres left for each side, and at the start of the leg
var their_way := 1.0
var my_start := 1.0
var their_start := 1.0

func running() -> bool:
	return flag != null

## Where the player should go now.
func target() -> Vector3:
	if not running():
		return Vector3.INF
	return runner.global_position if carried and is_instance_valid(runner) else flag.global_position

func length(a: Vector3, b: Vector3) -> float:
	var p := city.route(a, b)
	var sum := 0.0
	for i in range(1, p.size()):
		sum += p[i - 1].distance_to(p[i])
	return sum if p.size() > 1 else a.distance_to(b)

func street_point(around: Vector3, low: float, high: float) -> Vector3:
	for attempt in 30:
		var p := city.random_point(around, low, high)
		if p != Vector3.INF and city.tower_at(p) == null and city.chunks.has(City.chunk_of(p)):
			return p
	return city.settle(around + Vector3(0, 0, -low))

## A spot straight down the street the player is looking along.
func in_view() -> Vector3:
	var best := Vector3.INF
	var most := -1.0
	var ahead := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	for attempt in 40:
		var p := street_point(player.global_position, 24, 40)
		var m := ahead.dot((p - player.global_position).normalized())
		if m > most and horde.sees(p, player.global_position):
			most = m
			best = p
	return best if best != Vector3.INF else street_point(player.global_position, 24, 40)

func new_round() -> void:
	var at := street_point(player.global_position, 45, 75) if shown else in_view()
	flag = Node3D.new()
	add_child(flag)
	flag.global_position = at
	var book := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(.8, 1.0, .25)
	var cover := StandardMaterial3D.new()
	cover.albedo_texture = load("res://assets/book/cover.png")
	cover.uv1_scale = Vector3(3, 2, 1)          # a box shows a sixth of the picture on each side
	cover.emission_enabled = true
	cover.emission = Color(1, .85, .45)
	cover.emission_texture = cover.albedo_texture
	cover.emission_energy_multiplier = 1.5
	b.material = cover
	book.mesh = b
	book.position.y = 1.3
	flag.add_child(book)
	beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = .35
	c.bottom_radius = .6
	c.height = 60
	c.cap_top = false
	c.cap_bottom = false
	beam.mesh = c
	beam.position.y = 30
	flag.add_child(beam)
	paint(YOURS)
	carried = false
	send_runner()
	my_way = length(player.global_position, at)
	my_start = maxf(my_way, 1)
	news.emit(true)

func paint(tint: Color) -> void:
	beam.mesh.material = Effects.light_mat("beam", tint)

## Starts the runner where it would arrive a little after a player who goes straight there.
func send_runner() -> void:
	var at := flag.global_position
	var want := (length(player.global_position, at) / Player.SPEED * 1.6 + 4) * PACE * hurry
	var best := Vector3.INF
	var miss := INF
	if not shown:
		want = 9
	for attempt in 14:
		var p := street_point(at, 25, 100) if shown else street_point(at, 8, 16)
		if p.distance_to(player.global_position) < 22:
			continue
		var m := absf(length(p, at) - want)
		if m < miss:
			miss = m
			best = p
	if best == Vector3.INF:
		best = street_point(at, 40, 90)
	shown = true
	runner = horde.spawn(["hound", "rogue", "imp"][randi() % 3], best)
	runner.quest = at
	tag = Label3D.new()
	tag.text = "▼"
	tag.font = font
	tag.font_size = 44
	tag.pixel_size = .0012
	tag.fixed_size = true
	tag.outline_size = 12
	tag.modulate = THEIRS
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position.y = runner.height() + .7
	runner.add_child(tag)
	their_way = length(best, at)
	their_start = maxf(their_way, 1)

func end_round() -> void:
	flag.queue_free()
	flag = null
	carried = false
	if home:
		home.close()
		home = null
	if is_instance_valid(runner) and not runner.dead:
		runner.quest = Vector3.INF
		tag.queue_free()
	runner = null
	pause = 6
	if mine >= goal or theirs >= goal:
		finished.emit(mine >= goal)

func win_prize() -> void:
	mine += 1
	news.emit(true)
	end_round()

func step(dt: float, fighting: bool) -> void:
	if mine >= goal or theirs >= goal:
		return
	if not running():
		# Never start a race in the middle of a fight.
		if not fighting:
			pause -= dt
			if pause <= 0:
				new_round()
		return
	flag.get_child(0).rotation.y += dt * 2
	var gone := not is_instance_valid(runner) or runner.dead
	if gone:
		if carried:
			win_prize()
			return
		again -= dt
		if again <= 0:
			send_runner()
			news.emit(false)
		return
	again = 9
	if runner.lost > 6 and not runner.awake:
		# Hopelessly stuck: replace it.
		if carried:
			flag.global_position = city.settle(runner.global_position)
			carried = false
			paint(YOURS)
			home.close()
			home = null
		horde.roamers.erase(runner)
		runner.queue_free()
		send_runner()
		return
	if carried:
		flag.global_position = runner.global_position + Vector3.UP * .8
		if runner.global_position.distance_to(home.global_position) < 2.5:
			theirs += 1
			news.emit(false)
			horde.roamers.erase(runner)
			Effects.blast(get_parent(), runner.global_position + Vector3.UP, 1.5)
			runner.queue_free()
			end_round()
			return
	elif not fighting and player.global_position.distance_to(flag.global_position) < 2.6:
		win_prize()
		return
	elif runner.global_position.distance_to(flag.global_position) < 1.8:
		carried = true
		paint(THEIRS)
		tag.text = "▼▼"
		home = Rift.new()
		add_child(home)
		home.setup(font, city.runes, false)
		home.global_position = street_point(runner.global_position, 50, 85)
		runner.quest = home.global_position
		their_way = length(runner.global_position, home.global_position)
		their_start = maxf(their_way, 1)
		my_start = maxf(player.global_position.distance_to(runner.global_position), 1)
		news.emit(false)
	look -= dt
	if look <= 0:
		look = .3
		my_way = length(player.global_position, target())
		their_way = length(runner.global_position, runner.quest)

## The race bar: how far each side has come on this leg, and what each has won. No words.
func draw_bar(on: Control, at: Vector2, width: float) -> void:
	var rows := [["you", mine, YOURS, 1 - my_way / my_start], ["demon", theirs, THEIRS, 1 - their_way / their_start]]
	for i in 2:
		var y := at.y + 9 + i * 26
		var main := preload("res://scripts/main.gd")
		main.icon(on, rows[i][0], Vector2(at.x + 10, y), 9, true)
		for k in goal:
			main.icon(on, "book", Vector2(at.x + 38 + k * 20, y), 8, k < rows[i][1])
		var from := at.x + 38 + goal * 20
		var room := Rect2(from, y - 6, width - (from - at.x), 12)
		on.draw_rect(room, Color(0, 0, 0, .65))
		if running():
			on.draw_rect(Rect2(room.position, Vector2(room.size.x * clampf(rows[i][3], .02, 1), 12)), rows[i][2])
