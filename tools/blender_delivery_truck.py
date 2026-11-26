"""Phase 7 delivery truck and supply crate (Blender 4.2).

    blender --background --factory-startup --python tools/blender_delivery_truck.py -- [<id> ...]

Ids (none = all):
  delivery_truck  the shop's little sage-green box truck: cargo box with a
                  brass name band and rear doors, rounded cab, dark glass,
                  brass grille, warm headlights. Objects: "Body" (one mesh),
                  "Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR" (origins on
                  their axles, Godot spins them while driving) and the
                  "Exhaust" empty at the tail pipe (Godot's smoke puffs).
                  Front towards Godot +Z. Origin on the ground, centre.
                  About 1.5 x 1.75 x 3.4 m. -> assets/models/vehicles/
  supply_crate    a slatted wooden supply crate with straw peeking out and a
                  stencilled brass corner. Origin at its bottom centre.
                  -> assets/models/props/
Every object is beveled, UV unwrapped and kept under its triangle budget
(the whole truck under 3,000).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402  (helpers only)
import bpy  # noqa: E402

BUDGETS = {"delivery_truck": 2900, "supply_crate": 800}
FOLDERS = {"delivery_truck": "vehicles", "supply_crate": "props"}
WHEEL_R = 0.3


def mats():
    return {
        "paint": uj.mat("SagePaint", "#7fa086", 0.35),
        "cream": uj.mat("CreamRoof", "#f1ead9", 0.4),
        "glass": uj.mat("DarkGlass", "#1d262c", 0.08),
        "tyre": uj.mat("Tyre", "#161618", 0.9),
        "chrome": uj.mat("Chrome", "#cfd1d4", 0.22, 0.85),
        "brass": uj.mat("BrushedBrass", "#c9a24e", 0.32, 0.95),
        "chassis": uj.mat("Chassis", "#2a2b2e", 0.6, 0.4),
        "lamp": uj.mat("Headlamp", "#fff1c9", 0.2, emit="#ffe2a0", strength=1.5),
        "wood": uj.mat("CrateWood", "#b98a5a", 0.75),
        "wood_dark": uj.mat("CrateWoodDark", "#8a6240", 0.8),
        "straw": uj.mat("Straw", "#e3c46e", 0.9),
    }


def bbox(name, size, at, material, bevel=0.02, rot=(0, 0, 0)):
    return uj.polish(uj.box(name, size, at, material, rot=rot), bevel=bevel)


# Godot +Z (front) is Blender -Y.
def build_delivery_truck(m):
    body = []
    # Chassis and cargo box (rear), cab (front).
    body.append(bbox("Chassis", (1.36, 3.1, 0.22), (0, 0.05, 0.42), m["chassis"], 0.03))
    body.append(bbox("Cargo", (1.5, 2.0, 1.22), (0, 0.55, 1.14), m["paint"], 0.05))
    body.append(bbox("Roof", (1.52, 2.02, 0.07), (0, 0.55, 1.78), m["cream"], 0.025))
    for side in (-1, 1):
        body.append(bbox("NameBand", (0.02, 1.6, 0.2), (side * 0.76, 0.55, 1.2), m["brass"], 0.006))
        body.append(bbox("Window", (0.02, 0.5, 0.36), (side * 0.715, -0.98, 1.08), m["glass"], 0.01))
        body.append(bbox("Mirror", (0.06, 0.1, 0.14), (side * 0.78, -1.25, 1.02), m["chassis"], 0.01))
    body.append(bbox("RearDoorSeam", (0.03, 0.02, 1.1), (0, 1.56, 1.12), m["chassis"], 0.005))
    body.append(bbox("RearHandle", (0.22, 0.03, 0.04), (0, 1.57, 1.0), m["chrome"], 0.008))
    body.append(bbox("Cab", (1.42, 0.95, 0.82), (0, -0.95, 0.92), m["paint"], 0.09))
    body.append(bbox("CabRoof", (1.38, 0.7, 0.1), (0, -0.88, 1.36), m["cream"], 0.04))
    body.append(bbox("Windshield", (1.24, 0.03, 0.42), (0, -1.4, 1.12), m["glass"], 0.01, rot=(math.radians(-18), 0, 0)))
    body.append(bbox("Grille", (0.7, 0.03, 0.22), (0, -1.43, 0.72), m["brass"], 0.01))
    body.append(bbox("Bumper", (1.46, 0.08, 0.12), (0, -1.47, 0.5), m["chrome"], 0.02))
    body.append(bbox("RearBumper", (1.46, 0.08, 0.1), (0, 1.6, 0.5), m["chassis"], 0.02))
    for side in (-1, 1):
        lamp = uj.lathe("Headlamp", [(0.08, 0.0), (0.085, 0.02), (0.06, 0.035)], m["lamp"], segs=10, top=True)
        lamp.location = (side * 0.52, -1.44, 0.82)
        lamp.rotation_euler = (math.radians(90), 0, 0)
        body.append(lamp)
        # Wheel arches.
        for y in (-0.95, 1.0):
            body.append(bbox("Arch", (0.06, 0.78, 0.1), (side * 0.72, y, 0.68), m["chassis"], 0.02))
    pipe = uj.tube("Pipe", [(-0.5, 1.45, 0.34), (-0.5, 1.66, 0.34)], 0.035, 0.035, m["chrome"], sides=8)
    body.append(pipe)
    out = uj.join(body, "Body")
    # Wheels: their own objects, origin on the axle, axle along X.
    wheels = []
    for name, x, y in (("Wheel_FL", -0.72, -0.95), ("Wheel_FR", 0.72, -0.95), ("Wheel_RL", -0.72, 1.0), ("Wheel_RR", 0.72, 1.0)):
        tyre = uj.lathe(name, [(WHEEL_R * 0.6, -0.11), (WHEEL_R, -0.1), (WHEEL_R * 1.02, 0.0), (WHEEL_R, 0.1), (WHEEL_R * 0.6, 0.11)], m["tyre"], segs=16, top=True)
        hub = uj.lathe("Hub", [(WHEEL_R * 0.55, 0.112), (WHEEL_R * 0.3, 0.13)], m["brass"], segs=12, top=True, bottom=False)
        hub.scale = (1, 1, 1 if x > 0 else -1)
        wheel = uj.join([tyre, hub], name)
        wheel.rotation_euler = (0, math.radians(90), 0)
        bpy.ops.object.select_all(action="DESELECT")
        wheel.select_set(True)
        bpy.context.view_layer.objects.active = wheel
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        wheel.location = (x, y, WHEEL_R)
        wheels.append(wheel)
    exhaust = bpy.data.objects.new("Exhaust", None)
    exhaust.location = (-0.5, 1.68, 0.34)
    bpy.context.scene.collection.objects.link(exhaust)
    return [out] + wheels


def build_supply_crate(m):
    parts = []
    w, d, h = 0.6, 0.44, 0.4
    # Corner posts, horizontal slats on every side, a bottom.
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts.append(bbox("Post", (0.05, 0.05, h), (sx * (w / 2 - 0.025), sy * (d / 2 - 0.025), h / 2), m["wood_dark"], 0.008))
    for k in range(3):
        z = 0.07 + k * 0.13
        for sy in (-1, 1):
            parts.append(bbox("Slat", (w - 0.02, 0.02, 0.1), (0, sy * (d / 2 - 0.01), z), m["wood"], 0.006))
        for sx in (-1, 1):
            parts.append(bbox("Slat", (0.02, d - 0.06, 0.1), (sx * (w / 2 - 0.01), 0, z), m["wood"], 0.006))
    parts.append(bbox("Bottom", (w - 0.04, d - 0.04, 0.02), (0, 0, 0.012), m["wood_dark"], 0.004))
    # Straw peeking out and a lid leaning half open.
    parts.append(uj.blob("Straw", (0, 0, h - 0.02), (w * 0.42, d * 0.4, 0.07), m["straw"], segs=10, rings=5))
    parts.append(bbox("Lid", (w, 0.24, 0.02), (0, -d / 2 + 0.06, h + 0.06), m["wood"], 0.006, rot=(math.radians(-25), 0, 0)))
    parts.append(bbox("Corner", (0.07, 0.006, 0.07), (w / 2 - 0.06, -d / 2 - 0.002, h - 0.08), m["brass"], 0.002))
    return [uj.join(parts, "supply_crate")]


BUILDERS = {"delivery_truck": build_delivery_truck, "supply_crate": build_supply_crate}


def tris_of(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def unwrap(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def decimate_to(obj, target):
    n = tris_of(obj)
    if n <= target:
        return
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    d = obj.modifiers.new("Budget", "DECIMATE")
    d.decimate_type = "COLLAPSE"
    d.ratio = max(0.05, (target - 2) / n)
    bpy.ops.object.modifier_apply(modifier=d.name)


def export(asset_id):
    path = os.path.join(uj.MODELS, FOLDERS[asset_id], asset_id + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    detail = ", ".join("%s %d" % (o.name, tris_of(o)) for o in meshes)
    print("EXPORTED", asset_id, sum(tris_of(o) for o in meshes), "triangles (", detail, ")", os.path.getsize(path) // 1024, "KB")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    wanted = [a for a in args if not a.startswith("--")] or list(BUILDERS)
    for asset_id in wanted:
        uj.new_scene()
        objs = BUILDERS[asset_id](mats())
        meshes = [o for o in objs if o.type == "MESH"]
        wheel_tris = sum(tris_of(o) for o in meshes if o.name.startswith("Wheel"))
        for o in meshes:
            if not o.name.startswith("Wheel"):
                # Origin back on the ground at the centre (join keeps the first part's).
                bpy.context.scene.cursor.location = (0, 0, 0)
                bpy.ops.object.select_all(action="DESELECT")
                o.select_set(True)
                bpy.context.view_layer.objects.active = o
                bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
                decimate_to(o, BUDGETS[asset_id] - wheel_tris)
            unwrap(o)
        export(asset_id)


if __name__ == "__main__":
    main()
