class_name Surface
extends RefCounted
## Real-looking surfaces (shaders/surface.gdshader) for the land, buildings and things in the city.

enum { ASPHALT, GRASS, DIRT, SNOW, ROCK, BRICK, CONCRETE, TILES, PLANKS, BARK }
const GROUND := {"graveyard": [GRASS, DIRT], "forest": [GRASS, DIRT], "outpost": [DIRT, CONCRETE], "snow": [SNOW, DIRT], "desert": [DIRT, ROCK], "hell": [ROCK, DIRT]}

static var _made := {}
static var _open: Shader
static var _wet := 0.0
static var _sky := [Color.BLACK, Color.BLACK]     # above, and at the horizon

static func pattern() -> TextureLayered:
	return load("res://assets/surfaces.jpg")

static func mat(kind: int, low: int, high: int, strength := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surface.gdshader")
	m.set_shader_parameter("pattern", pattern())
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("high", high)
	m.set_shader_parameter("strength", strength)
	_moisten(m)
	return m

static func _moisten(m: ShaderMaterial) -> void:
	m.set_shader_parameter("wet", _wet)
	m.set_shader_parameter("sky_high", _sky[0])
	m.set_shader_parameter("sky_low", _sky[1])

## With OpenGL a sun with shadows is laid over the finished picture, which makes it too bright: how much of it to use.
static func sunlight(sun: Light3D) -> float:
	return .35 if sun.shadow_enabled and RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0

## What each kind of skin feels like (shaders/hide.gdshader), and what the demons are covered in.
const HIDES := {
	"scales": {feel = 0, often = 3.4, deep = 1.0, rough = .62, gloss = .34, shine = .5, shade = .62},
	"fur": {feel = 1, often = 2.6, deep = .9, rough = .95, gloss = .1, shine = .2, sheen = 1.5, shade = .7},
	"flesh": {feel = 2, often = 1.5, deep = .75, rough = .42, gloss = .26, shine = .6, shade = .5},
	"leather": {feel = 3, often = 1.3, deep = .8, rough = .82, gloss = .24, shine = .35, shade = .55},
	"cloth": {feel = 4, often = 1.7, deep = .8, rough = 1.0, gloss = 0.0, shine = .1, sheen = .8, shade = .65},
	"bone": {feel = 5, often = 2.2, deep = .55, rough = .6, gloss = .25, shine = .45, shade = .5},
	"metal": {feel = 6, often = 1.6, deep = .4, rough = .5, gloss = .2, shine = .6, shade = .4},
	"warts": {feel = 7, often = 1.5, deep = 1.0, rough = .4, gloss = .24, shine = .6, shade = .5},
}
const COVERED := {"imp": "scales", "hound": "flesh", "brute": "leather", "titan": "leather", "gazer": "warts", "wraith": "cloth", "boss": "flesh"}
const PARTS := {"fur": "fur", "bone": "bone", "iron": "metal", "steel": "metal", "brass": "metal", "warn": "metal"}

static var _hides: Texture2DArray

static func hides() -> Texture2DArray:
	if _hides == null:
		var all: Image = load("res://assets/hides.png").get_image()
		if all.is_compressed():
			all.decompress()
		all.clear_mipmaps()
		all.convert(Image.FORMAT_RGB8)
		var side := all.get_width()
		var layers: Array[Image] = []
		for i in HIDES.size():
			var one := all.get_region(Rect2i(0, i * side, side, side))
			one.generate_mipmaps()
			layers.append(one)
		_hides = Texture2DArray.new()
		_hides.create_from_images(layers)
	return _hides

## Gives a demon made for this game its skin.
static func skins(who: String, n: Node) -> void:
	if not COVERED.has(who):
		return
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as StandardMaterial3D
			var name := old.resource_name.get_slice(".", 0) if old else ""
			if name == "maw":              # wet lips, but no glare from the depth of the throat
				old.roughness = .4
				old.metallic_specular = .22
			if name != "skin" and not PARTS.has(name):
				continue
			if not _made.has(old):
				var new := ShaderMaterial.new()
				new.shader = load("res://shaders/hide.gdshader")
				new.set_shader_parameter("hides", hides())
				var look: Dictionary = HIDES[COVERED[who] if name == "skin" else PARTS[name]]
				for p in look:
					new.set_shader_parameter(p, look[p])
				new.set_shader_parameter("colour", old.albedo_color)
				new.set_shader_parameter("dyed", old.vertex_color_use_as_albedo)
				new.set_shader_parameter("metal", old.metallic * .6)
				if who == "boss":
					new.set_shader_parameter("often", look.often * .55)       # its model is twice as tall
				_made[old] = new
			m.set_surface_override_material(i, _made[old])

## How wet the roads are, everywhere, and the sky in the puddles.
static func rain(wet: float, sky: Array) -> void:
	_wet = wet
	_sky = sky
	for m in _made.values():
		_moisten(m)

static func land(theme: String) -> ShaderMaterial:
	var key := "land " + theme
	if not _made.has(key):
		var g: Array = GROUND.get(theme, [DIRT, DIRT])
		_made[key] = mat(0, g[0], g[1])
		_made[key].set_shader_parameter("dyed", true)
	return _made[key]

## Towers are seen from both sides of every wall.
static func tower() -> ShaderMaterial:
	if not _made.has("tower"):
		var m := mat(1, BRICK, PLANKS)
		if _open == null:
			_open = Shader.new()
			_open.code = m.shader.code.replace("cull_back", "cull_disabled")
		m.shader = _open
		m.set_shader_parameter("dyed", true)
		_made["tower"] = m
	return _made["tower"]

## Gives a model's meshes their surface; they are shared, so once is enough.
static func dress(model: String, n: Node) -> void:
	if model.contains("/car_"):
		# Paint and windows that mirror the sky.
		for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
			for i in m.mesh.get_surface_count():
				var paint: Material = m.mesh.surface_get_material(i)
				if paint is StandardMaterial3D:
					paint.roughness = .22
					paint.metallic = .25
					paint.metallic_specular = .7
	if model.contains("/car_") or model.contains("chest") or model.contains("spacetruck"):
		return                        # paint and gold are smooth
	var kind := 2
	var low := ROCK
	var high := CONCRETE
	if model.contains("road_") or model.contains("/base") and not model.contains("base/"):
		kind = 3
	elif model.contains("suburb/building"):
		kind = 1
		low = PLANKS if hash(model) % 2 else BRICK
	elif model.contains("building"):
		kind = 1
		low = BRICK if hash(model) % 3 else CONCRETE
	elif model.contains("kits/base/") and not model.contains("rocks") or model.contains("container") or model.contains("chimney") or model.contains("tank"):
		kind = 1
		low = CONCRETE
	var wild := model.contains("kits/nature/") and not model.contains("tent") and not model.contains("mushroom") or model.contains("/tree") or model.contains("pine") or model.contains("bush")
	var all := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		all.append(n)
	for m in all:
		for i in m.mesh.get_surface_count():
			var old: Material = m.mesh.surface_get_material(i)
			if not old is StandardMaterial3D or old.emission_enabled or old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var key := [old.albedo_texture, old.albedo_color, old.vertex_color_use_as_albedo, kind, low, wild]
			if not _made.has(key):
				var new := mat(kind, low, high, .8 if kind == 1 else 1.0)
				if old.albedo_texture:
					new.set_shader_parameter("paint", old.albedo_texture)
				new.set_shader_parameter("colour", old.albedo_color)
				new.set_shader_parameter("wild", wild)
				new.set_shader_parameter("dyed", old.vertex_color_use_as_albedo)
				_made[key] = new
			m.mesh.surface_set_material(i, _made[key])
