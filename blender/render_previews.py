# Renders a quick preview PNG of every GLB in assets/models (for checking the decor before uploading).
# Run: D:\blender.exe --background --factory-startup --python blender/render_previews.py -- <out_dir>
import math
import os
import sys

import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
MODELS = os.path.join(ROOT, "assets", "models")
out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else MODELS
os.makedirs(out_dir, exist_ok=True)

for name in sorted(f for f in os.listdir(MODELS) if f.endswith(".glb")):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, name))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            mn = Vector(map(min, mn, w))
            mx = Vector(map(max, mx, w))
    centre = (mn + mx) / 2
    size = max((mx - mn).length, 0.01)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x = 480
    scene.render.resolution_y = 360
    scene.render.film_transparent = False
    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    d = size * 1.25
    cam.location = centre + Vector((d * 0.75, -d * 0.85, d * 0.45))
    direction = centre - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out_dir, name.replace(".glb", ".png"))
    bpy.ops.render.render(write_still=True)
    print("RENDERED", name, "size", tuple(round(v, 2) for v in (mx - mn)))
