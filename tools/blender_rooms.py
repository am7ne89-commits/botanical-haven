"""Models the three main rooms of Botanical Haven in Blender and exports each
one as a complete .glb into assets/models/ (the scene is cleared before each
room; every room is placed in the game's own coordinates, origin at 0, 0, 0).
Run from the project root:

    blender --background --factory-startup --python tools/blender_rooms.py

  room_front_office  12 x 14 m, x -3..9, z -3..11, 3.6 m high: plaster and
                     timber-framed walls, heavy ceiling beams, herringbone
                     parquet, stained-glass arched windows, wall shelving of
                     potion flasks, hanging lanterns, woven rugs, potted
                     plants and vines; interactive parts named Interact_*
  room_nursery       10 x 8 m, x -3..7, z -3..5: glass-and-stone
                     conservatory, arched timber rafters, stone planters,
                     tiered potting tables (the game's species benches),
                     watering cans, Plant_Slot_1..8 on the tables
  room_night_bazaar  the vaulted cavern market (14 x 13 m): carved stone
                     pillars, glowing crystal veins, merchant stalls with
                     draped awnings, hanging lanterns

Coordinates are written in Godot's space (x right, y up, z towards the
camera) and converted to Blender's (x, -z, y) on the way in.

Interactive parts (Godot adds a collider and a click action to each):
  Interact_Cauldron, Interact_Counter, Interact_Grimoire,
  Interact_Door_Nursery, Interact_MapBoard (front office)
  Interact_Door_Office, Plant_Slot_1 .. Plant_Slot_8 (nursery)
"""
import math
import os
import random

import bpy

OUT = os.path.join(os.getcwd(), "assets", "models")
H = 3.6
BEAM_BOTTOM = 2.85
WIN_W, WIN_BOTTOM, WIN_TOP = 2.2, 0.35, 3.25
rng = random.Random(7)


# ------------------------------------------------------------- helpers ----

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def B(x, y, z):
    """Godot position -> Blender position."""
    return (x, -z, y)


def material(name, color, roughness=0.6, metallic=0.0, alpha=1.0, emission=None, strength=0.0, image=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if image is not None:
        tex = tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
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
        if image is not None and emission == (1.0, 1.0, 1.0):
            tree.links.new(tree.nodes["Image Texture"].outputs["Color"], bsdf.inputs[key])
    return mat


def make_image(name, size, pixel):
    """An image painted by pixel(u, v) -> (r, g, b), packed into the .glb."""
    image = bpy.data.images.new(name, size, size)
    data = [0.0] * (size * size * 4)
    for j in range(size):
        v = j / size
        row = j * size * 4
        for i in range(size):
            r, g, b = pixel(i / size, v)
            k = row + i * 4
            data[k] = r
            data[k + 1] = g
            data[k + 2] = b
            data[k + 3] = 1.0
    image.pixels.foreach_set(data)
    image.pack()
    return image


def noise(u, v, s=1.0):
    return (math.sin(u * 91.7 * s + v * 13.1) * 0.5 + math.sin(u * 23.3 + v * 77.9 * s) * 0.5) * 0.5 + 0.5


def finish(obj, mat, name, smooth=False):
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


def box(name, mat, size, pos, yaw=0.0):
    """size and pos in Godot axes (x, y up, z)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=B(*pos), rotation=(0, 0, yaw))
    obj = bpy.context.active_object
    obj.scale = (size[0], size[2], size[1])
    return finish(obj, mat, name)


def cyl(name, mat, radius, height, pos, vertices=12, top=None, smooth=True, rot=(0, 0, 0)):
    if top is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=height, location=B(*pos), rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=top, depth=height, location=B(*pos), rotation=rot)
    return finish(bpy.context.active_object, mat, name, smooth)


def ball(name, mat, radius, pos, scale=(1, 1, 1), segments=10, rings=6, smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius, location=B(*pos))
    obj = bpy.context.active_object
    obj.scale = (scale[0], scale[2], scale[1])
    return finish(obj, mat, name, smooth)


def torus(name, mat, major, minor, pos, rot=(0, 0, 0), major_segments=20, minor_segments=6):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=B(*pos), rotation=rot,
                                     major_segments=major_segments, minor_segments=minor_segments)
    return finish(bpy.context.active_object, mat, name, smooth=True)


def plane(name, mat, size_x, size_z, pos, tiles=(1, 1), facing="up", yaw=0.0):
    """A textured plane: on the floor ("up"), the ceiling ("down") or a wall
    ("wall": standing, facing +z before the yaw)."""
    rot = {"up": (0, 0, yaw), "down": (math.pi, 0, yaw), "wall": (math.pi / 2, 0, yaw)}[facing]
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=B(*pos), rotation=rot)
    obj = bpy.context.active_object
    obj.scale = (size_x, size_z, 1)
    for loop in obj.data.uv_layers.active.data:
        loop.uv = (loop.uv[0] * tiles[0], loop.uv[1] * tiles[1])
    return finish(obj, mat, name)


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


def export(file_name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file_name), export_format="GLB", use_selection=False,
                              export_apply=True, export_yup=True, export_image_format="AUTO")
    faces = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("EXPORTED", file_name, faces, "faces")


# ------------------------------------------------------------ textures ----

def parquet_image():
    def pixel(u, v):
        # Herringbone: planks 1/8 long, 1/32 wide, alternating at 90 degrees.
        x, y = u * 16.0, v * 16.0
        cell = int(math.floor(x + y)) % 2
        a = (x - y) if cell == 0 else (x + y)
        plank = int(math.floor(a * 2.0))
        shade = 0.82 + 0.18 * ((plank * 37) % 7) / 7.0
        grain = 0.92 + 0.08 * math.sin((a * 40.0) + plank)
        edge = 0.7 if (a * 2.0) % 1.0 < 0.06 or (x + y) % 1.0 < 0.03 else 1.0
        k = shade * grain * edge
        return (0.52 * k, 0.33 * k, 0.19 * k)
    return make_image("Parquet", 512, pixel)


def plaster_image():
    def pixel(u, v):
        n = 0.94 + 0.06 * noise(u, v, 1.7)
        return (0.93 * n, 0.86 * n, 0.74 * n)
    return make_image("Plaster", 256, pixel)


def flagstone_image():
    def pixel(u, v):
        x, y = u * 6.0, v * 6.0
        row = int(y)
        x += 0.5 * (row % 2)
        joint = (x % 1.0) < 0.04 or (y % 1.0) < 0.05
        stone = 0.75 + 0.25 * (((int(x) * 13 + row * 7) % 5) / 5.0)
        n = 0.92 + 0.08 * noise(u, v)
        k = 0.35 if joint else stone * n
        return (0.46 * k, 0.4 * k, 0.36 * k)
    return make_image("Flagstone", 512, pixel)


def rug_image(c1, c2, c3, name):
    def pixel(u, v):
        d = max(abs(u - 0.5), abs(v - 0.5))
        if d > 0.46:
            return c3
        if d > 0.4:
            return c2
        diamond = (abs(u - 0.5) + abs(v - 0.5)) % 0.16 < 0.05
        weave = 0.95 + 0.05 * math.sin(u * 300.0) * math.sin(v * 300.0)
        c = c2 if diamond else c1
        return (c[0] * weave, c[1] * weave, c[2] * weave)
    return make_image(name, 256, pixel)


def stained_image():
    colors = [(0.95, 0.65, 0.25), (0.35, 0.65, 0.4), (0.75, 0.35, 0.3), (0.95, 0.85, 0.45), (0.45, 0.55, 0.85)]

    def pixel(u, v):
        lead = (u * 4.0) % 1.0 < 0.05 or (v * 6.0) % 1.0 < 0.04 or abs((u * 4.0) % 1.0 - (v * 6.0) % 1.0) < 0.04
        if lead:
            return (0.08, 0.07, 0.06)
        c = colors[(int(u * 4.0) * 3 + int(v * 6.0) * 2) % len(colors)]
        return c
    return make_image("StainedGlass", 256, pixel)


# --------------------------------------------------------- shared props ----

class Kit:
    def __init__(self):
        self.timber = material("Timber", (0.3, 0.18, 0.1), roughness=0.75)
        self.oak = material("CarvedOak", (0.42, 0.27, 0.15), roughness=0.6)
        self.brass = material("Brass", (0.86, 0.63, 0.28), roughness=0.28, metallic=0.95)
        self.copper = material("Copper", (0.8, 0.42, 0.22), roughness=0.35, metallic=0.95)
        self.iron = material("Iron", (0.14, 0.13, 0.13), roughness=0.5, metallic=0.8)
        self.terracotta = material("Terracotta", (0.72, 0.38, 0.24), roughness=0.85)
        self.leaf = material("Leaf", (0.3, 0.55, 0.28), roughness=0.7)
        self.leaf2 = material("LeafLight", (0.42, 0.66, 0.34), roughness=0.7)
        self.glass = material("Glass", (0.88, 0.95, 1.0), roughness=0.05, alpha=0.3)
        self.lantern_glow = material("LanternGlow", (1.0, 0.72, 0.38), roughness=0.4, emission=(1.0, 0.7, 0.35), strength=4.0)
        self.potions = [material("Potion%d" % i, c, roughness=0.2, emission=c, strength=2.0) for i, c in
                        enumerate([(0.3, 1.0, 0.5), (0.4, 0.75, 1.0), (1.0, 0.5, 0.2), (0.75, 0.45, 1.0), (1.0, 0.85, 0.35)])]

    def lantern(self, name, x, z, top_y, drop=0.55):
        parts = [cyl(name + "_Chain", self.iron, 0.01, drop, (x, top_y - drop / 2, z), vertices=4, smooth=False)]
        y = top_y - drop - 0.2
        parts.append(cyl(name + "_Cap", self.brass, 0.15, 0.1, (x, y + 0.22, z), vertices=6, top=0.04, smooth=False))
        parts.append(cyl(name + "_Glass", self.lantern_glow, 0.12, 0.3, (x, y + 0.03, z), vertices=6, smooth=False))
        parts.append(cyl(name + "_Base", self.brass, 0.14, 0.05, (x, y - 0.14, z), vertices=6, smooth=False))
        return join(parts, name)

    def potted_plant(self, name, x, z, size=1.0, y=0.0):
        parts = [cyl(name + "_Pot", self.terracotta, 0.22 * size, 0.38 * size, (x, y + 0.19 * size, z), vertices=10, top=0.28 * size)]
        for k in range(7):
            a = k * 2.4
            parts.append(ball(name + "_Leaf%d" % k, self.leaf if k % 2 else self.leaf2, 0.18 * size,
                              (x + math.cos(a) * 0.16 * size, y + (0.55 + (k % 3) * 0.18) * size, z + math.sin(a) * 0.16 * size),
                              scale=(1.3, 0.5, 0.8), segments=6, rings=4, smooth=False))
        return join(parts, name)

    def vine(self, name, x, z, top_y, length):
        parts = []
        steps = max(3, int(length / 0.12))
        for k in range(steps):
            parts.append(ball(name + "_%d" % k, self.leaf if k % 2 else self.leaf2, 0.06,
                              (x + math.sin(k * 0.9) * 0.05, top_y - k * 0.12, z + math.cos(k * 0.7) * 0.04),
                              scale=(1.0, 0.45, 0.8), segments=5, rings=3, smooth=False))
        return join(parts, name)

    def flask(self, name, x, y, z, k):
        parts = [ball(name + "_Glass", self.glass, 0.06, (x, y + 0.06, z), segments=8, rings=5),
                 ball(name + "_Liquid", self.potions[k % len(self.potions)], 0.05, (x, y + 0.055, z), scale=(1, 0.8, 1), segments=8, rings=4),
                 cyl(name + "_Neck", self.glass, 0.016, 0.06, (x, y + 0.14, z), vertices=6),
                 cyl(name + "_Cork", self.timber, 0.014, 0.025, (x, y + 0.18, z), vertices=6)]
        return join(parts, name)


def wall_with_openings(name, mat, wall, length, start, openings, thickness=0.2, kit=None, x0=-3.0, z0=-3.0, x1=9.0, z1=11.0):
    """A wall as plaster boxes around rectangular openings [(along, width,
    bottom, top)]. wall: 0 back (z0), 1 left (x0), 2 front (z1), 3 right (x1)."""
    def place(a0, a1, y0, y1, label):
        if a1 - a0 < 0.01 or y1 - y0 < 0.01:
            return
        mid = (a0 + a1) / 2
        size_along = a1 - a0
        if wall == 0:
            box(label, mat, (size_along, y1 - y0, thickness), (mid, (y0 + y1) / 2, z0 - thickness / 2))
        elif wall == 2:
            box(label, mat, (size_along, y1 - y0, thickness), (mid, (y0 + y1) / 2, z1 + thickness / 2))
        elif wall == 1:
            box(label, mat, (thickness, y1 - y0, size_along), (x0 - thickness / 2, (y0 + y1) / 2, mid))
        else:
            box(label, mat, (thickness, y1 - y0, size_along), (x1 + thickness / 2, (y0 + y1) / 2, mid))
    cursor = start
    for i, (along, width, bottom, top) in enumerate(sorted(openings)):
        place(cursor, along - width / 2, 0.0, H, "%s_Seg%d" % (name, i))
        place(along - width / 2, along + width / 2, 0.0, bottom, "%s_Sill%d" % (name, i))
        place(along - width / 2, along + width / 2, top, H, "%s_Head%d" % (name, i))
        cursor = along + width / 2
    place(cursor, start + length, 0.0, H, "%s_SegEnd" % name)


def window(kit, stained, name, wall, along, x0, z0, x1, z1, bottom=WIN_BOTTOM, top=WIN_TOP, width=WIN_W):
    """Stained-glass pane in a timber frame with an arched head."""
    height = top - bottom
    cy = (bottom + top) / 2
    yaw = {0: 0.0, 2: math.pi, 1: math.pi / 2, 3: -math.pi / 2}[wall]
    if wall == 0:
        c = (along, cy, z0 + 0.02)
    elif wall == 2:
        c = (along, cy, z1 - 0.02)
    elif wall == 1:
        c = (x0 + 0.02, cy, along)
    else:
        c = (x1 - 0.02, cy, along)
    plane(name + "_Glass", stained, width, height, c, tiles=(1, 1), facing="wall", yaw=yaw)
    # Frame: sill, head, jambs, a central mullion, and an arch.
    sx, sz = math.cos(yaw), -math.sin(yaw)
    def offset(dx, dy):
        return (c[0] + sx * dx, c[1] + dy, c[2] + sz * dx)
    t = 0.09
    parts = [box(name + "_Sill", kit.timber, (width + 0.2, t, 0.14), offset(0, -height / 2), yaw),
             box(name + "_HeadBeam", kit.timber, (width + 0.2, t, 0.14), offset(0, height / 2), yaw),
             box(name + "_JambL", kit.timber, (t, height, 0.14), offset(-width / 2, 0), yaw),
             box(name + "_JambR", kit.timber, (t, height, 0.14), offset(width / 2, 0), yaw),
             box(name + "_Mullion", kit.timber, (0.05, height, 0.1), offset(0, 0), yaw),
             box(name + "_Transom", kit.timber, (width, 0.05, 0.1), offset(0, height * 0.25), yaw)]
    arch = torus(name + "_Arch", kit.timber, width / 2 - 0.05, 0.05, offset(0, height / 2 - width / 2 + 0.05),
                 rot=(math.pi / 2, 0, yaw), major_segments=20, minor_segments=4)
    parts.append(arch)
    join(parts, name + "_Frame")


# ---------------------------------------------------------- front office ----

def front_office():
    reset()
    kit = Kit()
    x0, z0, x1, z1 = -3.0, -3.0, 9.0, 11.0
    plaster = material("WarmPlaster", (1, 1, 1), roughness=0.9, image=plaster_image())
    parquet = material("HerringboneParquet", (1, 1, 1), roughness=0.55, image=parquet_image())
    stained = material("StainedGlass", (1, 1, 1), roughness=0.2, emission=(1.0, 1.0, 1.0), strength=0.8, image=stained_image())
    plane("Floor", parquet, 12, 14, (3, 0.0, 4), tiles=(6, 7))
    ceiling = material("CeilingPlaster", (0.86, 0.78, 0.64), roughness=0.95)
    plane("Ceiling", ceiling, 12.4, 14.4, (3, H, 4), facing="down")
    # Walls with their windows and doors (as in the game's room).
    left_windows = [(z, WIN_W, WIN_BOTTOM, WIN_TOP) for z in (0.5, 2.95, 5.4, 7.85)]
    wall_with_openings("WallLeft", plaster, 1, 14, z0, left_windows + [(10.0, 1.1, 0.0, 2.2)], x0=x0, z0=z0, x1=x1, z1=z1)
    wall_with_openings("WallBack", plaster, 0, 12, x0, [(5.6, WIN_W, WIN_BOTTOM, WIN_TOP), (0.79, 1.2, 0.0, 2.4)], x0=x0, z0=z0, x1=x1, z1=z1)
    wall_with_openings("WallFront", plaster, 2, 12, x0, [(0.6, WIN_W, WIN_BOTTOM, WIN_TOP), (5.4, WIN_W, WIN_BOTTOM, WIN_TOP)], x0=x0, z0=z0, x1=x1, z1=z1)
    wall_with_openings("WallRight", plaster, 3, 14, z0, [(1.2, WIN_W, WIN_BOTTOM, WIN_TOP), (6.8, WIN_W, WIN_BOTTOM, WIN_TOP)], x0=x0, z0=z0, x1=x1, z1=z1)
    for along in (0.5, 2.95, 5.4, 7.85):
        window(kit, stained, "WindowL%.1f" % along, 1, along, x0, z0, x1, z1)
    window(kit, stained, "WindowB", 0, 5.6, x0, z0, x1, z1)
    for along in (0.6, 5.4):
        window(kit, stained, "WindowF%.1f" % along, 2, along, x0, z0, x1, z1)
    for along in (1.2, 6.8):
        window(kit, stained, "WindowR%.1f" % along, 3, along, x0, z0, x1, z1)
    # Timber framing: wainscot rail, skirting, corner posts, a top rail.
    for wall in range(4):
        length = 12.0 if wall % 2 == 0 else 14.0
        for y, h, name in ((0.06, 0.12, "Skirting"), (1.0, 0.06, "Rail"), (H - 0.1, 0.18, "TopRail")):
            if wall == 0:
                box("%s%d" % (name, wall), kit.timber, (length, h, 0.05), (3, y, z0 + 0.02))
            elif wall == 2:
                box("%s%d" % (name, wall), kit.timber, (length, h, 0.05), (3, y, z1 - 0.02))
            elif wall == 1:
                box("%s%d" % (name, wall), kit.timber, (0.05, h, length), (x0 + 0.02, y, 4))
            else:
                box("%s%d" % (name, wall), kit.timber, (0.05, h, length), (x1 - 0.02, y, 4))
    for cx, cz in ((x0, z0), (x1, z0), (x0, z1), (x1, z1)):
        box("CornerPost", kit.timber, (0.22, H, 0.22), (cx, H / 2, cz))
    # Heavy exposed ceiling beams (the game hangs plants at these x).
    for x in range(-2, 9, 2):
        box("Beam%d" % x, kit.timber, (0.22, 0.28, 14.2), (x, BEAM_BOTTOM + 0.14, 4))
        for z in (0.0, 8.0):
            box("Brace%d_%d" % (x, z), kit.timber, (0.12, 0.5, 0.12), (x, BEAM_BOTTOM + 0.45, z))
    for z in (1.0, 5.0, 9.0):
        box("CrossBeam%d" % z, kit.timber, (12.2, 0.18, 0.16), (3, H - 0.25, z))
    # The nursery door (back wall) and the entrance door (left wall).
    door = join([box("DoorLeaf", kit.oak, (1.1, 2.3, 0.06), (0.79, 1.15, z0 + 0.03)),
                 box("DoorPanelA", kit.timber, (0.8, 0.7, 0.03), (0.79, 0.6, z0 + 0.07)),
                 box("DoorPanelB", kit.timber, (0.8, 0.8, 0.03), (0.79, 1.6, z0 + 0.07)),
                 ball("DoorKnob", kit.brass, 0.04, (1.2, 1.05, z0 + 0.1), segments=8, rings=5)], "Interact_Door_Nursery")
    torus("NurseryDoorArch", kit.timber, 0.62, 0.06, (0.79, 2.4, z0 + 0.04), rot=(math.pi / 2, 0, 0), major_segments=16, minor_segments=4)
    join([box("EntryLeaf", kit.oak, (0.06, 2.2, 1.1), (x0 + 0.03, 1.1, 10.0)),
          box("EntryFrameTop", kit.timber, (0.18, 0.12, 1.3), (x0 + 0.04, 2.26, 10.0))], "EntranceDoor")
    # Wall shelving of potion flasks (right wall between the windows).
    shelf = [box("ShelfBack", kit.oak, (0.04, 1.4, 1.6), (x1 - 0.03, 1.75, 4.0))]
    k = 0
    for y in (1.15, 1.55, 1.95, 2.35):
        shelf.append(box("ShelfBoard%.2f" % y, kit.oak, (0.3, 0.04, 1.6), (x1 - 0.17, y, 4.0)))
        for i in range(5):
            shelf.append(kit.flask("Flask%d" % k, x1 - 0.17, y + 0.02, 3.35 + i * 0.32, k))
            k += 1
    join(shelf, "PotionShelving")
    # Front wall: a hearth with the hanging cauldron, the carved reception
    # counter with brass scales, the map board.
    stone = material("HearthStone", (0.45, 0.42, 0.4), roughness=0.95)
    join([box("HearthBack", stone, (1.6, 1.3, 0.3), (3.0, 0.65, z1 - 0.15)),
          box("HearthSideL", stone, (0.25, 1.3, 0.6), (2.3, 0.65, z1 - 0.35)),
          box("HearthSideR", stone, (0.25, 1.3, 0.6), (3.7, 0.65, z1 - 0.35)),
          box("Mantel", kit.oak, (1.9, 0.12, 0.7), (3.0, 1.36, z1 - 0.35))], "Hearth")
    embers = material("Embers", (1.0, 0.45, 0.1), roughness=0.5, emission=(1.0, 0.45, 0.1), strength=4.0)
    box("HearthEmbers", embers, (0.9, 0.06, 0.35), (3.0, 0.08, z1 - 0.38))
    potion_glow = material("CauldronPotion", (0.3, 1.0, 0.5), roughness=0.2, emission=(0.3, 1.0, 0.5), strength=3.0)
    join([ball("CauldronBody", kit.copper, 0.32, (3.0, 0.48, z1 - 0.38), scale=(1, 0.75, 1), segments=14, rings=8),
          torus("CauldronRim", kit.copper, 0.3, 0.03, (3.0, 0.7, z1 - 0.38)),
          cyl("CauldronPotion", potion_glow, 0.28, 0.02, (3.0, 0.68, z1 - 0.38), vertices=14),
          cyl("CauldronHook", kit.iron, 0.012, 0.6, (3.0, 1.0, z1 - 0.38), vertices=4, smooth=False)], "Interact_Cauldron")
    counter = [box("CounterBody", kit.oak, (1.6, 0.95, 0.6), (7.4, 0.475, z1 - 0.35)),
               box("CounterTop", kit.timber, (1.75, 0.06, 0.7), (7.4, 0.98, z1 - 0.35))]
    for i in range(3):
        counter.append(box("CounterCarving%d" % i, kit.timber, (0.4, 0.55, 0.03), (6.9 + i * 0.5, 0.5, z1 - 0.66)))
    counter += [cyl("ScalesPost", kit.brass, 0.015, 0.35, (7.2, 1.18, z1 - 0.35), vertices=6),
                box("ScalesBeam", kit.brass, (0.4, 0.02, 0.02), (7.2, 1.35, z1 - 0.35)),
                cyl("ScalesPanA", kit.brass, 0.07, 0.015, (7.0, 1.22, z1 - 0.35), vertices=10),
                cyl("ScalesPanB", kit.brass, 0.07, 0.015, (7.4, 1.25, z1 - 0.35), vertices=10)]
    join(counter, "Interact_Counter")
    cork = material("Cork", (0.68, 0.5, 0.32), roughness=0.95)
    parchment = material("Parchment", (0.95, 0.88, 0.7), roughness=0.9)
    board = [box("MapBoardFrame", kit.timber, (0.06, 1.0, 1.4), (x1 - 0.04, 1.65, 9.4)),
             box("MapBoardCork", cork, (0.03, 0.85, 1.25), (x1 - 0.08, 1.65, 9.4)),
             box("MapSheet", parchment, (0.01, 0.6, 0.85), (x1 - 0.1, 1.7, 9.35))]
    for i in range(4):
        board.append(ball("MapPin%d" % i, kit.potions[i], 0.02, (x1 - 0.12, 1.5 + (i % 2) * 0.35, 9.0 + i * 0.25), segments=6, rings=4))
    join(board, "Interact_MapBoard")
    # A wall niche holding the floating grimoire (right wall, back corner).
    leather = material("Leather", (0.45, 0.15, 0.1), roughness=0.8)
    runes = material("Runes", (0.35, 0.8, 1.0), roughness=0.4, emission=(0.35, 0.8, 1.0), strength=2.0)
    join([box("NicheShelf", kit.oak, (0.35, 0.05, 0.7), (x1 - 0.18, 1.45, -1.4)),
          box("GrimoireCoverA", leather, (0.24, 0.03, 0.32), (x1 - 0.2, 1.55, -1.55)),
          box("GrimoireCoverB", leather, (0.24, 0.03, 0.32), (x1 - 0.2, 1.55, -1.25)),
          box("GrimoirePages", parchment, (0.22, 0.05, 0.6), (x1 - 0.2, 1.58, -1.4)),
          box("GrimoireRunes", runes, (0.12, 0.005, 0.4), (x1 - 0.2, 1.61, -1.4))], "Interact_Grimoire")
    # Hanging lanterns from the beams, woven rugs, plants and vines.
    for i, (x, z) in enumerate([(0, 1.5), (4, 1.5), (8, 1.5), (0, 7.5), (4, 7.5), (8, 7.5)]):
        kit.lantern("Lantern%d" % i, x, z, BEAM_BOTTOM)
    rug_a = material("WovenRugRed", (1, 1, 1), roughness=0.95, image=rug_image((0.62, 0.2, 0.15), (0.92, 0.75, 0.4), (0.2, 0.25, 0.4), "RugA"))
    rug_b = material("WovenRugTeal", (1, 1, 1), roughness=0.95, image=rug_image((0.18, 0.4, 0.42), (0.9, 0.82, 0.6), (0.45, 0.2, 0.15), "RugB"))
    plane("RugEntrance", rug_b, 2.2, 1.4, (-1.6, 0.005, 9.4))
    plane("RugCentre", rug_a, 3.2, 2.2, (4.4, 0.005, 6.4))
    for i, (x, z, s) in enumerate([(-2.5, -2.5, 1.1), (8.5, 10.5, 1.0), (-2.5, 10.9, 0.8), (1.9, 10.6, 0.9), (4.2, 10.6, 0.9)]):
        kit.potted_plant("Plant%d" % i, x, z, s)
    for i, z in enumerate([-0.8, 1.7, 4.2, 6.6, 9.1]):
        kit.vine("VineL%d" % i, -2.0, z, BEAM_BOTTOM - 0.02, 0.9 + (i % 3) * 0.3)
    for i, z in enumerate([-0.8, 3.9, 8.4]):
        kit.vine("VineR%d" % i, 8.0, z, BEAM_BOTTOM - 0.02, 0.8 + (i % 2) * 0.4)
    export("room_front_office.glb")


# --------------------------------------------------------------- nursery ----

FRONT_TIER, BACK_TIER = 0.6, 0.92


def nursery_benches():
    """The same benches as PlantLayout.nursery_benches (10 x 8 m room)."""
    x0, z0, x1, z1 = -3.0, -3.0, 7.0, 5.0
    benches = []
    start, end = x0 + 1.0, x1 - 0.4
    length = min(4.0, (end - start - 0.8) * 0.5)
    benches.append(((start + length / 2, z0 + 0.4), 0.0, length, False))
    benches.append(((end - length / 2, z0 + 0.4), 0.0, length, False))
    rf, rt = z0 + 1.3, z1 - 1.4
    benches.append(((x1 - 0.4, (rf + rt) / 2), -math.pi / 2, min(4.0, rt - rf), False))
    benches.append(((x0 + 10.0 * 0.42, z0 + 8.0 * 0.56), 0.0, min(3.4, 10.0 * 0.34), True))
    return benches


def local_to_world(center, yaw, lx, lz):
    c, s = math.cos(yaw), math.sin(yaw)
    return (center[0] + lx * c + lz * s, center[1] - lx * s + lz * c)


def nursery():
    reset()
    kit = Kit()
    x0, z0, x1, z1 = -3.0, -3.0, 7.0, 5.0
    flag = material("Flagstone", (1, 1, 1), roughness=0.9, image=flagstone_image())
    stone = material("Stone", (0.58, 0.55, 0.5), roughness=0.95)
    plane("Floor", flag, 10, 8, (2, 0.0, 1), tiles=(3, 2.4))
    knee = 0.4
    for wall in range(4):
        if wall == 0:
            box("StoneBase0", stone, (10.4, knee, 0.25), (2, knee / 2, z0 - 0.12))
        elif wall == 2:
            box("StoneBase2", stone, (10.4, knee, 0.25), (2, knee / 2, z1 + 0.12))
        elif wall == 1:
            box("StoneBase1", stone, (0.25, knee, 8.0), (x0 - 0.12, knee / 2, 1))
        else:
            box("StoneBase3", stone, (0.25, knee, 8.0), (x1 + 0.12, knee / 2, 1))
    # Glass walls with timber mullions and transoms.
    glass = material("GreenhouseGlass", (0.85, 0.95, 0.92), roughness=0.05, alpha=0.18)
    plane("GlassBack", glass, 10, H - knee, (2, knee + (H - knee) / 2, z0), facing="wall")
    plane("GlassFront", glass, 10, H - knee, (2, knee + (H - knee) / 2, z1), facing="wall", yaw=math.pi)
    plane("GlassLeft", glass, 8, H - knee, (x0, knee + (H - knee) / 2, 1), facing="wall", yaw=math.pi / 2)
    plane("GlassRight", glass, 8, H - knee, (x1, knee + (H - knee) / 2, 1), facing="wall", yaw=-math.pi / 2)
    mullions = []
    for x in [x0 + i * 1.0 for i in range(11)]:
        mullions.append(box("MullionB%.0f" % x, kit.timber, (0.06, H - knee, 0.08), (x, knee + (H - knee) / 2, z0)))
        mullions.append(box("MullionF%.0f" % x, kit.timber, (0.06, H - knee, 0.08), (x, knee + (H - knee) / 2, z1)))
    for z in [z0 + i * 1.0 for i in range(9)]:
        mullions.append(box("MullionL%.0f" % z, kit.timber, (0.08, H - knee, 0.06), (x0, knee + (H - knee) / 2, z)))
        mullions.append(box("MullionR%.0f" % z, kit.timber, (0.08, H - knee, 0.06), (x1, knee + (H - knee) / 2, z)))
    for y in (knee + 0.05, 2.0, H - 0.05):
        mullions.append(box("TransomB%.1f" % y, kit.timber, (10.1, 0.06, 0.08), (2, y, z0)))
        mullions.append(box("TransomF%.1f" % y, kit.timber, (10.1, 0.06, 0.08), (2, y, z1)))
        mullions.append(box("TransomL%.1f" % y, kit.timber, (0.08, 0.06, 8.1), (x0, y, 1)))
        mullions.append(box("TransomR%.1f" % y, kit.timber, (0.08, 0.06, 8.1), (x1, y, 1)))
    join(mullions, "Mullions")
    # Glass roof under arched timber rafters (the game's beam positions).
    plane("GlassRoof", glass, 10.2, 8.2, (2, H, 1), facing="down")
    for x in (-2, 0, 2, 4, 6):
        arch = torus("Rafter%d" % x, kit.timber, 4.0, 0.08, (x, BEAM_BOTTOM - 3.2 + 0.4, 1), rot=(0, math.pi / 2, 0),
                     major_segments=28, minor_segments=4)
        arch.scale = (1.0, 1.0, 0.25)
        box("TieBeam%d" % x, kit.timber, (0.16, 0.2, 8.2), (x, BEAM_BOTTOM + 0.1, 1))
    # The tiered potting tables (one per species) and the plant slots.
    benches = nursery_benches()
    slot = 1
    soil = material("SlotSoil", (0.28, 0.2, 0.14), roughness=1.0)
    slot_glow = material("SlotRim", (0.5, 1.0, 0.6), roughness=0.4, emission=(0.5, 1.0, 0.6), strength=1.2)
    for b, (center, yaw, length, island) in enumerate(benches):
        parts = []
        tiers = [(FRONT_TIER, 0.36, 0.3), (BACK_TIER, 0.0, 0.38), (FRONT_TIER, -0.36, 0.3)] if island else [(FRONT_TIER, 0.17, 0.36), (BACK_TIER, -0.17, 0.34)]
        for t, (h, lz, d) in enumerate(tiers):
            wx, wz = local_to_world(center, yaw, 0.0, lz)
            size = (length, 0.05, d) if abs(yaw) < 0.1 else (d, 0.05, length)
            parts.append(box("Bench%d_Tier%d" % (b, t), kit.oak, size, (wx, h - 0.025, wz)))
            for lx in (-length / 2 + 0.05, 0.0, length / 2 - 0.05):
                px, pz = local_to_world(center, yaw, lx, lz)
                parts.append(box("Bench%d_Leg%d_%.1f" % (b, t, lx), kit.timber, (0.06, h - 0.05, 0.06), (px, (h - 0.05) / 2, pz)))
        sx, sz = local_to_world(center, yaw, 0.0, 0.0)
        shelf_size = (length - 0.1, 0.03, 0.9 if island else 0.6) if abs(yaw) < 0.1 else (0.6, 0.03, length - 0.1)
        parts.append(box("Bench%d_Shelf" % b, kit.oak, shelf_size, (sx, 0.16, sz)))
        join(parts, "PottingTable%d" % b)
        # Two plant slots per table, where the game sets its first plants.
        count = max(2, int(length / 1.05))
        for i in range(2):
            lx = -length / 2 + length * (i + 0.5) / count
            lz = 0.36 if island else 0.17
            px, pz = local_to_world(center, yaw, lx, lz)
            join([cyl("Slot%d_Rim" % slot, slot_glow, 0.17, 0.02, (px, FRONT_TIER + 0.01, pz), vertices=14),
                  cyl("Slot%d_Soil" % slot, soil, 0.15, 0.025, (px, FRONT_TIER + 0.012, pz), vertices=14)], "Plant_Slot_%d" % slot)
            slot += 1
    # Stone planters along the left glass, watering cans, the office door.
    for i, z in enumerate((-1.6, 0.6, 2.8)):
        join([box("Planter%d" % i, stone, (0.7, 0.5, 1.6), (x0 + 0.5, 0.25, z)),
              box("PlanterSoil%d" % i, soil, (0.6, 0.04, 1.5), (x0 + 0.5, 0.5, z))], "StonePlanter%d" % i)
        for k in range(3):
            kit.potted_plant("PlanterPlant%d_%d" % (i, k), x0 + 0.5, z - 0.5 + k * 0.5, 0.6, y=0.52)
    tin = material("WateringCan", (0.45, 0.62, 0.55), roughness=0.35, metallic=0.6)
    for i, (x, z) in enumerate([(x0 + 1.2, z0 + 1.3), (x0 + 1.2, z1 - 0.8)]):
        join([cyl("Can%d" % i, tin, 0.1, 0.22, (x, 0.11, z), vertices=10),
              cyl("CanSpout%d" % i, tin, 0.015, 0.28, (x + 0.15, 0.2, z), vertices=6, rot=(0, math.radians(50), 0)),
              torus("CanHandle%d" % i, tin, 0.07, 0.012, (x - 0.02, 0.25, z), rot=(math.pi / 2, 0, 0), major_segments=10, minor_segments=4)],
             "WateringCan%d" % i)
    join([box("OfficeDoorLeaf", kit.oak, (0.06, 2.2, 1.1), (x0 + 0.04, 1.1, 4.2)),
          box("OfficeDoorFrame", kit.timber, (0.12, 0.12, 1.3), (x0 + 0.05, 2.26, 4.2)),
          ball("OfficeDoorKnob", kit.brass, 0.035, (x0 + 0.1, 1.05, 3.8), segments=8, rings=5)], "Interact_Door_Office")
    for i, (x, z) in enumerate([(-1.0, 3.5), (3.0, 3.5), (5.5, -1.0)]):
        kit.lantern("Lantern%d" % i, x, z, BEAM_BOTTOM, drop=0.4)
    for i, x in enumerate((-2.0, 0.0, 2.0, 4.0, 6.0)):
        kit.vine("RafterVine%d" % i, x, -2.4 + (i % 2) * 7.0, BEAM_BOTTOM, 0.9)
    export("room_nursery.glb")


# ----------------------------------------------------------- night bazaar ----

def night_bazaar():
    reset()
    kit = Kit()
    flag = material("Flagstone", (1, 1, 1), roughness=0.9, image=flagstone_image())
    stone = material("VaultStone", (0.5, 0.42, 0.36), roughness=0.95)
    carved = material("CarvedStone", (0.6, 0.52, 0.45), roughness=0.9)
    plane("Floor", flag, 14, 14, (0, 0.0, 0), tiles=(4, 4))
    # The barrel vault (seen from inside) along z, and its end walls.
    vault = cyl("Vault", stone, 6.3, 13.2, (0, 1.2, 0), vertices=40, rot=(math.pi / 2, 0, 0), smooth=True)
    vault.data.materials[0].use_backface_culling = False
    bpy.ops.object.select_all(action="DESELECT")
    vault.select_set(True)
    bpy.context.view_layer.objects.active = vault
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.flip_normals()
    bpy.ops.object.mode_set(mode="OBJECT")
    box("EndWallBack", stone, (13.0, 8.2, 0.4), (0, 4.0, -6.6))
    box("EndWallFront", stone, (13.0, 8.2, 0.4), (0, 4.0, 6.6))
    box("EntryDoor", kit.oak, (1.6, 2.6, 0.1), (0, 1.3, 6.38))
    for z in [-6.0 + i * 2.4 for i in range(6)]:
        torus("Rib%.1f" % z, kit.timber, 6.1, 0.12, (0, 1.2, z), rot=(math.pi / 2, 0, 0), major_segments=36, minor_segments=4)
    # Carved stone pillars along both walls.
    for side in (-1, 1):
        for z in (-4.8, -1.6, 1.6, 4.8):
            x = side * 5.3
            join([box("PillarBase%d%.1f" % (side, z), carved, (0.7, 0.3, 0.7), (x, 0.15, z)),
                  cyl("PillarShaft%d%.1f" % (side, z), carved, 0.24, 3.4, (x, 2.0, z), vertices=10, smooth=False),
                  box("PillarCap%d%.1f" % (side, z), carved, (0.65, 0.3, 0.65), (x, 3.8, z)),
                  torus("PillarRing%d%.1f" % (side, z), carved, 0.27, 0.05, (x, 1.2, z), major_segments=10, minor_segments=4)],
                 "Pillar_%d_%.1f" % (side, z))
    # Glowing crystal veins in the vault.
    veins = [material("VeinViolet", (0.7, 0.45, 1.0), roughness=0.2, emission=(0.7, 0.45, 1.0), strength=3.0),
             material("VeinCyan", (0.4, 0.9, 1.0), roughness=0.2, emission=(0.4, 0.9, 1.0), strength=3.0)]
    for i in range(18):
        side = -1 if i % 2 else 1
        a = math.radians(rng.uniform(15, 70))
        z = rng.uniform(-6.0, 6.0)
        x = side * math.cos(a) * 6.1
        y = 1.2 + math.sin(a) * 6.1
        parts = []
        for k in range(4):
            parts.append(cyl("Vein%d_%d" % (i, k), veins[i % 2], 0.06, 0.35 + k * 0.08, (x - side * 0.15, y - k * 0.12, z + k * 0.18),
                             vertices=5, top=0.0, rot=(rng.uniform(-0.5, 0.5), side * (math.pi / 2 - a + 0.4), rng.uniform(0, 3)), smooth=False))
        join(parts, "CrystalVein%d" % i)
    # Merchant stalls with draped fabric awnings, in the free corners.
    fabrics = [material("AwningPlum", (0.45, 0.18, 0.4), roughness=0.9), material("AwningSaffron", (0.85, 0.55, 0.2), roughness=0.9),
               material("AwningTeal", (0.15, 0.42, 0.42), roughness=0.9)]
    for s, (x, z, yaw) in enumerate([(-4.4, 3.8, math.pi / 2), (4.5, 3.8, -math.pi / 2), (4.5, -3.6, -math.pi / 2)]):
        parts = [box("Stall%d_Counter" % s, kit.oak, (1.8, 0.9, 0.7), (x, 0.45, z), yaw)]
        for dx in (-0.85, 0.85):
            for dz in (-0.3, 0.3):
                lx, lz = local_to_world((x, z), yaw, dx, dz)
                parts.append(box("Stall%d_Post" % s, kit.timber, (0.07, 2.3, 0.07), (lx, 1.15, lz), yaw))
        awning = box("Stall%d_Awning" % s, fabrics[s % 3], (2.1, 0.05, 1.1), (x, 2.3, z), yaw)
        awning.rotation_euler[0] = 0.18
        parts.append(awning)
        for k in range(5):
            lx, lz = local_to_world((x, z), yaw, -0.7 + k * 0.35, 0.1)
            parts.append(kit.flask("Stall%d_Ware%d" % (s, k), lx, 0.9, lz, k + s))
        join(parts, "MerchantStall%d" % s)
    # Hanging lanterns from the vault.
    for i, (x, z) in enumerate([(-2.2, -3.5), (2.2, -3.5), (-2.2, 1.0), (2.2, 1.0), (0, -1.2), (0, 3.6)]):
        kit.lantern("Lantern%d" % i, x, z, 7.2, drop=2.8)
    export("room_night_bazaar.glb")


front_office()
nursery()
night_bazaar()
print("ALL DONE")
