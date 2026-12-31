"""Render the README portraits of the demons: blender -b -P tools/render_roster.py [-- name ...]
The students, with the surfaces they have in the game: tools/render_students.gd"""
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'docs' / 'roster'
HEROES = {'Player', 'Mage', 'Rogue', 'Barbarian', 'Knight'}


def render(path):
    bpy.ops.wm.open_mainfile(filepath=str(path))
    scene = bpy.context.scene
    for obj in scene.objects:
        if obj.type == 'ARMATURE' and 'idle' in bpy.data.actions:
            anim = obj.animation_data_create()
            anim.use_nla = False
            anim.action = bpy.data.actions['idle']
    scene.frame_set(1)
    graph = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in scene.objects:
        if obj.type == 'MESH' and not obj.hide_render:
            mesh = obj.evaluated_get(graph)
            points.extend(mesh.matrix_world @ v.co for v in mesh.data.vertices)

    view = Vector((0.46, -1, 0.18)).normalized()
    rotation = (-view).to_track_quat('-Z', 'Y')
    right, up = (rotation @ Vector(v) for v in [(1, 0, 0), (0, 1, 0)])
    xmin, xmax = min(p.dot(right) for p in points), max(p.dot(right) for p in points)
    ymin, ymax = min(p.dot(up) for p in points), max(p.dot(up) for p in points)
    height = ymax - ymin
    scale = max(height, xmax - xmin) * 1.12
    target = right * ((xmin + xmax) / 2) + up * ((ymin + ymax) / 2)
    bpy.ops.object.camera_add(location=target + view * height * 3)
    camera = bpy.context.object
    camera.rotation_euler = rotation.to_euler()
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = scale
    scene.camera = camera

    for offset, power, colour in [((-1, -2, 2), 175, (1, .9, .8)),
                                  ((1, -1, .5), 60, (.73, .85, 1)),
                                  ((1, 1, 1), 150, (.8, .88, 1))]:
        pos = Vector(offset) * height
        bpy.ops.object.light_add(type='AREA', location=target + pos)
        lamp = bpy.context.object
        lamp.rotation_euler = (-pos).to_track_quat('-Z', 'Y').to_euler()
        lamp.data.energy = power * height ** 2
        lamp.data.shape = 'DISK'
        lamp.data.size = height
        lamp.data.color = colour

    scene.world = bpy.data.worlds.new('Studio')
    scene.world.color = (.09, .11, .15)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 384
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.film_transparent = False
    scene.render.filepath = str(OUT / (path.stem.lower() + '.png'))
    bpy.ops.render.render(write_still=True)


OUT.mkdir(parents=True, exist_ok=True)
for path in sorted((ROOT / 'mods' / 'blend').glob('*.blend')):
    if path.stem in HEROES:
        continue
    if '--' not in sys.argv or path.stem in sys.argv[sys.argv.index('--') + 1:]:
        render(path)
