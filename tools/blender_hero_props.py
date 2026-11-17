"""Builds the four hero centerpieces of Botanical Haven in Blender and exports
each one as a .glb into assets/models/ (scene cleared before each; every
model stands on Z = 0 at the origin; low polycounts for gl_compatibility).
Run from the project root:

    blender --background --factory-startup --python tools/blender_hero_props.py

  hero_copper_cauldron  wide hammered-copper cauldron on wrought-iron claw
                        feet, wooden handles, glowing swirling potion
  alchemical_alembic    brass-and-glass distillation stand on a small oak
                        bench: burner with amber glow, twin flasks, coiled
                        copper condenser
  herb_mortar_station   small oak stand with a tray: carved stone mortar of
                        crushed glowing leaves, wooden pestle, spice bowls
  familiar_witch_cat    stylized low-poly calico cat curled up asleep, tiny
                        pointed wizard hat, golden collar bell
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


def torus(name, mat, major, minor, location, rotation=(0, 0, 0), major_segments=24, minor_segments=8, smooth=True):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=location, rotation=rotation,
                                     major_segments=major_segments, minor_segments=minor_segments)
    return finish(bpy.context.active_object, mat, name, smooth)


def hammer(obj, strength=0.012, size=0.08):
    """A hammered metal look: a little noise displacement, kept faceted."""
    texture = bpy.data.textures.new("Hammer", type="CLOUDS")
    texture.noise_scale = size
    modifier = obj.modifiers.new("Hammered", "DISPLACE")
    modifier.texture = texture
    modifier.strength = strength


def export(file_name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file_name), export_format="GLB", use_selection=False,
                              export_apply=True, export_yup=True)
    faces = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("EXPORTED", file_name, faces, "faces")


# --------------------------------------------------------------- cauldron ----

def cauldron():
    reset()
    copper = material("HammeredCopper", (0.78, 0.4, 0.22), roughness=0.38, metallic=0.95)
    dark_copper = material("DarkCopper", (0.45, 0.22, 0.12), roughness=0.45, metallic=0.9)
    iron = material("WroughtIron", (0.12, 0.11, 0.11), roughness=0.55, metallic=0.8)
    wood = material("HandleWood", (0.42, 0.25, 0.13), roughness=0.7)
    potion = material("Potion", (0.2, 0.95, 0.45), roughness=0.2, emission=(0.25, 1.0, 0.45), strength=2.6)
    swirl = material("Swirl", (0.75, 1.0, 0.55), roughness=0.2, emission=(0.8, 1.0, 0.6), strength=4.0)
    body = sphere("Body", copper, 0.42, (0, 0, 0.5), scale=(1.0, 1.0, 0.78), segments=28, rings=16, smooth=False)
    hammer(body)
    torus("Rim", copper, 0.39, 0.035, (0, 0, 0.8), major_segments=32, smooth=True)
    # Engraved band of studs around the belly.
    torus("Band", dark_copper, 0.415, 0.018, (0, 0, 0.55), major_segments=32)
    for k in range(12):
        a = k * math.tau / 12
        sphere("Stud%d" % k, dark_copper, 0.02, (math.cos(a) * 0.43, math.sin(a) * 0.43, 0.55), segments=8, rings=5)
    # Glowing potion surface with a bright swirl.
    cylinder("Potion", potion, 0.36, 0.02, (0, 0, 0.76), vertices=28)
    torus("Swirl1", swirl, 0.2, 0.012, (0.03, 0.02, 0.775), major_segments=20, minor_segments=5)
    torus("Swirl2", swirl, 0.1, 0.01, (-0.04, -0.02, 0.778), major_segments=16, minor_segments=5)
    # Three wrought-iron claw feet.
    for k in range(3):
        a = k * math.tau / 3 + 0.3
        x, y = math.cos(a), math.sin(a)
        leg = cylinder("Leg%d" % k, iron, 0.03, 0.32, (x * 0.27, y * 0.27, 0.17), vertices=8, radius_top=0.045,
                       rotation=(-y * 0.35, x * 0.35, 0), smooth=False)
        for c in range(3):
            ca = a + (c - 1) * 0.5
            sphere("Claw%d%d" % (k, c), iron, 0.028, (x * 0.33 + math.cos(ca) * 0.04, y * 0.33 + math.sin(ca) * 0.04, 0.02),
                   scale=(1.4, 1.0, 0.6), segments=8, rings=5, smooth=False)
    # Wooden handles held by iron brackets on both sides.
    for side in (-1, 1):
        for bracket in (-1, 1):
            cylinder("Bracket%d%d" % (side, bracket), iron, 0.012, 0.12, (side * 0.45, bracket * 0.09, 0.76), vertices=6,
                     rotation=(0, math.radians(90), 0))
        cylinder("Handle%d" % side, wood, 0.028, 0.24, (side * 0.51, 0, 0.76), vertices=10, rotation=(math.radians(90), 0, 0))
    export("hero_copper_cauldron.glb")


# ---------------------------------------------------------------- alembic ----

def alembic():
    reset()
    oak = material("Oak", (0.36, 0.22, 0.12), roughness=0.7)
    brass = material("Brass", (0.85, 0.62, 0.28), roughness=0.3, metallic=0.9)
    copper = material("Copper", (0.8, 0.42, 0.22), roughness=0.35, metallic=0.95)
    glass = material("Glass", (0.88, 0.95, 1.0), roughness=0.05, alpha=0.3)
    amber = material("AmberLiquid", (1.0, 0.6, 0.15), roughness=0.2, emission=(1.0, 0.55, 0.15), strength=2.2)
    distillate = material("Distillate", (0.55, 0.95, 0.8), roughness=0.2, emission=(0.45, 1.0, 0.75), strength=1.6)
    flame = material("BurnerGlow", (1.0, 0.65, 0.25), roughness=0.5, emission=(1.0, 0.55, 0.15), strength=6.0)
    # Small oak bench.
    box("Top", oak, (0.95, 0.42, 0.05), (0, 0, 0.75))
    for x in (-0.43, 0.43):
        for y in (-0.17, 0.17):
            box("Leg", oak, (0.05, 0.05, 0.73), (x, y, 0.365))
    box("Shelf", oak, (0.86, 0.34, 0.03), (0, 0, 0.2))
    # Burner and the boiling flask on its tripod (left).
    cylinder("Burner", brass, 0.06, 0.08, (-0.28, 0, 0.815), vertices=12, radius_top=0.045)
    sphere("Flame", flame, 0.03, (-0.28, 0, 0.88), scale=(1, 1, 1.8), segments=10, rings=6)
    for k in range(3):
        a = k * math.tau / 3
        cylinder("Tripod%d" % k, brass, 0.008, 0.2, (-0.28 + math.cos(a) * 0.08, math.sin(a) * 0.08, 0.875), vertices=6)
    torus("Ring", brass, 0.085, 0.008, (-0.28, 0, 0.975), major_segments=16, minor_segments=5)
    sphere("FlaskA", glass, 0.11, (-0.28, 0, 1.07))
    sphere("LiquidA", amber, 0.095, (-0.28, 0, 1.05), scale=(1, 1, 0.7))
    cylinder("NeckA", glass, 0.025, 0.16, (-0.28, 0, 1.24), radius_top=0.02)
    # The vapour tube up and over to the condenser.
    cylinder("TubeUp", copper, 0.012, 0.12, (-0.28, 0, 1.36), vertices=8)
    cylinder("TubeOver", copper, 0.012, 0.3, (-0.13, 0, 1.4), vertices=8, rotation=(0, math.radians(80), 0))
    # The coiled copper condenser on a brass stand (middle).
    cylinder("Stand", brass, 0.015, 0.62, (0.04, -0.1, 1.08), vertices=8)
    for k in range(6):
        torus("Coil%d" % k, copper, 0.07, 0.012, (0.04, 0, 1.33 - k * 0.07), rotation=(math.radians(8), 0, 0),
              major_segments=16, minor_segments=6)
    cylinder("TubeDown", copper, 0.012, 0.18, (0.17, 0, 0.97), vertices=8, rotation=(0, math.radians(-35), 0))
    # The receiving flask (right).
    sphere("FlaskB", glass, 0.085, (0.28, 0, 0.865))
    sphere("LiquidB", distillate, 0.072, (0.28, 0, 0.85), scale=(1, 1, 0.55))
    cylinder("NeckB", glass, 0.022, 0.1, (0.28, 0, 0.98), radius_top=0.018)
    # Jars on the low shelf.
    for k, tint in enumerate([(0.6, 0.9, 0.5), (0.9, 0.6, 0.9), (0.6, 0.8, 1.0)]):
        cylinder("Jar%d" % k, material("JarFill%d" % k, tint, emission=tint, strength=0.6), 0.04, 0.12, (-0.25 + k * 0.25, 0.05, 0.275), vertices=10)
    export("alchemical_alembic.glb")


# ----------------------------------------------------------- herb station ----

def herb_station():
    reset()
    oak = material("Oak", (0.4, 0.25, 0.14), roughness=0.7)
    tray_wood = material("Tray", (0.55, 0.36, 0.2), roughness=0.65)
    stone = material("CarvedStone", (0.56, 0.54, 0.5), roughness=0.95)
    dark_stone = material("StoneInside", (0.32, 0.3, 0.28), roughness=1.0)
    leaves = material("CrushedLeaves", (0.35, 0.9, 0.4), roughness=0.6, emission=(0.35, 1.0, 0.45), strength=1.6)
    pestle_wood = material("Pestle", (0.62, 0.45, 0.28), roughness=0.6)
    # Round oak stand on three legs.
    cylinder("StandTop", oak, 0.32, 0.05, (0, 0, 0.7), vertices=16)
    for k in range(3):
        a = k * math.tau / 3
        cylinder("Leg%d" % k, oak, 0.025, 0.68, (math.cos(a) * 0.22, math.sin(a) * 0.22, 0.34), vertices=8,
                 rotation=(-math.sin(a) * 0.12, math.cos(a) * 0.12, 0), smooth=False)
    # The tray.
    box("Tray", tray_wood, (0.5, 0.34, 0.02), (0, 0, 0.735))
    for side in (-1, 1):
        box("TrayEdgeX%d" % side, tray_wood, (0.5, 0.015, 0.035), (0, side * 0.17, 0.75))
        box("TrayEdgeY%d" % side, tray_wood, (0.015, 0.34, 0.035), (side * 0.25, 0, 0.75))
    # Carved stone mortar with crushed glowing leaves.
    cylinder("Mortar", stone, 0.1, 0.12, (-0.07, 0, 0.805), vertices=12, radius_top=0.115, smooth=False)
    torus("MortarLip", stone, 0.105, 0.015, (-0.07, 0, 0.865), major_segments=16, minor_segments=6)
    for k in range(4):
        torus("Carving%d" % k, dark_stone, 0.103, 0.004, (-0.07, 0, 0.775 + k * 0.022), major_segments=12, minor_segments=4)
    cylinder("Inside", dark_stone, 0.088, 0.01, (-0.07, 0, 0.855), vertices=12)
    for k in range(9):
        a = k * 2.4
        sphere("Leaf%d" % k, leaves, 0.025, (-0.07 + math.cos(a) * 0.05, math.sin(a) * 0.05, 0.865),
               scale=(1.4, 0.8, 0.35), segments=6, rings=4, smooth=False)
    cylinder("Pestle", pestle_wood, 0.016, 0.24, (-0.03, 0.03, 0.93), vertices=10, radius_top=0.024,
             rotation=(math.radians(-25), math.radians(20), 0))
    # Three little spice bowls.
    for k, tint in enumerate([(0.85, 0.35, 0.2), (0.95, 0.8, 0.3), (0.6, 0.4, 0.8)]):
        x, y = 0.12, -0.1 + k * 0.1
        cylinder("Bowl%d" % k, stone, 0.035, 0.03, (x, y, 0.76), vertices=10, radius_top=0.042)
        sphere("Spice%d" % k, material("Spice%d" % k, tint, roughness=0.9), 0.034, (x, y, 0.775), scale=(1, 1, 0.35), segments=8, rings=4)
    export("herb_mortar_station.glb")


# ------------------------------------------------------------ witch-cat ----

def witch_cat():
    reset()
    white = material("WhiteFur", (0.96, 0.93, 0.87), roughness=0.9)
    ginger = material("GingerFur", (0.92, 0.55, 0.22), roughness=0.9)
    black = material("BlackFur", (0.14, 0.12, 0.12), roughness=0.9)
    pink = material("Pink", (0.95, 0.6, 0.65), roughness=0.8)
    felt = material("HatFelt", (0.32, 0.17, 0.45), roughness=0.9)
    goldm = material("Gold", (1.0, 0.78, 0.3), roughness=0.25, metallic=1.0)
    star = material("Star", (1.0, 0.85, 0.4), emission=(1.0, 0.8, 0.35), strength=1.5)
    # The curled body, its calico patches, the tail wrapped around.
    sphere("Body", white, 0.16, (0, 0, 0.09), scale=(1.25, 1.0, 0.6), segments=12, rings=8, smooth=False)
    sphere("PatchGinger", ginger, 0.1, (0.07, 0.05, 0.14), scale=(1.2, 1.0, 0.45), segments=10, rings=6, smooth=False)
    sphere("PatchBlack", black, 0.08, (-0.09, 0.07, 0.13), scale=(1.1, 0.9, 0.45), segments=10, rings=6, smooth=False)
    tail = torus("Tail", ginger, 0.17, 0.03, (0.02, 0, 0.04), major_segments=14, minor_segments=6, smooth=False)
    # The head resting on the paws, eyes closed.
    sphere("Head", white, 0.085, (-0.16, -0.08, 0.1), scale=(1.0, 1.0, 0.9), segments=10, rings=7, smooth=False)
    sphere("HeadPatch", ginger, 0.06, (-0.13, -0.05, 0.15), scale=(1.0, 1.0, 0.6), segments=8, rings=5, smooth=False)
    for side in (-1, 1):
        cylinder("Ear%d" % side, ginger if side > 0 else black, 0.03, 0.05, (-0.16 + side * 0.045, -0.06, 0.18), vertices=4,
                 radius_top=0.0, rotation=(0, side * 0.3, 0), smooth=False)
        box("EyeClosed%d" % side, black, (0.025, 0.004, 0.004), (-0.16 + side * 0.03, -0.158, 0.11))
        sphere("Paw%d" % side, white, 0.03, (-0.12 + side * 0.05, -0.15, 0.025), scale=(1.0, 1.4, 0.6), segments=8, rings=5, smooth=False)
    sphere("Nose", pink, 0.008, (-0.16, -0.163, 0.095), segments=6, rings=4)
    # Golden collar and its bell.
    torus("Collar", goldm, 0.055, 0.008, (-0.14, -0.04, 0.06), rotation=(math.radians(70), 0, 0), major_segments=14, minor_segments=5)
    sphere("Bell", goldm, 0.016, (-0.14, -0.1, 0.035), segments=8, rings=6)
    # The tiny pointed wizard hat, a little askew, with a star.
    cylinder("HatBrim", felt, 0.07, 0.008, (-0.16, -0.07, 0.185), vertices=14, rotation=(0.2, 0.25, 0))
    cylinder("HatCone", felt, 0.042, 0.13, (-0.155, -0.065, 0.25), vertices=10, radius_top=0.0, rotation=(0.25, 0.35, 0), smooth=False)
    sphere("HatStar", star, 0.012, (-0.17, -0.11, 0.24), segments=6, rings=4)
    export("familiar_witch_cat.glb")


cauldron()
alembic()
herb_station()
witch_cat()
print("ALL DONE")
