"""Sends the model in this .blend file to Mother Tongue of Hell.

In Blender:  Scripting tab > Open > this file > Run. The .blend's own name says whom it replaces.
Or:          blender -b my_file.blend -P to_game.py -- Player
See mods/README.md for the names."""
import bpy, os, sys

HEROES = ["Player", "Mage", "Rogue", "Barbarian", "Knight"]
DEMONS = ["imp", "hound", "bones", "dead_rogue", "wraith", "gazer", "witch", "dead_knight", "brute", "boss"]
MOVES = {"hero": ["idle", "cheer", "talk", "walk"], "demon": ["idle", "walk", "run", "attack", "hit", "death"]}
GAME = "Mother Tongue of Hell"

def folder():
    if os.environ.get("MTOH_MODELS"): return os.environ["MTOH_MODELS"]
    home = os.path.expanduser("~")
    if sys.platform == "win32": base = os.path.join(os.environ["APPDATA"], "Godot")
    elif sys.platform == "darwin": base = os.path.join(home, "Library", "Application Support", "Godot")
    else: base = os.path.join(os.environ.get("XDG_DATA_HOME", os.path.join(home, ".local", "share")), "godot")
    return os.path.join(base, "app_userdata", GAME, "models")

def say(lines, icon="INFO"):
    print("\n".join(lines))
    if not bpy.app.background:
        bpy.context.window_manager.popup_menu(lambda self, _: [self.layout.label(text=l) for l in lines], title=GAME, icon=icon)

def send():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    name = args[0] if args else os.path.splitext(os.path.basename(bpy.data.filepath))[0]
    if name not in HEROES + DEMONS:
        return say([f"'{name}' is nobody in the game. Name the .blend after one of:", ", ".join(HEROES), ", ".join(DEMONS)], "ERROR")
    if not any(o.type == "MESH" for o in bpy.context.scene.objects): return say(["There is no mesh in this scene."], "ERROR")
    if bpy.context.object and bpy.context.object.mode != "OBJECT": bpy.ops.object.mode_set(mode="OBJECT")
    out = folder(); os.makedirs(out, exist_ok=True); path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True, export_cameras=False, export_lights=False)
    lines = [f"{name} is in the game now ({os.path.getsize(path) // 1024} KB). Restart the game to see it."]
    if any(o.type == "ARMATURE" for o in bpy.context.scene.objects):
        have = [a.name.lower() for a in bpy.data.actions]
        none = [m for m in (["idle"] if name == "Player" else MOVES["hero" if name in HEROES else "demon"]) if not any(m in h for h in have)]
        if none: lines.append("No motion called " + ", ".join(none) + ": the game will stand still or use 'idle' instead.")
    tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
    if tris > 40000: lines.append(f"{tris} triangles is a lot for a phone. The game's own have up to 20000.")
    say(lines)

send()
