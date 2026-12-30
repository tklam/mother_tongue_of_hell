class_name ModelRoom
extends Control
## Everyone in the game on a turntable, for players who have closed the gate: pick someone from the
## list, drag to turn them, pinch or use the wheel to come closer. The town is not drawn meanwhile.

signal left

const TOWN := ["granny", "grandpa", "mother", "engineer", "teacher", "doctor", "singer", "farmer", "driver", "boss", "artist", "scientist"]
const TOWN_NAMES := {"granny": "Grandmother", "grandpa": "Grandfather", "boss": "Office boss"}
const SONGS := ["titan", "battle", "hunt", "siege"]   # the fight music, one after another, round and round
const FADE := 1.2                  # seconds before its end at which a piece gives way to the next
const TURN := .01                  # radians for each pixel dragged
const IDLE_TURN := .35             # radians a second until it is touched
const CLOSEST := .35
const FARTHEST := 1.6

var game: Node
var stage := SubViewportContainer.new()
var world := SubViewport.new()
var camera := Camera3D.new()
var table := Node3D.new()
var plate := MeshInstance3D.new()
var pad := Control.new()           # takes the fingers
var panel := PanelContainer.new()
var list := VBoxContainer.new()
var caption := Label.new()
var back := Button.new()
var buttons := {}                  # [group, name] -> its button
var chosen: Array = []
var shown: Node3D
var box := AABB()
var yaw := 0.0
var pitch := .12
var zoom := 1.0
var touched := false
var piece := 0                     # which of SONGS
var played := 0.0                  # seconds of it
var fingers := {}                  # number -> where

func open(g: Node) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	build_stage()
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	pad.gui_input.connect(turn)
	add_child(pad)
	var look := StyleBoxFlat.new()
	look.bg_color = Color(.05, .02, .03, .96)
	look.border_color = Color(.8, .25, .08)
	look.set_border_width_all(2)
	look.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", look)
	add_child(panel)
	var roll := ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(roll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	roll.add_child(list)
	add_group("STUDENTS", "hero", Wardrobe.HEROES)
	add_group("DEMONS", "demon", Demon.KINDS.keys())
	add_group("TOWNSPEOPLE", "town", TOWN)
	game.label(caption, 30, Color(1, .85, .6))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	back.text = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override("font", game.font)
	back.add_theme_font_size_override("font_size", 22)
	back.custom_minimum_size = Vector2(96, 50)
	back.pressed.connect(leave)
	add_child(back)
	arrange()
	pick("demon", "boss")

func build_stage() -> void:
	stage.stretch = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_4X
	world.handle_input_locally = false
	stage.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.06, .03, .05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.75, .7, .8)
	env.ambient_light_energy = .7
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	# From the front above, and a warm edge from behind.
	for l in [[Vector3(-.6, .5, 0), Color(1, .96, .9), 1.3], [Vector3(-.4, 2.7, 0), Color(1, .5, .3), 1.0]]:
		var light := DirectionalLight3D.new()
		light.rotation = l[0]
		light.light_color = l[1]
		light.light_energy = l[2]
		world.add_child(light)
	var disc := CylinderMesh.new()
	disc.top_radius = 1
	disc.bottom_radius = 1
	disc.height = .02
	disc.radial_segments = 64
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(.16, .08, .1)
	disc.material = m
	plate.mesh = disc
	world.add_child(plate)
	world.add_child(table)
	camera.fov = 40
	world.add_child(camera)

static func name_of(group: String, who: String) -> String:
	if group == "town":
		return TOWN_NAMES.get(who, who.capitalize())
	if who in ["witch", "necromancer"]:
		return who.capitalize()        # the wardrobe has one name for both
	return Wardrobe.LABELS.get(who, who.capitalize())

func add_group(title: String, group: String, names: Array) -> void:
	list.add_child(game.note_label(title))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for who in names:
		var b: Button = game.small_button(name_of(group, who), pick.bind(group, who))
		grid.add_child(b)
		buttons[[group, who]] = b

func pick(group: String, who: String) -> void:
	if shown:
		table.remove_child(shown)
		shown.queue_free()
	chosen = [group, who]
	var body: Node3D
	if group == "demon":
		var d := Demon.new()           # moves by itself, as it does in the street
		d.setup(who)
		shown = d
		body = d.model
	else:
		shown = Node3D.new()
		if group == "town":
			body = load("res://assets/town/%s.glb" % who).instantiate()
			Blink.teach(body)
		else:
			body = Wardrobe.model(who)
		shown.add_child(body)
		var anims := body.find_children("*", "AnimationPlayer", true, false)
		if not anims.is_empty() and anims[0].has_animation("idle"):
			anims[0].get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			anims[0].play("idle")
	table.add_child(shown)
	box = Wardrobe.reach(body)
	var round_it := maxf(box.size.x, box.size.z) * .6
	plate.scale = Vector3(round_it, 1, round_it)
	plate.position.y = -.01
	caption.text = name_of(group, who)
	for k in buttons:
		buttons[k].modulate = Color(1, .7, .3) if k == chosen else Color.WHITE
	yaw = 0
	pitch = .12
	zoom = 1
	touched = false
	aim()

## One finger or the mouse turns it, two fingers or the wheel bring it closer.
func turn(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.index == 0:
			fingers.clear()        # nothing left over from a touch that was cut off
		if e.pressed:
			fingers[e.index] = e.position
		else:
			fingers.erase(e.index)
	elif e is InputEventScreenDrag:
		var before := spread()
		fingers[e.index] = e.position
		if fingers.size() > 1:
			if before > 1 and spread() > 1:
				closer(before / spread())
		else:
			spin(e.relative)
	elif e.device == InputEvent.DEVICE_ID_EMULATION:
		return                         # the same finger again, as a mouse
	elif e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		spin(e.relative)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		closer(.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / .9)
	elif e is InputEventMagnifyGesture:
		closer(1 / e.factor)

func spread() -> float:
	var at := fingers.values()
	return at[0].distance_to(at[1]) if at.size() > 1 else 0.0

func spin(by: Vector2) -> void:
	touched = true
	yaw = wrapf(yaw + by.x * TURN, -PI, PI)
	pitch = clampf(pitch + by.y * TURN, 0, 1.45)

func closer(by: float) -> void:
	touched = true
	zoom = clampf(zoom * by, CLOSEST, FARTHEST)

func song() -> String:
	return SONGS[piece]

func leave() -> void:
	left.emit()

## The list below the stage on a phone held upright, beside it otherwise.
func arrange() -> void:
	var i: Vector4 = game.inset()
	var s := size
	var room := Rect2(0, 0, s.x, s.y * .62) if s.y > s.x else Rect2(0, 0, s.x * .6, s.y)
	stage.position = room.position
	stage.size = room.size
	pad.position = room.position
	pad.size = room.size
	panel.position = Vector2(0, room.end.y) if s.y > s.x else Vector2(room.end.x, 0)
	panel.size = s - panel.position
	var look: StyleBoxFlat = panel.get_theme_stylebox("panel")
	look.content_margin_bottom = 14 + i.w
	look.content_margin_right = 14 + i.z
	look.content_margin_left = 14 + (i.x if s.y > s.x else 0.0)
	look.content_margin_top = 14 + (0.0 if s.y > s.x else i.y)
	back.position = Vector2(12 + i.x, 12 + i.y)
	caption.position = Vector2(i.x if s.x > s.y else 0.0, room.end.y - 52 - (0.0 if s.y > s.x else i.w))
	caption.size = Vector2(room.size.x - caption.position.x, 44)

func aim() -> void:
	table.rotation.y = yaw
	var middle := Vector3(0, box.get_center().y, 0)
	var tall := tan(deg_to_rad(camera.fov / 2))
	var wide := tall * stage.size.x / maxf(1, stage.size.y)
	var across := maxf(box.size.x, box.size.z)
	var far := (maxf(box.size.y / 2 / tall, across / 2 / wide) * 1.3 + across / 2) * zoom
	camera.position = middle + Vector3(0, sin(pitch), cos(pitch)) * far
	camera.look_at(middle)

func _process(dt: float) -> void:
	arrange()
	if game.music_on:
		played += dt
		if played >= game.music[song()].stream.get_length() - FADE:
			piece = (piece + 1) % SONGS.size()
			played = 0
	if not touched:
		yaw = wrapf(yaw + IDLE_TURN * dt, -PI, PI)
	aim()
