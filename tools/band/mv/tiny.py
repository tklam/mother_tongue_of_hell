"""Draws one tiny picture: finds out whether Blender can draw on this machine. Used by film.sh."""
import bpy,sys,os
s=bpy.context.scene; s.render.engine="BLENDER_EEVEE"; s.render.resolution_x=s.render.resolution_y=32; s.eevee.taa_render_samples=1; s.render.filepath=sys.argv[-1]; bpy.ops.render.render(write_still=True)
