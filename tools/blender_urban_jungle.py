"""Urban Jungle + Magic Charm assets for Botanical Haven (Blender 4.2).

Low/mid-poly, flat PBR materials (no baked textures: light on disk and on an
Intel UHD), origin on the floor at the base (Z = 0), real scale in metres.

    blender --background --factory-startup --python tools/blender_urban_jungle.py -- <id> [<id>...]
    blender ... -- all

Each asset goes to assets/models/<folder>/<id>.glb and an icon to
assets/icons/<id>.png. Objects that Godot animates keep their own node:
"Floating" (the fern that hovers), "Buds" (buds that sparkle), "Glow"
(emissive parts lit at night), "Chime" (the wind chime's tubes).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Euler, Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MODELS = os.path.join(ROOT, "assets", "models")
ICONS = os.path.join(ROOT, "assets", "icons")


# ------------------------------------------------------------------ basics ---

def lin(c):
    """sRGB 0-1 to linear (Base Color expects linear)."""
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


_MATS = {}


def mat(name, color, rough=0.6, metal=0.0, emit=None, strength=2.0, alpha=1.0, cull=False):
    key = name
    if key in _MATS:
        return _MATS[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = cull
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = hexc(color) if isinstance(color, str) else color
    bsdf.inputs["Base Color"].default_value = (*lin(rgb), 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        e = hexc(emit) if isinstance(emit, str) else emit
        bsdf.inputs["Emission Color"].default_value = (*lin(e), 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
    _MATS[key] = m
    return m


def new_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MATS.clear()


def mesh(name, verts, faces, materials, face_mats=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    for m in materials:
        me.materials.append(m)
    if face_mats:
        for poly, idx in zip(me.polygons, face_mats):
            poly.material_index = idx
    for poly in me.polygons:
        poly.use_smooth = smooth
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def lathe(name, profile, material, segs=24, bottom=True, top=False, wobble=None, at=(0, 0, 0)):
    """Surface of revolution from (radius, z) pairs, bottom to top.
    wobble(angle, k) -> radius factor (basket weave, ribs)."""
    verts, faces = [], []
    n = len(profile)
    for k, (r, z) in enumerate(profile):
        for s in range(segs):
            a = 2 * math.pi * s / segs
            f = wobble(a, k) if wobble else 1.0
            verts.append((at[0] + math.cos(a) * r * f, at[1] + math.sin(a) * r * f, at[2] + z))
    for k in range(n - 1):
        for s in range(segs):
            a, b = k * segs + s, k * segs + (s + 1) % segs
            faces.append((a, b, b + segs, a + segs))
    if bottom:
        c = len(verts)
        verts.append((at[0], at[1], at[2] + profile[0][1]))
        for s in range(segs):
            faces.append(((s + 1) % segs, s, c))
    if top:
        c = len(verts)
        verts.append((at[0], at[1], at[2] + profile[-1][1]))
        base = (n - 1) * segs
        for s in range(segs):
            faces.append((base + s, base + (s + 1) % segs, c))
    return mesh(name, verts, faces, [material])


def tube(name, points, r0, r1, material, sides=6, cap=False):
    """A tube through points, radius tapering r0 -> r1."""
    pts = [Vector(p) for p in points]
    verts, faces = [], []
    up = Vector((0, 0, 1))
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(up if abs(d.dot(up)) < 0.95 else Vector((1, 0, 0))).normalized()
        other = d.cross(side).normalized()
        r = r0 + (r1 - r0) * i / max(1, len(pts) - 1)
        for s in range(sides):
            a = 2 * math.pi * s / sides
            verts.append(p + (side * math.cos(a) + other * math.sin(a)) * r)
    for i in range(len(pts) - 1):
        for s in range(sides):
            a, b = i * sides + s, i * sides + (s + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    if cap:
        c = len(verts)
        verts.append(pts[-1])
        base = (len(pts) - 1) * sides
        for s in range(sides):
            faces.append((base + s, base + (s + 1) % sides, c))
    return mesh(name, verts, faces, [material])


def bezier(p0, p1, p2, n=8):
    p0, p1, p2 = Vector(p0), Vector(p1), Vector(p2)
    return [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2 for t in (i / n for i in range(n + 1))]


def box(name, size, at, material, rot=(0, 0, 0)):
    sx, sy, sz = (s / 2 for s in size)
    v = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz), (-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    o = mesh(name, v, f, [material], smooth=False)
    o.location = at
    o.rotation_euler = rot
    return o


def blob(name, at, radii, material, segs=10, rings=6):
    verts, faces = [], []
    for i in range(rings + 1):
        t = math.pi * i / rings
        for s in range(segs):
            a = 2 * math.pi * s / segs
            verts.append((at[0] + radii[0] * math.sin(t) * math.cos(a), at[1] + radii[1] * math.sin(t) * math.sin(a), at[2] + radii[2] * math.cos(t)))
    for i in range(rings):
        for s in range(segs):
            a, b = i * segs + s, i * segs + (s + 1) % segs
            faces.append((a, a + segs, b + segs, b))
    return mesh(name, verts, faces, [material])


def leaf(name, base, yaw, length, width, profile, materials, pitch=0.6, droop=0.9, fold=0.25, nu=14, nv=8,
         hole=None, pick=None, roll=0.0, twist=0.0):
    """A leaf blade: midrib from `base` heading `yaw` around Z, rising at
    `pitch` and bending down by `droop` towards the tip; half-width
    width*profile(u); halves folded up by `fold`; faces dropped where
    hole(u, v) (monstera slits); material index pick(u, v)."""
    verts, faces, fmats = [], [], []
    ribs, frames = [], []
    p = Vector((0, 0, 0))
    for i in range(nu + 1):
        u = i / nu
        a = pitch - droop * u * u
        t = Vector((0, math.cos(a), math.sin(a)))
        n = Vector((0, -math.sin(a), math.cos(a)))
        ribs.append(p.copy())
        frames.append((t, n))
        p = p + t * (length / nu)
    for i in range(nu + 1):
        u = i / nu
        t, n = frames[i]
        hw = width * profile(u)
        tw = twist * u
        for j in range(nv + 1):
            v = -1 + 2 * j / nv
            x = v * hw
            side = Vector((math.cos(tw), 0, math.sin(tw) * (1 if v > 0 else -1)))
            verts.append(ribs[i] + side * x + n * (fold * abs(x)))
    for i in range(nu):
        for j in range(nv):
            um, vm = (i + 0.5) / nu, -1 + 2 * (j + 0.5) / nv
            if hole and hole(um, vm):
                continue
            a = i * (nv + 1) + j
            faces.append((a, a + 1, a + nv + 2, a + nv + 1))
            fmats.append(pick(um, vm) if pick else 0)
    o = mesh(name, verts, faces, materials, fmats)
    o.rotation_euler = (0, roll, yaw)
    o.location = base
    return o


def join(objs, name):
    objs = [o for o in objs if o is not None]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    return o


def export(asset_id, folder):
    path = os.path.join(MODELS, folder, asset_id + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("EXPORTED", asset_id, tris, "triangles", os.path.getsize(path) // 1024, "KB")


def icon(asset_id):
    """A 160 px icon, three-quarter view, transparent background."""
    scene = bpy.context.scene
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in scene.objects:
        if o.type == "MESH":
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                lo = Vector(map(min, lo, w))
                hi = Vector(map(max, hi, w))
    centre = (lo + hi) / 2
    size = max(hi - lo)
    cam_data = bpy.data.cameras.new("IconCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = size * 1.25
    cam = bpy.data.objects.new("IconCam", cam_data)
    scene.collection.objects.link(cam)
    direction = Vector((0.9, -1.3, 0.75)).normalized()
    cam.location = centre + direction * size * 3
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    sun_data = bpy.data.lights.new("IconSun", "SUN")
    sun_data.energy = 3.5
    sun = bpy.data.objects.new("IconSun", sun_data)
    sun.rotation_euler = (0.7, 0.2, 0.6)
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("IconWorld")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.9, 0.88, 0.85, 1)
    bg.inputs["Strength"].default_value = 0.9
    scene.world = world
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = scene.render.resolution_y = 160
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = os.path.join(ICONS, asset_id + ".png")
    bpy.ops.render.render(write_still=True)
    for o in (cam, sun):
        bpy.data.objects.remove(o)


# -------------------------------------------------------------- materials ---

def M():
    return {
        "terracotta": mat("Terracotta", "#c06a45", 0.85),
        "patina": mat("TerracottaPatina", "#d9d2bd", 0.95),
        "sage": mat("SageCeramic", "#9cb39a", 0.32),
        "cream": mat("CreamCeramic", "#efe9dc", 0.3),
        "rattan": mat("Rattan", "#c9a46c", 0.8),
        "rattan_dark": mat("RattanDark", "#9c7848", 0.85),
        "soil": mat("Soil", "#3a2a1e", 1.0),
        "moss": mat("Moss", "#5f8a3c", 0.9),
        "leaf": mat("LeafDeep", "#2f6b36", 0.5),
        "leaf_mid": mat("LeafMid", "#3f8a43", 0.5),
        "leaf_light": mat("LeafLight", "#7fb35a", 0.5),
        "leaf_dark": mat("LeafDark", "#1f4a2a", 0.5),
        "stem": mat("Stem", "#4f7a3a", 0.6),
        "bark": mat("Bark", "#7a5a3e", 0.9),
        "cord": mat("Cord", "#eadfc8", 0.95),
        "brass": mat("Brass", "#c9a34e", 0.3, 0.9),
        "copper": mat("Copper", "#c27a4a", 0.3, 0.9),
        "black_metal": mat("BlackMetal", "#26272a", 0.45, 0.8),
        "oak": mat("LightOak", "#d2ae7c", 0.6),
        "oak_dark": mat("OakEdge", "#b48e5e", 0.65),
    }


def soil_disc(r, z, m):
    return lathe("Soil", [(r, z - 0.01), (r * 0.98, z)], m["soil"], segs=16, top=True, bottom=False)


# ------------------------------------------------------------------ pots ---

def pot_terracotta(m, r=0.19, h=0.32):
    parts = [lathe("Pot", [(r * 0.72, 0.0), (r * 0.8, 0.02), (r * 0.95, h * 0.78), (r * 1.05, h * 0.8), (r * 1.06, h), (r * 0.98, h), (r * 0.94, h * 0.82)],
                   m["terracotta"], segs=28)]
    # Patina: a chalky band under the rim and a few drips.
    parts.append(lathe("Patina", [(r * 1.062, h * 0.83), (r * 1.068, h * 0.97)], m["patina"], segs=28, bottom=False,
                       wobble=lambda a, k: 1.0 + 0.004 * math.sin(a * 7)))
    parts.append(soil_disc(r * 0.92, h * 0.9, m))
    return parts, h * 0.9


def pot_ceramic(m, material, r=0.16, h=0.26, shape="round"):
    if shape == "cylinder":
        prof = [(r * 0.9, 0.0), (r, 0.015), (r, h - 0.01), (r * 0.96, h), (r * 0.9, h - 0.02)]
    else:
        prof = [(r * 0.55, 0.0), (r * 0.62, 0.01), (r * 0.95, h * 0.35), (r * 1.02, h * 0.6), (r * 0.94, h * 0.92), (r * 0.9, h), (r * 0.84, h * 0.96)]
    parts = [lathe("Pot", prof, material, segs=28)]
    parts.append(lathe("Foot", [(r * 0.5, 0.0), (r * 0.56, 0.012)], m["black_metal"] if shape == "cylinder" else material, segs=20, bottom=False))
    parts.append(soil_disc(r * 0.86, h * 0.93, m))
    return parts, h * 0.93


def pot_basket(m, r=0.24, h=0.36):
    weave = lambda a, k: 1.0 + 0.025 * math.sin(a * 36 + (k % 2) * math.pi)
    prof = [(r * 0.82, 0.0)] + [(r * (0.84 + 0.16 * i / 9), h * i / 9) for i in range(1, 10)]
    parts = [lathe("Basket", prof, m["rattan"], segs=48, wobble=weave)]
    parts.append(tube("Rim", [(math.cos(a) * r * 1.01, math.sin(a) * r * 1.01, h) for a in (2 * math.pi * i / 32 for i in range(33))],
                      0.014, 0.014, m["rattan_dark"], sides=6))
    for side in (-1, 1):
        parts.append(tube("Handle", bezier((side * r * 0.95, -0.06, h * 0.86), (side * r * 1.15, 0, h * 0.95), (side * r * 0.95, 0.06, h * 0.86), 6),
                          0.01, 0.01, m["rattan_dark"], sides=5))
    parts.append(soil_disc(r * 0.9, h * 0.88, m))
    return parts, h * 0.88


# ----------------------------------------------------------------- plants ---

def monstera_leaf(name, base, yaw, size, m, pitch, droop):
    slits = [0.28, 0.42, 0.56, 0.7, 0.82]

    def hole(u, v):
        av = abs(v)
        for s in slits:
            # Slits from the edge towards the rib, slanting to the tip.
            if av > 0.5 and abs(u - (s + 0.12 * (av - 0.5))) < 0.028:
                return True
        # Small fenestrations near the rib.
        for s in (0.35, 0.5, 0.63):
            if 0.22 < av < 0.34 and abs(u - s) < 0.025:
                return True
        return False

    heart = lambda u: max(0.05, math.sin(math.pi * min(1.0, u * 0.95 + 0.05)) ** 0.7 * (1.0 - 0.25 * u))
    return leaf(name, base, yaw, size, size * 0.48, heart, [m["leaf"], m["leaf_mid"]], pitch=pitch, droop=droop, fold=0.18,
                nu=18, nv=12, hole=hole, pick=lambda u, v: 1 if abs(v) < 0.08 else 0)


def build_monstera(m):
    parts, soil = pot_terracotta(m)
    random.seed(11)
    for i in range(11):
        yaw = i * 2.4 + random.uniform(-0.2, 0.2)
        reach = random.uniform(0.12, 0.3)
        top = random.uniform(0.35, 0.8)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        tip = Vector((0, 0, soil + top)) + d * reach
        parts.append(tube("Petiole", bezier((0, 0, soil), Vector((0, 0, soil + top * 0.7)) + d * reach * 0.3, tip, 8), 0.011, 0.007, m["stem"]))
        parts.append(monstera_leaf("Leaf", tip, yaw, random.uniform(0.4, 0.55), m, random.uniform(0.25, 0.65), random.uniform(0.8, 1.3)))
    return [join(parts, "Monstera")]


def build_ficus(m):
    parts, soil = pot_basket(m)
    trunk = bezier((0, 0, soil - 0.05), (0.04, 0.02, soil + 0.6), (-0.02, 0.0, soil + 1.15), 10)
    parts.append(tube("Trunk", trunk, 0.03, 0.018, m["bark"], sides=7))
    violin = lambda u: max(0.08, (0.55 + 0.45 * math.sin(math.pi * u ** 0.6)) * (0.75 + 0.35 * u) * (1 - 0.18 * math.sin(math.pi * u * 2.2) ** 2) * min(1, (1 - u) * 6 + 0.1))
    random.seed(21)
    for i in range(16):
        h = 0.55 + 0.6 * (i / 15) ** 0.8
        p = Vector(trunk[min(len(trunk) - 1, int(h / 1.2 * len(trunk)))])
        p.z = soil + h
        yaw = i * 2.2
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        tip = p + d * 0.05 + Vector((0, 0, 0.02))
        parts.append(tube("Stalk", [p, tip], 0.006, 0.005, m["stem"], sides=4))
        parts.append(leaf("Leaf", tip, yaw, random.uniform(0.24, 0.32), 0.13, violin, [m["leaf_dark"], m["leaf_mid"]],
                          pitch=random.uniform(0.3, 0.9), droop=random.uniform(0.4, 0.8), fold=0.12, nu=10, nv=8,
                          pick=lambda u, v: 1 if abs(v) < 0.1 else 0))
    return [join(parts, "FicusLyrata")]


def heart_leaf(name, base, yaw, size, m, pitch, droop, mats=None, pick=None):
    heart = lambda u: max(0.04, math.sin(math.pi * min(1.0, u * 0.9 + 0.1)) ** 0.8 * (1.0 - 0.45 * u))
    return leaf(name, base, yaw, size, size * 0.55, heart, mats or [m["leaf_mid"], m["leaf_light"]], pitch=pitch, droop=droop, fold=0.2,
                nu=7, nv=6, pick=pick or (lambda u, v: 1 if (abs(v) > 0.55 and u > 0.3 and int(u * 9 + v * 3) % 3 == 0) else 0))


def vine(parts, m, start, direction, length, drop, seed, leaves=9):
    """A trailing pothos vine: over the rim, then hanging."""
    random.seed(seed)
    d = Vector(direction).normalized()
    s = Vector(start)
    pts = bezier(s, s + d * length * 0.45 + Vector((0, 0, 0.04)), s + d * length * 0.6 + Vector((0, 0, -drop)), 12)
    parts.append(tube("Vine", pts, 0.005, 0.004, m["stem"], sides=4))
    for k in range(leaves):
        p = pts[min(len(pts) - 1, 1 + k * (len(pts) - 1) // leaves)]
        yaw = math.atan2(d.y, d.x) - math.pi / 2 + random.uniform(-1.2, 1.2)
        parts.append(heart_leaf("Leaf", p, yaw, random.uniform(0.07, 0.1), m, random.uniform(-0.2, 0.5), 0.6))


def build_pothos(m):
    parts, soil = pot_ceramic(m, m["cream"], r=0.14, h=0.22)
    random.seed(31)
    for i in range(16):
        yaw = i * 2.5
        d = Vector((math.cos(yaw), math.sin(yaw), 0))
        base = Vector((0, 0, soil + random.uniform(0.02, 0.12))) + d * random.uniform(0.02, 0.07)
        parts.append(tube("Petiole", [Vector((0, 0, soil)), base], 0.004, 0.003, m["stem"], sides=4))
        parts.append(heart_leaf("Leaf", base, yaw - math.pi / 2, random.uniform(0.11, 0.15), m, random.uniform(0.5, 1.0), 0.9))
    for i in range(5):
        a = i * 1.3 + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        vine(parts, m, Vector((0, 0, soil)) + d * 0.08, d, random.uniform(0.3, 0.42), random.uniform(0.18, 0.32), 40 + i)
    return [join(parts, "Pothos")]


def build_calathea(m, glow=False):
    if glow:
        parts, soil = pot_ceramic(m, m["cream"], r=0.15, h=0.24)
    else:
        parts, soil = pot_ceramic(m, m["sage"], r=0.15, h=0.24)
    dark = mat("CalatheaDark", "#24503a", 0.45, cull=True)
    light = mat("CalatheaFeather", "#9cc79a", 0.45, cull=True)
    under = mat("CalatheaUnder", "#6e2f4f", 0.5, cull=True)
    vein = mat("GoldVein", "#f3d58a", 0.4, emit="#ffc65a", strength=2.5, cull=True) if glow else light
    oval = lambda u: max(0.05, math.sin(math.pi * u) ** 0.75)

    def stripes(u, v):
        if glow:
            return 1 if abs(v) < 0.07 or abs(abs(v) - (0.25 + u * 0.55)) < 0.05 else 0
        return 1 if (abs(v) < 0.06 or (int(abs(v) * 5 + u * 3.5) % 2 == 0 and 0.15 < abs(v) < 0.8)) else 0

    random.seed(51 if not glow else 52)
    leaves = []
    for i in range(9):
        yaw = i * 2.3 + random.uniform(-0.2, 0.2)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        top = random.uniform(0.18, 0.36)
        tip = Vector((0, 0, soil + top)) + d * random.uniform(0.04, 0.1)
        parts.append(tube("Stalk", bezier((0, 0, soil), Vector((0, 0, soil + top * 0.6)), tip, 5), 0.005, 0.004, m["stem"], sides=4))
        lf = leaf("Leaf", tip, yaw, random.uniform(0.2, 0.27), 0.085, oval, [dark, vein], pitch=random.uniform(0.7, 1.2),
                  droop=random.uniform(0.6, 1.0), fold=0.15, nu=10, nv=8, pick=stripes)
        leaves.append(lf)
        # The purple underside, a hair under the blade.
        back = lf.copy()
        back.data = lf.data.copy()
        bpy.context.scene.collection.objects.link(back)
        back.data.materials.clear()
        back.data.materials.append(under)
        for poly in back.data.polygons:
            poly.material_index = 0
        back.data.flip_normals()
        parts.append(back)
    objs = [join(parts + (leaves if not glow else []), "Calathea")]
    if glow:
        objs.append(join(leaves, "Glow"))
    return objs


def build_sansevieria(m):
    parts, soil = pot_ceramic(m, m["cream"], r=0.13, h=0.24, shape="cylinder")
    band = mat("SnakeBand", "#3d6b3f", 0.4)
    deep = mat("SnakeDeep", "#1f3f2a", 0.4)
    edge = mat("SnakeEdge", "#d8c45a", 0.45)
    sword = lambda u: max(0.03, (0.6 + 0.4 * math.sin(math.pi * min(1, u * 1.4))) * (1 - u) ** 0.5)
    random.seed(61)
    for i in range(10):
        yaw = i * 2.4
        tilt = random.uniform(0.0, 0.25)
        d = Vector((math.cos(yaw), math.sin(yaw), 0))
        base = Vector((0, 0, soil)) + d * random.uniform(0.0, 0.06)
        parts.append(leaf("Blade", base, yaw - math.pi / 2, random.uniform(0.45, 0.7), 0.04, sword, [deep, band, edge],
                          pitch=math.pi / 2 - tilt, droop=0.15, fold=0.35, nu=12, nv=6,
                          pick=lambda u, v: 2 if abs(v) > 0.82 else (1 if int(u * 14) % 2 == 0 else 0), twist=0.4))
    return [join(parts, "Sansevieria")]


def build_macrame(m):
    """Hanging from the ceiling hook (origin at the hook, the pot below)."""
    drop = 0.72
    parts, soil = pot_ceramic(m, m["cream"], r=0.13, h=0.2)
    for o in parts:
        o.location.z -= drop + 0.04
    soil -= drop + 0.04
    parts.append(lathe("Ring", [(0.025, -0.01), (0.03, 0.0), (0.025, 0.01)], m["brass"], segs=12, bottom=False))
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        low = Vector((math.cos(a) * 0.15, math.sin(a) * 0.15, -drop - 0.12))
        mid = Vector((math.cos(a) * 0.07, math.sin(a) * 0.07, -drop * 0.55))
        for twin in (-0.012, 0.012):
            off = Vector((-math.sin(a) * twin, math.cos(a) * twin, 0))
            parts.append(tube("Cord", [Vector((0, 0, -0.02)), mid + off, low + off, Vector((0, 0, -drop - 0.26)) + off * 0.3], 0.005, 0.005, m["cord"], sides=4))
        for z in (-drop * 0.3, -drop * 0.55, -drop * 0.85):
            k = Vector((math.cos(a) * 0.07 * (z / (-drop * 0.55)), math.sin(a) * 0.07 * (z / (-drop * 0.55)), z))
            parts.append(blob("Knot", k, (0.016, 0.016, 0.02), m["cord"], 6, 4))
    parts.append(blob("Gather", (0, 0, -drop - 0.27), (0.025, 0.025, 0.03), m["cord"], 8, 5))
    for i in range(8):
        a = i * math.pi / 4
        parts.append(tube("Tassel", [(math.cos(a) * 0.01, math.sin(a) * 0.01, -drop - 0.29), (math.cos(a) * 0.02, math.sin(a) * 0.02, -drop - 0.42)],
                          0.004, 0.003, m["cord"], sides=3))
    random.seed(71)
    for i in range(6):
        a = i * 1.05 + 0.2
        d = Vector((math.cos(a), math.sin(a), 0))
        vine(parts, m, Vector((0, 0, soil)) + d * 0.06, d, random.uniform(0.25, 0.35), random.uniform(0.25, 0.45), 80 + i, leaves=8)
    for i in range(6):
        yaw = i * 2.5
        d = Vector((math.cos(yaw), math.sin(yaw), 0))
        parts.append(heart_leaf("Leaf", Vector((0, 0, soil + 0.01)) + d * 0.03, yaw - math.pi / 2, 0.09, m, 0.8, 0.9))
    return [join(parts, "Macrame")]


def fern_frond(parts, base, yaw, length, m, material, pitch=0.9, droop=1.3):
    """A fern frond: an arching rachis with pairs of small pinnae."""
    n = 12
    pts, p = [], Vector(base)
    d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
    for i in range(n + 1):
        u = i / n
        a = pitch - droop * u * u
        pts.append(p.copy())
        p = p + (d * math.cos(a) + Vector((0, 0, math.sin(a)))) * (length / n)
    parts.append(tube("Rachis", pts, 0.004, 0.002, m["stem"], sides=4))
    pinna = lambda u: max(0.05, math.sin(math.pi * u) ** 0.7)
    for i in range(1, n):
        u = i / n
        size = 0.075 * (1 - u * 0.75)
        for side in (-1, 1):
            parts.append(leaf("Pinna", pts[i], yaw + side * 1.25, size, size * 0.28, pinna, [material],
                              pitch=0.25 - u * 0.5, droop=0.4, fold=0.1, nu=3, nv=2))


def build_floating_fern(m):
    brass = m["brass"]
    base = [lathe("Base", [(0.17, 0.0), (0.18, 0.012), (0.17, 0.03), (0.12, 0.04), (0.11, 0.05)], brass, segs=32, top=True)]
    for i in range(3):
        a = i * 2 * math.pi / 3
        base.append(tube("Prong", bezier((math.cos(a) * 0.1, math.sin(a) * 0.1, 0.04), (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.12),
                                         (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.17), 6), 0.008, 0.005, brass, sides=5, cap=True))
        base.append(blob("Gem", (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.175), (0.012, 0.012, 0.012),
                         mat("Aquamarine", "#8fe3d6", 0.1, emit="#6fe8d4", strength=3.0), 6, 4))
    holder = join(base, "Base")
    # The fern in a moss ball, 5 cm above the brass prongs.
    lift = 0.22
    fern = [blob("MossBall", (0, 0, lift + 0.06), (0.08, 0.08, 0.065), m["moss"], 12, 7)]
    fern.append(lathe("Ring", [(0.105, lift + 0.03), (0.11, lift + 0.045)], brass, segs=24, bottom=False))
    random.seed(91)
    for i in range(12):
        yaw = i * 2 * math.pi / 12 + random.uniform(-0.15, 0.15)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        fern_frond(fern, Vector((0, 0, lift + 0.11)) + d * 0.03, yaw, random.uniform(0.34, 0.46), m,
                   m["leaf_light"] if i % 3 else m["leaf_mid"], pitch=random.uniform(0.8, 1.3), droop=random.uniform(1.5, 2.1))
    floating = join(fern, "Floating")
    return [holder, floating]


def build_spark_bud(m):
    parts, soil = pot_terracotta(m, r=0.13, h=0.22)
    random.seed(101)
    bud_mat = mat("BudGlow", "#ffe08a", 0.35, emit="#ffb84a", strength=1.2)
    buds = []
    for i in range(7):
        yaw = i * 2.6
        d = Vector((math.cos(yaw), math.sin(yaw), 0))
        top = Vector((0, 0, soil + random.uniform(0.25, 0.45))) + d * random.uniform(0.05, 0.14)
        parts.append(tube("Stem", bezier((0, 0, soil), Vector((0, 0, soil + 0.15)) + d * 0.02, top, 8), 0.006, 0.004, m["stem"], sides=4))
        for k in range(2):
            p = Vector(bezier((0, 0, soil), Vector((0, 0, soil + 0.15)) + d * 0.02, top, 8)[3 + k * 2])
            parts.append(heart_leaf("Leaf", p, yaw + (k - 0.5) * 2.6, 0.08, m, 0.4, 0.6, mats=[m["leaf_mid"], m["leaf_light"]]))
        buds.append(blob("Bud", top + Vector((0, 0, 0.02)), (0.03, 0.03, 0.042), bud_mat, 8, 6))
        buds.append(lathe("Sepal", [(0.004, -0.004), (0.022, 0.012)], m["leaf"], segs=6, bottom=False, at=tuple(top)))
    return [join(parts, "SparkBud"), join(buds, "Buds")]


# -------------------------------------------------------- furniture & co ---

def book_row(parts, x0, x1, z, depth, seed):
    """Botany books standing on a shelf, some leaning."""
    random.seed(seed)
    colors = ["#5d7a52", "#a8553c", "#e2d6b8", "#3f5f78", "#c99b45", "#7a4a5e", "#2f4a3a"]
    x = x0
    while x < x1:
        w = random.uniform(0.025, 0.045)
        h = random.uniform(0.17, 0.25)
        if x + w > x1:
            break
        c = random.choice(colors)
        tilt = random.choice([0, 0, 0, 0.12])
        parts.append(box("Book", (w, depth * random.uniform(0.6, 0.8), h), (x + w / 2, 0, z + h / 2), mat("Book" + c, c, 0.7), rot=(0, tilt, 0)))
        x += w + (0.012 if tilt else 0.002)


def vial(parts, at, color, seed):
    """A small growth-elixir vial: tinted glass, cork, handwritten label."""
    random.seed(seed)
    glass = mat("Vial" + color, color, 0.15, alpha=0.75)
    h = random.uniform(0.07, 0.1)
    r = random.uniform(0.018, 0.025)
    parts.append(lathe("Vial", [(r * 0.8, 0), (r, 0.008), (r, h * 0.7), (r * 0.45, h * 0.85), (r * 0.4, h)], glass, segs=12, at=at))
    parts.append(lathe("Cork", [(r * 0.42, h), (r * 0.46, h + 0.018)], mat("Cork", "#b58a5a", 0.9), segs=8, top=True, bottom=False, at=at))
    parts.append(lathe("Label", [(r * 1.01, h * 0.25), (r * 1.01, h * 0.5)], mat("Label", "#f1e8cf", 0.9), segs=12, bottom=False, at=at))


def watering_can(parts, at, m):
    x, y, z = at
    parts.append(lathe("Can", [(0.06, 0.0), (0.065, 0.01), (0.065, 0.11), (0.055, 0.13)], m["copper"], segs=20, top=True, at=at))
    parts.append(tube("Spout", [(x + 0.05, y, z + 0.03), (x + 0.12, y, z + 0.1), (x + 0.2, y, z + 0.17)], 0.008, 0.004, m["copper"], sides=6))
    parts.append(lathe("Rose", [(0.004, -0.004), (0.012, 0.01)], m["copper"], segs=8, top=True, bottom=False, at=(x + 0.2, y, z + 0.165)))
    parts.append(tube("Handle", bezier((x - 0.055, y, z + 0.1), (x - 0.1, y, z + 0.24), (x + 0.03, y, z + 0.14), 8), 0.007, 0.007, m["copper"], sides=5))


def spray_bottle(parts, at):
    amber = mat("AmberGlass", "#b8661e", 0.15, alpha=0.8)
    parts.append(lathe("Bottle", [(0.03, 0), (0.033, 0.01), (0.033, 0.11), (0.018, 0.14), (0.012, 0.15)], amber, segs=14, at=at))
    x, y, z = at
    black = mat("SprayHead", "#202022", 0.4)
    parts.append(box("Head", (0.03, 0.022, 0.03), (x, y, z + 0.165), black))
    parts.append(box("Nozzle", (0.02, 0.012, 0.01), (x + 0.022, y, z + 0.172), black))
    parts.append(box("Trigger", (0.008, 0.016, 0.04), (x + 0.012, y, z + 0.14), black, rot=(0, 0.3, 0)))


def small_pot(parts, m, at, r=0.05, leaf_count=5, seed=0):
    parts.append(lathe("SmallPot", [(r * 0.75, 0), (r, r * 1.6), (r * 1.08, r * 1.65), (r * 1.08, r * 1.9), (r * 0.95, r * 1.9)],
                       m["terracotta"], segs=14, at=at))
    random.seed(seed)
    x, y, z = at
    for i in range(leaf_count):
        yaw = i * 2.4
        parts.append(heart_leaf("Leaf", (x, y, z + r * 1.8), yaw, random.uniform(0.05, 0.08) * r / 0.05, m, random.uniform(0.6, 1.1), 0.8))


def crystal(parts, at, color, size, seed):
    random.seed(seed)
    stone = mat("Crystal" + color, color, 0.15, emit=color, strength=0.6, alpha=0.85)
    for k in range(4):
        a = random.uniform(0, 2 * math.pi)
        tilt = random.uniform(0.0, 0.5)
        h = size * random.uniform(0.6, 1.0)
        base = Vector(at) + Vector((math.cos(a), math.sin(a), 0)) * size * 0.2
        tip = base + Vector((math.cos(a) * math.sin(tilt), math.sin(a) * math.sin(tilt), math.cos(tilt))) * h
        parts.append(tube("Shard", [base, base + (tip - base) * 0.8, tip], size * 0.18, size * 0.02, stone, sides=6, cap=True))


def build_urban_shelf(m):
    """Light oak shelves on a thin black metal frame, 1.0 x 0.34 x 1.65 m."""
    W, D, H = 1.0, 0.34, 1.65
    parts = []
    for x in (-W / 2 + 0.015, W / 2 - 0.015):
        for y in (-D / 2 + 0.015, D / 2 - 0.015):
            parts.append(box("Post", (0.02, 0.02, H), (x, y, H / 2), m["black_metal"]))
    levels = [0.08, 0.5, 0.92, 1.34]
    for z in levels:
        parts.append(box("Board", (W, D, 0.028), (0, 0, z), m["oak"]))
        parts.append(box("Lip", (W, 0.006, 0.03), (0, -D / 2, z), m["oak_dark"]))
    parts.append(box("TopRail", (W, 0.02, 0.02), (0, D / 2 - 0.015, H - 0.01), m["black_metal"]))
    top = 0.014
    # Bottom: two terracotta pots of greenery.
    small_pot(parts, m, (-0.25, 0.0, levels[0] + top), r=0.08, leaf_count=8, seed=3)
    small_pot(parts, m, (0.25, 0.0, levels[0] + top), r=0.07, leaf_count=7, seed=4)
    # Second: botany books, the amber spray bottle, a little pot.
    book_row(parts, -0.46, 0.05, levels[1] + top, D, 7)
    spray_bottle(parts, (0.2, -0.02, levels[1] + top))
    small_pot(parts, m, (0.38, 0.03, levels[1] + top), r=0.05, seed=5)
    # Third: the copper watering can and the growth elixirs.
    watering_can(parts, (-0.3, 0.0, levels[2] + top), m)
    for i, c in enumerate(["#b8e6c9", "#f4c6d6", "#c9d8f5", "#f7e4a8", "#d9c7f0"]):
        vial(parts, (0.02 + i * 0.075, -0.03 + (i % 2) * 0.05, levels[2] + top), c, 30 + i)
    # Top: books lying flat and a trailing pothos.
    for k in range(3):
        c = ["#5d7a52", "#c99b45", "#3f5f78"][k]
        parts.append(box("FlatBook", (0.24, 0.17, 0.035), (-0.3, 0.0, levels[3] + 0.03 + k * 0.036), mat("Book" + c, c, 0.7), rot=(0, 0, 0.1 * k)))
    pot_parts, soil = pot_ceramic(m, m["cream"], r=0.08, h=0.13)
    for o in pot_parts:
        o.location = (0.25, 0.0, levels[3] + top)
    parts.extend(pot_parts)
    for i in range(4):
        a = -0.6 + i * 0.45
        d = Vector((math.cos(a) * 0.3, -1, 0)).normalized()
        vine(parts, m, Vector((0.25, -0.02, levels[3] + top + soil)) + d * 0.04, d, 0.34, 0.12 + 0.05 * i, 200 + i, leaves=7)
    return [join(parts, "UrbanShelf")]


def soil_bag(parts, at, m):
    sack = mat("Sack", "#8a6a45", 0.95)
    x, y, z = at
    parts.append(blob("Bag", (x, y, z + 0.12), (0.16, 0.1, 0.13), sack, 12, 8))
    parts.append(box("BagLabel", (0.14, 0.005, 0.09), (x, y - 0.1, z + 0.13), mat("BagLabel", "#e7dcc0", 0.9)))
    parts.append(lathe("Fold", [(0.12, z + 0.22), (0.1, z + 0.27), (0.06, z + 0.29)], sack, segs=12, bottom=False, top=True, at=(x, y, 0)))
    parts.append(blob("Spill", (x + 0.2, y - 0.02, z + 0.005), (0.09, 0.07, 0.015), m["soil"], 10, 4))


def build_potting_table(m):
    """A modern potting bench in light wood, 1.3 x 0.6 x 0.88 m."""
    W, D, H = 1.3, 0.6, 0.88
    parts = [box("Top", (W, D, 0.04), (0, 0, H - 0.02), m["oak"])]
    parts.append(box("BackBoard", (W, 0.025, 0.28), (0, D / 2 - 0.0125, H + 0.14), m["oak"]))
    parts.append(box("Ledge", (W - 0.1, 0.12, 0.02), (0, D / 2 - 0.07, H + 0.25), m["oak_dark"]))
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        for y in (-D / 2 + 0.05, D / 2 - 0.05):
            parts.append(box("Leg", (0.045, 0.045, H - 0.04), (x, y, (H - 0.04) / 2), m["black_metal"]))
    parts.append(box("Shelf", (W - 0.08, D - 0.08, 0.025), (0, 0, 0.18), m["oak"]))
    for i, x in enumerate((-0.45, -0.32)):
        parts.append(box("ToolHandle", (0.02, 0.02, 0.12), (x, D / 2 - 0.04, H + 0.14), m["oak_dark"]))
        parts.append(box("ToolBlade", (0.045, 0.006, 0.08), (x, D / 2 - 0.04, H + 0.04), m["brass"] if i == 0 else m["copper"]))
    for k, c in enumerate(["#b8e6c9", "#f7e4a8", "#d9c7f0"]):
        vial(parts, (0.1 + k * 0.08, D / 2 - 0.07, H + 0.26), c, 60 + k)
    soil_bag(parts, (-0.38, -0.02, H), m)
    small_pot(parts, m, (0.05, -0.05, H), r=0.07, leaf_count=7, seed=12)
    for k in range(3):
        parts.append(lathe("Stack", [(0.05, H + k * 0.03), (0.07, H + 0.08 + k * 0.03), (0.075, H + 0.085 + k * 0.03)], m["terracotta"], segs=16,
                           bottom=k == 0, at=(0.38, 0.12, 0)))
    crystal(parts, (0.3, -0.15, H), "#d7c9ff", 0.07, 3)
    crystal(parts, (0.45, -0.12, H), "#bff3ea", 0.05, 4)
    for k in range(3):
        parts.append(blob("Moonstone", (0.2 + k * 0.05, -0.2 + (k % 2) * 0.03, H + 0.012), (0.02, 0.016, 0.012),
                          mat("Moonstone", "#e9eef7", 0.15, emit="#cfe0ff", strength=0.4), 8, 5))
    for k in range(3):
        parts.append(lathe("SparePot", [(0.06, 0.19), (0.085, 0.3), (0.09, 0.31)], m["terracotta"], segs=14, at=(-0.4 + k * 0.2, 0.0, 0)))
    return [join(parts, "PottingTable")]


def build_wind_chime(m):
    """Hangs from the ceiling: origin at the hook. Its tubes ("Chime") sway."""
    brass = m["brass"]
    parts = [lathe("Hook", [(0.012, -0.03), (0.015, 0.0)], brass, segs=10, top=True)]
    parts.append(tube("Chain", [(0, 0, -0.02), (0, 0, -0.22)], 0.003, 0.003, brass, sides=4))
    holder = join(parts, "Hanger")
    chime = [lathe("Crown", [(0.09, -0.24), (0.1, -0.225), (0.09, -0.21), (0.03, -0.2)], brass, segs=20, top=True)]
    for i in range(6):
        a = i * math.pi / 3
        chime.append(tube("String", [(0, 0, -0.205), (math.cos(a) * 0.09, math.sin(a) * 0.09, -0.23)], 0.0015, 0.0015, m["cord"], sides=3))
    colors = ["#9fd8d1", "#f2c46b", "#c7a6e8", "#f29b8c", "#a9d48a", "#8fb8ef"]
    for i in range(6):
        a = i * math.pi / 3 + math.pi / 6
        x, y = math.cos(a) * 0.07, math.sin(a) * 0.07
        length = 0.22 + 0.05 * (i % 3)
        chime.append(tube("Thread", [(x, y, -0.24), (x, y, -0.27)], 0.0012, 0.0012, m["cord"], sides=3))
        chime.append(tube("Tube", [(x, y, -0.27), (x, y, -0.27 - length)], 0.011, 0.011, brass, sides=8, cap=True))
    chime.append(tube("Clapper", [(0, 0, -0.205), (0, 0, -0.4)], 0.0012, 0.0012, m["cord"], sides=3))
    chime.append(lathe("Disc", [(0.03, -0.41), (0.032, -0.4), (0.03, -0.39)], mat("ChimeGlass", "#9fd8d1", 0.1, emit="#9fd8d1", strength=0.3, alpha=0.8),
                       segs=16, top=True))
    chime.append(tube("SailString", [(0, 0, -0.41), (0, 0, -0.52)], 0.0012, 0.0012, m["cord"], sides=3))
    for i, c in enumerate(colors[:3]):
        chime.append(box("Glass", (0.05, 0.004, 0.06), (0, 0, -0.55 - i * 0.065), mat("Sail" + c, c, 0.1, emit=c, strength=0.35, alpha=0.75), rot=(0, 0, i * 0.4)))
    return [holder, join(chime, "Chime")]


def build_fairy_lights(m):
    """A garland swag 2.4 m long (origin at its middle, at hook height,
    sagging 0.35 m): warm bulbs ("Glow")."""
    wire = mat("Wire", "#3b3a33", 0.6)
    L, sag = 2.4, 0.35
    pts = [(L * (t - 0.5), 0, -sag * 4 * t * (1 - t)) for t in (i / 24 for i in range(25))]
    parts = [tube("Wire", pts, 0.003, 0.003, wire, sides=4)]
    for x in (-L / 2, L / 2):
        parts.append(blob("Hook", (x, 0, 0.005), (0.012, 0.012, 0.012), m["brass"], 6, 4))
    holder = join(parts, "Garland")
    bulb = mat("Bulb", "#fff0c4", 0.3, emit="#ffc46b", strength=4.0)
    bulbs = []
    for i in range(1, 16):
        t = i / 16
        x, z = L * (t - 0.5), -sag * 4 * t * (1 - t)
        bulbs.append(tube("Cap", [(x, 0, z - 0.004), (x, 0, z - 0.014)], 0.004, 0.004, m["brass"], sides=5))
        bulbs.append(blob("Bulb", (x, 0, z - 0.03), (0.011, 0.011, 0.018), bulb, 8, 5))
    return [holder, join(bulbs, "Glow")]


def build_glass_lantern(m):
    """A glass lantern with a candle: 0.18 x 0.18 x 0.42 m."""
    frame = m["black_metal"]
    parts = [box("Base", (0.18, 0.18, 0.025), (0, 0, 0.0125), frame), box("Roof", (0.19, 0.19, 0.02), (0, 0, 0.33), frame)]
    parts.append(lathe("Cap", [(0.08, 0.34), (0.02, 0.39)], frame, segs=4, bottom=True, top=True))
    parts.append(lathe("Ring", [(0.03, 0.4), (0.034, 0.41), (0.03, 0.42)], frame, segs=10, bottom=False))
    for x in (-0.085, 0.085):
        for y in (-0.085, 0.085):
            parts.append(box("Bar", (0.012, 0.012, 0.31), (x, y, 0.17), frame))
    glass = mat("LanternGlass", "#f6efe0", 0.05, alpha=0.25)
    for side in range(4):
        a = side * math.pi / 2
        parts.append(box("Pane", (0.16, 0.003, 0.3), (math.cos(a + math.pi / 2) * 0.083, math.sin(a + math.pi / 2) * 0.083, 0.175), glass, rot=(0, 0, a)))
    body = join(parts, "Lantern")
    candle = [lathe("Candle", [(0.03, 0.025), (0.03, 0.13), (0.026, 0.135)], mat("Wax", "#f3ead6", 0.6), segs=14, top=True)]
    candle.append(blob("Flame", (0, 0, 0.16), (0.009, 0.009, 0.022), mat("Flame", "#ffd27a", 0.2, emit="#ffae3d", strength=6.0), 8, 5))
    return [body, join(candle, "Glow")]


# ------------------------------------------------- propagation & mascot ---

def build_propagation_vase(m):
    """A small glass bud vase of water for a cutting on the windowsill.
    Nodes Godot drives: CuttingHeart / CuttingMonstera / CuttingBlade /
    CuttingFern (one
    shown, by species) and Roots (grows with rooting progress)."""
    glass = mat("VaseGlass", "#d9efe9", 0.05, alpha=0.35)
    water = mat("Water", "#bfe6ea", 0.05, alpha=0.45)
    vase = [lathe("Vase", [(0.03, 0.0), (0.04, 0.01), (0.045, 0.05), (0.04, 0.09), (0.022, 0.12), (0.02, 0.14), (0.024, 0.145)], glass, segs=20)]
    vase.append(lathe("Water", [(0.036, 0.004), (0.041, 0.05), (0.036, 0.085)], water, segs=20, top=True))
    vase.append(tube("Twine", [(math.cos(a) * 0.0215, math.sin(a) * 0.0215, 0.125) for a in (2 * math.pi * i / 16 for i in range(17))], 0.003, 0.003,
                     m["cord"], sides=4))
    objs = [join(vase, "Vase")]
    # Cuttings: a node stem rising out of the water with its leaves.
    stem = [(0.004, 0.0, 0.03), (0.0, 0.0, 0.12), (-0.01, 0.0, 0.2)]
    heart = [tube("Stem", stem, 0.004, 0.003, m["stem"], sides=5)]
    heart.append(heart_leaf("Leaf", (-0.01, 0, 0.2), 0.3, 0.09, m, 0.7, 0.8))
    heart.append(heart_leaf("Leaf", (-0.004, 0, 0.16), 3.3, 0.07, m, 0.5, 0.7))
    objs.append(join(heart, "CuttingHeart"))
    mon = [tube("Stem", [(0.004, 0.0, 0.03), (0.0, 0.0, 0.13), (-0.02, 0.0, 0.22)], 0.005, 0.004, m["stem"], sides=5)]
    mon.append(monstera_leaf("Leaf", (-0.02, 0, 0.22), 0.4, 0.16, m, 0.5, 0.9))
    objs.append(join(mon, "CuttingMonstera"))
    sword = lambda u: max(0.03, (0.6 + 0.4 * math.sin(math.pi * min(1, u * 1.4))) * (1 - u) ** 0.5)
    blade = [leaf("Blade", (0, 0, 0.03), 0.0, 0.2, 0.025, sword, [mat("SnakeBand", "#3d6b3f", 0.4), mat("SnakeEdge", "#d8c45a", 0.45)],
                  pitch=math.pi / 2 - 0.05, droop=0.1, fold=0.3, nu=8, nv=4, pick=lambda u, v: 1 if abs(v) > 0.8 else 0)]
    objs.append(join(blade, "CuttingBlade"))
    fern = []
    for i in range(3):
        fern_frond(fern, Vector((0, 0, 0.03)), i * 2.1, 0.17, m, m["leaf_light"], pitch=1.25, droop=1.2)
    objs.append(join(fern, "CuttingFern"))
    # Roots: white threads curling down in the water (scaled by progress).
    root = mat("Root", "#f3ead8", 0.7)
    roots = []
    random.seed(77)
    for i in range(6):
        a = i * math.pi / 3 + random.uniform(-0.3, 0.3)
        pts = [(0.0, 0.0, 0.035), (math.cos(a) * 0.012, math.sin(a) * 0.012, 0.025), (math.cos(a) * 0.025, math.sin(a) * 0.025, 0.012),
               (math.cos(a + 0.4) * 0.03, math.sin(a + 0.4) * 0.03, 0.006)]
        roots.append(tube("Root", pts, 0.0022, 0.0012, root, sides=4))
    r = join(roots, "Roots")
    objs.append(r)
    return objs


def build_leaf_spirit(m):
    """Pousse, the shop's leaf spirit: a round, softly glowing little body,
    a sprout on its head, leaf arms and big dark eyes. Floats (no legs).
    Nodes: Body (bobs), Sprout (sways), Glow (cheeks and belly light)."""
    skin = mat("SpiritSkin", "#cfeec0", 0.45, emit="#bff5b0", strength=0.25)
    belly = mat("SpiritBelly", "#f4fbe9", 0.5, emit="#eaffd8", strength=0.35)
    eye = mat("SpiritEye", "#1e2a24", 0.2)
    shine = mat("SpiritShine", "#ffffff", 0.1, emit="#ffffff", strength=1.0)
    blush = mat("SpiritBlush", "#f6a9a0", 0.6)
    body = [blob("Body", (0, 0, 0.16), (0.11, 0.1, 0.12), skin, 16, 10)]
    body.append(blob("Belly", (0, -0.065, 0.14), (0.07, 0.04, 0.075), belly, 12, 8))
    for side in (-1, 1):
        body.append(blob("Eye", (side * 0.04, -0.09, 0.19), (0.018, 0.012, 0.024), eye, 10, 6))
        body.append(blob("Shine", (side * 0.04 + 0.006, -0.101, 0.2), (0.006, 0.004, 0.006), shine, 6, 4))
        body.append(blob("Blush", (side * 0.065, -0.08, 0.16), (0.016, 0.006, 0.01), blush, 8, 4))
        # Leaf arms.
        body.append(leaf("Arm", (side * 0.1, -0.01, 0.14), -side * math.pi / 2, 0.07, 0.03, lambda u: max(0.05, math.sin(math.pi * u) ** 0.8),
                         [m["leaf_light"]], pitch=-0.4, droop=0.3, fold=0.2, nu=5, nv=4))
    body.append(lathe("Mouth", [(0.008, 0.0), (0.01, 0.002)], eye, segs=8, bottom=True, at=(0, -0.097, 0.165)))
    # A little tail wisp.
    body.append(blob("Wisp", (0, 0.05, 0.06), (0.04, 0.05, 0.05), skin, 10, 6))
    objs = [join(body, "Body")]
    sprout = [tube("Stalk", bezier((0, 0, 0.27), (0.0, 0.0, 0.31), (0.015, 0.0, 0.34), 5), 0.006, 0.004, m["stem"], sides=5)]
    for side in (-1, 1):
        sprout.append(leaf("SproutLeaf", (0.015, 0, 0.34), side * math.pi / 2, 0.08, 0.035, lambda u: max(0.05, math.sin(math.pi * u) ** 0.7),
                           [m["leaf_mid"], m["leaf_light"]], pitch=0.5, droop=0.9, fold=0.25, nu=6, nv=4, pick=lambda u, v: 1 if abs(v) < 0.15 else 0))
    sprout.append(blob("Bud", (0.015, 0, 0.35), (0.012, 0.012, 0.016), mat("SproutBud", "#ffe9a3", 0.3, emit="#ffd56a", strength=1.5), 8, 5))
    objs.append(join(sprout, "Sprout"))
    return objs


# ------------------------------------------------- charms & night bloom ---

def build_pot_charms(m):
    """Little charms hung on a pot's rim (origin at the hook): Bell (brass
    bell), Quartz (a quartz point), Ribbon (a runic ribbon). Godot shows one."""
    brass = m["brass"]
    cord = mat("CharmCord", "#7a4b2a", 0.8)
    bell = [tube("Cord", [(0, 0, 0), (0, 0, -0.03)], 0.0015, 0.0015, cord, sides=4)]
    bell.append(lathe("Bell", [(0.004, -0.03), (0.012, -0.034), (0.016, -0.045), (0.02, -0.058), (0.022, -0.062)], brass, segs=14, bottom=False))
    bell.append(blob("Clapper", (0, 0, -0.063), (0.005, 0.005, 0.005), brass, 6, 4))
    quartz_mat = mat("Quartz", "#f2ecff", 0.05, emit="#d9ccff", strength=0.8, alpha=0.85)
    quartz = [tube("Cord", [(0, 0, 0), (0, 0, -0.025)], 0.0015, 0.0015, cord, sides=4)]
    quartz.append(lathe("Cap", [(0.006, -0.025), (0.008, -0.03)], brass, segs=8, bottom=False, top=True))
    quartz.append(tube("Point", [(0, 0, -0.03), (0, 0, -0.06), (0, 0, -0.075)], 0.009, 0.001, quartz_mat, sides=6, cap=True))
    ribbon_mat = mat("RuneRibbon", "#5d3f8a", 0.7)
    rune = mat("Rune", "#f3d58a", 0.4, emit="#ffd56a", strength=1.2)
    ribbon = [tube("Knot", [(0, 0, 0), (0, 0, -0.012)], 0.004, 0.004, ribbon_mat, sides=5)]
    for side in (-1, 1):
        tail = [(0, 0, -0.01), (side * 0.01, 0.002, -0.04), (side * 0.006, 0.0, -0.075)]
        ribbon.append(leaf("Tail", (0, 0, -0.01), 0.0, 0.07, 0.008, lambda u: 1.0, [ribbon_mat], pitch=-math.pi / 2 + side * 0.25, droop=0.0, fold=0.0, nu=4, nv=1))
        for k in range(2):
            ribbon.append(box("Rune", (0.006, 0.002, 0.006), (side * (0.004 + 0.006 * k), -0.002, -0.03 - 0.018 * k), rune))
    return [join(bell, "Bell"), join(quartz, "Quartz"), join(ribbon, "Ribbon")]


def build_star_fern(m):
    """Fougère Étoilée, a night bloomer: silver-blue fronds in a dark glazed
    pot, with star-shaped flowers ("Blooms", opened by Godot at dusk)."""
    glaze = mat("NightGlaze", "#2c3550", 0.25)
    parts, soil = pot_ceramic(m, glaze, r=0.15, h=0.24)
    frond_mat = mat("StarFrond", "#6f93a6", 0.5)
    random.seed(121)
    for i in range(10):
        yaw = i * 2 * math.pi / 10 + random.uniform(-0.2, 0.2)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        fern_frond(parts, Vector((0, 0, soil + 0.02)) + d * 0.03, yaw, random.uniform(0.3, 0.42), m, frond_mat,
                   pitch=random.uniform(0.9, 1.3), droop=random.uniform(1.4, 2.0))
    star_mat = mat("StarBloom", "#e8f2ff", 0.3, emit="#9fd2ff", strength=2.5)
    heart = mat("StarHeart", "#fff3b0", 0.3, emit="#ffe08a", strength=3.0)
    blooms = []
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.3
        c = Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, soil + 0.32 + 0.05 * (i % 2)))
        blooms.append(tube("Stalk", [Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, soil)), c], 0.003, 0.002, m["stem"], sides=4))
        for k in range(5):
            pa = k * 2 * math.pi / 5
            blooms.append(leaf("Petal", c, pa - math.pi / 2, 0.035, 0.012, lambda u: max(0.05, math.sin(math.pi * u) ** 0.6), [star_mat],
                               pitch=0.35, droop=0.3, fold=0.1, nu=4, nv=2))
        blooms.append(blob("Heart", c + Vector((0, 0, 0.004)), (0.008, 0.008, 0.006), heart, 6, 4))
    return [join(parts, "StarFern"), join(blooms, "Blooms")]


# ------------------------------------------- infusion & terrarium kit ---

def jar(parts, at, fill_mat, label_color, contents=None):
    glass = mat("JarGlass", "#e8f4f0", 0.05, alpha=0.3)
    x, y, z = at
    parts.append(lathe("Jar", [(0.03, 0.0), (0.034, 0.008), (0.034, 0.075), (0.026, 0.085), (0.026, 0.095)], glass, segs=16, at=at))
    parts.append(lathe("Fill", [(0.029, 0.004), (0.031, 0.05)], fill_mat, segs=16, top=True, at=at))
    parts.append(lathe("Lid", [(0.028, 0.095), (0.029, 0.11)], mat("Cork", "#b58a5a", 0.9), segs=12, top=True, bottom=False, at=at))
    parts.append(lathe("Label", [(0.0345, 0.03), (0.0345, 0.06)], mat("Label" + label_color, label_color, 0.9), segs=16, bottom=False, at=at))
    if contents:
        contents(parts, x, y, z)


def build_infusion_station(m):
    """A small brewing corner for the counter: a wooden tray, a copper
    kettle on a brass spirit burner, three ingredient jars (moon mint,
    golden petals, rain water) and a teacup. 0.5 x 0.28 m."""
    parts = [box("Tray", (0.5, 0.28, 0.02), (0, 0, 0.01), m["oak"])]
    for side in (-1, 1):
        parts.append(box("Rim", (0.5, 0.012, 0.03), (0, side * 0.134, 0.025), m["oak_dark"]))
    # Burner and kettle.
    bx = -0.12
    parts.append(lathe("Burner", [(0.05, 0.02), (0.055, 0.03), (0.05, 0.05), (0.03, 0.06)], m["brass"], segs=16, top=True, at=(bx, 0, 0)))
    for k in range(3):
        a = k * 2 * math.pi / 3
        parts.append(tube("Stand", [(bx + math.cos(a) * 0.05, math.sin(a) * 0.05, 0.05), (bx + math.cos(a) * 0.06, math.sin(a) * 0.06, 0.1)], 0.004, 0.004, m["black_metal"], sides=4))
    parts.append(blob("Flame", (bx, 0, 0.075), (0.01, 0.01, 0.02), mat("BurnerFlame", "#9fd2ff", 0.2, emit="#7fb8ff", strength=4.0), 6, 4))
    parts.append(lathe("Kettle", [(0.03, 0.1), (0.06, 0.12), (0.065, 0.15), (0.055, 0.18), (0.025, 0.2), (0.02, 0.205)], m["copper"], segs=20, at=(bx, 0, 0)))
    parts.append(blob("Knob", (bx, 0, 0.212), (0.012, 0.012, 0.01), m["oak_dark"], 8, 5))
    parts.append(tube("Spout", [(bx + 0.05, 0, 0.13), (bx + 0.09, 0, 0.16), (bx + 0.11, 0, 0.19)], 0.01, 0.005, m["copper"], sides=6))
    parts.append(tube("Handle", bezier((bx - 0.05, 0, 0.17), (bx - 0.1, 0, 0.21), (bx - 0.04, 0, 0.2), 6), 0.006, 0.006, m["oak_dark"], sides=5))
    # Ingredient jars.
    mint = mat("MoonMint", "#7fd6a8", 0.5, emit="#7fe8b8", strength=0.4)
    petal = mat("GoldPetal", "#f2c45a", 0.4, emit="#ffc64a", strength=0.5)
    rain = mat("RainWater", "#a9d6f2", 0.05, alpha=0.6)
    jar(parts, (0.06, -0.06, 0.02), mint, "#e7f2e0")
    jar(parts, (0.14, -0.06, 0.02), petal, "#f6ecd2")
    jar(parts, (0.22, -0.06, 0.02), rain, "#e1ecf6")
    # A teacup on its saucer.
    parts.append(lathe("Saucer", [(0.005, 0.02), (0.045, 0.025), (0.05, 0.03)], m["cream"], segs=16, at=(0.15, 0.07, 0)))
    parts.append(lathe("Cup", [(0.022, 0.03), (0.03, 0.04), (0.034, 0.07)], m["cream"], segs=16, at=(0.15, 0.07, 0)))
    parts.append(lathe("Tea", [(0.031, 0.062), (0.0, 0.063)], mat("Tea", "#a8652a", 0.2), segs=16, bottom=False, at=(0.15, 0.07, 0)))
    return [join(parts, "InfusionStation")]


def build_terrarium_kit(m):
    """Parts of a glass terrarium, each a node Godot shows or hides:
    Glass, Gravel_Dark/Sand/White, Moss_Deep/Light, Plant_Fern/Cactus/
    Succulent/Ivy/Moss (built at the origin; Godot moves them to a slot),
    Top_Crystal/Mushroom."""
    objs = []
    glass = mat("TerrariumGlass", "#e6f5f2", 0.03, alpha=0.22)
    brass = m["brass"]
    g = [lathe("Glass", [(0.11, 0.0), (0.13, 0.03), (0.14, 0.1), (0.12, 0.17), (0.07, 0.22), (0.05, 0.24)], glass, segs=24, bottom=True)]
    g.append(lathe("Base", [(0.115, -0.005), (0.12, 0.01), (0.115, 0.015)], brass, segs=24, bottom=True))
    g.append(lathe("Neck", [(0.052, 0.235), (0.056, 0.25)], brass, segs=16, bottom=False, top=True))
    objs.append(join(g, "Glass"))
    for name, color in (("Gravel_Dark", "#4a4744"), ("Gravel_Sand", "#e2c58e"), ("Gravel_White", "#e9e6df")):
        stones = mat(name, color, 0.9)
        objs.append(join([lathe(name, [(0.112, 0.003), (0.125, 0.03), (0.12, 0.035), (0.0, 0.036)], stones, segs=20, wobble=lambda a, k: 1.0 + 0.02 * math.sin(a * 13))], name))
    for name, color in (("Moss_Deep", "#3f6b30"), ("Moss_Light", "#88b05a")):
        moss = mat(name, color, 0.95)
        objs.append(join([lathe(name, [(0.125, 0.035), (0.11, 0.055), (0.06, 0.065), (0.0, 0.068)], moss, segs=20, bottom=False, top=True,
                                wobble=lambda a, k: 1.0 + 0.04 * math.sin(a * 7 + k))], name))
    z0 = 0.06
    fern = []
    for i in range(6):
        yaw = i * math.pi / 3
        fern_frond(fern, Vector((0, 0, z0)), yaw, 0.09, m, m["leaf_light"], pitch=1.2, droop=1.6)
    objs.append(join(fern, "Plant_Fern"))
    cactus = [lathe("Cactus", [(0.012, z0), (0.018, z0 + 0.03), (0.016, z0 + 0.07), (0.0, z0 + 0.08)], mat("CactusGreen", "#5f9a5a", 0.6), segs=8, top=False,
                    wobble=lambda a, k: 1.0 + 0.15 * abs(math.sin(a * 4)))]
    cactus.append(blob("Flower", (0, 0, z0 + 0.082), (0.008, 0.008, 0.006), mat("CactusFlower", "#f28aa8", 0.5), 6, 4))
    objs.append(join(cactus, "Plant_Cactus"))
    succ = []
    for ring, (n, r, tilt) in enumerate(((5, 0.012, 0.6), (5, 0.02, 1.0), (6, 0.026, 1.3))):
        for k in range(n):
            a = k * 2 * math.pi / n + ring * 0.3
            succ.append(leaf("Rosette", (math.cos(a) * r * 0.3, math.sin(a) * r * 0.3, z0), a - math.pi / 2, 0.03 + ring * 0.006, 0.012,
                             lambda u: max(0.05, math.sin(math.pi * min(1, u * 1.1)) ** 0.6), [mat("Succulent", "#9cc7a8", 0.4)],
                             pitch=tilt, droop=0.2, fold=0.3, nu=4, nv=2))
    objs.append(join(succ, "Plant_Succulent"))
    ivy = []
    random.seed(140)
    for i in range(3):
        a = i * 2.1
        d = Vector((math.cos(a), math.sin(a), 0))
        ivy.append(tube("Vine", bezier((0, 0, z0), d * 0.03 + Vector((0, 0, z0 + 0.04)), d * 0.06 + Vector((0, 0, z0 + 0.01)), 5), 0.002, 0.0015, m["stem"], sides=3))
        for k in range(3):
            p = d * (0.015 + k * 0.018) + Vector((0, 0, z0 + 0.03 - k * 0.006))
            ivy.append(heart_leaf("Leaf", p, a + k, 0.025, m, 0.6, 0.6))
    objs.append(join(ivy, "Plant_Ivy"))
    objs.append(join([blob("MossBall", (0, 0, z0 + 0.02), (0.025, 0.025, 0.02), mat("MossBallGreen", "#5d8f3c", 0.95), 10, 6)], "Plant_Moss"))
    crystal(c := [], (0, 0, z0), "#c9b5ff", 0.05, 8)
    objs.append(join(c, "Top_Crystal"))
    shroom = []
    cap = mat("GlowCap", "#9fe8ff", 0.3, emit="#6fd8ff", strength=2.0)
    for k, (x, y, h) in enumerate(((0.0, 0.0, 0.05), (0.02, 0.012, 0.035), (-0.018, 0.01, 0.03))):
        shroom.append(tube("ShroomStem", [(x, y, z0), (x, y, z0 + h)], 0.004, 0.003, mat("ShroomStem", "#f1ead8", 0.6), sides=5))
        shroom.append(lathe("Cap", [(0.016 - k * 0.003, z0 + h - 0.004), (0.012 - k * 0.002, z0 + h + 0.004), (0.0, z0 + h + 0.008)], cap, segs=10, at=(x, y, 0)))
    objs.append(join(shroom, "Top_Mushroom"))
    return objs


# ------------------------------------- signage, music, soils, wall art ---

def build_chalkboard(m):
    """An A-frame chalkboard for the pavement-cafe look, 0.62 x 0.4 x 1.05 m.
    Godot writes on it (Label3D); the slate faces +Y-front (Godot +Z)."""
    wood = m["oak"]
    slate = mat("Slate", "#2b302d", 0.85)
    chalk = mat("Chalk", "#efeee6", 0.9)
    parts = []
    lean = 0.2
    for side in (-1, 1):
        # Two legs per panel, the panels leaning together at the top.
        for x in (-0.29, 0.29):
            parts.append(tube("Leg", [(x, side * 0.2, 0.0), (x, side * 0.02, 1.02)], 0.018, 0.016, wood, sides=6))
    for side in (-1, 1):
        panel = box("Slate", (0.52, 0.015, 0.72), (0, side * 0.12, 0.6), slate, rot=(side * -lean, 0, 0))
        parts.append(panel)
        parts.append(box("FrameTop", (0.56, 0.02, 0.03), (0, side * 0.055, 0.97), wood, rot=(side * -lean, 0, 0)))
        parts.append(box("FrameBottom", (0.56, 0.02, 0.03), (0, side * 0.185, 0.25), wood, rot=(side * -lean, 0, 0)))
    parts.append(box("ChalkTray", (0.5, 0.04, 0.015), (0, -0.2, 0.235), wood))
    parts.append(box("ChalkStick", (0.07, 0.012, 0.012), (0.12, -0.2, 0.25), chalk))
    # Little chalk doodles: a leaf in each top corner.
    for x in (-0.2, 0.2):
        parts.append(leaf("Doodle", (x, -0.135, 0.86), 0.0, 0.06, 0.02, lambda u: max(0.05, math.sin(math.pi * u)), [chalk],
                          pitch=0.3 if x < 0 else 2.8, droop=0.0, fold=0.0, nu=4, nv=2, roll=-lean))
    return [join(parts, "Chalkboard")]


def build_record_player(m):
    """A vintage gramophone: a wooden case with a turntable, a vinyl record
    ("Record", turned by Godot), a tonearm and a brass horn. 0.42 m wide."""
    wood = mat("Walnut", "#6b4429", 0.55)
    brass = m["brass"]
    parts = [box("Case", (0.36, 0.36, 0.14), (0, 0, 0.07), wood)]
    parts.append(box("Plinth", (0.38, 0.38, 0.02), (0, 0, 0.01), mat("WalnutDark", "#4a2e1c", 0.6)))
    parts.append(lathe("Platter", [(0.15, 0.14), (0.152, 0.148), (0.0, 0.15)], m["black_metal"], segs=28, bottom=False, top=False))
    parts.append(tube("Crank", [(0.18, 0.05, 0.08), (0.24, 0.05, 0.08), (0.24, 0.05, 0.06)], 0.006, 0.006, brass, sides=5))
    parts.append(blob("CrankKnob", (0.24, 0.05, 0.05), (0.012, 0.012, 0.016), wood, 6, 4))
    # Tonearm and the horn rising behind.
    parts.append(lathe("ArmBase", [(0.02, 0.14), (0.018, 0.17)], brass, segs=10, top=True, at=(0.13, 0.12, 0)))
    parts.append(tube("Arm", [(0.13, 0.12, 0.17), (0.06, 0.06, 0.175), (0.02, 0.0, 0.16)], 0.006, 0.005, brass, sides=6))
    horn = [(0.025, 0.0), (0.03, 0.08), (0.045, 0.16), (0.08, 0.24), (0.15, 0.3), (0.2, 0.32)]
    h = lathe("Horn", horn, brass, segs=24, bottom=False)
    h.rotation_euler = (math.radians(-55), 0, math.radians(30))
    h.location = (-0.06, 0.1, 0.2)
    parts.append(h)
    parts.append(tube("HornNeck", [(0.13, 0.12, 0.16), (0.02, 0.14, 0.22), (-0.04, 0.1, 0.22)], 0.014, 0.022, brass, sides=8))
    body = join(parts, "Gramophone")
    vinyl = mat("Vinyl", "#151517", 0.25)
    label = mat("RecordLabel", "#c9a34e", 0.5)
    record = [lathe("Record", [(0.135, 0.15), (0.0, 0.152)], vinyl, segs=28, bottom=True, top=False)]
    record.append(lathe("Label", [(0.04, 0.1525), (0.0, 0.153)], label, segs=16, bottom=True, top=False))
    return [body, join(record, "Record")]


def build_soil_bags(m):
    """Three bags of special potting mixes for the workbench, labelled by
    colour: Tropical (green), Mineral sand (ochre), Fairy humus (violet,
    with glowing specks). 0.6 m wide."""
    parts = []
    specs = [("Tropical", "#5f8a4a", "#e8f0dc", -0.2), ("Mineral", "#c9a46a", "#f4ead2", 0.0), ("Fairy", "#5a3f7a", "#ecdff7", 0.2)]
    for name, bag_color, label_color, x in specs:
        sack = mat("Bag" + name, bag_color, 0.9)
        parts.append(blob("Bag", (x, 0, 0.14), (0.085, 0.06, 0.14), sack, 12, 8))
        parts.append(lathe("Fold", [(0.07, 0.25), (0.05, 0.3), (0.03, 0.31)], sack, segs=12, bottom=False, top=True, at=(x, 0, 0)))
        parts.append(box("Label", (0.1, 0.004, 0.08), (x, -0.062, 0.15), mat("BagLabel" + name, label_color, 0.9)))
        parts.append(box("Stripe", (0.1, 0.0045, 0.014), (x, -0.063, 0.12), sack))
    spill = mat("FairyHumus", "#3b2a4a", 0.95)
    parts.append(blob("Spill", (0.25, -0.08, 0.008), (0.06, 0.04, 0.01), spill, 10, 4))
    glow = mat("FairySpeck", "#e9d2ff", 0.3, emit="#c79bff", strength=3.0)
    random.seed(150)
    for k in range(9):
        parts.append(blob("Speck", (0.2 + random.uniform(-0.06, 0.08), -0.065 + random.uniform(-0.02, 0.02), 0.18 + random.uniform(-0.05, 0.08)),
                          (0.005, 0.005, 0.005), glow, 5, 3))
    return [join(parts, "SoilBags")]


def build_brass_mirror(m):
    """A round mirror in a brass sunburst frame, on the wall (origin at the
    bottom of the frame, on the wall plane, facing +Y-front). 0.55 m."""
    brass = m["brass"]
    glass = mat("Mirror", "#dfe8ea", 0.02, metal=1.0)
    c = (0, -0.03, 0.3)
    parts = []
    disc = lathe("Mirror", [(0.0, 0.0), (0.19, 0.0)], glass, segs=32, bottom=False)
    disc.rotation_euler = (math.radians(90), 0, 0)
    disc.location = (0, -0.035, 0.3)
    parts.append(disc)
    ring = tube("Rim", [(math.cos(a) * 0.2, -0.03, 0.3 + math.sin(a) * 0.2) for a in (2 * math.pi * i / 32 for i in range(33))], 0.014, 0.014, brass, sides=8)
    parts.append(ring)
    for i in range(16):
        a = 2 * math.pi * i / 16
        r0, r1 = 0.22, 0.27 if i % 2 else 0.25
        parts.append(tube("Ray", [(math.cos(a) * r0, -0.02, 0.3 + math.sin(a) * r0), (math.cos(a) * r1, -0.02, 0.3 + math.sin(a) * r1)], 0.006, 0.003, brass, sides=4, cap=True))
    parts.append(box("Hanger", (0.04, 0.02, 0.04), (0, -0.01, 0.6), brass))
    return [join(parts, "BrassMirror")]


def build_ivy_garland(m):
    """An ivy swag with warm string lights, hung on a wall (origin at its
    middle top, on the wall plane). 1.4 m wide. Bulbs: "Glow"."""
    L, sag = 1.4, 0.22
    pts = [(L * (t - 0.5), -0.04, 0.4 - sag * 4 * t * (1 - t)) for t in (i / 16 for i in range(17))]
    parts = [tube("Vine", pts, 0.006, 0.006, m["stem"], sides=4)]
    random.seed(160)
    for k in range(26):
        t = (k + 0.5) / 26
        x, y, z = L * (t - 0.5), -0.05, 0.4 - sag * 4 * t * (1 - t)
        parts.append(heart_leaf("Leaf", (x + random.uniform(-0.02, 0.02), y, z + random.uniform(-0.02, 0.02)), random.uniform(0, 6.28),
                                random.uniform(0.045, 0.065), m, random.uniform(-0.5, 0.6), 0.5, mats=[m["leaf"], m["leaf_mid"]]))
    for side in (-1, 1):
        parts.append(tube("Tail", [(side * L * 0.5, -0.05, 0.4), (side * L * 0.52, -0.06, 0.2), (side * L * 0.5, -0.06, 0.05)], 0.004, 0.003, m["stem"], sides=3))
        for k in range(4):
            parts.append(heart_leaf("Leaf", (side * L * 0.51, -0.06, 0.32 - k * 0.07), side * 1.2 + k, 0.05, m, 0.2, 0.6))
    holder = join(parts, "IvyGarland")
    bulb = mat("Bulb", "#fff0c4", 0.3, emit="#ffc46b", strength=4.0)
    bulbs = []
    for i in range(1, 10):
        t = i / 10
        x, z = L * (t - 0.5), 0.4 - sag * 4 * t * (1 - t)
        bulbs.append(blob("Bulb", (x, -0.07, z - 0.04), (0.012, 0.012, 0.018), bulb, 8, 5))
    return [holder, join(bulbs, "Glow")]


# ------------------------------------ balcony, photos, seeds, music ---

def build_dwarf_olive(m):
    """Olivier nain: a twisted silvery trunk and a crown of narrow grey-green
    leaves, in a weathered terracotta pot."""
    parts, soil = pot_terracotta(m, r=0.16, h=0.26)
    bark = mat("OliveBark", "#8a7d6a", 0.9)
    trunk = bezier((0, 0, soil - 0.02), (0.06, 0.03, soil + 0.3), (-0.02, -0.02, soil + 0.62), 10)
    parts.append(tube("Trunk", trunk, 0.035, 0.016, bark, sides=7))
    parts.append(tube("Branch", bezier(trunk[6], Vector(trunk[6]) + Vector((0.12, 0.02, 0.1)), Vector(trunk[6]) + Vector((0.18, -0.03, 0.2)), 5), 0.014, 0.008, bark, sides=5))
    olive = mat("OliveLeaf", "#7f9a72", 0.55)
    silver = mat("OliveLeafSilver", "#a9b89c", 0.5)
    narrow = lambda u: max(0.04, math.sin(math.pi * u) ** 0.8)
    random.seed(170)
    tops = [Vector(trunk[-1]), Vector(trunk[6]) + Vector((0.18, -0.03, 0.2))]
    for k in range(150):
        c = tops[k % 2]
        p = c + Vector((random.uniform(-0.17, 0.17), random.uniform(-0.17, 0.17), random.uniform(-0.08, 0.14)))
        parts.append(leaf("Leaf", p, random.uniform(0, 6.28), random.uniform(0.05, 0.07), 0.009, narrow, [olive, silver], pitch=random.uniform(-0.3, 0.6),
                          droop=0.2, fold=0.2, nu=3, nv=2, pick=lambda u, v: 1 if v > 0 else 0))
    fruit = mat("Olive", "#3c3a2a", 0.4)
    for k in range(8):
        c = tops[k % 2]
        parts.append(blob("Olive", c + Vector((random.uniform(-0.12, 0.12), random.uniform(-0.12, 0.12), random.uniform(-0.06, 0.06))),
                          (0.009, 0.009, 0.012), fruit, 6, 4))
    return [join(parts, "DwarfOlive")]


def build_enchanted_citrus(m):
    """Agrumes enchantés: a little citrus tree with glossy leaves and softly
    glowing lemons and oranges ("Glow"), in a sage ceramic pot."""
    parts, soil = pot_ceramic(m, m["sage"], r=0.16, h=0.26)
    parts.append(tube("Trunk", bezier((0, 0, soil - 0.02), (0.02, 0, soil + 0.25), (0, 0, soil + 0.42), 6), 0.022, 0.014, m["bark"], sides=6))
    glossy = mat("CitrusLeaf", "#2f6b33", 0.3)
    oval = lambda u: max(0.05, math.sin(math.pi * u) ** 0.7)
    random.seed(180)
    centre = Vector((0, 0, soil + 0.58))
    for k in range(130):
        d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.7, 1))).normalized()
        p = centre + Vector((d.x * 0.2, d.y * 0.2, d.z * 0.16))
        parts.append(leaf("Leaf", p, math.atan2(d.y, d.x) - math.pi / 2, 0.07, 0.03, oval, [glossy], pitch=random.uniform(-0.2, 0.7), droop=0.3,
                          fold=0.15, nu=4, nv=2))
    tree = join(parts, "EnchantedCitrus")
    lemon = mat("GlowLemon", "#ffe36b", 0.35, emit="#ffd23d", strength=1.4)
    orange = mat("GlowOrange", "#ffa142", 0.35, emit="#ff9a2e", strength=1.4)
    fruits = []
    for k in range(10):
        d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.6, 0.8))).normalized()
        p = centre + Vector((d.x * 0.21, d.y * 0.21, d.z * 0.16))
        fruits.append(blob("Fruit", p, (0.026, 0.026, 0.03 if k % 2 else 0.026), lemon if k % 2 else orange, 8, 6))
    return [tree, join(fruits, "Glow")]


def build_star_cactus(m):
    """Cactus étoilé: a round ribbed cactus speckled with tiny stars, and a
    glowing star-shaped flower on top ("Glow")."""
    parts, soil = pot_terracotta(m, r=0.12, h=0.18)
    green = mat("StarCactus", "#5f8f6a", 0.6)
    parts.append(lathe("Cactus", [(0.04, soil), (0.095, soil + 0.04), (0.1, soil + 0.1), (0.08, soil + 0.16), (0.03, soil + 0.19), (0.0, soil + 0.195)],
                       green, segs=32, bottom=False, wobble=lambda a, k: 1.0 + 0.09 * abs(math.sin(a * 4))))
    speck = mat("StarSpeck", "#f4f1dc", 0.7)
    random.seed(190)
    for k in range(24):
        a = random.uniform(0, 2 * math.pi)
        z = random.uniform(0.03, 0.17)
        r = 0.1 * math.sin(math.pi * (z / 0.2) ** 0.8) * (1.0 + 0.09 * abs(math.sin(a * 4))) + 0.004
        parts.append(blob("Speck", (math.cos(a) * r, math.sin(a) * r, soil + z), (0.005, 0.005, 0.005), speck, 4, 3))
    body = join(parts, "StarCactus")
    petal = mat("StarFlower", "#ffd2f0", 0.4, emit="#ff9ad8", strength=1.8)
    flower = []
    top = Vector((0, 0, soil + 0.2))
    for k in range(5):
        flower.append(leaf("Petal", top, k * 2 * math.pi / 5, 0.04, 0.012, lambda u: max(0.05, math.sin(math.pi * u) ** 0.5), [petal], pitch=0.4, droop=0.3, fold=0.1, nu=3, nv=2))
    flower.append(blob("Heart", top + Vector((0, 0, 0.006)), (0.008, 0.008, 0.006), mat("StarHeart2", "#fff3b0", 0.3, emit="#ffe08a", strength=2.0), 6, 4))
    return [body, join(flower, "Glow")]


def build_moon_lavender(m):
    """Lavande lunaire: a tuft of silvery stems with softly glowing violet
    spikes ("Glow"), in a cream ceramic pot."""
    parts, soil = pot_ceramic(m, m["cream"], r=0.14, h=0.2)
    stem = mat("LavenderStem", "#8da38a", 0.6)
    spike = mat("MoonLavender", "#a68ad9", 0.45, emit="#9b7bff", strength=1.2)
    random.seed(200)
    spikes = []
    for k in range(26):
        a = random.uniform(0, 2 * math.pi)
        tilt = random.uniform(0.0, 0.35)
        h = random.uniform(0.28, 0.42)
        base = Vector((math.cos(a) * 0.04, math.sin(a) * 0.04, soil))
        tip = base + Vector((math.cos(a) * math.sin(tilt), math.sin(a) * math.sin(tilt), math.cos(tilt))) * h
        parts.append(tube("Stem", [base, base + (tip - base) * 0.6, tip], 0.003, 0.002, stem, sides=3))
        spikes.append(tube("Spike", [base + (tip - base) * 0.72, tip + (tip - base) * 0.08], 0.011, 0.005, spike, sides=5, cap=True))
    for k in range(14):
        a = random.uniform(0, 2 * math.pi)
        parts.append(leaf("Leaf", (math.cos(a) * 0.03, math.sin(a) * 0.03, soil), a, 0.1, 0.008, lambda u: max(0.04, 1 - u), [stem], pitch=0.9, droop=0.6, fold=0.0, nu=3, nv=1))
    return [join(parts, "MoonLavender"), join(spikes, "Glow")]


def build_balcony_awning(m):
    """A striped canvas awning on brass arms, for the balcony wall (origin
    at the wall, centre bottom; "Canvas" folds in and out). 2 m wide."""
    brass = m["brass"]
    parts = [box("WallBar", (2.0, 0.06, 0.06), (0, -0.03, 0.0), brass)]
    for x in (-0.95, 0.95):
        parts.append(tube("Arm", [(x, -0.03, 0.0), (x, -0.6, -0.25)], 0.012, 0.012, brass, sides=5))
    holder = join(parts, "AwningFrame")
    stripes = []
    for i in range(10):
        c = "#f3ead8" if i % 2 else "#5f8f6a"
        x0 = -1.0 + i * 0.2
        verts = [(x0, -0.02, 0.0), (x0 + 0.2, -0.02, 0.0), (x0 + 0.2, -0.62, -0.26), (x0, -0.62, -0.26)]
        stripes.append(mesh("Stripe", verts, [(0, 1, 2, 3)], [mat("Canvas" + c, c, 0.9)], smooth=False))
    for i in range(10):
        c = "#f3ead8" if i % 2 else "#5f8f6a"
        x0 = -1.0 + i * 0.2
        verts = [(x0, -0.62, -0.26), (x0 + 0.2, -0.62, -0.26), (x0 + 0.15, -0.63, -0.34), (x0 + 0.05, -0.63, -0.34)]
        stripes.append(mesh("Scallop", verts, [(0, 1, 2, 3)], [mat("Canvas" + c, c, 0.9)], smooth=False))
    return [holder, join(stripes, "Canvas")]


def build_polaroid_camera(m):
    """A vintage instant camera for the counter, 0.14 m wide."""
    cream = mat("CameraCream", "#efe6d2", 0.5)
    black = mat("CameraBlack", "#26262a", 0.4)
    parts = [box("Body", (0.14, 0.1, 0.1), (0, 0, 0.05), cream)]
    parts.append(box("Top", (0.14, 0.06, 0.03), (0, 0.02, 0.115), cream))
    parts.append(box("Stripe", (0.142, 0.102, 0.012), (0, 0, 0.07), mat("CameraRainbow", "#e86f5a", 0.5)))
    parts.append(lathe("Lens", [(0.035, 0.0), (0.035, 0.02), (0.028, 0.025), (0.018, 0.028)], black, segs=20, top=True, bottom=False))
    lens = parts[-1]
    lens.rotation_euler = (math.radians(90), 0, 0)
    lens.location = (0, -0.05, 0.05)
    glass = lathe("Glass", [(0.017, 0.028), (0.0, 0.029)], mat("LensGlass", "#4a6a8a", 0.05, metal=0.5), segs=16, bottom=False)
    glass.rotation_euler = (math.radians(90), 0, 0)
    glass.location = (0, -0.05, 0.05)
    parts.append(glass)
    parts.append(box("Flash", (0.04, 0.01, 0.025), (0.045, -0.035, 0.115), mat("FlashGlass", "#f4f6f8", 0.1, emit="#ffffff", strength=0.4)))
    parts.append(lathe("Button", [(0.008, 0.13), (0.008, 0.136)], mat("ShutterRed", "#d6453b", 0.4), segs=8, top=True, bottom=False, at=(-0.045, 0.0, 0)))
    parts.append(box("PhotoSlot", (0.1, 0.004, 0.01), (0, -0.051, 0.012), black))
    parts.append(box("Photo", (0.08, 0.002, 0.07), (0.0, -0.06, -0.02), mat("PhotoPaper", "#fbfaf4", 0.7), rot=(0.4, 0, 0.1)))
    return [join(parts, "PolaroidCamera")]


def build_cork_board(m):
    """A cork pin board for the wall (origin bottom centre, on the wall,
    facing front), 0.9 x 0.6 m; Godot pins the photos onto it."""
    cork = mat("Cork", "#b58a5a", 0.95)
    frame = m["oak"]
    parts = [box("Cork", (0.86, 0.02, 0.56), (0, -0.015, 0.3), cork)]
    for z in (0.01, 0.59):
        parts.append(box("FrameH", (0.9, 0.03, 0.03), (0, -0.02, z), frame))
    for x in (-0.44, 0.44):
        parts.append(box("FrameV", (0.03, 0.03, 0.6), (x, -0.02, 0.3), frame))
    return [join(parts, "CorkBoard")]


def build_seed_packets(m):
    """Seed packets and the courier's parcel: nodes "Parcel" (kraft box with
    twine) and "Packet_Common/Rare/Mystery" (illustrated paper sachets)."""
    kraft = mat("Kraft", "#c49a6c", 0.85)
    twine = m["cord"]
    parcel = [box("Box", (0.36, 0.28, 0.2), (0, 0, 0.1), kraft)]
    parcel.append(box("Lid", (0.37, 0.29, 0.03), (0, 0, 0.205), mat("KraftDark", "#a87e52", 0.85)))
    parcel.append(box("TwineX", (0.375, 0.012, 0.012), (0, 0, 0.222), twine))
    parcel.append(box("TwineY", (0.012, 0.295, 0.012), (0, 0, 0.222), twine))
    parcel.append(box("Label", (0.12, 0.002, 0.07), (0.08, -0.141, 0.12), mat("ParcelLabel", "#f4ecd6", 0.9)))
    parcel.append(leaf("Stamp", (0.0, 0.0, 0.225), 0.4, 0.06, 0.02, lambda u: max(0.05, math.sin(math.pi * u)), [m["leaf_mid"]], pitch=0.0, droop=0.0, fold=0.0, nu=3, nv=2))
    objs = [join(parcel, "Parcel")]
    for name, color, art in (("Common", "#7fb35a", "#f4ecd6"), ("Rare", "#5a7fc4", "#f6e7a6"), ("Mystery", "#5a3f7a", "#e9d2ff")):
        paper = mat("Packet" + name, color, 0.8)
        packet = [box("Paper", (0.09, 0.008, 0.13), (0, 0, 0.065), paper)]
        packet.append(box("Fold", (0.09, 0.01, 0.02), (0, 0.0, 0.135), mat("PacketFold" + name, "#f4ecd6", 0.8)))
        packet.append(box("Window", (0.06, 0.009, 0.06), (0, -0.0005, 0.07),
                          mat("PacketArt" + name, art, 0.6, emit=art if name == "Mystery" else None, strength=0.6)))
        packet.append(leaf("Sprout", (0, -0.006, 0.05), 0.0, 0.04, 0.012, lambda u: max(0.05, math.sin(math.pi * u)), [m["leaf_mid"]],
                           pitch=math.pi / 2 - 0.1, droop=0.3, fold=0.0, nu=3, nv=2))
        o = join(packet, "Packet_" + name)
        objs.append(o)
    return objs


def build_hand_chime(m):
    """Carillon botanique: a little stand holding a wooden-handled hand chime
    of brass bells and leaf-shaped tongues. 0.25 m."""
    brass = m["brass"]
    wood = m["oak_dark"]
    parts = [lathe("Base", [(0.07, 0.0), (0.075, 0.015), (0.06, 0.025)], wood, segs=16, top=True)]
    parts.append(tube("Post", [(0, 0, 0.02), (0, 0, 0.24)], 0.008, 0.008, brass, sides=6))
    parts.append(tube("Hook", bezier((0, 0, 0.24), (0.04, 0, 0.27), (0.07, 0, 0.24), 5), 0.005, 0.005, brass, sides=5))
    frame = join(parts, "ChimeStand")
    chime = [tube("Handle", [(0.07, 0, 0.235), (0.07, 0, 0.19)], 0.006, 0.006, wood, sides=6)]
    chime.append(box("Bar", (0.12, 0.012, 0.012), (0.07, 0, 0.185), brass))
    for k, x in enumerate((0.025, 0.055, 0.085, 0.115)):
        length = 0.07 - k * 0.01
        chime.append(tube("Bell", [(x, 0, 0.18), (x, 0, 0.18 - length)], 0.008, 0.008, brass, sides=8, cap=True))
    return [frame, join(chime, "Chime")]


# ------------------------------------------- quality finish (pipeline) ---

def polish(obj, solid=0.0, bevel=0.0, subdiv=0, smooth_angle=40.0):
    """The pipeline's finish for an asset part: real thickness (Solidify),
    edges that catch the light (Bevel), a light Subdivision and auto
    smoothing by angle. Applied before export."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if solid:
        m = obj.modifiers.new("Solidify", "SOLIDIFY")
        m.thickness = solid
        m.offset = 0.0
    if bevel:
        m = obj.modifiers.new("Bevel", "BEVEL")
        m.width = bevel
        m.segments = 2
        m.limit_method = "ANGLE"
    if subdiv:
        m = obj.modifiers.new("Subdivision", "SUBSURF")
        m.levels = subdiv
        m.render_levels = subdiv
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
    except Exception:
        bpy.ops.object.shade_smooth()
    return obj


def uv_plane(obj):
    """Planar 0-1 UVs over a flat part's X/Z extent (a photo, a label)."""
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    xs = [v.co.x for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    x0, x1, z0, z1 = min(xs), max(xs), min(zs), max(zs)
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv[li].uv = ((co.x - x0) / max(x1 - x0, 1e-6), (co.z - z0) / max(z1 - z0, 1e-6))


def build_rare_bloom(m):
    """The rare golden flower a well-kept plant opens by itself: two rings of
    cupped, thick, softly glowing petals around a textured heart, on a short
    stem with two leaves. ~2-3k triangles, origin at the stem's base."""
    gold = mat("RareBloomPetal", "#ffd27a", 0.38, emit="#ffb648", strength=1.1)
    blush = mat("RareBloomInner", "#ffb36b", 0.4, emit="#ff9a3c", strength=1.3)
    heart = mat("RareBloomHeart", "#e8892f", 0.65)
    pollen = mat("RareBloomPollen", "#fff1a8", 0.5, emit="#ffe27a", strength=2.0)
    petal = lambda u: max(0.06, math.sin(math.pi * min(1.0, u * 1.05)) ** 0.7 * (1 - 0.15 * u))
    parts = [tube("Stem", bezier((0, 0, 0), (0.005, 0, 0.03), (0, 0, 0.06), 6), 0.004, 0.003, m["stem"], sides=6)]
    for side in (-1, 1):
        parts.append(polish(leaf("Leaf", (0, 0, 0.025), side * math.pi / 2, 0.045, 0.016, lambda u: max(0.05, math.sin(math.pi * u) ** 0.8),
                                 [m["leaf_mid"]], pitch=0.4, droop=0.8, fold=0.25, nu=6, nv=4), solid=0.0015))
    for ring, (count, size, pitch, material, rot) in enumerate(((8, 0.05, 0.55, gold, 0.0), (6, 0.036, 0.95, blush, 0.4))):
        for k in range(count):
            p = leaf("Petal", (0, 0, 0.06), k * 2 * math.pi / count + rot, size, size * 0.42, petal, [material], pitch=pitch, droop=-0.35,
                     fold=0.45, nu=7, nv=5)
            parts.append(polish(p, solid=0.0018, subdiv=0))
    parts.append(polish(blob("Heart", (0, 0, 0.066), (0.013, 0.013, 0.009), heart, 12, 8), subdiv=1))
    random.seed(210)
    for k in range(10):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(0.003, 0.011)
        parts.append(blob("Pollen", (math.cos(a) * r, math.sin(a) * r, 0.075), (0.0025, 0.0025, 0.0025), pollen, 6, 4))
    return [join(parts, "RareBloom")]


def build_polaroid_photo(m):
    """A Polaroid print to pin on the cork board: a thick bevelled paper
    frame ("Paper"), a picture window with 0-1 UVs ("Picture", Godot puts
    the photo on it) and a brass-headed push pin ("Pin"). 0.2 x 0.24 m,
    origin at the bottom centre, facing front (-Y in Blender)."""
    paper = mat("PolaroidPaper", "#fbf8ef", 0.75)
    parts = [polish(box("Paper", (0.2, 0.004, 0.24), (0, 0, 0.12), paper), bevel=0.0012)]
    frame = join(parts, "Paper")
    pic = mesh("Picture", [(-0.085, -0.0025, 0.055), (0.085, -0.0025, 0.055), (0.085, -0.0025, 0.225), (-0.085, -0.0025, 0.225)], [(0, 1, 2, 3)],
               [mat("PolaroidPicture", "#8a9a8a", 0.4)], smooth=False)
    uv_plane(pic)
    pin_head = mat("PinHead", "#c8463c", 0.35)
    pin = [polish(lathe("Head", [(0.0, 0.0), (0.011, 0.002), (0.012, 0.007), (0.007, 0.011), (0.0, 0.013)], pin_head, segs=16), subdiv=1)]
    pin.append(lathe("Collar", [(0.004, -0.002), (0.005, 0.0)], m["brass"], segs=10, bottom=False))
    pin.append(tube("Needle", [(0, 0, -0.002), (0, 0, -0.012)], 0.0012, 0.0006, m["black_metal"], sides=5))
    p = join(pin, "Pin")
    p.rotation_euler = (math.radians(90), 0, 0)
    p.location = (0, -0.004, 0.225)
    return [frame, pic, p]


def build_workbench_top(m):
    """The terrarium workbench top: three bevelled oak planks with grain
    grooves and brass corner plates. 0.62 x 0.42 x 0.04 m, origin at the
    bottom centre."""
    oak = mat("BenchOak", "#c99a64", 0.62)
    groove = mat("BenchGroove", "#8a6440", 0.8)
    parts = []
    for i, y in enumerate((-0.14, 0.0, 0.14)):
        parts.append(polish(box("Plank", (0.62, 0.135, 0.04), (0, y, 0.02), oak), bevel=0.004))
    for i, y in enumerate((-0.07, 0.07)):
        parts.append(box("Gap", (0.62, 0.006, 0.006), (0, y, 0.039), groove))
    random.seed(220)
    for k in range(9):
        y = random.choice((-0.14, 0.0, 0.14)) + random.uniform(-0.04, 0.04)
        x0 = random.uniform(-0.28, 0.1)
        parts.append(box("Grain", (random.uniform(0.08, 0.2), 0.003, 0.002), (x0, y, 0.0405), groove))
    for x in (-0.3, 0.3):
        for y in (-0.2, 0.2):
            parts.append(polish(box("Corner", (0.03, 0.03, 0.003), (x, y, 0.0415), m["brass"]), bevel=0.001))
    return [join(parts, "WorkbenchTop")]


def build_placement_ghost(m):
    """The placement preview: a 1 x 1 x 1 m soft, bevelled slab with an
    outlined rim (Godot scales it to the footprint and tints it green or
    red). Origin at the bottom centre."""
    body = mat("GhostBody", "#ffffff", 0.3)
    parts = [polish(box("Ghost", (1.0, 1.0, 1.0), (0, 0, 0.5), body), bevel=0.04, subdiv=0)]
    rim = mat("GhostRim", "#ffffff", 0.2)
    pts = [(0.5, 0.5, 0.01), (-0.5, 0.5, 0.01), (-0.5, -0.5, 0.01), (0.5, -0.5, 0.01), (0.5, 0.5, 0.01)]
    parts.append(tube("Rim", pts, 0.015, 0.015, rim, sides=6))
    return [join(parts, "Ghost")]


# ------------------------------------------------ growth stages (3 x 3) ---
# Each star plant has three models in assets/models/plants/stages/:
#   <id>_0  juvenile (small, rolled-up leaves)
#   <id>_1  mature (ample, cut foliage)
#   <id>_2  enchanted bloom (open buds, bioluminescent petals, golden stamens)
# Nodes Godot animates: "Foliage" (leaves unfurl), "Blooms" (petals open).

def rolled_leaf(name, base, yaw, size, material, pitch=1.3):
    """A young leaf still rolled up like a cigar (strong fold), thick."""
    narrow = lambda u: max(0.05, math.sin(math.pi * min(1, u)) ** 0.9 * (1 - 0.3 * u))
    return polish(leaf(name, base, yaw, size, size * 0.3, narrow, [material], pitch=pitch, droop=0.25, fold=2.2, nu=8, nv=6), solid=0.0015)


def stamens(parts, centre, count, radius, height, gold, seed):
    random.seed(seed)
    for k in range(count):
        a = 2 * math.pi * k / count + random.uniform(-0.2, 0.2)
        tip = Vector(centre) + Vector((math.cos(a) * radius, math.sin(a) * radius, height))
        parts.append(tube("Filament", [Vector(centre), (Vector(centre) + tip) / 2 + Vector((0, 0, height * 0.2)), tip], 0.0012, 0.0008, gold, sides=4))
        parts.append(blob("Anther", tip, (0.0035, 0.0035, 0.005), gold, 6, 4))


# --- Monstera ------------------------------------------------------------

def build_monstera_0(m):
    parts, soil = pot_terracotta(m)
    foliage = []
    heart = lambda u: max(0.05, math.sin(math.pi * min(1.0, u * 0.95 + 0.05)) ** 0.7 * (1.0 - 0.25 * u))
    random.seed(301)
    for i in range(3):
        yaw = i * 2.3
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        tip = Vector((0, 0, soil + random.uniform(0.15, 0.25))) + d * 0.08
        parts.append(tube("Petiole", bezier((0, 0, soil), Vector((0, 0, soil + 0.12)), tip, 6), 0.007, 0.005, m["stem"], sides=6))
        # Young monstera leaves: whole hearts, not yet split.
        foliage.append(polish(leaf("Leaf", tip, yaw, random.uniform(0.15, 0.19), 0.08, heart, [m["leaf_mid"], m["leaf_light"]], pitch=0.5, droop=0.9,
                                   fold=0.2, nu=10, nv=8, pick=lambda u, v: 1 if abs(v) < 0.08 else 0), solid=0.0015))
    tip = Vector((0, 0, soil + 0.3))
    parts.append(tube("Shoot", bezier((0, 0, soil), Vector((0.01, 0, soil + 0.15)), tip, 6), 0.007, 0.005, m["stem"], sides=6))
    foliage.append(rolled_leaf("Rolled", tip, 0.5, 0.14, m["leaf_light"]))
    return [join(parts, "Monstera"), join(foliage, "Foliage")]


def monstera_mature_parts(m, leaves=11, seed=11):
    parts, soil = pot_terracotta(m)
    foliage = []
    random.seed(seed)
    tips = []
    for i in range(leaves):
        yaw = i * 2.4 + random.uniform(-0.2, 0.2)
        reach = random.uniform(0.12, 0.3)
        top = random.uniform(0.35, 0.8)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        tip = Vector((0, 0, soil + top)) + d * reach
        tips.append(tip)
        parts.append(tube("Petiole", bezier((0, 0, soil), Vector((0, 0, soil + top * 0.7)) + d * reach * 0.3, tip, 8), 0.011, 0.007, m["stem"], sides=6))
        foliage.append(polish(monstera_leaf("Leaf", tip, yaw, random.uniform(0.4, 0.55), m, random.uniform(0.25, 0.65), random.uniform(0.8, 1.3)), solid=0.002))
    return parts, foliage, soil


def build_monstera_1(m):
    parts, foliage, soil = monstera_mature_parts(m)
    return [join(parts, "Monstera"), join(foliage, "Foliage")]


def build_monstera_2(m):
    parts, foliage, soil = monstera_mature_parts(m)
    spathe = mat("Spathe", "#f6efdc", 0.45, emit="#fff0c8", strength=0.6)
    glow = mat("SpatheGlow", "#9ff2d6", 0.35, emit="#6fe8c8", strength=2.0)
    spadix = mat("Spadix", "#f2c45a", 0.5, emit="#ffc23d", strength=1.2)
    gold = mat("Stamen", "#ffd66b", 0.4, emit="#ffc64a", strength=2.0)
    blooms = []
    random.seed(302)
    for k in range(3):
        a = k * 2.1 + 0.6
        d = Vector((math.cos(a), math.sin(a), 0))
        base = Vector((0, 0, soil + 0.42 + 0.06 * k)) + d * 0.08
        parts.append(tube("FlowerStalk", [Vector((0, 0, soil)), base - Vector((0, 0, 0.05)), base], 0.008, 0.006, m["stem"], sides=6))
        # The spathe: a cupped cream hood, its rim glowing turquoise.
        cup = lambda u: max(0.06, math.sin(math.pi * min(1.0, u)) ** 0.6)
        blooms.append(polish(leaf("Spathe", base, a + math.pi / 2, 0.16, 0.07, cup, [spathe, glow], pitch=1.25, droop=0.6, fold=1.5, nu=9, nv=7,
                                  pick=lambda u, v: 1 if abs(v) > 0.75 else 0), solid=0.002))
        blooms.append(polish(tube("Spadix", [base, base + Vector((0, 0, 0.06)), base + Vector((0, 0, 0.1))], 0.012, 0.007, spadix, sides=10, cap=True), subdiv=1))
        stamens(blooms, base + Vector((0, 0, 0.09)), 6, 0.02, 0.02, gold, 310 + k)
    return [join(parts, "Monstera"), join(foliage, "Foliage"), join(blooms, "Blooms")]


# --- Star fern -----------------------------------------------------------

def fiddlehead(parts, base, yaw, height, material):
    """A fern frond still curled into a crozier (a spiral at the top)."""
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    pts = [Vector(base), Vector(base) + Vector((0, 0, height * 0.6)) + d * 0.01]
    centre = Vector(base) + Vector((0, 0, height)) + d * 0.02
    for k in range(10):
        t = k / 9
        ang = t * 2.4 * math.pi
        r = 0.025 * (1 - t * 0.8)
        pts.append(centre + d * (math.cos(ang) * r) + Vector((0, 0, math.sin(ang) * r)))
    parts.append(polish(tube("Crozier", pts, 0.006, 0.003, material, sides=6), subdiv=0))


def build_star_fern_0(m):
    glaze = mat("NightGlaze", "#2c3550", 0.25)
    parts, soil = pot_ceramic(m, glaze, r=0.15, h=0.24)
    frond_mat = mat("StarFrond", "#6f93a6", 0.5)
    foliage = []
    for i in range(5):
        yaw = i * 2 * math.pi / 5
        fiddlehead(foliage, Vector((math.cos(yaw) * 0.03, math.sin(yaw) * 0.03, soil)), yaw, random.uniform(0.1, 0.16), frond_mat)
    for i in range(3):
        yaw = i * 2.1 + 0.5
        fern_frond(foliage, Vector((0, 0, soil + 0.01)), yaw, 0.15, m, frond_mat, pitch=1.2, droop=1.6)
    return [join(parts, "StarFern"), join(foliage, "Foliage")]


def star_fern_mature_parts(m):
    glaze = mat("NightGlaze", "#2c3550", 0.25)
    parts, soil = pot_ceramic(m, glaze, r=0.15, h=0.24)
    frond_mat = mat("StarFrond", "#6f93a6", 0.5)
    foliage = []
    random.seed(121)
    for i in range(12):
        yaw = i * 2 * math.pi / 12 + random.uniform(-0.2, 0.2)
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0))
        fern_frond(foliage, Vector((0, 0, soil + 0.02)) + d * 0.03, yaw, random.uniform(0.32, 0.45), m, frond_mat,
                   pitch=random.uniform(0.9, 1.3), droop=random.uniform(1.4, 2.0))
    return parts, foliage, soil


def build_star_fern_1(m):
    parts, foliage, soil = star_fern_mature_parts(m)
    return [join(parts, "StarFern"), join(foliage, "Foliage")]


def build_star_fern_2(m):
    parts, foliage, soil = star_fern_mature_parts(m)
    star_mat = mat("StarBloom", "#e8f2ff", 0.3, emit="#9fd2ff", strength=2.6)
    gold = mat("Stamen", "#ffd66b", 0.4, emit="#ffc64a", strength=2.0)
    blooms = []
    for i in range(6):
        a = i * 2 * math.pi / 6 + 0.3
        c = Vector((math.cos(a) * 0.13, math.sin(a) * 0.13, soil + 0.34 + 0.05 * (i % 2)))
        parts.append(tube("Stalk", [Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, soil)), c], 0.003, 0.002, m["stem"], sides=4))
        for k in range(6):
            blooms.append(polish(leaf("Petal", c, k * math.pi / 3 - math.pi / 2, 0.04, 0.014, lambda u: max(0.05, math.sin(math.pi * u) ** 0.6),
                                      [star_mat], pitch=0.3, droop=0.4, fold=0.2, nu=4, nv=3), solid=0.0012))
        stamens(blooms, c, 5, 0.008, 0.016, gold, 320 + i)
    return [join(parts, "StarFern"), join(foliage, "Foliage"), join(blooms, "Blooms")]


# --- Crystal tree ----------------------------------------------------------

def crystal_point(parts, base, direction, length, width, material):
    d = Vector(direction).normalized()
    tip = Vector(base) + d * length
    parts.append(polish(tube("Crystal", [Vector(base), Vector(base) + d * length * 0.75, tip], width, width * 0.15, material, sides=6, cap=True), bevel=0.0008))


def crystal_tree_parts(m, stage):
    """The pot, a silvery trunk and crystal 'leaves'; more of them with age."""
    stone = mat("CrystalPotStone", "#6b6f7a", 0.7)
    parts, soil = pot_ceramic(m, stone, r=0.16, h=0.24, shape="cylinder")
    bark = mat("SilverBark", "#b9b4c2", 0.45, metal=0.3)
    crystal = mat("TreeCrystal" + str(stage), "#9fe8e2", 0.08, emit="#6fd8d0", strength=0.5 if stage < 2 else 1.8, alpha=0.9)
    foliage = []
    height = [0.22, 0.6, 0.62][stage]
    trunk = bezier((0, 0, soil - 0.02), (0.03, 0.02, soil + height * 0.5), (-0.01, 0, soil + height), 8)
    parts.append(tube("Trunk", trunk, 0.03 if stage else 0.016, 0.012 if stage else 0.008, bark, sides=7))
    random.seed(330)
    if stage == 0:
        for k in range(3):
            a = k * 2.1
            crystal_point(foliage, trunk[-1], (math.cos(a) * 0.5, math.sin(a) * 0.5, 1), 0.08, 0.016, crystal)
        return parts, foliage, crystal, trunk
    tips = []
    for k in range(5):
        a = k * 2 * math.pi / 5 + 0.3
        start = Vector(trunk[4 + k % 4])
        end = start + Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, 0.12 + 0.05 * (k % 2)))
        parts.append(tube("Branch", bezier(start, (start + end) / 2 + Vector((0, 0, 0.06)), end, 6), 0.012, 0.005, bark, sides=5))
        tips.append(end)
    tips.append(Vector(trunk[-1]))
    for tip in tips:
        for j in range(5):
            dirn = (random.uniform(-0.8, 0.8), random.uniform(-0.8, 0.8), random.uniform(0.4, 1.2))
            crystal_point(foliage, tip, dirn, random.uniform(0.08, 0.14), random.uniform(0.018, 0.026), crystal)
    return parts, foliage, crystal, tips


def build_crystal_tree_0(m):
    parts, foliage, crystal, trunk = crystal_tree_parts(m, 0)
    return [join(parts, "CrystalTree"), join(foliage, "Foliage")]


def build_crystal_tree_1(m):
    parts, foliage, crystal, tips = crystal_tree_parts(m, 1)
    return [join(parts, "CrystalTree"), join(foliage, "Foliage")]


def build_crystal_tree_2(m):
    parts, foliage, crystal, tips = crystal_tree_parts(m, 2)
    petal = mat("CrystalBlossom", "#ffe9f6", 0.3, emit="#ff9ad8", strength=1.8)
    gold = mat("Stamen", "#ffd66b", 0.4, emit="#ffc64a", strength=2.0)
    blooms = []
    for i, tip in enumerate(tips):
        c = Vector(tip) + Vector((0, 0, 0.05))
        for k in range(5):
            blooms.append(polish(leaf("Petal", c, k * 2 * math.pi / 5, 0.035, 0.016, lambda u: max(0.05, math.sin(math.pi * u) ** 0.6), [petal],
                                      pitch=0.45, droop=0.3, fold=0.25, nu=4, nv=3), solid=0.0012))
        stamens(blooms, c, 5, 0.008, 0.016, gold, 340 + i)
    return [join(parts, "CrystalTree"), join(foliage, "Foliage"), join(blooms, "Blooms")]


# ------------------------------------------------ giant living terrarium ---

def build_giant_terrarium(m):
    """A great blown-glass cloche on a carved walnut plinth, a miniature
    world inside: mossy relief, a mossy stone arch, a shimmering pool and
    glowing mushrooms. Nodes: "Glass", "Glow" (mushroom caps), "Water",
    "Slot_0/1/2" (empty soil patches for micro-plants). Origin at the
    bottom centre. 0.95 m across, 1.05 m tall."""
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    walnut_dark = mat("WalnutGroove", "#3e2617", 0.65)
    brass = m["brass"]
    plinth = [polish(lathe("Plinth", [(0.47, 0.0), (0.48, 0.02), (0.46, 0.035), (0.44, 0.05), (0.45, 0.09), (0.43, 0.13), (0.44, 0.16), (0.42, 0.18),
                                     (0.0, 0.18)], walnut, segs=32, bottom=True), bevel=0.003)]
    # Carved flutes round the plinth.
    for k in range(24):
        a = 2 * math.pi * k / 24
        plinth.append(box("Flute", (0.01, 0.012, 0.05), (math.cos(a) * 0.447, math.sin(a) * 0.447, 0.11), walnut_dark, rot=(0, 0, a)))
    plinth.append(polish(lathe("BrassRing", [(0.425, 0.175), (0.432, 0.182), (0.425, 0.19)], brass, segs=48, bottom=False), subdiv=0))
    base = join(plinth, "Plinth")
    # The miniature world.
    moss = mat("DeepMoss", "#4f7a34", 0.95)
    moss_light = mat("LightMoss", "#7fa856", 0.95)
    soil_m = m["soil"]
    ground = polish(lathe("Ground", [(0.4, 0.18), (0.38, 0.22), (0.3, 0.25), (0.15, 0.27), (0.0, 0.275)], moss, segs=36, bottom=False,
                          wobble=lambda a, k: 1.0 + 0.05 * math.sin(a * 5 + k) + 0.03 * math.sin(a * 11)), subdiv=0)
    world = [ground]
    random.seed(400)
    for k in range(10):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(0.1, 0.33)
        world.append(polish(blob("MossTuft", (math.cos(a) * r, math.sin(a) * r, 0.25), (0.05, 0.05, 0.025), moss_light if k % 2 else moss, 8, 5), subdiv=0))
    stone = mat("MossyStone", "#8a8a7e", 0.85)
    arch = [(-0.16, 0.1, 0.24), (-0.15, 0.1, 0.34), (-0.08, 0.1, 0.43), (0.0, 0.1, 0.46), (0.08, 0.1, 0.43), (0.15, 0.1, 0.34), (0.16, 0.1, 0.24)]
    world.append(polish(tube("Arch", arch, 0.035, 0.035, stone, sides=8), bevel=0.004))
    world.append(polish(tube("ArchMoss", [(x, y, z + 0.025) for x, y, z in arch[1:-1]], 0.022, 0.022, moss_light, sides=6), subdiv=0))
    for x in (-0.16, 0.16):
        world.append(polish(box("ArchFoot", (0.09, 0.09, 0.05), (x, 0.1, 0.24), stone), bevel=0.008))
    # The pool: a dark basin, shimmering water and a ring of pebbles.
    world.append(lathe("Basin", [(0.12, 0.255), (0.1, 0.235), (0.0, 0.232)], mat("Basin", "#2b3a33", 0.6), segs=24, bottom=False, at=(0.12, -0.12, 0)))
    for k in range(8):
        a = 2 * math.pi * k / 8
        world.append(polish(blob("Pebble", (0.12 + math.cos(a) * 0.12, -0.12 + math.sin(a) * 0.12, 0.258), (0.026, 0.02, 0.012), stone, 6, 4), subdiv=0))
    # Micro-plant slots: three patches of fresh soil.
    slots = []
    for i, (x, y) in enumerate(((-0.22, -0.12), (-0.04, -0.24), (0.24, 0.12))):
        slots.append((i, join([lathe("Patch", [(0.06, 0.26), (0.055, 0.268), (0.0, 0.27)], soil_m, segs=16, bottom=False, at=(x, y, 0))], "Slot_%d" % i)))
    inner = join(world, "World")
    water = lathe("Water", [(0.105, 0.245), (0.0, 0.246)], mat("PoolWater", "#6fb7c4", 0.03, metal=0.3, alpha=0.75), segs=24, bottom=False, at=(0.12, -0.12, 0))
    water.name = "Water"
    shroom_stem = mat("ShroomStem", "#f1ead8", 0.6)
    cap = mat("GlowCapBlue", "#9fe8ff", 0.3, emit="#6fd8ff", strength=2.2)
    cap2 = mat("GlowCapViolet", "#d9b5ff", 0.3, emit="#b98aff", strength=2.0)
    shrooms_stem = []
    caps = []
    for k, (x, y, h, c) in enumerate(((0.28, -0.05, 0.08, cap), (0.31, -0.01, 0.055, cap2), (0.25, 0.0, 0.045, cap), (-0.28, 0.08, 0.07, cap2),
                                       (-0.24, 0.13, 0.05, cap), (0.02, 0.2, 0.06, cap2))):
        shrooms_stem.append(polish(tube("Stem", [(x, y, 0.25), (x, y, 0.25 + h)], 0.008, 0.006, shroom_stem, sides=6), subdiv=0))
        caps.append(polish(lathe("Cap", [(0.03 - k * 0.002, 0.25 + h - 0.006), (0.024, 0.25 + h + 0.008), (0.0, 0.25 + h + 0.016)], c, segs=14,
                                 bottom=True, at=(x, y, 0)), subdiv=0))
    stems = join(shrooms_stem, "Stems")
    glow = join(caps, "Glow")
    # The cloche: a thick blown-glass dome with a knob and a rim.
    glass_m = mat("CloheGlass", "#e6f6f4", 0.02, alpha=0.18)
    dome = [(0.415, 0.18), (0.42, 0.25), (0.41, 0.45), (0.37, 0.65), (0.29, 0.82), (0.17, 0.93), (0.05, 0.98), (0.0, 0.985)]
    glass = polish(lathe("Glass", dome, glass_m, segs=40, bottom=False), solid=0.008, subdiv=0)
    knob = [polish(lathe("Knob", [(0.03, 0.975), (0.045, 1.0), (0.04, 1.03), (0.0, 1.045)], brass, segs=16, bottom=False), subdiv=0)]
    knob.append(polish(lathe("Rim", [(0.42, 0.178), (0.428, 0.185), (0.42, 0.195)], glass_m, segs=40, bottom=False), subdiv=0))
    knobs = join(knob, "Knob")
    return [base, inner, water, stems, glow, glass, knobs] + [s for _, s in slots]


def build_micro_plants(m):
    """Micro-plants for the giant terrarium's soil patches (origin at their
    base): "Micro_Fern" (a tiny fern), "Micro_Moss" (a starry moss cushion),
    "Micro_Bloom" (a firefly flower with glowing bells)."""
    objs = []
    fern = []
    for i in range(7):
        fern_frond(fern, Vector((0, 0, 0)), i * 2 * math.pi / 7, 0.08, m, m["leaf_light"], pitch=1.2, droop=1.7)
    objs.append(join(fern, "Micro_Fern"))
    star = mat("StarMoss", "#9cc76a", 0.9)
    tip = mat("StarMossTip", "#e8ffb0", 0.6, emit="#c8ff7a", strength=0.8)
    moss = [polish(blob("Cushion", (0, 0, 0.015), (0.04, 0.04, 0.022), star, 12, 8), subdiv=1)]
    random.seed(410)
    for k in range(14):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(0.0, 0.035)
        moss.append(blob("Star", (math.cos(a) * r, math.sin(a) * r, 0.03), (0.004, 0.004, 0.004), tip, 5, 3))
    objs.append(join(moss, "Micro_Moss"))
    bell = mat("FireflyBell", "#fff0b0", 0.35, emit="#ffd25a", strength=2.4)
    flower = [tube("Stem", bezier((0, 0, 0), (0.005, 0, 0.05), (0.02, 0, 0.08), 6), 0.002, 0.0015, m["stem"], sides=4)]
    for k in range(3):
        a = k * 2.1
        p = Vector((0.02 + math.cos(a) * 0.012, math.sin(a) * 0.012, 0.075 - k * 0.006))
        flower.append(polish(lathe("Bell", [(0.0, 0.012), (0.007, 0.008), (0.009, 0.0), (0.008, -0.002)], bell, segs=10, bottom=False, at=tuple(p)), subdiv=0))
    flower.append(heart_leaf("Leaf", (0, 0, 0.015), 0.5, 0.03, m, 0.5, 0.7))
    objs.append(join(flower, "Micro_Bloom"))
    return objs


def build_firefly_spirit(m):
    """A tiny firefly spirit (Godot flies it round the mushrooms): a glowing
    body and two translucent wings. ~0.03 m."""
    body = mat("SpiritGlow", "#f6ffb8", 0.3, emit="#d8ff6a", strength=4.0)
    wing = mat("SpiritWing", "#e8f8ff", 0.1, emit="#cfefff", strength=0.6, alpha=0.5)
    parts = [polish(blob("Body", (0, 0, 0), (0.006, 0.006, 0.009), body, 10, 6), subdiv=0)]
    for side in (-1, 1):
        parts.append(polish(leaf("Wing", (0, 0, 0.004), side * math.pi / 2, 0.014, 0.007, lambda u: max(0.05, math.sin(math.pi * u)), [wing],
                                 pitch=0.3, droop=0.0, fold=0.1, nu=3, nv=2), solid=0.0006))
    return [join(parts, "Spirit")]



# --------------------------------------------- astral greenhouse (moon) ---

def ring_tube(name, radius, thick, material, axis="z", centre=(0, 0, 0), sides=8, segs=48, tilt=0.0):
    """A closed ring (torus-like tube) of the given radius round an axis,
    tilted about X by `tilt` radians."""
    pts = []
    for i in range(segs + 1):
        a = 2 * math.pi * i / segs
        if axis == "z":
            v = Vector((math.cos(a) * radius, math.sin(a) * radius, 0))
        elif axis == "y":
            v = Vector((math.cos(a) * radius, 0, math.sin(a) * radius))
        else:
            v = Vector((0, math.cos(a) * radius, math.sin(a) * radius))
        if tilt:
            v.rotate(Euler((tilt, 0, 0)))
        pts.append(Vector(centre) + v)
    return tube(name, pts, thick, thick, material, sides=sides)


def build_astrolabe(m):
    """A botanical astrolabe in chased brass on a walnut pedestal: a tripod
    with leaf-scrolled feet, a meridian ring, an equatorial ring engraved
    with leaves and a tilted ecliptic ring set with moonstones, round a
    glowing moonstone orb. Nodes: "Stand" (fixed), "Rings" (Godot turns
    it slowly; origin at the orb), "Orb". Origin at the floor, 1.1 m."""
    brass = m["brass"]
    brass_dark = mat("ChasedBrass", "#9c7a32", 0.45, 0.9)
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    moonstone = mat("Moonstone", "#e6f2ff", 0.15, emit="#bcd8ff", strength=1.4)
    c = Vector((0, 0, 0.78))
    stand = [polish(lathe("Pedestal", [(0.2, 0.0), (0.21, 0.02), (0.19, 0.04), (0.16, 0.06), (0.0, 0.06)], walnut, segs=36, bottom=True), bevel=0.003)]
    for k in range(3):
        a = 2 * math.pi * k / 3
        foot = bezier((math.cos(a) * 0.17, math.sin(a) * 0.17, 0.06), (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.16), (0.0, 0.0, 0.42), 8)
        stand.append(polish(tube("Leg", foot, 0.014, 0.01, brass, sides=8), subdiv=0))
        # A curled leaf scroll on each leg.
        stand.append(polish(leaf("LegLeaf", (math.cos(a) * 0.075, math.sin(a) * 0.075, 0.17), a, 0.09, 0.035, lambda u: max(0.05, math.sin(math.pi * u)),
                                 [brass_dark], pitch=0.9, droop=1.2, fold=0.3, nu=6, nv=3), solid=0.003))
    stand.append(polish(lathe("Column", [(0.025, 0.4), (0.032, 0.415), (0.02, 0.43), (0.024, 0.445), (0.018, 0.47), (0.0, 0.47)], brass, segs=16, bottom=True), subdiv=0))
    # The meridian ring stands fixed in its fork.
    # A cradle cupping the foot of the meridian ring.
    stand.append(polish(lathe("Cradle", [(0.018, 0.46), (0.045, 0.47), (0.05, 0.49), (0.0, 0.475)], brass, segs=16, bottom=False), subdiv=0))
    stand.append(polish(ring_tube("Meridian", 0.3, 0.011, brass, axis="y", centre=tuple(c), sides=8, segs=56), subdiv=0))
    for k in range(24):
        a = 2 * math.pi * k / 24
        stand.append(box("Tick", (0.004, 0.03, 0.012), (math.cos(a) * 0.3, 0, c.z + math.sin(a) * 0.3), brass_dark, rot=(0, -a, 0)))
    base = join(stand, "Stand")
    rings = [polish(ring_tube("Equator", 0.25, 0.01, brass, axis="z", centre=(0, 0, 0), segs=48), subdiv=0)]
    rings.append(polish(ring_tube("Ecliptic", 0.22, 0.009, brass_dark, axis="z", centre=(0, 0, 0), segs=48, tilt=math.radians(23.4)), subdiv=0))
    rings.append(polish(ring_tube("Colure", 0.25, 0.007, brass, axis="x", centre=(0, 0, 0), segs=40), subdiv=0))
    # Engraved leaves along the equator, moonstones on the ecliptic.
    for k in range(12):
        a = 2 * math.pi * k / 12
        rings.append(polish(leaf("RingLeaf", (math.cos(a) * 0.25, math.sin(a) * 0.25, 0.004), a + math.pi / 2, 0.04, 0.014,
                                 lambda u: max(0.05, math.sin(math.pi * u)), [brass_dark], pitch=0.05, droop=0.0, fold=0.1, nu=4, nv=2), solid=0.002))
    for k in range(8):
        a = 2 * math.pi * k / 8
        v = Vector((math.cos(a) * 0.22, math.sin(a) * 0.22, 0))
        v.rotate(Euler((math.radians(23.4), 0, 0)))
        rings.append(polish(blob("Moonstone", tuple(v), (0.014, 0.014, 0.014), moonstone, 10, 6), subdiv=0))
    # A little star pointer on the axis.
    rings.append(polish(tube("Axis", [(0, 0, -0.27), (0, 0, 0.3)], 0.005, 0.004, brass, sides=6), subdiv=0))
    rings.append(polish(lathe("Star", [(0.0, 0.3), (0.022, 0.315), (0.0, 0.33)], brass, segs=5, bottom=False), subdiv=0))
    ring_obj = join(rings, "Rings")
    ring_obj.location = c
    orb = polish(blob("Orb", tuple(c), (0.07, 0.07, 0.07), mat("OrbMoon", "#dfeaff", 0.2, emit="#a8c8ff", strength=2.2), 20, 12), subdiv=1)
    orb.name = "Orb"
    return [base, ring_obj, orb]


def build_moon_dial(m):
    """A wall moon dial: a carved walnut disc, a midnight-blue enamel face
    with brass stars, eight inlaid moonstones for the phases, a turning
    phase window and two moving brass hands. Faces +Y-front (Godot +Z),
    origin at the bottom on the wall plane. Nodes: "Dial" (fixed),
    "PhaseDisc" (turns with the moon), "HandHour", "HandMinute" (origins
    at the centre of the face). 0.6 m."""
    brass = m["brass"]
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    enamel = mat("MidnightEnamel", "#1d2a4a", 0.35, 0.2)
    moonstone = mat("Moonstone", "#e6f2ff", 0.15, emit="#bcd8ff", strength=1.4)
    star = mat("StarGilt", "#e8c86a", 0.3, 0.9, emit="#c9a34e", strength=0.4)
    cz = 0.3
    dial = []
    back = polish(lathe("Back", [(0.0, 0.0), (0.29, 0.0), (0.3, 0.01), (0.295, 0.03), (0.28, 0.04), (0.0, 0.04)], walnut, segs=48, bottom=False), bevel=0.002)
    back.rotation_euler = (math.radians(90), 0, 0)
    back.location = (0, 0, cz)
    dial.append(back)
    face = lathe("Face", [(0.0, 0.0), (0.24, 0.0)], enamel, segs=48, bottom=False)
    face.rotation_euler = (math.radians(90), 0, 0)
    face.location = (0, -0.0405, cz)
    dial.append(face)
    dial.append(polish(ring_tube("Bezel", 0.245, 0.01, brass, axis="y", centre=(0, -0.042, cz), segs=56), subdiv=0))
    # Carved notches round the walnut rim.
    for k in range(32):
        a = 2 * math.pi * k / 32
        dial.append(box("Notch", (0.008, 0.012, 0.02), (math.cos(a) * 0.272, -0.04, cz + math.sin(a) * 0.272), mat("WalnutGroove", "#3e2617", 0.65), rot=(0, -a, 0)))
    # Eight moonstones for the phases, each a little more lit.
    for k in range(8):
        a = math.pi / 2 - 2 * math.pi * k / 8
        p = (math.cos(a) * 0.2, -0.045, cz + math.sin(a) * 0.2)
        dial.append(polish(blob("Phase", p, (0.018, 0.008, 0.018), moonstone, 12, 6), subdiv=0))
        dial.append(polish(ring_tube("Setting", 0.02, 0.003, brass, axis="y", centre=(p[0], -0.043, p[2]), segs=16, sides=5), subdiv=0))
    random.seed(77)
    for k in range(16):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(0.06, 0.16)
        s = random.uniform(0.006, 0.011)
        dial.append(lathe("Star", [(s, 0.0), (0.0, 0.002)], star, segs=5, bottom=False, at=(0, 0, 0)))
        o = dial[-1]
        o.rotation_euler = (math.radians(90), 0, 0)
        o.location = (math.cos(a) * r, -0.042, cz + math.sin(a) * r)
    dial.append(box("Hanger", (0.05, 0.02, 0.03), (0, -0.01, 0.6), brass))
    base = join(dial, "Dial")
    # The phase disc: a pale moon and a dark moon on one disc, behind a
    # window at the top of the face; Godot turns it.
    pale = mat("MoonPale", "#f1f0e2", 0.4, emit="#e8ecff", strength=0.8)
    disc = [lathe("PhaseBack", [(0.0, 0.0), (0.09, 0.0)], enamel, segs=32, bottom=False)]
    disc[0].rotation_euler = (math.radians(90), 0, 0)
    for k, mm in enumerate((pale, mat("MoonDark", "#3a4258", 0.6))):
        a = math.pi / 2 + k * math.pi
        o = blob("Moon", (math.cos(a) * 0.055, -0.003, math.sin(a) * 0.055), (0.03, 0.006, 0.03), mm, 14, 6)
        disc.append(o)
    phase = join(disc, "PhaseDisc")
    for o in [phase]:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    phase.location = (0, -0.046, cz + 0.07)
    hands = []
    for name, length, width in (("HandHour", 0.12, 0.012), ("HandMinute", 0.18, 0.008)):
        parts = [polish(leaf(name, (0, 0, 0), 0.0, length, width, lambda u: max(0.08, math.sin(math.pi * min(1.0, u * 1.3))), [brass],
                             pitch=math.pi / 2, droop=0.0, fold=0.0, nu=6, nv=2), solid=0.003)]
        # A crescent tip on each hand.
        parts.append(polish(ring_tube("Tip", 0.012, 0.0025, brass, axis="y", centre=(0, 0, length), segs=12, sides=4), subdiv=0))
        parts.append(polish(blob("Hub", (0, 0, 0), (0.012, 0.006, 0.012), brass, 10, 5), subdiv=0))
        h = join(parts, name)
        h.location = (0, -0.05 - 0.004 * len(hands), cz)
        hands.append(h)
    return [base, phase] + hands

def build_moon_orb(m):
    """The moon seen through the glass roof: a pale sphere with soft
    craters (Godot lights its phase with a shader). Radius 1, centred."""
    rock = mat("MoonRock", "#e9e6d8", 0.9)
    parts = [polish(blob("Moon", (0, 0, 0), (1.0, 1.0, 1.0), rock, 40, 24), subdiv=0)]
    random.seed(29)
    for k in range(14):
        z = random.uniform(-0.9, 0.9)
        a = random.uniform(0, 2 * math.pi)
        r = math.sqrt(1 - z * z)
        n = Vector((math.cos(a) * r, math.sin(a) * r, z))
        size = random.uniform(0.08, 0.2)
        crater = lathe("Crater", [(size, 0.0), (size * 0.85, -0.012), (0.0, -0.02)], mat("MoonCrater", "#c9c5b4", 0.95), segs=14, bottom=False)
        crater.rotation_euler = n.to_track_quat("Z", "Y").to_euler()
        crater.location = n * 1.004
        parts.append(crater)
    return [join(parts, "Moon")]

# ------------------------------------------------ copper & glass alembic ---

def build_copper_alembic(m):
    """A modern apothecary alembic on a walnut board (0.9 x 0.4 m, 0.78 m
    tall): a brass oil burner with a soft blue flame under a borosilicate
    round flask, a hammered copper still-head and swan neck, a glass spiral
    condenser and a receiving flask, all held by a brass stand.
    Nodes: "Stand", "Burner", "Flame", "Glass" (flasks, coil, all glass),
    "Copper", "FlaskLiquid", "CoilLiquid", "ReceiverLiquid" (Godot tints
    the liquid), origin at the bottom centre."""
    brass = m["brass"]
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    copper = mat("HammeredCopper", "#b8693e", 0.32, 0.95)
    glass = mat("Borosilicate", "#eaf6f8", 0.03, alpha=0.22)
    liquid = mat("AlembicLiquid", "#9fd8a8", 0.1, emit="#6fd08a", strength=0.6, alpha=0.85)
    flame_m = mat("BurnerFlame", "#9fd2ff", 0.2, emit="#7fb8ff", strength=4.0)
    fx, rx = -0.25, 0.3      # flask and receiver along X
    stand = [polish(box("Board", (0.9, 0.4, 0.03), (0, 0, 0.015), walnut), bevel=0.006)]
    for x in (-0.42, 0.42):
        stand.append(polish(box("Foot", (0.05, 0.36, 0.02), (x, 0, 0.01), walnut), bevel=0.004))
    # A brass ring support round the flask on three legs.
    stand.append(polish(ring_tube("FlaskRing", 0.115, 0.007, brass, axis="z", centre=(fx, 0, 0.17), segs=32), subdiv=0))
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        stand.append(polish(tube("RingLeg", [(fx + math.cos(a) * 0.14, math.sin(a) * 0.14, 0.03), (fx + math.cos(a) * 0.115, math.sin(a) * 0.115, 0.17)], 0.006, 0.006, brass, sides=6), subdiv=0))
    # The upright with clamps for the condenser.
    stand.append(polish(tube("Rod", [(0.08, 0.14, 0.03), (0.08, 0.14, 0.74)], 0.009, 0.009, brass, sides=8), subdiv=0))
    stand.append(polish(lathe("RodFoot", [(0.04, 0.03), (0.035, 0.045), (0.012, 0.06), (0.0, 0.06)], brass, segs=16, bottom=True, at=(0.08, 0.14, 0)), subdiv=0))
    for z in (0.32, 0.6):
        stand.append(polish(tube("Clamp", [(0.08, 0.14, z), (0.08, 0.02, z)], 0.006, 0.006, brass, sides=6), subdiv=0))
        stand.append(polish(ring_tube("ClampRing", 0.05, 0.005, brass, axis="z", centre=(0.08, 0.0, z), segs=20, sides=5), subdiv=0))
    # A cork stand for the receiver.
    stand.append(polish(lathe("Cork", [(0.07, 0.03), (0.075, 0.045), (0.06, 0.055), (0.0, 0.055)], mat("Cork", "#b88a5a", 0.9), segs=24, bottom=False, at=(rx, 0, 0)), subdiv=0))
    base = join(stand, "Stand")
    burner = join([polish(lathe("Burner", [(0.05, 0.03), (0.055, 0.04), (0.05, 0.07), (0.03, 0.08), (0.012, 0.085), (0.012, 0.1), (0.0, 0.1)], brass, segs=24,
                                bottom=True, at=(fx, 0, 0)), subdiv=0),
                   polish(tube("Wick", [(fx, 0, 0.1), (fx, 0, 0.11)], 0.006, 0.005, mat("Wick", "#3b302a", 0.9), sides=6), subdiv=0)], "Burner")
    flame = blob("Flame", (fx, 0, 0.13), (0.014, 0.014, 0.03), flame_m, 10, 6)
    flame.name = "Flame"
    # Glass: the round flask, the spiral condenser, the receiving flask.
    glassware = [polish(lathe("Flask", [(0.03, 0.14), (0.07, 0.15), (0.1, 0.19), (0.11, 0.24), (0.1, 0.29), (0.065, 0.325), (0.03, 0.34), (0.026, 0.4)],
                              glass, segs=32, bottom=True, at=(fx, 0, 0)), solid=0.003, subdiv=0)]
    coil = []
    turns, top, bottom, r = 4.5, 0.62, 0.3, 0.035
    n = 72
    for i in range(n + 1):
        u = i / n
        a = u * turns * 2 * math.pi
        coil.append((0.08 + math.cos(a) * r, math.sin(a) * r, top - (top - bottom) * u))
    glassware.append(polish(tube("Coil", coil, 0.009, 0.009, glass, sides=8), subdiv=0))
    # The condenser's outer jacket.
    glassware.append(polish(lathe("Jacket", [(0.055, 0.28), (0.058, 0.3), (0.058, 0.64), (0.055, 0.66)], glass, segs=28, bottom=False, at=(0.08, 0, 0)), solid=0.002, subdiv=0))
    glassware.append(polish(tube("Outlet", bezier((0.08 + r, 0, 0.3), (0.2, 0, 0.26), (rx - 0.02, 0, 0.2), 8), 0.008, 0.008, glass, sides=8), subdiv=0))
    glassware.append(polish(lathe("Receiver", [(0.03, 0.055), (0.06, 0.06), (0.075, 0.09), (0.07, 0.14), (0.04, 0.17), (0.022, 0.19), (0.022, 0.23)],
                                  glass, segs=28, bottom=True, at=(rx, 0, 0)), solid=0.003, subdiv=0))
    glass_obj = join(glassware, "Glass")
    # Hammered copper: the onion still-head and the swan neck to the coil.
    hammer = lambda a, k: 1.0 + 0.025 * math.sin(a * 13 + k * 2.1) * math.sin(a * 7 - k)
    still = [polish(lathe("StillHead", [(0.03, 0.39), (0.05, 0.4), (0.085, 0.43), (0.09, 0.47), (0.07, 0.52), (0.03, 0.55), (0.012, 0.57), (0.0, 0.575)],
                          copper, segs=36, bottom=False, wobble=hammer, at=(fx, 0, 0)), solid=0.002, subdiv=0)]
    neck = bezier((fx + 0.02, 0, 0.55), (fx + 0.05, 0, 0.72), (0.08, 0, 0.64), 12)
    still.append(polish(tube("SwanNeck", neck, 0.016, 0.01, copper, sides=10), subdiv=0))
    for z in (0.43, 0.52):
        still.append(polish(ring_tube("Band", 0.088 if z < 0.5 else 0.07, 0.004, brass, axis="z", centre=(fx, 0, z), segs=36, sides=5), subdiv=0))
    copper_obj = join(still, "Copper")
    # The liquids (Godot recolours them as the distillation runs).
    flask_liquid = lathe("FlaskLiquid", [(0.03, 0.143), (0.07, 0.153), (0.095, 0.19), (0.1, 0.225), (0.0, 0.226)], liquid, segs=28, bottom=True, at=(fx, 0, 0))
    flask_liquid.name = "FlaskLiquid"
    coil_liquid = tube("CoilLiquid", coil, 0.005, 0.005, liquid, sides=6)
    coil_liquid.name = "CoilLiquid"
    receiver_liquid = lathe("ReceiverLiquid", [(0.03, 0.058), (0.058, 0.063), (0.07, 0.09), (0.069, 0.1), (0.0, 0.101)], liquid, segs=24, bottom=True, at=(rx, 0, 0))
    receiver_liquid.name = "ReceiverLiquid"
    return [base, burner, flame, glass_obj, copper_obj, flask_liquid, coil_liquid, receiver_liquid]

# ------------------------------------------ bamboo & copper water cascade ---

def half_pipe(name, points, r, material, sides=8):
    """An open channel (the lower half of a tube) through points: a split
    bamboo chute. Solidify it for a real wall."""
    pts = [Vector(p) for p in points]
    verts, faces = [], []
    up = Vector((0, 0, 1))
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(up if abs(d.dot(up)) < 0.95 else Vector((1, 0, 0))).normalized()
        other = d.cross(side).normalized()
        if other.z > 0:
            other = -other
        for s in range(sides + 1):
            a = math.pi * s / sides
            verts.append(p + (side * math.cos(a) + other * math.sin(a)) * r)
    for i in range(len(pts) - 1):
        for s in range(sides):
            a, b = i * (sides + 1) + s, i * (sides + 1) + s + 1
            faces.append((a, b, b + sides + 1, a + sides + 1))
    return mesh(name, verts, faces, [material])


def build_water_cascade(m):
    """A Living Water Circuit for the wall (origin at the bottom on the wall
    plane, facing +Y-front = Godot +Z): an engraved copper basin at the top,
    split-bamboo chutes zig-zagging down, two brass tipping cups and a copper
    water wheel, on two bamboo poles with copper brackets and an oak shelf
    lip. 1.2 m wide, 1.45 m tall.
    Nodes: "Frame" (fixed), "Basin", "Wheel" (origin at its hub, turns about
    Godot Z), "Cup_0", "Cup_1" (origins at their pivots, tip about Godot Z),
    "BasinWater", "Flow_0..3" (the water of each stage, shown in turn by
    Godot; Flow_3 falls from the last cup onto the plants below)."""
    brass = m["brass"]
    copper = mat("HammeredCopper", "#b8693e", 0.32, 0.95)
    bamboo = mat("Bamboo", "#c9b26a", 0.55)
    bamboo_node = mat("BambooNode", "#9c8445", 0.6)
    oak = m["oak"]
    water = mat("CascadeWater", "#8fd6f0", 0.05, emit="#5fc8ff", strength=1.2, alpha=0.7)
    y = -0.09        # the chutes' line, out from the wall
    frame = []
    for x in (-0.56, 0.56):
        frame.append(polish(tube("Pole", [(x, -0.03, 0.0), (x, -0.03, 1.45)], 0.022, 0.02, bamboo, sides=10), subdiv=0))
        for z in (0.2, 0.55, 0.9, 1.25):
            frame.append(polish(tube("PoleNode", [(x, -0.03, z - 0.008), (x, -0.03, z + 0.008)], 0.025, 0.025, bamboo_node, sides=10), subdiv=0))
        for z in (0.35, 1.05):
            frame.append(polish(box("Bracket", (0.06, 0.03, 0.02), (x, -0.015, z), copper), bevel=0.003))
    # Cross rails tying the poles, and a low oak ledge between their feet.
    for z in (0.05, 0.7, 1.36):
        frame.append(polish(tube("Rail", [(-0.56, -0.035, z), (0.56, -0.035, z)], 0.01, 0.01, bamboo, sides=8), subdiv=0))
    frame.append(polish(box("Ledge", (1.16, 0.05, 0.03), (0, -0.025, 0.015), oak), bevel=0.005))
    # The chutes: split bamboo with node rings, each on copper pegs.
    paths = [
        bezier((-0.34, y, 1.18), (0.0, y, 1.13), (0.36, y, 1.02), 10),
        bezier((0.3, y, 0.8), (0.05, y, 0.74), (-0.2, y, 0.64), 10),
        bezier((-0.36, y, 0.3), (0.0, y, 0.25), (0.38, y, 0.16), 10),
    ]
    for path in paths:
        frame.append(polish(half_pipe("Chute", path, 0.03, bamboo), solid=0.004))
        for k in (2, 5, 8):
            p = path[k]
            q = path[k + 1]
            d = (Vector(q) - Vector(p)).normalized() * 0.006
            frame.append(polish(tube("Node", [Vector(p) - d, Vector(p) + d], 0.033, 0.033, bamboo_node, sides=10), subdiv=0))
        for k in (1, 9):
            p = path[k]
            frame.append(polish(tube("Peg", [(p[0], -0.03, p[2] - 0.034), (p[0], y, p[2] - 0.034)], 0.005, 0.005, copper, sides=6), subdiv=0))
    # Pivots for the cups and the wheel.
    frame.append(polish(tube("WheelAxle", [(-0.34, -0.02, 0.46), (-0.34, y - 0.04, 0.46)], 0.006, 0.006, brass, sides=6), subdiv=0))
    for x, z in ((0.44, 0.93), (0.46, 0.13)):
        frame.append(polish(tube("CupPivot", [(x, -0.02, z), (x, y - 0.04, z)], 0.005, 0.005, brass, sides=6), subdiv=0))
    frame_obj = join(frame, "Frame")
    # The engraved copper basin on its bracket (vine engraving: a wobble).
    engrave = lambda a, k: 1.0 + (0.03 * math.sin(a * 12) if k in (2, 3) else 0.0)
    basin = [polish(lathe("Basin", [(0.03, 1.2), (0.08, 1.21), (0.12, 1.24), (0.135, 1.28), (0.13, 1.3), (0.12, 1.29)], copper, segs=36, bottom=True,
                          wobble=engrave, at=(-0.42, y - 0.02, 0)), solid=0.004)]
    basin.append(polish(ring_tube("BasinRim", 0.132, 0.006, brass, axis="z", centre=(-0.42, y - 0.02, 1.3), segs=36, sides=6), subdiv=0))
    basin.append(polish(tube("BasinArm", [(-0.42, -0.02, 1.16), (-0.42, y - 0.02, 1.2)], 0.008, 0.008, brass, sides=6), subdiv=0))
    basin.append(polish(lathe("Lip", [(0.02, 1.25), (0.025, 1.24)], copper, segs=10, bottom=False, at=(-0.31, y - 0.02, 0)), subdiv=0))
    basin_obj = join(basin, "Basin")
    basin_water = lathe("BasinWater", [(0.0, 1.27), (0.118, 1.27)], water, segs=28, bottom=False, at=(-0.42, y - 0.02, 0))
    basin_water.name = "BasinWater"
    # The water wheel: a copper rim, paddles and spokes round its hub
    # (built at the origin, then moved to its axle so it turns in place).
    wheel = [polish(ring_tube("WheelRim", 0.11, 0.006, copper, axis="y", centre=(0, 0, 0), segs=36, sides=6), subdiv=0)]
    wheel.append(polish(ring_tube("WheelRim2", 0.11, 0.006, copper, axis="y", centre=(0, -0.05, 0), segs=36, sides=6), subdiv=0))
    for k in range(8):
        a = 2 * math.pi * k / 8
        cx, cz = math.cos(a), math.sin(a)
        wheel.append(polish(tube("Spoke", [(0, -0.025, 0), (cx * 0.105, -0.025, cz * 0.105)], 0.004, 0.004, brass, sides=5), subdiv=0))
        wheel.append(polish(box("Paddle", (0.05, 0.055, 0.004), (cx * 0.11, -0.025, cz * 0.11), copper, rot=(0, -a + math.pi / 2, 0)), bevel=0.001))
    wheel.append(polish(lathe("Hub", [(0.0, -0.035), (0.018, -0.03), (0.018, 0.0), (0.0, 0.005)], brass, segs=12, bottom=False), subdiv=0))
    wheel[-1].rotation_euler = (math.radians(90), 0, 0)
    wheel_obj = join(wheel, "Wheel")
    bpy.ops.object.select_all(action="DESELECT")
    wheel_obj.select_set(True)
    bpy.context.view_layer.objects.active = wheel_obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    wheel_obj.location = (-0.34, y + 0.005, 0.46)
    # The brass tipping cups, each pivoting under the end of a chute.
    cups = []
    for i, (x, z) in enumerate(((0.44, 0.93), (0.46, 0.13))):
        cup = [polish(lathe("Cup", [(0.015, -0.06), (0.035, -0.055), (0.045, -0.02), (0.05, 0.02), (0.046, 0.025)], brass, segs=20, bottom=True), solid=0.002)]
        cup.append(polish(tube("CupYoke", [(-0.05, 0, 0.0), (0, 0, 0.0), (0.05, 0, 0.0)], 0.004, 0.004, brass, sides=5), subdiv=0))
        c = join(cup, "Cup_%d" % i)
        c.location = (x, y, z)
        cups.append(c)
    # The water itself, one stage after the other: basin -> chute -> cup,
    # cup -> chute -> wheel, wheel -> chute -> cup, cup -> the plants below.
    def stream(path):
        return tube("Stream", [(p[0], p[1], p[2] - 0.018) for p in path], 0.012, 0.012, water, sides=5)

    def fall(a, b):
        return tube("Fall", [a, ((a[0] + b[0]) / 2, y, (a[2] + b[2]) / 2), b], 0.008, 0.012, water, sides=6)
    stages = [
        [fall((-0.31, y - 0.02, 1.24), (-0.34, y, 1.18)), stream(paths[0]), fall((0.36, y, 1.02), (0.43, y, 0.95))],
        [fall((0.38, y, 0.9), (0.3, y, 0.8)), stream(paths[1]), fall((-0.2, y, 0.64), (-0.27, y, 0.57))],
        [fall((-0.4, y, 0.37), (-0.36, y, 0.3)), stream(paths[2]), fall((0.38, y, 0.16), (0.44, y, 0.15))],
        [fall((0.52, y, 0.1), (0.53, y, -0.35))],
    ]
    flows = [join(parts, "Flow_%d" % i) for i, parts in enumerate(stages)]
    return [frame_obj, basin_obj, basin_water, wheel_obj] + cups + flows

# ----------------------------------------------------------- singing flora ---

def build_crystal_bellflower(m):
    """Campanule de Cristal: arching stems from a celadon pot, each hung with
    translucent crystal bells with a glowing clapper. Nodes: "Foliage" (pot,
    leaves, stems), "Voice" (the bells, which ring and shiver). ~0.7 m."""
    celadon = mat("Celadon", "#9fc4b0", 0.35)
    parts, soil = pot_ceramic(m, celadon, r=0.13, h=0.22)
    stem_m = m["stem"]
    crystal = mat("CrystalBell", "#dff4ff", 0.03, emit="#a8dcff", strength=0.7, alpha=0.5)
    clapper = mat("BellClapper", "#fff1b8", 0.3, emit="#ffd76a", strength=2.0)
    bells = []
    random.seed(510)
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        h = 0.36 + 0.08 * (k % 3)
        reach = 0.14 + 0.04 * (k % 2)
        tip = (math.cos(a) * reach, math.sin(a) * reach, soil + h - 0.04)
        path = bezier((0, 0, soil), (math.cos(a) * 0.04, math.sin(a) * 0.04, soil + h + 0.08), tip, 10)
        parts.append(polish(tube("Stem", path, 0.006, 0.003, stem_m, sides=6), subdiv=0))
        # Three bells along the arch, hanging from short pedicels.
        for j, t in enumerate((0.55, 0.78, 1.0)):
            p = Vector(path[int(t * (len(path) - 1))])
            top = p + Vector((0, 0, -0.012))
            parts.append(tube("Pedicel", [p, top], 0.0025, 0.002, stem_m, sides=4))
            s = 0.75 + 0.15 * j
            bells.append(polish(lathe("Bell", [(0.004 * s, 0.0), (0.016 * s, -0.008 * s), (0.022 * s, -0.03 * s), (0.032 * s, -0.048 * s), (0.036 * s, -0.052 * s)],
                                      crystal, segs=16, bottom=False, at=tuple(top)), solid=0.0015))
            bells.append(blob("Clapper", tuple(top + Vector((0, 0, -0.04 * s))), (0.006, 0.006, 0.006), clapper, 6, 4))
    for k in range(7):
        parts.append(heart_leaf("Leaf", (0, 0, soil + 0.005), k * 2 * math.pi / 7, 0.11, m, 0.6, 1.2))
    return [join(parts, "Foliage"), join(bells, "Voice")]


def build_flute_bamboo(m):
    """Bambou Flûtiste: five hollow bamboo culms with bevelled open tops and
    finger holes, in a dark stone pot. Nodes: "Foliage" (pot, leaves),
    "Voice" (the culms, which sing and sway). ~0.95 m."""
    stone = mat("SlatePot", "#4a4f55", 0.75)
    parts, soil = pot_ceramic(m, stone, r=0.15, h=0.2, shape="cylinder")
    cane = mat("FluteCane", "#b9b062", 0.45)
    node_m = mat("FluteNode", "#8a7f3e", 0.55)
    hole = mat("FluteHole", "#2a2416", 0.9)
    pipes = []
    for k, (x, y, h) in enumerate(((0.0, 0.0, 0.75), (0.06, 0.04, 0.62), (-0.06, 0.03, 0.55), (0.03, -0.06, 0.48), (-0.04, -0.05, 0.4))):
        r = 0.018 - k * 0.0015
        lean = (x * 0.4, y * 0.4)
        top = (x + lean[0], y + lean[1], soil + h)
        culm = polish(lathe("Culm", [(r, 0.0), (r, h - 0.03), (r * 0.98, h)], cane, segs=14, bottom=False, top=False, at=(x, y, soil)), solid=0.003)
        # The bevelled cut: tilt the top ring by pulling it down on one side.
        for v in culm.data.vertices:
            if v.co.z > soil + h - 0.001:
                v.co.z -= 0.03 * (1 + math.cos(math.atan2(v.co.y - y, v.co.x - x))) * 0.5
        pipes.append(culm)
        for z in (0.15, 0.32, 0.5, 0.66):
            if z < h - 0.05:
                pipes.append(lathe("Node", [(r * 1.08, soil + z - 0.006), (r * 1.12, soil + z), (r * 1.08, soil + z + 0.006)], node_m, segs=14, bottom=False, at=(x, y, 0)))
        for j in range(3):
            z = soil + h * (0.55 + 0.1 * j)
            hl = blob("Hole", (x, y - r - 0.0005, z), (0.004, 0.002, 0.005), hole, 6, 3)
            pipes.append(hl)
        # A spray of narrow leaves at a node.
        for s in (-1, 1):
            pipes.append(leaf("CaneLeaf", (x, y, soil + h * 0.6), s * 1.2 + k, 0.12, 0.012, lambda u: max(0.05, math.sin(math.pi * u ** 0.7)),
                              [m["leaf_light"]], pitch=0.5, droop=1.4, fold=0.2, nu=6, nv=2))
    for k in range(6):
        parts.append(leaf("Grass", (0, 0, soil), k * 1.05, 0.12, 0.01, lambda u: max(0.05, 1 - u), [m["leaf_light"]], pitch=1.0, droop=1.6, fold=0.15, nu=5, nv=2))
    return [join(parts, "Foliage"), join(pipes, "Voice")]


def build_harp_flower(m):
    """Fleur-Harpe: two great arched leaves rising from a brass-banded pot
    form a lyre, strung with glowing golden filaments, a pale flower at the
    top. Nodes: "Foliage" (pot, arches, flower), "Voice" (the filaments,
    which vibrate). ~0.8 m."""
    cream = mat("CreamGlaze", "#efe6cf", 0.4)
    parts, soil = pot_ceramic(m, cream, r=0.14, h=0.22)
    parts.append(polish(ring_tube("PotBand", 0.135, 0.005, m["brass"], axis="z", centre=(0, 0, 0.16), segs=28, sides=5), subdiv=0))
    arch_m = mat("HarpLeaf", "#3f7a4a", 0.55)
    gold = mat("HarpString", "#ffe29a", 0.2, 0.6, emit="#ffc94a", strength=2.4)
    arcs = []
    for s in (-1, 1):
        arc = bezier((s * 0.02, 0, soil), (s * 0.32, 0, soil + 0.35), (s * 0.04, 0, soil + 0.6), 14)
        arcs.append(arc)
        parts.append(polish(tube("Arch", arc, 0.016, 0.008, arch_m, sides=8), subdiv=0))
        # Leaf blades along the outside of each arch.
        for j in (4, 7, 10):
            p = arc[j]
            parts.append(leaf("ArchLeaf", tuple(p), (0 if s > 0 else math.pi) - math.pi / 2, 0.1, 0.035, lambda u: max(0.05, math.sin(math.pi * u)),
                              [arch_m], pitch=0.3, droop=0.8, fold=0.2, nu=6, nv=3))
    strings = []
    for j in range(2, 13):
        a, b = Vector(arcs[0][j]), Vector(arcs[1][j])
        strings.append(tube("String", [a, (a + b) / 2, b], 0.0018, 0.0018, gold, sides=4))
    # The flower crowning the lyre.
    top = Vector((0, 0, soil + 0.6))
    petal = mat("HarpPetal", "#fff4f8", 0.4, emit="#ffd8ec", strength=0.6)
    for k in range(6):
        parts.append(leaf("Petal", tuple(top), k * math.pi / 3, 0.06, 0.025, lambda u: max(0.05, math.sin(math.pi * u) ** 0.6), [petal],
                          pitch=0.8, droop=0.9, fold=0.25, nu=5, nv=3))
    parts.append(blob("Heart", tuple(top + Vector((0, 0, 0.01))), (0.012, 0.012, 0.01), gold, 8, 5))
    for k in range(5):
        parts.append(heart_leaf("Leaf", (0, 0, soil + 0.005), k * 2 * math.pi / 5 + 0.4, 0.09, m, 0.6, 1.1))
    return [join(parts, "Foliage"), join(strings, "Voice")]

# ------------------------------------------------- bonsai master's studio ---

def _origin_at(obj, point):
    """Moves an object's origin to `point` without moving its geometry."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    p = Vector(point)
    for v in obj.data.vertices:
        v.co -= p
    obj.location = p
    return obj


def build_bonsai_studio(m, bloom=False):
    """A bonsai master's turntable on a cedar stand, blackened steel shears,
    and an Ethereal Bonsai made to be shaped: a gnarled textured trunk with
    four articulated branches, each ending in a removable, orientable foliage
    pad. Origin at the floor centre; the turntable's top at 0.6 m.
    Nodes: "Stand", "Shears" (fixed), "Turntable" (origin at its centre),
    "Pot", "Trunk", "Branch_0..3" (origin at the joint on the trunk; each
    carries its pad). ~1.15 m tall. `bloom`: the flowering variant
    (bonsai_studio_bloom), pink blossoms with golden hearts."""
    cedar = mat("Cedar", "#a8643f", 0.55)
    cedar_dark = mat("CedarDark", "#7a4529", 0.6)
    steel = mat("BlackenedSteel", "#2b2d30", 0.35, 0.85)
    bark = mat("BonsaiBark", "#5a4636", 0.85)
    bark_light = mat("BonsaiBarkLight", "#8a735e", 0.8)
    glaze = mat("BonsaiPot", "#2e4a5a", 0.3)
    pad_m = mat("EtherealLeaf", "#6fc49a", 0.55, emit="#8fffd0", strength=0.35)
    pad_m2 = mat("EtherealLeafLight", "#9fe0b8", 0.5, emit="#b8ffe0", strength=0.45)
    top = 0.55
    stand = [polish(box("Top", (0.62, 0.62, 0.05), (0, 0, top - 0.025), cedar), bevel=0.008)]
    for x in (-0.26, 0.26):
        for y in (-0.26, 0.26):
            stand.append(polish(box("Leg", (0.06, 0.06, top - 0.05), (x, y, (top - 0.05) / 2), cedar_dark), bevel=0.006))
    for z in (0.12,):
        for s in (-1, 1):
            stand.append(polish(box("Stretcher", (0.5, 0.035, 0.035), (0, s * 0.26, z), cedar_dark), bevel=0.004))
            stand.append(polish(box("Stretcher", (0.035, 0.5, 0.035), (s * 0.26, 0, z), cedar_dark), bevel=0.004))
    stand.append(polish(lathe("Bearing", [(0.09, top), (0.1, top + 0.01), (0.0, top + 0.01)], steel, segs=24, bottom=False), subdiv=0))
    stand_obj = join(stand, "Stand")
    turntable = polish(lathe("Turntable", [(0.24, top + 0.01), (0.25, top + 0.02), (0.25, top + 0.04), (0.24, top + 0.05), (0.0, top + 0.05)], cedar, segs=32,
                             bottom=True), subdiv=0)
    turntable = _origin_at(join([turntable], "Turntable"), (0, 0, top + 0.05))
    # The shears, lying open on the corner of the stand.
    shears = []
    for s in (-1, 1):
        shears.append(box("Blade", (0.12, 0.012, 0.004), (0.2 + 0.05, -0.2 + s * 0.012, top + 0.003), steel, rot=(0, 0, 0.6 + s * 0.15)))
        shears.append(polish(ring_tube("Handle", 0.025, 0.005, steel, axis="z", centre=(0.15 + s * 0.02, -0.25 + s * 0.03, top + 0.005), segs=12, sides=4), subdiv=0))
    shears.append(blob("Pivot", (0.2, -0.21, top + 0.006), (0.007, 0.007, 0.004), m["brass"], 8, 4))
    shears_obj = join(shears, "Shears")
    # The pot: a shallow glazed rectangle on little feet.
    base = top + 0.05
    pot = [polish(box("PotBody", (0.32, 0.22, 0.07), (0, 0, base + 0.045), glaze), bevel=0.01)]
    for x in (-0.12, 0.12):
        for y in (-0.08, 0.08):
            pot.append(polish(box("PotFoot", (0.03, 0.03, 0.012), (x, y, base + 0.006), glaze), bevel=0.003))
    pot.append(box("Soil", (0.29, 0.19, 0.01), (0, 0, base + 0.078), m["soil"]))
    random.seed(77)
    for k in range(5):
        pot.append(blob("Moss", (random.uniform(-0.12, 0.12), random.uniform(-0.07, 0.07), base + 0.083), (0.02, 0.02, 0.006), m["leaf_light"], 6, 3))
    pot_obj = join(pot, "Pot")
    # The trunk: a twisting S with a flared, rooted base (nebari).
    soil = base + 0.083
    spine = [(0.0, 0.0, soil), (0.03, 0.01, soil + 0.08), (-0.02, 0.0, soil + 0.16), (-0.05, -0.01, soil + 0.24), (0.0, 0.01, soil + 0.32),
             (0.04, 0.0, soil + 0.39), (0.02, 0.0, soil + 0.45)]
    pts = []
    for i in range(len(spine) - 1):
        a, b = Vector(spine[i]), Vector(spine[i + 1])
        for t in range(4):
            pts.append(a.lerp(b, t / 4))
    pts.append(Vector(spine[-1]))
    trunk = [polish(tube("Trunk", pts, 0.042, 0.012, bark, sides=10), subdiv=0)]
    # Bark ridges twisting up the trunk.
    for k in range(2):
        ridge = []
        for i, p in enumerate(pts[:-3]):
            a = k * 2 * math.pi / 5 + i * 0.25
            r = 0.042 + (0.012 - 0.042) * i / (len(pts) - 1)
            ridge.append(p + Vector((math.cos(a) * r, math.sin(a) * r, 0)))
        trunk.append(tube("Ridge", ridge, 0.005, 0.002, bark_light, sides=4))
    for k in range(5):
        a = k * 2 * math.pi / 5 + 0.3
        trunk.append(polish(tube("Root", bezier((0, 0, soil + 0.02), (math.cos(a) * 0.05, math.sin(a) * 0.05, soil + 0.005), (math.cos(a) * 0.1, math.sin(a) * 0.09, soil - 0.004), 5),
                                 0.02, 0.006, bark, sides=6), subdiv=0))
    trunk_obj = join(trunk, "Trunk")
    # Four branches, each from a joint on the trunk to a removable,
    # orientable cloud-like foliage pad (the bloom variant: pink blossoms
    # with golden hearts scattered over the pads).
    petal_m = mat("BlossomPink", "#f4a7c3", 0.45, emit="#ff9ac8", strength=0.5)
    heart_m = mat("BlossomGold", "#f2c14e", 0.3, 0.6, emit="#ffd166", strength=1.2)

    def blossoms(parts, centre, spread, count, seed):
        random.seed(seed)
        for k in range(count):
            a = random.uniform(0, 2 * math.pi)
            r = random.uniform(0.0, spread)
            p = Vector(centre) + Vector((math.cos(a) * r, math.sin(a) * r, 0.022 + random.uniform(0.0, 0.012)))
            parts.append(blob("Blossom", tuple(p), (0.016, 0.016, 0.006), petal_m, 8, 3))
            parts.append(blob("Heart", tuple(p + Vector((0, 0, 0.005))), (0.006, 0.006, 0.004), heart_m, 6, 3))

    branches = []
    joints = [(5, 0.4, 0.17), (10, 2.0, 0.16), (15, 3.6, 0.14), (20, 5.2, 0.12)]
    for i, (pi, yaw, length) in enumerate(joints):
        j = pts[pi]
        d = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        path = bezier((0, 0, 0), d * length * 0.5 + Vector((0, 0, 0.05)), d * length + Vector((0, 0, 0.02 + 0.01 * (i % 3))), 6)
        parts = [polish(tube("Branch", path, 0.013, 0.006, bark, sides=7), subdiv=0)]
        tip = Vector(path[-1])
        pad_c = tip + d * 0.02
        for k in range(4):
            off = Vector((math.cos(k * 1.6) * 0.034, math.sin(k * 1.6) * 0.034, 0.012 * (k % 2)))
            parts.append(polish(blob("Pad", tuple(pad_c + off), (0.06, 0.055, 0.026), pad_m if k % 2 else pad_m2, 10, 5), subdiv=0))
        if bloom:
            blossoms(parts, pad_c, 0.06, 6, 300 + i)
        b = join(parts, "Branch_%d" % i)
        b.location = j
        branches.append(b)
    # The apex pad on the crown.
    crown = [polish(blob("Pad", tuple(Vector(spine[-1]) + Vector((math.cos(k * 2.1) * 0.03, math.sin(k * 2.1) * 0.03, 0.02))), (0.055, 0.05, 0.026),
                         pad_m2, 10, 6), subdiv=0) for k in range(3)]
    if bloom:
        blossoms(crown, Vector(spine[-1]) + Vector((0, 0, 0.02)), 0.05, 5, 399)
    trunk_obj = join([trunk_obj] + crown, "Trunk")
    return [stand_obj, shears_obj, turntable, pot_obj, trunk_obj] + branches

# ------------------------------------------------ moon moths & pollination ---

def build_butterfly_lantern(m):
    """A moth-house lantern in brass and frosted glass, hung from a wall
    bracket near the window (origin at the bottom on the wall plane, facing
    +Y-front = Godot +Z): a hexagonal frosted-glass lantern with a round
    doorway, a perch, a pierced brass roof with a leaf finial, and a soft
    inner glow. Nodes: "Lantern" (fixed), "Glow". ~0.7 m tall."""
    brass = m["brass"]
    frosted = mat("FrostedGlass", "#eef3ee", 0.5, alpha=0.55)
    dark = mat("LanternDark", "#2a2620", 0.8)
    cy = -0.2       # the lantern's axis, out from the wall
    parts = []
    # The wall bracket: a plate, a scrolled arm, a hook.
    parts.append(polish(box("Plate", (0.08, 0.012, 0.16), (0, -0.006, 0.6), brass), bevel=0.003))
    arm = bezier((0, -0.01, 0.62), (0, -0.12, 0.72), (0, cy, 0.66), 10)
    parts.append(polish(tube("Arm", arm, 0.008, 0.006, brass, sides=8), subdiv=0))
    parts.append(polish(tube("Scroll", bezier((0, -0.01, 0.54), (0, -0.09, 0.56), (0, -0.11, 0.66), 8), 0.005, 0.004, brass, sides=6), subdiv=0))
    parts.append(polish(tube("Chain", [(0, cy, 0.66), (0, cy, 0.6)], 0.004, 0.004, brass, sides=6), subdiv=0))
    # The hexagonal body: brass posts, frosted panes, a base and a roof.
    base_z, top_z, r = 0.22, 0.48, 0.1
    for k in range(6):
        a = k * math.pi / 3
        x, y = math.cos(a) * r, cy + math.sin(a) * r
        parts.append(polish(tube("Post", [(x, y, base_z), (x, y, top_z)], 0.005, 0.005, brass, sides=6), subdiv=0))
    panes = lathe("Panes", [(r * 0.97, base_z + 0.01), (r * 0.97, top_z - 0.01)], frosted, segs=6, bottom=False, at=(0, cy, 0))
    panes.rotation_euler = (0, 0, 0)
    parts.append(polish(panes, solid=0.003))
    # The doorway: a dark round hole with a brass ring, and a perch below it.
    door_y = cy - r * 0.97 - 0.002
    parts.append(lathe("Door", [(0.0, 0.0), (0.022, 0.0)], dark, segs=16, bottom=False, at=(0, 0, 0)))
    parts[-1].rotation_euler = (math.radians(90), 0, 0)
    parts[-1].location = (0, door_y - 0.001, 0.38)
    parts.append(polish(ring_tube("DoorRing", 0.024, 0.003, brass, axis="y", centre=(0, door_y - 0.002, 0.38), segs=16, sides=5), subdiv=0))
    parts.append(polish(tube("Perch", [(0, door_y, 0.33), (0, door_y - 0.05, 0.33)], 0.004, 0.004, brass, sides=6), subdiv=0))
    parts.append(polish(lathe("Base", [(0.0, base_z - 0.03), (0.06, base_z - 0.03), (0.11, base_z - 0.005), (0.115, base_z + 0.01), (0.0, base_z + 0.01)],
                              brass, segs=6, bottom=False, at=(0, cy, 0)), bevel=0.002))
    parts.append(polish(lathe("Drop", [(0.0, base_z - 0.09), (0.012, base_z - 0.07), (0.02, base_z - 0.04), (0.0, base_z - 0.03)], brass, segs=12, bottom=False,
                              at=(0, cy, 0)), subdiv=0))
    roof = polish(lathe("Roof", [(0.12, top_z), (0.125, top_z + 0.01), (0.09, top_z + 0.06), (0.03, top_z + 0.1), (0.012, top_z + 0.11)], brass, segs=6,
                        bottom=True, at=(0, cy, 0)), solid=0.002)
    parts.append(roof)
    # Pierced stars in the roof, and a brass leaf finial.
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        parts.append(blob("Pierce", (math.cos(a) * 0.08, cy + math.sin(a) * 0.08, top_z + 0.04), (0.008, 0.008, 0.004), mat("PierceGlow", "#fff1c2", 0.3,
                                                                                                                        emit="#ffd77a", strength=2.0), 5, 3))
    parts.append(polish(leaf("Finial", (0, cy, top_z + 0.11), 0.0, 0.06, 0.02, lambda u: max(0.05, math.sin(math.pi * u)), [brass], pitch=1.4, droop=0.6,
                             fold=0.3, nu=5, nv=2), solid=0.002))
    glow = blob("Glow", (0, cy, 0.35), (0.05, 0.05, 0.07), mat("LanternGlow", "#fff4d0", 0.3, emit="#ffd98a", strength=3.0), 12, 8)
    glow.name = "Glow"
    return [join(parts, "Lantern"), glow]


def _moth(species, m, base_mat, pattern_mat, glow_mat, body_mat, size, pick):
    """One moth, built at the origin facing +Y: a furry body and four wings
    (fore and hind on each side) with patterned faces. Returns the body and
    the two wing groups ("WingL_x", "WingR_x"), origins at the body."""
    body = [polish(blob("Thorax", (0, 0.0, 0), (0.006 * size, 0.009 * size, 0.006 * size), body_mat, 10, 6), subdiv=0)]
    body.append(polish(blob("Abdomen", (0, -0.016 * size, 0), (0.005 * size, 0.012 * size, 0.005 * size), body_mat, 10, 6), subdiv=0))
    for s in (-1, 1):
        body.append(tube("Antenna", bezier((s * 0.002, 0.008 * size, 0.003), (s * 0.008 * size, 0.018 * size, 0.008 * size), (s * 0.014 * size, 0.024 * size, 0.006 * size), 5),
                         0.0009, 0.0006, body_mat, sides=4))
    body_obj = join(body, "Body_%s" % species)
    wings = []
    for side, name in ((1, "WingR_%s" % species), (-1, "WingL_%s" % species)):
        yaw = -side * math.pi / 2
        fore = leaf("Fore", (side * 0.004, 0.002, 0.0), yaw + side * 0.35, 0.04 * size, 0.018 * size,
                    lambda u: max(0.08, math.sin(math.pi * min(1.0, u * 0.85 + 0.15)) ** 0.7), [base_mat, pattern_mat, glow_mat],
                    pitch=0.08, droop=0.1, fold=0.05, nu=14, nv=8, pick=pick)
        hind = leaf("Hind", (side * 0.004, -0.006 * size, 0.0), yaw - side * 0.45, 0.03 * size, 0.016 * size,
                    lambda u: max(0.08, math.sin(math.pi * min(1.0, u * 0.9 + 0.1))), [base_mat, pattern_mat, glow_mat],
                    pitch=0.05, droop=0.15, fold=0.05, nu=10, nv=8, pick=pick)
        w = join([polish(fore, solid=0.0005), polish(hind, solid=0.0005)], name)
        wings.append(w)
    return [body_obj] + wings


def _celestial_pattern(u, v):
    """Glowing rim, and a scatter of little silver stars."""
    if u > 0.9 or abs(v) > 0.88:
        return 2
    h = math.sin(int(u * 14) * 12.9898 + int((v + 1) * 4) * 78.233) * 43758.5453
    return 1 if (h - math.floor(h)) > 0.8 and u > 0.2 else 0


def _golden_pattern(u, v):
    """Gilded rim and a round amber eyespot with a pale centre."""
    if u > 0.9:
        return 2
    d = math.hypot((u - 0.6) * 1.6, v * 0.9)
    if d < 0.14:
        return 2
    return 1 if d < 0.32 else 0


def build_moon_moths(m):
    """Two luminous moon moths (origins at their bodies, facing +Y): the
    "Celestial" one, midnight blue with silver star spots and glowing rims,
    and the "Golden" one, cream and gold with amber eyespots. Nodes:
    "Body_Celestial", "WingL_Celestial", "WingR_Celestial", and the same for
    "Golden". ~8 cm across."""
    celestial = _moth("Celestial", m, mat("MothNight", "#24306a", 0.5, emit="#2a3c8a", strength=0.4),
                      mat("MothStar", "#e8f0ff", 0.3, emit="#cfe0ff", strength=1.8), mat("MothRimBlue", "#9fd8ff", 0.3, emit="#7fd0ff", strength=2.5),
                      mat("MothFurBlue", "#c8d0e8", 0.9), 1.0, _celestial_pattern)
    golden = _moth("Golden", m, mat("MothCream", "#f2e2b8", 0.5, emit="#c9a860", strength=0.25),
                   mat("MothEye", "#d98a2b", 0.35, 0.3, emit="#ffb340", strength=1.4), mat("MothRimGold", "#ffe08a", 0.3, 0.6, emit="#ffd060", strength=2.2),
                   mat("MothFurGold", "#efe0c0", 0.9), 1.15, _golden_pattern)
    for o in golden:
        o.location.x += 0.12
    return celestial + golden


def build_dandelion_seeds(m):
    """Magic dandelion seeds: "Seed" (one floating seed with its glowing
    pappus, origin at the seed) and "Puff" (a whole seed clock, the ripe
    hybrid seed waiting to be gathered, origin at its stalk's foot)."""
    fluff = mat("Pappus", "#fffbe8", 0.4, emit="#fff2c0", strength=1.6, alpha=0.8)
    seed_m = mat("DandelionSeed", "#8a6a3e", 0.7)
    gold = mat("PollenGold", "#ffd76a", 0.3, 0.4, emit="#ffc94a", strength=2.5)
    seed = [blob("Achene", (0, 0, 0), (0.0015, 0.0015, 0.005), seed_m, 6, 4),
            tube("Beak", [(0, 0, 0.004), (0, 0, 0.02)], 0.0005, 0.0004, fluff, sides=3)]
    for k in range(12):
        a = 2 * math.pi * k / 12
        seed.append(tube("Hair", [(0, 0, 0.02), (math.cos(a) * 0.012, math.sin(a) * 0.012, 0.026)], 0.0004, 0.0003, fluff, sides=3))
    one = join(seed, "Seed")
    puff = [polish(tube("Stalk", bezier((0.1, 0, 0), (0.1, 0, 0.06), (0.105, 0, 0.12), 6), 0.003, 0.002, m["stem"], sides=5), subdiv=0)]
    puff.append(blob("Receptacle", (0.105, 0, 0.12), (0.006, 0.006, 0.005), gold, 8, 5))
    for k in range(26):
        z = 1 - 2 * (k + 0.5) / 26
        a = k * 2.399
        rr = math.sqrt(max(0.0, 1 - z * z))
        d = Vector((math.cos(a) * rr, math.sin(a) * rr, z))
        p0 = Vector((0.105, 0, 0.12))
        p1 = p0 + d * 0.03
        puff.append(tube("Ray", [p0, p1], 0.0005, 0.0004, fluff, sides=3))
        puff.append(blob("Tuft", tuple(p1), (0.004, 0.004, 0.004), fluff, 5, 3))
    clock = join(puff, "Puff")
    return [one, clock]

# ------------------------------------------------ director's glazed office ---

def _marker(name, at):
    o = bpy.data.objects.new(name, None)
    o.empty_display_size = 0.1
    o.location = at
    bpy.context.scene.collection.objects.link(o)
    return o


def build_director_office(m):
    """The director's glazed office: an atelier-style glass room against the
    back wall of the shop (origin at the floor on the back wall's line, the
    room opening towards -Y = Godot +Z). Warm oak frames and clear glass on
    three sides with an open door, no roof (the camera looks in from above),
    an oak plank floor, a walnut desk with a laptop where the director's
    hands rest, a leather chair, ledgers, a brass desk lamp, a botanical
    bookcase and indoor plants. 3.2 x 2.6 m, 2.5 m tall.
    Nodes: "Office" (all), "LampGlow"; markers "SeatPos" (the floor under
    the chair's seat, facing the desk), "InsideDoor" and "OutsideDoor"."""
    W, D, H = 3.2, 2.6, 2.5
    oak = m["oak"]
    oak_dark = mat("OakFrame", "#8a5a36", 0.45)
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    glass = mat("OfficeGlass", "#e8f4f2", 0.03, alpha=0.16)
    brass = m["brass"]
    leather = mat("ChairLeather", "#6b3f2a", 0.55)
    steel = mat("BlackenedSteel", "#2b2d30", 0.35, 0.85)
    paper = mat("LedgerPaper", "#efe6d0", 0.8)
    covers = [mat("LedgerGreen", "#3f6b4a", 0.6), mat("LedgerRed", "#7a3b32", 0.6), mat("LedgerBlue", "#34506e", 0.6), mat("LedgerOchre", "#b0843a", 0.6)]
    screen = mat("LaptopScreen", "#cfe9e2", 0.2, emit="#bfe8dc", strength=1.2)
    alu = mat("Aluminium", "#c8cbcf", 0.3, 0.9)
    parts = []
    # Floor: oak planks on a low platform.
    for i in range(8):
        parts.append(polish(box("Plank", (W / 8 - 0.006, D, 0.03), (-W / 2 + (i + 0.5) * W / 8, -D / 2, 0.015), oak if i % 2 else oak_dark), bevel=0.003))

    def frame_wall(x0, y0, x1, y1, door=None):
        """Posts, rails, a wood panel below 0.9 m and glass above, from
        (x0, y0) to (x1, y1); `door` = (a, b) fractions left open."""
        p0, p1 = Vector((x0, y0, 0)), Vector((x1, y1, 0))
        d = p1 - p0
        length = d.length
        u = d.normalized()
        yaw = math.atan2(u.y, u.x)
        n = max(2, round(length / 0.7))
        for k in range(n + 1):
            t = k / n
            if door and door[0] < t < door[1]:
                continue
            c = p0 + d * t
            parts.append(polish(box("Post", (0.07, 0.07, H), (c.x, c.y, H / 2), oak_dark, rot=(0, 0, yaw)), bevel=0.008))
        spans = [(0.0, 1.0)] if not door else [(0.0, door[0]), (door[1], 1.0)]
        for a, b in spans:
            ca = p0 + d * (a + b) / 2
            seg = length * (b - a)
            for z in (0.06, 0.9, H - 0.04):
                parts.append(polish(box("Rail", (seg, 0.06, 0.06), (ca.x, ca.y, z), oak_dark, rot=(0, 0, yaw)), bevel=0.006))
            parts.append(polish(box("Panel", (seg, 0.025, 0.8), (ca.x, ca.y, 0.48), oak, rot=(0, 0, yaw)), bevel=0.004))
            parts.append(box("Glass", (seg, 0.008, H - 1.0), (ca.x, ca.y, 0.9 + (H - 1.0) / 2), glass, rot=(0, 0, yaw)))
            # Muntins: the atelier grid.
            for zz in (1.45, 2.0):
                parts.append(box("Muntin", (seg, 0.03, 0.025), (ca.x, ca.y, zz), oak_dark, rot=(0, 0, yaw)))
        if door:
            # The lintel over the doorway.
            ca = p0 + d * (door[0] + door[1]) / 2
            parts.append(polish(box("Lintel", (length * (door[1] - door[0]) + 0.07, 0.07, 0.1), (ca.x, ca.y, 2.1), oak_dark, rot=(0, 0, yaw)), bevel=0.006))
            parts.append(box("Transom", (length * (door[1] - door[0]), 0.008, H - 2.15), (ca.x, ca.y, 2.15 + (H - 2.15) / 2), glass, rot=(0, 0, yaw)))

    frame_wall(-W / 2, 0.0, -W / 2, -D)
    frame_wall(W / 2, 0.0, W / 2, -D)
    door = (0.62, 0.9)
    frame_wall(-W / 2, -D, W / 2, -D, door)
    # The door, open inwards against the right wall: an oak frame with glass.
    hinge = Vector((-W / 2 + W * door[1], -D, 0))
    leaf_w = W * (door[1] - door[0]) - 0.03
    leaf_c = hinge + Vector((0, leaf_w / 2, 0)) + Vector((-0.04, 0, 0))
    parts.append(polish(box("DoorFrame", (0.04, leaf_w, 2.05), (leaf_c.x, leaf_c.y, 1.04), oak_dark), bevel=0.005))
    parts.append(box("DoorGlass", (0.012, leaf_w - 0.14, 1.7), (leaf_c.x, leaf_c.y, 1.1), glass))
    parts.append(polish(tube("Handle", [(leaf_c.x - 0.03, leaf_c.y + leaf_w * 0.38, 1.0), (leaf_c.x - 0.07, leaf_c.y + leaf_w * 0.38, 1.0)], 0.012, 0.012, brass,
                             sides=8), subdiv=0))
    # A rug under the desk.
    parts.append(polish(box("Rug", (1.9, 1.5, 0.012), (-0.3, -1.15, 0.036), mat("OfficeRug", "#6d7f5a", 0.95)), bevel=0.003))
    for k in range(6):
        parts.append(box("RugStripe", (1.9, 0.04, 0.003), (-0.3, -0.5 - k * 0.26, 0.043), mat("OfficeRugStripe", "#c9b98a", 0.9)))
    # The walnut desk: top at 0.79 m, a drawer pedestal and steel legs.
    seat = Vector((-0.3, -0.72, 0.0))
    desk_c = Vector((-0.3, -1.38, 0.0))
    parts.append(polish(box("DeskTop", (1.5, 0.75, 0.045), (desk_c.x, desk_c.y, 0.77), walnut), bevel=0.01))
    parts.append(polish(box("Pedestal", (0.42, 0.62, 0.72), (desk_c.x + 0.48, desk_c.y, 0.39), walnut), bevel=0.008))
    for k in range(3):
        parts.append(polish(box("Drawer", (0.38, 0.01, 0.2), (desk_c.x + 0.48, desk_c.y + 0.315, 0.16 + k * 0.23), mat("WalnutGroove", "#3e2617", 0.65)), bevel=0.003))
        parts.append(polish(tube("Pull", [(desk_c.x + 0.42, desk_c.y + 0.33, 0.2 + k * 0.23), (desk_c.x + 0.54, desk_c.y + 0.33, 0.2 + k * 0.23)], 0.006, 0.006,
                                 brass, sides=6), subdiv=0))
    for sx in (-0.7,):
        for sy in (-0.33, 0.33):
            parts.append(polish(box("Leg", (0.04, 0.04, 0.75), (desk_c.x + sx, desk_c.y + sy, 0.375), steel), bevel=0.004))
    parts.append(polish(box("Modesty", (1.0, 0.02, 0.45), (desk_c.x - 0.2, desk_c.y - 0.33, 0.5), walnut), bevel=0.004))
    # The laptop: its keyboard where the seated director's hands land.
    lap = Vector((seat.x, seat.y - 0.58, 0.79))
    parts.append(polish(box("LaptopBase", (0.4, 0.26, 0.016), (lap.x, lap.y, lap.z + 0.008), alu), bevel=0.003))
    parts.append(box("Keys", (0.34, 0.12, 0.003), (lap.x, lap.y + 0.02, lap.z + 0.017), steel))
    hinge_y = lap.y - 0.13
    lid = polish(box("LaptopLid", (0.4, 0.012, 0.26), (lap.x, hinge_y - 0.03, lap.z + 0.13), alu, rot=(math.radians(-15), 0, 0)), bevel=0.003)
    parts.append(lid)
    parts.append(box("Screen", (0.36, 0.003, 0.22), (lap.x, hinge_y - 0.022, lap.z + 0.135), screen, rot=(math.radians(-15), 0, 0)))
    # Ledgers: a stack and one open.
    for k in range(4):
        parts.append(polish(box("Ledger", (0.26, 0.34, 0.045), (desk_c.x - 0.52, desk_c.y - 0.12, 0.815 + k * 0.046), covers[k], rot=(0, 0, 0.08 * (k % 2))), bevel=0.004))
    for s in (-1, 1):
        parts.append(polish(box("OpenPage", (0.2, 0.28, 0.012), (seat.x + 0.42 + s * 0.1, desk_c.y + 0.12, 0.8), paper, rot=(0, s * 0.06, 0.15)), bevel=0.002))
    # The brass desk lamp.
    lamp_at = Vector((desk_c.x + 0.55, desk_c.y - 0.2, 0.79))
    parts.append(polish(lathe("LampBase", [(0.08, 0.0), (0.085, 0.01), (0.06, 0.025), (0.0, 0.03)], brass, segs=20, bottom=True, at=tuple(lamp_at)), subdiv=0))
    arm = bezier(lamp_at + Vector((0, 0, 0.03)), lamp_at + Vector((0.02, 0.05, 0.3)), lamp_at + Vector((-0.08, 0.14, 0.42)), 8)
    parts.append(polish(tube("LampArm", arm, 0.008, 0.008, brass, sides=6), subdiv=0))
    shade_at = Vector(arm[-1])
    parts.append(polish(lathe("Shade", [(0.02, 0.0), (0.06, -0.05), (0.09, -0.11), (0.085, -0.115)], mat("ShadeGreen", "#2f5d45", 0.4, 0.3), segs=20,
                              bottom=False, at=tuple(shade_at)), solid=0.003))
    glow = blob("LampGlow", tuple(shade_at + Vector((0, 0, -0.08))), (0.035, 0.035, 0.03), mat("Bulb", "#fff3cf", 0.2, emit="#ffd98a", strength=4.0), 10, 6)
    # The leather swivel chair (seat 0.5 m).
    parts.append(polish(box("ChairSeat", (0.52, 0.5, 0.09), (seat.x, seat.y, 0.47), leather), bevel=0.03))
    parts.append(polish(box("ChairBack", (0.5, 0.09, 0.62), (seat.x, seat.y + 0.26, 0.86), leather, rot=(math.radians(-8), 0, 0)), bevel=0.03))
    for s in (-1, 1):
        parts.append(polish(box("ChairArm", (0.06, 0.38, 0.05), (seat.x + s * 0.29, seat.y + 0.02, 0.66), leather), bevel=0.015))
        parts.append(polish(tube("ArmPost", [(seat.x + s * 0.29, seat.y + 0.1, 0.5), (seat.x + s * 0.29, seat.y + 0.1, 0.64)], 0.012, 0.012, steel, sides=6), subdiv=0))
    parts.append(polish(tube("Column", [(seat.x, seat.y, 0.08), (seat.x, seat.y, 0.43)], 0.025, 0.025, steel, sides=10), subdiv=0))
    for k in range(5):
        a = k * 2 * math.pi / 5
        parts.append(polish(tube("Spoke", [(seat.x, seat.y, 0.08), (seat.x + math.cos(a) * 0.3, seat.y + math.sin(a) * 0.3, 0.05)], 0.018, 0.014, steel,
                                 sides=6), subdiv=0))
        parts.append(blob("Caster", (seat.x + math.cos(a) * 0.3, seat.y + math.sin(a) * 0.3, 0.03), (0.025, 0.025, 0.025), steel, 8, 5))
    # The botanical bookcase along the left wall.
    bx = -W / 2 + 0.2
    for z in (0.04, 0.5, 0.95, 1.4, 1.85):
        parts.append(polish(box("Shelf", (0.3, 1.3, 0.03), (bx, -1.0, z), oak), bevel=0.004))
    for y in (-0.35, -1.65):
        parts.append(polish(box("Side", (0.3, 0.03, 1.9), (bx, y, 0.95), oak_dark), bevel=0.004))
    random.seed(88)
    for z in (0.055, 0.515, 0.965, 1.415):
        y = -1.6
        while y < -0.45:
            w = random.uniform(0.035, 0.06)
            h = random.uniform(0.22, 0.32)
            if random.random() < 0.18:
                small_pot(parts, m, (bx, y + 0.06, z), r=0.045, leaf_count=4, seed=int(y * 100))
                y += 0.16
                continue
            parts.append(box("Book", (0.2, w, h), (bx, y, z + h / 2), covers[random.randrange(4)], rot=(0, 0, 0)))
            y += w + 0.005
    # A trailing pothos on top of the bookcase.
    small_pot(parts, m, (bx, -0.7, 1.865), r=0.06, leaf_count=6, seed=7)
    vine(parts, m, Vector((bx + 0.05, -0.7, 1.95)), Vector((0.2, -0.3, -1)), 0.8, 0.6, 41, leaves=7)
    # Indoor plants: a big monstera in the back right corner, a small one
    # on the desk.
    pot_parts, soil = pot_ceramic(m, mat("PotCream", "#e9e0cc", 0.4), r=0.2, h=0.34)
    for o in pot_parts:
        o.location = (W / 2 - 0.4, -0.4, 0.03)
    parts += pot_parts
    for i in range(7):
        a = i * 2 * math.pi / 7
        base = (W / 2 - 0.4, -0.4, 0.03 + soil)
        parts.append(tube("Petiole", bezier(base, (base[0] + math.cos(a) * 0.15, base[1] + math.sin(a) * 0.15, base[2] + 0.5),
                                            (base[0] + math.cos(a) * 0.32, base[1] + math.sin(a) * 0.32, base[2] + 0.7 + 0.1 * (i % 2)), 6),
                          0.008, 0.006, m["stem"], sides=5))
        parts.append(monstera_leaf("Leaf", (base[0] + math.cos(a) * 0.32, base[1] + math.sin(a) * 0.32, base[2] + 0.7 + 0.1 * (i % 2)), a, 0.32, m, 0.3, 0.9))
    small_pot(parts, m, (desk_c.x - 0.6, desk_c.y + 0.25, 0.79), r=0.05, leaf_count=5, seed=3)
    office = join(parts, "Office")
    markers = [_marker("SeatPos", tuple(seat)), _marker("InsideDoor", (-W / 2 + W * (door[0] + door[1]) / 2, -D + 0.5, 0)),
               _marker("OutsideDoor", (-W / 2 + W * (door[0] + door[1]) / 2, -D - 0.6, 0))]
    return [office, glow] + markers

def build_propagation_bar(m):
    """The Propagation Bar: a walnut console with a raised rack holding four
    blown-glass rooting vases in brass rings (the vases themselves are
    propagation_vase.glb, placed by Godot on the markers). Origin at the
    floor centre, facing +Y-front (Godot +Z). 1.0 x 0.4 m, 1.05 m tall.
    Nodes: "Bar"; markers "Slot_0..3" (the base of each vase)."""
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    walnut_dark = mat("WalnutGroove", "#3e2617", 0.65)
    brass = m["brass"]
    parts = [polish(box("Top", (1.0, 0.4, 0.04), (0, 0, 0.8), walnut), bevel=0.008)]
    for x in (-0.45, 0.45):
        for y in (-0.15, 0.15):
            parts.append(polish(box("Leg", (0.05, 0.05, 0.78), (x, y, 0.39), walnut_dark), bevel=0.006))
    parts.append(polish(box("Shelf", (0.94, 0.34, 0.025), (0, 0, 0.18), walnut), bevel=0.005))
    parts.append(polish(box("Apron", (0.9, 0.02, 0.08), (0, -0.19, 0.74), walnut_dark), bevel=0.004))
    # The raised rack: a walnut rail on two brass uprights, four brass rings.
    for x in (-0.44, 0.44):
        parts.append(polish(tube("Upright", [(x, 0.08, 0.82), (x, 0.08, 1.02)], 0.009, 0.009, brass, sides=8), subdiv=0))
    parts.append(polish(box("Rail", (0.92, 0.06, 0.025), (0, 0.08, 1.02), walnut), bevel=0.005))
    slots = []
    for i in range(4):
        x = -0.33 + i * 0.22
        parts.append(polish(lathe("Coaster", [(0.055, 0.82), (0.06, 0.826), (0.0, 0.828)], walnut_dark, segs=20, bottom=False), subdiv=0))
        parts[-1].location = (x, -0.02, 0)
        parts.append(polish(ring_tube("Ring", 0.05, 0.005, brass, axis="z", centre=(x, -0.02, 0.9), segs=20, sides=5), subdiv=0))
        parts.append(polish(tube("Hanger", [(x, 0.08, 1.01), (x, 0.03, 0.96), (x, -0.02, 0.905)], 0.004, 0.004, brass, sides=5), subdiv=0))
        slots.append(_marker("Slot_%d" % i, (x, -0.02, 0.828)))
    # A tidy row of brass labels along the apron, and a little watering can.
    for i in range(4):
        parts.append(polish(box("Label", (0.07, 0.006, 0.03), (-0.33 + i * 0.22, -0.202, 0.75), brass), bevel=0.002))
    watering_can(parts, (0.3, 0.05, 0.2), m)
    return [join(parts, "Bar")] + slots

def build_hybrid_greenhouse(m):
    """The Cross-Breeding Greenhouse: a table-top glass house on a walnut
    console, gilded brass frame with a pitched roof, two pollen pedestals
    side by side and a glass bell in the middle where the hybrid seed
    forms. Origin at the floor centre, facing +Y-front (Godot +Z).
    1.1 x 0.55 m, 1.45 m tall. Nodes: "Console", "Frame" (brass), "Glass",
    "Bell", "BellGlow" (the seed's light); markers "Pedestal_0", "Pedestal_1"
    (where each parent plant stands) and "Seed" (under the bell)."""
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    walnut_dark = mat("WalnutGroove", "#3e2617", 0.65)
    gold = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    glass = mat("GreenhouseGlass", "#eef8f4", 0.03, alpha=0.18)
    moss = mat("PedestalMoss", "#6f9a4a", 0.9)
    pollen = mat("PollenGlow", "#ffe39a", 0.3, emit="#ffd36a", strength=1.6)
    W, D, top = 1.1, 0.55, 0.78
    console = [polish(box("Top", (W, D, 0.04), (0, 0, top - 0.02), walnut), bevel=0.008)]
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        for y in (-D / 2 + 0.05, D / 2 - 0.05):
            console.append(polish(box("Leg", (0.045, 0.045, top - 0.04), (x, y, (top - 0.04) / 2), walnut_dark), bevel=0.005))
    console.append(polish(box("Shelf", (W - 0.1, D - 0.1, 0.025), (0, 0, 0.16), walnut), bevel=0.004))
    console_obj = join(console, "Console")
    # The brass frame: a base sill, corner posts, eaves and a pitched roof.
    gw, gd, wall_h, ridge = W - 0.08, D - 0.08, 0.42, 0.2
    z0 = top
    frame = []
    for x in (-gw / 2, gw / 2):
        frame.append(polish(tube("Sill", [(x, -gd / 2, z0 + 0.01), (x, gd / 2, z0 + 0.01)], 0.009, 0.009, gold, sides=6), subdiv=0))
    for y in (-gd / 2, gd / 2):
        frame.append(polish(tube("Sill", [(-gw / 2, y, z0 + 0.01), (gw / 2, y, z0 + 0.01)], 0.009, 0.009, gold, sides=6), subdiv=0))
        frame.append(polish(tube("Eave", [(-gw / 2, y, z0 + wall_h), (gw / 2, y, z0 + wall_h)], 0.008, 0.008, gold, sides=6), subdiv=0))
    for x in (-gw / 2, 0.0, gw / 2):
        for y in (-gd / 2, gd / 2):
            if x == 0.0:
                continue
            frame.append(polish(tube("Post", [(x, y, z0), (x, y, z0 + wall_h)], 0.008, 0.008, gold, sides=6), subdiv=0))
        # Gable rafters up to the ridge.
        frame.append(polish(tube("Rafter", [(x, -gd / 2, z0 + wall_h), (x, 0, z0 + wall_h + ridge), (x, gd / 2, z0 + wall_h)], 0.007, 0.007, gold, sides=6), subdiv=0))
    frame.append(polish(tube("Ridge", [(-gw / 2 - 0.03, 0, z0 + wall_h + ridge), (gw / 2 + 0.03, 0, z0 + wall_h + ridge)], 0.01, 0.01, gold, sides=6), subdiv=0))
    for x in (-gw / 2 - 0.03, gw / 2 + 0.03):
        frame.append(blob("Finial", (x, 0, z0 + wall_h + ridge), (0.018, 0.018, 0.018), gold, 8, 5))
    # Mullions on the long sides.
    for k in (1, 2, 4, 5):
        x = -gw / 2 + gw * k / 6
        for y in (-gd / 2, gd / 2):
            frame.append(tube("Mullion", [(x, y, z0), (x, y, z0 + wall_h)], 0.004, 0.004, gold, sides=4))
    frame_obj = join(frame, "Frame")
    panes = []
    for y in (-gd / 2, gd / 2):
        panes.append(box("Pane", (gw, 0.004, wall_h), (0, y, z0 + wall_h / 2), glass))
        tilt = math.atan2(ridge, gd / 2)
        length = math.hypot(ridge, gd / 2)
        panes.append(box("Roof", (gw, length, 0.004), (0, y / 2, z0 + wall_h + ridge / 2), glass, rot=(tilt if y < 0 else -tilt, 0, 0)))
    for x in (-gw / 2, gw / 2):
        panes.append(box("Pane", (0.004, gd, wall_h), (x, 0, z0 + wall_h / 2), glass))
    glass_obj = join(panes, "Glass")
    # Two pollen pedestals: walnut drums topped with moss and golden pollen.
    markers = []
    for i, x in enumerate((-0.3, 0.3)):
        ped = [polish(lathe("Pedestal", [(0.085, z0), (0.09, z0 + 0.01), (0.075, z0 + 0.05), (0.08, z0 + 0.06), (0.0, z0 + 0.06)], walnut, segs=20,
                            bottom=False, at=(x, 0, 0)), bevel=0.002)]
        ped.append(polish(blob("Moss", (x, 0, z0 + 0.065), (0.07, 0.07, 0.015), moss, 10, 5), subdiv=0))
        random.seed(40 + i)
        for k in range(6):
            a = random.uniform(0, 2 * math.pi)
            ped.append(blob("Pollen", (x + math.cos(a) * 0.05, math.sin(a) * 0.05, z0 + 0.08), (0.006, 0.006, 0.006), pollen, 5, 3))
        frame_obj = join([frame_obj] + ped, "Frame")
        markers.append(_marker("Pedestal_%d" % i, (x, 0, z0 + 0.075)))
    # The central bell jar where the seed forms.
    bell = polish(lathe("Bell", [(0.07, z0 + 0.005), (0.072, z0 + 0.08), (0.06, z0 + 0.15), (0.03, z0 + 0.19), (0.0, z0 + 0.2)], glass, segs=24, bottom=False),
                  solid=0.003, subdiv=0)
    bell.name = "Bell"
    knob = polish(blob("Knob", (0, 0, z0 + 0.205), (0.014, 0.014, 0.012), gold, 8, 5), subdiv=0)
    bell = join([bell, knob], "Bell")
    seed_glow = blob("BellGlow", (0, 0, z0 + 0.04), (0.018, 0.018, 0.022), pollen, 10, 6)
    seed_glow.name = "BellGlow"
    markers.append(_marker("Seed", (0, 0, z0 + 0.03)))
    return [console_obj, frame_obj, glass_obj, bell, seed_glow] + markers

def build_botanical_cat(m):
    """The shop's botanical cat: a warm ginger tabby with a cream chest and
    paws, green eyes, a brass collar with a little golden leaf pendant.
    Sitting-standing pose, origin between the paws, facing -Y (Godot +Z).
    ~0.32 m tall. Nodes: "Body", "Head", "Tail" (Godot sways the tail and
    tilts the head)."""
    fur = mat("CatGinger", "#d98a46", 0.85)
    stripe = mat("CatStripe", "#a85a26", 0.85)
    cream = mat("CatCream", "#f3e3c8", 0.85)
    pink = mat("CatPink", "#e7a3a3", 0.6)
    eye = mat("CatEye", "#7fbf5a", 0.2, emit="#5fa040", strength=0.4)
    pupil = mat("CatPupil", "#1a1612", 0.3)
    brass = m["brass"]
    gold_leaf = mat("GoldLeaf", "#e8c15a", 0.25, 0.9, emit="#d6a73a", strength=0.4)
    body = [polish(blob("Torso", (0, 0.02, 0.12), (0.075, 0.12, 0.09), fur, 14, 9), subdiv=0)]
    body.append(polish(blob("Chest", (0, -0.07, 0.13), (0.055, 0.04, 0.07), cream, 12, 7), subdiv=0))
    for x in (-0.04, 0.04):
        body.append(polish(tube("FrontLeg", [(x, -0.07, 0.11), (x, -0.08, 0.02)], 0.022, 0.019, fur, sides=8), subdiv=0))
        body.append(polish(blob("Paw", (x, -0.09, 0.012), (0.024, 0.03, 0.014), cream, 10, 5), subdiv=0))
        body.append(polish(blob("Haunch", (x * 1.4, 0.08, 0.07), (0.04, 0.06, 0.055), fur, 10, 6), subdiv=0))
        body.append(polish(blob("BackPaw", (x * 1.4, 0.04, 0.012), (0.024, 0.04, 0.013), cream, 10, 5), subdiv=0))
    for k in range(4):
        z = 0.08 + k * 0.03
        body.append(polish(ring_tube("Stripe", 0.07, 0.006, stripe, axis="y", centre=(0, 0.06 + k * 0.012, z), segs=14, sides=4, tilt=0.0), subdiv=0))
    # The brass collar and its golden leaf.
    body.append(polish(ring_tube("Collar", 0.048, 0.006, brass, axis="z", centre=(0, -0.05, 0.2), segs=20, sides=6, tilt=0.35), subdiv=0))
    body.append(polish(leaf("LeafPendant", (0, -0.1, 0.18), math.pi, 0.035, 0.014, lambda u: max(0.05, math.sin(math.pi * u)), [gold_leaf],
                            pitch=-1.2, droop=0.2, fold=0.25, nu=5, nv=2), solid=0.002))
    body_obj = join(body, "Body")
    head = [polish(blob("Skull", (0, -0.06, 0.27), (0.062, 0.056, 0.052), fur, 14, 9), subdiv=0)]
    head.append(polish(blob("Muzzle", (0, -0.11, 0.255), (0.028, 0.018, 0.02), cream, 10, 6), subdiv=0))
    head.append(blob("Nose", (0, -0.126, 0.265), (0.008, 0.005, 0.006), pink, 6, 4))
    for x in (-1, 1):
        head.append(polish(lathe("Ear", [(0.022, 0.0), (0.012, 0.03), (0.0, 0.045)], fur, segs=6, bottom=True, at=(x * 0.034, -0.05, 0.31)), subdiv=0))
        head.append(polish(lathe("EarIn", [(0.013, 0.004), (0.006, 0.026), (0.0, 0.036)], pink, segs=6, bottom=True, at=(x * 0.034, -0.056, 0.31)), subdiv=0))
        head.append(blob("Eye", (x * 0.024, -0.108, 0.282), (0.012, 0.006, 0.013), eye, 10, 6))
        head.append(blob("Pupil", (x * 0.024, -0.113, 0.282), (0.004, 0.003, 0.01), pupil, 6, 4))
        for k in range(2):
            head.append(tube("Whisker", [(x * 0.02, -0.12, 0.255 - k * 0.006), (x * 0.07, -0.13, 0.262 - k * 0.012)], 0.0012, 0.0008, cream, sides=3))
    head_obj = join(head, "Head")
    tail = tube("Tail", bezier((0, 0.13, 0.05), (0.09, 0.2, 0.02), (0.11, 0.12, 0.1), 10), 0.02, 0.012, fur, sides=8)
    tail_obj = join([polish(tail, subdiv=0)], "Tail")
    return [body_obj, head_obj, tail_obj]


def build_cat_basket(m):
    """The cat's woven basket near the sofa: a low round rattan basket with a
    thick rim and a plush sage cushion. Origin at the floor centre. 0.5 m
    across. Node: "Basket"."""
    weave = lambda a, k: 1.0 + 0.03 * math.sin(a * 30 + (k % 2) * math.pi)
    parts = [polish(lathe("Basket", [(0.2, 0.0), (0.22, 0.03), (0.24, 0.1), (0.245, 0.14), (0.23, 0.15), (0.21, 0.12), (0.19, 0.04), (0.0, 0.04)],
                          m["rattan"], segs=32, bottom=True, wobble=weave), subdiv=0)]
    parts.append(polish(tube("Rim", [(math.cos(a) * 0.243, math.sin(a) * 0.243, 0.145) for a in (2 * math.pi * i / 28 for i in range(29))], 0.018, 0.018,
                             m["rattan_dark"], sides=6), subdiv=0))
    parts.append(polish(blob("Cushion", (0, 0, 0.075), (0.19, 0.19, 0.045), mat("CushionSage", "#9bb08a", 0.95), 16, 7), subdiv=0))
    for k in range(5):
        a = k * 2 * math.pi / 5
        parts.append(blob("Tuft", (math.cos(a) * 0.1, math.sin(a) * 0.1, 0.115), (0.012, 0.012, 0.006), mat("CushionTuft", "#7f9470", 0.9), 6, 3))
    return [join(parts, "Basket")]

def build_tea_cart(m):
    """The Herbal Tea Corner: a little two-tier oak trolley on brass-capped
    wheels, a glass teapot with flowers infusing in amber tea, handmade
    ceramic cups on saucers, three jars of dried herbs (lunar mint, starry
    chamomile, verbena) and a honey pot. Origin at the floor centre, facing
    -Y (Godot +Z). 0.8 x 0.45 m, 0.95 m tall. Nodes: "Cart", "TeaSet", "HerbJars"; marker
    "Steam" (the teapot's spout)."""
    oak = m["oak"]
    oak_dark = mat("OakFrame", "#8a5a36", 0.45)
    brass = m["brass"]
    glass = mat("TeaGlass", "#eef6f3", 0.03, alpha=0.25)
    tea = mat("AmberTea", "#c9822c", 0.1, alpha=0.7)
    petal = mat("TeaPetal", "#f2a6c0", 0.5)
    chamomile = mat("Chamomile", "#f6e27a", 0.6)
    glaze = [mat("GlazeSage", "#8fae8a", 0.3), mat("GlazeCream", "#efe4cf", 0.3), mat("GlazeTerracotta", "#c47a54", 0.35)]
    parts = []
    for z in (0.18, 0.78):
        parts.append(polish(box("Tray", (0.8, 0.45, 0.025), (0, 0, z), oak), bevel=0.006))
        for y in (-0.22, 0.22):
            parts.append(polish(box("Gallery", (0.8, 0.012, 0.04), (0, y, z + 0.03), oak_dark), bevel=0.003))
    for x in (-0.37, 0.37):
        for y in (-0.2, 0.2):
            parts.append(polish(box("Post", (0.035, 0.035, 0.82), (x, y, 0.47), oak_dark), bevel=0.004))
            parts.append(polish(lathe("Wheel", [(0.0, -0.012), (0.045, -0.012), (0.05, 0.0), (0.045, 0.012), (0.0, 0.012)], m["black_metal"], segs=14,
                                      bottom=False, at=(0, 0, 0)), subdiv=0))
            parts[-1].rotation_euler = (0, math.radians(90), 0)
            parts[-1].location = (x, y, 0.05)
            parts.append(blob("Hub", (x + 0.014, y, 0.05), (0.008, 0.015, 0.015), brass, 6, 4))
    parts.append(polish(tube("Handle", [(-0.42, -0.18, 0.8), (-0.46, -0.18, 0.86), (-0.46, 0.18, 0.86), (-0.42, 0.18, 0.8)], 0.009, 0.009, brass, sides=6),
                        subdiv=0))
    n_frame = len(parts)
    # The glass teapot with flowers infusing.
    pot = (0.08, 0.02, 0.79)
    parts.append(polish(lathe("Teapot", [(0.045, 0.0), (0.075, 0.02), (0.085, 0.07), (0.07, 0.12), (0.04, 0.14), (0.045, 0.15)], glass, segs=20,
                              bottom=True, at=pot), solid=0.002))
    parts.append(lathe("Tea", [(0.06, 0.006), (0.075, 0.04), (0.07, 0.09), (0.0, 0.092)], tea, segs=18, bottom=True, at=pot))
    random.seed(55)
    for k in range(6):
        a = random.uniform(0, 2 * math.pi)
        parts.append(blob("Flower", (pot[0] + math.cos(a) * 0.035, pot[1] + math.sin(a) * 0.035, pot[2] + random.uniform(0.03, 0.08)), (0.012, 0.012, 0.006),
                          petal if k % 2 else chamomile, 6, 3))
    parts.append(polish(lathe("Lid", [(0.046, 0.15), (0.05, 0.155), (0.02, 0.17), (0.0, 0.172)], glass, segs=16, bottom=False, at=pot), subdiv=0))
    parts.append(blob("LidKnob", (pot[0], pot[1], pot[2] + 0.178), (0.012, 0.012, 0.01), brass, 6, 4))
    spout = bezier((pot[0] - 0.07, pot[1], pot[2] + 0.05), (pot[0] - 0.12, pot[1], pot[2] + 0.07), (pot[0] - 0.14, pot[1], pot[2] + 0.12), 6)
    parts.append(polish(tube("Spout", spout, 0.014, 0.008, glass, sides=8), subdiv=0))
    parts.append(polish(tube("PotHandle", bezier((pot[0] + 0.07, pot[1], pot[2] + 0.11), (pot[0] + 0.13, pot[1], pot[2] + 0.09), (pot[0] + 0.07, pot[1], pot[2] + 0.03), 6),
                             0.008, 0.008, brass, sides=6), subdiv=0))
    # Three cups on saucers.
    for k, (x, y) in enumerate(((-0.22, -0.08), (-0.1, -0.12), (0.26, -0.1))):
        g = glaze[k]
        parts.append(polish(lathe("Saucer", [(0.0, 0.795), (0.05, 0.795), (0.055, 0.805), (0.0, 0.8)], g, segs=16, bottom=False, at=(x, y, 0)), subdiv=0))
        parts.append(polish(lathe("Cup", [(0.025, 0.8), (0.035, 0.81), (0.038, 0.85), (0.036, 0.852)], g, segs=16, bottom=True, at=(x, y, 0)), solid=0.002))
        parts.append(polish(tube("CupHandle", bezier((x + 0.036, y, 0.84), (x + 0.055, y, 0.83), (x + 0.036, y, 0.815), 4), 0.004, 0.004, g, sides=4), subdiv=0))
    n_tea = len(parts)
    # Herb jars on the lower tray: lunar mint, starry chamomile, verbena.
    herbs = [mat("LunarMint", "#7fc7a0", 0.7, emit="#9fe0c0", strength=0.3), chamomile, mat("Verbena", "#a9c76a", 0.7)]
    for k in range(3):
        x = -0.25 + k * 0.2
        parts.append(polish(lathe("Jar", [(0.04, 0.195), (0.045, 0.21), (0.045, 0.3), (0.035, 0.315), (0.035, 0.33)], glass, segs=16, bottom=True,
                                  at=(x, 0.05, 0)), solid=0.002))
        parts.append(lathe("Herbs", [(0.038, 0.2), (0.04, 0.27), (0.0, 0.28)], herbs[k], segs=14, bottom=True, at=(x, 0.05, 0)))
        parts.append(polish(lathe("Cork", [(0.034, 0.33), (0.036, 0.35), (0.0, 0.352)], mat("Cork", "#b88a5a", 0.9), segs=12, bottom=False, at=(x, 0.05, 0)),
                            subdiv=0))
        parts.append(polish(box("JarLabel", (0.04, 0.003, 0.03), (x, 0.05 - 0.046, 0.25), mat("LabelPaper", "#f1e8d2", 0.8)), bevel=0.001))
    parts.append(polish(lathe("HoneyPot", [(0.035, 0.195), (0.045, 0.22), (0.04, 0.27), (0.03, 0.28)], glaze[2], segs=16, bottom=True, at=(0.3, -0.08, 0)),
                        subdiv=0))
    parts.append(polish(tube("Dipper", [(0.3, -0.08, 0.25), (0.33, -0.1, 0.33)], 0.004, 0.004, oak, sides=5), subdiv=0))
    cart = join(parts[:n_frame], "Cart")
    tea_set = join(parts[n_frame:n_tea], "TeaSet")
    jars = join(parts[n_tea:], "HerbJars")
    steam = _marker("Steam", (spout[-1].x, spout[-1].y, spout[-1].z + 0.02))
    return [cart, tea_set, jars, steam]

def build_vine_trellis(m):
    """A Living Vine Trellis for the wall (origin at the bottom on the wall
    plane, facing +Y-front = Godot +Z): a bamboo lattice with brass joints
    and wall brackets, 1.0 m wide and 1.8 m tall, and three modular vines
    that climb it (one shown at a time, scaled up from its foot as it
    grows): "Vine_StarIvy" (starry ivy, pale star flowers), "Vine_NightJasmine"
    (night jasmine, white glowing flowers) and "Vine_GoldenPothos" (golden
    pothos). Nodes: "Trellis" and the three vines."""
    bamboo = mat("Bamboo", "#c9b26a", 0.55)
    bamboo_node = mat("BambooNode", "#9c8445", 0.6)
    brass = m["brass"]
    y = -0.05
    W, H = 1.0, 1.8
    parts = []
    for x in (-W / 2, -W / 6, W / 6, W / 2):
        parts.append(polish(tube("Upright", [(x, y, 0.02), (x, y, H)], 0.014, 0.012, bamboo, sides=8), subdiv=0))
        for z in (0.45, 0.95, 1.45):
            parts.append(tube("Node", [(x, y, z - 0.006), (x, y, z + 0.006)], 0.016, 0.016, bamboo_node, sides=8))
    for z in (0.2, 0.6, 1.0, 1.4, 1.75):
        parts.append(polish(tube("Rung", [(-W / 2 - 0.03, y - 0.015, z), (W / 2 + 0.03, y - 0.015, z)], 0.01, 0.01, bamboo, sides=6), subdiv=0))
    # Brass joints where rungs cross uprights, and wall brackets.
    for x in (-W / 2, -W / 6, W / 6, W / 2):
        for z in (0.2, 1.0, 1.75):
            parts.append(blob("Joint", (x, y - 0.012, z), (0.016, 0.012, 0.016), brass, 8, 4))
    for z in (0.3, 1.6):
        for x in (-W / 2, W / 2):
            parts.append(polish(box("Bracket", (0.04, 0.05, 0.02), (x, -0.025, z), brass), bevel=0.004))
    # A low copper trough at the foot for the climbing plant's roots.
    parts.append(polish(box("Trough", (W * 0.9, 0.16, 0.12), (0, -0.1, 0.06), m["copper"]), bevel=0.01))
    parts.append(box("TroughSoil", (W * 0.86, 0.13, 0.01), (0, -0.1, 0.115), m["soil"]))
    trellis = join(parts, "Trellis")

    def vine(name, leaf_mats, flower_mat, seed, leaf_size, heart=True, flowers=10):
        # Three strands weaving up the lattice, dense with light leaves
        # (cheap blades: a full, lush vine within the triangle budget).
        random.seed(seed)
        heart_shape = lambda u: max(0.04, math.sin(math.pi * min(1.0, u * 0.9 + 0.1)) ** 0.8 * (1.0 - 0.45 * u))
        slim_shape = lambda u: max(0.05, math.sin(math.pi * u))
        vparts = []
        for strand in range(3):
            x0 = -0.32 + strand * 0.32
            pts = []
            for k in range(15):
                t = k / 14
                pts.append((x0 + 0.13 * math.sin(t * 7 + strand * 2), y - 0.03, 0.12 + t * (H - 0.18)))
            vparts.append(tube("Stem", pts, 0.007, 0.004, m["stem"], sides=4))
            for k in range(1, 15):
                px, py, pz = pts[k]
                for side in (-1, 1):
                    yaw = math.pi / 2 + side * random.uniform(0.6, 1.3)
                    size = leaf_size * random.uniform(0.8, 1.2)
                    vparts.append(leaf("Leaf", (px, py, pz), yaw, size, size * (0.55 if heart else 0.28), heart_shape if heart else slim_shape,
                                       [leaf_mats[(k + side) % len(leaf_mats)]], pitch=random.uniform(-0.2, 0.5), droop=0.7, fold=0.2, nu=4, nv=2))
        for k in range(flowers):
            fx = random.uniform(-0.42, 0.42)
            fz = random.uniform(0.45, H - 0.08)
            vparts.append(blob("Flower", (fx, y - 0.07, fz), (0.022, 0.01, 0.022), flower_mat, 6, 3))
        return join(vparts, name)

    ivy = vine("Vine_StarIvy", [m["leaf_mid"], m["leaf_light"]], mat("StarFlower", "#f6f2d8", 0.4, emit="#fff6c0", strength=0.6), 61, 0.12, flowers=14)
    jasmine = vine("Vine_NightJasmine", [m["leaf_mid"], m["leaf_dark"] if "leaf_dark" in m else m["leaf_mid"]], mat("JasmineFlower", "#ffffff", 0.3, emit="#e8f0ff", strength=1.4),
                   62, 0.11, heart=False, flowers=22)
    pothos = vine("Vine_GoldenPothos", [mat("PothosGold", "#a8b64a", 0.5), m["leaf_light"]], mat("PothosBud", "#d8c45a", 0.5), 63, 0.14, flowers=6)
    return [trellis, ivy, jasmine, pothos]

def build_moon_fountain(m):
    """The Misting Sanctuary: a wall fountain of mossy stone and hammered
    copper (origin at the bottom on the wall plane, facing +Y-front = Godot
    +Z): a stone backplate with moss cushions, a copper spout pouring into a
    shimmering basin on a stone corbel, and a brass misting line running
    along the wall with four nozzles. 1.2 m wide, 1.3 m tall.
    Nodes: "Fountain", "Water" (the basin's surface), "Stream" (the falling
    water), "Misters"; markers "Nozzle_0..3"."""
    stone = mat("MossyStone", "#8a8a7e", 0.85)
    stone_dark = mat("StoneDark", "#6c6c62", 0.9)
    moss = mat("DeepMoss", "#4f7a34", 0.95)
    moss_light = mat("LightMoss", "#7fa856", 0.95)
    copper = mat("HammeredCopper", "#b8693e", 0.32, 0.95)
    brass = m["brass"]
    water = mat("PoolWater", "#6fb7c4", 0.03, metal=0.3, alpha=0.75)
    stream_m = mat("StreamWater", "#bfe8f0", 0.02, emit="#9fe0ff", strength=0.5, alpha=0.6)
    parts = []
    # The stone backplate: a rounded slab with a few set stones.
    parts.append(polish(box("Slab", (0.62, 0.06, 0.9), (0, -0.03, 0.55), stone), bevel=0.02))
    random.seed(91)
    for k in range(9):
        x = random.uniform(-0.25, 0.25)
        z = random.uniform(0.2, 0.95)
        parts.append(polish(blob("Stone", (x, -0.065, z), (random.uniform(0.04, 0.07), 0.02, random.uniform(0.03, 0.05)), stone_dark, 8, 5), subdiv=0))
    for k in range(7):
        x = random.uniform(-0.28, 0.28)
        z = random.choice([0.12, 0.98, random.uniform(0.3, 0.9)])
        parts.append(polish(blob("Moss", (x, -0.07, z), (random.uniform(0.04, 0.08), 0.025, 0.03), moss if k % 2 else moss_light, 8, 5), subdiv=0))
    # The arched top.
    parts.append(polish(tube("Arch", [(-0.31, -0.03, 1.0), (-0.2, -0.03, 1.1), (0.0, -0.03, 1.14), (0.2, -0.03, 1.1), (0.31, -0.03, 1.0)], 0.04, 0.04, stone,
                             sides=8), bevel=0.004))
    # The copper spout (a leaf-shaped lip) and the corbel under the basin.
    spout = bezier((0, -0.06, 0.85), (0, -0.14, 0.86), (0, -0.2, 0.8), 6)
    parts.append(polish(tube("Spout", spout, 0.025, 0.02, copper, sides=10), subdiv=0))
    parts.append(polish(leaf("SpoutLip", (0, -0.2, 0.8), -math.pi / 2, 0.06, 0.04, lambda u: max(0.1, math.sin(math.pi * min(1.0, u * 0.8 + 0.2))), [copper],
                             pitch=-0.6, droop=0.2, fold=0.4, nu=5, nv=3), solid=0.003))
    parts.append(polish(box("Corbel", (0.3, 0.2, 0.08), (0, -0.1, 0.32), stone_dark), bevel=0.012))
    hammer = lambda a, k: 1.0 + 0.02 * math.sin(a * 11 + k) * math.sin(a * 5 - k * 2)
    parts.append(polish(lathe("Basin", [(0.06, 0.36), (0.14, 0.37), (0.21, 0.41), (0.23, 0.46), (0.22, 0.47)], copper, segs=28, bottom=True, wobble=hammer,
                              at=(0, -0.22, 0)), solid=0.004))
    parts.append(polish(ring_tube("BasinRim", 0.225, 0.008, brass, axis="z", centre=(0, -0.22, 0.468), segs=28, sides=5), subdiv=0))
    fountain = join(parts, "Fountain")
    water_obj = lathe("Water", [(0.0, 0.455), (0.205, 0.455)], water, segs=24, bottom=False, at=(0, -0.22, 0))
    water_obj.name = "Water"
    stream = tube("Stream", [(0, -0.21, 0.79), (0, -0.215, 0.62), (0, -0.22, 0.46)], 0.012, 0.016, stream_m, sides=6)
    stream.name = "Stream"
    # The brass misting line along the wall, with four nozzles.
    mist = [polish(tube("MistPipe", [(-1.1, -0.03, 1.22), (-0.3, -0.03, 1.22)], 0.007, 0.007, brass, sides=6), subdiv=0),
            polish(tube("MistPipe", [(0.3, -0.03, 1.22), (1.1, -0.03, 1.22)], 0.007, 0.007, brass, sides=6), subdiv=0)]
    markers = []
    for i, x in enumerate((-0.95, -0.55, 0.55, 0.95)):
        mist.append(polish(tube("Riser", [(x, -0.03, 1.22), (x, -0.07, 1.2)], 0.005, 0.005, brass, sides=6), subdiv=0))
        mist.append(polish(lathe("Nozzle", [(0.012, 0.0), (0.009, -0.02), (0.004, -0.03)], brass, segs=10, bottom=False, at=(x, -0.075, 1.2)), subdiv=0))
        mist.append(polish(box("Clip", (0.02, 0.03, 0.02), (x + 0.08, -0.015, 1.22), brass), bevel=0.003))
        markers.append(_marker("Nozzle_%d" % i, (x, -0.075, 1.17)))
    misters = join(mist, "Misters")
    return [fountain, water_obj, stream, misters] + markers

def build_town_board(m):
    """The town's order board by the entrance (origin at the bottom on the
    wall plane, facing +Y-front = Godot +Z): a cork panel in a carved oak
    frame with a little pitched roof and a brass bell, three pinned order
    cards ("Card_0..2", Godot hides the ones done) and a tray of pins.
    0.8 m wide, 1.1 m tall."""
    oak = m["oak"]
    oak_dark = mat("OakFrame", "#8a5a36", 0.45)
    cork = mat("Cork", "#b88a5a", 0.9)
    brass = m["brass"]
    cards = [mat("CardCream", "#f3ead2", 0.8), mat("CardSage", "#d9e6c8", 0.8), mat("CardBlush", "#f2d9cf", 0.8)]
    ink = mat("CardInk", "#3a332a", 0.7)
    pin = mat("PinRed", "#c0453a", 0.4)
    parts = [polish(box("Cork", (0.7, 0.025, 0.7), (0, -0.02, 0.55), cork), bevel=0.004)]
    for x in (-0.37, 0.37):
        parts.append(polish(box("Stile", (0.05, 0.04, 0.82), (x, -0.025, 0.55), oak_dark), bevel=0.006))
    for z in (0.17, 0.93):
        parts.append(polish(box("Rail", (0.8, 0.04, 0.05), (0, -0.025, z), oak_dark), bevel=0.006))
    # A little pitched roof and a brass bell under it.
    for side in (-1, 1):
        parts.append(polish(box("Roof", (0.46, 0.12, 0.025), (side * 0.2, -0.05, 1.02), oak, rot=(0, side * 0.35, 0)), bevel=0.005))
    parts.append(polish(lathe("Bell", [(0.0, 0.0), (0.02, -0.005), (0.035, -0.04), (0.04, -0.06), (0.0, -0.06)], brass, segs=14, bottom=False,
                              at=(0, -0.08, 1.04)), solid=0.002))
    parts.append(polish(tube("BellArm", [(0, -0.02, 1.06), (0, -0.08, 1.06)], 0.005, 0.005, brass, sides=5), subdiv=0))
    # A tray of spare pins along the bottom rail.
    parts.append(polish(box("Tray", (0.3, 0.06, 0.02), (0, -0.06, 0.14), oak), bevel=0.003))
    random.seed(17)
    for k in range(5):
        parts.append(blob("Pin", (-0.1 + k * 0.05, -0.07, 0.155), (0.008, 0.008, 0.008), pin, 6, 3))
    board = join(parts, "Board")
    out = [board]
    for i, (x, z, tilt) in enumerate(((-0.2, 0.62, 0.05), (0.04, 0.68, -0.06), (0.22, 0.46, 0.04))):
        card = [polish(box("Card", (0.17, 0.004, 0.22), (x, -0.036, z), cards[i], rot=(0, tilt, 0)), bevel=0.001)]
        for k in range(4):
            card.append(box("Line", (0.12 - 0.02 * (k % 2), 0.002, 0.008), (x, -0.039, z + 0.06 - k * 0.035), ink, rot=(0, tilt, 0)))
        card.append(blob("Pin", (x, -0.045, z + 0.095), (0.01, 0.01, 0.01), pin, 6, 4))
        out.append(join(card, "Card_%d" % i))
    return out


def build_delivery_crate(m):
    """The town delivery crate: an engraved pine crate on low runners, its
    lid propped open, full of soft straw (Godot shows "Packed" when an
    order is ready to go). Origin at the floor centre, facing -Y.
    0.6 x 0.42 m, 0.45 m tall. Nodes: "Crate", "Straw", "Packed"."""
    pine = mat("CratePine", "#c9a06a", 0.75)
    pine_dark = mat("CratePineDark", "#9c7448", 0.8)
    straw_m = mat("Straw", "#e6c879", 0.95)
    brass = m["brass"]
    parts = []
    for y in (-0.21, 0.21):
        for k in range(3):
            parts.append(polish(box("Slat", (0.6, 0.02, 0.1), (0, y, 0.08 + k * 0.115), pine), bevel=0.004))
    for x in (-0.3, 0.3):
        for k in range(3):
            parts.append(polish(box("Slat", (0.02, 0.42, 0.1), (x, 0, 0.08 + k * 0.115), pine), bevel=0.004))
    parts.append(polish(box("Bottom", (0.6, 0.42, 0.02), (0, 0, 0.035), pine_dark), bevel=0.003))
    for x in (-0.24, 0.24):
        parts.append(polish(box("Runner", (0.06, 0.44, 0.03), (x, 0, 0.015), pine_dark), bevel=0.004))
    for x in (-0.3, 0.3):
        for y in (-0.21, 0.21):
            parts.append(polish(box("Corner", (0.035, 0.035, 0.36), (x, y, 0.2), pine_dark), bevel=0.004))
    # The engraved crest: a leaf in a ring, burnt into the front.
    parts.append(polish(ring_tube("Crest", 0.06, 0.004, pine_dark, axis="y", centre=(0, -0.222, 0.22), segs=20, sides=4), subdiv=0))
    parts.append(polish(leaf("CrestLeaf", (0, -0.223, 0.18), 0.0, 0.08, 0.025, lambda u: max(0.05, math.sin(math.pi * u)), [pine_dark],
                             pitch=math.pi / 2, droop=0.0, fold=0.0, nu=5, nv=2), solid=0.002))
    for x in (-0.22, 0.22):
        parts.append(polish(tube("Handle", [(x - 0.04, -0.23, 0.3), (x, -0.25, 0.31), (x + 0.04, -0.23, 0.3)], 0.006, 0.006, brass, sides=5), subdiv=0))
    # The lid, propped open against the back.
    parts.append(polish(box("Lid", (0.6, 0.02, 0.42), (0, 0.27, 0.53), pine, rot=(math.radians(-15), 0, 0)), bevel=0.004))
    crate = join(parts, "Crate")
    random.seed(23)
    straw = [polish(blob("StrawBed", (0, 0, 0.3), (0.27, 0.19, 0.06), straw_m, 14, 6), subdiv=0)]
    for k in range(18):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(0.05, 0.25)
        p0 = Vector((math.cos(a) * r, math.sin(a) * r * 0.7, 0.34))
        straw.append(tube("Strand", [p0, p0 + Vector((random.uniform(-0.06, 0.06), random.uniform(-0.04, 0.04), random.uniform(0.0, 0.04)))], 0.003, 0.002,
                          straw_m, sides=3))
    straw_obj = join(straw, "Straw")
    packed = [polish(box("Parcel", (0.22, 0.16, 0.12), (0.06, 0.0, 0.38), mat("Kraft", "#c49a62", 0.85)), bevel=0.01)]
    packed.append(polish(box("String", (0.23, 0.012, 0.125), (0.06, 0.0, 0.38), mat("Twine", "#efe4cc", 0.8)), bevel=0.002))
    packed.append(polish(box("String", (0.012, 0.17, 0.125), (0.06, 0.0, 0.38), mat("Twine", "#efe4cc", 0.8)), bevel=0.002))
    packed.append(heart_leaf("Sprig", (-0.06, 0.02, 0.36), 1.0, 0.08, m, 0.4, 0.6))
    packed_obj = join(packed, "Packed")
    return [crate, straw_obj, packed_obj]

def build_seasonal_decor(m):
    """Light seasonal decorations hung across the top of a window (origin at
    the window's top centre on the wall plane, facing -Y = Godot +Z, the
    garland sagging below it), one set per season, Godot shows the current
    one: "Autumn" (a swag of maple and oak leaves with acorns), "Spring"
    (pastel paper lanterns and blossoms on a twine), "Winter" (crystal
    snowflakes on fine silver threads). 1.3 m wide."""
    y = -0.06
    twine = mat("Twine", "#efe4cc", 0.8)

    def sag(n=14, width=1.3, drop=0.22):
        return [(-width / 2 + width * k / n, y, -drop * math.sin(math.pi * k / n)) for k in range(n + 1)]

    out = []
    # Autumn: leaves along a swag.
    leaf_mats = [mat("MapleRed", "#c4462e", 0.6), mat("MapleOrange", "#e08a2e", 0.6), mat("OakAmber", "#c9952f", 0.6)]
    autumn = [tube("Cord", sag(), 0.004, 0.004, twine, sides=4)]
    random.seed(301)
    for k, p in enumerate(sag(18)):
        autumn.append(leaf("Leaf", (p[0], p[1] - 0.01, p[2] - 0.01), random.uniform(-0.5, 0.5) - math.pi / 2, random.uniform(0.07, 0.1), 0.045,
                           lambda u: max(0.05, math.sin(math.pi * u) ** 0.7), [leaf_mats[k % 3]], pitch=-1.2, droop=0.4, fold=0.3, nu=5, nv=3))
        if k % 4 == 2:
            autumn.append(blob("Acorn", (p[0], p[1] - 0.02, p[2] - 0.06), (0.012, 0.012, 0.016), mat("Acorn", "#8a5a2a", 0.6), 6, 4))
    out.append(join(autumn, "Autumn"))
    # Spring: paper lanterns and blossoms.
    paper = [mat("LanternPink", "#f4b6c8", 0.7, emit="#ffd0dc", strength=0.6), mat("LanternMint", "#bfe6cf", 0.7, emit="#d8ffe8", strength=0.6),
             mat("LanternButter", "#f6e3a1", 0.7, emit="#fff0c0", strength=0.6)]
    spring = [tube("Cord", sag(), 0.004, 0.004, twine, sides=4)]
    for k, x in enumerate((-0.42, 0.0, 0.42)):
        z = -0.22 * math.sin(math.pi * (x + 0.65) / 1.3)
        spring.append(tube("Hang", [(x, y, z), (x, y, z - 0.08)], 0.002, 0.002, twine, sides=3))
        spring.append(polish(lathe("Lantern", [(0.02, -0.0), (0.06, -0.03), (0.07, -0.08), (0.06, -0.13), (0.02, -0.16)], paper[k], segs=12, bottom=True,
                                   top=True, at=(x, y, z - 0.08)), subdiv=0))
    random.seed(302)
    for p in sag(16)[1:-1]:
        spring.append(blob("Blossom", (p[0], p[1] - 0.01, p[2] - 0.01), (0.014, 0.008, 0.014), mat("Blossom", "#ffd9e6", 0.5), 6, 3))
    out.append(join(spring, "Spring"))
    # Winter: crystal snowflakes on silver threads.
    crystal = mat("SnowCrystal", "#dff2ff", 0.15, emit="#bfe4ff", strength=1.2, alpha=0.85)
    silver = mat("Silver", "#d6d9de", 0.25, 0.9)
    winter = [tube("Cord", sag(), 0.003, 0.003, silver, sides=4)]
    for k, x in enumerate((-0.5, -0.25, 0.0, 0.25, 0.5)):
        z = -0.22 * math.sin(math.pi * (x + 0.65) / 1.3)
        length = 0.08 + 0.06 * (k % 2)
        winter.append(tube("Thread", [(x, y, z), (x, y, z - length)], 0.0015, 0.0015, silver, sides=3))
        c = Vector((x, y - 0.005, z - length - 0.05))
        size = 0.045 + 0.01 * (k % 3)
        for a in range(6):
            ang = a * math.pi / 3
            d = Vector((math.cos(ang), 0, math.sin(ang)))
            winter.append(box("Arm", (size * 2, 0.004, 0.006), tuple(c + d * size * 0.5), crystal, rot=(0, -ang, 0)))
            for side in (-1, 1):
                b = c + d * size * 0.7
                winter.append(box("Barb", (size * 0.5, 0.004, 0.005), tuple(b), crystal, rot=(0, -ang + side * 0.8, 0)))
    out.append(join(winter, "Winter"))
    return out


def build_artisan_potting_bench(m):
    """The Artisan Potting Bench: a weathered oak work bench with a planked
    top (bevelled, real thickness), a slatted lower shelf holding two open
    burlap sacks of potting soil, a pegboard back with a copper trowel, a
    hand fork and a brass-rimmed sieve, and a display shelf of the four
    artisan pots: engraved terracotta, sage-green glazed ceramic, a brass
    bowl hung in macrame, and the luminous moon pot. Origin at the floor
    centre, front -Y (Godot +Z). 1.3 x 0.6 m, work top at 0.82 m.
    Objects: "Bench", "SoilBags", "Tools", "Pot_Engraved", "Pot_Sage",
    "Pot_Macrame", "Pot_Lunar"; marker "Top" (where the plant is set)."""
    oak = mat("WeatheredOak", "#8a6a48", 0.75)
    oak_grey = mat("WeatheredOakGrey", "#a3907a", 0.85)
    oak_dark = mat("WeatheredOakDark", "#4f3a27", 0.8)
    copper = mat("PolishedCopper", "#c77a45", 0.32, 0.9)
    brass = m["brass"]
    burlap = mat("Burlap", "#b59c6b", 0.95)
    burlap_dark = mat("BurlapSeam", "#8c7550", 0.95)
    W, D, top = 1.3, 0.6, 0.82
    bench = []
    # A planked top: five boards with a little gap, alternating tones.
    for i in range(5):
        y = -D / 2 + D * (i + 0.5) / 5
        bench.append(polish(box("Plank", (W, D / 5 - 0.006, 0.045), (0, y, top - 0.0225), oak if i % 2 else oak_grey), bevel=0.006))
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        for y in (-D / 2 + 0.05, D / 2 - 0.05):
            bench.append(polish(box("Leg", (0.065, 0.065, top - 0.045), (x, y, (top - 0.045) / 2), oak_dark), bevel=0.008))
        bench.append(polish(box("Stretcher", (0.04, D - 0.1, 0.05), (x, 0, 0.12), oak_dark), bevel=0.005))
    bench.append(polish(box("Apron", (W - 0.1, 0.03, 0.09), (0, -D / 2 + 0.05, top - 0.09), oak_dark), bevel=0.005))
    # The slatted lower shelf.
    for i in range(4):
        y = -D / 2 + 0.1 + (D - 0.2) * i / 3
        bench.append(polish(box("Slat", (W - 0.1, 0.09, 0.025), (0, y, 0.18), oak), bevel=0.004))
    # The pegboard back and its display shelf.
    bench.append(polish(box("Back", (W, 0.025, 0.72), (0, D / 2 - 0.0125, top + 0.36), oak_grey), bevel=0.006))
    for x in (-W / 2 + 0.02, W / 2 - 0.02):
        bench.append(polish(box("Post", (0.04, 0.04, 0.76), (x, D / 2 - 0.02, top + 0.38), oak_dark), bevel=0.005))
    bench.append(polish(box("Cap", (W + 0.04, 0.07, 0.03), (0, D / 2 - 0.03, top + 0.75), oak_dark), bevel=0.005))
    shelf_z = top + 0.42
    bench.append(polish(box("DisplayShelf", (W - 0.06, 0.16, 0.025), (0, D / 2 - 0.1, shelf_z), oak), bevel=0.005))
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        bench.append(polish(box("Bracket", (0.025, 0.12, 0.08), (x, D / 2 - 0.08, shelf_z - 0.05), oak_dark), bevel=0.004))
    for i in range(7):
        for j in range(1):
            bench.append(polish(tube("Peg", [(-0.45 + i * 0.15, D / 2 - 0.025, top + 0.12 + j * 0.16),
                                              (-0.45 + i * 0.15, D / 2 - 0.05, top + 0.12 + j * 0.16)], 0.005, 0.005, oak_dark, sides=5), subdiv=0))
    out = [join(bench, "Bench")]
    # Two open burlap sacks of soil on the lower shelf, the top rolled down.
    bags = []
    for k, (x, h, r) in enumerate(((-0.4, 0.3, 0.13), (-0.12, 0.24, 0.11))):
        wob = (lambda kk: (lambda a, row: 1.0 + 0.05 * math.sin(a * 3 + kk) + 0.025 * math.sin(a * 7 + row)))(k)
        prof = [(r * 0.8, 0.0), (r, 0.03), (r * 1.06, h * 0.45), (r * 1.0, h * 0.8), (r * 0.94, h)]
        bags.append(polish(lathe("Sack", prof, burlap, segs=20, wobble=wob, at=(x, -0.02, 0.195)), solid=0.006))
        bags.append(polish(ring_tube("Roll", r * 0.98, 0.022, burlap_dark, axis="z", centre=(x, -0.02, 0.195 + h), segs=20, sides=6), subdiv=0))
        bags.append(lathe("Soil", [(r * 0.9, h - 0.04), (r * 0.6, h - 0.01), (0.0, h + 0.015)], m["soil"], segs=16, bottom=False,
                          at=(x, -0.02, 0.195)))
        bags.append(box("Label", (r * 0.9, 0.004, h * 0.3), (x, -0.02 - r * 1.04, 0.195 + h * 0.45), mat("SackLabel", "#efe2c4", 0.9)))
    random.seed(77)
    for i in range(9):
        bags.append(blob("Crumb", (random.uniform(-0.55, 0.05), random.uniform(-0.25, -0.12), top + 0.004), (0.02, 0.016, 0.006), m["soil"], 5, 3))
    out.append(join(bags, "SoilBags"))
    # Tools on the pegboard: copper trowel, hand fork, a sieve on the top.
    tools = []
    tx, ty = 0.18, D / 2 - 0.06
    tools.append(polish(tube("TrowelHandle", [(tx, ty, top + 0.33), (tx, ty, top + 0.2)], 0.014, 0.012, oak_dark, sides=8), subdiv=0))
    tools.append(polish(tube("TrowelNeck", [(tx, ty, top + 0.2), (tx, ty - 0.01, top + 0.17)], 0.005, 0.005, copper, sides=6), subdiv=0))
    tools.append(polish(leaf("TrowelBlade", (tx, ty - 0.012, top + 0.17), 0.0, 0.13, 0.06, lambda u: max(0.08, math.sin(math.pi * (0.25 + 0.75 * u)) ** 0.8),
                             [copper], pitch=-math.pi / 2, droop=0.0, fold=0.35, nu=6, nv=4), solid=0.003))
    fx = 0.33
    tools.append(polish(tube("ForkHandle", [(fx, ty, top + 0.33), (fx, ty, top + 0.21)], 0.013, 0.011, oak_dark, sides=8), subdiv=0))
    for dx in (-0.018, 0.0, 0.018):
        tools.append(polish(tube("Tine", [(fx, ty - 0.005, top + 0.21), (fx + dx, ty - 0.012, top + 0.15), (fx + dx * 1.1, ty - 0.02, top + 0.1)],
                                 0.0035, 0.0025, copper, sides=5), subdiv=0))
    sx, sy = 0.45, -0.12
    tools.append(polish(lathe("Sieve", [(0.1, 0.0), (0.105, 0.0), (0.105, 0.05), (0.098, 0.05)], oak, segs=24, bottom=False, at=(sx, sy, top)), solid=0.004))
    tools.append(polish(ring_tube("SieveRim", 0.104, 0.005, brass, axis="z", centre=(sx, sy, top + 0.05), segs=24, sides=5), subdiv=0))
    tools.append(lathe("Mesh", [(0.098, 0.012), (0.0, 0.012)], mat("SieveMesh", "#9a8a6a", 0.5, 0.6, alpha=0.7), segs=20, bottom=False, at=(sx, sy, top)))
    out.append(join(tools, "Tools"))
    # The four artisan pots on the display shelf (and the macrame one hung).
    z = shelf_z + 0.0125
    px = [-0.5, -0.27, -0.04]
    # 1. Engraved terracotta: vertical flutes and two incised bands.
    flute = lambda a, row: 1.0 - (0.03 * max(0.0, math.sin(a * 14)) if 2 <= row <= 5 else 0.0) - (0.02 if row in (1, 6) else 0.0)
    eng = [polish(lathe("Pot", [(0.05, 0.0), (0.056, 0.008), (0.07, 0.04), (0.075, 0.07), (0.074, 0.09), (0.072, 0.11), (0.08, 0.125), (0.082, 0.14),
                                (0.074, 0.138)], m["terracotta"], segs=36, wobble=flute, at=(px[0], D / 2 - 0.1, z)), solid=0.006)]
    eng.append(soil_disc(0.07, 0.13, m))
    eng[-1].location = (px[0], D / 2 - 0.1, z)
    out.append(join(eng, "Pot_Engraved"))
    # 2. Sage glazed ceramic with a glossy drip line.
    sage = mat("SageGlaze", "#93ab84", 0.14)
    drip = mat("SageGlazeDrip", "#6f8d63", 0.1)
    sg = [polish(lathe("Pot", [(0.045, 0.0), (0.06, 0.01), (0.078, 0.05), (0.08, 0.09), (0.072, 0.125), (0.066, 0.135), (0.06, 0.13)], sage, segs=32,
                       at=(px[1], D / 2 - 0.1, z)), solid=0.006)]
    sg.append(lathe("Drip", [(0.0805, 0.085), (0.0812, 0.1), (0.077, 0.118)], drip, segs=32, bottom=False,
                    wobble=lambda a, row: 1.0 + 0.01 * math.sin(a * 9), at=(px[1], D / 2 - 0.1, z)))
    sg.append(soil_disc(0.062, 0.125, m))
    sg[-1].location = (px[1], D / 2 - 0.1, z)
    out.append(join(sg, "Pot_Sage"))
    # 3. The moon pot: midnight glaze, a glowing band and little crescents.
    night = mat("MoonGlaze", "#28324d", 0.2)
    moon = mat("MoonGlow", "#cfe6ff", 0.3, emit="#b8dcff", strength=2.4)
    ln = [polish(lathe("Pot", [(0.05, 0.0), (0.058, 0.01), (0.076, 0.06), (0.074, 0.11), (0.068, 0.135), (0.062, 0.13)], night, segs=32,
                       at=(px[2], D / 2 - 0.1, z)), solid=0.006)]
    ln.append(lathe("Band", [(0.0765, 0.055), (0.077, 0.068)], moon, segs=32, bottom=False, at=(px[2], D / 2 - 0.1, z)))
    for a in range(6):
        ang = a * math.pi / 3
        c = (px[2] + math.cos(ang) * 0.075, D / 2 - 0.1 + math.sin(ang) * 0.075, z + 0.095)
        ln.append(blob("Crescent", c, (0.012, 0.012, 0.012), moon, 6, 4))
        ln.append(blob("Shadow", (c[0] + math.cos(ang) * 0.004 + 0.004, c[1] + math.sin(ang) * 0.004, c[2] + 0.003), (0.0105, 0.0105, 0.0105), night, 6, 4))
    ln.append(soil_disc(0.064, 0.125, m))
    ln[-1].location = (px[2], D / 2 - 0.1, z)
    out.append(join(ln, "Pot_Lunar"))
    # 4. A brass bowl hung in knotted macrame from a hook on the cap.
    hx, hy, hz = 0.5, D / 2 - 0.13, top + 0.73
    cord = mat("MacrameCord", "#efe4cc", 0.9)
    mc = [polish(tube("Hook", [(hx, D / 2 - 0.03, hz + 0.01), (hx, hy, hz + 0.01), (hx, hy, hz - 0.03)], 0.004, 0.004, brass, sides=6), subdiv=0)]
    mc.append(polish(ring_tube("Ring", 0.016, 0.003, brass, axis="x", centre=(hx, hy, hz - 0.045), segs=16, sides=5), subdiv=0))
    bowl_z = hz - 0.33
    mc.append(polish(lathe("Bowl", [(0.03, 0.0), (0.05, 0.01), (0.072, 0.04), (0.08, 0.075), (0.077, 0.08)], brass, segs=28,
                           at=(hx, hy, bowl_z)), solid=0.004))
    for k in range(4):
        ang = k * math.pi / 2 + math.pi / 4
        rim = (hx + math.cos(ang) * 0.078, hy + math.sin(ang) * 0.078, bowl_z + 0.07)
        under = (hx + math.cos(ang) * 0.03, hy + math.sin(ang) * 0.03, bowl_z - 0.01)
        mid = (hx + math.cos(ang) * 0.05, hy + math.sin(ang) * 0.05, bowl_z + 0.17)
        mc.append(tube("Cord", [(hx, hy, hz - 0.06), mid, rim, under, (hx, hy, bowl_z - 0.05)], 0.003, 0.003, cord, sides=4))
        for t in (0.35, 0.6):
            q = Vector((hx, hy, hz - 0.06)).lerp(Vector(mid), t)
            mc.append(blob("Knot", tuple(q), (0.007, 0.007, 0.01), cord, 6, 4))
    mc.append(tube("Tassel", [(hx, hy, bowl_z - 0.05), (hx, hy, bowl_z - 0.12)], 0.008, 0.003, cord, sides=6))
    mc.append(soil_disc(0.07, 0.075, m))
    mc[-1].location = (hx, hy, bowl_z)
    out.append(join(mc, "Pot_Macrame"))
    out.append(_marker("Top", (-0.2, -0.05, top)))
    return out


# ------------------------------------------ vertical jungle canopy ---

def braided_rope(name, top, bottom, material, r=0.0055, turns=6, n=16):
    """Two strands twisted round each other, from top to bottom."""
    top, bottom = Vector(top), Vector(bottom)
    axis = (bottom - top).normalized()
    side = axis.cross(Vector((0, 0, 1)))
    if side.length < 0.01:
        side = Vector((1, 0, 0))
    side.normalize()
    up = axis.cross(side).normalized()
    strands = []
    for k in range(2):
        pts = []
        for i in range(n + 1):
            t = i / n
            a = t * turns * 2 * math.pi + k * math.pi
            pts.append(top.lerp(bottom, t) + (side * math.cos(a) + up * math.sin(a)) * r * 0.8)
        strands.append(tube(name, pts, r * 0.75, r * 0.75, material, sides=4))
    return strands


def canopy_hearts(parts, m, centre, rim, length, seed, strands=7):
    """Chain of Hearts: thread-thin purple stems trailing over the rim, pairs
    of small marbled heart leaves all the way down."""
    random.seed(seed)
    stem = mat("HeartsStem", "#7a4a5e", 0.6)
    mats = [mat("HeartsLeaf", "#7f9a7a", 0.45), mat("HeartsMarble", "#b8c7b2", 0.45), mat("HeartsBack", "#8a5a70", 0.5)]
    heart = lambda u: max(0.05, math.sin(math.pi * min(1.0, u * 0.9 + 0.1)) ** 0.8 * (1.0 - 0.45 * u))
    c = Vector(centre)
    for k in range(strands):
        ang = 2 * math.pi * k / strands + random.uniform(-0.25, 0.25)
        d = Vector((math.cos(ang), math.sin(ang), 0))
        L = length * random.uniform(0.6, 1.0)
        start = c + d * rim * 0.6
        pts = bezier(start, c + d * (rim + 0.04) + Vector((0, 0, 0.03)), c + d * (rim + 0.07) + Vector((random.uniform(-0.03, 0.03), 0, -L)), 12)
        parts.append(tube("Vine", pts, 0.0022, 0.0018, stem, sides=3))
        for i, q in enumerate(pts[2:], 2):
            if i % 1 == 0:
                for side in (-1, 1):
                    parts.append(leaf("Leaf", tuple(q), ang + side * 1.4, 0.022, 0.02, heart, [mats[(i + k) % 3]], pitch=0.2, droop=0.6,
                                      fold=0.15, nu=3, nv=1))


def canopy_fern(parts, m, centre, count, length, seed):
    """Boston fern: long arching fronds spilling down all round."""
    random.seed(seed)
    greens = [mat("BostonFern", "#5f8f3e", 0.55), mat("BostonFernLight", "#86b155", 0.55)]
    for k in range(count):
        yaw = 2 * math.pi * k / count + random.uniform(-0.2, 0.2)
        fern_frond(parts, centre, yaw, length * random.uniform(0.75, 1.0), m, greens[k % 2], pitch=random.uniform(0.9, 1.3), droop=random.uniform(1.8, 2.4))


def canopy_ivy(parts, m, centre, rim, length, seed, strands=6):
    """Variegated ivy: cream-edged three-lobed leaves on trailing stems."""
    random.seed(seed)
    stem = mat("IvyStem", "#6a5a3a", 0.7)
    mats = [mat("IvyVariegated", "#6d9a4f", 0.45), mat("IvyCream", "#e9e3bf", 0.5), mat("IvyDeep", "#3f6b33", 0.5)]
    lobe = lambda u: max(0.05, (math.sin(math.pi * u) ** 0.6) * (0.75 + 0.25 * math.cos(u * 3 * math.pi)))
    c = Vector(centre)
    for k in range(strands):
        ang = 2 * math.pi * k / strands + random.uniform(-0.3, 0.3)
        d = Vector((math.cos(ang), math.sin(ang), 0))
        L = length * random.uniform(0.55, 1.0)
        pts = bezier(c + d * rim * 0.5, c + d * (rim + 0.06) + Vector((0, 0, 0.05)), c + d * (rim + 0.12) + Vector((0, random.uniform(-0.05, 0.05), -L)), 10)
        parts.append(tube("Vine", pts, 0.003, 0.0022, stem, sides=4))
        for i, q in enumerate(pts[1:], 1):
            side = 1 if i % 2 else -1
            parts.append(leaf("Leaf", tuple(q), ang + side * 1.2, random.uniform(0.04, 0.055), 0.045, lobe, [mats[(i + k) % 3]], pitch=0.4,
                              droop=0.7, fold=0.2, nu=4, nv=2))


def _hanging_pot(m, kind, drop=0.45):
    """A single pot hung from the beam (origin at the hook, everything below)
    by three braided ropes from a brass ring, its plant trailing down."""
    brass = m["brass"]
    rope = mat("BraidedJute", "#d9c79c", 0.9)
    pots = {"hearts": mat("BlushCeramic", "#e8c3b6", 0.3), "fern": m["terracotta"], "ivy": mat("SageGlaze", "#93ab84", 0.14)}
    hang = [polish(ring_tube("Hook", 0.02, 0.004, brass, axis="x", centre=(0, 0, -0.02), segs=16, sides=5), subdiv=0)]
    hang.append(polish(ring_tube("Ring", 0.03, 0.005, brass, axis="z", centre=(0, 0, -0.05), segs=20, sides=5), subdiv=0))
    r, h = 0.12, 0.13
    z = -drop
    for k in range(3):
        ang = 2 * math.pi * k / 3
        hang += braided_rope("Rope", (math.cos(ang) * 0.025, math.sin(ang) * 0.025, -0.05), (math.cos(ang) * r * 1.02, math.sin(ang) * r * 1.02, z + h), rope)
    hang.append(polish(lathe("Pot", [(r * 0.55, 0.0), (r * 0.75, 0.02), (r * 0.98, h * 0.6), (r, h), (r * 0.93, h * 0.97)], pots[kind], segs=28,
                             at=(0, 0, z)), solid=0.006))
    hang.append(polish(ring_tube("Band", r * 1.005, 0.004, brass, axis="z", centre=(0, 0, z + h * 0.92), segs=28, sides=4), subdiv=0))
    hang.append(soil_disc(r * 0.9, h * 0.94, m))
    hang[-1].location = (0, 0, z)
    plant = []
    top = (0, 0, z + h * 0.94)
    if kind == "hearts":
        canopy_hearts(plant, m, top, r, 0.6, 11, strands=8)
    elif kind == "fern":
        canopy_fern(plant, m, top, 8, 0.5, 12)
    else:
        canopy_ivy(plant, m, top, r, 0.5, 13, strands=7)
    return [join(hang, "Hanger"), join(plant, "Plant")]


def build_hanging_hearts(m):
    """Chain of Hearts in a blush ceramic pot, hung by braided jute."""
    return _hanging_pot(m, "hearts")


def build_hanging_boston_fern(m):
    """Boston fern in terracotta, hung by braided jute from a brass ring."""
    return _hanging_pot(m, "fern")


def build_hanging_ivy(m):
    """Variegated ivy in a sage glazed pot, hung by braided jute."""
    return _hanging_pot(m, "ivy")


def build_canopy_shelf(m):
    """The Vertical Jungle canopy shelf: two oak tiers hung from a ceiling
    beam by four braided ropes through brass rings, laden with trailing
    plants (Chain of Hearts on the top tier, a Boston fern and a variegated
    ivy below). Origin at the beam (everything below, z < 0). 0.9 x 0.28 m,
    0.7 m drop, the vines trailing to about 1.1 m. Objects "Shelf", "Hearts", "Fern", "Ivy"."""
    oak = mat("WeatheredOak", "#8a6a48", 0.7)
    oak_dark = mat("WeatheredOakDark", "#4f3a27", 0.8)
    brass = m["brass"]
    rope = mat("BraidedJute", "#d9c79c", 0.9)
    W, D = 0.9, 0.28
    tiers = (-0.36, -0.68)
    shelf = []
    for x in (-W / 2 + 0.06, W / 2 - 0.06):
        shelf.append(polish(ring_tube("BeamRing", 0.035, 0.006, brass, axis="x", centre=(x, 0, -0.035), segs=20, sides=5), subdiv=0))
        for y in (-D / 2 + 0.04, D / 2 - 0.04):
            shelf += braided_rope("Rope", (x, 0, -0.06), (x, y, tiers[1] - 0.02), rope)
    for z in tiers:
        shelf.append(polish(box("Tier", (W, D, 0.03), (0, 0, z), oak), bevel=0.006))
        shelf.append(polish(box("Lip", (W, 0.015, 0.035), (0, -D / 2 + 0.008, z + 0.03), oak_dark), bevel=0.004))
        for x in (-W / 2 + 0.06, W / 2 - 0.06):
            for y in (-D / 2 + 0.04, D / 2 - 0.04):
                shelf.append(polish(ring_tube("Grommet", 0.012, 0.004, brass, axis="z", centre=(x, y, z + 0.017), segs=8, sides=3), subdiv=0))
    out = []
    pots = {"Hearts": ((-0.2, 0.0, tiers[0] + 0.015), mat("BlushCeramic", "#e8c3b6", 0.3)), "Fern": ((-0.22, 0.0, tiers[1] + 0.015), m["terracotta"]),
            "Ivy": ((0.22, 0.0, tiers[1] + 0.015), mat("SageGlaze", "#93ab84", 0.14))}
    potparts = {"Hearts": [], "Fern": [], "Ivy": []}
    for name, (at, pm) in pots.items():
        r, h = 0.085, 0.1
        potparts[name].append(polish(lathe("Pot", [(r * 0.6, 0.0), (r * 0.8, 0.015), (r * 0.98, h * 0.6), (r, h), (r * 0.92, h * 0.96)], pm, segs=24, at=at), solid=0.005))
        potparts[name].append(soil_disc(r * 0.9, h * 0.94, m))
        potparts[name][-1].location = at
    # A few small treasures on the top tier: a brass watering can, a candle jar.
    shelf.append(polish(lathe("Jar", [(0.03, 0.0), (0.032, 0.005), (0.032, 0.07), (0.026, 0.075)], mat("AmberJar", "#d99a4a", 0.1, alpha=0.6), segs=16,
                              at=(0.25, 0.0, tiers[0] + 0.015)), subdiv=0))
    shelf.append(blob("Wax", (0.25, 0.0, tiers[0] + 0.05), (0.025, 0.025, 0.02), mat("CandleGlow", "#fff1c8", 0.4, emit="#ffd58a", strength=1.2), 8, 4))
    out.append(join(shelf, "Shelf"))
    hearts, fern, ivy = potparts["Hearts"], potparts["Fern"], potparts["Ivy"]
    h0 = pots["Hearts"][0]
    canopy_hearts(hearts, m, (h0[0], h0[1], h0[2] + 0.094), 0.085, 0.55, 21, strands=8)
    f0 = pots["Fern"][0]
    canopy_fern(fern, m, (f0[0], f0[1], f0[2] + 0.094), 7, 0.42, 22)
    i0 = pots["Ivy"][0]
    canopy_ivy(ivy, m, (i0[0], i0[1], i0[2] + 0.094), 0.085, 0.42, 23, strands=7)
    out += [join(hearts, "Hearts"), join(fern, "Fern"), join(ivy, "Ivy")]
    return out


def build_craft_table(m):
    """The Botanical Craft Table: a light oak table with a turned rod of
    linen ribbon rolls, brass secateurs and twine, a wicker tray of trimmed
    leaves and flowers, and the three crafts on show: a dried-leaf wreath on
    a small easel, a bouquet of glowing flowers in kraft paper, a vial of
    magic pot-pourri. Origin at the floor centre, front -Y (Godot +Z).
    1.2 x 0.55 m, top at 0.78 m. Objects "Table", "Ribbons", "Secateurs",
    "Tray", "Wreath", "Bouquet", "Potpourri" (Godot shows a craft when one
    is in stock)."""
    oak = mat("LightOak", "#b48a5c", 0.6)
    oak_dark = mat("LightOakGroove", "#7a5a3a", 0.7)
    brass = m["brass"]
    W, D, top = 1.2, 0.55, 0.78
    t = [polish(box("Top", (W, D, 0.045), (0, 0, top - 0.0225), oak), bevel=0.008)]
    for x in (-W / 2 + 0.06, W / 2 - 0.06):
        for y in (-D / 2 + 0.06, D / 2 - 0.06):
            t.append(polish(lathe("Leg", [(0.022, 0.0), (0.028, 0.06), (0.024, 0.3), (0.03, 0.5), (0.026, top - 0.05), (0.03, top - 0.045)],
                                  oak_dark, segs=12, at=(x, y, 0)), subdiv=0))
    t.append(polish(box("Apron", (W - 0.14, 0.025, 0.08), (0, -D / 2 + 0.07, top - 0.085), oak_dark), bevel=0.004))
    t.append(polish(box("Shelf", (W - 0.14, D - 0.14, 0.022), (0, 0, 0.2), oak), bevel=0.004))
    out = [join(t, "Table")]
    # Linen ribbon rolls on a brass rod between two turned uprights.
    linen = [mat("Linen", "#efe6d2", 0.85), mat("LinenSage", "#b8c9a6", 0.85), mat("LinenRose", "#e7bdb2", 0.85), mat("LinenOchre", "#e0bb6c", 0.85)]
    rb = []
    ry, rz = D / 2 - 0.08, top + 0.2
    for x in (-0.52, -0.08):
        rb.append(polish(lathe("Upright", [(0.018, 0.0), (0.014, 0.02), (0.012, 0.2), (0.016, 0.22)], oak_dark, segs=10, at=(x, ry, top)), subdiv=0))
    rb.append(polish(tube("Rod", [(-0.53, ry, rz), (-0.07, ry, rz)], 0.006, 0.006, brass, sides=8), subdiv=0))
    for k in range(4):
        x = -0.45 + k * 0.1
        rb.append(polish(tube("Roll", [(x - 0.035, ry, rz), (x + 0.035, ry, rz)], 0.045, 0.045, linen[k], sides=16, cap=True), subdiv=0))
        hang = 0.12 + 0.05 * (k % 2)
        rb.append(box("Tail", (0.055, 0.003, hang), (x, ry - 0.045, rz - hang / 2), linen[k], rot=(0.12, 0, 0)))
    out.append(join(rb, "Ribbons"))
    # Brass secateurs, open, and a spool of twine.
    sc = []
    sx, sy = 0.08, -0.15
    for side in (-1, 1):
        sc.append(polish(tube("Handle", [(sx, sy, top + 0.008), (sx + 0.05, sy + side * 0.03, top + 0.008), (sx + 0.11, sy + side * 0.035, top + 0.008)],
                              0.008, 0.007, mat("SecateurGrip", "#7a2e22", 0.5), sides=6), subdiv=0))
        sc.append(polish(leaf("Blade", (sx, sy, top + 0.009), math.pi / 2 + side * 0.25 + math.pi, 0.07, 0.025, lambda u: max(0.1, 1.0 - u ** 1.5),
                              [brass], pitch=-math.pi / 2, droop=0.0, fold=0.0, nu=4, nv=2), solid=0.002))
    sc.append(blob("Pivot", (sx, sy, top + 0.012), (0.008, 0.008, 0.005), brass, 8, 4))
    sc.append(polish(lathe("Spool", [(0.025, 0.0), (0.03, 0.004), (0.022, 0.008), (0.022, 0.04), (0.03, 0.044), (0.025, 0.048)], oak_dark, segs=14,
                           at=(0.0, -0.08, top)), subdiv=0))
    sc.append(lathe("Twine", [(0.026, 0.008), (0.027, 0.04)], mat("Twine", "#c9a46a", 0.9), segs=14, bottom=False, at=(0.0, -0.08, top)))
    out.append(join(sc, "Secateurs"))
    # A wicker tray of trimmed leaves and flowers.
    tr = []
    tx, ty = -0.32, -0.1
    tr.append(polish(lathe("Tray", [(0.13, 0.0), (0.15, 0.01), (0.16, 0.04), (0.155, 0.045)], m["rattan"], segs=24, at=(tx, ty, top),
                           wobble=lambda a, k: 1.0 + 0.015 * math.sin(a * 30 + k)), solid=0.004))
    random.seed(41)
    leafy = [m["leaf"], m["leaf_mid"], mat("DryLeaf", "#b9853f", 0.7)]
    for i in range(12):
        a, r = random.uniform(0, 2 * math.pi), random.uniform(0.0, 0.11)
        tr.append(leaf("Leaf", (tx + math.cos(a) * r, ty + math.sin(a) * r, top + 0.015), random.uniform(0, 6.28), random.uniform(0.04, 0.06), 0.025,
                       lambda u: max(0.05, math.sin(math.pi * u)), [leafy[i % 3]], pitch=1.45, droop=0.1, fold=0.2, nu=4, nv=2))
    petals = [mat("PetalRose", "#f2a9bd", 0.5), mat("PetalButter", "#f6dc8a", 0.5)]
    for i in range(6):
        a, r = random.uniform(0, 2 * math.pi), random.uniform(0.02, 0.1)
        tr.append(blob("Bloom", (tx + math.cos(a) * r, ty + math.sin(a) * r, top + 0.025), (0.016, 0.016, 0.01), petals[i % 2], 6, 3))
    out.append(join(tr, "Tray"))
    # The wreath of dried leaves on a little easel.
    wx, wy, wz = 0.38, D / 2 - 0.12, top + 0.2
    wr = [polish(tube("Easel", [(wx - 0.08, wy + 0.04, top), (wx, wy + 0.06, top + 0.36)], 0.007, 0.006, oak_dark, sides=5), subdiv=0),
          polish(tube("Easel", [(wx + 0.08, wy + 0.04, top), (wx, wy + 0.06, top + 0.36)], 0.007, 0.006, oak_dark, sides=5), subdiv=0),
          polish(tube("Easel", [(wx, wy + 0.14, top), (wx, wy + 0.06, top + 0.33)], 0.006, 0.005, oak_dark, sides=5), subdiv=0)]
    wr.append(polish(ring_tube("Base", 0.12, 0.014, mat("Vine", "#7a5a3a", 0.8), axis="y", centre=(wx, wy, wz), segs=24, sides=6), subdiv=0))
    dry = [mat("DryLeaf", "#b9853f", 0.7), mat("DryLeafRust", "#a5532e", 0.7), mat("DrySage", "#8f9a6a", 0.7), mat("DryCream", "#d9c79c", 0.7)]
    for i in range(22):
        a = 2 * math.pi * i / 22
        c = (wx + math.cos(a) * 0.12, wy - 0.01, wz + math.sin(a) * 0.12)
        wr.append(leaf("Leaf", c, a + math.pi / 2, 0.06, 0.03, lambda u: max(0.05, math.sin(math.pi * u)), [dry[i % 4]], pitch=0.1 + 0.3 * (i % 2),
                       droop=0.2, fold=0.3, nu=4, nv=2))
        if i % 4 == 0:
            wr.append(blob("Berry", (c[0], c[1] - 0.02, c[2]), (0.01, 0.01, 0.01), mat("Berry", "#b33a3a", 0.3), 6, 3))
    wr.append(box("Bow", (0.06, 0.008, 0.03), (wx, wy - 0.03, wz - 0.12), linen[2]))
    out.append(join(wr, "Wreath"))
    # The bouquet of glowing flowers wrapped in kraft paper, lying down.
    bq = []
    bx, by = 0.26, -0.12
    kraft = mat("Kraft", "#c49a6c", 0.9)
    bq.append(polish(lathe("Wrap", [(0.012, 0.0), (0.03, 0.08), (0.07, 0.2), (0.075, 0.21)], kraft, segs=14, bottom=False), solid=0.002))
    bq[-1].rotation_euler = (0, math.pi / 2, 0.3)
    bq[-1].location = (bx, by, top + 0.05)
    glow = [mat("GlowBloomCyan", "#bff4ff", 0.3, emit="#8fe9ff", strength=2.2), mat("GlowBloomRose", "#ffd0e4", 0.3, emit="#ff9ccc", strength=2.2),
            mat("GlowBloomGold", "#fff0b8", 0.3, emit="#ffd86a", strength=2.2)]
    d = Vector((math.cos(0.3), math.sin(0.3), 0))
    random.seed(43)
    for i in range(9):
        q = Vector((bx, by, top + 0.05)) + d * random.uniform(0.2, 0.26) + Vector((0, random.uniform(-0.05, 0.05), random.uniform(-0.03, 0.04)))
        bq.append(blob("Bloom", tuple(q), (0.022, 0.022, 0.02), glow[i % 3], 7, 4))
        bq.append(blob("Heart", tuple(q - d * 0.006), (0.009, 0.009, 0.009), mat("BloomHeart", "#ffe08a", 0.4, emit="#ffd060", strength=1.5), 5, 3))
    for i in range(5):
        a = 2 * math.pi * i / 5
        bq.append(leaf("Leaf", (bx + d.x * 0.19, by + d.y * 0.19 + math.cos(a) * 0.03, top + 0.05 + math.sin(a) * 0.03), 0.3 - math.pi / 2, 0.08, 0.03,
                       lambda u: max(0.05, math.sin(math.pi * u)), [m["leaf_mid"]], pitch=0.4, droop=0.2, fold=0.2, nu=4, nv=2))
    bq.append(box("Ribbon", (0.012, 0.09, 0.012), (bx + d.x * 0.07, by + d.y * 0.07, top + 0.05), linen[1]))
    out.append(join(bq, "Bouquet"))
    # The vial of magic pot-pourri, corked, with a brass tag.
    vx, vy = 0.5, -0.12
    vi = [polish(lathe("Vial", [(0.035, 0.0), (0.04, 0.01), (0.042, 0.1), (0.03, 0.13), (0.016, 0.145), (0.017, 0.16)],
                       mat("VialGlass", "#eaf6f2", 0.03, alpha=0.28), segs=20, at=(vx, vy, top)), subdiv=0)]
    random.seed(44)
    pmats = [mat("PotpourriRose", "#d97a8c", 0.6), mat("PotpourriLav", "#a48ad6", 0.6, emit="#b9a0ff", strength=0.8), mat("PotpourriGold", "#e9b84a", 0.6)]
    for i in range(16):
        a, r = random.uniform(0, 6.28), random.uniform(0.0, 0.028)
        vi.append(blob("Petal", (vx + math.cos(a) * r, vy + math.sin(a) * r, top + 0.015 + i * 0.005), (0.009, 0.009, 0.004), pmats[i % 3], 5, 3))
    vi.append(polish(lathe("Cork", [(0.014, 0.0), (0.017, 0.025), (0.0, 0.026)], mat("Cork", "#b88a58", 0.9), segs=12, at=(vx, vy, top + 0.15)), subdiv=0))
    vi.append(tube("Tie", [(vx + 0.016, vy, top + 0.15), (vx + 0.04, vy - 0.01, top + 0.1)], 0.002, 0.002, mat("Twine", "#c9a46a", 0.9), sides=3))
    vi.append(box("Tag", (0.03, 0.003, 0.02), (vx + 0.04, vy - 0.012, top + 0.09), brass))
    out.append(join(vi, "Potpourri"))
    return out


def build_field_guide_lectern(m):
    """The Interactive Field Guide: a carved walnut lectern (turned column,
    tripod feet, a sloped reading desk with a book ledge) holding a large
    illustrated herbarium bound in green leather with brass corners, open
    on two pages of pressed leaves, a red ribbon bookmark, and a little
    brass magnifier. Origin at the floor centre, front -Y (Godot +Z).
    0.55 x 0.45 m, desk at about 1.05 m. Objects "Lectern", "Book",
    "Pages", "Magnifier"."""
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    walnut_dark = mat("WalnutGroove", "#3e2617", 0.65)
    brass = m["brass"]
    lec = [polish(lathe("Column", [(0.05, 0.08), (0.04, 0.12), (0.032, 0.3), (0.045, 0.42), (0.03, 0.55), (0.034, 0.8), (0.05, 0.86), (0.055, 0.9)],
                        walnut, segs=16), subdiv=0)]
    for k in range(3):
        a = 2 * math.pi * k / 3 + math.pi / 2
        lec.append(polish(tube("Foot", bezier((0, 0, 0.12), (math.cos(a) * 0.16, math.sin(a) * 0.16, 0.1), (math.cos(a) * 0.24, math.sin(a) * 0.24, 0.015), 6),
                               0.026, 0.02, walnut_dark, sides=8), subdiv=0))
        lec.append(blob("Toe", (math.cos(a) * 0.24, math.sin(a) * 0.24, 0.015), (0.025, 0.025, 0.016), brass, 8, 4))
    lec.append(polish(ring_tube("Collar", 0.05, 0.008, brass, axis="z", centre=(0, 0, 0.42), segs=16, sides=5), subdiv=0))
    tilt = 0.42
    desk = polish(box("Desk", (0.55, 0.4, 0.03), (0, 0, 0), walnut), bevel=0.006)
    desk.rotation_euler = (tilt, 0, 0)
    desk.location = (0, 0.0, 0.96)
    lec.append(desk)
    ledge = polish(box("Ledge", (0.55, 0.035, 0.04), (0, 0, 0), walnut_dark), bevel=0.005)
    ledge.rotation_euler = (tilt, 0, 0)
    ledge.location = (0, -0.19 * math.cos(tilt), 0.96 - 0.19 * math.sin(tilt) + 0.02)
    lec.append(ledge)
    lec.append(polish(box("Bracket", (0.12, 0.12, 0.08), (0, 0, 0.9), walnut_dark), bevel=0.006))
    out = [join(lec, "Lectern")]
    # The open herbarium resting on the desk.
    leather = mat("GreenLeather", "#2f5a38", 0.55)
    paper = mat("HerbariumPaper", "#f3ead2", 0.85)
    ink = mat("PressedLeaf", "#6f8f4a", 0.7)
    ink2 = mat("PressedFern", "#4f7a3a", 0.7)
    sepia = mat("SepiaInk", "#8a6a4a", 0.8)
    book_parts = []
    for side in (-1, 1):
        cover = polish(box("Cover", (0.25, 0.34, 0.012), (side * 0.128, 0, 0), leather), bevel=0.004)
        cover.rotation_euler = (0, side * -0.06, 0)
        book_parts.append(cover)
        for cy in (-0.16, 0.16):
            book_parts.append(box("Corner", (0.03, 0.03, 0.014), (side * 0.235, cy, 0.001), brass))
    book_parts.append(polish(tube("Spine", [(0, -0.17, -0.004), (0, 0.17, -0.004)], 0.014, 0.014, leather, sides=8), subdiv=0))
    pages = []
    for side in (-1, 1):
        for layer in range(3):
            pg = polish(box("Page", (0.235 - layer * 0.004, 0.325 - layer * 0.004, 0.006), (side * (0.122 - layer * 0.002), 0, 0.01 + layer * 0.006), paper), bevel=0.002)
            pg.rotation_euler = (0, side * (-0.06 + layer * 0.03), 0)
            pages.append(pg)
    # Pressed leaves and hand-written lines on the pages.
    random.seed(51)
    for side in (-1, 1):
        x0 = side * 0.12
        pages.append(leaf("Leaf", (x0 - 0.03, -0.05, 0.03), 0.4 * side + math.pi / 2, 0.11, 0.06, lambda u: max(0.05, math.sin(math.pi * u) ** 0.7),
                          [ink if side < 0 else ink2], pitch=0.0, droop=0.0, fold=0.05, nu=6, nv=3))
        for i in range(6):
            pages.append(box("Line", (0.08 + random.uniform(-0.02, 0.02), 0.003, 0.001), (x0 + 0.05, 0.03 + i * 0.022, 0.031), sepia))
    pages.append(box("Ribbon", (0.012, 0.16, 0.002), (0.01, -0.22, 0.03), mat("RibbonRed", "#a3302a", 0.5), rot=(0.1, 0, 0.05)))
    book = join(book_parts, "Book")
    pg = join(pages, "Pages")
    for o in (book, pg):
        o.rotation_euler = (tilt, 0, 0)
        o.location = (0, 0.0, 0.985)
    out += [book, pg]
    # A brass magnifier on the ledge.
    mg = [polish(ring_tube("Rim", 0.035, 0.005, brass, axis="z", centre=(0, 0, 0), segs=20, sides=5), subdiv=0),
          lathe("Lens", [(0.033, 0.0), (0.0, 0.003)], mat("Lens", "#eaf6ff", 0.02, alpha=0.3), segs=20, bottom=False),
          polish(tube("Handle", [(0.035, 0, 0), (0.11, 0, 0)], 0.007, 0.006, walnut_dark, sides=6), subdiv=0)]
    mag = join(mg, "Magnifier")
    mag.rotation_euler = (tilt, 0, 0.3)
    mag.location = (0.17, -0.19, 0.93)
    out.append(mag)
    return out


# ------------------------------------------- cozy firefly lighting ---

def build_rattan_pendant(m):
    """A woven rattan pendant: a wide dome of criss-cross cane on a braided
    cord from a brass ceiling cup, a warm globe bulb inside. Origin at the
    beam, everything below. 0.42 m wide, 0.75 m drop. Objects "Pendant"
    and "Glow" (the bulb, brightened by Godot)."""
    rattan = m["rattan"]
    rattan_dark = m["rattan_dark"]
    brass = m["brass"]
    parts = [polish(lathe("Cup", [(0.05, -0.0), (0.045, -0.03), (0.012, -0.04)], brass, segs=16, bottom=False), subdiv=0)]
    parts += braided_rope("Cord", (0, 0, -0.04), (0, 0, -0.5), mat("BlackCord", "#2a2420", 0.6), r=0.004)
    top = -0.5
    # The dome: a lathe shell with a woven wobble, plus cane ribs and a rim.
    weave = lambda a, k: 1.0 + 0.03 * math.sin(a * 28 + (k % 2) * math.pi)
    prof = [(0.03, top), (0.08, top - 0.03), (0.14, top - 0.07), (0.18, top - 0.13), (0.2, top - 0.2), (0.21, top - 0.25)]
    parts.append(polish(lathe("Dome", [(r, z) for r, z in prof], rattan, segs=36, bottom=False, wobble=weave), solid=0.004))
    for k in range(12):
        a = 2 * math.pi * k / 12
        parts.append(tube("Rib", [(math.cos(a) * r * 1.03, math.sin(a) * r * 1.03, z) for r, z in prof], 0.0035, 0.0035, rattan_dark, sides=4))
    parts.append(polish(ring_tube("Rim", 0.212, 0.008, rattan_dark, axis="z", centre=(0, 0, top - 0.25), segs=36, sides=6), subdiv=0))
    parts.append(polish(lathe("Socket", [(0.018, top), (0.02, top - 0.05), (0.016, top - 0.06)], brass, segs=12), subdiv=0))
    glow = blob("Bulb", (0, 0, top - 0.11), (0.05, 0.05, 0.055), mat("WarmBulb", "#fff1cf", 0.2, emit="#ffc977", strength=3.0), 12, 8)
    return [join(parts, "Pendant"), join([glow], "Glow")]


def build_amber_lantern(m):
    """An amber glass lantern: a brass cage with a domed cap and ring
    handle, amber glass panes, a fat candle inside and a few firefly motes
    caught in the glass. Origin at the base centre. 0.2 m wide, 0.42 m
    tall. Objects "Lantern" and "Glow" (flame and motes)."""
    brass = m["brass"]
    amber = mat("AmberGlass", "#e09a3a", 0.05, alpha=0.45)
    parts = [polish(lathe("Base", [(0.0, 0.0), (0.1, 0.0), (0.1, 0.02), (0.085, 0.03)], brass, segs=20), subdiv=0)]
    for k in range(6):
        a = 2 * math.pi * k / 6
        parts.append(polish(tube("Post", [(math.cos(a) * 0.085, math.sin(a) * 0.085, 0.03), (math.cos(a) * 0.085, math.sin(a) * 0.085, 0.3)],
                                 0.006, 0.006, brass, sides=5), subdiv=0))
    parts.append(lathe("Glass", [(0.082, 0.03), (0.082, 0.3)], amber, segs=6, bottom=False))
    parts.append(polish(lathe("Cap", [(0.095, 0.3), (0.1, 0.31), (0.07, 0.35), (0.03, 0.38), (0.02, 0.39)], brass, segs=20), subdiv=0))
    parts.append(polish(ring_tube("Handle", 0.035, 0.005, brass, axis="x", centre=(0, 0, 0.42), segs=16, sides=5), subdiv=0))
    parts.append(polish(lathe("Candle", [(0.035, 0.03), (0.035, 0.12), (0.03, 0.125), (0.0, 0.126)], mat("Wax", "#f5ead2", 0.5), segs=16), subdiv=0))
    glows = [blob("Flame", (0, 0, 0.145), (0.012, 0.012, 0.025), mat("Flame", "#ffd27a", 0.2, emit="#ffb347", strength=4.0), 8, 6)]
    random.seed(61)
    fly = mat("Firefly", "#e8ff9a", 0.3, emit="#d8ff6a", strength=3.5)
    for i in range(7):
        a = random.uniform(0, 6.28)
        glows.append(blob("Mote", (math.cos(a) * random.uniform(0.02, 0.06), math.sin(a) * random.uniform(0.02, 0.06), random.uniform(0.16, 0.28)),
                          (0.006, 0.006, 0.006), fly, 5, 3))
    return [join(parts, "Lantern"), join(glows, "Glow")]


def build_shelf_fairy_lights(m):
    """A string of warm fairy lights to set on a shelf: a fine copper wire
    coiled in and out of a little glass jar and trailing over the edge,
    with tiny glowing bulbs. Origin at the base centre. 0.45 m long.
    Objects "Jar" and "Glow" (the bulbs)."""
    copper = m["copper"]
    jar = [polish(lathe("Jar", [(0.05, 0.0), (0.055, 0.01), (0.056, 0.12), (0.045, 0.14), (0.035, 0.15), (0.037, 0.16)],
                        mat("JarGlass", "#eef7f4", 0.03, alpha=0.25), segs=20, at=(-0.12, 0, 0)), subdiv=0)]
    pts = []
    for i in range(40):
        t = i / 39
        a = t * 6 * math.pi
        pts.append((-0.12 + math.cos(a) * 0.035, math.sin(a) * 0.035, 0.02 + t * 0.12))
    pts += bezier((-0.12, 0, 0.15), (0.0, 0.0, 0.17), (0.08, -0.03, 0.01), 10)[1:]
    pts += bezier((0.08, -0.03, 0.01), (0.2, 0.02, 0.0), (0.3, -0.05, -0.12), 10)[1:]
    jar.append(tube("Wire", pts, 0.0012, 0.0012, copper, sides=3))
    bulb = mat("FairyBulb", "#fff3c4", 0.2, emit="#ffcf6a", strength=3.5)
    glows = [blob("Bulb", tuple(Vector(q)), (0.006, 0.006, 0.008), bulb, 6, 4) for q in pts[::3]]
    return [join(jar, "Jar"), join(glows, "Glow")]


# ---------------------------------------------- prestige milestones ---

def build_prestige_terrarium(m):
    """The prestige trophy: a glass-and-brass terrarium dome on a walnut
    plinth, a tiny mossy landscape with a golden fern inside, and a brass
    crown of five stars round the top (Godot lights one per prestige tier).
    Origin at the base centre. 0.3 m wide, 0.5 m tall. Objects "Plinth",
    "Glass", "Garden", "Star_1" ... "Star_5", "Glow" (the golden fern)."""
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    out = []
    pl = [polish(lathe("Plinth", [(0.0, 0.0), (0.15, 0.0), (0.155, 0.01), (0.15, 0.05), (0.13, 0.06), (0.13, 0.08), (0.135, 0.085)], walnut, segs=28), subdiv=0)]
    pl.append(polish(ring_tube("Band", 0.132, 0.006, brass, axis="z", centre=(0, 0, 0.07), segs=28, sides=5), subdiv=0))
    pl.append(box("Plate", (0.09, 0.004, 0.025), (0, -0.152, 0.03), brass))
    out.append(join(pl, "Plinth"))
    gl = [lathe("Dome", [(0.12, 0.085), (0.12, 0.25), (0.11, 0.31), (0.08, 0.36), (0.04, 0.385), (0.0, 0.39)], mat("TrophyGlass", "#eef8f6", 0.02, alpha=0.2),
                segs=28, bottom=False)]
    for k in range(6):
        a = 2 * math.pi * k / 6
        gl.append(polish(tube("Rib", [(math.cos(a) * 0.121, math.sin(a) * 0.121, 0.085), (math.cos(a) * 0.121, math.sin(a) * 0.121, 0.25),
                                      (math.cos(a) * 0.111, math.sin(a) * 0.111, 0.31), (math.cos(a) * 0.081, math.sin(a) * 0.081, 0.36),
                                      (math.cos(a) * 0.041, math.sin(a) * 0.041, 0.385)], 0.003, 0.003, brass, sides=4), subdiv=0))
    gl.append(polish(lathe("Finial", [(0.0, 0.385), (0.018, 0.39), (0.012, 0.41), (0.02, 0.43), (0.0, 0.45)], brass, segs=14), subdiv=0))
    out.append(join(gl, "Glass"))
    gd = [lathe("Moss", [(0.115, 0.085), (0.1, 0.1), (0.05, 0.115), (0.0, 0.12)], m["moss"], segs=24, bottom=False,
                wobble=lambda a, k: 1.0 + 0.05 * math.sin(a * 5 + k))]
    gd.append(blob("Stone", (0.05, 0.03, 0.11), (0.03, 0.025, 0.02), mat("Pebble", "#9a958a", 0.8), 8, 5))
    gd.append(blob("Stone", (-0.05, -0.04, 0.105), (0.02, 0.018, 0.014), mat("Pebble", "#9a958a", 0.8), 8, 5))
    out.append(join(gd, "Garden"))
    fern = []
    gold = mat("GoldenFern", "#f2c862", 0.3, 0.6, emit="#ffcf5a", strength=1.2)
    for k in range(5):
        fern_frond(fern, (0, 0, 0.115), 2 * math.pi * k / 5, 0.13, m, gold, pitch=0.5, droop=0.9)
    out.append(join(fern, "Glow"))
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2
        c = Vector((math.cos(a) * 0.135, math.sin(a) * 0.135, 0.47))
        star = []
        for i in range(5):
            b = i * 2 * math.pi / 5
            star.append(polish(box("Ray", (0.009, 0.006, 0.03), (math.sin(b) * 0.012, 0, math.cos(b) * 0.012), brass, rot=(0, b, 0)), bevel=0.0))
        star.append(blob("Heart", (0, -0.002, 0), (0.01, 0.005, 0.01), brass, 6, 3))
        star.append(polish(tube("Stem", [(0, 0.01, -0.07), (0, 0, -0.012)], 0.0025, 0.0025, brass, sides=4), subdiv=0))
        o = join(star, "Star_%d" % (k + 1))
        o.location = tuple(c)
        o.rotation_euler = (0, 0, a + math.pi / 2)
        out.append(o)
    return out


def build_honor_plaques(m):
    """Framed honour plaques to hang behind the counter: four walnut frames
    with a cream mount, an engraved brass plate and a pressed golden leaf,
    in a staggered row. Origin on the wall plane at the bottom, front -Y
    (Godot +Z). 1.0 m wide, 0.55 m tall. Objects "Plaque_1" ... "Plaque_4"
    (Godot shows one per critic's review)."""
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    mount = mat("CreamMount", "#f1e6cc", 0.85)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    leafy = [mat("GoldenLeaf", "#e7b84a", 0.35, 0.5), mat("PressedLeaf", "#6f8f4a", 0.7)]
    out = []
    spots = [(-0.36, 0.39), (-0.12, 0.15), (0.12, 0.39), (0.36, 0.15)]
    for k, (x, z) in enumerate(spots):
        w, h = 0.2, 0.26
        fr = []
        for (sx, sz, px, pz) in ((w, 0.025, 0, h / 2), (w, 0.025, 0, -h / 2), (0.025, h, -w / 2, 0), (0.025, h, w / 2, 0)):
            fr.append(polish(box("Frame", (sx + 0.02, 0.03, sz + 0.02) if sx != 0.025 else (0.03, 0.03, sz + 0.045), (x + px, -0.015, z + pz), walnut), bevel=0.004))
        fr.append(box("Mount", (w - 0.01, 0.01, h - 0.01), (x, -0.012, z), mount))
        fr.append(blob("Leaf", (x, -0.019, z + 0.01), (0.035, 0.003, 0.065), leafy[k % 2], 10, 6))
        fr.append(box("Vein", (0.003, 0.002, 0.12), (x, -0.022, z + 0.005), leafy[(k + 1) % 2]))
        fr.append(polish(box("Plate", (0.12, 0.004, 0.03), (x, -0.019, z - 0.09), brass), bevel=0.001))
        fr.append(blob("Seal", (x + 0.06, -0.019, z + 0.08), (0.016, 0.004, 0.016), mat("WaxSeal", "#a3302a", 0.4), 8, 3))
        out.append(join(fr, "Plaque_%d" % (k + 1)))
    return out


# ----------------------------------------------- enchantment grimoire ---

def build_spell_lectern(m):
    """The Grimoire of Enchantments: a carved oak lectern with a twisted
    column, leafy carved brackets and a sloped desk, an old grimoire open
    on two luminous pages of runes, a brass clasp, and three rune stones
    floating round it (Godot makes them bob and orbit). Origin at the floor
    centre, front -Y (Godot +Z). 0.6 x 0.5 m, desk at about 1.05 m.
    Objects "Lectern", "Grimoire", "Glow" (the glowing pages and runes),
    "Rune_1" ... "Rune_3"."""
    oak = mat("CarvedOak", "#7a5232", 0.55)
    oak_dark = mat("CarvedOakDark", "#4a3020", 0.7)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    lec = []
    # A twisted column: a lathe with a spiral wobble.
    twist = lambda a, k: 1.0 + 0.12 * math.sin(a * 3 + k * 1.3)
    lec.append(polish(lathe("Column", [(0.06, 0.1), (0.045, 0.16)] + [(0.04, 0.16 + 0.06 * i) for i in range(1, 11)] + [(0.06, 0.82), (0.07, 0.86)],
                            oak, segs=18, wobble=twist), subdiv=0))
    lec.append(polish(lathe("Base", [(0.0, 0.0), (0.2, 0.0), (0.21, 0.03), (0.17, 0.06), (0.1, 0.09), (0.07, 0.11)], oak_dark, segs=24), subdiv=0))
    for side in (-1, 1):
        lec.append(polish(tube("Bracket", bezier((side * 0.05, 0, 0.78), (side * 0.2, -0.02, 0.8), (side * 0.22, 0.0, 0.93), 6), 0.016, 0.01, oak_dark, sides=6),
                          subdiv=0))
        lec.append(leaf("CarvedLeaf", (side * 0.16, -0.03, 0.82), side * 0.6 - math.pi / 2, 0.08, 0.04, lambda u: max(0.05, math.sin(math.pi * u)),
                        [oak_dark], pitch=0.3, droop=0.5, fold=0.4, nu=5, nv=3))
    tilt = 0.4
    desk = polish(box("Desk", (0.6, 0.42, 0.035), (0, 0, 0), oak), bevel=0.008)
    desk.rotation_euler = (tilt, 0, 0)
    desk.location = (0, 0, 0.97)
    lec.append(desk)
    ledge = polish(box("Ledge", (0.6, 0.035, 0.045), (0, 0, 0), oak_dark), bevel=0.005)
    ledge.rotation_euler = (tilt, 0, 0)
    ledge.location = (0, -0.2 * math.cos(tilt), 0.97 - 0.2 * math.sin(tilt) + 0.025)
    lec.append(ledge)
    out = [join(lec, "Lectern")]
    # The grimoire: worn plum leather, gilded corners, a brass clasp.
    leather = mat("PlumLeather", "#4a2440", 0.6)
    page = mat("OldVellum", "#efe0bd", 0.85)
    gr = []
    for side in (-1, 1):
        cover = polish(box("Cover", (0.26, 0.36, 0.014), (side * 0.133, 0, 0), leather), bevel=0.004)
        cover.rotation_euler = (0, side * -0.07, 0)
        gr.append(cover)
        for cy in (-0.17, 0.17):
            gr.append(box("Corner", (0.032, 0.032, 0.016), (side * 0.245, cy, 0.001), brass))
        for layer in range(3):
            pg = polish(box("Page", (0.245 - layer * 0.004, 0.34 - layer * 0.004, 0.006), (side * (0.127 - layer * 0.002), 0, 0.012 + layer * 0.006), page),
                        bevel=0.002)
            pg.rotation_euler = (0, side * (-0.07 + layer * 0.03), 0)
            gr.append(pg)
    gr.append(polish(tube("Spine", [(0, -0.18, -0.004), (0, 0.18, -0.004)], 0.016, 0.016, leather, sides=8), subdiv=0))
    gr.append(box("Clasp", (0.05, 0.02, 0.012), (0.27, 0.0, 0.006), brass))
    gr.append(box("Ribbon", (0.012, 0.18, 0.002), (-0.02, -0.24, 0.032), mat("RibbonGold", "#c9a03a", 0.4), rot=(0.1, 0, 0.04)))
    # The glowing script: runes and a circle on each page.
    ink = mat("RuneGlow", "#9ff0d8", 0.3, emit="#7fffe0", strength=2.6)
    gl = []
    random.seed(71)
    for side in (-1, 1):
        cx = side * 0.125
        gl.append(ring_tube("Circle", 0.055, 0.0025, ink, axis="z", centre=(cx, 0.05, 0.034), segs=24, sides=3))
        for k in range(5):
            a = 2 * math.pi * k / 5
            gl.append(box("Rune", (0.012, 0.004, 0.0015), (cx + math.cos(a) * 0.035, 0.05 + math.sin(a) * 0.035, 0.034), ink, rot=(0, 0, a)))
        for i in range(5):
            gl.append(box("Line", (0.09 + random.uniform(-0.02, 0.02), 0.003, 0.0015), (cx, -0.04 - i * 0.022, 0.034), ink))
    book = join(gr, "Grimoire")
    glow = join(gl, "Glow")
    for o in (book, glow):
        o.rotation_euler = (tilt, 0, 0)
        o.location = (0, 0.0, 0.995)
    out += [book, glow]
    # Three floating rune stones round the book.
    stone = mat("RuneStone", "#6c6a72", 0.85)
    for k, (x, y, z) in enumerate(((-0.34, -0.05, 1.25), (0.0, 0.12, 1.38), (0.34, -0.05, 1.25))):
        rs = [polish(blob("Stone", (0, 0, 0), (0.05, 0.022, 0.065), stone, 10, 6), subdiv=0)]
        rs.append(box("Glyph", (0.006, 0.004, 0.06), (0, -0.022, 0), ink))
        rs.append(box("Glyph", (0.04, 0.004, 0.006), (0, -0.022, 0.012 * (k - 1)), ink, rot=(0, 0.5 * (k - 1), 0)))
        o = join(rs, "Rune_%d" % (k + 1))
        o.location = (x, y, z)
        out.append(o)
    return out


def _geode(m, crystal_hex, glow_hex, seed):
    """A split geode on a small walnut stand: a rough rock shell, open to
    the front, packed with glowing crystal points. Origin at the base
    centre, front -Y (Godot +Z). 0.28 m wide, 0.3 m tall. Objects "Stand",
    "Rock", "Glow" (the crystals: Godot brightens them with the charge)."""
    random.seed(seed)
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    rock = mat("GeodeRock", "#8a8378", 0.95)
    rind = mat("GeodeRind", "#cfc6b4", 0.8)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    st = [polish(lathe("Stand", [(0.0, 0.03), (0.1, 0.03), (0.11, 0.04), (0.095, 0.055), (0.07, 0.06)], brass, segs=20), subdiv=0)]
    st.append(polish(ring_tube("Cradle", 0.085, 0.006, brass, axis="z", centre=(0, 0, 0.075), segs=20, sides=5), subdiv=0))
    for k in range(3):
        a = 2 * math.pi * k / 3 + math.pi / 2
        st.append(polish(tube("Leg", bezier((math.cos(a) * 0.07, math.sin(a) * 0.07, 0.035), (math.cos(a) * 0.11, math.sin(a) * 0.11, 0.02),
                                            (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.005), 4), 0.008, 0.006, brass, sides=5), subdiv=0))
        st.append(blob("Foot", (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.006), (0.012, 0.012, 0.008), brass, 6, 3))
        st.append(polish(tube("Prong", [(math.cos(a) * 0.08, math.sin(a) * 0.08, 0.06), (math.cos(a) * 0.1, math.sin(a) * 0.1, 0.13)],
                              0.005, 0.004, brass, sides=4), subdiv=0))
    out = [join(st, "Stand")]
    # The shell: a lathe bowl lying on its side, its open face to the front.
    rough = lambda a, k: 1.0 + 0.08 * math.sin(a * 5 + k * 2.1) + 0.04 * math.sin(a * 11 + k)
    shell = polish(lathe("Shell", [(0.02, 0.0), (0.08, 0.02), (0.12, 0.06), (0.13, 0.1), (0.125, 0.12)], rock, segs=22, wobble=rough), solid=0.012)
    shell.rotation_euler = (-math.pi / 2, 0, 0)
    shell.location = (0, 0.07, 0.17)
    lip = polish(ring_tube("Rind", 0.122, 0.012, rind, axis="y", centre=(0, -0.05, 0.17), segs=22, sides=5), subdiv=0)
    out.append(join([shell, lip], "Rock"))
    # Crystal points growing inward from the shell wall.
    crystal = mat("GeodeCrystal", crystal_hex, 0.12, emit=glow_hex, strength=1.4, alpha=0.85)
    cr = []
    for i in range(16):
        a = random.uniform(0, 2 * math.pi)
        r = random.uniform(0.04, 0.1)
        base = Vector((math.cos(a) * r, 0.04, 0.17 + math.sin(a) * r))
        tip = base + Vector((-math.cos(a) * r * 0.5, -random.uniform(0.04, 0.08), -math.sin(a) * r * 0.5))
        w = random.uniform(0.008, 0.016)
        cr.append(tube("Crystal", [tuple(base), tuple(base.lerp(tip, 0.75)), tuple(tip)], w, 0.0005, crystal, sides=6))
    out.append(join(cr, "Glow"))
    return out


def build_resonance_geode_amethyst(m):
    """Amethyst resonance geode (violet points)."""
    return _geode(m, "#b98cf0", "#a070ff", 81)


def build_resonance_geode_citrine(m):
    """Solar quartz resonance geode (honey-gold points)."""
    return _geode(m, "#f8da72", "#ffc840", 82)


def build_resonance_geode_emerald(m):
    """Raw emerald resonance geode (green points)."""
    return _geode(m, "#7fe0a0", "#40ff90", 83)


def build_enchant_altar(m):
    """The Enchantment Altar: a dark ebonised-oak botanical altar, its
    panels inlaid with brass vines and a brass moon, carved claw feet, a
    sloped reading top with a brass rail, an open grimoire whose gilded
    pages glow gold, and three engraved rune stones floating round it
    (Godot makes them orbit). Origin at the floor centre, front -Y (Godot
    +Z). 0.9 x 0.55 m, the book at about 1.0 m. Objects "Altar", "Inlay"
    (brass), "Grimoire", "Glow" (the golden pages and script), "Rune_1"
    ... "Rune_3"."""
    ebony = mat("EbonisedOak", "#2f2018", 0.5)
    ebony_dark = mat("EbonisedOakDeep", "#1d130d", 0.6)
    brass = mat("InlaidBrass", "#d9b25a", 0.22, 0.95)
    W, D, H = 0.9, 0.5, 0.82
    al = [polish(box("Body", (W - 0.08, D - 0.08, H - 0.12), (0, 0, 0.06 + (H - 0.12) / 2), ebony), bevel=0.012)]
    al.append(polish(box("Plinth", (W, D, 0.07), (0, 0, 0.035), ebony_dark), bevel=0.01))
    al.append(polish(box("Cornice", (W + 0.03, D + 0.03, 0.05), (0, 0, H - 0.04), ebony_dark), bevel=0.01))
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        for y in (-D / 2 + 0.05, D / 2 - 0.05):
            al.append(polish(lathe("Pillar", [(0.035, 0.07), (0.028, 0.15), (0.03, 0.45), (0.026, 0.7), (0.035, H - 0.07)], ebony_dark, segs=12,
                                   at=(x, y, 0)), subdiv=0))
            al.append(blob("Claw", (x, y, 0.03), (0.045, 0.045, 0.035), ebony_dark, 8, 5))
    # The sloped top with its brass rail.
    tilt = 0.32
    top = polish(box("Top", (W - 0.04, D - 0.02, 0.04), (0, 0, 0), ebony), bevel=0.008)
    top.rotation_euler = (tilt, 0, 0)
    top.location = (0, 0, H + 0.08)
    al.append(top)
    rail = polish(tube("Rail", [(-W / 2 + 0.05, -D / 2 + 0.02, H + 0.03), (W / 2 - 0.05, -D / 2 + 0.02, H + 0.03)], 0.008, 0.008, brass, sides=8), subdiv=0)
    out = [join(al, "Altar")]
    # Brass inlay on the front panel: a crescent moon and climbing vines.
    inl = [rail]
    fy = -D / 2 + 0.035
    inl.append(polish(ring_tube("Moon", 0.08, 0.006, brass, axis="y", centre=(0, fy, 0.48), segs=24, sides=4), subdiv=0))
    inl.append(blob("MoonFace", (0.025, fy - 0.002, 0.49), (0.055, 0.004, 0.06), brass, 10, 5))
    for side in (-1, 1):
        pts = [(side * (0.1 + 0.03 * math.sin(k)), fy - 0.002, 0.12 + k * 0.05) for k in range(12)]
        pts = [(side * (0.12 + 0.18 * (k / 11)), fy - 0.002, 0.15 + 0.08 * math.sin(k * 0.9) + k * 0.04) for k in range(12)]
        inl.append(tube("Vine", pts, 0.004, 0.003, brass, sides=4))
        for k in range(1, 12, 2):
            p = pts[k]
            inl.append(leaf("InlayLeaf", (p[0], fy - 0.003, p[2]), math.pi / 2 + side * 0.6, 0.04, 0.02, lambda u: max(0.05, math.sin(math.pi * u)),
                            [brass], pitch=-math.pi / 2 + 0.02, droop=0.0, fold=0.0, nu=4, nv=2))
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        inl.append(polish(ring_tube("Band", 0.032, 0.004, brass, axis="z", centre=(x, -D / 2 + 0.05, 0.45), segs=12, sides=4), subdiv=0))
    out.append(join(inl, "Inlay"))
    # The open grimoire: deep green leather, gilded pages.
    leather = mat("GreenLeather", "#1f3d2a", 0.55)
    page = mat("GiltVellum", "#f3e2b0", 0.6, 0.2)
    gr = []
    for side in (-1, 1):
        cover = polish(box("Cover", (0.27, 0.37, 0.016), (side * 0.138, 0, 0), leather), bevel=0.005)
        cover.rotation_euler = (0, side * -0.08, 0)
        gr.append(cover)
        for cy in (-0.17, 0.17):
            gr.append(box("Corner", (0.034, 0.034, 0.018), (side * 0.255, cy, 0.001), brass))
        for layer in range(3):
            pg = polish(box("Page", (0.255 - layer * 0.004, 0.35 - layer * 0.004, 0.006), (side * (0.132 - layer * 0.002), 0, 0.014 + layer * 0.006), page),
                        bevel=0.002)
            pg.rotation_euler = (0, side * (-0.08 + layer * 0.035), 0)
            gr.append(pg)
    gr.append(polish(tube("Spine", [(0, -0.185, -0.004), (0, 0.185, -0.004)], 0.017, 0.017, leather, sides=8), subdiv=0))
    gr.append(box("Ribbon", (0.014, 0.2, 0.002), (0.0, -0.26, 0.034), mat("RibbonRose", "#c25a7a", 0.4), rot=(0.12, 0, 0)))
    gold = mat("GoldScript", "#ffe08a", 0.3, emit="#ffc84a", strength=3.0)
    gl = []
    random.seed(91)
    for side in (-1, 1):
        cx = side * 0.13
        gl.append(ring_tube("Sigil", 0.06, 0.0025, gold, axis="z", centre=(cx, 0.055, 0.036), segs=28, sides=3))
        gl.append(ring_tube("Sigil", 0.035, 0.002, gold, axis="z", centre=(cx, 0.055, 0.036), segs=20, sides=3))
        for k in range(6):
            a = 2 * math.pi * k / 6
            gl.append(box("Glyph", (0.012, 0.004, 0.0015), (cx + math.cos(a) * 0.048, 0.055 + math.sin(a) * 0.048, 0.036), gold, rot=(0, 0, a)))
        for i in range(5):
            gl.append(box("Line", (0.1 + random.uniform(-0.02, 0.02), 0.003, 0.0015), (cx, -0.04 - i * 0.022, 0.036), gold))
    book = join(gr, "Grimoire")
    glow = join(gl, "Glow")
    for o in (book, glow):
        o.rotation_euler = (tilt, 0, 0)
        o.location = (0, 0.0, H + 0.105)
    out += [book, glow]
    # Three engraved rune stones.
    stone = mat("RuneSlate", "#4e4b55", 0.8)
    carve = mat("RuneGlowGold", "#ffe9a8", 0.3, emit="#ffd060", strength=2.4)
    for k, (x, y, z) in enumerate(((-0.42, -0.08, 1.3), (0.0, 0.16, 1.45), (0.42, -0.08, 1.3))):
        rs = [polish(blob("Stone", (0, 0, 0), (0.055, 0.025, 0.07), stone, 10, 6), subdiv=0)]
        rs.append(box("Glyph", (0.006, 0.004, 0.065), (0, -0.025, 0), carve))
        rs.append(box("Glyph", (0.045, 0.004, 0.006), (0, -0.025, 0.015 * (k - 1)), carve, rot=(0, 0.5 * (k - 1), 0)))
        rs.append(box("Glyph", (0.03, 0.004, 0.006), (0, -0.025, -0.025), carve, rot=(0, -0.6, 0)))
        o = join(rs, "Rune_%d" % (k + 1))
        o.location = (x, y, z)
        out.append(o)
    return out


def _elixir_vial(m, kind):
    """A signature elixir from the living alembic, to stand on a shelf:
    hand-blown glass, a glowing liquid, a cork or crystal stopper sealed
    with wax, a brass neck ring and a little brass tag. Origin at the base
    centre. About 0.07 m wide and 0.16 to 0.2 m tall. Objects "Glass",
    "Liquid" (emissive: Godot makes it breathe), "Stopper"."""
    glass = mat("VialGlass", "#eef7f4", 0.03, alpha=0.26)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    if kind == "growth":
        # Élixir de Croissance: a tall slim bottle, green-gold.
        prof = [(0.03, 0.0), (0.034, 0.008), (0.034, 0.12), (0.022, 0.14), (0.011, 0.155), (0.012, 0.175)]
        fill = [(0.031, 0.006), (0.031, 0.105), (0.0, 0.108)]
        liquid = mat("ElixirGrowth", "#9be86a", 0.1, emit="#7fe04a", strength=2.2, alpha=0.9)
        stopper = [lathe("Cork", [(0.011, 0.17), (0.013, 0.2), (0.0, 0.201)], mat("Cork", "#b88a58", 0.9), segs=12)]
    elif kind == "harmony":
        # Philtre d'Harmonie: a round flask, rose gold.
        prof = [(0.012, 0.0), (0.035, 0.012), (0.045, 0.045), (0.042, 0.08), (0.02, 0.105), (0.011, 0.12), (0.012, 0.15)]
        fill = [(0.032, 0.012), (0.043, 0.045), (0.035, 0.075), (0.0, 0.078)]
        liquid = mat("ElixirHarmony", "#ffb3c6", 0.1, emit="#ff8fb0", strength=2.0, alpha=0.9)
        stopper = [lathe("Stopper", [(0.011, 0.145), (0.016, 0.16), (0.012, 0.175), (0.0, 0.18)], mat("RoseCrystal", "#ffd0dc", 0.1, alpha=0.8), segs=10)]
    else:
        # Brume d'Étoiles: a teardrop bottle, indigo with a star stopper.
        prof = [(0.01, 0.0), (0.03, 0.01), (0.038, 0.04), (0.032, 0.085), (0.016, 0.12), (0.01, 0.135), (0.011, 0.155)]
        fill = [(0.029, 0.01), (0.037, 0.04), (0.03, 0.08), (0.0, 0.082)]
        liquid = mat("ElixirStars", "#7b6cf0", 0.1, emit="#8f7bff", strength=2.4, alpha=0.9)
        star = mat("StarGlass", "#fff2b0", 0.2, emit="#ffe070", strength=1.8)
        stopper = []
        for i in range(5):
            b = i * 2 * math.pi / 5
            stopper.append(box("Ray", (0.008, 0.006, 0.026), (math.sin(b) * 0.01, 0, 0.17 + math.cos(b) * 0.01), star, rot=(0, b, 0)))
        stopper.append(tube("Neck", [(0, 0, 0.15), (0, 0, 0.165)], 0.008, 0.008, star, sides=6))
    out = [join([polish(lathe("Glass", prof, glass, segs=20), subdiv=0)], "Glass")]
    lq = [lathe("Liquid", fill, liquid, segs=18)]
    if kind == "stars":
        random.seed(5)
        fleck = mat("StarFleck", "#ffffff", 0.2, emit="#ffffff", strength=3.0)
        for i in range(6):
            a = random.uniform(0, 6.28)
            lq.append(blob("Fleck", (math.cos(a) * 0.02, math.sin(a) * 0.02, random.uniform(0.02, 0.07)), (0.003, 0.003, 0.003), fleck, 4, 3))
    out.append(join(lq, "Liquid"))
    neck = max(z for r, z in prof) - 0.02
    st = stopper + [polish(ring_tube("NeckRing", 0.013, 0.0025, brass, axis="z", centre=(0, 0, neck), segs=14, sides=4), subdiv=0),
                    box("Tag", (0.022, 0.002, 0.014), (0.0, -0.036, 0.05), brass)]
    out.append(join(st, "Stopper"))
    return out


def build_elixir_growth(m):
    """Élixir de Croissance vial."""
    return _elixir_vial(m, "growth")


def build_elixir_harmony(m):
    """Philtre d'Harmonie vial."""
    return _elixir_vial(m, "harmony")


def build_elixir_stars(m):
    """Brume d'Étoiles vial."""
    return _elixir_vial(m, "stars")


def build_winged_firefly_spirit(m):
    """A tiny winged firefly spirit: a glowing pear-shaped body with a soft
    lantern tail, two pairs of veined translucent wings, little antennae
    tipped with light. Origin at the body's centre, about 6 cm long (Godot
    scales it up and flaps the wings). Objects "Body", "Glow" (the tail
    and antenna tips), "WingL", "WingR"."""
    body = mat("SpiritBody", "#5b4a2e", 0.5)
    glow = mat("SpiritGlow", "#f6ff9a", 0.3, emit="#e8ff60", strength=4.0)
    wing = mat("SpiritWing", "#e8f6ff", 0.1, emit="#bfe8ff", strength=0.6, alpha=0.45)
    vein = mat("SpiritVein", "#c9a24a", 0.4, 0.6)
    b = [blob("Head", (0, -0.018, 0.004), (0.007, 0.007, 0.007), body, 8, 5),
         blob("Thorax", (0, -0.006, 0.002), (0.008, 0.01, 0.007), body, 8, 5)]
    for side in (-1, 1):
        b.append(tube("Antenna", bezier((side * 0.003, -0.023, 0.008), (side * 0.008, -0.03, 0.016), (side * 0.012, -0.033, 0.02), 4),
                      0.0008, 0.0006, body, sides=3))
    g = [blob("Tail", (0, 0.012, 0.0), (0.009, 0.014, 0.008), glow, 10, 6)]
    for side in (-1, 1):
        g.append(blob("Tip", (side * 0.012, -0.033, 0.02), (0.0025, 0.0025, 0.0025), glow, 5, 3))
    out = [join(b, "Body"), join(g, "Glow")]
    for side, name in ((-1, "WingL"), (1, "WingR")):
        w = []
        for k, (length, width, yaw) in enumerate(((0.03, 0.012, 0.25), (0.022, 0.009, -0.35))):
            base = (side * 0.004, -0.008 + k * 0.006, 0.008)
            w.append(leaf("Wing", base, (0 if side > 0 else math.pi) + side * yaw, length, width, lambda u: max(0.05, math.sin(math.pi * u) ** 0.6),
                          [wing], pitch=0.15, droop=0.05, fold=0.0, nu=5, nv=2))
            w.append(tube("Vein", [base, (base[0] + side * length * 0.9 * math.cos(yaw), base[1] - side * length * 0.0 + length * 0.9 * math.sin(side * yaw) * side,
                                          base[2] + 0.004)], 0.0005, 0.0004, vein, sides=3))
        out.append(join(w, name))
    return out


def build_runic_watering_can(m):
    """The player's runic watering can: a hammered copper body with a band of
    engraved runes that glow gold, a long swan spout ending in a brass rose,
    a looped brass handle and a little brass lid. Origin at the base centre,
    the spout pointing +X. About 0.3 m long, 0.2 m tall. Objects "Can",
    "Glow" (the runes), marker "SpoutTip" (where the water comes out)."""
    copper = mat("HammeredCopper", "#b8693e", 0.32, 0.95)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    hammer = lambda a, k: 1.0 + 0.012 * math.sin(a * 13 + k * 2.3) * math.sin(k * 1.7)
    can = [polish(lathe("Body", [(0.0, 0.0), (0.07, 0.0), (0.075, 0.01), (0.078, 0.06), (0.074, 0.11), (0.06, 0.135), (0.035, 0.145)],
                        copper, segs=28, wobble=hammer), solid=0.003)]
    can.append(polish(lathe("Lid", [(0.036, 0.145), (0.04, 0.148), (0.03, 0.158), (0.008, 0.162), (0.0, 0.166)], brass, segs=20), subdiv=0))
    can.append(polish(ring_tube("Foot", 0.072, 0.004, brass, axis="z", centre=(0, 0, 0.004), segs=28, sides=4), subdiv=0))
    can.append(polish(ring_tube("Band", 0.0785, 0.003, brass, axis="z", centre=(0, 0, 0.045), segs=28, sides=4), subdiv=0))
    can.append(polish(ring_tube("Band", 0.0775, 0.003, brass, axis="z", centre=(0, 0, 0.085), segs=28, sides=4), subdiv=0))
    spout = bezier((0.06, 0, 0.03), (0.16, 0, 0.06), (0.21, 0, 0.17), 10)
    can.append(polish(tube("Spout", spout, 0.014, 0.006, copper, sides=10), subdiv=0))
    tip = Vector(spout[-1])
    can.append(polish(lathe("Rose", [(0.006, 0.0), (0.016, 0.012), (0.018, 0.016), (0.0, 0.017)], brass, segs=16, at=tuple(tip)), subdiv=0))
    can[-1].rotation_euler = (0, -0.6, 0)
    can.append(polish(tube("Handle", bezier((-0.06, 0, 0.13), (-0.16, 0, 0.17), (-0.07, 0, 0.03), 10), 0.007, 0.007, brass, sides=8), subdiv=0))
    gold = mat("RuneGold", "#ffe08a", 0.3, emit="#ffc84a", strength=3.0)
    runes = []
    for k in range(10):
        a = 2 * math.pi * k / 10
        c = (math.cos(a) * 0.0795, math.sin(a) * 0.0795, 0.065)
        runes.append(box("Glyph", (0.004, 0.012, 0.022), c, gold, rot=(0, 0, a)))
        runes.append(box("Glyph", (0.004, 0.01, 0.004), (c[0], c[1], c[2] + 0.006 * (1 if k % 2 else -1)), gold, rot=(0.6, 0, a)))
    return [join(can, "Can"), join(runes, "Glow"), _marker("SpoutTip", (tip.x + 0.01, tip.y, tip.z + 0.01))]


def build_mother_tree(m):
    """The luminous Mother Tree, the shop's centrepiece: a big octagonal
    planter in walnut panels with brass corner posts and rim, a trunk of
    three braided stems splitting into real branches, a dense canopy of
    layered emerald leaves (no spheres) and glowing golden-pink flowers.
    Origin at the floor centre. 1.4 m wide, 2.35 m tall. Objects "Planter",
    "Trunk", "Canopy" (emissive leaves: Godot makes them glow with the
    shop's health), "Fruits" (the glowing flowers)."""
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    walnut_dark = mat("WalnutGroove", "#3e2617", 0.65)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    bark = mat("MotherBark", "#6b4a32", 0.85)
    bark_light = mat("MotherBarkLight", "#8a6444", 0.8)
    R, H = 0.66, 0.46
    pl = []
    # Eight walnut panels with a raised inset each, brass corner posts.
    for k in range(8):
        a = 2 * math.pi * (k + 0.5) / 8
        c = (math.cos(a) * R * 0.92, math.sin(a) * R * 0.92)
        side = 2 * R * math.sin(math.pi / 8)
        pl.append(box("Panel", (side, 0.04, H), (c[0], c[1], H / 2), walnut, rot=(0, 0, a + math.pi / 2)))
        pl.append(box("Inset", (side * 0.7, 0.012, H * 0.6), (c[0] * 1.03, c[1] * 1.03, H / 2), walnut_dark, rot=(0, 0, a + math.pi / 2)))
        b = 2 * math.pi * k / 8
        pl.append(tube("Post", [(math.cos(b) * R, math.sin(b) * R, 0.0), (math.cos(b) * R, math.sin(b) * R, H + 0.02)], 0.022, 0.022, brass, sides=6))
    rim = [(math.cos(2 * math.pi * k / 8) * R, math.sin(2 * math.pi * k / 8) * R, H + 0.02) for k in range(9)]
    pl.append(tube("Rim", rim, 0.02, 0.02, brass, sides=5))
    pl.append(lathe("Soil", [(R * 0.9, H - 0.04), (R * 0.5, H - 0.01), (0.0, H)], m["soil"], segs=8, bottom=False))
    out = [join(pl, "Planter")]
    random.seed(131)
    tr = []
    for k in range(3):
        pts = []
        for i2 in range(9):
            t = i2 / 8
            a = 2 * math.pi * k / 3 + t * 2.2 * math.pi
            r = 0.08 * (1 - t * 0.5)
            pts.append((math.cos(a) * r, math.sin(a) * r, H + t * 1.15))
        tr.append(tube("Trunk", pts, 0.08, 0.045, bark if k != 1 else bark_light, sides=6))
    for k in range(5):
        a = 2 * math.pi * k / 5 + random.uniform(-0.2, 0.2)
        tr.append(tube("Root", bezier((math.cos(a) * 0.09, math.sin(a) * 0.09, H), (math.cos(a) * 0.4, math.sin(a) * 0.4, H + 0.05),
                                      (math.cos(a) * (R - 0.05), math.sin(a) * (R - 0.05), H - 0.02), 4), 0.03, 0.012, bark, sides=4))
    # Branches: seven main limbs, each with a fork.
    tips = []
    for k in range(7):
        a = 2 * math.pi * k / 7 + random.uniform(-0.25, 0.25)
        z0 = H + 1.0 + random.uniform(0, 0.25)
        mid = (math.cos(a) * 0.35, math.sin(a) * 0.35, z0 + 0.35)
        tip = (math.cos(a) * 0.72, math.sin(a) * 0.72, z0 + 0.5)
        tr.append(tube("Branch", bezier((0, 0, z0), mid, tip, 4), 0.04, 0.012, bark, sides=4))
        fork = (math.cos(a + 0.5) * 0.55, math.sin(a + 0.5) * 0.55, z0 + 0.7)
        tr.append(tube("Twig", [mid, fork], 0.018, 0.008, bark, sides=3))
        tips += [tip, fork, mid]
    out.append(join(tr, "Trunk"))
    # Layered leaf cards round every tip and branch middle (cheap quads).
    emerald = mat("MotherLeaf", "#2f9a5a", 0.4, emit="#3cff8a", strength=0.35)
    emerald_light = mat("MotherLeafLight", "#58c47a", 0.4, emit="#6dffa6", strength=0.35)
    emerald_deep = mat("MotherLeafDeep", "#1f6e40", 0.45, emit="#2bd870", strength=0.25)
    leafy = lambda u: max(0.05, math.sin(math.pi * u) ** 0.7)
    can = []
    for c in tips:
        for j2 in range(15):
            a = random.uniform(0, 6.28)
            r = random.uniform(0.05, 0.3)
            p2 = (c[0] + math.cos(a) * r, c[1] + math.sin(a) * r, c[2] + random.uniform(-0.15, 0.12))
            can.append(leaf("Leaf", p2, a + random.uniform(-0.6, 0.6), random.uniform(0.11, 0.16), random.uniform(0.05, 0.075), leafy,
                            [[emerald, emerald_light, emerald_deep][j2 % 3]], pitch=random.uniform(0.1, 0.6), droop=0.7, fold=0.25, nu=2, nv=1))
    out.append(join(can, "Canopy"))
    glow = [mat("MotherBloom", "#ffd4e6", 0.3, emit="#ffb0d8", strength=2.2), mat("GoldenFruit", "#ffcf5a", 0.25, 0.3, emit="#ffbe3a", strength=2.2)]
    fr = []
    for n, c in enumerate(tips[::2]):
        a = random.uniform(0, 6.28)
        centre = (c[0] + math.cos(a) * 0.18, c[1] + math.sin(a) * 0.18, c[2] - 0.05)
        for k in range(5):
            b = 2 * math.pi * k / 5
            fr.append(leaf("Petal", centre, b, 0.045, 0.03, leafy, [glow[n % 2]], pitch=0.6, droop=0.2, fold=0.2, nu=2, nv=1))
        fr.append(blob("Heart", centre, (0.012, 0.012, 0.012), glow[1], 5, 3))
    out.append(join(fr, "Fruits"))
    return out


def build_terrarium_station(m):
    """The live terrarium station: a brass-framed workbench with a walnut top
    and three big blown-glass cloches on brass bases, each one built up layer
    by layer by Godot: soil, moss, a little fern, a crystal. Origin at the
    floor centre, front -Y (Godot +Z). 1.2 x 0.5 m, top at 0.8 m. Objects
    "Bench", "Glass", and per cloche i (1..3) "Soil_i", "Moss_i", "Fern_i",
    "Crystal_i"; markers "Jar_i" (the centre of each cloche's floor)."""
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    walnut = mat("CarvedWalnut", "#5e3b24", 0.5)
    glass = mat("CloveGlass", "#eef8f6", 0.03, alpha=0.2)
    W, D, top = 1.2, 0.5, 0.8
    be = [polish(box("Top", (W, D, 0.04), (0, 0, top - 0.02), walnut), bevel=0.006)]
    for x in (-W / 2 + 0.03, W / 2 - 0.03):
        for y in (-D / 2 + 0.03, D / 2 - 0.03):
            be.append(tube("Leg", [(x, y, 0.0), (x, y, top - 0.04)], 0.014, 0.014, brass, sides=6))
    for z in (0.15,):
        be.append(tube("Rail", [(-W / 2 + 0.03, -D / 2 + 0.03, z), (W / 2 - 0.03, -D / 2 + 0.03, z), (W / 2 - 0.03, D / 2 - 0.03, z),
                                (-W / 2 + 0.03, D / 2 - 0.03, z), (-W / 2 + 0.03, -D / 2 + 0.03, z)], 0.008, 0.008, brass, sides=5))
    be.append(box("Shelf", (W - 0.06, D - 0.06, 0.015), (0, 0, 0.16), walnut))
    gl = []
    soils, mosses, ferns, crystals, marks = [], [], [], [], []
    soil = m["soil"]
    moss = mat("TerrMoss", "#5f8f3a", 0.9)
    fern = mat("TerrFern", "#6fae4a", 0.5)
    crystal = mat("TerrCrystal", "#bfe8ff", 0.1, emit="#8fd8ff", strength=1.6, alpha=0.85)
    for i, x in enumerate((-0.38, 0.0, 0.38)):
        r = 0.15
        be.append(polish(lathe("Base", [(r + 0.02, top), (r + 0.025, top + 0.015), (r + 0.01, top + 0.03), (0.0, top + 0.031)], brass, segs=16,
                               at=(x, 0, 0)), subdiv=0))
        gl.append(lathe("Cloche", [(r, top + 0.03), (r, top + 0.3), (r * 0.8, top + 0.4), (r * 0.4, top + 0.45), (0.0, top + 0.46)], glass, segs=18,
                        bottom=False, at=(x, 0, 0)))
        be.append(blob("Knob", (x, 0, top + 0.475), (0.018, 0.018, 0.018), brass, 6, 4))
        f = top + 0.031
        soils.append(join([lathe("Soil", [(r - 0.01, f), (r - 0.012, f + 0.04), (0.0, f + 0.045)], soil, segs=14, at=(x, 0, 0))], "Soil_%d" % (i + 1)))
        mosses.append(join([lathe("Moss", [(r - 0.012, f + 0.04), (r * 0.7, f + 0.07), (0.0, f + 0.08)], moss, segs=14, at=(x, 0, 0),
                                  wobble=lambda a, k: 1.0 + 0.06 * math.sin(a * 5 + k))], "Moss_%d" % (i + 1)))
        fr = []
        for k in range(4):
            a = 2 * math.pi * k / 4 + i
            fr.append(leaf("Frond", (x, 0, f + 0.08), a, 0.12, 0.035, lambda u: max(0.05, math.sin(math.pi * u)), [fern], pitch=0.9, droop=1.1,
                           fold=0.2, nu=4, nv=2))
        ferns.append(join(fr, "Fern_%d" % (i + 1)))
        crystals.append(join([tube("Crystal", [(x + 0.05, 0.02, f + 0.07), (x + 0.06, 0.03, f + 0.15), (x + 0.065, 0.032, f + 0.18)], 0.018, 0.001, crystal,
                                   sides=6),
                              tube("Crystal", [(x + 0.03, -0.03, f + 0.07), (x + 0.025, -0.04, f + 0.12)], 0.011, 0.001, crystal, sides=6)], "Crystal_%d" % (i + 1)))
        marks.append(_marker("Jar_%d" % (i + 1), (x, 0, f + 0.09)))
    return [join(be, "Bench"), join(gl, "Glass")] + soils + mosses + ferns + crystals + marks


def build_desk(m):
    """The main apothecary counter (replaces the office desk's boxes): a solid
    moulded oak body with raised panels on both long sides and a cornice, a
    pale veined marble top with a brass edge, a brass balance scale, an open
    ledger and a stack of registers, and three clear glass jars of herbs.
    Origin at the floor centre, 1.4 x 0.7 m, top at 0.75 m (the game's
    counter size). Objects "Counter", "Top", "Props", "Jars"."""
    oak = mat("CounterOak", "#7a5232", 0.55)
    oak_dark = mat("CounterOakDark", "#4e331f", 0.65)
    brass = mat("GildedBrass", "#d8b25a", 0.25, 0.95)
    marble = mat("VeinedMarble", "#ece7de", 0.18)
    W, D, H = 1.4, 0.7, 0.75
    body = [polish(box("Body", (W - 0.06, D - 0.08, H - 0.12), (0, 0, 0.07 + (H - 0.12) / 2), oak), bevel=0.01)]
    body.append(polish(box("Plinth", (W, D - 0.02, 0.08), (0, 0, 0.04), oak_dark), bevel=0.01))
    body.append(polish(box("Cornice", (W + 0.02, D, 0.04), (0, 0, H - 0.07), oak_dark), bevel=0.008))
    for side in (-1, 1):
        y = side * (D / 2 - 0.035)
        for k in range(3):
            x = -0.44 + k * 0.44
            body.append(box("Panel", (0.36, 0.02, 0.4), (x, y + side * 0.006, 0.37), oak_dark))
            body.append(box("Raise", (0.28, 0.02, 0.32), (x, y + side * 0.014, 0.37), oak))
    for x in (-W / 2 + 0.03, W / 2 - 0.03):
        body.append(polish(box("Pilaster", (0.06, D - 0.02, H - 0.1), (x, 0, 0.05 + (H - 0.1) / 2), oak_dark), bevel=0.008))
    out = [join(body, "Counter")]
    top = [polish(box("Marble", (W + 0.04, D + 0.02, 0.035), (0, 0, H - 0.0175), marble), bevel=0.006)]
    vein = mat("MarbleVein", "#b9b2a6", 0.25)
    random.seed(141)
    for k in range(6):
        x0 = random.uniform(-0.6, 0.5)
        top.append(tube("Vein", [(x0, -0.3, H + 0.0003), (x0 + 0.15, 0.0, H + 0.0003), (x0 + 0.1, 0.3, H + 0.0003)], 0.002, 0.001, vein, sides=3))
    for y in (-(D / 2 + 0.012), D / 2 + 0.012):
        top.append(box("Edge", (W + 0.05, 0.006, 0.02), (0, y, H - 0.02), brass))
    out.append(join(top, "Top"))
    pr = []
    # The balance scale.
    sx, sy = 0.45, -0.12
    pr.append(lathe("Foot", [(0.06, H), (0.055, H + 0.01), (0.015, H + 0.02)], brass, segs=12, at=(sx, sy, 0)))
    pr.append(tube("Post", [(sx, sy, H + 0.02), (sx, sy, H + 0.26)], 0.006, 0.006, brass, sides=6))
    pr.append(tube("Beam", [(sx - 0.14, sy, H + 0.25), (sx + 0.14, sy, H + 0.25)], 0.004, 0.004, brass, sides=4))
    for dx in (-0.14, 0.14):
        for k in range(3):
            a = 2 * math.pi * k / 3
            pr.append(tube("Chain", [(sx + dx, sy, H + 0.25), (sx + dx + math.cos(a) * 0.045, sy + math.sin(a) * 0.045, H + 0.13)], 0.0012, 0.0012, brass, sides=3))
        pr.append(lathe("Pan", [(0.0, H + 0.12), (0.05, H + 0.125), (0.055, H + 0.14)], brass, segs=12, bottom=False, at=(sx + dx, sy, 0)))
    # The ledger, open, and a stack of registers.
    page = mat("Parchment", "#efe2c4", 0.85)
    leather = mat("LedgerLeather", "#5a2e22", 0.6)
    pr.append(box("Ledger", (0.32, 0.22, 0.015), (0.05, 0.12, H + 0.0075), leather, rot=(0, 0, 0.12)))
    for side in (-1, 1):
        pr.append(box("Page", (0.15, 0.2, 0.012), (0.05 + side * 0.077, 0.12 + side * 0.009, H + 0.02), page, rot=(0, side * -0.05, 0.12)))
    for k, colour in enumerate(("#2f4a3a", "#6a2e2a", "#3a3f5a")):
        pr.append(polish(box("Register", (0.2, 0.15, 0.035), (-0.18, -0.2, H + 0.0175 + k * 0.036), mat("Register%d" % k, colour, 0.6), rot=(0, 0, 0.05 * k)),
                         bevel=0.003))
    out.append(join(pr, "Props"))
    glass = mat("JarGlass", "#eef7f4", 0.03, alpha=0.25)
    herbs = [mat("JarHerbGreen", "#5f8f3e", 0.8), mat("JarPetals", "#d97a8c", 0.7), mat("JarSeeds", "#b98a4a", 0.8)]
    ja = []
    for k, x in enumerate((-0.55, -0.43, -0.31)):
        h = 0.16 + 0.03 * (k % 2)
        ja.append(lathe("Jar", [(0.045, H), (0.05, H + 0.01), (0.05, H + h), (0.035, H + h + 0.015), (0.036, H + h + 0.03)], glass, segs=16, at=(x, 0.14, 0)))
        ja.append(lathe("Fill", [(0.046, H + 0.005), (0.046, H + h * 0.6), (0.0, H + h * 0.62)], herbs[k], segs=12, at=(x, 0.14, 0)))
        ja.append(lathe("Lid", [(0.038, H + h + 0.03), (0.04, H + h + 0.045), (0.0, H + h + 0.05)], brass, segs=12, at=(x, 0.14, 0)))
    out.append(join(ja, "Jars"))
    return out


def build_shelf(m):
    """The Urban Jungle wall shelf (replaces the shelf's boxes): a black
    metal frame with oak planks, full of real plants: a Monstera with
    split leaves, a Boston fern, trailing ivy spilling over the edges, a
    potted snake plant and a row of books. Origin at the floor centre,
    front -Y (Godot +Z). 1.6 x 0.5 m, 1.6 m tall, planks at 0.05, 0.6, 1.1
    and the top at 1.6 (the game's shelf size). Objects "Frame", "Planks",
    "Plants", "Books"."""
    metal = m["black_metal"]
    oak = mat("ShelfOak", "#a57a4c", 0.6)
    W, D = 1.6, 0.48
    fr = []
    for x in (-W / 2 + 0.02, W / 2 - 0.02):
        for y in (-D / 2 + 0.02, D / 2 - 0.02):
            fr.append(box("Upright", (0.025, 0.025, 1.6), (x, y, 0.8), metal))
        fr.append(box("Brace", (0.012, D, 0.012), (x, 0, 1.58), metal, rot=(0.0, 0, 0)))
        fr.append(tube("Cross", [(x, -D / 2 + 0.02, 0.62), (x, D / 2 - 0.02, 1.08)], 0.005, 0.005, metal, sides=4))
    out = [join(fr, "Frame")]
    pl = []
    for z in (0.05, 0.6, 1.1, 1.575):
        pl.append(polish(box("Plank", (W - 0.02, D, 0.035), (0, 0, z), oak), bevel=0.005))
    out.append(join(pl, "Planks"))
    random.seed(151)
    plants = []
    # Pots.
    for (x, z, r) in ((-0.5, 1.1175, 0.09), (0.45, 0.6175, 0.1), (0.1, 1.1175, 0.075), (-0.25, 0.0675, 0.11), (0.55, 1.1175, 0.07)):
        plants.append(lathe("Pot", [(r * 0.7, z), (r, z + r * 0.2), (r, z + r * 1.1), (r * 0.92, z + r * 1.15)], m["terracotta"] if x < 0 else m["sage"],
                            segs=12, at=(x, 0, 0)))
    leafm = [m["leaf"], m["leaf_mid"], m["leaf_dark"]]
    # Monstera with split leaves (fenestrated profile) on the top-left pot.
    split = lambda u: max(0.05, math.sin(math.pi * u) ** 0.6) * (0.55 if int(u * 7) % 2 else 1.0)
    for k in range(6):
        a = 2 * math.pi * k / 6
        base = (-0.5, 0, 1.2)
        tip = (-0.5 + math.cos(a) * 0.2, math.sin(a) * 0.15, 1.38 + random.uniform(0, 0.12))
        plants.append(tube("Stem", [base, tip], 0.005, 0.004, m["stem"], sides=3))
        plants.append(leaf("Leaf", tip, a, 0.2, 0.15, split, [leafm[k % 3]], pitch=0.4, droop=0.6, fold=0.2, nu=7, nv=1))
    # Boston fern on the middle plank.
    for k in range(14):
        plants.append(leaf("Frond", (0.45, 0, 0.73), 2 * math.pi * k / 14, 0.3, 0.05, lambda u: max(0.05, math.sin(math.pi * u) ** 0.5),
                           [m["leaf_mid"] if k % 2 else m["leaf_light"]], pitch=0.9, droop=1.5, fold=0.4, nu=5, nv=1))
    # Trailing ivy from two pots, spilling over the plank edges.
    ivy = lambda u: max(0.05, (math.sin(math.pi * u) ** 0.6) * (0.75 + 0.25 * math.cos(u * 3 * math.pi)))
    for (x, z) in ((0.1, 1.2), (0.55, 1.19)):
        for k in range(3):
            a = random.uniform(-1.2, 1.2)
            pts = bezier((x, 0, z), (x + math.sin(a) * 0.15, -0.3, z + 0.02), (x + math.sin(a) * 0.25, -0.3, z - random.uniform(0.35, 0.55)), 6)
            plants.append(tube("Vine", pts, 0.0025, 0.002, m["stem"], sides=3))
            for q in pts[1::2]:
                plants.append(leaf("Leaf", tuple(q), a + 1.4, 0.05, 0.045, ivy, [leafm[k % 3]], pitch=0.4, droop=0.6, fold=0.2, nu=2, nv=1))
    # Snake plant on the bottom plank.
    for k in range(6):
        a = 2 * math.pi * k / 6
        plants.append(leaf("Blade", (-0.25 + math.cos(a) * 0.03, math.sin(a) * 0.03, 0.18), a, 0.42, 0.05, lambda u: max(0.05, (1 - u) ** 0.5),
                           [m["leaf_dark"]], pitch=1.35, droop=0.05, fold=0.3, nu=3, nv=1))
    out.append(join(plants, "Plants"))
    books = []
    colours = ["#2f4a3a", "#6a2e2a", "#3a3f5a", "#8a6a2a", "#4a5a3a", "#6a4a6a"]
    for k in range(9):
        h = random.uniform(0.2, 0.27)
        books.append(box("Book", (0.035, 0.18, h), (0.05 + k * 0.04, 0.02, 0.0675 + h / 2), mat("ShelfBook%d" % (k % 6), colours[k % 6], 0.65)))
    out.append(join(books, "Books"))
    return out




# ------------------------------------------------ the big shop (XL) -------

def _squash(obj, sx, sy):
    """Scales a mesh's vertices in place (an oval from a round lathe)."""
    obj.data.transform(Matrix.Diagonal((sx, sy, 1.0, 1.0)))
    return obj


def build_botanical_pond(m):
    """The botanical pond of the Mother Tree's square (origin at the floor
    centre): an oval basin 2.2 x 1.6 m rimmed with mossy river stones, five
    lily pads, three lotus flowers that glow soft pink, a clump of reeds and
    three koi. Objects "Rim" (fixed), "Water" (its surface, Godot gives it a
    rippling shader), "Lotus" (the glowing petals), "Koi_0..2" (origin at
    each fish's centre, facing +X: Godot swims them); markers "Lily_0..2"
    (above each lotus)."""
    stone = mat("RiverStone", "#8d8b80", 0.85)
    stone_dark = mat("StoneDark", "#66665c", 0.9)
    moss = mat("DeepMoss", "#4f7a34", 0.95)
    bed = mat("PondBed", "#2c3d36", 1.0)
    water = mat("PondWater", "#4f9aa6", 0.03, metal=0.2, alpha=0.7)
    pad = mat("LilyPad", "#4c8a3a", 0.6)
    petal = mat("GlowLily", "#ffc7dc", 0.4, emit="#ff9cc8", strength=2.5)
    heart = mat("LilyHeart", "#ffe58a", 0.4, emit="#ffd25a", strength=3.0)
    reed = mat("Reed", "#6f8f3c", 0.7)
    cattail = mat("Cattail", "#6a4a2a", 0.9)
    orange = mat("KoiOrange", "#f07a2a", 0.35)
    white = mat("KoiWhite", "#f4efe6", 0.35)
    sx, sy = 1.1, 0.8
    rim = [_squash(lathe("Bed", [(0.0, 0.03), (0.75, 0.04), (0.95, 0.12), (1.0, 0.24)], bed, segs=24), sx, sy)]
    random.seed(33)
    n = 20
    for k in range(n):
        a = 2 * math.pi * k / n + random.uniform(-0.05, 0.05)
        r = 1.03
        rim.append(blob("Stone", (math.cos(a) * r * sx, math.sin(a) * r * sy, 0.14),
                        (random.uniform(0.14, 0.19), random.uniform(0.12, 0.16), random.uniform(0.11, 0.15)),
                        stone if k % 3 else stone_dark, 7, 4))
        if k % 4 == 1:
            rim.append(blob("Moss", (math.cos(a) * r * sx, math.sin(a) * r * sy, 0.26), (0.11, 0.09, 0.035), moss, 7, 3))
    # Reeds and cattails at the back end.
    for k in range(7):
        x = 0.75 + random.uniform(-0.12, 0.12)
        y = 0.35 + random.uniform(-0.15, 0.15)
        h = random.uniform(0.55, 0.85)
        top = (x + random.uniform(-0.06, 0.06), y + random.uniform(-0.04, 0.06), h)
        rim.append(tube("Reed", bezier((x, y, 0.2), (x, y, h * 0.6), top, 3), 0.008, 0.003, reed, sides=4))
        if k % 2 == 0:
            rim.append(tube("Cattail", [(top[0], top[1], h - 0.14), (top[0], top[1], h - 0.03)], 0.016, 0.014, cattail, sides=6, cap=True))
    # Lily pads floating (a notch cut in each).
    pads = [(-0.5, -0.2, 0.17), (-0.15, 0.3, 0.14), (0.3, -0.3, 0.16), (-0.7, 0.25, 0.12), (0.45, 0.15, 0.13)]
    for x, y, r in pads:
        rim.append(lathe("Pad", [(0.0, 0.245), (r, 0.25)], pad, segs=12, bottom=False,
                         wobble=lambda a, k: 0.7 if 0.0 < a < 0.6 else 1.0, at=(x, y, 0.0)))
    out = [join(rim, "Rim")]
    w = _squash(lathe("Water", [(0.0, 0.235), (0.99, 0.235)], water, segs=24, bottom=False), sx, sy)
    w.name = "Water"
    out.append(w)
    lotus = []
    markers = []
    cup = lambda a, k: 1.0 + 0.45 * abs(math.sin(3 * a)) * (k / 3.0)
    for i, (x, y, r) in enumerate(pads[:3]):
        lotus.append(lathe("Petals", [(0.015, 0.25), (0.05, 0.27), (0.075, 0.31), (0.085, 0.35)], petal, segs=18, bottom=True, wobble=cup, at=(x, y, 0.0)))
        lotus.append(blob("Heart", (x, y, 0.29), (0.025, 0.025, 0.02), heart, 6, 4))
        markers.append(_marker("Lily_%d" % i, (x, y, 0.4)))
    out.append(join(lotus, "Lotus"))
    for i in range(3):
        skin = orange if i != 1 else white
        spot = white if i != 1 else orange
        fish = [blob("Body", (0, 0, 0), (0.12, 0.035, 0.03), skin, 8, 5),
                blob("Spot", (0.02, 0, 0.022), (0.04, 0.022, 0.012), spot, 6, 3),
                tube("Tail", [(-0.1, 0, 0), (-0.15, 0, 0), (-0.18, 0, 0)], 0.012, 0.035, skin, sides=4)]
        koi = join(fish, "Koi_%d" % i)
        koi.location = (0, 0, 0.19)
        out.append(koi)
    return out + markers


def build_pond_bench(m):
    """A garden bench of oak slats on wrought-iron legs with scrolls, for
    the pond's square (origin at the floor centre, the seat facing
    +Y-front = Godot +Z). 1.4 m wide."""
    oak = mat("Oak", "#8a5a34", 0.55)
    iron = mat("WroughtIron", "#2c2a28", 0.45, 0.85)
    parts = []
    for k in range(4):
        parts.append(polish(box("Slat", (1.4, 0.085, 0.03), (0, -0.16 + k * 0.105, 0.45), oak), bevel=0.008))
    for k in range(3):
        parts.append(polish(box("Back", (1.4, 0.03, 0.075), (0, 0.24 + k * 0.012, 0.6 + k * 0.11), oak, rot=(0.15, 0, 0)), bevel=0.008))
    for x in (-0.62, 0.62):
        parts.append(tube("Leg", [(x, -0.2, 0.0), (x, -0.18, 0.2), (x, -0.16, 0.44)], 0.018, 0.016, iron, sides=6))
        parts.append(tube("BackLeg", [(x, 0.22, 0.0), (x, 0.22, 0.44), (x, 0.27, 0.86)], 0.018, 0.016, iron, sides=6))
        parts.append(tube("Arm", bezier((x, -0.22, 0.62), (x, 0.0, 0.7), (x, 0.24, 0.66), 5), 0.016, 0.016, iron, sides=6))
        parts.append(tube("Scroll", bezier((x, -0.2, 0.2), (x, 0.0, 0.05), (x, 0.2, 0.2), 6), 0.01, 0.01, iron, sides=5))
    return [join(parts, "Bench")]


def build_pole_sign(m):
    """An elegant hanging sign for each area of the big shop (origin at the
    top hook, hung from a beam): a carved oak board with a brass frame and a
    sprig of ivy, on two brass chains, a little amber lamp under it. Godot
    writes the area's name on the board (a Label3D in front of it, on the
    -Y side = Godot +Z). 1.0 m wide.
    Objects "Sign", "Lamp" (the glowing glass); marker "Text"."""
    oak = mat("Oak", "#6e4527", 0.5)
    oak_light = mat("OakPanel", "#9a6a40", 0.55)
    brass = m["brass"]
    leaf_m = mat("Leaf", "#4f8a3a", 0.6)
    glass = mat("AmberGlass", "#ffc56a", 0.2, emit="#ffb347", strength=3.0, alpha=0.85)
    parts = [polish(box("Board", (1.0, 0.045, 0.32), (0, 0, -0.62), oak), bevel=0.012),
             polish(box("Panel", (0.86, 0.012, 0.22), (0, -0.026, -0.62), oak_light), bevel=0.004)]
    corners = [(-0.5, -0.47), (0.5, -0.47), (0.5, -0.77), (-0.5, -0.77), (-0.5, -0.47)]
    parts.append(tube("Frame", [(x, -0.03, z) for x, z in corners], 0.009, 0.009, brass, sides=5))
    for x in (-0.38, 0.38):
        parts.append(tube("Chain", [(x, 0, -0.47), (x * 0.5, 0, -0.2), (0, 0, 0.0)], 0.005, 0.005, brass, sides=4))
    parts.append(ring_tube("Hook", 0.03, 0.006, brass, axis="y", centre=(0, 0, 0.0), sides=4, segs=10))
    for k in range(6):
        t = k / 5.0
        x = -0.5 + t * 0.35
        parts.append(leaf("Ivy", (x, -0.035, -0.47 + math.sin(t * 3.0) * 0.03), -math.pi / 2 + (0.6 if k % 2 else -0.6), 0.07, 0.05,
                          lambda u: max(0.1, math.sin(math.pi * u)), [leaf_m], pitch=-0.3, droop=0.3, fold=0.2, nu=4, nv=2))
    parts.append(tube("LampStem", [(0, 0, -0.77), (0, 0, -0.84)], 0.006, 0.006, brass, sides=5))
    parts.append(lathe("LampCap", [(0.0, -0.84), (0.04, -0.86), (0.035, -0.87)], brass, segs=10, bottom=False))
    lamp = lathe("Lamp", [(0.03, -0.87), (0.04, -0.9), (0.035, -0.95), (0.0, -0.97)], glass, segs=10, bottom=False)
    return [join(parts, "Sign"), lamp, _marker("Text", (0, -0.035, -0.62))]


def build_wip_terrarium(m):
    """A terrarium being built on the station (origin at the base centre):
    an open glass jar with its layers of gravel, charcoal and soil half
    laid, a little fern waiting beside it with its root ball, brass
    tweezers and a scoop of moss. 0.35 m wide."""
    glass = mat("Glass", "#dff2f0", 0.05, alpha=0.3)
    gravel = mat("Gravel", "#a89c88", 0.9)
    charcoal = mat("Charcoal", "#2a2826", 0.9)
    soil = mat("Soil", "#4a3424", 1.0)
    moss = mat("Moss", "#5e9a3c", 0.95)
    fern = mat("Leaf", "#4f9a3a", 0.6)
    brass = m["brass"]
    parts = [lathe("Jar", [(0.06, 0.0), (0.09, 0.01), (0.1, 0.08), (0.085, 0.17), (0.055, 0.2), (0.055, 0.215)], glass, segs=20)]
    parts.append(lathe("Gravel", [(0.0, 0.012), (0.088, 0.012), (0.094, 0.035)], gravel, segs=16, top=True))
    parts.append(lathe("Charcoal", [(0.094, 0.035), (0.096, 0.045)], charcoal, segs=16, bottom=False, top=True))
    parts.append(lathe("Soil", [(0.096, 0.045), (0.098, 0.07)], soil, segs=16, bottom=False, top=True))
    parts.append(blob("Ball", (0.18, 0.02, 0.035), (0.04, 0.04, 0.035), soil, 7, 4))
    for k in range(5):
        a = 2 * math.pi * k / 5
        parts.append(leaf("Frond", (0.18, 0.02, 0.06), a, 0.09, 0.025, lambda u: max(0.05, math.sin(math.pi * u)), [fern],
                          pitch=0.9, droop=0.8, nu=4, nv=2))
    parts.append(tube("Tweezers", [(-0.16, -0.06, 0.005), (-0.05, -0.1, 0.008)], 0.004, 0.002, brass, sides=4))
    parts.append(tube("Tweezers", [(-0.16, -0.05, 0.005), (-0.05, -0.085, 0.008)], 0.004, 0.002, brass, sides=4))
    parts.append(blob("MossScoop", (-0.12, 0.08, 0.02), (0.05, 0.04, 0.02), moss, 7, 3))
    return [join(parts, "WipTerrarium")]


def build_wip_cuttings(m):
    """Cuttings rooting on the propagation bar (origin at the base centre):
    three little glass bottles of water, each with a cutting and pale new
    roots, and a pair of copper snips. 0.4 m wide."""
    glass = mat("Glass", "#d9f0f2", 0.05, alpha=0.3)
    water = mat("Water", "#9fd6e0", 0.05, alpha=0.5)
    stem = mat("Stem", "#5f8a3a", 0.6)
    leaf_m = mat("Leaf", "#3f8a38", 0.55)
    root = mat("Root", "#efe4c8", 0.8)
    copper = mat("HammeredCopper", "#b8693e", 0.32, 0.95)
    parts = []
    for i, x in enumerate((-0.12, 0.0, 0.12)):
        parts.append(lathe("Bottle", [(0.0, 0.0), (0.035, 0.0), (0.038, 0.06), (0.018, 0.1), (0.014, 0.13)], glass, segs=12, bottom=False, at=(x, 0, 0)))
        parts.append(lathe("Water", [(0.0, 0.004), (0.033, 0.004), (0.034, 0.05)], water, segs=10, bottom=False, top=True, at=(x, 0, 0)))
        for k in range(3):
            parts.append(tube("Root", [(x, 0, 0.06), (x + (k - 1) * 0.012, 0.004, 0.035), (x + (k - 1) * 0.018, 0.0, 0.012)], 0.0025, 0.0012, root, sides=3))
        top = (x + 0.02 * (i - 1), -0.01, 0.24 + 0.02 * i)
        parts.append(tube("Stem", bezier((x, 0, 0.06), (x, 0, 0.16), top, 3), 0.004, 0.003, stem, sides=4))
        for k in range(2 + i % 2):
            parts.append(leaf("Leaf", top, 2.0 * k + i, 0.08, 0.055, lambda u: max(0.05, math.sin(math.pi * u) ** 0.7), [leaf_m],
                              pitch=0.4, droop=0.5, fold=0.3, nu=4, nv=2))
    parts.append(tube("Snips", [(0.2, -0.08, 0.006), (0.12, -0.1, 0.006)], 0.005, 0.003, copper, sides=4))
    parts.append(tube("Snips", [(0.2, -0.07, 0.006), (0.12, -0.05, 0.006)], 0.005, 0.003, copper, sides=4))
    return [join(parts, "WipCuttings")]


def build_wip_repotting(m):
    """A repotting under way on the potting bench (origin at the base
    centre): a terracotta pot half filled, a monstera out of its old pot
    with its root ball, a heap of fresh soil and a trowel stuck in it.
    0.5 m wide."""
    terracotta = mat("Terracotta", "#b9643c", 0.8)
    soil = mat("Soil", "#4a3424", 1.0)
    root = mat("Root", "#d8c8a4", 0.8)
    leaf_m = mat("Leaf", "#2f7a34", 0.5)
    stem = mat("Stem", "#4f7a34", 0.6)
    brass = m["brass"]
    oak = mat("Oak", "#8a5a34", 0.55)
    parts = [lathe("Pot", [(0.07, 0.0), (0.1, 0.01), (0.12, 0.15), (0.13, 0.16), (0.13, 0.18), (0.118, 0.18), (0.11, 0.06)], terracotta, segs=20)]
    parts.append(lathe("PotSoil", [(0.0, 0.09), (0.112, 0.09)], soil, segs=14, bottom=False))
    parts.append(blob("Heap", (-0.2, 0.02, 0.0), (0.12, 0.1, 0.07), soil, 9, 4))
    parts.append(tube("Trowel", [(-0.2, 0.02, 0.03), (-0.17, 0.05, 0.18)], 0.008, 0.008, brass, sides=5))
    parts.append(tube("Handle", [(-0.17, 0.05, 0.18), (-0.155, 0.065, 0.26)], 0.013, 0.012, oak, sides=6, cap=True))
    parts.append(blob("RootBall", (0.21, -0.05, 0.06), (0.07, 0.07, 0.06), soil, 8, 5))
    for k in range(6):
        a = 2 * math.pi * k / 6
        parts.append(tube("Root", [(0.21 + math.cos(a) * 0.06, -0.05 + math.sin(a) * 0.06, 0.04),
                                   (0.21 + math.cos(a) * 0.09, -0.05 + math.sin(a) * 0.09, 0.005)], 0.004, 0.002, root, sides=3))
    for k in range(3):
        a = 1.8 * k
        top = (0.21 + math.cos(a) * 0.12, -0.05 + math.sin(a) * 0.12, 0.3 + 0.04 * k)
        parts.append(tube("Stem", bezier((0.21, -0.05, 0.1), (0.21, -0.05, 0.22), top, 3), 0.006, 0.004, stem, sides=4))
        parts.append(leaf("Leaf", top, a, 0.16, 0.13, lambda u: max(0.05, math.sin(math.pi * u) ** 0.6), [leaf_m],
                          pitch=0.3, droop=0.5, fold=0.2, nu=5, nv=3))
    return [join(parts, "WipRepotting")]


def build_wip_macrame(m):
    """A macrame hanger being knotted on the craft table (origin at the base
    centre): a wooden ring on a little stand with cream cords falling in
    knotted strands, a ball of cord and a pair of scissors. 0.4 m wide."""
    wood = mat("Oak", "#9a6a40", 0.55)
    cord = mat("Cotton", "#efe6d2", 0.9)
    steel = mat("Steel", "#b8b8b0", 0.3, 0.9)
    parts = [polish(box("Base", (0.18, 0.12, 0.02), (0, 0, 0.01), wood), bevel=0.004),
             tube("Post", [(0, 0.03, 0.02), (0, 0.03, 0.36)], 0.008, 0.008, wood, sides=6),
             tube("Arm", [(0, 0.03, 0.36), (0, -0.04, 0.36)], 0.006, 0.006, wood, sides=6),
             ring_tube("Ring", 0.035, 0.005, wood, axis="y", centre=(0, -0.04, 0.32), sides=5, segs=14)]
    for k in range(6):
        x = (k - 2.5) * 0.012
        pts = [(x * 0.5, -0.04, 0.29), (x * 1.4, -0.04, 0.2), (x * 1.6, -0.042, 0.1), (x * 1.2, -0.04, 0.04)]
        parts.append(tube("Cord", pts, 0.0025, 0.002, cord, sides=3))
    for z in (0.22, 0.13):
        parts.append(blob("Knot", (0, -0.04, z), (0.022, 0.006, 0.008), cord, 6, 3))
    parts.append(blob("CordBall", (0.13, 0.02, 0.035), (0.035, 0.035, 0.035), cord, 8, 5))
    parts.append(tube("Blade", [(-0.14, -0.04, 0.005), (-0.06, -0.06, 0.005)], 0.004, 0.002, steel, sides=4))
    parts.append(ring_tube("Grip", 0.012, 0.003, steel, axis="z", centre=(-0.155, -0.035, 0.005), sides=4, segs=8))
    return [join(parts, "WipMacrame")]


def build_glow_butterfly(m):
    """A glowing butterfly spirit: a slender dark body and four wide wings
    of luminous turquoise with gold spots. Origin at the body's centre,
    about 9 cm wide (Godot flaps "WingL"/"WingR" about their base and flies
    it from plant to plant)."""
    body = mat("ButterflyBody", "#2a2630", 0.5)
    wing = mat("ButterflyWing", "#8ff0e0", 0.2, emit="#5fe8d0", strength=1.6, alpha=0.75)
    gold = mat("ButterflyGold", "#ffd36a", 0.3, emit="#ffc040", strength=2.5)
    out = [join([blob("Body", (0, 0, 0), (0.005, 0.024, 0.005), body, 6, 4),
                 tube("Antenna", [(0.0, -0.022, 0.003), (-0.008, -0.034, 0.012)], 0.0007, 0.0005, body, sides=3),
                 tube("Antenna", [(0.0, -0.022, 0.003), (0.008, -0.034, 0.012)], 0.0007, 0.0005, body, sides=3)], "Body")]
    for side, name in ((-1, "WingL"), (1, "WingR")):
        w = []
        for k, (length, width, yaw) in enumerate(((0.045, 0.03, 0.35), (0.032, 0.022, -0.45))):
            w.append(leaf("Wing", (side * 0.004, -0.004 + k * 0.008, 0.0), (0 if side > 0 else math.pi) + side * yaw, length, width,
                          lambda u: max(0.08, math.sin(math.pi * u) ** 0.5), [wing], pitch=0.05, droop=0.0, fold=0.0, nu=5, nv=2))
        w.append(blob("Spot", (side * 0.03, -0.012, 0.002), (0.006, 0.006, 0.001), gold, 5, 3))
        out.append(join(w, name))
    return out


BUILDERS = {
    "monstera": ("plants", build_monstera),
    "ficus_lyrata": ("plants", build_ficus),
    "pothos": ("plants", build_pothos),
    "calathea": ("plants", build_calathea),
    "sansevieria": ("plants", build_sansevieria),
    "macrame": ("plants", build_macrame),
    "glow_calathea": ("plants", lambda m: build_calathea(m, glow=True)),
    "floating_fern": ("plants", build_floating_fern),
    "spark_bud": ("plants", build_spark_bud),
    "urban_shelf": ("furniture", build_urban_shelf),
    "potting_table": ("furniture", build_potting_table),
    "wind_chime": ("furniture", build_wind_chime),
    "fairy_lights": ("furniture", build_fairy_lights),
    "glass_lantern": ("furniture", build_glass_lantern),
    "propagation_vase": ("props", build_propagation_vase),
    "leaf_spirit": ("creatures", build_leaf_spirit),
    "pot_charms": ("props", build_pot_charms),
    "star_fern": ("plants", build_star_fern),
    "infusion_station": ("props", build_infusion_station),
    "terrarium_kit": ("props", build_terrarium_kit),
    "chalkboard": ("props", build_chalkboard),
    "record_player": ("furniture", build_record_player),
    "soil_bags": ("props", build_soil_bags),
    "brass_mirror": ("furniture", build_brass_mirror),
    "ivy_garland": ("furniture", build_ivy_garland),
    "dwarf_olive": ("plants", build_dwarf_olive),
    "enchanted_citrus": ("plants", build_enchanted_citrus),
    "star_cactus": ("plants", build_star_cactus),
    "moon_lavender": ("plants", build_moon_lavender),
    "balcony_awning": ("props", build_balcony_awning),
    "polaroid_camera": ("props", build_polaroid_camera),
    "cork_board": ("furniture", build_cork_board),
    "seed_packets": ("props", build_seed_packets),
    "hand_chime": ("furniture", build_hand_chime),
    "rare_bloom": ("props", build_rare_bloom),
    "polaroid_photo": ("props", build_polaroid_photo),
    "workbench_top": ("props", build_workbench_top),
    "placement_ghost": ("props", build_placement_ghost),
    "monstera_0": ("plants/stages", build_monstera_0),
    "monstera_1": ("plants/stages", build_monstera_1),
    "monstera_2": ("plants/stages", build_monstera_2),
    "star_fern_0": ("plants/stages", build_star_fern_0),
    "star_fern_1": ("plants/stages", build_star_fern_1),
    "star_fern_2": ("plants/stages", build_star_fern_2),
    "crystal_tree_0": ("plants/stages", build_crystal_tree_0),
    "crystal_tree_1": ("plants/stages", build_crystal_tree_1),
    "crystal_tree_2": ("plants/stages", build_crystal_tree_2),
    "giant_terrarium": ("furniture", build_giant_terrarium),
    "micro_plants": ("props", build_micro_plants),
    "firefly_spirit": ("props", build_firefly_spirit),
    "runic_watering_can": ("props", build_runic_watering_can),
    "mother_tree": ("furniture", build_mother_tree),
    "terrarium_station": ("furniture", build_terrarium_station),
    "desk": ("furniture", build_desk),
    "shelf": ("furniture", build_shelf),
    "astrolabe": ("furniture", build_astrolabe),
    "moon_dial": ("furniture", build_moon_dial),
    "moon_orb": ("props", build_moon_orb),
    "copper_alembic": ("furniture", build_copper_alembic),
    "water_cascade": ("furniture", build_water_cascade),
    "crystal_bellflower": ("plants", build_crystal_bellflower),
    "flute_bamboo": ("plants", build_flute_bamboo),
    "harp_flower": ("plants", build_harp_flower),
    "bonsai_studio": ("furniture", build_bonsai_studio),
    "bonsai_studio_bloom": ("furniture", lambda m: build_bonsai_studio(m, bloom=True)),
    "butterfly_lantern": ("furniture", build_butterfly_lantern),
    "moon_moths": ("props", build_moon_moths),
    "dandelion_seeds": ("props", build_dandelion_seeds),
    "director_office": ("furniture", build_director_office),
    "propagation_bar": ("furniture", build_propagation_bar),
    "hybrid_greenhouse": ("furniture", build_hybrid_greenhouse),
    "botanical_cat": ("creatures", build_botanical_cat),
    "cat_basket": ("furniture", build_cat_basket),
    "tea_cart": ("furniture", build_tea_cart),
    "vine_trellis": ("furniture", build_vine_trellis),
    "moon_fountain": ("furniture", build_moon_fountain),
    "town_board": ("furniture", build_town_board),
    "delivery_crate": ("furniture", build_delivery_crate),
    "seasonal_decor": ("props", build_seasonal_decor),
    "artisan_potting_bench": ("furniture", build_artisan_potting_bench),
    "canopy_shelf": ("furniture", build_canopy_shelf),
    "hanging_hearts": ("furniture", build_hanging_hearts),
    "hanging_boston_fern": ("furniture", build_hanging_boston_fern),
    "hanging_ivy": ("furniture", build_hanging_ivy),
    "craft_table": ("furniture", build_craft_table),
    "field_guide_lectern": ("furniture", build_field_guide_lectern),
    "rattan_pendant": ("furniture", build_rattan_pendant),
    "amber_lantern": ("furniture", build_amber_lantern),
    "shelf_fairy_lights": ("furniture", build_shelf_fairy_lights),
    "prestige_terrarium": ("furniture", build_prestige_terrarium),
    "honor_plaques": ("furniture", build_honor_plaques),
    "spell_lectern": ("furniture", build_spell_lectern),
    "enchant_altar": ("furniture", build_enchant_altar),
    "elixir_growth": ("props", build_elixir_growth),
    "elixir_harmony": ("props", build_elixir_harmony),
    "elixir_stars": ("props", build_elixir_stars),
    "winged_firefly_spirit": ("props", build_winged_firefly_spirit),
    "resonance_geode_amethyst": ("furniture", build_resonance_geode_amethyst),
    "resonance_geode_citrine": ("furniture", build_resonance_geode_citrine),
    "resonance_geode_emerald": ("furniture", build_resonance_geode_emerald),
    "botanical_pond": ("furniture", build_botanical_pond),
    "pond_bench": ("furniture", build_pond_bench),
    "pole_sign": ("props", build_pole_sign),
    "wip_terrarium": ("props", build_wip_terrarium),
    "wip_cuttings": ("props", build_wip_cuttings),
    "wip_repotting": ("props", build_wip_repotting),
    "wip_macrame": ("props", build_wip_macrame),
    "glow_butterfly": ("props", build_glow_butterfly),
}


## The Intel UHD budget for a complex prop (pipeline rule).
MAX_TRIANGLES = 6000


def cap_triangles(limit):
    """Brings an asset under the triangle budget: a Collapse decimate on its
    meshes, the heaviest first, keeping silhouettes and materials."""
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    count = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
    total = sum(count(o) for o in meshes)
    if total <= limit:
        return
    excess = total - limit
    for o in sorted(meshes, key=count, reverse=True):
        if excess <= 0:
            break
        n = count(o)
        if n < 400:
            continue
        ratio = max(0.25, (n - excess) / n)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        d = o.modifiers.new("Budget", "DECIMATE")
        d.decimate_type = "COLLAPSE"
        d.ratio = ratio
        bpy.ops.object.modifier_apply(modifier=d.name)
        excess -= n - count(o)


## The anti-freeze rule: no single object above this many triangles.
## The big shop's new pieces stay under 3,000 triangles each.
XL_PROPS = ("botanical_pond", "pond_bench", "pole_sign", "wip_terrarium", "wip_cuttings", "wip_repotting", "wip_macrame", "glow_butterfly")
MAX_OBJECT_TRIANGLES = 3000


def cap_per_object(limit):
    """Brings every mesh object under `limit` triangles (Collapse decimate)."""
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        n = sum(len(p.vertices) - 2 for p in o.data.polygons)
        if n <= limit:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        d = o.modifiers.new("ObjectBudget", "DECIMATE")
        d.decimate_type = "COLLAPSE"
        d.ratio = limit / n
        bpy.ops.object.modifier_apply(modifier=d.name)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    wanted = list(BUILDERS) if "all" in args else args
    for asset_id in [w for w in wanted if not w.startswith("--")]:
        folder, builder = BUILDERS[asset_id]
        # Assets made of several objects, each under the per-object budget.
        total_cap = 2900 if asset_id in XL_PROPS else 9000 if asset_id.startswith("bonsai_studio") or asset_id in ("vine_trellis", "artisan_potting_bench", "canopy_shelf", "craft_table") else MAX_TRIANGLES
        new_scene()
        builder(M())
        cap_triangles(total_cap)
        cap_per_object(MAX_OBJECT_TRIANGLES)
        export(asset_id, folder)
        if "--no-icon" not in args:
            icon(asset_id)


if __name__ == "__main__":
    main()
