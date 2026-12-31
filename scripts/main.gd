extends Node3D
## Runs the game: explore the city, meet demons, spell their words, carry on.

enum Mode { MENU, EXPLORE, FIGHT, DEAD, PAUSED, STORY, MAP, QUIET }
const ENGAGE := 19.0             # a hunting demon this close starts a fight, with time to study the board
const HINT_AFTER := 18.0
const TRIAL_HELP := 30.0          # a memory check leaves more time before help comes
const TRIAL := .65                # how often a word due today is one
const MEND_GIFT := 5              # every fifth thing mended holds something
const ECHO_EVERY := 3             # fights between two practice breaks
const FREE_STROKE := 20            # the most MP a word spelled in one stroke gives back
## How hard it is. `harm` and `pace` are the demons' blows and walk in a fight, `help` the wait for a hint, `mix` how many
## swaps more or fewer scramble a word, `crowd` and `join` how many roam and join in, `clock` the time given, `score` the points.
const LEVELS := [
	{"name": "easy", "note": "Fewer, slower demons, softer blows and earlier hints.", "harm": .5, "pace": .75, "help": .6, "mix": -1, "crowd": .7, "join": 2, "clock": 1.4, "score": .75},
	{"name": "normal", "note": "As the story was meant.", "harm": 1.0, "pace": 1.0, "help": 1.0, "mix": 0, "crowd": 1.0, "join": 4, "clock": 1.0, "score": 1.0},
	{"name": "hard", "note": "More, faster demons, harder blows, late hints and half as many points again.", "harm": 1.5, "pace": 1.25, "help": 1.6, "mix": 2, "crowd": 1.25, "join": 5, "clock": .8, "score": 1.5}]
const LANGS := ["ja", "ko", "zht", "yue"]
# Playing volume in dB: all walks sound equally loud, and all fights.
const MUSIC := {"explore": -5.0, "lullaby": -8.5, "wastes": -7.0, "frost": -8.0, "battle": -11.0, "hunt": -11.3, "siege": -10.7, "titan": -9.5}
const WALKS := {"suburb": "lullaby", "graveyard": "lullaby", "industrial": "wastes", "outpost": "wastes", "desert": "wastes", "forest": "frost", "snow": "frost"}   # elsewhere "explore"
const FIGHTS := ["battle", "hunt", "siege"]   # in turn; "titan" is for the giants
const SILENT := -60.0
static var settings_path := "user://settings.cfg"
const LANES := {1: [0.0], 2: [-1.6, 1.6], 3: [-2.1, 0.0, 2.1]}

var mode := Mode.MENU
var learner: Learner
var board: BoardModel
var font: Font
var city: City
var player: Player
var horde := Horde.new()
var stones := {}                 # chunk -> {node, entry}
const WET := {"suburb": 1.0, "industrial": 1.0, "downtown": .55, "graveyard": .5, "forest": .35}   # puddles
var quiet_room: QuietRoom         # while practising in quiet
var model_room: ModelRoom         # while looking at the models
var film: Film                    # between two chapters
var level := 1                    # which of LEVELS
var being_read: Array = []       # stones already taken that stand a moment longer: [node, seconds left]
var taken := {}
var broken := {}                 # chunk -> Broken, mended ones too
var beside: Broken               # the one the player stands at
var mended := 0
var runners: Array = []          # townspeople on their way home
var saved_here := 0
var fading_toast: Tween
var staying := false             # past the goal, but still learning
var went_off := false            # from the way out, since choosing to stay
var honoured := false            # the medal of this chapter has been given
var seals_lit := 0
var seal_beat := 0.0
var footfall := Footfall.new()
var thanks := ""                 # what the last one said
var town_gift := false
var mend_gift := false           # the last one had something in it
var foes: Array = []
var prompts := {}
var hp := 100
var mp := 60                      # magic: every swap costs one
const TRICKLE := 8.0              # seconds for one MP to come back by itself...
const TRICKLE_TO := 10            # ...and only up to here; revising is much faster
var trickle := 0.0
var gift := 0                     # extra magic for the next chapter, from revising after the last
var overdrawn := false            # swapped with no magic left: the next strike is weak
var spent := 0                    # swaps since the board last changed
var strokes := 0                  # and drags
var par := {}                     # word -> fewest swaps it needed when the board last changed
var score := 0
var combo := 0
var kills := 0
var reserves: Array = []          # kinds still to climb out during this fight
var join_in := 0.0
var in_story := false
var chapter := 0
var tale: Dictionary = {}
var teachings: Dictionary = {}
var cast: Array = []              # the survivors, longest away first
var race: Race                    # capture-the-flag chapters
var flash := ColorRect.new()
var rift: Rift                    # the anchor, gate or beacon this chapter leads to
var done := 0.0                   # progress towards the chapter's goal
var won := false
var heroes: Array[Hero] = []
var lessons_left: Array = []
var pickups: Array[Pickup] = []
var held := 0                     # items found of those the chapter's door asks for
var clock_left := INF             # seconds before this chapter is lost
var recipient: Hero               # who the current delivery is for
var errand := {}                  # {items, ask, time, tries}
var nag := 0.0                    # time until a locked door may complain again
var burn := 0.0
var beat := 0.0
var storm := Lightning.new()
var covered := ""                 # name of the hero who will block the next hit
var rites := Rites.new()
var guarding := false             # this fight is for the current rift
var said_radio := 0
var radio_in := 0.0
var yaw_off := 0.0
var pitch_off := 0.0
var heading := Vector3.FORWARD    # from the player towards the pack, fixed for each fight
var sounds := {}
var music := {}                  # name -> AudioStreamPlayer
var music_on := true
var fight_song := "siege"        # the last one played
var saver := false                # graphics that spare the battery
var slow_for := 0.0               # seconds the phone has not kept up
var sharp := 1.0                  # how finely the world is drawn, lowered when it can't
var tile_hints := true           # colour the tiles of the words on show
var voices_on := true
var scares_on := true
var practice_on := true           # short questions where the action pauses anyway
var fights_since := 0             # fights since the last ones
var scare: Scare = null
var speaker := AudioStreamPlayer.new()
var to_say: Array = []            # [word, demon or null] waiting to be spoken
var repeat_in := 0.0
const MEET := 3.2                 # seconds of near standstill for a word never met before
const BY_EAR := .35               # how often a known word is only spoken
var calm_left := 0.0
var greeted := {}                 # words shown for the first time this session
const GATE_FROM := 22.0           # metres from a big gate at which its guards come, with room for a giant in front
const GATE_ROOM := 15.0           # any nearer and they come from the other side of the player
var joined := 0
var hands := Hands.new()          # they form a seal with every swap
var board_live := false           # the board still fits the demons being faced
var sword_button := Button.new()
var walk_button := Button.new()  # guided path: stop and go
var guided := false              # led along a path instead of walking freely
var asked_guided := false        # the player has been asked which
var guide := Guide.new(self)
var talker: Demon = null          # the demon speaking now

var ui := CanvasLayer.new()
var book := BookFx.new()          # the journal opening
var cards := Control.new()
var view := BoardView.new()
var hud := Label.new()
var tip := Label.new()
var compass := Compass.new()
var toast := Label.new()
var red := ColorRect.new()
var hp_bar := ProgressBar.new()
var mp_bar := ProgressBar.new()
var book_button := Button.new()
var map_near := Button.new()
var map_far := Button.new()
var menu_roll: ScrollContainer    # the part of a menu that scrolls when it is too tall
var menu_inner: VBoxContainer
static var fake_inset := Vector4.ZERO   # for tests: a camera notch (left, top, right, bottom)
var menu := PanelContainer.new()
var menu_box := VBoxContainer.new()
var pause_button := Button.new()
var eye_button := Button.new()
var map_close := Button.new()
var map := MapView.new()
var clock_label := Label.new()
var scope := ColorRect.new()
var marks := Control.new()
var gloom := ColorRect.new()      # red edges when health is low
var weather: CPUParticles3D
var lift_up := Button.new()
var lift_down := Button.new()
var env: Environment
var sun: DirectionalLight3D
var stick_ring := Control.new()

func _ready() -> void:
	font = load("res://assets/fonts/noto_ja.otf")
	get_tree().quit_on_go_back = false
	build_world()
	build_ui()
	for s in ["tick", "shot", "death", "growl", "hurt", "wrong", "pickup", "bolt", "boom", "step", "tread", "rise", "ding", "clock", "heart", "unlock", "chest", "thunder", "sizzle", "fail", "horn", "shriek", "page", "book"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sounds/%s.wav" % s)
		p.max_polyphony = 4
		add_child(p)
		sounds[s] = p
	for s in MUSIC:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/music/%s.ogg" % s)
		p.stream.loop = true
		p.volume_db = SILENT
		add_child(p)
		music[s] = p
	# Demons speak through a cellar; everyone else speaks clearly.
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, "Demon")
	var hall := AudioEffectReverb.new()
	hall.room_size = .6
	hall.wet = .22
	hall.dry = .9
	AudioServer.add_bus_effect(bus, hall)
	add_child(speaker)
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		voices_on = cfg.get_value("audio", "voices", true)
		scares_on = cfg.get_value("play", "scares", true)
		practice_on = cfg.get_value("play", "practice", true)
		music_on = cfg.get_value("audio", "music", true)
		level = clampi(int(cfg.get_value("play", "level", 1)), 0, LEVELS.size() - 1)
		tile_hints = cfg.get_value("play", "tile_hints", true)
		saver = cfg.get_value("play", "saver", false)
		asked_guided = cfg.has_section_key("play", "guided")
		guided = cfg.get_value("play", "guided", false)
	apply_graphics()
	tale = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	teachings = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))
	horde.fired.connect(throw_bolt)
	rites.game = self
	add_child(rites)
	horde.trod.connect(func(d):
		# The ground shakes before it comes round the corner.
		var near := clampf(1 - d.position.distance_to(player.position) / 45, 0, 1)
		if near > 0 and (mode == Mode.EXPLORE or mode == Mode.FIGHT):
			sounds.boom.volume_db = linear_to_db(near)
			play("boom", .5)
			player.shake = maxf(player.shake, near * .45))
	add_child(horde)
	player.stepped.connect(func(): if mode == Mode.EXPLORE and player.is_on_floor(): play("step", randf_range(.85, 1.15)))
	add_child(footfall)
	new_city()
	Effects.warm.call_deferred(player.camera)
	show_menu()

# ---------------------------------------------------------------- world

func build_world() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(.05, .015, .04)
	sky_mat.sky_horizon_color = Color(.62, .16, .05)
	sky_mat.ground_horizon_color = Color(.5, .12, .05)
	sky_mat.ground_bottom_color = Color(.05, .02, .02)
	sky_mat.sky_curve = .12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = .35
	env.ambient_light_color = Color(.55, .38, .45)
	env.ambient_light_energy = .75
	env.fog_enabled = true
	env.fog_light_color = Color(.42, .12, .06)
	env.fog_density = .016
	env.fog_sky_affect = .25
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.75
	env.adjustment_enabled = true
	env.adjustment_saturation = .95
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-.65, .6, 0)
	sun.light_color = Color(1, .62, .4)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45
	add_child(sun)
	player = Player.new()
	add_child(player)
	add_child(hands)
	add_child(storm)

func new_city() -> void:
	rites.clear()
	if city:
		city.queue_free()
	horde.clear()
	for h in heroes:
		h.queue_free()
	heroes.clear()
	for p in pickups:
		p.queue_free()
	pickups.clear()
	if recipient:
		recipient.queue_free()
	recipient = null
	errand = {}
	for c in stones.keys():
		stones[c].node.queue_free()
	stones.clear()
	for s in being_read:
		s[0].queue_free()
	being_read.clear()
	for b in broken.values():
		if is_instance_valid(b):
			b.queue_free()
	broken.clear()
	runners.clear()
	saved_here = 0
	town_gift = false
	mend_gift = false
	thanks = ""
	beside = null
	taken.clear()
	city = City.new()
	var c := this_chapter()
	city.world_seed = int(c.seed) if in_story else randi()
	city.theme_name = c.theme if in_story else Themes.ALL.keys()[randi() % Themes.ALL.size()] if learner else "downtown"
	city.theme = Themes.ALL[city.theme_name]
	if in_story and c.has("tower"):
		city.plan[Vector2i(int(c.at[0]), int(c.at[1]))] = int(c.tower)
	if in_story:
		city.blight = .06 * int(c.act)
		if c.has("at"):
			var home := Vector2i(int(c.at[0]), int(c.at[1]))
			for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				if home + d != Vector2i.ZERO:
					city.rot[home + d] = true
	if learner:
		city.font = font
		city.runes = learner.pool
		Elevator.font = font
		Elevator.word = "エレベーター" if learner.code == "ja" else ""     # too long for the board, so not in the list
		Tower.font = font
		Tower.words.clear()
		for w in learner.words:
			if w.gloss == "elevator":
				Elevator.word = w.word
			if w.gloss in ["stairs", "red", "yellow", "blue", "green"] and not Tower.words.has(w.gloss):
				Tower.words[w.gloss] = w
	add_child(city)
	paint_sky(city.theme)
	horde.city = city
	city.chunk_added.connect(fill_chunk)
	city.chunk_removed.connect(drop_chunk)
	player.position = city.settle(Vector3(0, 0, 4)) + Vector3.UP * .05
	player.velocity = Vector3.ZERO
	player.yaw = 0
	player.pitch = 0
	city.update_around(player.position, 1000)

func this_chapter() -> Dictionary:
	return tale.chapters[chapter]

func paint_sky(look: Dictionary) -> void:
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = look.sky[0]
	sky.sky_horizon_color = look.sky[1]
	sky.ground_horizon_color = look.sky[1].darkened(.2)
	sky.ground_bottom_color = look.sky[0]
	Effects.clouds(sky, look.sky[1])
	env.fog_light_color = look.fog[0]
	env.fog_density = look.fog[1]
	env.ambient_light_color = look.ambient
	Surface.rain(WET.get(city.theme_name, 0.0), look.sky)
	sun.light_color = look.sun[0]
	sun.light_energy = look.sun[1] * Surface.sunlight(sun)
	if weather:
		weather.queue_free()
	weather = Effects.weather(look.weather)
	add_child(weather)
	weather.visible = not saver

func danger() -> float:
	return kills / 5.0 + (chapter * .35 if in_story else 0.0)

func fill_chunk(c: Vector2i) -> void:
	if learner == null:
		return
	var plenty: bool = in_story and this_chapter().goal == "words"
	for i in city.spots[c].size():
		var key := Vector3i(c.x, c.y, i)
		if not taken.has(key) and (plenty or randf() < .5):
			add_stone(key, city.spots[c][i])
	if not (in_story and this_chapter().goal == "race") and not taken.has(Vector3i(c.x, c.y, -7)) and randf() < .4:
		add_broken(c, city.clear(city.settle(City.chunk_corner(c) + Vector3(City.T * 1.6, 0, 3.0)), 1.3))
	# One of the cast stays free, to be the friend at the end of an errand.
	if randf() < (.04 if in_story else .1) and c != Vector2i.ZERO and heroes.size() < teachings.heroes.size() - 1:
		add_hero(city.settle(City.chunk_corner(c) + Vector3(City.T, 0, 2.6)))
	if not in_story and randf() < .07 and c != Vector2i.ZERO:
		add_pickup("chest", "", city.settle(City.chunk_corner(c) + Vector3(2.6, 0, City.T)))

func drop_chunk(c: Vector2i) -> void:
	if broken.has(c):
		if is_instance_valid(broken[c]) and broken[c] not in foes:
			lose_sight(broken[c])
			broken[c].queue_free()
		broken.erase(c)
	for key in stones.keys():
		if key.x == c.x and key.y == c.y:
			stones[key].node.queue_free()
			stones.erase(key)

# ---------------------------------------------------------------- heroes

## Who comes next: whoever has been away longest. Nobody is ever in two places, so if the whole
## cast is about, one of them leaves: someone already met and out of sight, if possible.
func next_hero(but := "") -> Dictionary:
	if cast.is_empty():
		cast = teachings.heroes.duplicate()
		cast.shuffle()
	var about: Array = heroes.map(func(h): return h.who.id)
	if recipient:
		about.append(recipient.who.id)
	var free := cast.filter(func(p): return p.id not in about and p.id != but)
	var who: Dictionary
	if not free.is_empty():
		who = free[0]
	else:
		var leaving := heroes.filter(func(h): return h.who.id != but)
		var worth := func(h): return (200 if h.met else 0) + (100 if h.position.distance_to(player.position) > 25 else 0) - cast.find(h.who)
		leaving.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
		who = leaving[0].who
		heroes.erase(leaving[0])
		leaving[0].queue_free()
	cast.erase(who)
	cast.append(who)
	return who

func add_hero(at: Vector3) -> void:
	if lessons_left.is_empty():
		lessons_left = teachings.lessons[learner.code].duplicate()
		lessons_left.shuffle()
	var h := Hero.new()
	add_child(h)
	h.setup(next_hero(), lessons_left.pop_back(), font)
	h.position = city.clear(at, .8)
	heroes.append(h)

## Heroes speak up when you come close and nothing is chasing you.
func meet_heroes(hunters: int) -> bool:
	for h in heroes:
		var gap := h.position.distance_to(player.position)
		if gap > 90 and (h.met or (gap > 160 and not in_story)):
			heroes.erase(h)
			h.queue_free()
			return false
		if gap < 9:
			h.face(player.position)
		if gap < 3.4 and not h.met:
			if hunters > 0:
				tip.text = "%s: \"Shake them off first, then we'll talk!\"" % h.who.name.capitalize()
				return true
			h.met = true
			h.greet()
			play("pickup")
			covered = h.who.name.capitalize()
			heal(30)
			for w in h.lesson[2]:
				learner.introduce(w)
			var pages: Array = []
			if not h.who.id in learner.friends:      # the first time, how they kept their words
				learner.friends.append(h.who.id)
				pages.append([h.who.name, h.who.past.format({"lang": learner.info.name})])
			learner.save()
			var hello: String = h.who.hello[randi() % h.who.hello.size()]
			tell(pages + [[h.who.name, hello + "\n\n" + h.lesson[0] + "\n\n" + h.lesson[1]],
				[h.who.name, "\"Go on. I'll keep an eye on you.\"\n\nYou feel stronger. %s will block the next hit you take." % covered]],
				practise.bind(h.who.name, offer_errand.bind(h), 2, h.lesson[2]))
			return true
	return false

# ---------------------------------------------------------------- lifts and fireballs

func ride(way: int) -> void:
	if mode == Mode.EXPLORE and player.lift:
		player.lift.request(player.lift.target + way)
		play("ding", 1.1)

func use_lifts() -> void:
	var was := player.lift
	if was and was.calm > 0 and was.calm < .02:
		play("ding")
	player.lift = null
	var t := city.tower_at(player.position)
	if t == null:
		return
	if t.lift.holds(player.position):
		player.lift = t.lift
	elif Vector2(player.position.x - t.lift.global_position.x, player.position.z - t.lift.global_position.z).length() < 4.2:
		t.lift.request(t.floor_of(player.position.y))

func throw_bolt(d: Demon) -> void:
	if mode != Mode.EXPLORE and mode != Mode.FIGHT:
		return
	var b := Bolt.new()
	horde.add_child(b)
	b.launch(d, player)
	b.struck.connect(func(it):
		play("boom", randf_range(.9, 1.1))
		hit_player(it.damage / 2 if wears("ward") else it.damage))
	play("bolt", randf_range(.9, 1.1))

## Any damage. Returns false if a hero blocked it.
func hit_player(amount: int) -> bool:
	if mode != Mode.EXPLORE and mode != Mode.FIGHT:
		return false
	if covered != "":
		say("%s blocks it!" % covered)
		covered = ""
		play("wrong")
		return false
	hp = maxi(0, hp - maxi(1, roundi(amount * rule("harm"))))
	combo = 0
	red.color.a = .45
	player.shake = maxf(player.shake, .45 + amount * .03)
	play("hurt")
	if hp <= 0:
		die()
	return true

## A glowing stone that teaches a new word before any demon asks for it.
# ---------------------------------------------------------------- broken things

## Usually wears its own name; once that is well known, a word that needs practice instead.
func add_broken(c: Vector2i, at: Vector3) -> void:
	var about: Array = broken.values().filter(func(b): return is_instance_valid(b)).map(func(b): return b.gloss)
	var best: Array = []
	var most := -1.0
	# People and things about equally; those not yet saved first.
	var folk := randf() < .5
	for t in Petrified.PEOPLE if folk else Broken.THINGS:
		if t[0] in about:
			continue
		for w in learner.words:
			if w.gloss == t[0]:
				var met: bool = learner.memory.has(w.word)
				var score := randf() + (learner.weakness(w.word) * 2 + (3.0 if learner.is_fading(w.word) else 0.0) if met else (1.5 if learner.budget > 0 else -1.0))
				if folk and t[0] not in learner.rescued:
					score += 4
				if score > most:
					most = score
					best = [t, w]
				break
	if best.is_empty():
		return
	var word: Dictionary = best[1]
	if most < 1.5 or (folk and most < 5.5 and learner.memory.has(word.word) and randf() < .3):
		var other := (learner.weakest(3) + learner.fading().slice(0, 3)).filter(func(w): return broken.values().all(func(b): return not is_instance_valid(b) or b.entry.word != w.word))
		if not other.is_empty():
			word = other[randi() % other.size()]
	var b: Broken = Petrified.new() if best[0] in Petrified.PEOPLE else Broken.new()
	add_child(b)
	b.become(best[0], word)
	b.position = at
	b.rotation.y = randf() * TAU
	broken[c] = b

## Its word shows while the player stands near and nobody is after them.
func look_for_broken(hunters: int) -> void:
	var near: Broken = null
	if hunters == 0 and foes.is_empty():
		for b in broken.values():
			if is_instance_valid(b) and not b.dead and b.position.distance_to(player.position) < 5.0:
				near = b
	if near != beside:
		lose_sight(beside)
		beside = near
		if beside:
			beside.seen = true
			if not beside.decided:
				beside.decided = true
				beside.by_ear = can_listen(beside) and randf() < .5
			greet(beside)
			play("ding", .7)
			growl_word(beside)
	if beside:
		tip.text = "Turned to stone. Say who this was." if beside is Petrified and beside.entry.gloss == beside.gloss else ("Turned to stone. Say the word." if beside is Petrified else "It has lost its name.")

func lose_sight(b) -> void:
	if b != null and is_instance_valid(b):
		b.seen = false
		if prompts.has(b):
			prompts[b].queue_free()
			prompts.erase(b)
	if b == beside:
		beside = null

func mend(b: Broken) -> void:
	b.hurt()
	if b is Petrified:
		saved_someone(b)
	foes.erase(b)
	lose_sight(b)
	taken[Vector3i(City.chunk_of(b.position).x, City.chunk_of(b.position).y, -7)] = true
	for c in broken:
		if broken[c] == b:
			taken[Vector3i(c.x, c.y, -7)] = true
	if not b is Petrified:
		mended += 1
		mend_gift = mended % MEND_GIFT == 0
	fights_since = -1                 # that was practice too
	heal(12)
	recharge(12)
	play("chest", 1.3)

## Their thanks: something at once, according to who they are, and for each new face a little strength for good.
func saved_someone(b: Petrified) -> void:
	b.flee(city, player.position)
	runners.append(b)
	saved_here += 1
	score += 300
	var line := "\"%s\"" % b.row[2]
	match b.row[3]:
		"heal":
			hp = max_hp()
		"magic":
			mp = max_mp()
		"cover":
			covered = "The " + b.gloss
		"calm":
			calm_left = maxf(calm_left, 40)
		"score":
			score += 700
	line += "\n" + Petrified.THANKS[b.row[3]]
	if b.gloss not in learner.rescued:
		learner.rescued.append(b.gloss)
		hp += 2
		line += "\nSaved %d of %d  ·  2 more health and 1 more magic, for good" % [learner.rescued.size(), Petrified.PEOPLE.size()]
		if learner.rescued.size() % 5 == 0:
			town_gift = true
	learner.save()
	thanks = line

func run_home(dt: float) -> void:
	for r in runners.duplicate():
		if not is_instance_valid(r) or r.is_queued_for_deletion() or r.run_on(dt, player.position):
			runners.erase(r)
			if is_instance_valid(r):
				r.queue_free()

## Everyone turned back so far, and gaps for those still stone.
## What is still known after days away, and how sure that is.
func memory_page(before: int) -> void:
	blank_menu("MEMORY")
	menu_inner.add_child(note_label("Now and then a word from another day comes FROM MEMORY: only its meaning, no help. Only the first try of a day counts."))
	for part in [["Spelled from the meaning", true], ["Picked from a few answers\n(some are lucky guesses)", false]]:
		var head := note_label(part[0])
		head.add_theme_color_override("font_color", Color(1, .6, .2))
		menu_inner.add_child(head)
		for span in Learner.SPANS:
			var r := learner.retention(span[0], span[1], part[1])
			var much := "nothing yet" if r[1] == 0 else "%d of %d words%s" % [r[0], r[1], "   %d%%" % roundi(100.0 * r[0] / r[1]) if r[1] >= Learner.ENOUGH else "   too few to judge"]
			var l := note_label("%s:   %s" % [span[2], much])
			l.modulate.a = .5 if r[1] == 0 else 1.0
			menu_inner.add_child(l)
	menu_box.add_child(row_of_buttons([["Back", journal.bind(before), false]]))

func town_page(before: int, page := 0) -> void:
	var many: int = learner.rescued.size()
	blank_menu("TOWNSPEOPLE")
	menu_inner.add_child(note_label("%d of %d are home.\nThey gave you %d health and %d magic. Every five bring a present." % [many, Petrified.PEOPLE.size(), many * 2, many]))
	for row in Petrified.PEOPLE.slice(page * PAGE, (page + 1) * PAGE):
		var found := learner.words.filter(func(w): return w.gloss == row[0])
		if row[0] in learner.rescued and not found.is_empty():
			menu_inner.add_child(word_row(found[0]))
		else:
			menu_inner.add_child(note_label("?   still stone somewhere"))
	var pages := ceili(float(Petrified.PEOPLE.size()) / PAGE)
	menu_box.add_child(row_of_buttons([["<", town_page.bind(before, page - 1), page == 0], ["%d / %d" % [page + 1, pages], town_page.bind(before, page), true], [">", town_page.bind(before, page + 1), page == pages - 1]]))
	menu_box.add_child(row_of_buttons([["Back", journal.bind(before), false]]))

func add_stone(c: Vector3i, at: Vector3) -> void:
	var lying: Array = stones.values().map(func(s): return s.entry.word)
	var weak := learner.weakest().filter(func(w): return w.word not in lying)
	# A stone teaches a new word, or goes over a weak one again.
	var e: Dictionary = weak[0] if not weak.is_empty() and randf() < .4 else learner.next_new(lying)
	if e.is_empty():
		return
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var gem := Effects.crystal(Color(.1, .6, 1), Vector3(1.05, 1.3, 1.05), 1.1)
	gem.position.y = .8
	n.add_child(gem)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(.3, .7, 1)
	lamp.omni_range = 7
	lamp.position.y = 1.5
	n.add_child(lamp)
	Effects.halo(n, Color(.2, .6, 1), 2.8, .8, Vector3(0, .8, 0))
	for row in [[e.word, 110, 2.35, Color(.85, .95, 1)], [e.reading + "  ·  " + e.gloss, 52, 1.75, Color(1, .8, .4)]]:
		var l := Label3D.new()
		l.text = row[0]
		l.font = font
		l.font_size = row[1]
		l.outline_size = 18
		l.pixel_size = .006
		l.position.y = row[2]
		l.modulate = row[3]
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		n.add_child(l)
	stones[c] = {"node": n, "entry": e}

# ---------------------------------------------------------------- UI

func label(l: Label, px: int, colour: Color) -> void:
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE

func build_ui() -> void:
	add_child(ui)
	red.color = Color(.8, 0, 0, 0)
	red.set_anchors_preset(Control.PRESET_FULL_RECT)
	red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(red)
	flash.color.a = 0
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash)
	for it in [[gloom, "uniform float strength = 0.0; void fragment() { float d = length(UV - .5) * 1.42; COLOR = vec4(.55, 0., 0., smoothstep(.45, 1., d) * strength); }"],
			[scope, "uniform float aspect = 1.0; void fragment() { vec2 p = (UV - .5) * vec2(aspect, 1.); float r = min(.44, aspect * .3); float d = min(length(p - vec2(r * .62, 0.)), length(p + vec2(r * .62, 0.))); COLOR = vec4(0., 0., 0., smoothstep(r - .012, r, d)); }"]]:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item; " + it[1]
		var mat := ShaderMaterial.new()
		mat.shader = sh
		it[0].material = mat
		it[0].set_anchors_preset(Control.PRESET_FULL_RECT)
		it[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(it[0])
	gloom.material.set_shader_parameter("strength", 0.0)
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(draw_marks)
	ui.add_child(marks)
	stick_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	stick_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_ring.draw.connect(draw_stick)
	ui.add_child(stick_ring)
	cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(cards)
	view.visible = false
	view.released.connect(on_release)
	view.stepped.connect(func(): play("tick", 1 + minf(view.moves, 12) * .05))
	view.swapped.connect(spend)
	view.swapped.connect(func(): hands.next_seal(seal_colour()))
	ui.add_child(view)
	for it in [[hp_bar, Color(.8, .12, .06), "HP"], [mp_bar, Color(.2, .42, .95), "MP"]]:
		var bar: ProgressBar = it[0]
		bar.custom_minimum_size = Vector2(236, 32)
		bar.size = Vector2(236, 32)
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var full := StyleBoxFlat.new()
		full.bg_color = it[1]
		full.set_corner_radius_all(5)
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0, 0, 0, .6)
		back.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("fill", full)
		bar.add_theme_stylebox_override("background", back)
		ui.add_child(bar)
		var name_of := Label.new()
		label(name_of, 24, Color.WHITE)
		name_of.position = Vector2(10, -2)
		bar.add_child(name_of)
		bar.set_meta("name", it[2])
	label(hud, 21, Color(1, .9, .8))
	ui.add_child(hud)
	ui.add_child(compass)
	for l in [tip, toast]:
		label(l, 20, Color(1, .8, .5))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui.add_child(l)
	pause_button.text = "II"
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.custom_minimum_size = Vector2(52, 44)
	pause_button.pressed.connect(pause)
	ui.add_child(pause_button)
	book_button.focus_mode = Control.FOCUS_NONE
	book_button.custom_minimum_size = Vector2(52, 44)
	book_button.pressed.connect(open_journal)
	book_button.draw.connect(draw_book)
	ui.add_child(book_button)
	sword_button.focus_mode = Control.FOCUS_NONE
	sword_button.pressed.connect(toggle_board)
	sword_button.flat = true
	sword_button.draw.connect(draw_swords)
	ui.add_child(sword_button)
	walk_button.focus_mode = Control.FOCUS_NONE
	walk_button.flat = true
	walk_button.pressed.connect(func(): guide.walking = not guide.walking)
	walk_button.draw.connect(draw_walk)
	ui.add_child(walk_button)
	# Order matters: marks over the scope, buttons over both.
	map.game = self
	map.tapped.connect(toggle_map)
	ui.add_child(map)
	for b in [[map_far, "−", .8], [map_near, "+", 1.25]]:
		b[0].text = b[1]
		b[0].focus_mode = Control.FOCUS_NONE
		b[0].add_theme_font_size_override("font_size", 28)
		b[0].custom_minimum_size = Vector2(73, 46)
		b[0].pressed.connect(func(): map.scale_by(b[2]))
		ui.add_child(b[0])
	map_close.text = "Close"
	map_close.pressed.connect(toggle_map)
	eye_button.text = "Look"
	eye_button.pressed.connect(toggle_zoom)
	for b in [map_close, eye_button]:
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(88 if b == eye_button else 112, 48)
		ui.add_child(b)
	label(clock_label, 26, Color(1, .92, .8))
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(clock_label)
	for b in [[lift_up, "▲", 1], [lift_down, "▼", -1]]:
		b[0].text = b[1]
		b[0].add_theme_font_override("font", font)
		b[0].add_theme_font_size_override("font_size", 34)
		b[0].focus_mode = Control.FOCUS_NONE
		b[0].size = Vector2(84, 72)
		b[0].pressed.connect(ride.bind(b[2]))
		ui.add_child(b[0])
	var box := StyleBoxFlat.new()
	box.bg_color = Color(.05, .02, .03, .9)
	box.border_color = Color(.8, .25, .08)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(28)
	menu.add_theme_stylebox_override("panel", box)
	menu_box.add_theme_constant_override("separation", 12)
	menu.add_child(menu_box)
	ui.add_child(menu)
	book.rustle.connect(func(): play("page", randf_range(.9, 1.2)))
	ui.add_child(book)

func draw_stick() -> void:
	if mode == Mode.EXPLORE and player.stick_id >= 0:
		stick_ring.draw_circle(player.stick_from, 80, Color(1, 1, 1, .12))
		stick_ring.draw_circle(player.stick_from + player.stick * 80, 34, Color(1, .6, .3, .5))

## Room the phone's camera and rounded corners take from each side: left, top, right, bottom.
func inset() -> Vector4:
	if fake_inset != Vector4.ZERO or not OS.has_feature("mobile"):
		return fake_inset
	var win := Vector2(DisplayServer.window_get_size())
	var ok := Rect2(DisplayServer.get_display_safe_area())
	if win.x < 1 or ok.size.x < 1:
		return Vector4.ZERO
	var k := get_viewport().get_visible_rect().size / win
	return Vector4(maxf(0, ok.position.x) * k.x, maxf(0, ok.position.y) * k.y, maxf(0, win.x - ok.end.x) * k.x, maxf(0, win.y - ok.end.y) * k.y)

func menu_width() -> float:
	var s := get_viewport().get_visible_rect().size
	var i := inset()
	return minf(620 if s.y > s.x else 760, s.x - 2 * maxf(i.x, i.z) - 84)

## An empty menu; what goes into `menu_inner` scrolls when the screen is too short for it.
func blank_menu(title: String) -> void:
	for c in menu_box.get_children():
		menu_box.remove_child(c)
		c.queue_free()
	var t := Label.new()
	label(t, 38 if title.length() < 18 else 29, Color(1, .35, .1))
	t.text = title
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_box.add_child(t)
	menu_roll = ScrollContainer.new()
	menu_roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_inner = VBoxContainer.new()
	menu_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_inner.add_theme_constant_override("separation", 10)
	menu_roll.add_child(menu_inner)
	menu_box.add_child(menu_roll)
	menu.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func open_menu(title: String, body: String, buttons: Array) -> void:
	blank_menu(title)
	var b := Label.new()
	label(b, 20, Color(.95, .88, .8))
	b.text = body
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_inner.add_child(b)
	b.visible = body != ""
	# A few buttons stay in reach below the text; a long list scrolls.
	var into: Container = menu_inner if buttons.size() > 4 or buttons.any(func(d): return d.size() > 2) else menu_box
	for d in buttons:
		var x := Button.new()
		x.text = d[0]
		x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		x.add_theme_font_override("font", font)
		x.add_theme_font_size_override("font_size", 24)
		x.custom_minimum_size = Vector2(0, 54)
		if d[1] == null:
			x.disabled = true
		else:
			x.pressed.connect(d[1])
		x.mouse_filter = Control.MOUSE_FILTER_PASS
		into.add_child(x)
		if d.size() > 2:
			var note := Label.new()
			label(note, 17, Color(.85, .75, .65))
			note.text = d[2]
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			into.add_child(note)
	fit_menu()

## Keeps the menu inside the screen, whatever its text and however the phone is turned.
func fit_menu() -> void:
	if not menu.visible or not is_instance_valid(menu_roll):
		return
	var s := get_viewport().get_visible_rect().size
	var i := inset()
	var w := menu_width()
	menu_box.custom_minimum_size.x = w
	var others := 0.0
	for c in menu_box.get_children():
		if c != menu_roll and c.visible:
			others += c.get_combined_minimum_size().y + 12
	var room := s.y - i.y - i.w - others - 76
	menu_roll.custom_minimum_size = Vector2(w, minf(menu_inner.get_combined_minimum_size().y, maxf(60, room)))
	menu.reset_size()
	menu.position = Vector2((s.x - menu.size.x) / 2, i.y + (s.y - i.y - i.w - menu.size.y) / 2)

func show_menu() -> void:
	mode = Mode.MENU
	player.stop()
	view.visible = false
	var rows: Array = []
	var finished := false
	for code in LANGS:
		var l := Learner.new(code)
		finished = finished or l.story >= tale.chapters.size()
		var n := l.fading().size()
		rows.append(["%s  ·  %s   (%d/%d)%s" % [l.info.native, l.info.name, l.mastered(), l.words.size(), "   %d fading" % n if n > 0 else ""], choose_mode.bind(code)])
	rows.append(["Films  (%d/%d)" % [films_open().size(), Film.SCENES.size() + 1], films_page.bind(show_menu)])
	if finished:
		rows.append(["Model viewer", view_models.bind(show_menu)])
	rows.append(["Your own models", models_menu])
	rows.append(["Credits and licences", credits_menu])
	open_menu("MOTHER TONGUE OF HELL", "Which language are you learning?", rows)

## Who made what, and the texts their licences ask to go with the game.
func credits_menu() -> void:
	var parts := Engine.get_copyright_info()
	var inside := "\n\n".join(parts.map(func(c): return c.name + "\n" + "\n".join(c.parts.map(func(p): return "© " + ", ".join(p.copyright) + "\n" + p.license))))
	open_menu("CREDITS", FileAccess.get_file_as_string("res://assets/licenses/credits.txt"), [
		["This game: GNU GPL 3", licence.bind("GNU GENERAL PUBLIC LICENSE", FileAccess.get_file_as_string("res://assets/licenses/GPL-3.0.txt"), credits_menu)],
		["Godot Engine", licence.bind("GODOT ENGINE", FileAccess.get_file_as_string("res://assets/licenses/godot.txt"), credits_menu)],
		["Noto Sans CJK, the font", licence.bind("NOTO SANS CJK", FileAccess.get_file_as_string("res://assets/licenses/Noto_Sans_CJK_OFL.txt"), credits_menu)],
		["Parts inside Godot", licence.bind("INSIDE GODOT", inside, credits_menu)],
		["Their licences", licences_menu],
		["Back", show_menu]])

func licences_menu() -> void:
	var all := Engine.get_license_info()
	open_menu("LICENCES", "", all.keys().map(func(n): return [n, licence.bind(n.to_upper(), all[n], licences_menu)]) + [["Back", credits_menu]])

func licence(title: String, text: String, back: Callable) -> void:
	open_menu(title, text, [["Back", back]])

## Players' own characters, from Blender or elsewhere (mods/README.md).
func models_menu(news := "") -> void:
	var rows: Array = []
	for who in Wardrobe.HEROES + Wardrobe.DEMONS:
		rows.append([Wardrobe.LABELS.get(who, who.capitalize()) + ("   ★" if Wardrobe.own(who) else ""), model_menu.bind(who)])
	if OS.has_feature("pc"):
		rows.append(["Open the models folder", func():
			DirAccess.make_dir_recursive_absolute(Wardrobe.folder)
			OS.shell_open(ProjectSettings.globalize_path(Wardrobe.folder))])
	rows.append(["Back", show_menu])
	open_menu("YOUR OWN MODELS", news if news != "" else "Whom would you like to replace?", rows)

func model_menu(who: String) -> void:
	open_menu(Wardrobe.LABELS.get(who, who.capitalize()).to_upper(), "Wearing your model." if Wardrobe.own(who) else "", [
		["Choose a .glb file", pick_model.bind(who)],
		["Use the original", func():
			Wardrobe.drop(who)
			models_menu()] if Wardrobe.own(who) else ["Use the original", null],
		["Back", models_menu]])

func pick_model(who: String) -> void:
	var chosen := func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if ok and not paths.is_empty():
			take_model.call_deferred(who, paths[0])
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DisplayServer.file_dialog_show("Choose a model", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray() if OS.has_feature("mobile") else PackedStringArray(["*.glb;3D model"]), chosen)
		return
	var d := FileDialog.new()
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.filters = PackedStringArray(["*.glb;3D model"])
	d.file_selected.connect(func(p: String): chosen.call(true, PackedStringArray([p]), 0))
	d.visibility_changed.connect(func():
		if not d.visible:
			d.queue_free())
	add_child(d)
	d.popup_centered_ratio(.9)

func take_model(who: String, path: String) -> void:
	if Wardrobe.put(path, who):
		models_menu("Done. Look out for your model.")
	else:
		models_menu("The game can't use that file. It needs a .glb with a mesh in it, up to 64 MB.")

func choose_mode(code: String) -> void:
	var l := Learner.new(code)
	var total: int = tale.chapters.size()
	open_menu(l.info.name.to_upper(), (still_to_learn(l, true) if l.story >= total else "Close the gate to LLM Hell,\nor see how long you last.") + fading_note(l), [
		["Play a chapter again", choose_chapter.bind(code)] if l.story >= total else ["Begin the story" if l.story == 0 else "Continue: chapter %d" % (l.story + 1), set_out.bind(go_on.bind(code, l.story))],
		["Chapters  (%d/%d)" % [l.story, total], choose_chapter.bind(code)] if l.story < total else [],
		["Endless  (best %d)" % l.best, set_out.bind(start.bind(code))],
		["Quiet practice, with music", practise_quietly.bind(code)],
		["Daily revision  (%d fading)" % l.fading().size(), daily.bind(code) if Revision.ready_for(l) else null],
		["Train weak words  (%d)" % l.weakest().size(), train.bind(code) if l.weakest().size() > 0 else null],
		["Difficulty: " + rule("name"), func():
			next_level()
			choose_mode(code), rule("note")],
		["Back", show_menu]].filter(func(b): return not b.is_empty()))

## Everyone on a turntable, once the gate is closed: scripts/model_room.gd. `after` is the menu to go back to.
func view_models(after: Callable) -> void:
	mode = Mode.QUIET
	menu.visible = false
	get_viewport().disable_3d = true
	model_room = ModelRoom.new()
	ui.add_child(model_room)
	model_room.left.connect(func():
		get_viewport().disable_3d = false
		model_room.queue_free()
		model_room = null
		mode = Mode.MENU
		after.call())
	model_room.open(self)

## The films that may be watched again: 0 is the opening, the others go by the chapter they come before. One that is still to come stays secret.
func films_open() -> Array:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	var far := 0
	for code in LANGS:
		far = maxi(far, Learner.new(code).story)
	return [0] + Film.SCENES.keys().filter(func(n): return n < far or (n == far and n == tale.chapters.size()) or LANGS.any(func(code): return cfg.get_value("films", "%s_%d" % [code, n], false)))

## All films, with a picture of each. `after` is the menu to go back to; `down` is how far the list was rolled.
func films_page(after: Callable, down := 0) -> void:
	var ready := films_open()
	blank_menu("FILMS")
	menu_inner.add_child(note_label("Touch a film to watch it again. Another touch ends it." if ready.size() > 1 else "Each chapter you reach adds a film."))
	var grid := GridContainer.new()
	var s := get_viewport().get_visible_rect().size
	grid.columns = 2 if s.y > s.x else 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	menu_inner.add_child(grid)
	var wide := floorf((menu_width() - 14 - 10 * (grid.columns - 1)) / grid.columns)
	for n in [0] + Film.SCENES.keys():
		var open: bool = n in ready
		var tile := VBoxContainer.new()
		var b := Button.new()
		b.custom_minimum_size = Vector2(wide, wide * .625)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.clip_contents = true
		b.set_meta("film", n)
		b.disabled = not open
		if open:
			var still := TextureRect.new()
			still.texture = load("res://assets/films/%02d.jpg" % n)
			still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			still.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(still)
			still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
			b.pressed.connect(func(): watch(n, films_page.bind(after, menu_roll.scroll_vertical)))
		else:
			b.text = "?"
			b.add_theme_font_size_override("font_size", 40)
		tile.add_child(b)
		var name_of := note_label("The opening" if n == 0 else ("The ending" if n == tale.chapters.size() else "%d.  %s" % [n + 1, tale.chapters[n].title]) if open else "???")
		name_of.custom_minimum_size.x = wide
		tile.add_child(name_of)
		grid.add_child(tile)
	menu_box.add_child(row_of_buttons([["Back", after, false]]))
	fit_menu()
	if down > 0:
		await get_tree().process_frame
		if is_instance_valid(menu_roll):
			menu_roll.scroll_vertical = down

## Plays a film again. The words in it are those of the language that got farthest.
func watch(n: int, after: Callable) -> void:
	if n == 0:
		get_tree().change_scene_to_file("res://intro.tscn")       # it leads back to the main menu by itself
		return
	var all: Array = LANGS.map(func(code): return Learner.new(code))
	all.sort_custom(func(a, b): return a.story > b.story)
	var was := [learner, font]
	learner = all[0]
	font = load("res://assets/fonts/noto_%s.otf" % learner.code)
	show_film(n, func():
		learner = was[0]
		font = was[1]
		after.call())

## What there is still to learn, for the end of a chapter and of the story: playing on, or again, brings it.
func still_to_learn(l: Learner, over: bool) -> String:
	var fresh := l.words.size() - l.memory.size()
	var tongue: String = l.info.name.get_slice(" (", 0)
	if fresh > 0:
		return ("The story is over, but the words are not. " if over else "") + "You have met %d of %d %s words, and %d %s still new.\n" % [l.memory.size(), l.words.size(), tongue, fresh, "is" if fresh == 1 else "are"] + (
			"Play any chapter again: each time it teaches new words and goes over old ones." if over else "Play this chapter again to learn new words and revise old ones, or go on to the next.")
	if l.mastered() < l.words.size():
		return "You have met all %d %s words, and learnt %d of them.\nPlay any chapter again to revise the others." % [l.words.size(), tongue, l.mastered()]
	return "You have learnt all %d %s words!\nPlay any chapter again now and then, so that you keep them." % [l.words.size(), tongue]

## Practice without a story: scripts/quiet_room.gd. The town is not drawn meanwhile.
func practise_quietly(code: String) -> void:
	learner = Learner.new(code)
	font = load("res://assets/fonts/noto_%s.otf" % code)
	mode = Mode.QUIET
	menu.visible = false
	to_say.clear()
	get_viewport().disable_3d = true
	quiet_room = QuietRoom.new()
	ui.add_child(quiet_room)
	quiet_room.left.connect(leave_quiet)
	quiet_room.open(self)

func leave_quiet() -> void:
	if film:
		film.finish()
		return
	if model_room:
		model_room.leave()
		return
	if quiet_room == null:
		return
	learner.save()
	to_say.clear()
	speaker.stop()
	get_viewport().disable_3d = false
	quiet_room.queue_free()
	quiet_room = null
	mode = Mode.MENU
	choose_mode(learner.code)

## Remembers a setting.
func keep(part: String, name: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	cfg.set_value(part, name, value)
	cfg.save(settings_path)

## Endless mode with nothing but the words that give trouble.
func train(code: String) -> void:
	start(code)
	learner.focus = true

# ---------------------------------------------------------------- journal and revision

func open_journal() -> void:
	if mode == Mode.EXPLORE:
		pause()
		crack_open(Mode.EXPLORE)

## The journal, opening like a book. Its menu is ready underneath straight away.
func crack_open(before: int) -> void:
	journal(before)
	play("book", randf_range(.95, 1.05))
	var some: Array = learner.words.filter(func(w): return learner.memory.has(w.word)).map(func(w): return w.word)
	some.shuffle()
	book.open(menu, font, some.slice(0, 8))

func turn_page(before: int, by: String, group: String, page: int, forward: bool) -> void:
	word_page(before, by, group, page)
	play("page", randf_range(.95, 1.2))
	book.turn(menu, forward)

func fading_note(l: Learner) -> String:
	var n := l.fading().size()
	return "" if n == 0 else "\n\n%s fading from memory. Revising brings %s back." % ["1 word is" if n == 1 else "%d words are" % n, "it" if n == 1 else "them"]

func journal(before: int) -> void:
	var ready: bool = Revision.ready_for(learner)
	var quiet := calm(before)
	open_menu("JOURNAL", "%d words met, %d learnt, %d by heart.%s" % [learner.memory.size(), learner.mastered(), learner.by_heart(), fading_note(learner)], [
		["Revise", revise.bind(journal.bind(before)) if ready and quiet else null,
			"A few questions. Every right answer mends you and brings back magic." if ready and quiet else ("Not with demons watching." if ready else "Meet a few more words first.")],
		["Listening", revise.bind(journal.bind(before), [], true) if ready and quiet and voices_on else null,
			"The same, but only by ear." if voices_on else "Voices are off. Switch them on in the pause menu."],
		["Words", word_list.bind(before)],
		["Phrases  (%d/%d)" % [WordBook.phrases(learner).size(), WordBook.phrase_count(learner)], phrase_page.bind(before, 0)],
		["Memory", memory_page.bind(before)],
		["Townspeople  (%d/%d)" % [learner.rescued.size(), Petrified.PEOPLE.size()], town_page.bind(before)],
		["Story", chapter_notes.bind(before)],
		["Back", pause_menu.bind(before)]])

const PAGE := 8                   # words on one page of the journal

## The words met so far, in groups: by topic, by first sound, or simply the shakiest first.
func word_list(before: int, by := "topic") -> void:
	blank_menu("WORDS")
	var tabs := row_of_buttons([["Topics", word_list.bind(before, "topic"), by == "topic"], ["Sounds", word_list.bind(before, "sound"), by == "sound"], ["Weakest", word_page.bind(before, "weak", "", 0), false], ["Fading", word_page.bind(before, "fading", "", 0) if not learner.fading().is_empty() else null, false]])
	menu_box.add_child(tabs)
	menu_box.move_child(tabs, 1)
	if learner.memory.is_empty():
		menu_inner.add_child(note_label("None yet."))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_inner.add_child(grid)
	for g in WordBook.groups(learner, by):
		# [name, words in it, words met]
		var b := small_button("%s\n%d / %d" % [g[0], g[2], g[1]], word_page.bind(before, by, g[0], 0) if g[2] > 0 else null)
		b.custom_minimum_size.y = 62
		grid.add_child(b)
	menu_box.add_child(row_of_buttons([["Back", journal.bind(before), false]]))

func word_page(before: int, by: String, group: String, page: int) -> void:
	var met: Array = WordBook.met(learner, by, group)
	var pages := maxi(1, ceili(met.size() / float(PAGE)))
	page = clampi(page, 0, pages - 1)
	blank_menu(group if group != "" else ("FADING" if by == "fading" else "WEAKEST FIRST"))
	if met.is_empty():
		menu_inner.add_child(note_label("None yet."))
	for w in met.slice(page * PAGE, (page + 1) * PAGE):
		menu_inner.add_child(word_row(w))
	if pages > 1:
		menu_box.add_child(row_of_buttons([["◀", turn_page.bind(before, by, group, page - 1, false) if page > 0 else null, false],
			["%d / %d" % [page + 1, pages], null, false],
			["▶", turn_page.bind(before, by, group, page + 1, true) if page < pages - 1 else null, false]]))
	var here := word_page.bind(before, by, group, page)
	var can := calm(before) and met.size() >= 4
	menu_box.add_child(row_of_buttons([["Back", word_list.bind(before, by) if group != "" else word_list.bind(before), false],
		["Revise these", revise.bind(here, met.map(func(w): return w.word)) if can else null, false]]))

func word_row(w: Dictionary) -> HBoxContainer:
	learner.saw(w.word)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var b := small_button(w.word, speak.bind(w.word), 24)
	b.size_flags_stretch_ratio = .75
	b.custom_minimum_size.y = 56
	row.add_child(b)
	var stage := learner.stage(w.word)
	var how := "●".repeat(stage) + "○".repeat(2 - stage)
	if stage == Learner.LAST_STAGE and learner.level(w.word) >= Learner.HEART:
		how = "♥"
	var l := note_label("%s\n%s   %s%s%s" % [w.reading, w.gloss, how, "   weak" if learner.weakness(w.word) >= Learner.WEAK else "", "   fading" if learner.is_fading(w.word) else ""])
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row

const PHRASES := 6

## Pairs of words already met, put together. Nothing to answer here: only to read and hear.
func phrase_page(before: int, page: int) -> void:
	var all: Array = WordBook.phrases(learner)
	var pages := maxi(1, ceili(all.size() / float(PHRASES)))
	page = clampi(page, 0, pages - 1)
	blank_menu("PHRASES")
	if all.is_empty():
		menu_inner.add_child(note_label("Phrases appear here once you have met both of their words."))
	# The latest unlocked can't be told apart, so easy ones come first, as in the word list.
	for p in all.slice(page * PHRASES, (page + 1) * PHRASES):
		menu_inner.add_child(phrase_row(p))
	if pages > 1:
		menu_box.add_child(row_of_buttons([["◀", flip_phrases.bind(before, page - 1, false) if page > 0 else null, false],
			["%d / %d" % [page + 1, pages], null, false],
			["▶", flip_phrases.bind(before, page + 1, true) if page < pages - 1 else null, false]]))
	menu_box.add_child(row_of_buttons([["Back", journal.bind(before), false]]))

func flip_phrases(before: int, page: int, forward: bool) -> void:
	phrase_page(before, page)
	play("page", randf_range(.95, 1.2))
	book.turn(menu, forward)

## Each word has one colour in both languages; what only joins them is grey.
func phrase_row(p: Dictionary) -> HBoxContainer:
	p.words.map(learner.saw)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var b := small_button("♪", say_phrase.bind(p), 26)
	b.size_flags_horizontal = Control.SIZE_FILL
	b.custom_minimum_size = Vector2(64, 64)
	row.add_child(b)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.add_theme_font_override("normal_font", font)
	t.add_theme_font_size_override("normal_font_size", 18)
	var paint := func(parts: Array, join: String) -> String:
		return join.join(parts.map(func(x): return "[color=#%s]%s[/color]" % [["a89f96", "8fc2ff", "ff9ccb"][int(x[1])], x[0]]))
	t.text = "[font_size=28]%s[/font_size]\n[color=#c9bfae]%s[/color]   %s" % [paint.call(p.parts, ""), p.reading, paint.call(p.english, " ")]
	row.add_child(t)
	return row

## The whole phrase if it has been recorded, else its two words.
func say_phrase(p: Dictionary) -> void:
	to_say.clear()
	speaker.stop()
	if voice_of(p.text) != null:
		speak(p.text)
	else:
		for part in p.parts:
			if int(part[1]) > 0:
				speak(p.words[int(part[1]) - 1])

## The words of the chapter just finished: new ones, and those that gave trouble.
func recap() -> void:
	var fresh := learner.words.filter(func(w): return learner.log.has(w.word) and learner.log[w.word].new)
	var hard := learner.words.filter(func(w): return learner.log.has(w.word) and learner.log[w.word].bad > 0)
	if fresh.is_empty() and hard.is_empty():
		chapter_over()
		return
	hard.sort_custom(func(a, b): return learner.log[a.word].bad > learner.log[b.word].bad)
	blank_menu("YOUR WORDS")
	for part in [["New", fresh], ["Tricky", hard.slice(0, 10)]]:
		if not part[1].is_empty():
			var l := note_label("%s  (%d)" % [part[0], part[1].size()])
			l.add_theme_color_override("font_color", Color(1, .6, .2))
			menu_inner.add_child(l)
			for w in part[1]:
				menu_inner.add_child(word_row(w))
	# What the new words can be combined with.
	var pairs: Array = WordBook.phrases(learner).filter(func(p): return p.words.any(func(w): return learner.log.has(w) and learner.log[w].new))
	if not pairs.is_empty():
		var l := note_label("Together")
		l.add_theme_color_override("font_color", Color(1, .6, .2))
		menu_inner.add_child(l)
		for p in pairs.slice(0, 6):
			menu_inner.add_child(phrase_row(p))
	var all := (hard + fresh).map(func(w): return w.word)
	menu_box.add_child(row_of_buttons([["Practise these", revise.bind(recap, all), false], ["Continue", chapter_over, false]]))

## A round before playing anything, straight from the main menu.
func daily(code: String) -> void:
	learner = Learner.new(code)
	font = load("res://assets/fonts/noto_%s.otf" % code)
	won = true                        # magic gained is kept for the next game
	revise(choose_mode.bind(code))

## Revising needs a quiet moment.
func calm(before: int) -> bool:
	return before == Mode.EXPLORE and foes.is_empty() and not horde.roamers.any(func(d): return d.hunting)

func note_label(text: String) -> Label:
	var l := Label.new()
	label(l, 17, Color(.9, .82, .72))
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func small_button(text: String, does: Variant, px := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", px)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 48)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if does == null:
		b.disabled = true
	else:
		b.pressed.connect(does)
	return b

## [text, what it does or null, highlighted]
func row_of_buttons(which: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for w in which:
		var b := small_button(w[0], w[1])
		if w[2]:
			b.add_theme_color_override("font_color", Color(1, .6, .2))
		row.add_child(b)
	return row

## One round of questions, from all words met or `only` some; `back` is where to go afterwards.
func revise(back: Callable, only: Array = [], ears := false) -> void:
	blank_menu("LISTENING" if ears else "REVISION")
	var round_of := Revision.new()
	round_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_inner.add_child(round_of)
	var stop := Button.new()
	stop.text = "Stop"
	stop.focus_mode = Control.FOCUS_NONE
	stop.custom_minimum_size = Vector2(0, 46)
	stop.pressed.connect(func():
		learner.save()
		back.call())
	menu_box.add_child(stop)
	round_of.finished.connect(func():
		learner.save()
		play("chest", 1.1)
		open_menu("LISTENING" if ears else "REVISION", "%s\n\n%d of %d\n\n+%d HP     +%d MP" % ["★".repeat(round_of.right) + "☆".repeat(round_of.queue.size() - round_of.right), round_of.right, round_of.queue.size(), round_of.gained.x, round_of.gained.y], [
			["Another round", revise.bind(back, only, ears)], ["Done", back]]))
	round_of.begin(self, only, Revision.ROUND, ears)

## A few questions in the middle of the game, then on with it. The weakest and fading words come first.
func practise(title: String, after: Callable, count := 2, only: Array = []) -> void:
	if not practice_on or not Revision.ready_for(learner):
		after.call()
		return
	fights_since = 0
	mode = Mode.STORY
	player.stop()
	view.visible = false
	blank_menu(title)
	var round_of := Revision.new()
	round_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_inner.add_child(round_of)
	var skip := Button.new()
	var on := func(completed: bool):
		# Skip can be pressed while the last answer is waiting to finish.
		if skip.disabled:
			return
		skip.disabled = true
		learner.save()
		after.call()
		if completed and round_of.right > 0 and not won:
			play("chest", 1.1)
			say("%s     +%d HP   +%d MP" % ["★".repeat(round_of.right), round_of.gained.x, round_of.gained.y], 2.5)
	skip.text = "Skip"
	skip.focus_mode = Control.FOCUS_NONE
	skip.custom_minimum_size = Vector2(0, 46)
	skip.pressed.connect(on.bind(false))
	menu_box.add_child(skip)
	round_of.finished.connect(on.bind(true))
	round_of.begin(self, only, count)

## Some of the words a demon swallowed linger where it fell: every third fight, never in a hurry.
func echo() -> void:
	fights_since += 1
	if fights_since < ECHO_EVERY or race or won or clock_left != INF or not errand.is_empty() or horde.roamers.any(func(d): return d.hunting):
		return
	practise("AN ECHO", explore)

func max_mp() -> int:
	return mini(120, 60 + learner.mastered()) + learner.rescued.size() if learner else 60

func recharge(n: int) -> void:
	if won:
		gift = mini(40, gift + n)     # revised between chapters: a head start in the next
	else:
		mp = maxi(mp, mini(max_mp(), mp + n))

## Nearly empty magic comes back very slowly, so nobody is stuck without any.
func seep(dt: float) -> void:
	if mp >= TRICKLE_TO:
		trickle = 0
		return
	trickle += dt
	if trickle >= TRICKLE:
		trickle -= TRICKLE
		mp += 1

## Every swap costs one, useful or not. At nothing you can still swap, but the blow lands weakly.
func spend() -> void:
	spent += 1
	if mp > 0:
		mp -= 1
		if mp == 0:
			play("fail", 1.3)
	else:
		overdrawn = true

## Notes how few swaps each word needs, for on_release to compare with.
func measure() -> void:
	spent = 0
	strokes = 0
	par.clear()
	for w in wanted():
		par[w] = board.effort(w)

func draw_book() -> void:
	var c := book_button.size / 2
	var low := learner != null and mp * 4 < max_mp()
	var glow := .5 + .5 * sin(Time.get_ticks_msec() / 160.0) if low else 0.0
	var tint := Color(1, .85, .45).lerp(Color(.45, .7, 1), glow)
	for side in [-1, 1]:
		book_button.draw_colored_polygon([c + Vector2(0, -9), c + Vector2(side * 15, -13), c + Vector2(side * 15, 9), c + Vector2(0, 13)], tint if side < 0 else tint.darkened(.15))
	book_button.draw_line(c + Vector2(0, -9), c + Vector2(0, 13), Color(.2, .1, .05), 2)
	if low:
		book_button.draw_rect(Rect2(Vector2.ZERO, book_button.size), Color(.45, .7, 1, glow), false, 4)

## Later chapters stay secret until they are reached.
func choose_chapter(code: String) -> void:
	var l := Learner.new(code)
	var rows: Array = [["Back", choose_mode.bind(code)]]
	for i in tale.chapters.size():
		var known: bool = i <= l.story
		var best := int(l.marks.get(tale.chapters[i].title, 0))
		rows.append(["%d.  %s%s" % [i + 1, tale.chapters[i].title if known else "???", ("   ★ %d" % best if best > 0 else "") + ("   " + String(l.medals[tale.chapters[i].title]).to_upper() if l.medals.has(tale.chapters[i].title) else "")], go_on.bind(code, i) if known else null])
	open_menu("CHAPTERS", "" if l.story == 0 else still_to_learn(l, true) if l.story >= tale.chapters.size() else "Play any finished chapter again: it teaches new words and goes over old ones.", rows)

## On to a chapter, by way of its film: every time from the end of the one before (`again`), otherwise only once.
func go_on(code: String, n: int, again := false) -> void:
	var seen := "%s_%d" % [code, n]
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	if not Film.before(n) or (not again and cfg.get_value("films", seen, false)):
		play_chapter(code, n)
		return
	keep("films", seen, true)
	learner = Learner.new(code)
	font = load("res://assets/fonts/noto_%s.otf" % code)
	show_film(n, play_chapter.bind(code, n))

## A short film between two chapters: scripts/film.gd. The town is not drawn meanwhile.
func show_film(n: int, after: Callable) -> void:
	mode = Mode.QUIET
	menu.visible = false
	view.visible = false
	to_say.clear()
	get_viewport().disable_3d = true
	film = Film.new()
	ui.add_child(film)
	film.over.connect(func():
		get_viewport().disable_3d = false
		film.queue_free()
		film = null
		Surface.rain(WET.get(city.theme_name, 0.0), city.theme.sky)       # the film had its own weather
		mode = Mode.MENU
		after.call())
	film.open(self, n)

func play_chapter(code: String, n: int) -> void:
	chapter = n
	start(code, true)

func say(text: String, seconds := 2.2) -> void:
	toast.text = text
	toast.modulate.a = 1
	if fading_toast:
		fading_toast.kill()           # or an older message would take this one with it
	var t := create_tween()
	fading_toast = t
	t.tween_interval(seconds)
	t.tween_property(toast, "modulate:a", 0.0, .4)

## Race news has no words: a horn, a flash of the side's colour, and a jolt when it is bad.
func announce(good: bool) -> void:
	play("horn", 1.2 if good else .8)
	flash.color = Color(Race.YOURS if good else Race.THEIRS, .35)
	if not good:
		player.shake = maxf(player.shake, .55)

func play(s: String, pitch := 1.0) -> void:
	sounds[s].pitch_scale = pitch
	sounds[s].play()

func layout() -> void:
	var s := get_viewport().get_visible_rect().size
	var i := inset()
	var tall := s.y > s.x
	if tall:
		view.position = Vector2(0, s.y * .54)
		view.size = Vector2(s.x, s.y * .46 - i.w)
	else:
		view.position = Vector2(s.x * .55, s.y * .12)
		view.size = Vector2(s.x * .45 - i.z, s.y * .88 - i.w)
	var right := s.x - i.z
	var top := i.y
	hp_bar.position = Vector2(16 + i.x, 14 + top)
	mp_bar.position = Vector2(16 + i.x, 50 + top)
	hud.position = Vector2(16 + i.x, 86 + top)
	pause_button.position = Vector2(right - 68, 12 + top)
	book_button.position = Vector2(right - 130, 12 + top)
	lift_up.position = Vector2(right - 104, s.y * .5 - 32)
	lift_down.position = Vector2(right - 104, s.y * .5 + 52)
	for b in [lift_up, lift_down]:
		b.visible = mode == Mode.EXPLORE and player.lift != null
	fit_menu()
	map.visible = mode == Mode.EXPLORE or mode == Mode.MAP
	if mode == Mode.MAP:
		map.position = Vector2(10 + i.x, 10 + top)
		map.size = Vector2(s.x - i.x - i.z - 20, s.y - top - i.w - 20)
	else:
		map.position = Vector2(right - 166, 64 + top)
		map.size = Vector2(150, 150)
	if map.visible and (map.full or Engine.get_process_frames() % 3 == 0):
		map.queue_redraw()
	map_far.position = Vector2(right - 166, 220 + top)
	map_near.position = Vector2(right - 89, 220 + top)
	map_far.visible = mode == Mode.EXPLORE
	map_near.visible = mode == Mode.EXPLORE
	map_far.disabled = map.near == 0
	map_near.disabled = map.near == MapView.MINI.size() - 1
	map_close.visible = mode == Mode.MAP
	map_close.position = Vector2(right - 136, 22 + top)
	var facing := mode == Mode.EXPLORE and not in_reach().is_empty()
	sword_button.visible = facing or (mode == Mode.FIGHT and not foes.is_empty())
	sword_button.size = Vector2(124, 124) if facing else Vector2(84, 72)
	if facing:
		sword_button.position = Vector2(right - 142, maxf(s.y * (.66 if tall else .7) - 40, s.y * .5 + 136))
	else:
		sword_button.position = Vector2(16 + i.x, free_area().end.y - 84 - (0.0 if tall else i.w))
	sword_button.queue_redraw()
	walk_button.visible = guided and mode == Mode.EXPLORE and not facing
	walk_button.size = Vector2(124, 124)
	walk_button.position = Vector2(right - 142, maxf(s.y * (.66 if tall else .7) - 40, s.y * .5 + 136))
	walk_button.queue_redraw()
	eye_button.visible = mode == Mode.EXPLORE and wears("binoculars")
	eye_button.position = Vector2(right - 262, 64 + top)
	clock_label.position = Vector2(0, (64 if tall else 12) + top)
	clock_label.size = Vector2(free_area().size.x, 60)
	scope.material.set_shader_parameter("aspect", s.x / s.y)
	var free := free_area()
	var side := 14 + maxf(i.x, 0.0 if view.visible and not tall else i.z)
	var low := free.end.y - (0.0 if view.visible and tall else i.w)
	compass.size = Vector2(free.size.x - side * 2, Compass.TALL)
	compass.position = Vector2(side, low - 12 - Compass.TALL)
	for l in [[tip, 84], [toast, 84]]:
		l[0].size = Vector2(free.size.x - side * 2, 130)
		l[0].position = Vector2(side, low - l[1] - l[0].size.y)

## The part of the screen the board isn't covering.
func free_area() -> Rect2:
	var s := get_viewport().get_visible_rect().size
	if not view.visible:
		return Rect2(Vector2.ZERO, s)
	return Rect2(0, 0, s.x, view.position.y) if s.y > s.x else Rect2(0, 0, view.position.x, s.y)

# ---------------------------------------------------------------- flow

func start(code: String, story := false) -> void:
	learner = Learner.new(code)
	in_story = story
	font = load("res://assets/fonts/noto_%s.otf" % code)
	board = BoardModel.new(learner)
	hp = max_hp()
	mp = max_mp() + gift
	gift = 0
	overdrawn = false
	held = 0
	clock_left = INF
	score = 0
	combo = 0
	kills = 0
	done = 0
	won = false
	covered = ""
	lessons_left = []
	calm_left = 0
	fights_since = 0
	greeted.clear()
	clear_foes()
	if rift and is_instance_valid(rift):
		rift.queue_free()
	rift = null
	if race:
		race.queue_free()
		race = null
	guide.reset()
	player.guided = guided
	staying = false
	honoured = false
	seals_lit = 0
	if in_story:
		learner.set_lesson()
	horde.kinds = this_chapter().kinds if in_story else []
	horde.crowd = roundi((this_chapter().crowd if in_story else 11) * rule("crowd"))
	new_city()
	if scare:
		scare.queue_free()
	scare = Scare.new()
	add_child(scare)
	scare.setup(player, city, play)
	horde.danger = danger()
	horde.populate(player.position)
	if in_story:
		open_chapter()
	else:
		say("The gate never stops generating. Survive.", 4)
		explore()

# ---------------------------------------------------------------- story

func open_chapter() -> void:
	var c := this_chapter()
	if c.has("at"):
		var home := Vector2i(int(c.at[0]), int(c.at[1]))
		rift = Rift.new()
		add_child(rift)
		rift.setup(font, learner.pool, c.has("gate"), Color(1, .25, .1) if c.goal == "rift" else Color(.3, 1, .5))
		rift.position = City.chunk_corner(home)
		if c.has("tower"):
			rift.position = city.towers[home].global_position + Tower.cell(1, int(c.tower), 1)
		rift.position = city.settle(rift.position)
	if c.has("needs"):
		if c.has("tower"):
			city.towers[Vector2i(int(c.at[0]), int(c.at[1]))].lock(int(c.needs.n))
		for i in int(c.needs.n):
			add_pickup("key", c.needs.name, open_spot(28, 95))
	if c.has("time"):
		clock_left = c.time * rule("clock") * (1.25 if wears("watch") else 1.0)
	add_hero(city.settle(open_spot(22, 60) + Vector3(1.3, 0, 1.3)))
	add_pickup("chest", "", open_spot(30, 90))
	if c.goal == "race":
		race = Race.new()
		race.city = city
		race.horde = horde
		race.player = player
		race.font = font
		race.prize = c.flag
		race.goal = int(c.n)
		race.hurry = c.get("hurry", 1.0) * rule("clock")    # a longer way for the runner
		add_child(race)
		race.news.connect(announce)
		race.finished.connect(func(ok):
			if ok:
				score += 800
				if mode == Mode.EXPLORE or mode == Mode.FIGHT:
					finish_chapter()
			else:
				die("THEY GOT THERE FIRST"))
	said_radio = 0
	radio_in = 3.0
	tell([["CHAPTER %d" % (chapter + 1), c.title]] + c.before, explore)

## The chapter's goal as [what, how many, of how many]. Shown as icons, never explained.
func progress() -> Array:
	var c := this_chapter()
	if c.has("needs") and sealed():
		return ["key", held, int(c.needs.n)]
	if c.goal in ["hunt", "words", "deliver"]:
		return [c.goal, mini(int(done), int(c.n)), int(c.n)]
	return []

func sealed() -> bool:
	return in_story and this_chapter().has("needs") and held < int(this_chapter().needs.n)

# ---------------------------------------------------------------- items and gear

func wears(id: String) -> bool:
	return learner != null and id in learner.worn

func max_hp() -> int:
	return (140 if wears("vest") else 100) + (learner.rescued.size() * 2 if learner else 0)

func heal(n: int) -> void:
	hp = mini(max_hp(), hp + n)

## Somewhere the player can get to: not behind a locked door.
func open_spot(low: float, high: float) -> Vector3:
	for attempt in 30:
		var p := city.random_point(player.position, low, high)
		if p == Vector3.INF:
			break
		var t := city.tower_at(p)
		if t == null or t.bars.is_empty():
			return p
	return city.settle(player.position + Vector3(0, 0, -24))

func add_pickup(kind: String, title: String, at: Vector3) -> void:
	var p := Pickup.new()
	add_child(p)
	p.setup(kind, title, font)
	p.position = city.clear(at, .8)
	pickups.append(p)

func take_pickups() -> void:
	for p in pickups.duplicate():
		if p.position.distance_to(player.position) > 2.2:
			continue
		pickups.erase(p)
		p.queue_free()
		Effects.blast(self, p.position + Vector3.UP, 1.0, Color(1, .8, .3))
		if p.kind == "key":
			held += 1
			for t in city.towers.values():
				t.fill(held)
			play("pickup", 1.2)
			if sealed():
				say("%s  %d/%d" % [p.title.capitalize(), held, this_chapter().needs.n], 3)
			else:
				play("unlock")
				say("Somewhere, a hum goes quiet.", 4)
				for t in city.towers.values():
					t.unlock()
		else:
			practise("A LOCKED CHEST", func():
				play("chest")
				open_chest("A CHEST"))
			return

func open_chest(title: String, after := explore) -> void:
	var unknown := Gear.ITEMS.keys().filter(func(id): return id not in learner.gear)
	if unknown.is_empty():
		score += 500
		heal(40)
		say("Bandages and 500 points", 3)
		after.call()
		return
	var id: String = unknown[randi() % unknown.size()]
	learner.gear.append(id)
	var on: bool = learner.worn.size() < Gear.SLOTS
	if on:
		learner.worn.append(id)
	learner.save()
	tell([[title, "%s\n\n%s\n\n%s" % [Gear.ITEMS[id][0], Gear.ITEMS[id][1], "You put it on." if on else "You can wear %d things. Swap them under Gear in the pause menu." % Gear.SLOTS]]], after)

## The story so far in this chapter, and a riddle for anyone who is stuck.
func chapter_notes(before: int) -> void:
	var text := "The gate never stops generating.\n\nHow long can you go on?"
	if in_story:
		text = this_chapter().before[-1][1].format({"lang": learner.info.name.get_slice(" (", 0)}) + "\n\n~\n\n" + this_chapter().clue
	open_menu("STORY", text, [["Back", journal.bind(before)]])

func gear_menu(before: int) -> void:
	var rows: Array = [["Back", pause_menu.bind(before)]]
	var text := "Wear up to %d." % Gear.SLOTS
	for id in learner.gear:
		rows.append([Gear.ITEMS[id][0] + ("  (wearing)" if id in learner.worn else ""), swap_gear.bind(id, before), Gear.ITEMS[id][1]])
	open_menu("GEAR", text if not learner.gear.is_empty() else "Your pockets are empty.", rows)

func swap_gear(id: String, before: int) -> void:
	if id in learner.worn:
		learner.worn.erase(id)
	else:
		learner.worn.append(id)
		if learner.worn.size() > Gear.SLOTS:
			learner.worn.pop_front()
	hp = mini(hp, max_hp())
	learner.save()
	gear_menu(before)

func toggle_zoom() -> void:
	player.zoom = mode == Mode.EXPLORE and wears("binoculars") and not player.zoom

func toggle_map() -> void:
	if mode == Mode.EXPLORE:
		mode = Mode.MAP
		player.stop()
		player.zoom = false
		map.open()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif mode == Mode.MAP:
		map.full = false
		map.zoom = 1
		explore()

# ---------------------------------------------------------------- deliveries

## Some survivors want three things carried to a friend, who then asks for one of them by name.
func offer_errand(h: Hero) -> void:
	var must: bool = in_story and this_chapter().goal == "deliver"
	var goods := learner.words.filter(func(w): return w.gloss in teachings.wares)
	if race or recipient or goods.size() < 3 or (not must and randf() > .45):
		explore()
		return
	var enough := learner.budget < 3    # then only things whose names have come up before, if possible
	goods.sort_custom(func(a, b): return learner.stage(a.word) * 100 + words_seen(a) * (300 if enough else 1) < learner.stage(b.word) * 100 + words_seen(b) * (300 if enough else 1))
	goods = goods.slice(0, 6)
	goods.shuffle()
	goods = goods.slice(0, 3)
	var friend := next_hero(h.who.id)
	var list := "\n".join(goods.map(func(w): return "%s   %s   %s" % [w.word, w.reading, w.gloss]))
	mode = Mode.STORY
	open_menu(h.who.name, "\"One more thing. Would you carry these to %s? They only know them by their real names.\"\n\n%s" % [friend.name.capitalize(), list], [
		["Take them", take_errand.bind(friend, goods)], ["Not now", explore]])

func words_seen(w: Dictionary) -> int:
	return 0 if learner.memory.has(w.word) else 1

func take_errand(friend: Dictionary, goods: Array) -> void:
	for w in goods:
		learner.introduce(w.word)
	errand = {"items": goods, "ask": goods[randi() % 3], "time": 180.0 * (1.25 if wears("watch") else 1.0), "tries": 0}
	recipient = Hero.new()
	add_child(recipient)
	recipient.setup(friend, [], font)
	recipient.position = city.clear(city.settle(open_spot(45, 95) + Vector3(1.3, 0, 1.3)), .8)
	explore()

func hand_over(remark := "") -> void:
	mode = Mode.STORY
	player.stop()
	var ask: Dictionary = errand.ask
	var phrase: Array = teachings.asks[learner.code]
	speak(ask.word)
	var rows := []
	for w in errand["items"]:
		if not w.get("refused", false):
			rows.append([w.gloss, answer.bind(w)])
	rows.shuffle()
	open_menu(recipient.who.name, "%s\"%s\"\n\n%s" % [remark, phrase[0].format({"w": ask.word}), "Which one do you hand over?"], rows)

func answer(w: Dictionary) -> void:
	if w.word != errand.ask.word:
		play("wrong")
		learner.missed(errand.ask.word)
		errand.tries += 1
		errand["items"] = errand["items"].filter(func(x): return x.word != w.word)
		hand_over("%s means %s. Not that one.\n\n" % [w.word, w.gloss])
		return
	learner.correct(w.word, errand.tries > 0)
	learner.save()
	var prompt: bool = errand.time > 0 and errand.tries == 0
	score += 600 if prompt else 200
	heal(30)
	if in_story and this_chapter().goal == "deliver":
		done += 1
	recipient.met = true
	recipient.greet()
	heroes.append(recipient)
	recipient = null
	errand = {}
	play("chest", 1.2)
	say("Delivered: %s  ·  %s  ·  %s" % [w.word, w.reading, w.gloss], 4)
	explore()
	if prompt:
		open_chest("A GIFT IN RETURN")

## The goal is reached. With words still open the player is asked, and may stay or go as they like.
func finish_chapter(sure := false) -> void:
	if won:
		return
	if not sure and race == null and chapter < tale.chapters.size() - 1 and learner.sealed_count() < learner.lesson.size():
		ask_to_stay()
		return
	won = true
	clear_foes()
	horde.clear()
	horde.crowd = -99
	if rift:
		rift.close()
		rift = null
	play("pickup", .6)
	learner.best = maxi(learner.best, score)
	learner.story = maxi(learner.story, chapter + 1)
	var name_of: String = this_chapter().title
	learner.marks[name_of] = maxi(int(learner.marks.get(name_of, 0)), score)
	learner.save()
	await get_tree().create_timer(2.0).timeout
	while mode == Mode.PAUSED:
		await get_tree().process_frame
	if won and (mode == Mode.FIGHT or mode == Mode.EXPLORE):
		var words := learner.lesson.filter(func(w): return learner.memory.has(w) and not learner.is_sealed(w))
		if words.is_empty():
			words = learner.log.keys().filter(func(w): return learner.log[w].new or learner.log[w].bad > 0)
		var on := tell.bind(this_chapter().after, practise.bind("BEFORE YOU GO", recap, Revision.ROUND, words))
		if in_story and chapter == tale.chapters.size() - 1:
			show_film(chapter + 1, on)      # the ending
		else:
			on.call()

func ask_to_stay() -> void:
	mode = Mode.STORY
	guarding = false
	player.stop()
	view.visible = false
	view.cancel()
	clock_left = INF                  # no hurry any more
	blank_menu("THE WAY IS OPEN")
	menu_inner.add_child(note_label("You know %d of this chapter's %d words well.\nWhat you leave behind will find you in the next." % [learner.sealed_count(), learner.lesson.size()]))
	for w in learner.lesson:
		var row := word_row(learner.known[w])
		row.modulate.a = 1.0 if not learner.is_sealed(w) else .45
		menu_inner.add_child(row)
	var open := learner.lesson.filter(func(w): return not learner.is_sealed(w))
	menu_box.add_child(row_of_buttons([["Practise them", func():
		for w in open:
			learner.introduce(w)      # they have just been shown
		revise(func():
			if learner.sealed_count() == learner.lesson.size():
				leave()
			else:
				ask_to_stay(), open), false]]))
	menu_box.add_child(row_of_buttons([["Stay a little", stay, false], ["Go on", leave, false]]))

func stay() -> void:
	staying = true
	went_off = false
	explore()
	say("The way stays open. You can also go on from the pause menu.", 5)

func leave() -> void:
	explore()
	finish_chapter(true)

## The medal, once the last questions are answered. A first gold brings a present.
func honour() -> void:
	honoured = true
	learner.carry = learner.lesson.filter(func(w): return not learner.is_sealed(w))
	var gold: bool = learner.carry.is_empty()
	var before: String = learner.medals.get(this_chapter().title, "")
	if gold or before == "":
		learner.medals[this_chapter().title] = "gold" if gold else "bronze"
	learner.save()
	if gold and before != "gold":
		open_chest("GOLD: EVERY WORD LEARNT", chapter_over)
	else:
		chapter_over()

func chapter_over() -> void:
	if in_story and not honoured:
		honour()
		return
	var last: bool = chapter >= tale.chapters.size() - 1
	var fresh := learner.words.size() - learner.memory.size()
	var rows: Array = [["Main menu", show_menu]]
	if Revision.ready_for(learner):
		rows.push_front(["Revise first" if not last else "Revise", revise.bind(chapter_over)])
	if last:
		rows.push_front(["Look at the models", view_models.bind(chapter_over)])
		rows.push_front(["Watch the films", films_page.bind(chapter_over)])
		rows.push_front(["Play a chapter again" + ("  (%d new words left)" % fresh if fresh > 0 else ""), choose_chapter.bind(learner.code)])
	else:
		rows.insert(rows.size() - 1, ["Chapters", choose_chapter.bind(learner.code)])
		rows.push_front(["Play chapter %d again" % (chapter + 1), go_on.bind(learner.code, chapter)])
		rows.push_front(["Next: chapter %d" % (chapter + 2), go_on.bind(learner.code, chapter + 1, true)])
	open_menu("THE END" if last else "CHAPTER %d COMPLETE" % (chapter + 1), "%sScore %d  ·  %d demons banished%s\n\n%s" % ["GOLD   every word learnt\n" if learner.sealed_count() == learner.lesson.size() else "BRONZE   %d of %d words\n" % [learner.sealed_count(), learner.lesson.size()], score, kills, "\n+%d MP to start with" % gift if gift > 0 else "", still_to_learn(learner, last)], rows)

## Shows story pages one at a time, then calls `after`.
func tell(pages: Array, after: Callable, page := 0) -> void:
	mode = Mode.STORY
	player.stop()
	view.visible = false
	var text: String = pages[page][1].format({"lang": learner.info.name.get_slice(" (", 0), "mastered": learner.mastered()})
	var last := page == pages.size() - 1
	open_menu(pages[page][0], text, [["Continue", after if last else tell.bind(pages, after, page + 1)]])

func story_step(dt: float) -> void:
	if won:
		return
	var c := this_chapter()
	nag -= dt
	radio_in -= dt
	if radio_in <= 0 and said_radio < c.radio.size():
		say(c.radio[said_radio], 5)
		said_radio += 1
		radio_in = 18
	if staying:
		var out := rift.position.distance_to(player.position) if rift else INF
		went_off = went_off or (out > 14 and rift != null)
		if learner.sealed_count() == learner.lesson.size() and mode == Mode.EXPLORE and foes.is_empty():
			finish_chapter()
		elif went_off and out < 3.5:
			finish_chapter()
		return
	if rift and sealed():
		var near := Vector2(rift.position.x - player.position.x, rift.position.z - player.position.z).length() < (30.0 if c.has("tower") else 9.0)
		if near and nag <= 0:
			nag = 12
			say(c.needs.why, 5)
			play("wrong", .7)
	elif rift and not guarding:
		var gap := rift.position - player.position
		var near := Vector2(gap.x, gap.z).length()
		var gate: bool = c.goal == "rift" and rift.upright
		if (absf(gap.y) < 2 and near < (10.0 if c.goal == "rift" else 3.5)) or (gate and near < GATE_FROM and city.level(rift.position, player.position) and horde.sees(rift.position, player.position)):
			if c.goal == "reach":
				finish_chapter()
			else:
				guarding = true
				say(c.arrive, 5)
				reserves = c.guards.duplicate()
				# Always in front of the gate, never behind it.
				begin_fight([], -gap if gate and near < GATE_ROOM else gap)
	elif guarding and foes.is_empty() and reserves.is_empty() and guards().is_empty():
		finish_chapter()              # the last of them is gone
	elif not rift and c.goal != "race" and c.goal != "rift" and c.goal != "reach" and done >= c.n:
		finish_chapter()

func explore() -> void:
	mode = Mode.EXPLORE
	city.close_view()
	# Whoever stood where a car had been is beside it now.
	for d in horde.roamers:
		if not d.giant() and city.tower_at(d.position) == null and not city.touching(d.position, .3).is_empty():
			d.position = city.clear(d.position) + Vector3.UP * .05
	menu.visible = false
	view.visible = false
	view.cancel()
	player.active = true
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func pause() -> void:
	if mode != Mode.EXPLORE and mode != Mode.FIGHT:
		return
	var before := mode
	mode = Mode.PAUSED
	to_say.clear()
	speaker.stop()
	view.cancel()
	player.stop()
	pause_menu(before)

func toggle_music(before: int) -> void:
	music_on = not music_on
	var cfg := ConfigFile.new()
	cfg.load(settings_path)            # keep what is not set here
	cfg.set_value("audio", "music", music_on)
	cfg.set_value("play", "tile_hints", tile_hints)
	cfg.set_value("play", "saver", saver)
	cfg.set_value("audio", "voices", voices_on)
	cfg.set_value("play", "scares", scares_on)
	cfg.set_value("play", "practice", practice_on)
	if asked_guided:
		cfg.set_value("play", "guided", guided)
	cfg.save(settings_path)
	pause_menu(before)

func toggle_voices(before: int) -> void:
	voices_on = not voices_on
	for d in foes:
		if d.by_ear:
			d.by_ear = false
			show_card(d, shown_stage(d), d.hinted)
	music_on = not music_on           # toggle_music flips it back and saves both
	toggle_music(before)

func rule(what: String) -> Variant:
	return LEVELS[level][what]

func next_level() -> void:
	level = (level + 1) % LEVELS.size()
	keep("play", "level", level)

## Blows, pace, hints and points change at once; the crowd and the clock with the next chapter.
func toggle_level(before: int) -> void:
	next_level()
	pause_menu(before)

func toggle_scares(before: int) -> void:
	scares_on = not scares_on
	music_on = not music_on
	toggle_music(before)

## Not in the first chapter, near demons, in a race, or with the clock running out.
func haunt(dt: float) -> void:
	if not scares_on or race or won or (in_story and chapter == 0) or clock_left < 30:
		return
	scare.step(dt, horde.roamers.all(func(d): return not d.hunting and d.position.distance_to(player.position) > 12))

# ---------------------------------------------------------------- voices

func voice_of(word: String) -> AudioStream:
	var path := "res://assets/voice/%s/%s.ogg" % [learner.code, word.md5_text().left(12)]
	return load(path) if ResourceLoader.exists(path) else null

func speak(word: String, by: Demon = null) -> void:
	if voices_on and to_say.size() < 4 and not to_say.any(func(s): return s[0] == word):
		to_say.append([word, by])

## A demon says its word unless the player is meant to recall it.
func growl_word(d: Demon) -> void:
	if shown_stage(d) < 2 or d.by_ear:
		speak(d.entry.word, null if d is Broken else d)

func run_voices(dt: float) -> void:
	show_talker(dt)
	if (mode == Mode.FIGHT or mode == Mode.EXPLORE) and not foes.is_empty():
		repeat_in -= dt
		if repeat_in <= 0:
			var ears := foes.filter(func(d): return d.by_ear and not d.hinted)
			repeat_in = 8.0 if ears.is_empty() else 5.0
			growl_word(nearest_first()[0] if ears.is_empty() else ears[0])
	if speaker.playing or to_say.is_empty():
		return
	var next: Array = to_say.pop_front()
	# A demon freed since it queued up no longer equals its old self, nor null reliably.
	var demonic: bool = typeof(next[1]) == TYPE_OBJECT
	if demonic and (not is_instance_valid(next[1]) or next[1].is_queued_for_deletion() or next[1].dead or next[1].entry.word != next[0]):
		return
	speaker.stream = voice_of(next[0])
	if speaker.stream == null:
		return
	speaker.bus = &"Demon" if demonic else &"Master"
	speaker.pitch_scale = {"imp": .97, "necromancer": .82, "hound": .93, "gazer": .9, "brute": .8, "knight": .84, "titan": .7, "boss": .74}.get(next[1].kind, .9) if demonic else 1.0
	speaker.volume_db = 2.0
	speaker.play()
	talker = next[1] if demonic else null

## Moves the speaking demon's mouth and lights its card, in time with the sound.
func show_talker(dt: float) -> void:
	if not speaker.playing:
		talker = null
	var bus := AudioServer.get_bus_index(&"Demon")
	var loud := clampf(db_to_linear(AudioServer.get_bus_peak_volume_left_db(bus, 0)) * 2.5, 0, 1)
	for d in prompts:
		if is_instance_valid(d):
			var on: bool = d == talker
			d.talk = lerpf(d.talk, loud if on else 0.0, minf(1, dt * 22))
			prompts[d].glow(on, loud, dt)

## What to play now. A new fight takes the next piece; one that goes on keeps its own.
func song() -> String:
	if mode == Mode.QUIET:
		return film.song() if film else model_room.song() if model_room else ""      # the dancers have their own
	if foes.is_empty() or foes[0] is Broken:
		return "explore" if mode == Mode.MENU else WALKS.get(city.theme_name, "explore")
	if foes.any(func(d): return is_instance_valid(d) and d.giant()):
		return "titan"
	if not music[fight_song].playing:
		fight_song = FIGHTS[(FIGHTS.find(fight_song) + 1) % FIGHTS.size()]
	return fight_song

## Fades between the pieces. A silent one stops, so each fight starts its riff from the top.
func mix_music(dt: float) -> void:
	var now := song() if music_on else ""
	for s in music:
		var p: AudioStreamPlayer = music[s]
		var wanted_now: bool = s == now
		var goal: float = MUSIC[s] - (8.0 if mode == Mode.PAUSED else 0.0) - (5.0 if speaker.playing else 0.0) if wanted_now else SILENT
		if wanted_now and not p.playing:
			p.volume_db = goal if s not in WALKS.values() and s != "explore" else -35.0
			p.play()
		p.volume_db = move_toward(p.volume_db, goal, dt * (45 if wanted_now else 28))
		if not wanted_now and p.volume_db <= SILENT and p.playing:
			p.stop()

func toggle_guided(before: int) -> void:
	set_guided(not guided)
	music_on = not music_on
	toggle_music(before)

func set_guided(on: bool) -> void:
	guided = on
	asked_guided = true
	guide.reset()
	player.guided = on
	player.lead = Vector3.ZERO

## The first time, the player chooses how to get about; afterwards the pause menu changes it.
func set_out(go: Callable) -> void:
	if asked_guided:
		go.call()
		return
	var choose := func(on: bool):
		set_guided(on)
		var cfg := ConfigFile.new()
		cfg.load(settings_path)
		cfg.set_value("play", "guided", on)
		cfg.save(settings_path)
		go.call()
	open_menu("HOW WILL YOU GO?", "You can change this at any time in the pause menu.", [
		["Explore freely", choose.bind(false), "Walk where you like, with two thumbs or a keyboard."],
		["Guided path", choose.bind(true), "You are led along, and only spell. One hand is enough."]])

func toggle_practice(before: int) -> void:
	practice_on = not practice_on
	music_on = not music_on
	toggle_music(before)

func toggle_hints(before: int) -> void:
	tile_hints = not tile_hints
	music_on = not music_on           # toggle_music flips it back and saves everything
	toggle_music(before)

func toggle_saver(before: int) -> void:
	saver = not saver
	sharp = 1.0
	apply_graphics()
	music_on = not music_on           # toggle_music flips it back and saves everything
	toggle_music(before)

func apply_graphics() -> void:
	var v := get_viewport()
	v.scaling_3d_scale = minf(sharp, .7 if saver else 1.0)
	v.msaa_3d = Viewport.MSAA_DISABLED if saver else Viewport.MSAA_2X
	env.glow_enabled = not saver
	sun.shadow_enabled = not saver
	if weather:
		weather.visible = not saver

## Battery: never more than 60 frames a second, 30 in menus or when saving (dancers and tiles need 60 to move smoothly). A phone that can't
## keep up draws the world a little coarser (text and tiles stay sharp).
func pace_frames(dt: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var playing := mode == Mode.EXPLORE or mode == Mode.FIGHT
	Engine.max_fps = 30 if saver or not (playing or quiet_room != null or model_room != null or film != null or book.busy() or book.turning >= 0) else 60
	if not playing or not OS.has_feature("mobile"):
		slow_for = 0
		return
	slow_for = slow_for + dt if dt > (1 / 24.0 if saver else 1 / 44.0) else maxf(0, slow_for - dt * 2)
	if slow_for > 4 and sharp > .56:
		slow_for = 0
		sharp -= .15
		apply_graphics()

## Which tiles the board should colour: letters the card shows, never ones it hides.
func guides() -> Array:
	if not tile_hints:
		return []
	return foes.filter(func(d): return not d.entry.is_empty()).map(func(d):
		var seen := Learner.tiles(Learner.mask(d.entry.word, lit_stage(d)))
		return [Learner.tiles(d.entry.word), range(seen.length()).filter(func(k): return seen[k] != "＿"), d.hue])

func pause_menu(before: int) -> void:
	open_menu("PAUSED", "%d of %d words learnt" % [learner.mastered(), learner.words.size()], [
		["Continue", resume.bind(before)]] + ([["Go on to the next chapter", leave]] if staying and not won and calm(before) else []) + [
		["Journal", crack_open.bind(before)], ["Gear  (%d)" % learner.gear.size(), gear_menu.bind(before)], ["Music: " + ("on" if music_on else "off"), toggle_music.bind(before)], ["Voices: " + ("on" if voices_on else "off"), toggle_voices.bind(before)], ["Jump scares: " + ("on" if scares_on else "off"), toggle_scares.bind(before)], ["Walking: " + ("guided path" if guided else "free"), toggle_guided.bind(before)], ["Practice breaks: " + ("on" if practice_on else "off"), toggle_practice.bind(before)], ["Difficulty: " + rule("name"), toggle_level.bind(before)], ["Tile hints: " + ("on" if tile_hints else "off"), toggle_hints.bind(before)], ["Graphics: " + ("battery saver" if saver else "normal"), toggle_saver.bind(before)], ["Main menu", quit_to_menu], ["Quit game", get_tree().quit]])

func resume(before: int) -> void:
	if before == Mode.EXPLORE:
		explore()
	else:
		mode = Mode.FIGHT
		menu.visible = false

func quit_to_menu() -> void:
	learner.save()
	clear_foes()
	horde.clear()
	show_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		leave_quiet()
		pause()
	elif what == NOTIFICATION_APPLICATION_PAUSED and learner:
		learner.save()
		pause()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and learner and OS.has_feature("template"):
		# Switching to another window, or pulling down the phone's notifications.
		if mode == Mode.MAP:
			toggle_map()
		pause()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		if mode == Mode.MAP:
			toggle_map()
		elif mode == Mode.QUIET:
			leave_quiet()
		else:
			pause()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_M:
		toggle_map()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
		toggle_board()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_J:
		open_journal()
	elif e is InputEventKey and e.pressed and e.physical_keycode in [KEY_EQUAL, KEY_MINUS] and map.visible:
		map.scale_by(1.25 if e.physical_keycode == KEY_EQUAL else .8)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_B:
		toggle_zoom()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and not OS.has_feature("mobile"):
		toggle_zoom()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_E, KEY_Q]:
		ride(1 if e.physical_keycode == KEY_E else -1)
	elif e is InputEventMouseButton and e.pressed and mode == Mode.EXPLORE and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func clear_foes() -> void:
	rites.clear()
	reserves.clear()
	guarding = false
	for d in foes:
		if is_instance_valid(d):
			d.queue_free()
	foes.clear()
	board_live = false
	for p in prompts.values():
		p.queue_free()
	prompts.clear()

## Fights the demons given, or whatever is in `reserves` if none are.
func begin_fight(first: Array, toward := Vector3.ZERO) -> void:
	mode = Mode.FIGHT
	joined = 0
	player.zoom = false
	player.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	heading = toward if first.is_empty() else first[0].position - player.position
	heading.y = 0
	heading = heading.normalized()
	var right := Vector3(-heading.z, 0, heading.x)
	# Only those roughly ahead start the fight; the others join when there is room.
	foes = first.filter(func(d): return heading.dot((d.position - player.position).normalized()) > .5).slice(0, 3)
	for d in prompts.keys():
		if d not in foes:
			prompts[d].queue_free()
			prompts.erase(d)
	foes.sort_custom(func(a, b): return a.position.dot(right) < b.position.dot(right))
	var lanes: Array = LANES.get(foes.size(), [])
	for i in foes.size():
		enlist(foes[i], lanes[i])
		foes[i].cooldown = maxf(foes[i].cooldown, 1.2 + i * .9)
	while foes.size() < 3 and not reserves.is_empty():
		call_up(reserves.pop_front())
	# Parked cars and the like must not hide the demons; they come back after the fight.
	city.open_view(player.position - heading * 2, player.position + heading * 12)
	var words := wanted()
	if board_live:
		# Raised again: the tiles are where they were, plus whatever newcomers need.
		var fresh := board.missing(words)
		if not fresh.is_empty():
			board.add_words(words, fresh, difficulty())
	else:
		board.new_puzzle(words, difficulty())
		view.reset(board, font)
	board_live = true
	view.wanted = wanted()
	measure()
	view.teach = learner.turn == 0
	view.visible = true
	join_in = 4
	if foes.is_empty() or not foes[0] is Broken:
		play("growl", .6 if not foes.is_empty() and foes[0].giant() else randf_range(.85, 1.1))

## The lane, or one nearer the middle if a house stands in it.
func open_lane(d: Demon, lane: float) -> float:
	var stand: float = d.stats.get("stand", Demon.REACH)
	for part in [1.0, .6, .3]:
		var at: Vector3 = player.position + heading * stand + Vector3(-heading.z, 0, heading.x) * lane * part
		if city.has_room(at, .5):
			return lane * part
	return 0.0

func enlist(d: Demon, lane: float) -> void:
	horde.roamers.erase(d)
	d.awake = true
	d.stalking = false
	d.lane = open_lane(d, lane)
	d.shoot_in = maxf(d.shoot_in, 5 if d.giant() else 9)   # let the player read the board first
	if d not in foes:
		foes.append(d)
	greet(d)

## Gives a demon its first word, or its card back if it already had one.
func greet(d: Demon) -> void:
	if d.entry.is_empty():
		assign(d)
	elif not prompts.has(d):
		add_card(d)
		show_card(d, shown_stage(d), d.hinted)

func add_card(d: Demon) -> void:
	var taken := foes.filter(func(f): return f != d and prompts.has(f)).map(func(f): return f.hue)
	for h in BoardView.HUES.size():
		if h not in taken:
			d.hue = h
			break
	prompts[d] = Prompt.new(font)
	prompts[d].tapped.connect(tap_card.bind(d))
	cards.add_child(prompts[d])

# ---------------------------------------------------------------- the standoff
# A demon that has found the player shows its word and comes closer, but the player can still walk.
# Raising the board (the swords button, or Space) plants the feet and starts the spelling;
# lowering it leaves the tiles as they are.

## Demons that could be fought from here.
func in_reach() -> Array:
	if foes.is_empty() and beside and is_instance_valid(beside):
		return [beside]
	return foes.filter(func(d): return is_instance_valid(d) and d.seen and d.rising <= 0 and d.position.distance_to(player.position) < 26 and city.level(d.position, player.position))

func toggle_board() -> void:
	if mode == Mode.EXPLORE:
		var there := in_reach()
		if not there.is_empty():
			there.sort_custom(func(a, b): return a.position.distance_squared_to(player.position) < b.position.distance_squared_to(player.position))
			begin_fight(there)
	elif mode == Mode.FIGHT and not foes.is_empty() and foes[0] is Broken and not view.dragging:
		guide.pass_by(foes[0])
		foes.clear()
		board_live = false
		explore()
	elif mode == Mode.FIGHT and not foes.is_empty() and not view.dragging:
		for d in foes:
			d.awake = false
			d.hunting = true
			d.stalking = true
			d.seen = true
			d.unseen = 0
			d.look_in = 0
			d.wary = 4
			d.way.clear()
			d.lost = 0
			if d not in horde.roamers:
				horde.roamers.append(d)
		play("step", .7)
		explore()

## `d` may already be gone, so it has no type here.
func forget(d) -> void:
	foes.erase(d)
	if prompts.has(d):
		prompts[d].queue_free()
		prompts.erase(d)
	if is_instance_valid(d):
		d.stalking = false
	if foes.is_empty():
		board_live = false

## The board is down: newcomers show their words, those close enough strike, those left behind give up.
func standoff(dt: float, close: Array) -> void:
	for d in foes.duplicate():
		if not is_instance_valid(d) or d not in horde.roamers or not d.hunting:
			forget(d)
	for d in close:
		if d.quest != Vector3.INF:
			# A runner won't wait to be read.
			if d.wary <= 0:
				begin_fight([d])
				return
			continue
		if foes.size() < 3 and d not in foes and d.position.distance_to(player.position) < ENGAGE:
			if foes.is_empty():
				play("growl", randf_range(.85, 1.1))
			foes.append(d)
			d.stalking = true
			d.cooldown = maxf(d.cooldown, 1.5)
			greet(d)
	for d in foes:
		d.cooldown = maxf(0, d.cooldown - dt)
		if d.seen and d.cooldown <= 0 and d.position.distance_to(player.position) < Demon.REACH + d.big - .5 and city.level(d.position, player.position) and not d.stats.has("stand"):
			d.cooldown = 5
			d.lunge = 1
			hit_player(int(d.stats.damage))
			if mode != Mode.EXPLORE:
				return

func draw_walk() -> void:
	var c := walk_button.size / 2
	walk_button.draw_circle(c, c.x - 2, Color(.05, .02, .03, .62))
	walk_button.draw_arc(c, c.x - 4, 0, TAU, 40, Color(1, .8, .5, .5), 4, true)
	var tint := Color(1, .85, .6)
	if guide.walking:
		for x in [-13, 13]:
			walk_button.draw_rect(Rect2(c + Vector2(x - 7, -24), Vector2(14, 48)), tint)
	else:
		walk_button.draw_colored_polygon([c + Vector2(-17, -27), c + Vector2(28, 0), c + Vector2(-17, 27)], tint)

func draw_swords() -> void:
	var c := sword_button.size / 2
	var up := mode == Mode.EXPLORE
	var r := minf(c.x, c.y) * .62
	var beat_now := .5 + .5 * sin(Time.get_ticks_msec() / 190.0)
	var tint := Color(1, .85, .6)
	if not up:
		sword_button.draw_rect(Rect2(Vector2.ZERO, sword_button.size), Color(.1, .07, .08, .8))
	if up:
		sword_button.draw_circle(c, c.x - 2, Color(.45, .1, .04, .9))
		sword_button.draw_arc(c, c.x - 4, 0, TAU, 40, Color(1, .6, .2, .4 + .6 * beat_now), 5, true)
	else:
		# Lowering: swords point down, with an arrow beneath.
		r *= .7
		c.y -= 8
		sword_button.draw_colored_polygon([c + Vector2(-9, r + 5), c + Vector2(9, r + 5), c + Vector2(0, r + 15)], tint)
	var y := -1.0 if up else 1.0
	for side in [-1.0, 1.0]:
		var tip_at := c + Vector2(side * r, y * r)
		var grip := c + Vector2(-side * r * .75, -y * r * .75)
		var along := (tip_at - grip).normalized()
		sword_button.draw_line(grip, tip_at, Color(.1, .04, .02), 11, true)
		sword_button.draw_line(grip, tip_at, tint, 6, true)
		var guard := grip + along * r * .45
		sword_button.draw_line(guard - along.orthogonal() * r * .3, guard + along.orthogonal() * r * .3, tint, 6, true)

func free_lane() -> float:
	var best := 0.0
	var room := -1.0
	for lane in [0.0, -2.1, 2.1]:
		var gap := 9.0
		for d in foes:
			gap = minf(gap, absf(d.lane - lane))
		if gap > room:
			room = gap
			best = lane
	return best

## Height of the floor here if it is level with the player, else INF.
func floor_under(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.DOWN * 1.2, City.WALL)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else float(hit.position.y)

## A new demon climbs out of the ground in front of the player and joins the fight.
func call_up(kind: String, old: Demon = null) -> void:
	var lane := free_lane()
	if not Demon.KINDS[kind.trim_suffix("+")].has("size") and foes.any(func(d): return d.giant()):
		lane = -3.4 if foes.all(func(d): return d.lane >= 0) else 3.4
	var d := old if old else horde.spawn(kind, Vector3.ZERO)
	var right := Vector3(-heading.z, 0, heading.x)
	d.position = player.position + heading * 5
	# Far back in its own lane if possible, else in the middle, else closer.
	var spots: Array = []
	for room in ([28.0, 24.0, 20.0] if d.giant() else []) + [16.0, 13.0, 11.0, 9.0, 7.0, 5.5]:
		for part in [1.0, .5, 0.0]:
			spots.append(player.position + heading * room + right * lane * part)
	var gate := guarding and rift != null and rift.upright and (rift.position - player.position).dot(heading) > 0
	for at: Vector3 in spots:
		if gate and (rift.position - at).dot(heading) < 3:
			continue                  # behind the gate nobody would see it
		var ground := floor_under(at) if city.tower_at(at) or city.hills == 0 else city.ground(at.x, at.z)
		if ground == INF:
			continue
		var foot := Vector3(at.x, ground, at.z)
		if city.level(foot, player.position) and (d.giant() or city.has_room(foot) and not city.in_sight_way(foot)) and horde.sees(foot, player.position):
			d.position = foot
			break
	d.look_at_flat(player.position)
	d.rise()
	play("rise", randf_range(.9, 1.1))
	player.shake = maxf(player.shake, .35)
	d.cooldown = 2
	d.sworn = guarding                # wanderers who meet the player here are not guards
	enlist(d, lane)

## Those guarding the rift that are still standing, in this fight or left behind when the board was lowered.
func guards() -> Array:
	return (horde.roamers + foes.filter(func(d): return d not in horde.roamers)).filter(func(d): return is_instance_valid(d) and d.sworn and not d.dead)

## Hunters nearby pile in while there is room, so noise in the street has consequences.
func hunted_enough() -> bool:
	return in_story and this_chapter().goal == "hunt" and done >= int(this_chapter().n)

func reinforce(dt: float, close: Array) -> void:
	join_in -= dt
	if foes.any(func(d): return d is Broken):
		return                        # nobody disturbs a mending
	if join_in > 0 or foes.size() >= 3 or view.dragging or (foes.is_empty() and reserves.is_empty()):
		return
	join_in = 3
	var before := wanted()
	if not reserves.is_empty():
		call_up(reserves.pop_front())
	elif foes.size() < 2 and foes[0].kind == "boss":
		join_in = 16
		call_up(["imp", "hound", "bones"][randi() % 3])
	elif not guarding and not close.is_empty() and joined < rule("join") and not hunted_enough():
		var d: Demon = close[0]
		if d.quest != Vector3.INF:
			return
		joined += 1
		if heading.dot((d.position - player.position).normalized()) > .5:
			enlist(d, free_lane())
		else:
			call_up(d.kind, d)
	else:
		join_in = .5
		return
	board.add_words(wanted(), wanted().filter(func(w): return w not in before), difficulty())
	view.wanted = wanted()
	measure()
	play("growl", randf_range(.9, 1.15))

func assign(d: Demon) -> void:
	# Strong ones know their next words in advance, so the player can too.
	var busy := []
	for f in foes:
		for e in [f.entry] + f.queue:
			if not e.is_empty() and e.word not in busy:
				busy.append(e.word)
	while d.queue.size() < mini(3, d.words_left):
		var e := learner.pick(busy)
		if e.is_empty() or e.word in busy:
			break
		d.queue.append(e)
		busy.append(e.word)
	d.entry = d.queue.pop_front() if not d.queue.is_empty() else learner.pick([])
	d.word_age = 0
	d.hinted = false
	if not prompts.has(d):
		add_card(d)
	var w: String = d.entry.word
	d.trial = learner.can_test(w) and not foes.any(func(f): return f != d and f.trial) and randf() < TRIAL
	d.by_ear = not d.trial and can_listen(d) and randf() < BY_EAR
	if not learner.memory.has(w) and not greeted.has(w):
		# Never met: the world nearly stops while a clear voice says it.
		greeted[w] = true
		calm_left = minf(calm_left + MEET, MEET * 3)
		prompts[d].fresh = calm_left
		show_card(d, 0, false)
		speak(w)
	else:
		prompts[d].fresh = 0
		show_card(d, shown_stage(d), false)
		growl_word(d)
	repeat_in = 5.0 if d.by_ear else 8.0

## Only words already partly learnt, with a recording, and one such demon at a time.
func can_listen(d: Demon) -> bool:
	return voices_on and learner.stage(d.entry.word) > 0 and voice_of(d.entry.word) != null and not foes.any(func(f): return f != d and f.by_ear)

## How much of its word may be seen: 0 all, 1 half, 2 nothing.
func shown_stage(d: Demon) -> int:
	return 0 if d.hinted else (2 if d.trial else learner.stage(d.entry.word))

## The tiles lit for it. A word that is only spoken lights them all at first, half of them once
## it is learnt, and none when it is known by heart.
func lit_stage(d: Demon) -> int:
	if d.hinted or not d.by_ear:
		return shown_stage(d)
	var s := learner.stage(d.entry.word)
	return 2 if s == 2 and learner.level(d.entry.word) >= Learner.HEART else maxi(0, s - 1)

## A tap on a card says the word again, or owns up to having forgotten it.
func tap_card(d: Demon) -> void:
	if d.trial and mode == Mode.FIGHT:
		help(d)
	else:
		growl_word(d)

func help(d: Demon) -> void:
	if d.trial:
		learner.tested(d.entry.word, "spell", false)
		d.trial = false
	d.hinted = true
	show_card(d, 0, true)
	growl_word(d)

func show_card(d: Demon, stage: int, hinted: bool) -> void:
	prompts[d].show_entry(d.entry, stage, hinted, d.words_left, d.words_all, d.queue.map(func(e): return Learner.mask(e.word, 2 if learner.can_test(e.word) else learner.stage(e.word))), d.by_ear and not hinted, d.trial)

## At the foot of the free part of the screen, just above the board.
func show_hands(dt: float) -> void:
	if mode != Mode.FIGHT:
		if mode != Mode.PAUSED:
			hands.drop()
			hands.step(dt, player.camera, Vector2(-999, -999), 1)
			hands.visible = false
		return
	if view.dragging:
		hands.hold()
	var room := free_area()
	var tall := minf(room.size.y * .42, 300)
	hands.step(dt, player.camera, Vector2(room.get_center().x, room.end.y - tall * .2), tall)

func seal_colour() -> Color:
	var h: int = view.marks.get(view.held, -1)
	return BoardView.HUES[h] if h >= 0 else Color(1, .5, .15)

func slowness() -> float:
	return .12 if calm_left > 0 else 1.0

## Neighbour swaps used to scramble each word: 1 at first, up to 6.
func difficulty() -> int:
	return clampi(1 + kills / 5 + rule("mix"), 1, 6 + rule("mix"))

## Words needed on the board, nearest demon first.
func wanted() -> Array:
	return nearest_first().map(func(d): return Learner.tiles(d.entry.word))

func nearest_first() -> Array:
	var order := foes.duplicate()
	order.sort_custom(func(a, b): return a.position.distance_squared_to(player.position) < b.position.distance_squared_to(player.position))
	return order

## Everything lined up when the tile is let go hits at once.
func on_release() -> void:
	if mode != Mode.FIGHT:
		return
	strokes += 1
	var used: Array = []
	var hits: Array = []
	for d in nearest_first():
		var l := board.find_line(Learner.tiles(d.entry.word), used)
		if not l.is_empty():
			used.append_array(l)
			hits.append(d)
	if hits.is_empty():
		return
	hands.cast()
	view.teach = false
	var few := 0
	for d in hits:
		few += int(par.get(Learner.tiles(d.entry.word), 0))
	if not overdrawn and spent <= few + 1:
		# Hardly a swap wasted: some of the magic comes back.
		recharge(2 + few / 2)
		play("ding", 1.5)
		mp_bar.modulate = Color(2, 2, 2)
	# Gathered without lifting the finger: the stroke was free. A single swap is no feat.
	var one := strokes == 1 and spent > 1 and not overdrawn
	if one:
		recharge(mini(spent, FREE_STROKE))
		play("ding", 2)
		mp_bar.modulate = Color(2.4, 2, .8)
	to_say.clear()
	speaker.stop()
	for d in hits:
		speak(d.entry.word)
	var said: Array = []
	var before := wanted()
	var recalled := 0
	for d in hits:
		if d.trial:
			recalled = maxi(recalled, learner.tested(d.entry.word, "spell", true))
		said.append("%s  %s  %s" % [d.entry.word, d.entry.reading, d.entry.gloss])
		strike(d, hits.size(), 1.5 if one else 1.0)
	for f in foes:
		if f.trial and f not in hits:
			f.word_age = 0            # its time starts when the others are dealt with
	if recalled > 0:
		recharge(6)
	say(("REMEMBERED AFTER %s!   " % ("A DAY" if recalled == 1 else "%d DAYS" % recalled) if recalled > 0 else "") + ("ONE STROKE!   " if one else "") + ("" if not hits.any(func(d): return d is Broken) else ("FREE!   " if hits[0] is Petrified else "MENDED!   ")) + ("%d WORDS!   " % hits.size() if hits.size() > 1 else "") + "   ·   ".join(said))
	view.drop(board.clear(used, wanted()))
	board.add_words(wanted(), wanted().filter(func(w): return w not in before), difficulty())
	view.wanted = wanted()
	measure()
	overdrawn = false
	learner.save()
	horde.danger = danger()
	if hits.any(func(d): return d.kind == "boss" and d.dead):
		# Without Legion the rest fall apart.
		reserves.clear()
		for d in horde.roamers:
			d.sworn = false
		for d in foes.duplicate():
			d.words_left = 1
			d.cracked = true
			strike(d, 1)
	if foes.is_empty():
		if reserves.is_empty():
			end_fight()
		else:
			join_in = minf(join_in, .6)

func strike(d: Demon, together: int, bonus := 1.0) -> void:
	var e := d.entry
	combo += 1
	var points: float = 50.0 * e.word.length() * (learner.stage(e.word) + 1) * (1 + .1 * mini(combo - 1, 20)) * together * bonus
	score += int(points * rule("score") * (.5 if d.hinted else 1.0))
	var lit := tile_hints and lit_stage(d) < 2
	learner.correct(e.word, d.hinted, minf(d.word_age, 20) if d.trial else d.word_age, lit or (shown_stage(d) < 2 and not d.by_ear))
	d.trial = false
	if clock_left != INF:
		clock_left += 3
	var chest := d.global_position + Vector3.UP * d.height() * .6
	shoot(chest)
	Effects.letters(self, chest, e.word, font)
	# Every word goes off in a way of its own.
	var manner := Effects.any_manner()
	Effects.blast(self, chest, .7, Effects.MANNERS[manner], manner)
	if d is Broken:
		mend(d)
		return
	rites.struck(d)
	if overdrawn and not d.cracked:
		# No magic behind the word: it only cracks the demon, and takes a second one.
		d.cracked = true
		d.stagger = .8
		play("wrong", .6)
		assign(d)
		return
	d.cracked = false
	if not d.hurt():
		if d.giant() and d.words_left % 4 == 0:
			# A piece of it gives way, and some of the magic it swallowed comes out.
			Effects.blast(self, chest, 3, Effects.MANNERS[manner], manner)
			player.shake = maxf(player.shake, .7)
			play("death", .6)
			recharge(20)
			heal(10)
		assign(d)
		return
	Effects.blast(self, chest, 1.5 * minf(d.big, 3), Effects.MANNERS[manner], manner)
	player.shake = maxf(player.shake, .5)
	kills += 1
	if d.words_all > 1:
		recharge(d.words_all * 3)
	if not in_story and kills % 3 == 0:
		learner.budget = maxi(learner.budget, 0) + 1
	rites.bury(d, e)
	if in_story and this_chapter().goal == "hunt" and not d.raised:
		done += 1
	foes.erase(d)
	prompts[d].queue_free()
	prompts.erase(d)
	play("death", 1.25 if d.kind == "imp" else {"gazer": 1.0, "brute": .7, "titan": .5, "boss": .45}.get(d.kind, 1.0))

func end_fight() -> void:
	heal(5)
	view.cancel()
	if guarding and guards().is_empty():
		finish_chapter()
		return
	await get_tree().create_timer(1.1).timeout
	while mode == Mode.PAUSED:
		await get_tree().process_frame
	if mode == Mode.FIGHT and foes.is_empty():
		explore()
		if thanks != "":
			var line := thanks
			thanks = ""
			if learner.rescued.size() == 1 and saved_here == 1:
				tell([["FLESH AND BLOOD", "The gate wrote down everybody it saw. Whoever it could not name, it left as stone.\n\nYou said the word, and the stone remembered."], ["TOWNSPEOPLE", line + "\n\nThere are more of them out there. Your journal keeps count."]], explore)
				return
			say(line, 6)
		if town_gift:
			town_gift = false
			open_chest("A PRESENT FROM THE TOWN")
			return
		if mend_gift:
			mend_gift = false
			open_chest("SOMETHING INSIDE")
			return
		echo()

func shoot(at: Vector3) -> void:
	play("shot", randf_range(.92, 1.08))
	player.kick = 1
	var from := player.camera.global_transform * Vector3(.25, -.35, -.8)
	var bolt := MeshInstance3D.new()
	bolt.mesh = Effects.streak(Effects.shared("tracer", "streak", Color(1, .75, .3), {"strength": 5.0}), .22, from.distance_to(at))
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bolt)
	bolt.look_at_from_position((from + at) / 2, at)
	bolt.rotate_object_local(Vector3.RIGHT, -PI / 2)          # a streak flies along its own Y
	var t := create_tween()
	t.tween_property(bolt, "scale", Vector3(.01, 1, .01), .16)
	t.tween_callback(bolt.queue_free)

func take_damage(d: Demon) -> void:
	if not hit_player(int(d.stats.damage)) or mode != Mode.FIGHT:
		return
	if d.trial:
		return                    # a blow is not forgetting
	learner.missed(d.entry.word)
	d.word_age = 0
	d.hinted = false
	d.by_ear = false
	show_card(d, learner.stage(d.entry.word), false)

func die(title := "YOU DIED") -> void:
	mode = Mode.DEAD
	player.zoom = false
	play("fail")
	player.stop()
	view.cancel()
	var record := score > learner.best
	learner.best = maxi(learner.best, score)
	learner.save()
	clear_foes()
	horde.clear()
	view.visible = false
	open_menu(title, "Score %d%s\n%d demons banished\n%d of %d words learnt" % [
		score, "  — new best!" if record else "   (best %d)" % learner.best, kills, learner.mastered(), learner.words.size()],
		[["Try again", start.bind(learner.code, in_story)], ["Main menu", show_menu]])

# ---------------------------------------------------------------- frame

## Paused, on the map or reading: demons, fireballs, lifts and the player all hold still.
func freeze() -> void:
	var still := mode in [Mode.PAUSED, Mode.MAP, Mode.STORY, Mode.QUIET]
	horde.process_mode = Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_INHERIT
	if scare:
		scare.process_mode = horde.process_mode
		if scare.busy and not still and (mode != Mode.EXPLORE or not foes.is_empty()):
			scare.halt()
	player.set_physics_process(not still)
	Elevator.still = still

func _process(dt: float) -> void:
	pace_frames(dt)
	freeze()
	layout()
	mix_music(dt)
	if mode == Mode.FIGHT or mode == Mode.EXPLORE:
		calm_left = maxf(0, calm_left - dt)
	if view.visible:
		view.guides = guides()
	run_voices(dt)
	feel(dt)
	red.color.a = move_toward(red.color.a, 0, dt)
	flash.color.a = move_toward(flash.color.a, 0, dt * .5)
	stick_ring.queue_redraw()
	match mode:
		Mode.MENU:
			player.yaw += dt * .06
		Mode.EXPLORE:
			look_around(dt)
			haunt(dt)
		Mode.FIGHT:
			fight(dt)
	aim_camera(dt)
	if rift:
		rift.clear_for(player.camera.global_position, foes)
	show_hands(dt)
	place_cards()
	if mode == Mode.EXPLORE or mode == Mode.FIGHT:
		seep(dt)
	var playing := mode != Mode.MENU and mode != Mode.DEAD and mode != Mode.QUIET
	hp_bar.visible = playing and mode != Mode.MAP
	hp_bar.max_value = max_hp()
	hp_bar.value = hp
	hud.visible = playing and mode != Mode.MAP
	mp_bar.visible = hp_bar.visible
	mp_bar.max_value = max_mp()
	mp_bar.value = mp
	mp_bar.modulate = mp_bar.modulate.lerp(Color(1.6, .6, .6) if mp == 0 and fmod(Time.get_ticks_msec(), 600) < 300 else Color.WHITE, minf(1, dt * 5))
	for b in [[hp_bar, hp], [mp_bar, mp]]:
		b[0].get_child(0).text = "%s  %d" % [b[0].get_meta("name"), b[1]]
	book_button.visible = mode == Mode.EXPLORE
	book_button.queue_redraw()
	tip.visible = mode == Mode.EXPLORE and toast.modulate.a < .1
	compass.visible = mode == Mode.EXPLORE
	compass.font = font
	compass.step(dt)
	toast.visible = playing and not menu.visible
	pause_button.visible = mode == Mode.EXPLORE or mode == Mode.FIGHT
	if playing:
		hud.text = "Score %d%s\nLearnt %d/%d" % [score, "   ×%d" % combo if combo > 1 else "", learner.mastered(), learner.words.size()]
		if covered != "":
			hud.text += "\n%s has your back" % covered

## Everything that sets the mood: light indoors, fog, weather, heartbeat, clocks.
func feel(dt: float) -> void:
	var out := mode == Mode.EXPLORE or mode == Mode.FIGHT
	var inside := city.tower_at(player.position) != null and player.position.y < city.tower_at(player.position).global_position.y + city.tower_at(player.position).floors * Tower.H - 1
	var look := city.theme
	var sick := city.infected(City.chunk_of(player.position)) and city.theme_name != "hell"
	var k := minf(1, dt * 2.5)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, 1.35 if inside else .75, k)
	env.ambient_light_color = env.ambient_light_color.lerp(Color(.85, .78, .7) if inside else (look.ambient.lerp(Color(.7, .3, .3), .4) if sick else look.ambient), k)
	env.fog_light_color = env.fog_light_color.lerp(Color(.35, .05, .05) if sick else look.fog[0], k)
	env.fog_density = lerpf(env.fog_density, look.fog[1] * (.25 if inside else 1.0) * (1.25 if sick else 1.0) * (.2 if player.zoom else 1.0), k)
	weather.position = Vector3(player.position.x, player.position.y + Effects.HEIGHT[look.weather], player.position.z)
	env.ambient_light_sky_contribution = lerpf(env.ambient_light_sky_contribution, 0.0 if inside else .35, k)
	weather.visible = not inside and not player.zoom
	sun.light_energy = lerpf(sun.light_energy, look.sun[1] * Surface.sunlight(sun), minf(1, dt * 7))
	if out or mode == Mode.MENU:
		storm.often = [5.0, 12.0] if look.weather == "rain" else [8.0, 20.0]
		storm.hush = speaker.playing or not to_say.is_empty() or mode == Mode.MENU
		storm.visible = not inside
		storm.step(dt, player.camera.global_transform)
		if not inside:
			sun.light_energy = maxf(sun.light_energy, look.sun[1] * Surface.sunlight(sun) * (1 + storm.glow * .9))
	var weak := out and hp < max_hp() * .35
	gloom.material.set_shader_parameter("strength", lerpf(gloom.material.get_shader_parameter("strength"), .55 + .25 * sin(Time.get_ticks_msec() * .006) if weak else 0.0, k))
	if weak:
		beat -= dt
		if beat <= 0:
			beat = .95
			play("heart")
	scope.visible = player.zoom and mode == Mode.EXPLORE
	marks.queue_redraw()
	if in_story and this_chapter().goal == "survive" and not won and not staying:
		clock_label.text = ""
	var shown := ""
	if clock_left != INF:
		shown = "%d:%02d" % [int(clock_left) / 60, int(clock_left) % 60]
	if in_story and this_chapter().goal == "survive" and not won and not staying:
		shown = "%d:%02d" % [int(this_chapter().n - done) / 60, int(this_chapter().n - done) % 60]
	if not errand.is_empty():
		shown += ("\n" if shown != "" else "") + "%s  %s" % [recipient.who.name, "%d:%02d" % [int(errand.time) / 60, int(errand.time) % 60] if errand.time > 0 else "late"]
	clock_label.text = shown
	clock_label.modulate = Color(1, .3, .2) if clock_left < 20 else Color.WHITE
	clock_label.visible = out

func run_clocks(dt: float) -> void:
	if won:
		return
	var before := clock_left
	clock_left -= dt
	if clock_left < 15 and ceilf(before) != ceilf(clock_left):
		play("clock")
	if not errand.is_empty():
		errand.time = maxf(0, errand.time - dt)
	if clock_left <= 0:
		die("TOO LATE")
		return
	player.pace = 1.25 if wears("boots") else 1.0
	if city.wet(player.position):
		player.pace *= .55
		burn -= dt
		if city.theme.has("lava") and burn <= 0:
			burn = .5
			hp -= 5
			red.color.a = .3
			play("sizzle", randf_range(.9, 1.1))
			if hp <= 0:
				die()

## A row of icons under the health bar: hollow until earned.
func draw_progress() -> void:
	if not in_story or learner == null or not hud.visible or won:
		return
	var p := progress()
	draw_seals(0 if p.is_empty() else ceili(p[2] / 8.0))
	if p.is_empty():
		return
	for i in p[2]:
		var at := Vector2(28 + (i % 8) * 28, hud.position.y + hud.size.y + 20 + (i / 8) * 28)
		icon(marks, p[0], at, 10, i < p[1])

## The words of this chapter: a ring each, half full after one good answer, gold when sealed.
func draw_seals(rows: int) -> void:
	var lit := learner.sealed_count()
	if lit > seals_lit:
		play("unlock", 1.3)
		seal_beat = 1.0
	seals_lit = lit
	seal_beat = maxf(0, seal_beat - get_process_delta_time())
	var words: Array = learner.lesson.duplicate()
	words.sort_custom(func(a, b): return learner.stamps.get(a, [0])[0] > learner.stamps.get(b, [0])[0])
	for i in words.size():
		var at := Vector2(28 + i * 26, hud.position.y + hud.size.y + 20 + rows * 28)
		var n: int = learner.stamps.get(words[i], [0])[0]
		var gold := Color(1, .8, .3)
		marks.draw_circle(at, 9, Color(0, 0, 0, .55))
		if n >= Learner.GOOD:
			marks.draw_circle(at, 9 + (6 * seal_beat if i == lit - 1 else 0.0), gold)
			marks.draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-1, 4), at + Vector2(5, -4)]), Color(.25, .12, 0), 2.5, true)
		elif n > 0:
			marks.draw_arc(at, 5, PI / 2, PI * 1.5, 12, gold, 7)
		marks.draw_arc(at, 9, 0, TAU, 24, gold.darkened(.25), 1.5, true)

static func icon(on: Control, what: String, at: Vector2, r: float, full: bool) -> void:
	var tint: Color = {"key": Color(1, .55, .95), "words": Color(.4, .75, 1), "deliver": Color(.45, 1, .55), "book": Color(1, .85, .45)}.get(what, Color(1, .3, .15))
	var shape := PackedVector2Array()
	match what:
		"key": shape = [Vector2(0, -1), Vector2(.8, .8), Vector2(-.8, .8)]
		"words": shape = [Vector2(0, -1.1), Vector2(.65, 0), Vector2(0, 1.1), Vector2(-.65, 0)]
		"deliver": shape = [Vector2(-.9, -.7), Vector2(.9, -.7), Vector2(.9, .8), Vector2(-.9, .8)]
		"book": shape = [Vector2(-.7, -.9), Vector2(.7, -.9), Vector2(.7, .9), Vector2(-.7, .9)]
		"you": shape = [Vector2(0, -1), Vector2(.75, .9), Vector2(0, .4), Vector2(-.75, .9)]
		_: shape = [Vector2(-1, -1.1), Vector2(-.55, -.45), Vector2(.55, -.45), Vector2(1, -1.1), Vector2(.8, .3), Vector2(0, 1), Vector2(-.8, .3)]
	if what == "you":
		tint = Race.YOURS
	for i in shape.size():
		shape[i] = at + shape[i] * r
	on.draw_colored_polygon(shape, tint if full else Color(0, 0, 0, .55))
	shape.append(shape[0])
	on.draw_polyline(shape, tint, 2, true)

## Names and distances of things seen through the binoculars.
func draw_marks() -> void:
	if race and (mode == Mode.EXPLORE or mode == Mode.FIGHT):
		var wide := minf(300, free_area().size.x * .42)
		race.draw_bar(marks, Vector2(maxf(268 + inset().x, (free_area().size.x - wide) / 2), 14 + inset().y), wide)
	draw_progress()
	if not scope.visible:
		return
	var things := []
	for d in horde.roamers:
		things.append([d.label_point(), d.kind, Color(1, .35, .2)])
	for h in heroes:
		things.append([h.position + Vector3.UP * 2, h.who.name.capitalize(), Color(.5, 1, .6)])
	if recipient:
		things.append([recipient.position + Vector3.UP * 2, recipient.who.name.capitalize(), Color(.5, 1, .6)])
	for p in pickups:
		things.append([p.position + Vector3.UP, "chest" if p.kind == "chest" else p.title, Color(1, .8, .3)])
	for b in broken.values():
		if is_instance_valid(b) and not b.dead:
			things.append([b.position + Vector3.UP, "?", Color(.75, .55, 1)])
	for s in stones.values():
		things.append([s.node.position + Vector3.UP, "stone", Color(.5, .8, 1)])
	for it in things:
		if player.camera.is_position_behind(it[0]):
			continue
		var at := player.camera.unproject_position(it[0])
		marks.draw_arc(at, 12, 0, TAU, 20, it[2], 2)
		marks.draw_string(font, at + Vector2(18, 6), "%s %d m" % [it[1], int(it[0].distance_to(player.position))], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, it[2])

func _physics_process(dt: float) -> void:
	if horde.process_mode == Node.PROCESS_MODE_DISABLED:
		freeze()                      # after a pause, bodies need a frame to come back
		return
	if mode == Mode.EXPLORE or mode == Mode.FIGHT:
		run_clocks(dt)
		if race and not won and mode != Mode.DEAD:
			race.step(dt, mode == Mode.FIGHT)
			if mode != Mode.EXPLORE and mode != Mode.FIGHT:
				return
	if (mode == Mode.EXPLORE or mode == Mode.FIGHT) and in_story and not won and this_chapter().goal == "survive" and not staying:
		done += dt
		if done >= this_chapter().n and mode == Mode.FIGHT:
			clear_foes()
			finish_chapter()
			return
	if mode == Mode.EXPLORE or mode == Mode.FIGHT:
		footfall.listen(horde.roamers + foes.filter(func(d): return d not in horde.roamers) + heroes + runners + ([recipient] if recipient else []), dt, player.camera.global_position, speaker.playing)
	if mode == Mode.EXPLORE and guided:
		guide.step(dt)
	if mode == Mode.EXPLORE:
		use_lifts()
		standoff(dt * slowness(), horde.step(dt * slowness(), player.position, 0.0 if foes.is_empty() else 4.2))
	elif mode == Mode.FIGHT:
		reinforce(dt, horde.step(dt, player.position, 20))

func look_around(dt: float) -> void:
	city.update_around(player.position, 1)
	if in_story:
		story_step(dt)
		if mode != Mode.EXPLORE:
			return
	for s in being_read.duplicate():
		s[0].get_child(0).rotate_y(.03)
		# On the guided path it stands for as long as the walk waits.
		if guide.sight != s[0]:
			s[1] -= dt
		if s[1] <= 0:
			s[0].queue_free()
			being_read.erase(s)
	for c in stones.keys():
		var n: Node3D = stones[c].node
		n.get_child(0).rotate_y(.03)
		n.visible = n.position.distance_to(player.position) < 70
		# On the guided path from a little farther, where the whole word can be seen.
		if n.position.distance_to(player.position) < (3.4 if guided else 2.2):
			var e: Dictionary = stones[c].entry
			var is_new: bool = not learner.memory.has(e.word)
			learner.introduce(e.word)
			learner.save()
			heal(15)
			recharge(12)
			taken[c] = true
			if in_story and this_chapter().goal == "words":
				done += 1
			being_read.append([n, .3 if guided and race == null else Guide.READ])
			stones.erase(c)
			if guided:
				guide.regard(n)
			play("pickup")
			learner.saw(e.word)
			speak(e.word)
			say(("Learned" if is_new else "Remember") + "  %s  ·  %s  ·  %s" % [e.word, e.reading, e.gloss], 3.5)
	var hunters := horde.roamers.filter(func(d): return d.hunting).size()
	tip.text = ""
	compass.goal = ""
	compass.spot = Vector3.INF
	compass.hunters = hunters
	run_home(dt)
	take_pickups()
	if mode != Mode.EXPLORE:
		return
	look_for_broken(hunters)
	if recipient and recipient.position.distance_to(player.position) < 9:
		recipient.face(player.position)
		if recipient.position.distance_to(player.position) < 3.4 and hunters == 0:
			hand_over()
			return
	for h in heroes + ([recipient] if recipient else []):
		h.stroll(dt, player.position, city)
	if meet_heroes(hunters):
		return
	if in_story and not won and this_chapter().goal == "deliver" and recipient == null and heroes.all(func(h): return h.met):
		add_hero(city.settle(open_spot(25, 75) + Vector3(1.3, 0, 1.3)))
	var where := Vector3.INF
	var what := "hunt"
	var keys := pickups.filter(func(p): return p.kind == "key")
	if race:
		what = "hunt" if race.carried else "book"
		if race.running():
			where = race.target()
	elif recipient:
		where = recipient.position
		what = "person"
	elif sealed() and not keys.is_empty():
		for p in keys:
			if p.position.distance_to(player.position) < where.distance_to(player.position):
				where = p.position
		what = "key"
	elif in_story and this_chapter().goal == "deliver":
		for h in heroes:
			if not h.met:
				where = h.position
		what = "person"
	elif guarding and not guards().is_empty():
		for d in guards():
			if d.position.distance_to(player.position) < where.distance_to(player.position):
				where = d.position
	elif rift:
		where = rift.position
		what = "gate" if this_chapter().has("gate") else ("anchor" if this_chapter().goal == "rift" else "light")
	else:
		var things: Array = horde.roamers
		if in_story and this_chapter().goal == "words":
			things = stones.values().map(func(s): return s.node)
			what = "words"
		for d in things:
			if d.position.distance_to(player.position) < where.distance_to(player.position):
				where = d.position
	if where != Vector3.INF:
		compass.goal = what
		compass.aim(player.position, player.yaw, where)
		compass.floors = roundi((where.y - player.position.y) / Tower.H)

func fight(dt: float) -> void:
	var real := dt                    # a blow still throws them back at full speed
	dt *= slowness()
	rites.step(dt)
	var pace: float = (.55 + minf(kills * .006, .45)) * rule("pace")
	for d in foes.duplicate():
		var dmg: int = d.advance(dt, player.position, heading, pace * minf(1, 3.0 / d.entry.word.length()), real)
		if dmg > 0:
			if d.giant():
				# Its fists come down in front of the player.
				Effects.blast(self, player.position + heading * 3.5 + Vector3.UP * .5, 2.5)
				play("boom", .6)
			take_damage(d)
			if mode != Mode.FIGHT:
				return
		if not d.hinted and d.word_age > (TRIAL_HELP if d.trial else (HINT_AFTER / 2 if wears("lexicon") else HINT_AFTER) * rule("help")) and learner.stage(d.entry.word) > 0:
			help(d)

func aim_camera(dt: float) -> void:
	var s := get_viewport().get_visible_rect().size
	var cam := player.camera
	var wide := 82.0 if s.y > s.x else 68.0
	if mode == Mode.FIGHT and not foes.is_empty():
		# Lean in on demons that are still far off.
		var gap := nearest_first()[0].position.distance_to(player.position) as float
		if foes.any(func(d): return d.giant()):
			wide += 8                 # room for all of it
		else:
			wide *= clampf(remap(gap, 8, 19, 1, .55), .55, 1)
	cam.fov = lerpf(cam.fov, 16.0 if player.zoom else wide, minf(1, dt * (10 if player.zoom or mode == Mode.EXPLORE else 3)))
	var want_yaw := 0.0
	var want_pitch := 0.0
	if mode == Mode.FIGHT or (mode == Mode.PAUSED and view.visible):
		if not foes.is_empty():
			var mid := Vector3.ZERO
			for d in foes:
				mid += d.position / foes.size()
			var to := mid - player.position
			player.yaw = lerp_angle(player.yaw, atan2(-to.x, -to.z), minf(1, dt * 5))
		var look_up := .02
		for d in foes:
			if d.giant():
				look_up = atan2(d.height() / 2 - 1.6, maxf(8, d.position.distance_to(player.position)))
		player.pitch = lerpf(player.pitch, look_up, minf(1, dt * 3))
		# Swing the view so the demons sit in the part of the screen beside the board.
		var tan_v := tan(deg_to_rad(cam.fov) / 2)
		var c := free_area().get_center() / s * 2 - Vector2.ONE
		want_yaw = atan(c.x * tan_v * s.x / s.y)
		want_pitch = atan(c.y * tan_v)
	yaw_off = lerpf(yaw_off, want_yaw, minf(1, dt * 6))
	pitch_off = lerpf(pitch_off, want_pitch, minf(1, dt * 6))
	player.apply_camera(yaw_off, pitch_off)

func place_cards() -> void:
	var area := free_area()
	var taken_rects: Array[Rect2] = []
	if map.visible:
		taken_rects.append(Rect2(map.position, map.size + Vector2(0, 56)))
	var order := prompts.keys()
	order.sort_custom(func(a, b): return a.position.distance_squared_to(player.position) < b.position.distance_squared_to(player.position))
	for d in order:
		var p: Prompt = prompts[d]
		p.edge = BoardView.HUES[d.hue] if tile_hints else Color(.75, .2, .06)
		var at: Vector3 = d.label_point()
		p.visible = (mode == Mode.FIGHT or (mode == Mode.EXPLORE and d.seen)) and not player.camera.is_position_behind(at)
		if not p.visible:
			continue
		var left := 6 + inset().x
		p.scale = Vector2.ONE * minf(1 + .3 * clampf(p.fresh * 2, 0, 1), (area.size.x - 6 - left) / p.size.x)
		var wide: Vector2 = p.size * p.scale
		var pos := player.camera.unproject_position(at) - Vector2(wide.x / 2, wide.y)
		pos.x = clampf(pos.x, left, maxf(left, area.end.x - wide.x - 6))
		pos.y = clampf(pos.y, 148 + inset().y, maxf(148 + inset().y, area.end.y - wide.y - 6))
		var r := clear_place(Rect2(pos, wide), taken_rects, Rect2(left, 148 + inset().y, area.size.x - 6 - left, area.end.y - 154 - inset().y))
		taken_rects.append(r)
		p.position = r.position

## The nearest free place for a card: beside the others rather than over the demons below.
func clear_place(r: Rect2, others: Array[Rect2], room: Rect2) -> Rect2:
	var spots: Array = [r.position]
	for a in others:
		for b in others:
			spots.append_array([Vector2(a.end.x + 5, r.position.y), Vector2(a.position.x - r.size.x - 5, r.position.y),
				Vector2(a.end.x + 5, b.position.y - r.size.y - 5), Vector2(r.position.x, a.position.y - r.size.y - 5), Vector2(r.position.x, a.end.y + 5)])
	var best := r
	var least := INF
	for p in spots:
		var c := Rect2(p, r.size)
		if not room.grow(1).encloses(c) or others.any(func(o): return o.intersects(c)):
			continue
		var d: Vector2 = (p - r.position).abs()
		# Down hides demons, so it counts double.
		var cost := d.x + d.y * (2.5 if p.y > r.position.y else 1.0)
		if cost < least:
			least = cost
			best = c
	return best
