"""Saves the scene that was just exported as mods/blend/<name>.blend, for players to start from."""
import bpy, os, subprocess, tempfile

def keep(name):
    out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "mods", "blend"); os.makedirs(out, exist_ok=True)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    for i in bpy.data.images:
        if i.packed_file is None and i.source in ("FILE", "GENERATED") and i.has_data: i.pack()
    for i in bpy.data.images:                       # no folder names of this computer in the file
        i.filepath_raw = "//" + os.path.basename(i.filepath_raw or i.name)
        for p in i.packed_files: p.filepath = i.filepath_raw
    for t in list(bpy.data.texts): bpy.data.texts.remove(t)
    bpy.context.scene.render.filepath = "//"
    d = tempfile.mkdtemp(prefix="blend_")           # a .blend remembers where it was saved
    f = os.path.join(d, name + ".blend"); bpy.ops.wm.save_as_mainfile(filepath=f, compress=False, copy=True)
    clean(f, os.path.join(out, name + ".blend")); os.remove(f); os.rmdir(d)

def clean(path, out):
    """The file browser inside a .blend remembers the home folder: blanked, at the same length."""
    data = open(path, "rb").read(); home = os.path.expanduser("~").encode()
    data = data.replace(home, b"/" + b"\0" * (len(home) - 1))
    subprocess.run(["zstd", "-q", "-f", "-15", "-o", out], input=data, check=True)
