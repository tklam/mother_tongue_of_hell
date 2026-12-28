"""Trims the KayKit characters to the few animations the game uses and puts weapons in their hands.
Run: blender -b --factory-startup -P tools/make_skeletons.py -- <unpacked skeleton pack or adventurers pack>"""
import bpy, os, sys, glob
SRC = sys.argv[sys.argv.index("--") + 1]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "demons")
KEEP = {"Idle_Combat": "idle", "Walking_D_Skeletons": "walk", "Running_A": "run", "1H_Melee_Attack_Chop": "attack", "Hit_A": "hit", "Death_C_Skeletons": "death"}
find = lambda n: glob.glob(f"{SRC}/**/{n}", recursive=True)[0]
HEROES = not glob.glob(f"{SRC}/**/Skeleton_Minion.glb", recursive=True)
if HEROES:
    OUT = OUT.replace("demons", "heroes"); os.makedirs(OUT, exist_ok=True)
    KEEP = {"Idle": "idle", "Cheer": "cheer", "Interact": "talk"}
CAST = [(n, n, None, None) for n in ("Barbarian", "Knight", "Mage", "Rogue")] if HEROES else (("bones", "Minion", "Blade", None), ("knight", "Warrior", "Axe", "Shield_Large_A"), ("witch", "Mage", "Staff", None), ("rogue", "Rogue", "Blade", "Blade"))
for name, src, right, left in CAST:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=find(f"{src}.glb" if HEROES else f"Skeleton_{src}.glb"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    if rig.animation_data:
        rig.animation_data.action = None
        for t in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(t)
    for a in list(bpy.data.actions):
        base = a.name.split("_Rig")[0]
        if a.name in KEEP or base in KEEP: a.name = KEEP.get(a.name) or KEEP[base]; a.use_fake_user = True
        else: bpy.data.actions.remove(a)
    for item, side in ((right, "r"), (left, "l")):
        if not item: continue
        slot = next((b.name for b in rig.data.bones if b.name.lower() in (f"handslot.{side}", f"handslot_{side}")), None)
        if not slot: print("no slot", side, [b.name for b in rig.data.bones]); continue
        old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=find(f"Skeleton_{item}.gltf"))
        for o in set(bpy.data.objects) - old:
            if o.type == "MESH" and o.parent is None:
                o.parent = rig; o.parent_type = "BONE"; o.parent_bone = slot
                o.matrix_parent_inverse.identity(); o.location = (0, -rig.data.bones[slot].length, 0)
    for i in bpy.data.images:
        if i.size[0] > 512: i.scale(512, 512)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", export_animation_mode="ACTIONS", export_force_sampling=True)
    print("SKELETON", name, sorted(a.name for a in bpy.data.actions), os.path.getsize(f"{OUT}/{name}.glb") // 1024, "KB")
