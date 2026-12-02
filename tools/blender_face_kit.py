"""Sculpted face parts for the shop's people (Blender 4.2, background export).

    blender --background --factory-startup --python tools/blender_face_kit.py

One glb, assets/models/characters/face_kit.glb, with separate pieces that
Visitor (scripts/visitor.gd) puts on every head, each centred on its origin
and facing Godot's +Z:
  Eye        a glossy white with a domed iris ("Iris", recoloured per
             person), a pupil, a two-point catch-light and a thin dark rim
  Lid        the upper eyelid with its lash line ("Skin" recoloured, "Lash")
  Brow       a tapered, arched eyebrow ("Brow", recoloured to the hair)
  MouthNeutral, MouthSmile, MouthO, MouthSad, MouthThinking
             soft lips for each expression ("Lips")
  Blush      a soft round cheek ("Blush", translucent)
About 1,500 triangles in all, smooth shading.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "models", "characters", "face_kit.glb")


def G(x, y, z):
    """Godot coordinates (Y up, +Z forward) to Blender's (Z up, -Y forward)."""
    return (x, -z, y)


def ellipsoid(name, at, radii, material, segs=20, rings=12):
    """Radii in Godot axes (x, y, z)."""
    return uj.blob(name, G(*at), (radii[0], radii[2], radii[1]), material, segs=segs, rings=rings)


def arc(name, points, r0, r1, material, sides=8):
    return uj.tube(name, [G(*p) for p in points], r0, r1, material, sides=sides, cap=True)


def curve(left, mid, right, n=12):
    return uj.bezier(left, mid, right, n)


def smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def build():
    uj.new_scene()
    white = uj.mat("EyeWhite", "#fbf8f2", 0.18)
    iris = uj.mat("Iris", "#6b4a2b", 0.25)
    pupil = uj.mat("Pupil", "#120d0c", 0.15)
    shine = uj.mat("Shine", "#ffffff", 0.05, emit="#ffffff", strength=1.5)
    rim = uj.mat("EyeRim", "#3a2620", 0.5)
    skin = uj.mat("Skin", "#f0c7a6", 0.65)
    lash = uj.mat("Lash", "#1d1513", 0.5)
    brow = uj.mat("Brow", "#4a3122", 0.8)
    lips = uj.mat("Lips", "#b9585a", 0.4)
    blush = uj.mat("Blush", "#ff8c8c", 0.9, alpha=0.4)

    # The eye: a flattened glossy white, the iris and pupil domed on its
    # front, catch-lights, a fine dark rim round the edge.
    eye = [ellipsoid("White", (0, 0, 0), (0.03, 0.034, 0.016), white),
           ellipsoid("Iris", (0, -0.002, 0.012), (0.019, 0.021, 0.006), iris),
           ellipsoid("Pupil", (0, -0.002, 0.0165), (0.0095, 0.0105, 0.0035), pupil, segs=14, rings=8),
           ellipsoid("Shine", (0.008, 0.008, 0.0195), (0.0045, 0.0045, 0.0018), shine, segs=10, rings=6),
           ellipsoid("Shine2", (-0.006, -0.009, 0.019), (0.0022, 0.0022, 0.001), shine, segs=8, rings=4)]
    ring = [(math.cos(a) * 0.0305, math.sin(a) * 0.0345, 0.004) for a in (i / 24 * math.tau for i in range(25))]
    eye.append(arc("Rim", ring, 0.0016, 0.0016, rim, sides=5))
    smooth(uj.join(eye, "Eye"))

    # The upper lid: a skin crescent over the top of the eye, the lash line
    # along its edge, flicking out at the corner.
    lid_points = [(math.cos(a) * 0.033, 0.006 + math.sin(a) * 0.03, 0.012) for a in (math.radians(d) for d in range(10, 171, 16))]
    lid = [arc("LidFold", lid_points, 0.007, 0.007, skin, sides=8)]
    lash_points = [(math.cos(a) * 0.032, 0.002 + math.sin(a) * 0.026, 0.017) for a in (math.radians(d) for d in range(0, 181, 12))]
    lid.append(arc("LashLine", lash_points, 0.0028, 0.0022, lash, sides=6))
    lid.append(arc("Flick", [(0.031, 0.004, 0.017), (0.04, 0.011, 0.015), (0.046, 0.016, 0.012)], 0.0022, 0.0006, lash, sides=5))
    smooth(uj.join(lid, "Lid"))

    # The eyebrow: thick at the inner end, arched, tapering outwards (the
    # right one is mirrored by Visitor).
    smooth(arc("Brow", curve((-0.026, -0.004, 0.0), (0.0, 0.009, 0.004), (0.028, -0.002, -0.003)), 0.0065, 0.0025, brow, sides=8))

    # Mouths: soft lips along a curve, a little fuller in the middle.
    def lips_along(name, left, mid, right, fullness=0.0055):
        pts = curve(left, mid, right, 14)
        objs = []
        for i in range(len(pts) - 1):
            t = (i + 0.5) / (len(pts) - 1)
            r = 0.0025 + fullness * math.sin(math.pi * t)
            objs.append(uj.tube(name + "Seg", [G(*pts[i]), G(*pts[i + 1])], r, r, lips, sides=8))
        return smooth(uj.join(objs, name))

    lips_along("MouthNeutral", (-0.026, 0.0, 0.0), (0.0, -0.003, 0.004), (0.026, 0.0, 0.0), 0.0035)
    lips_along("MouthSmile", (-0.03, 0.008, -0.002), (0.0, -0.012, 0.005), (0.03, 0.008, -0.002), 0.004)
    lips_along("MouthSad", (-0.026, -0.008, 0.0), (0.0, 0.006, 0.004), (0.026, -0.008, 0.0), 0.003)
    lips_along("MouthThinking", (-0.02, 0.003, 0.0), (0.004, -0.001, 0.004), (0.022, -0.006, 0.0), 0.003)
    o_ring = [(math.cos(a) * 0.012, math.sin(a) * 0.015, 0.002) for a in (i / 20 * math.tau for i in range(21))]
    o = [arc("ORing", o_ring, 0.0045, 0.0045, lips, sides=8),
         ellipsoid("OInside", (0, 0, -0.002), (0.011, 0.014, 0.004), uj.mat("MouthInside", "#5a2226", 0.6), segs=12, rings=6)]
    smooth(uj.join(o, "MouthO"))

    smooth(ellipsoid("Blush", (0, 0, 0), (0.026, 0.016, 0.008), blush, segs=12, rings=6))

    for obj in bpy.context.scene.objects:
        bpy.context.view_layer.objects.active = obj
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    options = {"filepath": OUT, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    print("EXPORTED face_kit", sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons), "triangles (",
          ", ".join(o.name for o in meshes), ")")


if __name__ == "__main__":
    build()
