# Renders the 5 Robux cash-pack icons (original art): stack -> bundle -> pile -> money bag -> treasure chest.
# Run: D:\blender.exe --background --factory-startup --python blender/cash_pack_icons.py
# Output: assets/ui/cash_packs/cash_pack_<1..5>.png  (512x512, transparent, cartoon outline)
import math
import os
import random

import bpy
from mathutils import Vector

OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui", "cash_packs"))
os.makedirs(OUT, exist_ok=True)


def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


_m = {}


def mat(name, rgb, metal=0.0, rough=0.45, emit=0.0):
    if name in _m:
        return _m[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    col = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    b.inputs["Base Color"].default_value = col
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = emit
    _m[name] = m
    return m


def obj_add(o, m):
    o.data.materials.append(m)
    return o


def box(loc, size, m, rot=(0, 0, 0), bevel=0.04):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = 3
    return obj_add(o, m)


def cyl(loc, r, d, m, rot=(0, 0, 0), verts=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=loc, rotation=rot)
    o = bpy.context.active_object
    md = o.modifiers.new("b", "BEVEL")
    md.width = min(0.03, d * 0.3)
    md.segments = 2
    for p in o.data.polygons:
        p.use_smooth = True
    return obj_add(o, m)


BILL = (70, 200, 90)
BILL_DARK = (40, 150, 65)
BAND = (255, 215, 60)
GOLD = (255, 196, 40)


def bill_stack(loc, layers=6, rot_z=0.0, band=True):
    """A stack of bills (bills are 1.6 x 0.75 x 0.04)."""
    x, y, z = loc
    for i in range(layers):
        jitter = random.uniform(-0.03, 0.03)
        box((x + jitter, y + random.uniform(-0.02, 0.02), z + 0.045 * i + 0.02), (1.6, 0.75, 0.04),
            mat("Bill" if i % 2 else "BillDark", BILL if i % 2 else BILL_DARK, rough=0.6),
            rot=(0, 0, rot_z + random.uniform(-0.04, 0.04)), bevel=0.012)
    h = 0.045 * layers
    if band:
        box((x, y, z + h / 2), (0.32, 0.78, h + 0.02), mat("Band", BAND, rough=0.4), rot=(0, 0, rot_z), bevel=0.01)
    # top bill "$" disc
    cyl((x + math.cos(rot_z) * 0.5, y + math.sin(rot_z) * 0.5, z + h + 0.005), 0.16, 0.01,
        mat("BillMark", (230, 255, 230), rough=0.5), verts=24)
    return h


def coin(loc, tilt=0.0):
    c = cyl(loc, 0.32, 0.09, mat("Gold", GOLD, metal=1.0, rough=0.25), rot=(tilt, random.uniform(-0.3, 0.3), 0))
    cyl((loc[0], loc[1], loc[2] + 0.05), 0.22, 0.01, mat("GoldInner", (255, 225, 90), metal=1.0, rough=0.3),
        rot=(tilt, 0, 0))
    return c


def money_bag(loc, scale=1.0):
    x, y, z = loc
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=18, location=(x, y, z + 0.95 * scale))
    o = bpy.context.active_object
    o.scale = (1.05 * scale, 1.0 * scale, 1.0 * scale)
    for p in o.data.polygons:
        p.use_smooth = True
    obj_add(o, mat("Sack", (205, 160, 95), rough=0.85))
    cyl((x, y, z + 1.95 * scale), 0.32 * scale, 0.35 * scale, mat("Sack", (205, 160, 95)))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.36 * scale, minor_radius=0.07 * scale,
                                     location=(x, y, z + 1.85 * scale))
    obj_add(bpy.context.active_object, mat("Rope", (150, 90, 40), rough=0.8))
    # "$" badge on the front (-Y faces camera)
    cyl((x, y - 1.0 * scale, z + 0.95 * scale), 0.38 * scale, 0.06, mat("Gold", GOLD, metal=1.0, rough=0.25),
        rot=(math.radians(90), 0, 0))
    box((x, y - 1.05 * scale, z + 0.95 * scale), (0.09 * scale, 0.04, 0.5 * scale), mat("Ink", (40, 30, 20)), bevel=0)
    box((x, y - 1.05 * scale, z + 1.05 * scale), (0.3 * scale, 0.04, 0.07 * scale), mat("Ink", (40, 30, 20)), bevel=0)
    box((x, y - 1.05 * scale, z + 0.85 * scale), (0.3 * scale, 0.04, 0.07 * scale), mat("Ink", (40, 30, 20)), bevel=0)


def chest(loc):
    x, y, z = loc
    wood = mat("Wood", (150, 85, 45), rough=0.7)
    trim = mat("Gold", GOLD, metal=1.0, rough=0.25)
    box((x, y, z + 0.55), (2.6, 1.6, 1.1), wood, bevel=0.06)
    for sx in (-1.15, 1.15):
        box((x + sx, y, z + 0.55), (0.18, 1.66, 1.14), trim, bevel=0.03)
    box((x, y - 0.81, z + 0.75), (0.4, 0.06, 0.45), trim, bevel=0.03)  # lock plate
    # open lid tilted back
    lid = box((x, y + 0.75, z + 1.55), (2.6, 0.18, 1.5), wood, rot=(math.radians(-18), 0, 0), bevel=0.05)
    # glow + overflowing treasure
    box((x, y, z + 1.08), (2.4, 1.4, 0.05), mat("Glow", (255, 230, 120), emit=6.0), bevel=0)
    for i in range(7):
        bill_stack((x + random.uniform(-0.8, 0.8), y + random.uniform(-0.35, 0.35), z + 1.1 + random.uniform(0, 0.25)),
                   layers=random.randint(4, 7), rot_z=random.uniform(-0.6, 0.6))
    for i in range(10):
        coin((x + random.uniform(-1.1, 1.1), y - 0.4 + random.uniform(-0.5, 0.3), z + 1.2 + random.uniform(0, 0.5)),
             tilt=random.uniform(0, 1.2))
    for i in range(5):
        coin((x + random.uniform(-1.6, 1.6), y - 1.2 + random.uniform(-0.4, 0.3), z + 0.05), tilt=random.uniform(0, 0.3))


def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _m.clear()
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.render.film_transparent = True
    sc.render.use_freestyle = True
    ls = sc.view_layers[0].freestyle_settings.linesets
    if len(ls) == 0:
        sc.view_layers[0].freestyle_settings.linesets.new("Outline")
    lineset = sc.view_layers[0].freestyle_settings.linesets[0]
    if lineset.linestyle is None:
        lineset.linestyle = bpy.data.linestyles.new("Ink")
    lineset.linestyle.color = (0.02, 0.015, 0.05)
    lineset.linestyle.thickness = 5.0
    lineset.select_by_visibility = True
    lineset.select_silhouette = True
    lineset.select_border = True
    lineset.select_crease = False
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.9, 0.9, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sc.world = world
    for loc, energy in (((4, -6, 8), 900), ((-6, -3, 4), 350), ((0, 6, 6), 400)):
        bpy.ops.object.light_add(type="AREA", location=loc)
        L = bpy.context.active_object
        L.data.energy = energy
        L.data.size = 6
        L.rotation_euler = (Vector((0, 0, 0.8)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()


def frame_camera():
    sc = bpy.context.scene
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in sc.objects:
        if o.type == "MESH":
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                mn = Vector(map(min, mn, w))
                mx = Vector(map(max, mx, w))
    centre = (mn + mx) / 2
    size = (mx - mn).length
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = size * 0.95
    d = Vector((0.55, -1.0, 0.75)).normalized() * size * 2
    cam.location = centre + d
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam


def render(n):
    frame_camera()
    sc = bpy.context.scene
    sc.render.filepath = os.path.join(OUT, f"cash_pack_{n}.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", sc.render.filepath)


random.seed(7)
# 1: one small stack + a coin
setup_scene(); bill_stack((0, 0, 0), layers=5); coin((1.0, -0.4, 0.05), tilt=0.15); render(1)
# 2: bundle of three banded stacks
setup_scene()
bill_stack((-0.5, 0.2, 0), 7, 0.15); bill_stack((0.55, -0.15, 0), 6, -0.2); bill_stack((0.05, 0.05, 0.33), 6, 0.05)
coin((1.3, -0.7, 0.05)); coin((-1.2, -0.6, 0.05), 0.4); render(2)
# 3: pile of stacks and coins
setup_scene()
for (px, py, pz, rz) in [(-0.9, 0.3, 0, 0.2), (0.8, 0.2, 0, -0.3), (0, -0.4, 0, 0.0), (-0.3, 0.1, 0.3, 0.5), (0.4, -0.1, 0.32, -0.1), (0.05, 0.0, 0.62, 0.3)]:
    bill_stack((px, py, pz), random.randint(5, 7), rz)
for i in range(8):
    coin((random.uniform(-1.6, 1.6), random.uniform(-1.1, -0.3), 0.05), random.uniform(0, 0.5))
render(3)
# 4: money bag with stacks and coins
setup_scene(); money_bag((0, 0.2, 0), 1.0)
bill_stack((-1.3, -0.6, 0), 6, 0.4); bill_stack((1.35, -0.5, 0), 7, -0.3)
for i in range(6):
    coin((random.uniform(-1.4, 1.4), random.uniform(-1.4, -0.9), 0.05), random.uniform(0, 0.4))
render(4)
# 5: treasure chest overflowing
setup_scene(); chest((0, 0, 0)); render(5)
print("DONE")
