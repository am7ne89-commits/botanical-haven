"""Urban Jungle look for the Elite Wizard (assets/models/creatures/
npc_elite_wizard.glb, KayKit Mage, CC0): the pointed hat goes, his own
modern short hair stays, and a light botanical accessory is added: a sprig
of three glossy leaves and a small cream flower tucked above the right
ear, skinned to the head bone so it follows every animation.
Run from the project root:

    blender --background --factory-startup --python tools/blender_elite_wizard_modern.py
"""
import math
import os

import bpy
from mathutils import Matrix, Vector

PATH = os.path.join(os.getcwd(), "assets", "models", "creatures", "npc_elite_wizard.glb")


def mat(name, color, rough=0.5, emit=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


def ellipsoid(name, centre, radii, axes, material, segs=12, rings=7):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0)
    o = bpy.context.active_object
    o.name = name
    basis = Matrix((axes[0] * radii[0], axes[1] * radii[1], axes[2] * radii[2])).transposed()
    o.matrix_world = Matrix.Translation(centre) @ basis.to_4x4()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(material)
    return o


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=PATH)
    rig = bpy.data.objects["Rig"]
    hat = bpy.data.objects.get("Mage_Hat")
    if hat:
        bpy.data.objects.remove(hat, do_unlink=True)
    # Import helpers (bone display shapes) never ship.
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o, do_unlink=True)
    leaf_m = mat("SprigLeaf", (0.18, 0.42, 0.2), 0.35, (0.2, 0.5, 0.25), 0.15)
    vein_m = mat("SprigVein", (0.55, 0.75, 0.4), 0.5)
    petal_m = mat("SprigPetal", (0.98, 0.93, 0.84), 0.45, (1.0, 0.95, 0.85), 0.2)
    heart_m = mat("SprigHeart", (0.98, 0.78, 0.3), 0.4, (1.0, 0.8, 0.3), 0.6)
    # Above the right ear (the character faces -Y), on the hair's surface.
    base = Vector((0.43, -0.08, 1.86))
    out = Vector((1.0, -0.2, 0.25)).normalized()
    parts = []
    for k, (tilt, length) in enumerate(((-0.55, 0.2), (0.05, 0.24), (0.6, 0.19))):
        d = (Vector((0, -math.sin(tilt) * 0.6, math.cos(tilt))) + out * 0.25).normalized()
        side = d.cross(out).normalized()
        centre = base + d * length * 0.55 + out * 0.03
        parts.append(ellipsoid("Leaf", centre, (length * 0.5, 0.012, length * 0.2), (d, out, side), leaf_m))
        parts.append(ellipsoid("Vein", centre + out * 0.011, (length * 0.45, 0.003, 0.006), (d, out, side), vein_m, 6, 3))
    flower = base + out * 0.06 + Vector((0, -0.07, 0.02))
    for k in range(5):
        a = k * math.tau / 5
        p = Vector((0, math.cos(a), math.sin(a)))
        petal_dir = (p - out * p.dot(out)).normalized()
        parts.append(ellipsoid("Petal", flower + petal_dir * 0.045, (0.045, 0.012, 0.03), (petal_dir, out, petal_dir.cross(out).normalized()),
                               petal_m, 10, 5))
    parts.append(ellipsoid("Heart", flower + out * 0.012, (0.022, 0.016, 0.022), (Vector((0, 1, 0)), out, Vector((0, 0, 1))), heart_m, 8, 5))
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    sprig = bpy.context.active_object
    sprig.name = "Mage_LeafSprig"
    # Skinned to the head bone.
    group = sprig.vertex_groups.new(name="head")
    group.add(list(range(len(sprig.data.vertices))), 1.0, "REPLACE")
    sprig.parent = rig
    modifier = sprig.modifiers.new("Armature", "ARMATURE")
    modifier.object = rig
    print("SPRIG", len(sprig.data.polygons), "faces")
    options = {"filepath": PATH, "export_format": "GLB", "use_selection": False, "export_apply": False, "export_yup": True,
               "export_animations": True, "export_skins": True, "export_animation_mode": "ACTIONS", "export_texcoords": True,
               "export_normals": True, "export_image_format": "AUTO"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    print("EXPORTED", PATH, os.path.getsize(PATH) // 1024, "KB")


main()
