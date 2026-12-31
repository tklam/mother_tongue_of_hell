class_name Complexion
## Gives the game's own people their surfaces: half drawn, half real (shaders/person.gdshader).
## Players' own models keep theirs.

const DRAWN := .5                  # 0 all real, 1 all drawn
const SKIN := ["face_skin", "body_skin"]
const HAIR := ["hair_hair", "hairback", "whiskers"]
const EYE := ["eyewhite", "eyeiris"]
## Lashes and glints are see-through, metal and paper are not cloth: they stay as they are.
const CLOTH := ["tops", "bottoms", "onepiece", "outerwear", "shoes", "innertop", "innerbottom", "badge", "worn"]

static var _made := {}             # the material in the file -> the one worn instead

static func give(model: Node) -> void:
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as BaseMaterial3D
			var new := of(old)
			if new:
				m.set_surface_override_material(i, new)

static func of(old: BaseMaterial3D) -> ShaderMaterial:
	if old == null:
		return null
	if not _made.has(old):
		var name := old.resource_name.get_slice(".", 0)
		var kind := ""
		for k in {"skin": SKIN, "hair": HAIR, "eye": EYE, "cloth": CLOTH}:
			if name in {"skin": SKIN, "hair": HAIR, "eye": EYE, "cloth": CLOTH}[k]:
				kind = k
		if name.begins_with("cloth_") or name.begins_with("print_"):
			kind = "cloth"             # sewn by tools/uniforms.py
		if kind == "" or old.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			_made[old] = null
		else:
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/person.gdshader")
			if old.albedo_texture:
				s.set_shader_parameter("picture", old.albedo_texture)
			s.set_shader_parameter("tint", old.albedo_color)
			s.set_shader_parameter("drawn", DRAWN)
			s.set_shader_parameter(kind, 1.0)
			s.set_shader_parameter("cut", float(old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED))
			_made[old] = s
	return _made[old]
