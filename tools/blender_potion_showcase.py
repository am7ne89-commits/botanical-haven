"""Renders a presentation image of the six Botanical Haven potion bottles
(for sharing with a client): the .glb files from assets/models/ in a row on
a wooden shelf, warm studio light, a name under each. Run from the project
root:

    blender --background --factory-startup --python tools/blender_potion_showcase.py -- <output.png>
"""
import math
import os
import sys

import bpy

MODELS = os.path.join(os.getcwd(), "assets", "models")
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.join(os.getcwd(), "potion_showcase.png")
BOTTLES = [
    ("potion_emerald_healing", "Emerald Healing Flask"),
    ("potion_starlight_crescent", "Starlight Crescent Vial"),
    ("potion_dragon_fire", "Dragon-Fire Elixir"),
    ("potion_moonflower_nectar", "Moonflower Nectar"),
    ("potion_shadow_mist", "Shadow-Mist Jar"),
    ("potion_golden_phoenix", "Golden Phoenix Tonic"),
]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
scene.render.resolution_x = 1920
scene.render.resolution_y = 1080
scene.render.film_transparent = False
try:
    scene.eevee.use_bloom = True
except Exception:
    pass
scene.view_settings.view_transform = "AgX" if "AgX" in [v.identifier for v in bpy.types.ColorManagedViewSettings.bl_rna.properties["view_transform"].enum_items] else "Filmic"

# Warm dark background.
world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.035, 0.03, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0


def mat(name, color, roughness=0.6, metallic=0.0, emission=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission:
        key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key].default_value = (*emission, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


# The shelf and the back wall.
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, -0.025))
shelf = bpy.context.active_object
shelf.scale = (2.4, 0.45, 0.05)
shelf.data.materials.append(mat("Oak", (0.38, 0.22, 0.12), 0.55))
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0.3, 0.6), rotation=(math.radians(90), 0, 0))
wall = bpy.context.active_object
wall.scale = (4, 2, 1)
wall.data.materials.append(mat("Wall", (0.09, 0.06, 0.05), 0.9))

spacing = 0.31
for i, (file_id, title) in enumerate(BOTTLES):
    x = (i - (len(BOTTLES) - 1) / 2) * spacing
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, file_id + ".glb"))
    for obj in set(bpy.data.objects) - before:
        if obj.parent is None:
            obj.location.x += x
            obj.rotation_euler.z += math.radians(-15)
    bpy.ops.object.text_add(location=(x, -0.231, -0.032), rotation=(math.radians(90), 0, 0))
    text = bpy.context.active_object
    text.data.body = title
    text.data.align_x = "CENTER"
    text.data.size = 0.019
    text.data.materials.append(mat("Label%d" % i, (1.0, 0.85, 0.55), emission=(1.0, 0.85, 0.55), strength=1.5))

# Title.
bpy.ops.object.text_add(location=(0, 0.25, 0.62), rotation=(math.radians(90), 0, 0))
title = bpy.context.active_object
title.location = (0, 0.25, 0.5)
title.data.body = "Botanical Haven  -  Potion Collection"
title.data.align_x = "CENTER"
title.data.size = 0.075
title.data.materials.append(mat("Title", (1.0, 0.82, 0.45), emission=(1.0, 0.75, 0.35), strength=2.0))

# Lights: a warm key, a cool rim, a soft fill.
for name, kind, loc, energy, color, size in [
        ("Key", "AREA", (-0.8, -1.2, 1.2), 22, (1.0, 0.85, 0.7), 1.2),
        ("Rim", "AREA", (1.0, 0.6, 0.9), 18, (0.6, 0.75, 1.0), 1.0),
        ("Fill", "AREA", (0.6, -1.4, 0.4), 4, (1.0, 0.95, 0.9), 2.0)]:
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    data.size = size
    light = bpy.data.objects.new(name, data)
    light.location = loc
    scene.collection.objects.link(light)
    direction = -light.location
    light.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

cam_data = bpy.data.cameras.new("Camera")
cam_data.lens = 40
camera = bpy.data.objects.new("Camera", cam_data)
camera.location = (0, -2.2, 0.42)
camera.rotation_euler = (math.radians(84), 0, 0)
scene.collection.objects.link(camera)
scene.camera = camera

scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("RENDERED", OUT)
