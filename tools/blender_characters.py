"""Builds Botanical Haven's three hand-made characters in Blender and exports
each one as a rigged, animated .glb into assets/models/ (the scene is
cleared before each). Run from the project root:

    blender --background --factory-startup --python tools/blender_characters.py

  char_player_witch  the apothecary: chibi-cozy proportions (head 1/3.5 of the
                     body), auburn layered hair, crooked witch hat with a
                     brass buckle and a lavender sprig, plum dress, layered
                     herbalist apron with a pocket of herbs
  char_bernard       the manager: older, round glasses, grey side hair and a
                     moustache, navy waistcoat over a cream shirt, bow tie
  char_ines          the seller: dark ponytail, teal headband with a flower,
                     sage blouse, mustard skirt, little waist apron

Every character:
  - one smooth mesh ("Body": subdivided head, bevelled clothes) on a small
    rig (Root, Hips, Spine, Head, Arm.L/R, Leg.L/R) with three looping
    actions: Idle, Walk, Sit;
  - a stylized face: glossy dark eyes with white catchlights, eyelids and
    lash lines, expressive brows, blush, a small mouth;
  - three shape keys for Godot (blend shapes): Happy, Surprised, Sad_Sick
    (brows, eyelids, eyes, mouth and blush move);
  - materials named for the game: "Skin", "Eye", "Catchlight", "Outfit"
    (the part the staff outfits recolour), "Hair", "Brass"...

Coordinates: Z up, the character faces -Y (Godot's +Z), feet on Z = 0,
about 1.42 m tall without the hat.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = os.path.join(os.getcwd(), "assets", "models")

HEAD_C = Vector((0.0, 0.0, 1.02))
RX, RY, RZ = 0.215, 0.2, 0.2

PARTS = []
FEAT = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PARTS.clear()
    FEAT.clear()


def to_linear(color):
    """The colours here are picked as on screen (sRGB); Blender wants linear."""
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in color)


def mat(name, color, rough=0.6, metal=0.0, emission=None, strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    color = to_linear(color)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emission is not None:
        key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


# ------------------------------------------------------------ primitives ----

def _link(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    return obj


def ellipsoid(name, loc, size, segments=20, rings=12, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.context.view_layer.update()
    return obj


def oriented(name, center, ax_x, ax_y, ax_z, size, segments=12, rings=8):
    """An ellipsoid with its own axes (ax_* unit vectors, size = half sizes)."""
    obj = ellipsoid(name, (0, 0, 0), (1, 1, 1), segments, rings)
    basis = Matrix((ax_x, ax_y, ax_z)).transposed().to_4x4()
    obj.matrix_world = Matrix.Translation(center) @ basis @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    return obj


def lathe(name, profile, segments=24, loc=(0, 0, 0), rot=(0, 0, 0), caps=True, closed=False):
    """A surface of revolution around Z from [(radius, z), ...]."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((max(r, 0.002) * math.cos(2 * math.pi * i / segments),
                                    max(r, 0.002) * math.sin(2 * math.pi * i / segments), z)) for i in range(segments)])
    pairs = list(zip(rings, rings[1:]))
    if closed:
        pairs.append((rings[-1], rings[0]))
    for a, b in pairs:
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if caps and not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _link(name, bm)
    obj.location = loc
    obj.rotation_euler = rot
    return obj


def panel(name, z0, z1, center_angle, half_angle, radius, rows=6, cols=10):
    """A sheet wrapped around Z (aprons): radius(z) gives its distance."""
    bm = bmesh.new()
    grid = []
    for i in range(rows + 1):
        z = z0 + (z1 - z0) * i / rows
        r = radius(z)
        grid.append([bm.verts.new((r * math.cos(center_angle - half_angle + 2 * half_angle * j / cols),
                                   r * math.sin(center_angle - half_angle + 2 * half_angle * j / cols), z))
                     for j in range(cols + 1)])
    for i in range(rows):
        for j in range(cols):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    return _link(name, bm)


def profile_radius(profile):
    """radius(z) read off a lathe profile (linear between its points)."""
    points = sorted(((z, r) for r, z in profile))

    def radius(z):
        if z <= points[0][0]:
            return points[0][1]
        for (za, ra), (zb, rb) in zip(points, points[1:]):
            if za <= z <= zb:
                return ra + (rb - ra) * (z - za) / max(zb - za, 1e-6)
        return points[-1][1]
    return radius


def strand(name, center, direction, normal, length, width, thick):
    """A hair lock: a flattened lozenge lying along `direction` on a surface."""
    d = Vector(direction).normalized()
    n = Vector(normal)
    n = (n - n.dot(d) * d).normalized()
    x = d.cross(n).normalized()
    return oriented(name, Vector(center), x, d, n, (width * 0.5, length * 0.5, thick * 0.5), 12, 8)


def part(obj, material, bone, feat=None, subsurf=0, bevel=0.0, solid=0.0, smooth=True):
    """Bakes an object (transforms, modifiers), gives it a material and binds it
    whole to a bone; `feat` tags it as a face feature for the shape keys."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if solid:
        m = obj.modifiers.new("Solid", "SOLIDIFY")
        m.thickness = solid
    if bevel:
        m = obj.modifiers.new("Bevel", "BEVEL")
        m.width = bevel
        m.segments = 2
        m.limit_method = "ANGLE"
    if subsurf:
        m = obj.modifiers.new("Subdiv", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    obj.data.materials.clear()
    obj.data.materials.append(material)
    if smooth:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_flat()
    every = list(range(len(obj.data.vertices)))
    obj.vertex_groups.new(name=bone).add(every, 1.0, "REPLACE")
    if feat:
        obj.vertex_groups.new(name=feat).add(every, 1.0, "REPLACE")
    PARTS.append(obj)
    return obj


# ------------------------------------------------------------------ head ----

def head_point(x, dz, out=0.0):
    """Point on the head's front at (x, dz) from the head centre, pushed `out`
    along the normal; returns (point, normal)."""
    y = -RY * math.sqrt(max(0.0, 1.0 - (x / RX) ** 2 - (dz / RZ) ** 2))
    n = Vector((x / RX ** 2, y / RY ** 2, dz / RZ ** 2)).normalized()
    return HEAD_C + Vector((x, y, dz)) + n * out, n


def head_dir(azimuth, elevation, out=0.0):
    """Point on the head from angles (degrees; azimuth 0 = front, 90 = the
    character's left (+X)); returns (point, normal)."""
    a, e = math.radians(azimuth), math.radians(elevation)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    t = 1.0 / math.sqrt((d.x / RX) ** 2 + (d.y / RY) ** 2 + (d.z / RZ) ** 2)
    p = d * t
    n = Vector((p.x / RX ** 2, p.y / RY ** 2, p.z / RZ ** 2)).normalized()
    return HEAD_C + p + n * out, n


def face_frame(n, tilt=0.0):
    ax_x = Vector((0, 0, 1)).cross(n).normalized()
    ax_z = n.cross(ax_x).normalized()
    if tilt:
        c, s = math.cos(tilt), math.sin(tilt)
        ax_x, ax_z = ax_x * c + ax_z * s, ax_z * c - ax_x * s
    return ax_x, ax_z


def feature(name, material, x, dz, size, out, group=None, tilt=0.0, register=True, offset=(0.0, 0.0), segments=12, rings=8):
    """A face feature lying on the head: size = (across, depth, height) half sizes."""
    p, n = head_point(x, dz, 0.0)
    ax_x, ax_z = face_frame(n, tilt)
    center = p + n * out + ax_x * offset[0] + ax_z * offset[1]
    obj = oriented(name, center, ax_x, -n, ax_z, size, segments, rings)
    if group and register and group not in FEAT:
        FEAT[group] = (center.copy(), ax_x, ax_z, size[0], size[2])
    return part(obj, material, "Head", feat=group)


def build_head(c):
    skin = mat("Skin", c["skin"], 0.55)
    head = ellipsoid("Head", HEAD_C, (RX, RY, RZ), 40, 24)
    part(head, skin, "Head")
    for side in (-1, 1):
        ear = ellipsoid("Ear", (side * 0.205, 0.01, 1.0), (0.03, 0.022, 0.042), 12, 8)
        part(ear, skin, "Head")
    nose = ellipsoid("Nose", head_point(0, -0.058, 0.0)[0], (0.017, 0.014, 0.013), 12, 8)
    part(nose, skin, "Head")
    neck = lathe("Neck", [(0.04, 0.76), (0.042, 0.84), (0.05, 0.88)], 16, caps=False)
    part(neck, skin, "Head")


def build_face(c):
    eye = mat("Eye", c["eye"], 0.12)
    catch = mat("Catchlight", (1, 1, 1), 0.2, emission=(1, 1, 1), strength=1.2)
    skin = mat("Skin", c["skin"])
    lash = mat("Lash", (0.12, 0.07, 0.07), 0.6)
    brow_mat = mat("Brow", c["brow"], 0.7)
    blush = mat("Blush", (0.98, 0.56, 0.56), 0.6)
    mouth = mat("Mouth", (0.56, 0.2, 0.24), 0.4)
    ex, ez = 0.072, -0.025
    ew, eh = c.get("eye_w", 0.03), c.get("eye_h", 0.042)
    for side, tag in ((1, "L"), (-1, "R")):
        x = side * ex
        feature("Eye" + tag, eye, x, ez, (ew, 0.018, eh), -0.004, "F_Eye" + tag, segments=20, rings=12)
        # Catchlights: a big one up toward the light, a small one below.
        feature("Catch" + tag, catch, x, ez, (0.0095, 0.004, 0.0105), 0.010, "F_Eye" + tag, offset=(-0.011, 0.016))
        feature("Catch2" + tag, catch, x, ez, (0.0045, 0.003, 0.0045), 0.010, "F_Eye" + tag, offset=(0.010, -0.017))
        lid_dz = ez + eh - 0.005 + 0.022
        feature("Lid" + tag, skin, x, lid_dz, (ew + 0.01, 0.011, 0.022), -0.001, "F_Lid" + tag)
        feature("Lash" + tag, lash, x, ez + eh - 0.006, (ew + 0.006, 0.006, c.get("lash", 0.005)), 0.013, "F_Lid" + tag,
                tilt=side * 0.12, register=False)
        feature("Brow" + tag, brow_mat, side * 0.08, 0.072, (0.036, 0.008, c.get("brow_h", 0.008)), 0.004, "F_Brow" + tag,
                tilt=-side * 0.14)
        feature("Blush" + tag, blush, side * 0.118, -0.072, (0.034, 0.010, 0.018), -0.004, "F_Blush" + tag)
    feature("Mouth", mouth, 0.0, c.get("mouth_dz", -0.1), (0.03, 0.008, 0.0075), 0.0, "F_Mouth")


def hair_cap(c, keep):
    """A hair shell around the skull; keep(v) decides which vertices stay."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0, location=(0, 0.012, 1.036))
    obj = bpy.context.active_object
    obj.name = "HairCap"
    obj.scale = (RX * 1.08, RY * 1.09, RZ * 1.11)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    return part(obj, mat("Hair", c["hair"], 0.5), "Head", solid=0.012)


def lock(name, azimuth, elevation, length, width, thick, material, out=0.024, sweep=0.0, hang=None):
    """A hair strand on the head at (azimuth, elevation), lying down the
    surface (sweep turns it sideways); `hang` drops it straight down instead."""
    p, n = head_dir(azimuth, elevation, out)
    down = Vector((0, 0, -1)) if hang is None else Vector(hang)
    tangent = (down - down.dot(n) * n)
    if tangent.length < 1e-4:
        tangent = Vector((0, -1, 0))
    tangent.normalize()
    side = n.cross(tangent).normalized()
    direction = (tangent + side * sweep).normalized()
    center = p + direction * length * 0.42
    return part(strand(name, center, direction, n, length, width, thick), material, "Head")


# ------------------------------------------------------------------ body ----

def build_arms(c, sleeve_mat, sleeve_profile, cuff_mat=None, bare_forearm=False):
    skin = mat("Skin", c["skin"])
    for side, tag in ((1, "L"), (-1, "R")):
        shoulder = (side * 0.13, 0.0, 0.75)
        rot = (-0.12, -side * 0.2, 0.0)
        sleeve = lathe("Sleeve" + tag, sleeve_profile, 20, shoulder, rot)
        part(sleeve, sleeve_mat, "Arm." + tag)
        bottom = sleeve_profile[-1][1]
        if bare_forearm:
            fore = lathe("Forearm" + tag, [(0.034, bottom + 0.01), (0.031, -0.24), (0.028, -0.26)], 16, shoulder, rot)
            part(fore, skin, "Arm." + tag)
            bottom = -0.25
        if cuff_mat:
            cuff = lathe("Cuff" + tag, [(sleeve_profile[-1][0] + 0.004, bottom + 0.012), (sleeve_profile[-1][0] + 0.006, bottom - 0.004),
                                        (sleeve_profile[-1][0] - 0.01, bottom - 0.006)], 20, shoulder, rot, caps=False)
            part(cuff, cuff_mat, "Arm." + tag, solid=0.004)
        local = Matrix.Translation(shoulder) @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
        hand = ellipsoid("Hand" + tag, local @ Vector((0, -0.004, min(bottom, -0.25) - 0.035)), (0.036, 0.032, 0.042), 14, 10)
        part(hand, skin, "Arm." + tag)


def build_legs(c, trouser_mat, shoe_mat, leg_top=0.44, x=0.066, trouser_r=0.058):
    for side, tag in ((1, "L"), (-1, "R")):
        leg = lathe("Leg" + tag, [(trouser_r, leg_top), (trouser_r * 0.95, 0.24), (trouser_r * 0.86, 0.08), (trouser_r * 0.8, 0.07)], 16,
                    (side * x, 0, 0))
        part(leg, trouser_mat, "Leg." + tag)
        shoe = ellipsoid("Shoe" + tag, (side * x, -0.026, 0.04), (0.05, 0.08, 0.042), 16, 10)
        part(shoe, shoe_mat, "Leg." + tag)


def herbs(origin, count=3):
    """A little bunch of herbs and a lavender sprig poking up."""
    green = mat("Herb", (0.33, 0.55, 0.28), 0.7)
    lavender = mat("Lavender", (0.62, 0.48, 0.85), 0.6)
    o = Vector(origin)
    for i in range(count):
        a = (i - (count - 1) / 2) * 0.35
        d = Vector((math.sin(a) * 0.5, -0.15, 1.0)).normalized()
        part(strand("Herb", o + d * 0.04, d, Vector((0, -1, 0)), 0.07, 0.022, 0.008), green, "Spine")
    d = Vector((0.25, -0.1, 1.0)).normalized()
    part(strand("Sprig", o + d * 0.06 + Vector((0.01, 0, 0)), d, Vector((0, -1, 0)), 0.06, 0.014, 0.012), lavender, "Spine")


# ------------------------------------------------------------- characters ----

def build_witch():
    c = {"skin": (0.94, 0.77, 0.66), "eye": (0.10, 0.06, 0.08), "brow": (0.36, 0.14, 0.1),
         "hair": (0.46, 0.18, 0.12), "lash": 0.006}
    build_head(c)
    build_face(c)
    hair = mat("Hair", c["hair"], 0.5)
    hair2 = mat("Hair2", (0.58, 0.25, 0.15), 0.5)
    hair_cap(c, lambda v: not ((v.y < -0.05 and v.z < 1.12) or v.z < 0.9))
    # Layered bangs swept to one side, side locks, and long hair down the back.
    for i, az in enumerate((-48, -30, -12, 6, 24, 42)):
        lock("Bang", az, 40 - abs(az) * 0.1, 0.11, 0.05, 0.022, hair if i % 2 else hair2, sweep=0.35)
    for side in (-1, 1):
        lock("SideLock", side * 78, 0, 0.17, 0.05, 0.024, hair2, out=0.022)
        lock("SideLock2", side * 95, -5, 0.15, 0.05, 0.024, hair, out=0.02)
    # Long hair: one soft curtain down the back, with a few locks over it.
    curtain = panel("HairCurtain", 0.7, 1.1, math.pi / 2, math.radians(78),
                    lambda z: 0.205 + 0.03 * max(0.0, 1.0 - (z - 0.7) / 0.4) ** 2, 8, 14)
    bm = bmesh.new()
    bm.from_mesh(curtain.data)
    for v in bm.verts:
        # A wavy hem.
        a = math.atan2(v.co.y, v.co.x)
        if v.co.z < 0.71:
            v.co.z += 0.025 * math.sin(a * 9.0)
    bm.to_mesh(curtain.data)
    bm.free()
    part(curtain, hair, "Head", solid=0.03, subsurf=1)
    for i, az in enumerate(range(125, 240, 28)):
        lock("BackHair", az, 15, 0.2, 0.07, 0.03, hair2, out=0.03)

    # The crooked hat: brim, a bent cone, a band with a brass buckle and a sprig.
    hat = mat("Hat", (0.28, 0.17, 0.36), 0.75)
    band = mat("HatBand", (0.52, 0.28, 0.22), 0.6)
    brass = mat("Brass", (0.85, 0.62, 0.26), 0.3, 0.9)
    hat_m = Matrix.Translation((0.0, 0.03, 1.19)) @ Matrix.Rotation(0.2, 4, "Y") @ Matrix.Rotation(0.14, 4, "X")
    brim = lathe("Brim", [(0.19, 0.016), (0.29, 0.008), (0.345, 0.024), (0.352, 0.012), (0.29, -0.006), (0.19, 0.0)], 40, closed=True)
    brim.matrix_world = hat_m
    part(brim, hat, "Head")
    bm = bmesh.new()
    rings = []
    seg, count = 24, 18
    for i in range(count):
        t = i / (count - 1)
        h = 0.46 * t - 0.12 * max(0.0, t - 0.62) ** 1.4
        r = 0.205 * (1 - t) ** 1.15 + 0.008
        cx, cy = 0.05 * t ** 3, 0.13 * t ** 2.3
        twist = 0.3 * t
        rings.append([bm.verts.new((cx + r * math.cos(2 * math.pi * k / seg + twist), cy + r * math.sin(2 * math.pi * k / seg + twist), h))
                      for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    cone = _link("HatCone", bm)
    cone.matrix_world = hat_m
    part(cone, hat, "Head")
    hat_band = lathe("HatBand", [(0.207, 0.01), (0.212, 0.014), (0.192, 0.062), (0.186, 0.064)], 32, caps=False)
    hat_band.matrix_world = hat_m
    part(hat_band, band, "Head", solid=0.006)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.03, minor_radius=0.0065, major_segments=4, minor_segments=6,
                                     rotation=(math.pi / 2, math.pi / 4, 0), location=(0, -0.207, 0.037))
    buckle = bpy.context.active_object
    buckle.matrix_world = hat_m @ buckle.matrix_world
    part(buckle, brass, "Head", bevel=0.002)
    pin = ellipsoid("BucklePin", (0, -0.21, 0.037), (0.004, 0.004, 0.026), 8, 6)
    pin.matrix_world = hat_m @ pin.matrix_world
    part(pin, brass, "Head")
    lavender = mat("Lavender", (0.62, 0.48, 0.85), 0.6)
    for k in range(3):
        sprig = strand("HatSprig", (0.16 + k * 0.012, -0.12 + k * 0.02, 0.09 + k * 0.012), (0.3, 0.1 + k * 0.1, 1.0), (1, -1, 0), 0.09, 0.016, 0.014)
        sprig.matrix_world = hat_m @ sprig.matrix_world
        part(sprig, lavender, "Head")

    # Plum dress, cream petticoat and collar.
    outfit = mat("Outfit", (0.42, 0.24, 0.46), 0.7)
    cream = mat("Lace", (0.96, 0.92, 0.82), 0.8)
    dress_p = [(0.03, 0.81), (0.095, 0.8), (0.124, 0.765), (0.134, 0.68), (0.124, 0.57), (0.13, 0.5),
               (0.17, 0.4), (0.214, 0.28), (0.244, 0.17), (0.252, 0.125), (0.2, 0.118)]
    part(lathe("Dress", dress_p, 32), outfit, "Spine")
    part(lathe("Petticoat", [(0.25, 0.15), (0.266, 0.1), (0.26, 0.086), (0.2, 0.09)], 32), cream, "Spine")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.09, minor_radius=0.02, location=(0, 0, 0.79), major_segments=24, minor_segments=6)
    part(bpy.context.active_object, cream, "Spine")

    # Layered herbalist apron: linen skirt, sage over-apron with a pocket of
    # herbs, a bib with straps, a leather sash and a pouch.
    dress_r = profile_radius(dress_p)
    linen = mat("Apron", (0.9, 0.83, 0.68), 0.85)
    sage = mat("Apron2", (0.5, 0.6, 0.43), 0.8)
    leather = mat("Leather", (0.42, 0.26, 0.16), 0.6)
    front = -math.pi / 2
    part(panel("ApronSkirt", 0.15, 0.52, front, math.radians(56), lambda z: dress_r(z) + 0.008), linen, "Spine", solid=0.006, bevel=0.002)
    part(panel("OverApron", 0.3, 0.52, front, math.radians(42), lambda z: dress_r(z) + 0.017), sage, "Spine", solid=0.006, bevel=0.002)
    part(panel("Pocket", 0.33, 0.42, front + 0.24, math.radians(14), lambda z: dress_r(z) + 0.025, 4, 6), linen, "Spine",
         solid=0.006, bevel=0.002)
    herbs((dress_r(0.4) * math.cos(front + 0.24) + 0.0, dress_r(0.4) * math.sin(front + 0.24) - 0.03, 0.41))
    part(panel("Bib", 0.52, 0.72, front, math.radians(30), lambda z: dress_r(z) + 0.008, 6, 8), linen, "Spine", solid=0.006, bevel=0.002)
    for side in (-1, 1):
        a = front + side * math.radians(26)
        top = Vector((dress_r(0.72) * math.cos(a), dress_r(0.72) * math.sin(a), 0.72))
        part(strand("Strap", top + Vector((side * 0.012, 0.06, 0.05)), (0, 1, 0.25), (side * 0.3, 0, 1), 0.16, 0.026, 0.01),
             linen, "Spine")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.133, minor_radius=0.014, location=(0, 0, 0.515), major_segments=24, minor_segments=6)
    part(bpy.context.active_object, leather, "Spine")
    pouch = ellipsoid("Pouch", (0.13, -0.03, 0.46), (0.03, 0.04, 0.05), 12, 8)
    part(pouch, leather, "Spine", bevel=0.002)
    part(ellipsoid("PouchClasp", (0.155, -0.045, 0.49), (0.008, 0.008, 0.008), 8, 6), brass, "Spine")

    build_arms(c, outfit, [(0.044, 0.0), (0.048, -0.08), (0.06, -0.19), (0.072, -0.245), (0.05, -0.25)], cuff_mat=cream)
    boots = mat("Boots", (0.3, 0.18, 0.12), 0.5)
    for side, tag in ((1, "L"), (-1, "R")):
        part(lathe("Stocking" + tag, [(0.04, 0.42), (0.036, 0.12), (0.034, 0.08)], 12, (side * 0.07, 0, 0)), mat("Stocking", (0.3, 0.24, 0.32)),
             "Leg." + tag)
        part(ellipsoid("Boot" + tag, (side * 0.07, -0.03, 0.046), (0.05, 0.08, 0.046), 16, 10), boots, "Leg." + tag)
    return {"shoulder": 0.13, "leg_x": 0.07}


def build_bernard():
    c = {"skin": (0.9, 0.7, 0.6), "eye": (0.22, 0.28, 0.36), "brow": (0.68, 0.66, 0.64), "hair": (0.72, 0.7, 0.68),
         "eye_w": 0.024, "eye_h": 0.032, "brow_h": 0.012, "lash": 0.004, "mouth_dz": -0.112}
    build_head(c)
    build_face(c)
    hair = mat("Hair", c["hair"], 0.6)
    hair2 = mat("Hair2", (0.6, 0.58, 0.56), 0.6)
    # Balding on top: grey hair round the back and the sides, fluffy tufts.
    hair_cap(c, lambda v: v.z < 1.1 and v.y > -0.06 and v.z > 0.92)
    for side in (-1, 1):
        for k, el in enumerate((15, 0, -12)):
            lock("Tuft", side * (88 + k * 8), el, 0.09, 0.055, 0.035, hair if k % 2 else hair2, out=0.03, sweep=side * 0.2)
    for i, az in enumerate(range(130, 240, 25)):
        lock("BackTuft", az, 5, 0.1, 0.07, 0.035, hair if i % 2 else hair2, out=0.03)
    # Moustache.
    for side in (-1, 1):
        p, n = head_point(side * 0.026, -0.082, 0.012)
        ax_x, ax_z = face_frame(n, -side * 0.35)
        part(oriented("Moustache", p, ax_x, -n, ax_z, (0.03, 0.012, 0.012)), hair, "Head", subsurf=1)
    # Round brass glasses.
    brass = mat("Brass", (0.82, 0.62, 0.3), 0.3, 0.9)
    lens = mat("Lens", (0.85, 0.92, 1.0), 0.05)
    for side in (-1, 1):
        p, n = head_point(side * 0.072, -0.025, 0.024)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.036, minor_radius=0.0042, major_segments=24, minor_segments=6,
                                         location=p, rotation=(math.pi / 2, 0, math.atan2(n.x, -n.y)))
        part(bpy.context.active_object, brass, "Head")
        temple_start = p + Vector((side * 0.034, 0, 0.004))
        temple_end = Vector((side * 0.2, 0.03, 1.01))
        mid = (temple_start + temple_end) * 0.5
        d = temple_end - temple_start
        part(strand("Temple", mid, d, (0, 0, 1), d.length, 0.006, 0.005), brass, "Head")
    p, _n = head_point(0, -0.02, 0.03)
    part(strand("Bridge", p, (1, 0, 0), (0, -1, 0.2), 0.05, 0.007, 0.005), brass, "Head")

    outfit = mat("Outfit", (0.24, 0.3, 0.46), 0.65)
    shirt = mat("Shirt", (0.95, 0.92, 0.84), 0.8)
    torso_p = [(0.03, 0.81), (0.1, 0.8), (0.142, 0.76), (0.162, 0.66), (0.168, 0.56), (0.152, 0.47), (0.124, 0.43), (0.03, 0.425)]
    part(lathe("Waistcoat", torso_p, 32), outfit, "Spine")
    torso_r = profile_radius(torso_p)
    front = -math.pi / 2
    part(panel("ShirtFront", 0.6, 0.79, front, math.radians(13), lambda z: torso_r(z) + 0.004, 6, 6), shirt, "Spine", solid=0.004, bevel=0.0015)
    for k in range(3):
        z = 0.5 + k * 0.045
        part(ellipsoid("Button", (0, -torso_r(z) - 0.008, z), (0.009, 0.006, 0.009), 8, 6), brass, "Spine")
    bow = mat("BowTie", (0.6, 0.16, 0.2), 0.6)
    for side in (-1, 1):
        part(strand("Bow", (side * 0.026, -0.112, 0.785), (side, 0, 0), (0, -1, 0), 0.05, 0.034, 0.016), bow, "Spine", subsurf=1)
        part(strand("Collar", (side * 0.03, -0.09, 0.805), (side * 0.6, -0.4, -0.5), (0, -1, 0.3), 0.05, 0.03, 0.008), shirt, "Spine")
    part(ellipsoid("Knot", (0, -0.116, 0.785), (0.012, 0.01, 0.013), 10, 8), bow, "Spine")
    # A pocket-watch chain across the waistcoat.
    for k in range(7):
        t = k / 6
        x = -0.07 + 0.11 * t
        z = 0.53 - 0.03 * math.sin(math.pi * t)
        part(ellipsoid("Chain", (x, -torso_r(z) - 0.006, z), (0.005, 0.005, 0.005), 6, 4), brass, "Spine")

    build_arms(c, shirt, [(0.046, 0.0), (0.05, -0.1), (0.052, -0.22), (0.05, -0.24)], cuff_mat=shirt)
    build_legs(c, mat("Trousers", (0.4, 0.36, 0.33), 0.75), mat("Shoes", (0.2, 0.13, 0.1), 0.35))
    return {"shoulder": 0.13, "leg_x": 0.066}


def build_ines():
    c = {"skin": (0.86, 0.65, 0.5), "eye": (0.14, 0.08, 0.05), "brow": (0.2, 0.12, 0.08), "hair": (0.2, 0.12, 0.08),
         "eye_w": 0.032, "eye_h": 0.045, "lash": 0.0065}
    build_head(c)
    build_face(c)
    hair = mat("Hair", c["hair"], 0.45)
    hair2 = mat("Hair2", (0.3, 0.18, 0.11), 0.45)
    hair_cap(c, lambda v: not ((v.y < -0.05 and v.z < 1.12) or v.z < 0.94))
    # Side-swept bangs, locks by the ears, and a high ponytail.
    for i, az in enumerate((-40, -22, -4, 14, 34)):
        lock("Bang", az, 42, 0.12, 0.05, 0.022, hair if i % 2 else hair2, sweep=-0.6)
    for side in (-1, 1):
        lock("SideLock", side * 80, -2, 0.15, 0.04, 0.022, hair2, out=0.022)
    part(ellipsoid("PonyTie", (0, 0.205, 1.14), (0.03, 0.026, 0.03), 12, 8), mat("Accent", (0.27, 0.58, 0.58), 0.5), "Head")
    for k, (z, y, w) in enumerate(((1.08, 0.25, 0.075), (0.98, 0.27, 0.07), (0.89, 0.26, 0.05))):
        part(strand("Ponytail", (0, y, z), (0, 0.15 - k * 0.12, -1), (0, 1, 0.2), 0.14, w, 0.045), hair if k % 2 else hair2, "Head")
    # Teal headband over the top of the head, with a little flower.
    accent = mat("Accent", (0.27, 0.58, 0.58), 0.5)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.235, minor_radius=0.013, major_segments=40, minor_segments=8,
                                     location=(0, -0.03, 1.03), rotation=(math.pi / 2, 0, 0))
    band = bpy.context.active_object
    band.scale = (1.02, 1.0, 1.0)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(band.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 1.0], context="VERTS")
    bm.to_mesh(band.data)
    bm.free()
    pivot = Vector((0, 0, 1.03))
    band.matrix_world = Matrix.Translation(pivot) @ Matrix.Rotation(-0.3, 4, "X") @ Matrix.Translation(-pivot)
    part(band, accent, "Head")
    petal = mat("Petal", (0.98, 0.78, 0.82), 0.6)
    flower_c = Vector((-0.17, -0.12, 1.2))
    for k in range(5):
        a = 2 * math.pi * k / 5
        part(ellipsoid("Petal", flower_c + Vector((math.cos(a) * 0.018, -0.012, math.sin(a) * 0.018)), (0.014, 0.008, 0.014), 10, 6),
             petal, "Head")
    part(ellipsoid("FlowerHeart", flower_c + Vector((0, -0.02, 0)), (0.009, 0.007, 0.009), 8, 6), mat("Brass", (0.85, 0.62, 0.26), 0.3, 0.9), "Head")

    outfit = mat("Outfit", (0.45, 0.63, 0.48), 0.7)
    skirt = mat("Skirt", (0.74, 0.52, 0.28), 0.75)
    white = mat("Shirt", (0.97, 0.94, 0.88), 0.8)
    blouse_p = [(0.03, 0.81), (0.09, 0.8), (0.12, 0.765), (0.126, 0.67), (0.114, 0.56), (0.118, 0.48), (0.05, 0.47)]
    part(lathe("Blouse", blouse_p, 32), outfit, "Spine")
    skirt_p = [(0.06, 0.53), (0.12, 0.52), (0.126, 0.49), (0.19, 0.33), (0.2, 0.3), (0.06, 0.296)]
    part(lathe("SkirtA", skirt_p, 32), skirt, "Hips")
    skirt_r = profile_radius(skirt_p)
    front = -math.pi / 2
    part(panel("WaistApron", 0.34, 0.5, front, math.radians(38), lambda z: skirt_r(z) + 0.008, 6, 8), white, "Hips", solid=0.005, bevel=0.002)
    part(panel("ApronPocket", 0.37, 0.43, front - 0.2, math.radians(12), lambda z: skirt_r(z) + 0.015, 3, 5), mat("Apron2", (0.5, 0.6, 0.43), 0.8),
         "Hips", solid=0.005, bevel=0.002)
    pencil = mat("Pencil", (0.95, 0.75, 0.25), 0.5)
    part(strand("Pencil", (-skirt_r(0.44) * 0.2 - 0.02, -skirt_r(0.44) - 0.02, 0.45), (0.15, -0.05, 1), (0, -1, 0), 0.08, 0.01, 0.01), pencil, "Hips")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.012, location=(0, 0, 0.505), major_segments=24, minor_segments=6)
    part(bpy.context.active_object, mat("Leather", (0.42, 0.26, 0.16), 0.6), "Spine")
    for side in (-1, 1):
        part(strand("Collar", (side * 0.035, -0.085, 0.8), (side, -0.2, -0.35), (0, -1, 0.5), 0.06, 0.045, 0.01), white, "Spine", subsurf=1)
    # Puffed short sleeves over bare forearms.
    build_arms(c, outfit, [(0.045, 0.0), (0.062, -0.05), (0.06, -0.1), (0.045, -0.115)], cuff_mat=white, bare_forearm=True)
    build_legs(c, mat("Leggings", (0.27, 0.22, 0.3), 0.7), mat("Shoes", (0.55, 0.2, 0.22), 0.4), leg_top=0.4, trouser_r=0.045)
    return {"shoulder": 0.13, "leg_x": 0.066}


# ------------------------------------------------------------ shape keys ----

def _sign(v):
    return 1.0 if v >= 0 else -1.0


def expression(key, group, co, c, ax, az, sx, sz):
    d = co - c
    u, w = d.dot(ax), d.dot(az)
    t = u / sx
    du = dw = 0.0
    kind = group[2:].rstrip("LR") if group != "F_Mouth" else "Mouth"
    if key == "Happy":
        if kind == "Mouth":
            du, dw = u * 0.25, sx * (0.5 * t * t - 0.14) + (-w * 0.9 if w < 0 else 0.0)
        elif kind == "Brow":
            dw = 0.01
        elif kind == "Lid":
            dw = -0.012
        elif kind == "Eye":
            dw = -w * 0.22 + 0.002
        elif kind == "Blush":
            du, dw = u * 0.18, w * 0.18 + 0.006
    elif key == "Surprised":
        if kind == "Mouth":
            du, dw = -u * 0.45, w * 2.0 - 0.004
        elif kind == "Brow":
            dw = 0.024
        elif kind == "Lid":
            dw = 0.007
        elif kind == "Eye":
            du, dw = u * 0.1, w * 0.12
    elif key == "Sad_Sick":
        if kind == "Mouth":
            du, dw = -u * 0.12, -sx * (0.42 * t * t - 0.12)
        elif kind == "Brow":
            inner = t * -_sign(c.x)
            dw = 0.004 + 0.012 * inner
        elif kind == "Lid":
            dw = -0.034
        elif kind == "Eye":
            dw = -w * 0.1
        elif kind == "Blush":
            du, dw = -u * 0.5, -w * 0.5
    return co + ax * du + az * dw


def add_shape_keys(obj):
    names = {g.index: g.name for g in obj.vertex_groups}
    members = {}
    for v in obj.data.vertices:
        for ge in v.groups:
            name = names[ge.group]
            if name.startswith("F_") and ge.weight > 0.5:
                members.setdefault(name, []).append(v.index)
    obj.shape_key_add(name="Basis", from_mix=False)
    for key in ("Happy", "Surprised", "Sad_Sick"):
        block = obj.shape_key_add(name=key, from_mix=False)
        for group, indices in members.items():
            c, ax, az, sx, sz = FEAT[group]
            for i in indices:
                block.data[i].co = expression(key, group, block.data[i].co.copy(), c, ax, az, sx, sz)
    for g in [g for g in obj.vertex_groups if g.name.startswith("F_")]:
        obj.vertex_groups.remove(g)


# ------------------------------------------------------------- rig, anims ----

def build_rig(body, dims):
    data = bpy.data.armatures.new("Rig")
    rig = bpy.data.objects.new("Rig", data)
    bpy.context.collection.objects.link(rig)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, parent=None, length=0.1):
        b = data.edit_bones.new(name)
        b.head = head
        b.tail = (head[0], head[1], head[2] + length)
        b.roll = 0.0
        if parent:
            b.parent = data.edit_bones[parent]
            b.use_connect = False

    bone("Root", (0, 0, 0))
    bone("Hips", (0, 0, 0.45), "Root")
    bone("Spine", (0, 0, 0.5), "Hips", 0.25)
    bone("Head", (0, 0, 0.84), "Spine", 0.3)
    bone("Arm.L", (dims["shoulder"], 0, 0.75), "Spine")
    bone("Arm.R", (-dims["shoulder"], 0, 0.75), "Spine")
    bone("Leg.L", (dims["leg_x"], 0, 0.43), "Hips")
    bone("Leg.R", (-dims["leg_x"], 0, 0.43), "Hips")
    bpy.ops.object.mode_set(mode="OBJECT")
    body.parent = rig
    modifier = body.modifiers.new("Armature", "ARMATURE")
    modifier.object = rig
    return rig


def action(rig, name, length, pose_at):
    """Keys every bone at frames 0..length (step 3) from pose_at(phase) ->
    {bone: ((rx, ry, rz), lift)}, then stores the action on an NLA track."""
    rig.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    for frame in range(0, length + 1, 3):
        pose = pose_at(frame / length)
        for pb in rig.pose.bones:
            rot, lift = pose.get(pb.name, ((0, 0, 0), 0.0))
            pb.rotation_euler = rot
            pb.location = (0, lift, 0)
            pb.keyframe_insert("rotation_euler", frame=frame)
            pb.keyframe_insert("location", frame=frame)
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, act)
    rig.animation_data.action = None


def animate(rig):
    tau = 2 * math.pi

    def idle(p):
        s, s2 = math.sin(tau * p), math.sin(2 * tau * p)
        return {"Hips": ((0, 0, 0), 0.004 * s2), "Spine": ((0.02 * s, 0, 0), 0.0),
                "Head": ((0.025 * math.sin(tau * p + 1), 0.03 * s, 0.03 * math.sin(tau * p + 2)), 0.0),
                "Arm.L": ((0.03 * s, 0, 0.03 + 0.02 * s2), 0.0), "Arm.R": ((0.03 * s, 0, -0.03 - 0.02 * s2), 0.0)}

    def walk(p):
        s = math.sin(tau * p)
        return {"Hips": ((0, 0, 0), 0.014 * abs(math.cos(tau * p))), "Spine": ((0.04, 0.07 * s, 0), 0.0),
                "Head": ((-0.03, -0.05 * s, 0), 0.0), "Leg.L": ((0.48 * s, 0, 0), 0.0), "Leg.R": ((-0.48 * s, 0, 0), 0.0),
                "Arm.L": ((-0.38 * s, 0, 0.05), 0.0), "Arm.R": ((0.38 * s, 0, -0.05), 0.0)}

    def sit(p):
        s = math.sin(tau * p)
        return {"Spine": ((-0.04 + 0.015 * s, 0, 0), 0.0), "Head": ((0.04, 0.03 * s, 0), 0.0),
                "Leg.L": ((-1.45, 0, 0.06), 0.0), "Leg.R": ((-1.45, 0, -0.06), 0.0),
                "Arm.L": ((-0.55, 0, 0.12), 0.0), "Arm.R": ((-0.55, 0, -0.12), 0.0)}

    action(rig, "Idle", 48, idle)
    action(rig, "Walk", 24, walk)
    action(rig, "Sit", 48, sit)


# ---------------------------------------------------------------- export ----

def export(file_name, build):
    reset()
    dims = build()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in PARTS:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    body = bpy.context.active_object
    body.name = "Body"
    body.data.name = "Body"
    add_shape_keys(body)
    rig = build_rig(body, dims)
    animate(rig)
    options = {"filepath": os.path.join(OUT, file_name), "export_format": "GLB", "use_selection": False, "export_apply": False,
               "export_yup": True, "export_animations": True, "export_skins": True, "export_morph": True,
               "export_morph_normal": True, "export_animation_mode": "ACTIONS", "export_nla_strips": True}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    print("EXPORTED", file_name, tris, "triangles", len(body.data.materials), "materials",
          [k.name for k in body.data.shape_keys.key_blocks])


if __name__ == "__main__":
    export("char_player_witch.glb", build_witch)
    export("char_bernard.glb", build_bernard)
    export("char_ines.glb", build_ines)
