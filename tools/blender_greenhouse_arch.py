"""Phase 4 greenhouse architecture and storytelling props (Blender 4.2).

    blender --background --factory-startup --python tools/blender_greenhouse_arch.py -- [<id> ...]

Ids (none = all), each one joined mesh (one surface per material), UV
unwrapped, beveled, kept under its triangle budget:
  roof_truss          oak and wrought-iron king-post truss for the big shop's
                      cathedral roof: spans 16.6 m (Blender Y), rises 2.45 m.
                      Origin at the middle of its bottom chord (bottom face).
                      -> assets/models/architecture/
  brass_floor_trim    a 2 m brass divider strip laid flat along X, with
                      countersunk screws. Origin at its bottom centre.
                      -> assets/models/architecture/
  contact_shadow      a flat 24-sided disc of radius 0.5 with radial UVs
                      (Godot paints a soft multiply gradient on it).
                      -> assets/models/architecture/
  terracotta_pot_stack, brass_hose_coil, botanical_journal
                      storytelling props for the potting and alchemy
                      tables. Origin at the bottom centre. -> assets/models/props/
The truss follows tools/build_room_xl.py: walls 4 m, ridge 6.5 m, ridge
along X, 18 m span; Godot sets it at y = 3.94 under every tie beam.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_urban_jungle as uj  # noqa: E402  (helpers only)
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

BUDGETS = {"roof_truss": 1800, "brass_floor_trim": 600, "contact_shadow": 100,
           "terracotta_pot_stack": 800, "brass_hose_coil": 800, "botanical_journal": 800}
FOLDERS = {"roof_truss": "architecture", "brass_floor_trim": "architecture", "contact_shadow": "architecture",
           "terracotta_pot_stack": "props", "brass_hose_coil": "props", "botanical_journal": "props"}

# Roof geometry of the big shop (tools/build_room_xl.py), relative to the
# truss origin set 0.06 m under the wall top.
HALF_SPAN = 9.0
RISE = 2.5
BASE_DROP = 0.06


def mats():
    return {
        "oak": uj.mat("TrussOak", "#8a5f3a", 0.55),
        "iron": uj.mat("WroughtIron", "#2a2b2e", 0.42, 0.85),
        "brass": uj.mat("BrushedBrass", "#c9a24e", 0.32, 0.95),
        "terracotta": uj.mat("Terracotta", "#c06a45", 0.85),
        "patina": uj.mat("TerracottaPatina", "#d9d2bd", 0.95),
        "hose": uj.mat("HoseRubber", "#3f6b45", 0.6),
        "leather": uj.mat("Leather", "#6b3a24", 0.55),
        "pages": uj.mat("Parchment", "#efe3c4", 0.8),
        "ink": uj.mat("Ink", "#3b3026", 0.7),
        "ribbon": uj.mat("Ribbon", "#8e2f3a", 0.6),
        "leaf": uj.mat("PressedLeaf", "#6f8f3f", 0.7),
        "shadow": uj.mat("ContactShadow", "#000000", 1.0),
    }


def beam(name, a, b, w, h, material, bevel=0.012):
    """A beveled box from point a to point b (centre line), w wide (X) and h
    deep (perpendicular in the YZ plane)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    o = uj.box(name, (w, d.length, h), (a + b) / 2, material)
    o.rotation_euler = (math.atan2(d.z, d.y), 0, 0)
    return uj.polish(o, bevel=bevel)


def roof_height(y):
    """Underside of the glass above the truss origin at span position y."""
    return RISE * (1.0 - abs(y) / HALF_SPAN) + BASE_DROP


# ---------------------------------------------------------------- assets --

def build_roof_truss(m):
    parts = []
    end = 8.3
    chord = 0.1
    parts.append(beam("Bottom", (0, -end, chord / 2), (0, end, chord / 2), 0.12, chord, m["oak"]))
    for side in (-1, 1):
        lo = Vector((0, side * end, roof_height(side * end) - 0.11))
        hi = Vector((0, 0, roof_height(0) - 0.11))
        parts.append(beam("Rafter", lo, hi, 0.12, 0.12, m["oak"]))
        # Queen posts and diagonal struts in wrought iron.
        for k, d in enumerate((2.6, 5.4)):
            top = roof_height(side * d) - 0.17
            parts.append(uj.tube("Post", [(0, side * d, chord), (0, side * d, top)], 0.022, 0.022, m["iron"], sides=6))
            nxt = 0.0 if k == 0 else 2.6
            parts.append(uj.tube("Strut", [(0, side * d, chord), (0, side * nxt, roof_height(side * nxt) - 0.17)], 0.018, 0.018, m["iron"], sides=6))
        # A scroll ring between the posts (wrought-iron ornament).
        ring = []
        for i in range(17):
            a = 2 * math.pi * i / 16
            ring.append((0, side * 4.0 + math.cos(a) * 0.34, 0.62 + math.sin(a) * 0.34))
        parts.append(uj.tube("Scroll", ring, 0.016, 0.016, m["iron"], sides=5))
        # Brass shoes where the rafter meets the chord.
        parts.append(uj.polish(uj.box("Shoe", (0.15, 0.32, 0.16), (0, side * (end - 0.1), 0.09), m["brass"]), bevel=0.01))
    # King post with a big ring at mid-height (the skylight's medallion).
    parts.append(uj.tube("King", [(0, 0, chord), (0, 0, roof_height(0) - 0.17)], 0.03, 0.03, m["iron"], sides=8))
    ring = []
    for i in range(25):
        a = 2 * math.pi * i / 24
        ring.append((0, math.cos(a) * 0.5, 1.05 + math.sin(a) * 0.5))
    parts.append(uj.tube("Medallion", ring, 0.02, 0.02, m["iron"], sides=6))
    parts.append(uj.polish(uj.box("Boss", (0.14, 0.14, 0.14), (0, 0, 1.05), m["brass"]), bevel=0.02))
    return uj.join(parts, "roof_truss")


def build_brass_floor_trim(m):
    # Cross-section (y, z): a low dome strip 5 cm wide, 1.2 cm high.
    prof = [(-0.025, 0.0), (-0.025, 0.004), (-0.018, 0.010), (0.0, 0.012), (0.018, 0.010), (0.025, 0.004), (0.025, 0.0)]
    n = 6
    verts, faces = [], []
    for i in range(n + 1):
        x = -1.0 + 2.0 * i / n
        for y, z in prof:
            verts.append((x, y, z))
    w = len(prof)
    for i in range(n):
        for j in range(w - 1):
            a = i * w + j
            faces.append((a, a + w, a + w + 1, a + 1))
    for cap, i in ((True, 0), (False, n)):
        ring = [i * w + j for j in range(w)]
        faces.append(tuple(ring if not cap else reversed(ring)))
    parts = [uj.mesh("Strip", verts, faces, [m["brass"]])]
    for x in (-0.85, 0.0, 0.85):
        parts.append(uj.lathe("Screw", [(0.006, 0.011), (0.005, 0.0135)], m["iron"], segs=6, top=True, bottom=False, at=(x, 0, 0)))
    return uj.join(parts, "brass_floor_trim")


def build_contact_shadow(m):
    segs = 24
    verts = [(0, 0, 0.0)] + [(math.cos(2 * math.pi * s / segs) * 0.5, math.sin(2 * math.pi * s / segs) * 0.5, 0.0) for s in range(segs)]
    faces = [(0, 1 + s, 1 + (s + 1) % segs) for s in range(segs)]
    o = uj.mesh("contact_shadow", verts, faces, [m["shadow"]], smooth=False)
    uv = o.data.uv_layers.new(name="UVMap")
    for loop in o.data.loops:
        v = o.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (0.5 + v.x, 0.5 + v.y)
    return o


def build_terracotta_pot_stack(m):
    parts = []
    r, h = 0.11, 0.18
    prof = [(r * 0.72, 0.0), (r * 0.95, h * 0.78), (r * 1.06, h * 0.8), (r * 1.06, h), (r * 0.96, h * 0.86)]
    # Three nested pots, each sitting a little into the one below, tilted.
    z = 0.0
    for k, tilt in enumerate((0.0, 0.08, -0.06)):
        p = uj.lathe("Pot", prof, m["terracotta"], segs=14, at=(0, 0, 0))
        p.location = (0.008 * k, -0.006 * k, z)
        p.rotation_euler = (tilt, tilt * 0.5, k * 0.7)
        parts.append(p)
        parts.append(uj.lathe("Patina", [(r * 1.065, h * 0.84), (r * 1.068, h * 0.96)], m["patina"], segs=14, bottom=False, at=(0, 0, 0)))
        parts[-1].location = p.location
        parts[-1].rotation_euler = p.rotation_euler
        z += h * 0.42
    # A saucer leaning against the stack.
    saucer = uj.lathe("Saucer", [(0.09, 0.0), (0.12, 0.025), (0.115, 0.03)], m["terracotta"], segs=14)
    saucer.location = (0.17, 0.02, 0.1)
    saucer.rotation_euler = (0, 1.2, 0)
    parts.append(saucer)
    out = uj.join(parts, "terracotta_pot_stack")
    return uj.polish(out, bevel=0.003)


def build_brass_hose_coil(m):
    parts = []
    pts = []
    loops, n = 2.6, 46
    for i in range(n + 1):
        t = i / n
        a = 2 * math.pi * loops * t
        r = 0.15 - 0.025 * math.sin(t * math.pi)
        pts.append((math.cos(a) * r, math.sin(a) * r, 0.018 + 0.03 * t + 0.008 * math.sin(a * 2.0)))
    parts.append(uj.tube("Hose", pts, 0.016, 0.016, m["hose"], sides=6))
    # The free end leaving the coil, with a brass coupling and spray nozzle.
    last = Vector(pts[-1])
    tail = [last, last + Vector((0.06, 0.04, 0.0)), last + Vector((0.14, 0.05, -0.01))]
    parts.append(uj.tube("Tail", tail, 0.016, 0.016, m["hose"], sides=6))
    noz = uj.lathe("Nozzle", [(0.02, 0.0), (0.022, 0.025), (0.016, 0.03), (0.016, 0.07), (0.01, 0.09), (0.012, 0.1)], m["brass"], segs=10, top=True)
    noz.location = tail[-1]
    noz.rotation_euler = (0, math.pi / 2, 0.1)
    parts.append(noz)
    cup = uj.lathe("Coupling", [(0.022, 0.0), (0.024, 0.01), (0.024, 0.03), (0.02, 0.04)], m["brass"], segs=10, top=True)
    cup.location = Vector(pts[0]) + Vector((0, 0, -0.02))
    parts.append(cup)
    return uj.polish(uj.join(parts, "brass_hose_coil"), smooth_angle=50)


def build_botanical_journal(m):
    parts = []
    wpage, hpage = 0.16, 0.22
    # Leather cover lying open, a little raised at the spine.
    for side in (-1, 1):
        parts.append(uj.polish(uj.box("Cover", (wpage + 0.01, hpage + 0.016, 0.006), (side * (wpage / 2 + 0.004), 0, 0.003), m["leather"],
                                      rot=(0, side * -0.05, 0)), bevel=0.002))
    # Page blocks: curved sheets rising to the spine.
    nu, nv = 8, 2
    for side in (-1, 1):
        verts, faces = [], []
        for i in range(nu + 1):
            u = i / nu
            x = side * u * wpage
            z = 0.012 + 0.018 * math.sin((1 - u) * math.pi * 0.5) ** 2 + 0.006 * math.sin(u * math.pi)
            for j in range(nv + 1):
                y = -hpage / 2 + hpage * j / nv
                verts.append((x, y, z))
        for i in range(nu):
            for j in range(nv):
                a = i * (nv + 1) + j
                f = (a, a + nv + 1, a + nv + 2, a + 1)
                faces.append(f if side > 0 else tuple(reversed(f)))
        page = uj.mesh("Pages", verts, faces, [m["pages"]])
        parts.append(uj.polish(page, solid=0.012))
    # Ink sketch lines and a pressed leaf on the right page.
    for k in range(5):
        parts.append(uj.box("Line", (0.08 - 0.01 * (k % 2), 0.003, 0.0008), (-0.085, -0.07 + 0.035 * k, 0.027), m["ink"], rot=(0, 0.05, 1.5708)))
    pressed = uj.leaf("Leaf", (0.07, -0.08, 0.026), 0.25, 0.15, 0.035, lambda u: math.sin(u * math.pi) ** 0.8, [m["leaf"]],
                      pitch=0.0, droop=0.0, fold=0.0, nu=6, nv=4)
    parts.append(pressed)
    ribbon = uj.tube("Ribbon", [(0.0, hpage / 2 - 0.01, 0.03), (0.01, hpage / 2 + 0.03, 0.01), (0.03, hpage / 2 + 0.07, 0.002)], 0.006, 0.006, m["ribbon"], sides=4)
    parts.append(ribbon)
    return uj.join(parts, "botanical_journal")


BUILDERS = {
    "roof_truss": build_roof_truss, "brass_floor_trim": build_brass_floor_trim, "contact_shadow": build_contact_shadow,
    "terracotta_pot_stack": build_terracotta_pot_stack, "brass_hose_coil": build_brass_hose_coil, "botanical_journal": build_botanical_journal,
}


# ---------------------------------------------------------- the pipeline --

def tris_of(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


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


def unwrap(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def export(asset_id):
    path = os.path.join(uj.MODELS, FOLDERS[asset_id], asset_id + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": True, "export_yup": True,
               "export_animations": False, "export_texcoords": True, "export_normals": True, "export_materials": "EXPORT"}
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    tris = sum(tris_of(o) for o in bpy.context.scene.objects if o.type == "MESH")
    print("EXPORTED", asset_id, tris, "triangles", os.path.getsize(path) // 1024, "KB")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    wanted = [a for a in args if not a.startswith("--")] or list(BUILDERS)
    for asset_id in wanted:
        uj.new_scene()
        obj = BUILDERS[asset_id](mats())
        obj.name = asset_id
        decimate_to(obj, BUDGETS[asset_id])
        if asset_id != "contact_shadow":
            unwrap(obj)
        export(asset_id)


if __name__ == "__main__":
    main()
