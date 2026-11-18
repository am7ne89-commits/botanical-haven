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
from mathutils import Matrix, Vector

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
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    wanted = list(BUILDERS) if "all" in args else args
    for asset_id in wanted:
        folder, builder = BUILDERS[asset_id]
        new_scene()
        builder(M())
        export(asset_id, folder)
        if "--no-icon" not in args:
            icon(asset_id)


if __name__ == "__main__":
    main()
