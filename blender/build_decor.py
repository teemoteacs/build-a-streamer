# Builds the lobby background decorations for Influencer Battle and exports each one as a GLB.
# Run headless:  D:\blender.exe --background --factory-startup --python blender/build_decor.py
# Output: assets/models/<Name>.glb (and assets/models/decor.blend for later edits).
# Original low-poly designs, flat colours only (no textures), sized in metres (1 stud ≈ 0.28 m).

import math
import os

import bpy
import bmesh

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models")
OUT = os.path.abspath(OUT)
os.makedirs(OUT, exist_ok=True)


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


_mats = {}


def mat(name, rgb, emissive=0.0, metallic=0.0, rough=0.5):
    key = name
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    lin = tuple(srgb_to_linear(v / 255) for v in rgb) + (1.0,)
    bsdf.inputs["Base Color"].default_value = lin
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emissive > 0:
        bsdf.inputs["Emission Color"].default_value = lin
        bsdf.inputs["Emission Strength"].default_value = emissive
    _mats[key] = m
    return m


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for block in (bpy.data.meshes, bpy.data.materials):
        for b in list(block):
            if b.users == 0:
                block.remove(b)
    _mats.clear()


def assign(obj, m):
    obj.data.materials.clear()
    obj.data.materials.append(m)


def shade(obj, smooth=True):
    for p in obj.data.polygons:
        p.use_smooth = smooth


def uv_sphere(name, loc, scale, m, segs=24, rings=14, smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    assign(o, m)
    shade(o, smooth)
    return o


def cyl(name, loc, radius, depth, m, verts=20, rot=(0, 0, 0), smooth=True):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    assign(o, m)
    shade(o, smooth)
    return o


def cone(name, loc, r1, r2, depth, m, verts=20, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    assign(o, m)
    shade(o, True)
    return o


def box(name, loc, size, m, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    assign(o, m)
    if bevel > 0:
        bpy.ops.object.transform_apply(scale=True)
        mod = o.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return o


def torus(name, loc, major, minor, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=loc, rotation=rot,
                                     major_segments=28, minor_segments=10)
    o = bpy.context.active_object
    o.name = name
    assign(o, m)
    shade(o, True)
    return o


def export(name):
    # Apply modifiers + transforms on everything, then write one GLB containing all scene meshes.
    for o in bpy.context.scene.objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = bpy.context.scene.objects[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_apply=True,
                              export_yup=True, export_materials="EXPORT")
    tris = 0
    deps = bpy.context.evaluated_depsgraph_get()
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            me = o.evaluated_get(deps).to_mesh()
            tris += sum(len(p.vertices) - 2 for p in me.polygons)
            o.evaluated_get(deps).to_mesh_clear()
    print(f"EXPORTED {name}: {len(bpy.context.scene.objects)} objects, {tris} tris -> {path}")


# ------------------------------------------------------------------------------------------------ Blimp
def blimp():
    clear()
    white = mat("BlimpHull", (245, 245, 255), rough=0.35)
    purple = mat("BlimpStripe", (130, 60, 230), rough=0.4)
    yellow = mat("BlimpFin", (255, 205, 40), rough=0.4)
    dark = mat("Gondola", (40, 42, 60), rough=0.6)
    glow = mat("Windows", (120, 230, 255), emissive=2.0)
    # hull along +X (front at +X)
    uv_sphere("Hull", (0, 0, 0), (9.0, 2.6, 2.6), white, segs=32, rings=18)
    torus("StripeFront", (4.5, 0, 0), 2.2, 0.18, purple, rot=(0, math.radians(90), 0))
    torus("StripeBack", (-4.5, 0, 0), 2.2, 0.18, purple, rot=(0, math.radians(90), 0))
    # nose cap (asymmetric feature: front at +X)
    uv_sphere("Nose", (8.7, 0, 0), (0.6, 0.9, 0.9), yellow, segs=16, rings=10)
    # tail fins (+ shape) at -X
    for i, (ry, rz) in enumerate([(0, 0), (0, 90), (0, 180), (0, 270)]):
        f = box(f"Fin{i}", (0, 0, 0), (2.4, 0.18, 1.6), yellow)
        f.location = (-7.6, 0, 0)
        f.rotation_euler = (math.radians(rz), 0, 0)
        # push fin outward from the hull axis
        f.location = (-7.6, -math.sin(math.radians(rz)) * 1.6, math.cos(math.radians(rz)) * 1.6)
    # gondola under the middle
    box("Gondola", (0.6, 0, -2.75), (3.4, 1.1, 0.9), dark, bevel=0.15)
    for k in range(4):
        box(f"Window{k}", (-0.6 + k * 0.8, 0.56, -2.7), (0.45, 0.02, 0.35), glow)
        box(f"WindowR{k}", (-0.6 + k * 0.8, -0.56, -2.7), (0.45, 0.02, 0.35), glow)
    # propellers at the back of the gondola
    for s in (-1, 1):
        cyl(f"Prop{s}", (-1.4, s * 0.9, -2.75), 0.5, 0.06, dark, verts=12, rot=(0, math.radians(90), 0))
    export("Blimp")


# ------------------------------------------------------------------------------------------------ Trophy
def trophy():
    clear()
    gold = mat("Gold", (255, 196, 40), metallic=1.0, rough=0.25)
    dark = mat("Plinth", (45, 40, 80), rough=0.5)
    neon = mat("PlinthGlow", (255, 90, 220), emissive=3.0)
    # plinth
    box("Plinth", (0, 0, 0.5), (2.6, 2.6, 1.0), dark, bevel=0.08)
    box("PlinthTrim", (0, 0, 1.03), (2.7, 2.7, 0.08), neon)
    box("Step", (0, 0, 1.35), (1.8, 1.8, 0.6), gold, bevel=0.06)
    # stem + knot
    cyl("Stem", (0, 0, 2.2), 0.28, 1.2, gold)
    uv_sphere("Knot", (0, 0, 2.55), (0.5, 0.5, 0.35), gold)
    # cup: a cone flaring upward, with a rim
    cone("Cup", (0, 0, 3.75), 0.55, 1.35, 2.2, gold, verts=32)
    torus("Rim", (0, 0, 4.85), 1.35, 0.1, gold)
    # handles (asymmetric check: handles at ±Y, star badge at +X)
    for s in (-1, 1):
        torus(f"Handle{s}", (0, s * 1.45, 3.9), 0.55, 0.11, gold, rot=(math.radians(90), 0, 0))
    star = cyl("StarBadge", (1.05, 0, 3.6), 0.3, 0.06, neon, verts=5, rot=(0, math.radians(90), 0), smooth=False)
    export("Trophy")


# ------------------------------------------------------------------------------------------------ Hot air balloon
def balloon():
    clear()
    colors = [(255, 80, 120), (255, 205, 40), (90, 200, 255), (140, 90, 255)]
    # envelope: 8 vertical gores of alternating colours
    gores = 8
    for g in range(gores):
        m = mat(f"Gore{g % 4}", colors[g % 4], rough=0.45)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=(0, 0, 6))
        o = bpy.context.active_object
        o.name = f"Gore{g}"
        o.scale = (3.2, 3.2, 3.8)
        bpy.ops.object.transform_apply(scale=True)
        # keep only faces whose angle falls inside this gore
        bm = bmesh.new()
        bm.from_mesh(o.data)
        a0 = g * 2 * math.pi / gores
        a1 = (g + 1) * 2 * math.pi / gores
        kill = []
        for f in bm.faces:
            c = f.calc_center_median()
            a = math.atan2(c.y, c.x) % (2 * math.pi)
            if not (a0 <= a < a1):
                kill.append(f)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        assign(o, m)
        shade(o, True)
    # throat
    cone("Throat", (0, 0, 1.9), 0.7, 1.6, 1.4, mat("Throat", (60, 60, 80)), verts=16)
    # ropes + basket
    rope = mat("Rope", (120, 90, 60))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        cyl(f"Rope{k}", (math.cos(a) * 0.55, math.sin(a) * 0.55, 0.65), 0.04, 1.3, rope, verts=6)
    box("Basket", (0, 0, -0.3), (1.3, 1.3, 0.9), mat("Basket", (150, 100, 55), rough=0.8), bevel=0.06)
    box("BasketRim", (0, 0, 0.17), (1.4, 1.4, 0.1), mat("BasketRim", (100, 65, 35)))
    export("HotAirBalloon")


# ------------------------------------------------------------------------------------------------ Cloud
def cloud():
    clear()
    white = mat("Cloud", (255, 255, 255), rough=0.9)
    puffs = [((0, 0, 0), 2.2), ((2.2, 0.3, -0.3), 1.7), ((-2.3, -0.2, -0.4), 1.6), ((1.0, -0.8, 0.9), 1.5),
             ((-1.0, 0.7, 0.8), 1.4), ((3.6, 0, -0.7), 1.1), ((-3.6, 0.2, -0.8), 1.0)]
    objs = []
    for i, (p, r) in enumerate(puffs):
        o = uv_sphere(f"Puff{i}", p, (r, r * 0.9, r * 0.8), white, segs=16, rings=10)
        objs.append(o)
    # merge into one mesh (single MeshPart in Roblox)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    bpy.context.active_object.name = "Cloud"
    export("Cloud")


# ------------------------------------------------------------------------------------------------ Water tower
def water_tower():
    clear()
    wood = mat("Tank", (170, 110, 70), rough=0.8)
    band = mat("Band", (60, 60, 70), metallic=0.8, rough=0.4)
    leg = mat("Leg", (80, 80, 95), metallic=0.6, rough=0.5)
    roof = mat("Roof", (90, 60, 50), rough=0.7)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        cyl(f"Leg{k}", (math.cos(a) * 1.3, math.sin(a) * 1.3, 1.5), 0.12, 3.0, leg, verts=8)
    box("BraceX", (0, 0, 1.6), (2.6, 0.08, 0.08), leg)
    box("BraceY", (0, 0, 1.6), (0.08, 2.6, 0.08), leg)
    cyl("Tank", (0, 0, 4.2), 1.6, 2.6, wood, verts=24)
    for z in (3.3, 4.2, 5.1):
        torus(f"Hoop{z}", (0, 0, z), 1.62, 0.05, band)
    cone("Roof", (0, 0, 6.0), 1.75, 0.0, 1.0, roof, verts=24)
    # ladder on the +X side (asymmetric feature)
    box("Ladder", (1.7, 0, 3.0), (0.06, 0.4, 4.4), leg)
    export("WaterTower")


# ------------------------------------------------------------------------------------------------ Heart balloon
def heart_balloon():
    clear()
    red = mat("Heart", (255, 70, 110), rough=0.25)
    string = mat("String", (240, 240, 240))
    # heart = two spheres + a cone, merged
    a = uv_sphere("LobeL", (-0.55, 0, 1.0), (0.75, 0.55, 0.75), red)
    b = uv_sphere("LobeR", (0.55, 0, 1.0), (0.75, 0.55, 0.75), red)
    c = cone("Tip", (0, 0, 0.2), 1.15, 0.05, 1.4, red, verts=24, rot=(math.radians(180), 0, 0))
    c.scale = (1, 0.48, 1)
    bpy.ops.object.select_all(action="DESELECT")
    for o in (a, b, c):
        o.select_set(True)
    bpy.context.view_layer.objects.active = a
    bpy.ops.object.join()
    bpy.context.active_object.name = "Heart"
    cyl("String", (0, 0, -1.2), 0.02, 2.2, string, verts=6)
    export("HeartBalloon")


blimp()
trophy()
balloon()
cloud()
water_tower()
heart_balloon()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "decor_last.blend"))
print("DONE")
