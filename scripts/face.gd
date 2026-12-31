class_name Face
extends Node
## What a person's face shows: joy, a smile, anger, sadness or fright, and a mouth that moves in speech. The shapes come from Mazat, by way
## of tools/make_mazat_people.py. Left alone, a face follows the motion: "cheer" is glad, and "talk" smiles and speaks.
const MOODS := ["joy", "smile", "angry", "sad", "startled", "wink_l", "wink_r"]
const SOUNDS := ["aa", "ih", "ou", "ee", "oh"]
const QUICK := 5.0                 # how fast a face changes: a fifth of a second for all of it

var shapes := {}                   # name -> [[mesh, number of its shape], ...]
var now := {}                      # name -> how much of it shows
var mood := ""                     # "": as the motion has it
var much := 1.0
var stays := INF                   # seconds left of that mood
var speech := 0.0                  # seconds left of speaking
var clock := randf() * 9
var anim: AnimationPlayer
var blink: Blink

static func teach(model: Node) -> void:
	var found := {}
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in MOODS + SOUNDS:
			var i := m.find_blend_shape_by_name(s)
			if i >= 0:
				found.get_or_add(s, []).append([m, i])
	if found.is_empty():
		return
	var f := Face.new()
	f.shapes = found
	for s in found:
		f.now[s] = 0.0
	var players := model.find_children("*", "AnimationPlayer", true, false)
	f.anim = players[0] if not players.is_empty() else null
	for c in model.get_children():
		if c is Blink:
			f.blink = c
	model.add_child(f)

## Nothing for a model without expressions, such as most of the players' own.
static func of(model: Node) -> Face:
	for c in model.get_children():
		if c is Face:
			return c
	return null

static func show(model: Node, what: String, how_much := 1.0, secs := INF) -> void:
	var f := of(model)
	if f:
		f.mood = what
		f.much = how_much
		f.stays = secs

static func speak(model: Node, secs: float) -> void:
	var f := of(model)
	if f:
		f.speech = secs

## At once, and it stays if the model stands still: for someone turned to stone, or a portrait.
static func fix(model: Node, what: String, how_much := 1.0) -> void:
	show(model, what, how_much)
	var f := of(model)
	if f:
		for s in f.shapes:
			f.put(s, how_much if s == what else 0.0)

func put(s: String, to: float) -> void:
	if is_equal_approx(now[s], to):
		return
	now[s] = to
	for x in shapes[s]:
		x[0].set_blend_shape_value(x[1], to)

func _process(dt: float) -> void:
	clock += dt
	speech -= dt
	stays -= dt
	if stays <= 0:
		mood = ""
		stays = INF
	var doing := String(anim.current_animation) if anim else ""
	var what := mood
	var how := much
	if what == "":
		what = {"cheer": "joy", "talk": "smile"}.get(doing, "")
		how = .85 if doing == "cheer" else .5
	var speaking := speech > 0 or doing == "talk"
	# In phrases, with a breath between them; the mouth of the mood gives way.
	var voice := maxf(0, sin(clock * 11) * .6 + sin(clock * 17.3) * .4) * smoothstep(-.5, -.1, sin(clock * 1.9)) if speaking else 0.0
	if speech > 0:
		voice = maxf(voice, .5)
	for s in now:
		if s in MOODS:
			put(s, move_toward(now[s], how * (.7 if speaking else 1.0) if s == what else 0.0, dt * QUICK))
		else:
			put(s, move_toward(now[s], voice * (.75 if s == "aa" else .4 * (1 + sin(clock * 5.0)) / 2), dt * 14))
	if blink:
		blink.room = 1 - clampf(now.get("joy", 0.0) * 1.0 + now.get("smile", 0.0) * .3, 0, 1)      # eyes that laugh are shut already
