class_name Surface
extends RefCounted
## Real-looking surfaces (shaders/surface.gdshader) for the land, buildings and things in the city.

enum { ASPHALT, GRASS, DIRT, SNOW, ROCK, BRICK, CONCRETE, TILES, PLANKS, BARK }
const COUNT := 10
const GROUND := {"graveyard": [GRASS, DIRT], "forest": [GRASS, DIRT], "outpost": [DIRT, CONCRETE], "snow": [SNOW, DIRT], "desert": [DIRT, ROCK], "hell": [ROCK, DIRT]}

static var _pattern: Texture2DArray
static var _made := {}
static var _open: Shader
static var _wet := 0.0
static var _sky := [Color.BLACK, Color.BLACK]     # above, and at the horizon

static func pattern() -> Texture2DArray:
	if _pattern == null:
		var all: Image = load("res://assets/surfaces.png").get_image()
		if all.is_compressed():
			all.decompress()
		all.clear_mipmaps()
		all.convert(Image.FORMAT_L8)
		var side := all.get_width()
		var layers: Array[Image] = []
		for i in COUNT:
			var one := all.get_region(Rect2i(0, i * side, side, side))
			one.generate_mipmaps()
			layers.append(one)
		_pattern = Texture2DArray.new()
		_pattern.create_from_images(layers)
	return _pattern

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
