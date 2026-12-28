class_name Rites
extends Node3D
## What a necromancer does in a fight: it calls a fallen demon back, wearing the word it fell to,
## so that word has to be spelled once more. Hitting the necromancer breaks the spell.
## Nobody comes back twice, and neither giants nor necromancers come back at all.

const PAUSE := 4.0               # seconds between two spells
const CAST := 6.5                # and how long one takes
const TINT := Color(.35, 1, .45)

var game: Node
var graves: Array = []           # {kind, entry, at, age}
var now := {}                    # the grave being worked on
var by: Demon
var left := 0.0
var rest := PAUSE
var circle: MeshInstance3D
var word: Label3D

func clear() -> void:
	graves.clear()
	stop()

func bury(d: Demon, entry: Dictionary) -> void:
	if not d.giant() and d.kind != "necromancer" and not d.raised:
		graves.append({"kind": d.kind, "entry": entry, "at": d.global_position, "age": 0.0})

func stop() -> void:
	now = {}
	by = null
	rest = PAUSE
	if circle:
		circle.queue_free()
		circle = null

## A word hit this demon.
func struck(d: Demon) -> void:
	if not now.is_empty() and by == d:
		Effects.blast(game, now.at + Vector3.UP * .4, .8, TINT)
		game.play("fail", 1.2)
		stop()

func step(dt: float) -> void:
	for g in graves.duplicate():
		g.age += dt
		if g.age > 60 or g.at.distance_to(game.player.position) > 32:
			if g != now:
				graves.erase(g)
	if not now.is_empty():
		if not is_instance_valid(by) or by.dead or by not in game.foes:
			stop()
			return
		left -= dt
		by.lunge = maxf(by.lunge, .5)        # arms raised all the while
		var done := clampf(1 - left / CAST, 0, 1)
		circle.scale = Vector3.ONE * (.3 + .7 * done)
		word.modulate.a = done
		word.position.y = .4 + 1.6 * done
		if left <= 0 and not game.view.dragging and game.foes.size() < 3:
			raise()
		return
	rest -= dt
	if rest > 0 or game.foes.size() >= 3:
		return
	var callers: Array = game.foes.filter(func(d): return d.kind == "necromancer" and d.rising <= 0 and d.stagger <= 0)
	var worn: Array = game.foes.map(func(d): return d.entry.word)
	var able := graves.filter(func(g): return g.entry.word not in worn)
	if not callers.is_empty() and not able.is_empty():
		begin(callers[0], able.back())

func begin(who: Demon, grave: Dictionary) -> void:
	by = who
	now = grave
	left = CAST
	circle = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.5
	disc.bottom_radius = 1.5
	disc.height = .05
	disc.material = Rift.glow(TINT, 1.5)
	circle.mesh = disc
	add_child(circle)
	circle.global_position = grave.at + Vector3.UP * .06
	word = Label3D.new()
	word.text = grave.entry.word
	word.font = game.font
	word.font_size = 96
	word.pixel_size = .009
	word.outline_size = 24
	word.modulate = Color(TINT.lightened(.5), 0)
	word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	circle.add_child(word)
	game.play("rise", .6)

func raise() -> void:
	var g := now
	graves.erase(g)
	stop()
	var before: Array = game.wanted()
	var d: Demon = game.horde.spawn(g.kind, g.at)
	d.raised = true
	d.words_left = 1
	d.words_all = 1
	d.queue = [g.entry]
	d.cooldown = 2
	game.play("rise", .8)
	Effects.blast(game, g.at + Vector3.UP, 1.2, TINT)
	game.enlist(d, game.free_lane())
	game.board.add_words(game.wanted(), game.wanted().filter(func(w): return w not in before), game.difficulty())
	game.view.wanted = game.wanted()
	game.measure()
