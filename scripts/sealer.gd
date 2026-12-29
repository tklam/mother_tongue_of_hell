class_name Sealer
extends SkeletonModifier3D
## Makes a whole person form the seals of Hands: both arms reach to a place before the chest, and
## the fingers curl. Runs after the body's own motion each frame.

const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]

var amount := 0.0                 # 0 leaves the body's own motion alone, 1 is a full seal
var want := 0.0
var pace := 1.0                   # how fast this person's hands are
var fore := .27                   # metres in front of the chest
var pose: Array = []              # as in Hands.SEALS
var now: Array = []               # for each hand: place, turn, curls
var spin := Quaternion.IDENTITY
var parted := 0.0
var _frame: Array = []            # the hand's own space at rest, inside its bone
var _size := 1.0

static func fits(s: Skeleton3D) -> bool:
	for side in ["_l", "_r"]:
		for b in ["upperarm", "lowerarm", "hand", "middle_01", "index_01", "pinky_01"]:
			if s.find_bone(b + side) < 0:
				return false
	return s.find_bone("spine_03") >= 0 and s.find_bone("pelvis") >= 0

func take(name: String) -> void:
	pose = Hands.SEALS[name]
	want = 1
	parted = 1

func open_palms() -> void:
	pose = [Hands.THROW, [], Vector3.ZERO]
	want = 1

func rest() -> void:
	want = 0

func at_rest(s: Skeleton3D, bone: String) -> Transform3D:
	return s.get_bone_global_rest(s.find_bone(bone))

func measure(s: Skeleton3D) -> void:
	for side in ["l", "r"]:
		var hand := at_rest(s, "hand_" + side)
		var up := (at_rest(s, "middle_01_" + side).origin - hand.origin).normalized()
		var thumb := at_rest(s, "index_01_" + side).origin - at_rest(s, "pinky_01_" + side).origin
		thumb = (thumb - up * thumb.dot(up)).normalized()
		# Right-handed for both: the right hand's palm then faces -X, as its mirror image does.
		_frame.append(hand.basis.orthonormalized().inverse() * Basis(up.cross(thumb), up, thumb))
	_size = (at_rest(s, "middle_01_l").origin - at_rest(s, "hand_l").origin).length() / .099

func _process_modification_with_delta(dt: float) -> void:
	var s := get_skeleton()
	if s == null or pose.is_empty():
		return
	if _frame.is_empty():
		measure(s)
	dt *= pace
	amount = move_toward(amount, want, dt * 4)
	parted = move_toward(parted, 0, dt * 5)
	if amount <= 0:
		now.clear()
		return
	var chest := s.get_bone_global_pose(s.find_bone("spine_03"))
	var facing := s.get_bone_global_pose(s.find_bone("pelvis")).basis.orthonormalized() * at_rest(s, "pelvis").basis.orthonormalized().inverse()
	# The person looks along +Z; Hands is written as seen by its owner, who looks along -Z.
	var view := facing * Basis(Vector3.UP, PI)
	var middle := chest.origin + facing * Vector3(0, .07, fore)
	var k := 1 - exp(-16 * dt)
	spin = spin.slerp(Quaternion(Hands.turn(pose[2])), k)
	for side in 2:
		var goal: Array = pose[0] if side == 0 or pose[1].is_empty() else pose[1]
		if now.size() <= side:
			now.append([goal[0], Quaternion(Hands.turn(goal[1])), goal[2].duplicate()])
		var a: Array = now[side]
		a[0] = a[0].lerp(goal[0], k)
		a[1] = a[1].slerp(Quaternion(Hands.turn(goal[1])), k)
		for f in 5:
			a[2][f] = lerpf(a[2][f], goal[2][f], k)
		var place: Vector3 = Basis(spin) * (a[0] + Vector3(-.05 * sin(parted * PI), 0, 0))
		var turned := Basis(a[1])
		if side == 1:
			# The mirror image, kept right-handed.
			var flip := Basis.from_scale(Vector3(-1, 1, 1))
			turned = flip * turned * flip
			place = Basis(spin) * (Vector3(-1, 1, 1) * (a[0] + Vector3(-.05 * sin(parted * PI), 0, 0)))
		arm(s, "l" if side == 0 else "r", middle + view * place * _size, view * Basis(spin) * turned, _frame[side], a[2], view)

func arm(s: Skeleton3D, side: String, wrist: Vector3, turned: Basis, frame: Basis, curls: Array, view: Basis) -> void:
	var upper := s.find_bone("upperarm_" + side)
	var lower := s.find_bone("lowerarm_" + side)
	var hand := s.find_bone("hand_" + side)
	var a := s.get_bone_global_pose(upper)
	var b := s.get_bone_global_pose(lower)
	var c := s.get_bone_global_pose(hand)
	var start := c.basis.orthonormalized()
	wrist = c.origin.lerp(wrist, amount)
	var one := a.origin.distance_to(b.origin)
	var two := b.origin.distance_to(c.origin)
	var line := wrist - a.origin
	var far := clampf(line.length(), absf(one - two) + .01, one + two - .005)
	line = line.normalized()
	# Elbows point down and outwards.
	var out := view * Vector3(-1 if side == "l" else 1, 0, 0)
	var pole := Vector3.DOWN + out * .55
	pole = (pole - line * pole.dot(line)).normalized()
	var along := (one * one + far * far - two * two) / (2 * far)
	var elbow := a.origin + line * along + pole * sqrt(maxf(0, one * one - along * along))
	var end := a.origin + line * far
	a.basis = Basis(Quaternion((b.origin - a.origin).normalized(), (elbow - a.origin).normalized())) * a.basis
	s.set_bone_global_pose(upper, a)
	b = s.get_bone_global_pose(lower)
	c = s.get_bone_global_pose(hand)
	b.basis = Basis(Quaternion((c.origin - b.origin).normalized(), (end - b.origin).normalized())) * b.basis
	s.set_bone_global_pose(lower, b)
	c = s.get_bone_global_pose(hand)
	var goal := (turned * frame.inverse()).orthonormalized()
	c.basis = Basis(Quaternion(start).slerp(Quaternion(goal), amount))
	s.set_bone_global_pose(hand, c)
	# Curl about the hand's own thumb direction, towards the palm.
	for f in 5:
		for j in 3:
			var i := s.find_bone("%s_0%d_%s" % [FINGERS[f], j + 1, side])
			var most: float = [.15, .3, .3][j] if f == 0 else [1.35, 1.6, 1.0][j]
			var axis := (s.get_bone_global_rest(i).basis.orthonormalized().inverse() * s.get_bone_global_rest(hand).basis.orthonormalized() * frame.z).normalized()
			var rest_turn := s.get_bone_rest(i).basis.get_rotation_quaternion()
			var bent := rest_turn * Quaternion(axis, (-1 if side == "l" else 1) * most * curls[f])
			s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i).slerp(bent, amount))
