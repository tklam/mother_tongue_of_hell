class_name Blink
extends Node
## Closes a character's eyes for a moment, every few seconds. Works for any model whose meshes have a
## shape called "blink".
const SHUT := .06                  # seconds to close,
const HOLD := .05                  # stay closed
const OPEN := .13                  # and open again

var lids: Array = []               # [mesh, number of its shape]
var wait := randf_range(.5, 4)
var room := 1.0                    # how far there is to go, when a smile has half closed them (scripts/face.gd)
var at := -1.0                     # seconds into a blink, or below 0

static func teach(model: Node) -> void:
	var found: Array = []
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var i := m.find_blend_shape_by_name("blink")
		if i >= 0:
			found.append([m, i])
	if not found.is_empty():
		var b := Blink.new()
		b.lids = found
		model.add_child(b)

## The next blink of this model comes after so many seconds: for a camera that is close only for a moment.
static func soon(model: Node, after: float) -> void:
	for b in model.get_children():
		if b is Blink:
			b.wait = after

func _process(dt: float) -> void:
	if at < 0:
		wait -= dt
		if wait > 0:
			return
		at = 0
		wait = .12 if randf() < .15 else randf_range(2, 6)      # now and then twice in a row
	at += dt
	var shut := minf(at / SHUT, 1) if at < SHUT + HOLD else maxf(0, 1 - (at - SHUT - HOLD) / OPEN)
	for l in lids:
		l[0].set_blend_shape_value(l[1], shut * room)
	if at >= SHUT + HOLD + OPEN:
		at = -1
