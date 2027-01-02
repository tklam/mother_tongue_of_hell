"""The drawn look that everybody in the films shares: two tones, a dark line round them, and the colour of the stage's lights. Used by the other scripts here, inside Blender."""
import bpy, math
import numpy as np
from mathutils import Vector, Matrix, Euler

def smooth(x): x = min(1, max(0, x)); return x * x * (3 - 2 * x)
def drawn(m, shade=(.42, .38, .56), tint=.55, lift=0.0, unlit=False):
    """Turns a material into flat light and shade. The shade falls where the lamps don't reach; their colour shows as a tint."""
    if not m or not m.use_nodes or m.get("drawn"): return
    m["drawn"] = 1; n, l = m.node_tree.nodes, m.node_tree.links
    for e in [q for q in n if q.type == "BSDF_PRINCIPLED" or unlit and q.type in ("EMISSION", "BACKGROUND")]:
        if e.type == "BSDF_PRINCIPLED" and e.inputs["Emission Strength"].default_value > .5: e.inputs["Emission Strength"].default_value = min(3, e.inputs["Emission Strength"].default_value); continue          # eyes that glow
        d, s, h, r, c, x, y = (n.new(f"ShaderNode{k}") for k in ("BsdfDiffuse", "ShaderToRGB", "SeparateColor", "ValToRGB", "CombineColor", "Mix", "Mix")); h.mode = c.mode = "HSV"; d.inputs[0].default_value = (1, 1, 1, 1)
        for q in (x, y): q.data_type = "RGBA"; q.blend_type = "MULTIPLY"; q.inputs[0].default_value = 1
        a, b = r.color_ramp.elements; a.position, a.color = .16, (*shade, 1); b.position, b.color = .22, (1, 1, 1, 1); k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = tint
        l.new(d.outputs[0], s.inputs[0]); l.new(s.outputs[0], h.inputs[0]); l.new(h.outputs[2], r.inputs[0]); l.new(h.outputs[0], c.inputs[0]); l.new(h.outputs[1], k.inputs[0]); l.new(k.outputs[0], c.inputs[1]); c.inputs[2].default_value = 1
        into = e.inputs["Base Color"] if e.type == "BSDF_PRINCIPLED" else e.inputs["Color"]
        if into.links: l.new(into.links[0].from_socket, x.inputs[6])
        else: x.inputs[6].default_value = into.default_value
        l.new(r.outputs[0], x.inputs[7]); l.new(x.outputs[2], y.inputs[6]); l.new(c.outputs[0], y.inputs[7]); [l.remove(q) for q in list(into.links)]
        if e.type != "BSDF_PRINCIPLED": l.new(y.outputs[2], into); continue
        into.default_value = (0, 0, 0, 1); l.new(y.outputs[2], e.inputs["Emission Color"]); e.inputs["Emission Strength"].default_value = 1 + lift; e.inputs["Specular IOR Level"].default_value = 0
_line = []
def shadowless(m):
    """The shell of an outline must not darken the surface just under it."""
    n, l = m.node_tree.nodes, m.node_tree.links; out = next(q for q in n if q.type == "OUTPUT_MATERIAL"); was = out.inputs[0].links[0].from_socket; x, p = n.new("ShaderNodeMixShader"), n.new("ShaderNodeLightPath"); l.new(p.outputs["Is Shadow Ray"], x.inputs[0]); l.new(was, x.inputs[1]); l.new(n.new("ShaderNodeBsdfTransparent").outputs[0], x.inputs[2]); l.new(x.outputs[0], out.inputs[0]); m.use_transparent_shadow = True
def outlined(o, thick=.004, colour=(.02, .01, .03), clear=False):
    """clear: where a picture is see-through, and on Mazat's hidden layers, there is no line."""
    if clear:
        none = bpy.data.materials.new("none"); none.use_nodes = True; n, l = none.node_tree.nodes, none.node_tree.links; n.clear(); l.new(n.new("ShaderNodeBsdfTransparent").outputs[0], n.new("ShaderNodeOutputMaterial").inputs[0]); lines = []
        for m in list(o.data.materials):
            if not m or m.name.startswith("Unused"): lines.append(none); continue
            c = flat("line", colour); c.use_backface_culling = True; lines.append(c); pics = [q for q in m.node_tree.nodes if q.type == "TEX_IMAGE" and q.outputs["Alpha"].links]
            if pics: n, l = c.node_tree.nodes, c.node_tree.links; out = next(q for q in n if q.type == "OUTPUT_MATERIAL"); e = n["Emission"]; i, x, g = n.new("ShaderNodeTexImage"), n.new("ShaderNodeMixShader"), n.new("ShaderNodeMath"); i.image = pics[0].image; g.operation = "GREATER_THAN"; g.inputs[1].default_value = .5; l.new(i.outputs["Alpha"], g.inputs[0]); l.new(g.outputs[0], x.inputs[0]); l.new(n.new("ShaderNodeBsdfTransparent").outputs[0], x.inputs[1]); l.new(e.outputs[0], x.inputs[2]); l.new(x.outputs[0], out.inputs[0])
        [shadowless(c) for c in lines if c is not none]; k = len(o.data.materials); [o.data.materials.append(c) for c in lines]; q = o.modifiers.new("line", "SOLIDIFY"); q.thickness = -thick; q.offset = -1; q.use_flip_normals = True; q.use_rim = False; q.material_offset = k; return
    if not _line: m = flat("line", colour); m.use_backface_culling = True; _line.append(m)
    n = len(o.data.materials); [o.data.materials.append(_line[0]) for _ in range(n)]; q = o.modifiers.new("line", "SOLIDIFY"); q.thickness = -thick; q.offset = -1; q.use_flip_normals = True; q.use_rim = False; q.material_offset = n
def flat(name, colour, strength=1.0, clear=0.0):
    """Shines by itself; clear: how much one sees through it, for beams of light."""
    m = bpy.data.materials.new(name); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); e, o = n.new("ShaderNodeEmission"), n.new("ShaderNodeOutputMaterial"); e.inputs[0].default_value = (*colour, 1); e.inputs[1].default_value = strength
    if clear: a = n.new("ShaderNodeAddShader"); l.new(e.outputs[0], a.inputs[0]); l.new(n.new("ShaderNodeBsdfTransparent").outputs[0], a.inputs[1]); l.new(a.outputs[0], o.inputs[0]); m.surface_render_method = "BLENDED"
    else: l.new(e.outputs[0], o.inputs[0])
    return m
def beam(name, colour, far=6):
    """Light in the haze: strong at the lamp, gone before the floor, and soft at its sides. Returns the material and the knob for its strength."""
    m = flat(name, colour, 1, clear=1); n, l = m.node_tree.nodes, m.node_tree.links; e = n["Emission"]; g, s, f, w, a, b, c = (n.new(f"ShaderNode{k}") for k in ("TexCoord", "SeparateXYZ", "MapRange", "LayerWeight", "Math", "Math", "Math")); l.new(g.outputs["Object"], s.inputs[0]); l.new(s.outputs[2], f.inputs[0])
    f.inputs[1].default_value, f.inputs[2].default_value, f.inputs[3].default_value, f.inputs[4].default_value = -far / 2 + .4, far / 2, 0, 1; w.inputs[0].default_value = .5; a.operation = "SUBTRACT"; a.inputs[0].default_value = 1; l.new(w.outputs["Facing"], a.inputs[1]); b.operation = "POWER"; l.new(a.outputs[0], b.inputs[0]); b.inputs[1].default_value = 2.2
    c.operation = "MULTIPLY"; l.new(f.outputs[0], c.inputs[0]); l.new(b.outputs[0], c.inputs[1]); k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; l.new(c.outputs[0], k.inputs[0]); k.inputs[1].default_value = .1; l.new(k.outputs[0], e.inputs[1]); return m, k.inputs[1]
def paint(name, colour, rough=.6, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*colour, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal; return m
def put(o, m): o.data.materials.append(m); return o
def box(at, size, m, turn=0, bevel=0): bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=(0, 0, turn)); o = bpy.context.object; o.scale = size; bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); bevel and setattr(o.modifiers.new("b", "BEVEL"), "width", bevel); return put(o, m)
def rod(a, b, r, m, sides=12): a, b = Vector(a), Vector(b); bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=(b - a).length, vertices=sides, location=(a + b) / 2, rotation=(b - a).to_track_quat("Z", "Y").to_euler()); bpy.ops.object.shade_smooth(); return put(bpy.context.object, m)
def ball(at, r, m): bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=at, segments=24, ring_count=12); bpy.ops.object.shade_smooth(); return put(bpy.context.object, m)
