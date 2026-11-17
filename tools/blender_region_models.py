"""Builds four region and creature models for Botanical Haven in Blender and
exports each as a .glb into assets/models/ (scene cleared before each,
standing on Z = 0 at the origin, low polycounts for gl_compatibility).
Run from the project root:

    blender --background --factory-startup --python tools/blender_region_models.py

  astral_telescope       brass-and-mahogany telescope on a tripod with
                         celestial rings (Astral Observatory Tower)
  dragon_lava_nest       basalt nest cradle, glowing magma cracks, golden
                         dragon eggs (Dragon's Ridge Sanctuary)
  crystal_geode_large    split dark-stone boulder, hollow glowing amethyst
                         and cyan spikes (Crystal Caverns)
  creature_baby_phoenix  low-poly phoenix chick, orange-gold plumage,
                         glowing tail feathers, an "Idle" bobbing animation
"""
import math
import os

import bpy

OUT = os.path.join(os.getcwd(), "assets", "models")


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness=0.6, metallic=0.0, alpha=1.0, emission=None, strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
        try:
            mat.blend_method = "BLEND"
        except Exception:
            pass
    if emission is not None:
        key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def finish(obj, mat, name, smooth=True):
    obj.name = name
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if smooth:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_flat()
    return obj


def sphere(name, mat, radius, location, scale=(1, 1, 1), segments=16, rings=10, smooth=True, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.scale = scale
    return finish(obj, mat, name, smooth)


def ico(name, mat, radius, location, scale=(1, 1, 1), subdivisions=1, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=radius, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.scale = scale
    return finish(obj, mat, name, smooth=False)


def cylinder(name, mat, radius, depth, location, vertices=16, rotation=(0, 0, 0), radius_top=None, smooth=True):
    if radius_top is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location, rotation=rotation)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=radius_top, depth=depth, location=location, rotation=rotation)
    return finish(bpy.context.active_object, mat, name, smooth)


def torus(name, mat, major, minor, location, rotation=(0, 0, 0), major_segments=24, minor_segments=8):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=location, rotation=rotation,
                                     major_segments=major_segments, minor_segments=minor_segments)
    return finish(bpy.context.active_object, mat, name)


def export(file_name, animations=False):
    bpy.ops.object.select_all(action="SELECT")
    if not animations:
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file_name), export_format="GLB", use_selection=False,
                              export_apply=True, export_yup=True, export_animations=animations)
    faces = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("EXPORTED", file_name, faces, "faces")


# -------------------------------------------------------------- telescope ----

def telescope():
    reset()
    brass = material("Brass", (0.86, 0.63, 0.28), roughness=0.28, metallic=0.95)
    mahogany = material("Mahogany", (0.36, 0.14, 0.08), roughness=0.55)
    lens = material("Lens", (0.55, 0.75, 1.0), roughness=0.05, emission=(0.5, 0.75, 1.0), strength=1.5)
    star = material("Star", (1.0, 0.86, 0.45), roughness=0.3, metallic=0.6, emission=(1.0, 0.8, 0.4), strength=1.2)
    # Mahogany tripod with brass feet.
    for k in range(3):
        a = k * math.tau / 3
        x, y = math.cos(a), math.sin(a)
        cylinder("Leg%d" % k, mahogany, 0.025, 1.3, (x * 0.28, y * 0.28, 0.6), vertices=8, radius_top=0.018,
                 rotation=(-y * 0.42, x * 0.42, 0), smooth=False)
        sphere("Foot%d" % k, brass, 0.035, (x * 0.55, y * 0.55, 0.03), segments=8, rings=5)
    cylinder("Hub", brass, 0.07, 0.1, (0, 0, 1.2), vertices=12)
    # Celestial rings (an armillary) around the mount.
    torus("RingA", brass, 0.22, 0.01, (0, 0, 1.38), rotation=(math.radians(90), 0, 0), major_segments=28, minor_segments=6)
    torus("RingB", brass, 0.2, 0.01, (0, 0, 1.38), rotation=(math.radians(90), 0, math.radians(60)), major_segments=28, minor_segments=6)
    torus("RingC", brass, 0.24, 0.008, (0, 0, 1.38), rotation=(math.radians(23), 0, 0), major_segments=28, minor_segments=6)
    sphere("CelestialStar", star, 0.035, (0, 0, 1.38), segments=10, rings=6)
    # The tube: mahogany barrel with brass bands, eyepiece and lens.
    tilt = math.radians(-55)
    cylinder("Tube", mahogany, 0.075, 1.1, (0.0, 0.25, 1.62), vertices=16, rotation=(tilt, 0, 0), radius_top=0.06)
    for k, t in enumerate((-0.45, 0.0, 0.42)):
        torus("Band%d" % k, brass, 0.072 - k * 0.004, 0.012, (0.0, 0.25 + t * math.sin(-tilt), 1.62 + t * math.cos(-tilt)),
              rotation=(tilt, 0, 0), major_segments=16, minor_segments=6)
    cylinder("LensHood", brass, 0.085, 0.12, (0.0, 0.25 + 0.6 * math.sin(-tilt), 1.62 + 0.6 * math.cos(-tilt)), vertices=16, rotation=(tilt, 0, 0))
    cylinder("Lens", lens, 0.07, 0.01, (0.0, 0.25 + 0.66 * math.sin(-tilt), 1.62 + 0.66 * math.cos(-tilt)), vertices=16, rotation=(tilt, 0, 0))
    cylinder("Eyepiece", brass, 0.025, 0.14, (0.0, 0.25 - 0.62 * math.sin(-tilt), 1.62 - 0.62 * math.cos(-tilt)), vertices=10, rotation=(tilt, 0, 0))
    export("astral_telescope.glb")


# --------------------------------------------------------------- lava nest ----

def lava_nest():
    reset()
    basalt = material("Basalt", (0.12, 0.11, 0.12), roughness=0.95)
    magma = material("Magma", (1.0, 0.35, 0.05), roughness=0.5, emission=(1.0, 0.4, 0.08), strength=5.0)
    gold = material("GoldEgg", (1.0, 0.75, 0.25), roughness=0.25, metallic=0.9, emission=(1.0, 0.6, 0.2), strength=0.35)
    speck = material("EggSpeck", (0.8, 0.3, 0.1), roughness=0.4, metallic=0.5)
    # A ring of rough basalt blocks forming the cradle.
    for k in range(10):
        a = k * math.tau / 10
        ico("Rock%d" % k, basalt, 0.16, (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.12),
            scale=(1.3, 0.9, 0.9), subdivisions=1, rotation=(0.3 * k, 0.2, a))
    cylinder("Bed", basalt, 0.4, 0.08, (0, 0, 0.04), vertices=10, smooth=False)
    # Glowing magma cracks across the bed and between the rocks.
    for k in range(6):
        a = k * math.tau / 6 + 0.2
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(math.cos(a) * 0.2, math.sin(a) * 0.2, 0.082), rotation=(0, 0, a))
        crack = bpy.context.active_object
        crack.scale = (0.32, 0.025, 0.01)
        finish(crack, magma, "Crack%d" % k, smooth=False)
    torus("MagmaRing", magma, 0.43, 0.02, (0, 0, 0.03), major_segments=20, minor_segments=5)
    # Three golden dragon eggs.
    for k, (x, y, tilt) in enumerate([(0.0, 0.08, 0.1), (-0.13, -0.08, -0.3), (0.14, -0.07, 0.35)]):
        egg = sphere("Egg%d" % k, gold, 0.1, (x, y, 0.19), scale=(0.8, 0.8, 1.1), segments=14, rings=10, rotation=(tilt, 0, k))
        for s in range(3):
            sphere("Speck%d%d" % (k, s), speck, 0.014, (x + math.cos(s * 2.1) * 0.075, y + math.sin(s * 2.1) * 0.075, 0.2 + s * 0.03),
                   segments=6, rings=4)
    export("dragon_lava_nest.glb")


# ------------------------------------------------------------------ geode ----

def geode():
    reset()
    stone = material("DarkStone", (0.2, 0.19, 0.22), roughness=0.95)
    inner = material("Quartz", (0.75, 0.7, 0.9), roughness=0.6)
    amethyst = material("Amethyst", (0.6, 0.3, 1.0), roughness=0.15, alpha=0.85, emission=(0.6, 0.3, 1.0), strength=1.6)
    cyan = material("Cyan", (0.3, 0.85, 1.0), roughness=0.15, alpha=0.85, emission=(0.3, 0.9, 1.0), strength=1.6)
    # Two halves of a split boulder, opened like a book.
    for side in (-1, 1):
        half = ico("Half%d" % side, stone, 0.55, (side * 0.32, 0, 0.42), scale=(0.55, 1.0, 0.85), subdivisions=2,
                   rotation=(0, side * 0.35, 0))
        cut = sphere("Inside%d" % side, inner, 0.45, (side * 0.18, 0, 0.42), scale=(0.15, 0.85, 0.72), segments=12, rings=8,
                     rotation=(0, side * 0.35, 0), smooth=False)
        # Crystal spikes growing from the inner face, toward the middle.
        for k in range(9):
            a = k * 0.7
            y = math.cos(a) * 0.28
            z = 0.42 + math.sin(a) * 0.26
            mat = amethyst if k % 3 else cyan
            spike = cylinder("Spike%d%d" % (side, k), mat, 0.035 + (k % 3) * 0.01, 0.18 + (k % 4) * 0.04,
                             (side * 0.12, y, z), vertices=6, radius_top=0.0,
                             rotation=(0, -side * math.radians(90), 0), smooth=False)
    # A few loose crystals on the ground.
    for k in range(4):
        cylinder("Loose%d" % k, cyan if k % 2 else amethyst, 0.04, 0.16, (-0.1 + k * 0.08, 0.5, 0.06), vertices=6, radius_top=0.0,
                 rotation=(0.6, 0, k), smooth=False)
    export("crystal_geode_large.glb")


# ---------------------------------------------------------------- phoenix ----

def phoenix():
    reset()
    plume = material("Plumage", (1.0, 0.55, 0.15), roughness=0.7)
    gold = material("GoldDown", (1.0, 0.8, 0.3), roughness=0.6)
    flame = material("TailFlame", (1.0, 0.5, 0.1), roughness=0.4, emission=(1.0, 0.45, 0.1), strength=3.5)
    flame_tip = material("TailTip", (1.0, 0.85, 0.3), roughness=0.4, emission=(1.0, 0.8, 0.3), strength=4.0)
    beak = material("Beak", (1.0, 0.7, 0.2), roughness=0.4, metallic=0.3)
    eye = material("Eye", (0.08, 0.05, 0.05), roughness=0.3)
    shine = material("EyeShine", (1, 1, 1), emission=(1, 1, 1), strength=1.0)
    bpy.ops.object.empty_add(location=(0, 0, 0))
    root = bpy.context.active_object
    root.name = "BabyPhoenix"
    parts = []
    parts.append(sphere("Body", plume, 0.18, (0, 0, 0.2), scale=(1.0, 0.95, 1.05), segments=12, rings=8, smooth=False))
    parts.append(sphere("Belly", gold, 0.13, (0, -0.06, 0.18), scale=(1.0, 0.8, 1.0), segments=10, rings=6, smooth=False))
    parts.append(sphere("Head", plume, 0.13, (0, -0.02, 0.43), segments=12, rings=8, smooth=False))
    parts.append(cylinder("Beak", beak, 0.035, 0.07, (0, -0.15, 0.42), vertices=4, radius_top=0.0, rotation=(math.radians(90), 0, 0), smooth=False))
    for side in (-1, 1):
        parts.append(sphere("Eye%d" % side, eye, 0.025, (side * 0.055, -0.11, 0.46), segments=8, rings=5))
        parts.append(sphere("Shine%d" % side, shine, 0.008, (side * 0.05, -0.13, 0.475), segments=6, rings=4))
        wing = sphere("Wing%d" % side, plume, 0.1, (side * 0.17, 0.0, 0.22), scale=(0.35, 0.9, 0.8), segments=8, rings=6, smooth=False)
        parts.append(wing)
        parts.append(sphere("Foot%d" % side, beak, 0.03, (side * 0.06, -0.04, 0.02), scale=(1.2, 1.6, 0.5), segments=6, rings=4))
    # A flame crest and glowing tail feathers.
    for k in range(3):
        parts.append(cylinder("Crest%d" % k, flame_tip if k == 1 else flame, 0.025, 0.12 + (k == 1) * 0.05,
                              (0, 0.02 + (k - 1) * 0.03, 0.58 + (k == 1) * 0.02), vertices=5, radius_top=0.0,
                              rotation=(math.radians(-15 + (k - 1) * 20), 0, 0), smooth=False))
    for k in range(5):
        a = math.radians(-40 + k * 20)
        parts.append(cylinder("Tail%d" % k, flame if k % 2 else flame_tip, 0.03, 0.28, (math.sin(a) * 0.08, 0.2, 0.2 + math.cos(a) * 0.05),
                              vertices=5, radius_top=0.0, rotation=(math.radians(-60), a, 0), smooth=False))
    for part in parts:
        part.parent = root
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    # The "Idle" animation: a gentle bob with a little sway, looping.
    scene = bpy.context.scene
    scene.frame_start = 1
    scene.frame_end = 48
    for frame, z, tilt in [(1, 0.0, 0.0), (12, 0.04, 0.06), (24, 0.0, 0.0), (36, 0.04, -0.06), (48, 0.0, 0.0)]:
        root.location = (0, 0, z)
        root.rotation_euler = (0, tilt, 0)
        root.keyframe_insert("location", frame=frame)
        root.keyframe_insert("rotation_euler", frame=frame)
    root.animation_data.action.name = "Idle"
    export("creature_baby_phoenix.glb", animations=True)


telescope()
lava_nest()
geode()
phoenix()
print("ALL DONE")
