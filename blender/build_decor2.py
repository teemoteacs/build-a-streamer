# Second decor batch for Influencer Battle (original low-poly designs): a detailed daily gift box and city props.
# Run headless:  D:\blender.exe --background --factory-startup --python blender/build_decor2.py
# Output: assets/models/<Name>.glb
#
# Every mesh's DATA name is "<Model>__<Colour>__<n>". Roblox's Import 3D names parts after the mesh data and drops
# material colours, so CityDecor re-colours each part from the <Colour> key (CityDecor.PALETTE) automatically.
import math
import os

import bpy

OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models"))
os.makedirs(OUT, exist_ok=True)

PALETTE = {  # sRGB, mirrored in CityDecor.PALETTE
    "Purple": (150, 70, 255), "PurpleDark": (105, 40, 200), "Gold": (255, 205, 50), "Pink": (255, 90, 190),
    "White": (245, 245, 255), "Dark": (40, 42, 60), "Metal": (120, 125, 140), "Glass": (150, 220, 255),
    "Red": (235, 55, 70), "Green": (60, 210, 110), "Blue": (60, 150, 255), "Yellow": (255, 220, 60),
    "Wood": (140, 90, 55), "Leaf": (80, 200, 95), "LeafDark": (45, 150, 80), "Tire": (30, 30, 36),
    "Bulb": (255, 245, 200), "Orange": (255, 150, 40), "Cyan": (60, 220, 255),
}

state = {"model": "", "n": 0}


def lin(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(key):
    m = bpy.data.materials.get(key)
    if m:
        return m
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    r, g, b = PALETTE[key]
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (lin(r), lin(g), lin(b), 1)
    return m


def finish(o, key, smooth=False, bevel=0.0):
    state["n"] += 1
    o.data.name = f"{state['model']}__{key}__{state['n']}"
    o.name = o.data.name
    o.data.materials.clear()
    o.data.materials.append(material(key))
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    if bevel:
        md = o.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = 2
    return o


def box(loc, size, key, rot=(0, 0, 0), bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, key, bevel=bevel)


def cyl(loc, r, d, key, rot=(0, 0, 0), verts=20, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=loc, rotation=rot)
    return finish(bpy.context.active_object, key, smooth=True, bevel=bevel)


def sphere(loc, scale, key, segs=16, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    return finish(o, key, smooth=True)


def torus(loc, R, r, key, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=24, minor_segments=8)
    return finish(bpy.context.active_object, key, smooth=True)


def start(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    state["model"], state["n"] = name, 0


def export(name):
    for o in bpy.context.scene.objects:
        o.select_set(True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True)
    deps = bpy.context.evaluated_depsgraph_get()
    tris = 0
    for o in bpy.context.scene.objects:
        me = o.evaluated_get(deps).to_mesh()
        tris += sum(len(p.vertices) - 2 for p in me.polygons)
        o.evaluated_get(deps).to_mesh_clear()
    print(f"EXPORTED {name}: {len(bpy.context.scene.objects)} parts, {tris} tris")


# ------------------------------------------------------------------ Daily gift: body, lid, ribbons, bow, dots, tag
def gift():
    start("DailyGift")
    box((0, 0, 1.0), (2.0, 2.0, 2.0), "Purple", bevel=0.08)
    box((0, 0, 2.12), (2.25, 2.25, 0.45), "PurpleDark", bevel=0.08)  # lid overhang
    for rot in (0, 90):
        box((0, 0, 1.15), (2.06, 0.42, 2.34), "Gold", rot=(0, 0, math.radians(rot)), bevel=0.03)  # ribbon bands
        box((0, 0, 2.12), (2.3, 0.44, 0.5), "Gold", rot=(0, 0, math.radians(rot)), bevel=0.03)
    # polka dots on the four sides
    for side in range(4):
        a = side * math.pi / 2
        nx, ny = math.cos(a), math.sin(a)
        tx, ty = -ny, nx
        for (u, v) in ((-0.62, 0.45), (0.62, 1.45), (-0.62, 1.5), (0.62, 0.5)):
            cyl((nx * 1.01 + tx * u, ny * 1.01 + ty * u, v), 0.17, 0.04, "Pink",
                rot=(math.radians(90), 0, a + math.pi / 2), verts=16)
    # bow: two loops, knot, two tails
    for s in (-1, 1):
        torus((s * 0.42, 0, 2.62), 0.38, 0.12, "Gold", rot=(math.radians(90), math.radians(s * 25), 0))
        box((s * 0.35, -0.28, 2.38), (0.22, 0.6, 0.08), "Gold", rot=(math.radians(-35), 0, math.radians(s * 25)))
    sphere((0, 0, 2.48), (0.2, 0.2, 0.18), "Gold")
    # star sparkle on top
    cyl((0, 0, 3.15), 0.22, 0.08, "Yellow", rot=(math.radians(90), 0, 0), verts=5)
    export("DailyGift")


# ------------------------------------------------------------------ street props
def street_lamp():
    start("StreetLamp")
    cyl((0, 0, 0.1), 0.35, 0.2, "Dark", verts=12)
    cyl((0, 0, 2.6), 0.09, 5.0, "Dark", verts=10)
    box((0.55, 0, 5.05), (1.2, 0.12, 0.12), "Dark", bevel=0.02)
    box((1.05, 0, 4.9), (0.5, 0.36, 0.22), "Dark", bevel=0.04)
    box((1.05, 0, 4.76), (0.4, 0.28, 0.06), "Bulb", bevel=0)
    export("StreetLamp")


def traffic_light():
    start("TrafficLight")
    cyl((0, 0, 1.8), 0.08, 3.6, "Dark", verts=10)
    box((0, 0, 3.7), (0.5, 0.42, 1.3), "Dark", bevel=0.05)
    for z, key in ((4.1, "Red"), (3.7, "Yellow"), (3.3, "Green")):
        cyl((0, -0.22, z), 0.13, 0.05, key, rot=(math.radians(90), 0, 0), verts=12)
    export("TrafficLight")


def bus():
    start("CityBus")
    box((0, 0, 1.15), (5.6, 1.9, 1.7), "Yellow", bevel=0.12)
    box((0, 0, 1.55), (5.65, 1.95, 0.6), "Glass", bevel=0.05)
    box((2.83, 0, 1.0), (0.05, 1.5, 0.3), "Bulb", bevel=0)
    box((0, 0, 0.6), (5.65, 1.95, 0.18), "Dark", bevel=0.03)
    for x in (-1.9, 1.9):
        for y in (-0.95, 0.95):
            cyl((x, y, 0.42), 0.42, 0.3, "Tire", rot=(math.radians(90), 0, 0), verts=16)
    export("CityBus")


def taxi():
    start("Taxi")
    box((0, 0, 0.7), (3.4, 1.6, 0.7), "Yellow", bevel=0.12)
    box((-0.2, 0, 1.25), (1.8, 1.45, 0.6), "Glass", bevel=0.1)
    box((-0.2, 0, 1.62), (0.6, 0.35, 0.18), "White", bevel=0.03)
    for x in (-1.1, 1.1):
        for y in (-0.8, 0.8):
            cyl((x, y, 0.34), 0.34, 0.25, "Tire", rot=(math.radians(90), 0, 0), verts=14)
    box((1.71, 0, 0.75), (0.05, 1.2, 0.18), "Bulb", bevel=0)
    export("Taxi")


def bench():
    start("Bench")
    for x in (-0.9, 0.9):
        box((x, 0, 0.3), (0.1, 0.6, 0.6), "Dark", bevel=0.02)
    for k in range(3):
        box((0, -0.18 + k * 0.18, 0.62), (2.2, 0.14, 0.06), "Wood", bevel=0.02)
    for k in range(2):
        box((0, 0.32, 0.85 + k * 0.2), (2.2, 0.05, 0.14), "Wood", bevel=0.02)
    export("Bench")


def round_tree():
    start("RoundTree")
    cyl((0, 0, 1.1), 0.22, 2.2, "Wood", verts=10)
    sphere((0, 0, 2.9), (1.25, 1.25, 1.15), "Leaf")
    sphere((0.7, 0.3, 2.55), (0.75, 0.75, 0.7), "LeafDark")
    sphere((-0.6, -0.35, 2.6), (0.8, 0.8, 0.72), "LeafDark")
    sphere((0.1, -0.2, 3.65), (0.7, 0.7, 0.6), "Leaf")
    export("RoundTree")


def rooftop_ac():
    start("RooftopAC")
    box((0, 0, 0.6), (2.2, 1.6, 1.2), "Metal", bevel=0.06)
    cyl((0.45, 0, 1.22), 0.55, 0.06, "Dark", verts=20)
    for k in range(4):
        box((0.45, 0, 1.26), (1.0, 0.08, 0.03), "Metal", rot=(0, 0, math.radians(k * 45)), bevel=0)
    for k in range(5):
        box((-1.11, -0.55 + k * 0.27, 0.6), (0.03, 0.12, 0.9), "Dark", bevel=0)
    cyl((-0.6, 0.9, 0.3), 0.1, 0.6, "Metal", rot=(math.radians(90), 0, 0), verts=8)
    export("RooftopAC")


def antenna_mast():
    start("AntennaMast")
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        cyl((math.cos(a) * 0.35, math.sin(a) * 0.35, 3.0), 0.05, 6.0, "White", verts=6)
    for z in (1.0, 2.5, 4.0, 5.5):
        for rot in (0, 90):
            box((0, 0, z), (0.72, 0.05, 0.05), "White", rot=(0, 0, math.radians(rot)), bevel=0)
    cyl((0, 0, 7.0), 0.04, 2.0, "Metal", verts=6)
    sphere((0, 0, 8.05), (0.14, 0.14, 0.14), "Red")
    cyl((0.0, 0.42, 4.6), 0.35, 0.12, "White", rot=(math.radians(70), 0, 0), verts=16)  # dish
    export("AntennaMast")


def neon_sign():
    start("NeonHeartSign")
    box((0, 0, 1.5), (0.2, 3.0, 2.2), "Dark", bevel=0.05)
    # heart outline + play triangle in neon tubes (front faces -X)
    for s in (-1, 1):
        torus((-0.13, s * 0.42, 1.75), 0.42, 0.06, "Pink", rot=(0, math.radians(90), 0))
    box((-0.13, 0, 1.2), (0.08, 0.95, 0.1), "Pink", rot=(math.radians(45), 0, 0), bevel=0)
    box((-0.13, 0, 1.2), (0.08, 0.95, 0.1), "Pink", rot=(math.radians(-45), 0, 0), bevel=0)
    cyl((-0.14, 0, 1.6), 0.28, 0.06, "Cyan", rot=(0, math.radians(90), 0), verts=3)
    for y in (-1.2, 1.2):
        cyl((0.3, y, 0.3), 0.06, 1.4, "Metal", rot=(0, math.radians(30), 0), verts=6)
    export("NeonHeartSign")


gift()
street_lamp()
traffic_light()
bus()
taxi()
bench()
round_tree()
rooftop_ac()
antenna_mast()
neon_sign()
print("DONE")
