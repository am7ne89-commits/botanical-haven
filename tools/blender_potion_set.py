"""Builds the six stylized potion bottles of Botanical Haven in Blender and
exports each one as a .glb into assets/models/ (the scene is cleared before
every bottle; each sits on the origin, standing on Z = 0). Rich PBR
materials: frosted / clear glass, metals, and emissive liquids that glow in
the shop. Run from the project root:

    blender --background --factory-startup --python tools/blender_potion_set.py

  potion_emerald_healing     plump round flask, cork, brass neck ring,
                             glowing emerald liquid
  potion_starlight_crescent  tall crescent-shaped glass body, silver
                             filigree cap, luminous cyan-blue liquid
  potion_dragon_fire         faceted ruby decanter, dark iron stopper, wax
                             seal medallion, glowing amber ember liquid
  potion_moonflower_nectar   twin-handled frosted lavender amphora, gold
                             stopper, soft violet mist
  potion_shadow_mist         square-shouldered smoked-glass apothecary
                             bottle, parchment label band, indigo swirl
  potion_golden_phoenix      teardrop crystal bottle, feathered gold
                             stopper, sunlit-gold shimmering elixir
"""
import math
import os

import bmesh
import bpy

OUT = os.path.join(os.getcwd(), "assets", "models")


# ------------------------------------------------------------- helpers ----

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness=0.5, metallic=0.0, alpha=1.0, emission=None, strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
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


def glass(name, tint, alpha=0.3, roughness=0.05):
    return material(name, tint, roughness=roughness, alpha=alpha)


def glow(name, color, strength=2.5, alpha=1.0):
    return material(name, color, roughness=0.25, alpha=alpha, emission=color, strength=strength)


def gold():
    return material("Gold", (1.0, 0.76, 0.3), roughness=0.25, metallic=1.0)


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


def sphere(name, mat, radius, location, scale=(1, 1, 1), segments=16, rings=10, smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius, location=location)
    obj = bpy.context.active_object
    obj.scale = scale
    return finish(obj, mat, name, smooth)


def cylinder(name, mat, radius, depth, location, vertices=16, rotation=(0, 0, 0), radius_top=None, smooth=True):
    if radius_top is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location, rotation=rotation)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=radius_top, depth=depth, location=location, rotation=rotation)
    return finish(bpy.context.active_object, mat, name, smooth)


def box(name, mat, size, location, rotation=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.scale = size
    if bevel > 0.0:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        modifier = obj.modifiers.new("Bevel", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
    return finish(obj, mat, name, smooth=bevel > 0.0)


def torus(name, mat, major, minor, location, rotation=(0, 0, 0), major_segments=20, minor_segments=8):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=location, rotation=rotation,
                                     major_segments=major_segments, minor_segments=minor_segments)
    return finish(bpy.context.active_object, mat, name)


def crescent(name, mat, outer, inner, offset, thickness, centre, steps=18):
    """A crescent standing in the XZ plane (outer arc on the -X side)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    points = []
    for i in range(steps + 1):
        a = math.radians(70 + i * 220 / steps)
        points.append((math.cos(a) * outer, math.sin(a) * outer))
    for i in range(steps + 1):
        a = math.radians(70 + 220 - i * 220 / steps)
        points.append((math.cos(a) * inner + offset, math.sin(a) * inner * 0.92))
    verts = [bm.verts.new((x, -thickness / 2, z)) for x, z in points]
    face = bm.faces.new(verts)
    extruded = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [e for e in extruded["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, thickness, 0), verts=moved)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = centre
    return finish(obj, mat, name, smooth=False)


def export(file_name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    path = os.path.join(OUT, file_name)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_apply=True, export_yup=True)
    faces = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("EXPORTED", file_name, faces, "faces")


# ------------------------------------------------------------- bottles ----

def emerald_healing():
    reset()
    flask = glass("Glass", (0.85, 1.0, 0.9))
    liquid = glow("Emerald", (0.12, 0.9, 0.38), 1.6)
    brass = material("Brass", (0.86, 0.62, 0.28), roughness=0.3, metallic=0.9)
    cork = material("Cork", (0.62, 0.45, 0.28), roughness=0.9)
    sphere("Flask", flask, 0.11, (0, 0, 0.105), scale=(1, 1, 0.95))
    sphere("Liquid", liquid, 0.096, (0, 0, 0.094), scale=(1, 1, 0.78))
    cylinder("Neck", flask, 0.032, 0.08, (0, 0, 0.235), radius_top=0.027)
    torus("NeckRing", brass, 0.033, 0.008, (0, 0, 0.215))
    torus("Lip", brass, 0.029, 0.006, (0, 0, 0.272))
    cylinder("Cork", cork, 0.024, 0.05, (0, 0, 0.295), vertices=12, radius_top=0.029)
    export("potion_emerald_healing.glb")


def starlight_crescent():
    reset()
    flask = glass("Glass", (0.85, 0.95, 1.0), alpha=0.28)
    liquid = glow("Starlight", (0.25, 0.75, 1.0), 2.0)
    silver = material("Silver", (0.85, 0.87, 0.92), roughness=0.2, metallic=1.0)
    crescent("Body", flask, 0.1, 0.075, 0.035, 0.05, (0, 0, 0.14))
    crescent("Liquid", liquid, 0.088, 0.083, 0.03, 0.038, (0, 0, 0.13))
    # The horns: the neck rises from the top one, a silver foot holds the lower.
    top = (math.cos(math.radians(70)) * 0.1, 0, 0.14 + math.sin(math.radians(70)) * 0.1)
    cylinder("Foot", silver, 0.05, 0.016, (0, 0, 0.008), vertices=20)
    cylinder("Stem", silver, 0.012, 0.05, (-0.02, 0, 0.035), vertices=8)
    cylinder("Neck", flask, 0.016, 0.07, (top[0], 0, top[2] + 0.025), radius_top=0.013)
    cap_z = top[2] + 0.07
    cylinder("Cap", silver, 0.02, 0.035, (top[0], 0, cap_z), vertices=12, radius_top=0.012)
    for k in range(3):
        torus("Filigree%d" % k, silver, 0.018 - k * 0.003, 0.0025, (top[0], 0, cap_z - 0.012 + k * 0.012), major_segments=14, minor_segments=5)
    sphere("Star", silver, 0.011, (top[0], 0, cap_z + 0.03), segments=8, rings=5)
    export("potion_starlight_crescent.glb")


def dragon_fire():
    reset()
    ruby = glass("RubyGlass", (0.85, 0.12, 0.15), alpha=0.5, roughness=0.08)
    ember = glow("Ember", (1.0, 0.55, 0.12), 2.4)
    iron = material("Iron", (0.15, 0.14, 0.15), roughness=0.45, metallic=0.85)
    wax = material("Wax", (0.65, 0.08, 0.1), roughness=0.55)
    goldm = gold()
    cylinder("Body", ruby, 0.085, 0.14, (0, 0, 0.07), vertices=8, radius_top=0.075, smooth=False)
    cylinder("Shoulder", ruby, 0.075, 0.05, (0, 0, 0.165), vertices=8, radius_top=0.025, smooth=False)
    cylinder("Neck", ruby, 0.025, 0.05, (0, 0, 0.215), vertices=8, smooth=False)
    cylinder("Liquid", ember, 0.072, 0.12, (0, 0, 0.068), vertices=8, radius_top=0.064, smooth=False)
    sphere("Stopper", iron, 0.03, (0, 0, 0.26), scale=(1, 1, 1.25), segments=6, rings=4, smooth=False)
    cylinder("StopperCollar", iron, 0.03, 0.015, (0, 0, 0.237), vertices=8, smooth=False)
    # The wax seal medallion on the front face, with a gold rim.
    cylinder("Seal", wax, 0.028, 0.01, (0, -0.083, 0.085), vertices=14, rotation=(math.radians(90), 0, 0))
    torus("SealRim", goldm, 0.027, 0.004, (0, -0.087, 0.085), rotation=(math.radians(90), 0, 0), major_segments=14, minor_segments=5)
    export("potion_dragon_fire.glb")


def moonflower_nectar():
    reset()
    frost = material("FrostedLavender", (0.78, 0.68, 0.95), roughness=0.45, alpha=0.55)
    mist = glow("VioletMist", (0.7, 0.45, 1.0), 2.0, alpha=0.85)
    goldm = gold()
    sphere("Body", frost, 0.085, (0, 0, 0.11), scale=(1, 1, 1.25))
    sphere("Mist", mist, 0.07, (0, 0, 0.105), scale=(1, 1, 1.15), segments=12, rings=8)
    cylinder("Foot", frost, 0.05, 0.03, (0, 0, 0.015), radius_top=0.035)
    cylinder("Neck", frost, 0.025, 0.07, (0, 0, 0.23), radius_top=0.03)
    torus("Rim", goldm, 0.031, 0.006, (0, 0, 0.267))
    cylinder("Stopper", goldm, 0.02, 0.03, (0, 0, 0.283), vertices=12)
    sphere("StopperKnob", goldm, 0.018, (0, 0, 0.307), segments=10, rings=6)
    # Two handles from the shoulder to the neck.
    for side in (-1, 1):
        torus("Handle%d" % side, frost, 0.045, 0.008, (side * 0.06, 0, 0.19), rotation=(math.radians(90), 0, 0), major_segments=16, minor_segments=6)
    export("potion_moonflower_nectar.glb")


def shadow_mist():
    reset()
    smoke = glass("SmokedGlass", (0.18, 0.16, 0.24), alpha=0.6, roughness=0.12)
    indigo = glow("Indigo", (0.3, 0.2, 0.85), 1.6)
    swirl = glow("Swirl", (0.6, 0.5, 1.0), 2.5)
    paper = material("Parchment", (0.93, 0.86, 0.68), roughness=0.9)
    ink = material("Ink", (0.15, 0.1, 0.08), roughness=0.8)
    box("Body", smoke, (0.12, 0.12, 0.17), (0, 0, 0.085), bevel=0.01)
    box("Liquid", indigo, (0.1, 0.1, 0.13), (0, 0, 0.075))
    torus("Swirl", swirl, 0.03, 0.004, (0, 0, 0.11), rotation=(math.radians(20), math.radians(10), 0), major_segments=16, minor_segments=5)
    cylinder("Shoulder", smoke, 0.085, 0.04, (0, 0, 0.19), vertices=4, rotation=(0, 0, math.radians(45)), radius_top=0.03, smooth=False)
    cylinder("Neck", smoke, 0.022, 0.04, (0, 0, 0.225), vertices=10)
    cylinder("Stopper", smoke, 0.026, 0.03, (0, 0, 0.255), vertices=4, rotation=(0, 0, math.radians(45)), radius_top=0.016, smooth=False)
    box("Label", paper, (0.126, 0.126, 0.05), (0, 0, 0.09))
    box("LabelInk", ink, (0.06, 0.004, 0.012), (0, -0.064, 0.092))
    export("potion_shadow_mist.glb")


def golden_phoenix():
    reset()
    crystal = glass("Crystal", (1.0, 0.97, 0.88), alpha=0.25, roughness=0.03)
    elixir = glow("SunGold", (1.0, 0.72, 0.2), 1.4)
    goldm = gold()
    feather = material("GoldFeather", (1.0, 0.7, 0.25), roughness=0.3, metallic=0.8, emission=(1.0, 0.6, 0.2), strength=0.6)
    sphere("Body", crystal, 0.08, (0, 0, 0.08))
    cylinder("Tip", crystal, 0.068, 0.11, (0, 0, 0.17), radius_top=0.016)
    sphere("Elixir", elixir, 0.068, (0, 0, 0.074), scale=(1, 1, 0.92))
    cylinder("ElixirTip", elixir, 0.05, 0.06, (0, 0, 0.13), radius_top=0.02)
    torus("Collar", goldm, 0.019, 0.005, (0, 0, 0.228))
    cylinder("Stopper", goldm, 0.016, 0.025, (0, 0, 0.24), vertices=10)
    for k in range(5):
        angle = math.radians(-40 + k * 20)
        feather_obj = sphere("Feather%d" % k, feather, 0.012, (math.sin(angle) * 0.03, 0, 0.29 + math.cos(angle) * 0.02),
                             scale=(1.0, 0.35, 4.0), segments=8, rings=6)
        feather_obj.rotation_euler = (0, angle, 0)
    export("potion_golden_phoenix.glb")


emerald_healing()
starlight_crescent()
dragon_fire()
moonflower_nectar()
shadow_mist()
golden_phoenix()
print("ALL DONE")
