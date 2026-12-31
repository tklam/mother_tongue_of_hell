class_name Demon
extends CharacterBody3D
## Wanders, hunts the player on sight (stairs and elevators included), throws fire if its kind
## can, then fights word by word. A kind ending in "+" is a bigger one with more words.

const KINDS := {
	"imp": {"speed": .95, "words": 1, "damage": 8, "height": 2.3, "run": 5.3, "bolt": 5, "shy": .35},
	"hound": {"speed": 1.35, "words": 1, "damage": 7, "height": 1.9, "run": 6.1},
	"bones": {"speed": .85, "words": 1, "damage": 8, "height": 2.05, "run": 4.4},
	"rogue": {"speed": 1.15, "words": 1, "damage": 10, "height": 2.15, "run": 5.6},
	"wraith": {"speed": .8, "words": 2, "damage": 11, "height": 2.9, "run": 5.0},
	"gazer": {"speed": .8, "words": 1, "damage": 12, "height": 2.8, "run": 4.6, "bolt": 7, "stand": 7.0},
	"witch": {"speed": .8, "words": 1, "damage": 8, "height": 2.35, "run": 4.4, "bolt": 8, "stand": 7.5},
	"knight": {"speed": .65, "words": 3, "damage": 16, "height": 2.4, "run": 4.0},
	"brute": {"speed": .6, "words": 3, "damage": 20, "height": 3.2, "run": 3.8},
	"necromancer": {"speed": .7, "words": 2, "damage": 8, "height": 2.35, "run": 4.2, "bolt": 6, "stand": 9.0, "model": "witch", "grow": 1.15},
	# The giants, fifteen metres tall. `size` enlarges the model; `height` is the model's own.
	"titan": {"speed": 1.0, "words": 12, "damage": 18, "height": 3.2, "run": 2.1, "bolt": 9, "stand": 14.5, "size": 4.6},
	"boss": {"speed": .9, "words": 16, "damage": 15, "height": 5.9, "run": 0.0, "bolt": 7, "stand": 15.0, "size": 2.7},
}
const REACH := 4.5
const STALK := 1.8                 # walking pace of a stalking demon; the player does 6.5
const GIVE_UP := 34.0              # metres to get away from one

signal fired(who: Demon)
signal trod(who: Demon)             # a giant put its foot down

var kind: String
var stats: Dictionary
var big := 1.0
var slam := false                  # this lunge is a blow, not a throw
var raised := false                # called back by a necromancer
var city: City
var entry: Dictionary = {}
var words_left := 1
var words_all := 1                # how many it started with
var hue := 0                      # which colour its card and tiles share
var queue: Array = []             # the words it will wear next
var push := Vector3.ZERO          # knocked back by a word
var by_ear := false                # only says its word; the card gives the meaning, not the writing
var word_age := 0.0
var hinted := false
var trial := false                 # a memory check: only the meaning, no help unless asked for
var awake := false                 # in a fight
var hunting := false
var stalking := false              # face to face with a player who has not raised the board: slower
var wary := 0.0                    # a runner that was let go can't be caught again at once
var sworn := false                 # guards something, never gives up
var quest := Vector3.INF           # somewhere to be; ignores the player on the way
var seen := false                  # has a clear view of the player
var unseen := 0.0
var look_in := 0.0
var think_in := 0.0
var shoot_in := randf_range(2.0, 5.0)
var way: Array = []                # points still to walk through
var came_from := Vector3.INF
var stuck := 0.0
var lost := 0.0                    # seconds of getting nowhere
var dodge := 0.0
var dodge_side := 1.0
var gait := 0.0                    # 0 standing, 1 walking, 2 running
var rising := 0.0
var dead := false
var lane := 0.0
var cooldown := 1.2
var clock := randf() * 10
var lunge := 0.0
var stagger := 0.0
var cracked := false                # hit once by a word without magic behind it
var talk := 0.0                   # how loud it is speaking right now, 0 to 1
var gulps := [0.0, 0.0, 0.0, 0.0]     # Legion's mouths, from the big one down: 1 as one swallows something
var jaw := ""                     # name of the jaw piece, if it has one
var model: Node3D
var anim: AnimationPlayer
var going := 0.0                   # metres a second it really covers, backwards below 0
var was_at := Vector3.INF
var step := randf()                # how far through a pair of steps it is, 0 to 1
var parts := {}
var rest := {}
var white := StandardMaterial3D.new()

func setup(k: String) -> void:
	kind = k.trim_suffix("+")
	stats = KINDS[kind]
	words_left = stats.words
	big = stats.get("size", stats.get("grow", 1.0))
	if k.ends_with("+"):
		big *= 1.6
		words_left += 2
	words_all = words_left
	model = Wardrobe.model(stats.get("model", kind))
	add_child(model)
	model.scale = Vector3.ONE * big
	for n in model.find_children("*", "MeshInstance3D", true, false):
		parts[String(n.name)] = n
		rest[String(n.name)] = n.transform
		if String(n.name).ends_with("Jaw"):
			jaw = n.name
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		anim = players[0]
		for a in ["idle", "walk", "run"]:
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	if kind == "necromancer":
		# The witch's bones in green light.
		for p in parts.values():
			for i in p.mesh.get_surface_count():
				var m: Material = p.get_active_material(i)
				if m is BaseMaterial3D:
					m = m.duplicate()
					m.albedo_color = m.albedo_color * Color(.45, 1, .5)
					p.set_surface_override_material(i, m)
		Effects.halo(self, Color(.3, 1, .4), 4.5, .7, Vector3.UP * 1.7)
	collision_layer = 2
	collision_mask = City.WALL | City.CLUTTER
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = .6
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = .45
	cap.height = 1.8
	c.shape = cap
	c.position.y = .92
	add_child(c)
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(1, .85, .6)

func giant() -> bool:
	return stats.has("size")

func height() -> float:
	return stats.height * big

func turn_part(part: String, angles: Vector3, lift := 0.0) -> void:
	if parts.has(part):
		var t: Transform3D = rest[part]
		parts[part].transform = Transform3D(Basis.from_euler(angles) * t.basis, t.origin + Vector3.UP * lift)

## 0 shut, 1 wide open: the lips stretch, and the rows of teeth part.
func open_mouth(i: int, wide: float) -> void:
	if not parts.has("Lips%d" % i):
		return
	var tall := lerpf(.5, 1.3, wide)
	var size: float = [.5, .26, .3, .32][i]
	var home: Transform3D = rest["Lips%d" % i]
	parts["Lips%d" % i].transform = Transform3D(home.basis * Basis.from_scale(Vector3(lerpf(1.06, .94, wide), tall, 1)), home.origin)
	turn_part("Upper%d" % i, Vector3(-.25 * wide, 0, 0), (tall - 1) * size * .55)
	turn_part("Lower%d" % i, Vector3(.25 * wide, 0, 0), (1 - tall) * size * .55)

func label_point() -> Vector3:
	# Over the legs of a giant, so its face and chest can be seen.
	return global_position + Vector3.UP * height() * (.08 if giant() else 1.0)

## Climbs out of a glowing hole in the ground.
func rise() -> void:
	rising = 1.0
	var hole := Effects.flat(Effects.shared("vortex", "vortex", Color(1, .3, .05), {"glowing": 1.7}), 1.9 * big)
	get_parent().add_child(hole)
	hole.global_position = global_position + Vector3.UP * .05
	Effects.splinters(get_parent(), global_position + Vector3.UP * .2, 7, .32 * sqrt(big), 5.0 * sqrt(big), Color(1, .3, .05))
	hole.scale = Vector3(.2, 1, .2)
	var t := hole.create_tween()
	t.tween_property(hole, "scale", Vector3.ONE, .25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_interval(.8)
	t.tween_property(hole, "scale", Vector3(.01, 1, .01), .5)
	t.tween_callback(hole.queue_free)

# ---------------------------------------------------------------- roaming

## Life outside a fight. `hold` keeps hunters at a distance while the player is busy.
func roam(dt: float, player: Vector3, hold: float) -> void:
	wary = maxf(0, wary - dt)
	if quest != Vector3.INF:
		think_in -= dt
		if think_in <= 0 and not riding():
			think_in = .6
			way = Array(city.route(position, quest))
			if way.size() > 1 and flat_gap(way[1]) < Vector2(way[0].x - way[1].x, way[0].z - way[1].z).length() + .2:
				way.pop_front()
			way.append(quest)
		if rising <= 0:
			follow(dt, Race.PACE)
			gait = 2
		return
	var to := player - position
	var away := to.length()
	if giant() and city.tower_at(player):
		# Too big for doors: indoors is safe from it.
		hunting = false
		seen = false
	if hunting:
		unseen = 0.0 if seen else unseen + dt
		if not sworn and (unseen > 14 or away > (GIVE_UP if stalking else 60.0)):
			hunting = false
			way.clear()
	elif seen:
		var facing := Vector3(sin(rotation.y), 0, cos(rotation.y)).dot(to.normalized()) > .2
		if away < (26.0 if facing else 13.0):
			hunting = true
			unseen = 0
			think_in = 0
	if rising > 0 or (hunting and seen and away < hold):
		gait = 0
		if hunting:
			look_at_flat(player)
		return
	shoot_in -= dt
	if hunting and seen and stats.has("bolt") and hold < 5 and away > 6 and away < 24 and shoot_in <= 0:
		shoot_in = randf_range(3.5, 6)
		lunge = 1
		fired.emit(self)
	if lunge > .3:
		gait = 0
		look_at_flat(player)
		return
	think_in -= dt
	if hunting and seen and city.level(position, player) and not riding():
		way = [player]
	elif hunting and think_in <= 0 and not riding():
		think_in = .5
		way = Array(city.route(position, player))
		# Don't walk back to a point already passed.
		if way.size() > 1 and flat_gap(way[1]) < Vector2(way[0].x - way[1].x, way[0].z - way[1].z).length() + .2:
			way.pop_front()
	elif not hunting and way.is_empty():
		var options := city.neighbours_of(position)
		if giant():
			options = options.filter(func(p): return city.tower_at(p) == null)
		var fresh := options.filter(func(p): return p.distance_to(came_from) > .5 and (not city.in_shaft(p) or randf() < .3))
		if fresh.is_empty():
			fresh = options
		if not fresh.is_empty():
			came_from = city.map.get_point_position(city.near(position))
			way = [fresh[randi() % fresh.size()]]
	follow(dt, (minf(stats.run, STALK) if stalking else float(stats.run)) if hunting else (1.2 if giant() else 1.6))

func flat_gap(p: Vector3) -> float:
	return Vector2(p.x - position.x, p.z - position.z).length()

func riding() -> bool:
	var t := city.tower_at(position)
	return t != null and t.lift.holds(position)

func follow(dt: float, pace: float) -> void:
	gait = 0
	if way.is_empty():
		return
	var next: Vector3 = way[0]
	if city.in_shaft(next) or riding():
		var t := city.tower_at(position)
		if t:
			if riding() and not (city.in_shaft(next) and flat_gap(next) > .5):
				# In the lift: ride to the floor of the next point, then walk out.
				position.y = t.lift.deck()
				var stop := t.floor_of(next.y)
				if not t.lift.at_floor(stop) or t.lift.calm < .7:
					t.lift.request(stop)
					lost += dt * .15
					return
			elif not riding() and not t.lift.at_floor(t.floor_of(position.y)):
				t.lift.request(t.floor_of(position.y))
				if flat_gap(next) < 4.5:
					lost += dt * .15
					look_at_flat(next)
					return
	if flat_gap(next) < (.6 if way.size() > 1 or not hunting else .2) and (absf(next.y - position.y) < 1.7 or city.level(position, next)):
		way.pop_front()
		return
	walk(dt, next, pace)

func walk(dt: float, goal: Vector3, pace: float) -> void:
	var dir := goal - position
	dir.y = 0
	if dir.length() < .05:
		way.clear()
		return
	dir = dir.normalized()
	dodge -= dt
	if dodge > 0:
		dir = dir.rotated(Vector3.UP, 1.4 * dodge_side)
	var fall := 0.0 if is_on_floor() else velocity.y - 22 * dt
	velocity = dir * pace + Vector3.UP * fall
	var before := position
	move_and_slide()
	if position.y < city.ground(position.x, position.z) - 3:
		lost = 99
	gait = 2.0 if hunting else 1.0
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1, dt * 7))
	# Bumped into something: step around it, trying the other side next time.
	if before.distance_to(position) < pace * dt * .35:
		stuck += dt
		lost += dt
		if stuck > .25 and dodge <= 0:
			dodge = randf_range(.4, .9)
			dodge_side = -dodge_side
			stuck = 0
	else:
		stuck = 0
		lost = maxf(0, lost - dt * .5)

# ---------------------------------------------------------------- fighting

## `heading` is fixed when the fight starts; tying it to the camera made demons circle forever.
## Returns melee damage dealt this frame.
func advance(dt: float, target: Vector3, heading: Vector3, pace: float, real := dt) -> int:
	word_age += dt
	stagger = move_toward(stagger, 0, dt)
	if push.length() > .05:
		var to := city.settle(global_position + push * minf(1, real * 7))
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, to + push.normalized() * .7 + Vector3.UP, City.WALL)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			global_position = to
		push *= maxf(0, 1 - real * 7)
	var stand: float = stats.get("stand", REACH) + (0.0 if giant() else (big - 1) * 2)
	var stop := target + heading * stand + Vector3(-heading.z, 0, heading.x) * lane
	stop.y = global_position.y
	look_at_flat(target)
	gait = 0
	if stagger > 0 or rising > .3:
		return 0
	if stats.has("bolt"):
		shoot_in -= dt
		if shoot_in <= 0 and global_position.distance_to(target) > (float(stats.stand) + .8 if giant() else 6.0):
			shoot_in = randf_range(4.0, 6.0) if giant() else randf_range(6.5, 9.5)
			lunge = 1
			slam = false
			fired.emit(self)
	if global_position.distance_to(stop) > .15:
		gait = 1
		var next := city.settle(global_position.move_toward(stop, stats.speed * pace * dt))
		if giant() or not walled(next):
			global_position = next
			return 0
		# A house in the way: closer to the middle, and if that is no better, on from here.
		gait = 0
		lane = move_toward(lane, 0, dt * 2)
		if absf(lane) > .05 or global_position.distance_to(target) > stand + 1.5:
			return 0
	if stats.has("stand") and not giant():
		return 0
	cooldown -= dt
	if cooldown <= 0:
		cooldown = 8.0 if giant() else 5.0
		lunge = 1.0
		slam = true
		return stats.damage
	return 0

## Would the step to p lead into a wall, or off a ledge? One already in a wall may always walk out.
func walled(p: Vector3) -> bool:
	return absf(p.y - global_position.y) > 1.5 or (not city.has_room(p) and city.has_room(global_position))

func look_at_flat(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > .01:
		rotation.y = atan2(d.x, d.z)

# ---------------------------------------------------------------- looks

## The speed over the ground, from where it was a moment ago, whoever moved it.
func measure(dt: float) -> void:
	var gone := global_position - was_at if was_at != Vector3.INF else Vector3.ZERO
	was_at = global_position
	if dt <= 0:
		return
	gone.y = 0
	var v := gone.length() / dt
	if v > 15 or push.length() > .3:
		v = 0                      # put somewhere else, or thrown back by a word
	elif gone.dot(global_basis.z) < -.3 * gone.length():
		v = -v
	going = lerpf(going, v, minf(1, dt * 12))

## Moves the legs by the ground covered, so the foot that carries it stays where it was put.
## `legs` holds [part, when in the pair of steps it lands]. Returns how far it is into its stride, 0 to 1.
func tread(dt: float, legs: Array) -> float:
	var v := going / big
	var some := smoothstep(.02, .1, absf(v))
	var before := step
	var low := INF
	for l in legs:
		if not parts.has(l[0]):
			continue
		var t: Transform3D = rest[l[0]]
		var sole := Wardrobe.sole(parts[l[0]].mesh)
		var long: float = maxf(.1, -(t.basis * sole[0]).y)
		var reach := long * clampf(.14 + .13 * absf(v) / sqrt(long), .14, .6) * (1.6 if giant() else 1.0)      # half a step, to the front or the back; giants take few, long ones
		if l == legs[0]:
			step = fposmod(step + v * dt / (reach * 4), 1.0)
		var at := fposmod(step + float(l[1]), 1.0)
		var z := reach * (1 - 4 * at) if at < .5 else -reach * cos((at - .5) * TAU)
		var up := 0.0 if at < .5 else sin((at - .5) * TAU) * long * .14 * some
		var turn := Basis(Vector3.RIGHT, -asin(z * some / long))
		turn_part(l[0], turn.get_euler(), up)
		for p in sole:
			low = minf(low, (turn * t.basis * p).y + t.origin.y + up)
	if low != INF:
		model.position.y -= low * big
	if giant() and some > .5 and (before < .5) != (step < .5):
		trod.emit(self)
	return some

func _process(dt: float) -> void:
	if dead:
		return
	measure(dt)
	clock += dt * (1.9 if gait > 1 else 1.0)
	lunge = move_toward(lunge, 0, dt * 2)
	rising = move_toward(rising, 0, dt * 1.1)
	var hit := sin(lunge * PI)
	var reach := hit * big * .8 if giant() and awake and slam else hit * (.9 if awake and not stats.has("stand") else .25)
	var sink := rising * (height() + .4)
	model.position = Vector3(0, -sink, reach)
	# The chest swells with the voice, so even a jawless demon visibly speaks.
	model.scale = Vector3.ONE * big * (1 + talk * .05)
	if anim:
		var want: String = "hit" if stagger > .3 else ("attack" if lunge > 0 else "idle")
		var rate := 1.0
		if want == "idle" and absf(going) > .12:
			# The clip nearest to its speed, played as fast as the ground goes by.
			var own := Wardrobe.strides(stats.get("model", kind), self)
			var v := absf(going) / big
			var turn := sqrt(own[0] * own[1]) * (.9 if anim.current_animation == "run" else 1.0)
			want = "run" if v > turn else "walk"
			rate = clampf(v / own[1 if want == "run" else 0], .3, 2.6) * signf(going)
		anim.speed_scale = rate
		if anim.current_animation != want and (want in ["hit", "attack"] or anim.current_animation not in ["hit", "attack"] or not anim.is_playing()):
			anim.play(want, .15)
		if jaw != "":
			parts[jaw].transform = rest[jaw].translated(Vector3.DOWN * talk * .13)
		return
	var fast := clampf(absf(going) / big / 3, 0, 1)
	match kind:
		"gazer":
			model.position.y += sin(clock * 1.8) * .18 + .25
			turn_part("Jaw", Vector3(.12 + sin(clock * 2.5) * .1 + hit * .6 + talk * .6, 0, 0))
			for i in 3:
				turn_part("Tail%d" % i, Vector3(sin(clock * 2 + i) * .35, 0, cos(clock * 1.7 + i) * .2))
		"wraith":
			model.position.y += sin(clock * 1.5) * .15 + .2
			turn_part("Body", Vector3(.09 + fast * .2 + hit * .3, sin(clock * .8) * .15, sin(clock * 1.1) * .06))
			turn_part("Head", Vector3(sin(clock * .9) * .15 - talk * .35, sin(clock * .6) * .35, 0))
			turn_part("ArmL", Vector3(sin(clock * 1.4) * .25 - hit, 0, .1))
			turn_part("ArmR", Vector3(cos(clock * 1.2) * .25 - hit, 0, -.1))
		"hound":
			# Front legs are LegL/R, back legs ArmL/R: a trot when walking, a gallop when running.
			var gallop := absf(going) / big > 3.2
			var some := tread(dt, [["LegL", 0.0], ["LegR", .1], ["ArmL", .5], ["ArmR", .6]] if gallop else [["LegL", 0.0], ["LegR", .5], ["ArmL", .5], ["ArmR", 0.0]])
			turn_part("Body", Vector3(sin(step * TAU + 1) * (.12 if gallop else .03) * some - hit * .3, 0, 0))
			turn_part("Jaw", Vector3(.1 + absf(sin(clock * 3)) * .15 + hit * .5 + talk * .5, 0, 0))
		"boss":
			turn_part("Body", Vector3(sin(clock * .9) * .05 + hit * .25 - stagger * .15, sin(clock * .6) * .12, sin(clock * .8) * .03))
			turn_part("Head", Vector3(sin(clock * 1.1) * .12, sin(clock * .7) * .25, 0))
			turn_part("Jaw", Vector3(.15 + absf(sin(clock * 4.5)) * .1 + hit * .4 + talk * .5, 0, 0))
			for i in 4:
				# Each mutters at its own pace; when Legion speaks or strikes, all of them do, one just after the other.
				var mutter := maxf(0, sin(clock * (2.3 + i * .55) + i * 1.9)) * (.55 + .45 * sin(clock * (5.1 + i) + i))
				var voice := talk * (.55 + .45 * sin(clock * 15 - i * 1.1))
				gulps[i] = move_toward(gulps[i], 0, dt * 3.5)
				open_mouth(i, clampf(maxf(maxf(mutter * .6, voice), maxf(hit, sin(gulps[i] * PI))), 0, 1))
			turn_part("ArmL", Vector3(sin(clock * 1.2) * .25 - hit * 1.8, 0, .15 + sin(clock) * .1))
			turn_part("ArmR", Vector3(-sin(clock * 1.2) * .25 - hit * 1.8, 0, -.15 - sin(clock) * .1))
		_:
			var some := tread(dt, [["LegL", 0.0], ["LegR", .5]])
			var s := -cos(step * TAU) * some * (.45 + fast * .55)      # below 0 with the left foot in front
			var breath := sin(clock * 1.6) * .03
			turn_part("ArmL", Vector3(breath - s * .45 - hit * 1.9, 0, .12))
			turn_part("ArmR", Vector3(breath + s * .45 - hit * 1.9, 0, -.12))
			turn_part("Body", Vector3(.02 + .12 * fast + hit * .3 - stagger * .5, s * .1, cos(step * TAU - 1.6) * .035 * some))
			turn_part("Head", Vector3(sin(clock * 1.3) * .08 - talk * .35, sin(clock * .7) * .15, 0))

## One word spelled. Returns true if that killed it.
func hurt() -> bool:
	words_left -= 1
	if words_left > 0:
		# Every word costs it ground.
		var back := global_position - get_viewport().get_camera_3d().global_position
		back.y = 0
		push = back.normalized() * (1.2 if giant() else 2.6)
		cooldown = maxf(cooldown, 1.5)
	stagger = .8
	burst(18)
	for p in parts.values():
		p.material_overlay = white
	get_tree().create_timer(.08).timeout.connect(func():
		for p in parts.values():
			if is_instance_valid(p):
				p.material_overlay = null)
	if words_left > 0:
		return false
	dead = true
	burst(50)
	var t := create_tween().set_parallel()
	if anim:
		anim.play("death", .1)
		t.tween_interval(.6)
	else:
		t.tween_property(self, "rotation:x", -1.5, .5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(self, "scale", Vector3.ONE * .01, .4).set_delay(1.1 if anim else .6)
	t.chain().tween_callback(queue_free)
	return true

func burst(n: int) -> void:
	var tint: Color = {"gazer": Color(.3, 1, .4), "wraith": Color(.4, .8, 1), "boss": Color(.3, .7, 1)}.get(kind, Color(.9, .85, .7) if anim else Color(1, .35, .05))
	var at := global_position + Vector3.UP * height() * .6
	Effects.splinters(get_parent(), at, n / 2, .22 * big, 5.5 * big, tint)
	var p := Effects.throw(get_parent(), at, Effects.streak(Effects.shared("spark", "streak", tint), .07 * big, .5 * big), n, .7, Vector2(2, 6) * big)
	p.particle_flag_align_y = true
	p.scale_amount_curve = Effects.fading(.4)
