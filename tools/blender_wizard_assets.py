"""Builds four cozy stylized wizarding props in Blender and exports each one
as a .glb into assets/models/ (the scene is cleared between exports; low
polycounts for the gl_compatibility renderer). Run from the project root:

    blender --background --factory-startup --python tools/blender_wizard_assets.py

  wizard_potion_emerald   round glass flask, cork, brass neck ring, glowing
                          emerald elixir
  arcane_crystal_cluster  five faceted amethyst / cyan crystals on a mossy
                          stone base, softly glowing
  enchanted_lectern       carved dark-oak lectern with an open leather
                          spellbook (gold corner clasps, parchment pages)
  brass_hanging_lantern   hexagonal brass and stained-glass ceiling lantern
                          with a warm candle; its origin is the hook at the
                          top, everything hangs below it
"""
import math
import os

import bpy

OUT = os.path.join(os.getcwd(), "assets", "models")


# ------------------------------------------------------------- helpers ----

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness=0.6, metallic=0.0, alpha=1.0, emission=None, strength=0.0):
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
        if hasattr(mat, "blend_method"):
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


def box(name, mat, size, location, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.scale = size
    return finish(obj, mat, name, smooth=False)


def torus(name, mat, major, minor, location, rotation=(0, 0, 0), major_segments=20, minor_segments=8):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=location, rotation=rotation,
                                     major_segments=major_segments, minor_segments=minor_segments)
    return finish(bpy.context.active_object, mat, name)


def export(file_name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    path = os.path.join(OUT, file_name)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_apply=True,
                              export_yup=True, export_materials="EXPORT")
    faces = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("EXPORTED", file_name, faces, "faces")


# ------------------------------------------------------------ the props ----

def potion():
    reset()
    glass = material("Glass", (0.85, 0.95, 1.0), roughness=0.05, alpha=0.32)
    elixir = material("Elixir", (0.1, 0.85, 0.35), roughness=0.2, emission=(0.15, 1.0, 0.4), strength=2.5)
    cork = material("Cork", (0.62, 0.45, 0.28), roughness=0.9)
    brass = material("Brass", (0.85, 0.62, 0.28), roughness=0.3, metallic=0.9)
    sphere("Flask", glass, 0.1, (0, 0, 0.1))
    sphere("Elixir", elixir, 0.088, (0, 0, 0.092), scale=(1, 1, 0.82))
    cylinder("Neck", glass, 0.028, 0.09, (0, 0, 0.225), radius_top=0.024)
    cylinder("NeckElixir", elixir, 0.022, 0.03, (0, 0, 0.19))
    torus("NeckRing", brass, 0.03, 0.008, (0, 0, 0.205))
    torus("LipRing", brass, 0.026, 0.006, (0, 0, 0.268))
    cylinder("Cork", cork, 0.022, 0.05, (0, 0, 0.29), radius_top=0.026, vertices=12)
    # A little brass base so it stands.
    cylinder("Foot", brass, 0.055, 0.012, (0, 0, 0.006), vertices=20)
    export("wizard_potion_emerald.glb")


def crystal(name, mat, radius, length, location, tilt, turn):
    rotation = (tilt, 0, turn)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=radius, depth=length, location=(0, 0, length / 2))
    shaft = bpy.context.active_object
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=radius, radius2=0.0, depth=radius * 2.2, location=(0, 0, length + radius * 1.1))
    tip = bpy.context.active_object
    bpy.ops.object.select_all(action="DESELECT")
    shaft.select_set(True)
    tip.select_set(True)
    bpy.context.view_layer.objects.active = shaft
    bpy.ops.object.join()
    shaft.rotation_euler = rotation
    shaft.location = location
    return finish(shaft, mat, name, smooth=False)


def crystal_cluster():
    reset()
    stone = material("Stone", (0.34, 0.33, 0.36), roughness=0.95)
    moss = material("Moss", (0.27, 0.48, 0.22), roughness=1.0)
    amethyst = material("Amethyst", (0.6, 0.3, 0.95), roughness=0.15, alpha=0.82, emission=(0.6, 0.3, 1.0), strength=0.9)
    cyan = material("Cyan", (0.3, 0.85, 1.0), roughness=0.15, alpha=0.82, emission=(0.3, 0.9, 1.0), strength=0.9)
    sphere("Stone", stone, 0.22, (0, 0, 0.04), scale=(1.25, 1.0, 0.45), segments=12, rings=8, smooth=False)
    sphere("Moss", moss, 0.2, (0.02, -0.02, 0.07), scale=(1.15, 0.95, 0.28), segments=12, rings=6)
    for i, (mat, radius, length, tilt, turn, offset) in enumerate([
            (amethyst, 0.055, 0.34, 0.0, 0.0, (0.0, 0.0)),
            (cyan, 0.04, 0.24, 0.45, 0.6, (0.07, 0.04)),
            (amethyst, 0.042, 0.26, 0.5, 2.3, (-0.07, 0.05)),
            (cyan, 0.035, 0.2, 0.55, 3.9, (-0.04, -0.07)),
            (amethyst, 0.032, 0.17, 0.62, 5.2, (0.06, -0.06))]):
        crystal("Crystal%d" % i, mat, radius, length, (offset[0], offset[1], 0.07), tilt, turn)
    export("arcane_crystal_cluster.glb")


def lectern():
    reset()
    oak = material("DarkOak", (0.24, 0.14, 0.08), roughness=0.75)
    oak_light = material("OakTrim", (0.34, 0.21, 0.12), roughness=0.7)
    leather = material("Leather", (0.42, 0.14, 0.1), roughness=0.8)
    paper = material("Parchment", (0.95, 0.88, 0.7), roughness=0.9, emission=(1.0, 0.9, 0.6), strength=0.15)
    gold = material("Gold", (1.0, 0.78, 0.3), roughness=0.25, metallic=1.0)
    ink = material("Runes", (0.25, 0.75, 1.0), roughness=0.5, emission=(0.3, 0.8, 1.0), strength=1.5)
    # Foot, carved post, and the slanted reading desk.
    cylinder("Foot", oak, 0.26, 0.06, (0, 0, 0.03), vertices=8, radius_top=0.22, smooth=False)
    cylinder("FootTrim", oak_light, 0.2, 0.04, (0, 0, 0.08), vertices=8, smooth=False)
    cylinder("Post", oak, 0.06, 0.82, (0, 0, 0.5), vertices=8, radius_top=0.045, smooth=False)
    for z in (0.22, 0.55, 0.86):
        torus("Carving%.2f" % z, oak_light, 0.06, 0.018, (0, 0, z), major_segments=8, minor_segments=6)
    tilt = math.radians(22)
    box("Desk", oak, (0.52, 0.38, 0.04), (0, 0, 0.98), rotation=(tilt, 0, 0))
    box("Lip", oak_light, (0.52, 0.03, 0.05), (0, -0.19, 0.92), rotation=(tilt, 0, 0))
    # The open book: two covers in a shallow V, two thick stacks of pages.
    for side in (-1, 1):
        cover = box("Cover%d" % side, leather, (0.21, 0.29, 0.012), (side * 0.105, 0.0, 1.015), rotation=(tilt, side * math.radians(-6), 0))
        pages = box("Pages%d" % side, paper, (0.195, 0.27, 0.025), (side * 0.1, 0.005, 1.035), rotation=(tilt, side * math.radians(-6), 0))
        for corner in (-1, 1):
            box("Clasp%d%d" % (side, corner), gold, (0.035, 0.035, 0.016), (side * 0.19, corner * 0.13, 1.02 + corner * 0.05), rotation=(tilt, 0, 0))
        for line in range(3):
            box("Rune%d%d" % (side, line), ink, (0.12, 0.008, 0.002), (side * 0.1, 0.07 - line * 0.05, 1.05 + 0.07 * (0.07 - line * 0.05) / 0.07 * 0.4), rotation=(tilt, 0, 0))
    box("Spine", leather, (0.03, 0.29, 0.03), (0, 0.0, 1.0), rotation=(tilt, 0, 0))
    cylinder("Ribbon", material("Ribbon", (0.75, 0.12, 0.15)), 0.006, 0.18, (0.02, -0.2, 0.92), vertices=6, rotation=(0.3, 0, 0))
    export("enchanted_lectern.glb")


def lantern():
    reset()
    brass = material("Brass", (0.82, 0.6, 0.27), roughness=0.3, metallic=0.9)
    amber = material("AmberGlass", (1.0, 0.65, 0.25), roughness=0.1, alpha=0.55, emission=(1.0, 0.6, 0.2), strength=1.2)
    teal = material("TealGlass", (0.25, 0.75, 0.7), roughness=0.1, alpha=0.55, emission=(0.2, 0.8, 0.7), strength=0.9)
    wax = material("Candle", (0.97, 0.93, 0.82), roughness=0.6)
    flame = material("Flame", (1.0, 0.7, 0.3), roughness=0.5, emission=(1.0, 0.65, 0.25), strength=6.0)
    # Hook and chain from the origin downwards.
    torus("Hook", brass, 0.025, 0.006, (0, 0, -0.025), rotation=(math.radians(90), 0, 0), major_segments=12, minor_segments=6)
    for k in range(3):
        torus("Link%d" % k, brass, 0.018, 0.005, (0, 0, -0.07 - k * 0.04),
              rotation=(math.radians(90), 0, math.radians(90 * (k % 2))), major_segments=10, minor_segments=6)
    # Cap, hexagonal frame of stained glass, base.
    cylinder("Finial", brass, 0.015, 0.05, (0, 0, -0.2), vertices=6, radius_top=0.0, smooth=False)
    cylinder("Cap", brass, 0.13, 0.08, (0, 0, -0.26), vertices=6, radius_top=0.03, smooth=False)
    cylinder("CapRim", brass, 0.14, 0.02, (0, 0, -0.305), vertices=6, smooth=False)
    height = 0.26
    centre = -0.315 - height / 2
    for i in range(6):
        angle = i * math.tau / 6
        x, y = math.cos(angle) * 0.118, math.sin(angle) * 0.118
        box("Bar%d" % i, brass, (0.014, 0.014, height), (x, y, centre))
        mid = angle + math.tau / 12
        panel_x, panel_y = math.cos(mid) * 0.102, math.sin(mid) * 0.102
        box("Pane%d" % i, amber if i % 2 == 0 else teal, (0.115, 0.006, height - 0.02), (panel_x, panel_y, centre), rotation=(0, 0, mid + math.radians(90)))
    cylinder("Base", brass, 0.14, 0.03, (0, 0, -0.315 - height - 0.015), vertices=6, smooth=False)
    cylinder("Drop", brass, 0.06, 0.06, (0, 0, -0.315 - height - 0.06), vertices=6, radius_top=0.1, smooth=False)
    cylinder("Candle", wax, 0.03, 0.11, (0, 0, -0.315 - height + 0.055), vertices=12)
    sphere("Flame", flame, 0.022, (0, 0, -0.315 - height + 0.135), scale=(1, 1, 1.7), segments=10, rings=6)
    export("brass_hanging_lantern.glb")


potion()
crystal_cluster()
lectern()
lantern()
print("ALL DONE")
