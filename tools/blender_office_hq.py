"""The front office rebuilt in high detail with tools/hq_kit.py, exported as
assets/models/room_front_office_hq.glb (the game's own coordinates:
12 x 14 m, x -3..9, z -3..11, 3.6 m high). Run from the project root:

    blender --background --factory-startup --python tools/blender_office_hq.py

A fully enclosed room: plank floor; plaster walls over a stone wainscot;
timber posts, rails and heavy ceiling beams with braces; bevelled stone
arches and sills round every window; leaded stained glass in timber frames;
a stone archway on the nursery door; a carved apothecary counter with
drawers and brass handles and brass scales; tiered potion shelves; stacks
of leather-bound books; woven rugs; lush potted plants; a stone hearth with
the copper cauldron; hanging brass lanterns; the map board; the grimoire
niche. Every part is a bevelled, subdivided cage with baked procedural PBR
(wood grain, stone, plaster, brass, leather, woven wool, glowing glass).

Godot-facing names (as the previous room): Interact_Cauldron,
Interact_Counter, Interact_Grimoire, Interact_Door_Nursery,
Interact_MapBoard (clickable), Lantern0..5 (get a light). Everything else
is merged by material (few draw calls).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.getcwd(), "tools"))
import hq_kit as K  # noqa: E402

OUT = os.path.join(os.getcwd(), "assets", "models")
H = 3.6
X0, Z0, X1, Z1 = -3.0, -3.0, 9.0, 11.0
WIN_W, WIN_BOTTOM, WIN_TOP = 2.2, 0.35, 3.25
BEAM_BOTTOM = 2.85
rng = random.Random(11)
M = {}


def B(x, y, z):
    return Vector((x, -z, y))


def part(obj, mat, group=None, style="hard", **kw):
    obj = K.finish(obj, M[mat], None, style=style, **kw)
    obj["group"] = group or ("mat:" + mat)
    return obj


def box(name, mat, center, size, yaw=0.0, group=None, bevel=0.012, uv=1.0, **kw):
    """center and size in Godot axes (x, y, z); yaw about the vertical."""
    obj = K.block(name, B(*center), (size[0], size[2], size[1]), (0, 0, yaw))
    return part(obj, mat, group, bevel=bevel, uv=uv, **kw)


def soft(obj, mat, group=None, uv=0.5, **kw):
    return part(obj, mat, group, style="soft", uv=uv, **kw)


def materials():
    M["oak"] = K.pbr("Oak", "wood", c1=(0.66, 0.45, 0.27), c2=(0.42, 0.26, 0.14), rings=34, tex=1024)
    M["timber"] = K.pbr("Timber", "wood", c1=(0.45, 0.29, 0.17), c2=(0.27, 0.16, 0.09), rings=26, warp=0.14)
    M["floor"] = K.pbr("FloorPlanks", "wood", c1=(0.72, 0.5, 0.3), c2=(0.48, 0.3, 0.17), rings=40, tex=1024)
    M["plaster"] = K.pbr("Plaster", "plaster", c1=(0.97, 0.91, 0.8), c2=(0.88, 0.8, 0.68), tex=1024)
    M["ceiling"] = K.pbr("CeilingPlaster", "plaster", c1=(0.9, 0.83, 0.7), c2=(0.8, 0.72, 0.6))
    M["stone"] = K.pbr("Stone", "stone", c1=(0.78, 0.72, 0.64), c2=(0.58, 0.53, 0.47), scale=4.0, tex=1024)
    M["hearth"] = K.pbr("HearthStone", "stone", c1=(0.62, 0.58, 0.54), c2=(0.42, 0.39, 0.36), scale=6.0)
    M["brass"] = K.pbr("Brass", "metal", c1=(0.95, 0.75, 0.4), c2=(0.72, 0.52, 0.26), rough=0.22)
    M["copper"] = K.pbr("Copper", "metal", c1=(0.9, 0.5, 0.32), c2=(0.62, 0.3, 0.18), rough=0.3, hammered=0.8)
    M["iron"] = K.pbr("Iron", "metal", c1=(0.32, 0.31, 0.3), c2=(0.18, 0.17, 0.17), rough=0.55)
    M["leather_r"] = K.pbr("BookRed", "leather", c1=(0.6, 0.18, 0.14), c2=(0.38, 0.1, 0.08), tex=256)
    M["leather_g"] = K.pbr("BookGreen", "leather", c1=(0.22, 0.42, 0.3), c2=(0.12, 0.26, 0.18), tex=256)
    M["leather_b"] = K.pbr("BookBlue", "leather", c1=(0.22, 0.3, 0.52), c2=(0.12, 0.17, 0.32), tex=256)
    M["leather_k"] = K.pbr("BookBrown", "leather", c1=(0.5, 0.32, 0.18), c2=(0.3, 0.18, 0.1), tex=256)
    M["paper"] = K.pbr("Pages", "paper", c1=(0.97, 0.92, 0.78), c2=(0.86, 0.79, 0.62), tex=256)
    M["glass"] = K.pbr("StainedGlass", "glass", scale=7.0, glow=1.2, tex=1024)
    M["rug_a"] = K.pbr("WovenRugRed", "rug", c1=(0.66, 0.22, 0.16), c2=(0.22, 0.27, 0.45), c3=(0.93, 0.78, 0.45), tex=1024)
    M["rug_b"] = K.pbr("WovenRugTeal", "rug", c1=(0.2, 0.45, 0.46), c2=(0.5, 0.22, 0.16), c3=(0.92, 0.84, 0.62), tex=1024)
    M["leaf"] = K.pbr("Leaf", "leaf", c1=(0.38, 0.66, 0.3), c2=(0.2, 0.42, 0.18), sss=0.3)
    M["leaf2"] = K.pbr("LeafDeep", "leaf", c1=(0.26, 0.52, 0.32), c2=(0.12, 0.3, 0.18), sss=0.3)
    M["terracotta"] = K.pbr("Terracotta", "stone", c1=(0.82, 0.48, 0.32), c2=(0.64, 0.34, 0.22), scale=14.0, tex=256)
    M["soil"] = K.pbr("Soil", "stone", c1=(0.36, 0.25, 0.18), c2=(0.2, 0.14, 0.1), scale=30.0, tex=256)
    M["potion_g"] = K.pbr("PotionGreen", "glow", c1=(0.4, 1.0, 0.55), c2=(0.15, 0.7, 0.35), glow=2.0, tex=256)
    M["potion_p"] = K.pbr("PotionPurple", "glow", c1=(0.8, 0.5, 1.0), c2=(0.5, 0.25, 0.8), glow=2.0, tex=256)
    M["potion_a"] = K.pbr("PotionAmber", "glow", c1=(1.0, 0.75, 0.3), c2=(0.85, 0.45, 0.12), glow=2.0, tex=256)
    M["potion_b"] = K.pbr("PotionBlue", "glow", c1=(0.45, 0.8, 1.0), c2=(0.2, 0.45, 0.85), glow=2.0, tex=256)
    M["cauldron_brew"] = K.pbr("CauldronBrew", "glow", c1=(0.45, 1.0, 0.55), c2=(0.18, 0.75, 0.35), glow=3.0, tex=256)
    M["embers"] = K.pbr("Embers", "glow", c1=(1.0, 0.6, 0.15), c2=(0.85, 0.25, 0.05), glow=4.0, tex=256)
    M["lantern_glass"] = K.pbr("LanternGlass", "glow", c1=(1.0, 0.86, 0.55), c2=(1.0, 0.7, 0.35), glow=2.5, tex=256)
    M["cork"] = K.pbr("Cork", "stone", c1=(0.75, 0.56, 0.36), c2=(0.58, 0.42, 0.26), scale=40.0, tex=256)
    M["parchment"] = K.pbr("Parchment", "paper", c1=(0.96, 0.89, 0.7), c2=(0.84, 0.74, 0.52), tex=256)
    M["runes"] = K.pbr("Runes", "glow", c1=(0.45, 0.85, 1.0), c2=(0.25, 0.55, 0.9), glow=2.0, tex=256)


# ================================================================= shell ====

def floor_and_ceiling():
    # Planks running front to back, staggered joints.
    x = X0
    i = 0
    while x < X1 - 0.01:
        width = 0.44
        z = Z0 - rng.uniform(0.0, 1.6)
        while z < Z1:
            length = rng.uniform(3.5, 5.0)
            z_from, z_to = max(z, Z0), min(z + length, Z1)
            if z_to - z_from > 0.05:
                box("Plank", "floor", (x + width / 2, -0.02, (z_from + z_to) / 2), (width - 0.006, 0.04, z_to - z_from - 0.006), bevel=0.004)
            z += length
        x += width
        i += 1
    box("Ceiling", "ceiling", (3, H + 0.05, 4), (12.4, 0.1, 14.4), bevel=0.005, uv=2.0)


def wall_segment(wall, a0, a1, y0, y1, mat="plaster", depth=0.2, inset=0.0):
    if a1 - a0 < 0.01 or y1 - y0 < 0.01:
        return
    mid, length = (a0 + a1) / 2, a1 - a0
    t = depth
    if wall == 0:
        box("Wall", mat, (mid, (y0 + y1) / 2, Z0 - t / 2 + inset), (length, y1 - y0, t), bevel=0.01, uv=1.5)
    elif wall == 2:
        box("Wall", mat, (mid, (y0 + y1) / 2, Z1 + t / 2 - inset), (length, y1 - y0, t), bevel=0.01, uv=1.5)
    elif wall == 1:
        box("Wall", mat, (X0 - t / 2 + inset, (y0 + y1) / 2, mid), (t, y1 - y0, length), bevel=0.01, uv=1.5)
    else:
        box("Wall", mat, (X1 + t / 2 - inset, (y0 + y1) / 2, mid), (t, y1 - y0, length), bevel=0.01, uv=1.5)


def wall(wall_id, length, start, openings):
    """Plaster above a stone wainscot, round rectangular openings."""
    cursor = start
    for along, width, bottom, top in sorted(openings):
        for y0, y1, mat, inset in ((0.0, 0.9, "stone", 0.04), (0.9, H, "plaster", 0.0)):
            wall_segment(wall_id, cursor, along - width / 2, y0, y1, mat, 0.2 + inset, inset)
        wall_segment(wall_id, along - width / 2, along + width / 2, 0.0, bottom, "stone", 0.24, 0.04)
        wall_segment(wall_id, along - width / 2, along + width / 2, top, H, "plaster")
        cursor = along + width / 2
    for y0, y1, mat, inset in ((0.0, 0.9, "stone", 0.04), (0.9, H, "plaster", 0.0)):
        wall_segment(wall_id, cursor, start + length, y0, y1, mat, 0.2 + inset, inset)


def on_wall(wall_id, along, y, out=0.0):
    """A point on a wall's inner face (out = towards the room)."""
    if wall_id == 0:
        return Vector((along, y, Z0 + out))
    if wall_id == 2:
        return Vector((along, y, Z1 - out))
    if wall_id == 1:
        return Vector((X0 + out, y, along))
    return Vector((X1 - out, y, along))


def wall_yaw(wall_id):
    return {0: 0.0, 2: math.pi, 1: -math.pi / 2, 3: math.pi / 2}[wall_id]


def window(wall_id, along, name):
    """Leaded stained glass in a timber frame, under a bevelled stone arch."""
    yaw = wall_yaw(wall_id)
    height = WIN_TOP - WIN_BOTTOM
    cy = (WIN_BOTTOM + WIN_TOP) / 2
    c = on_wall(wall_id, along, cy, 0.0)
    box(name + "_Glass", "glass", tuple(c), (WIN_W, height, 0.02), yaw, bevel=0.002, uv=2.2)
    across = Vector((math.cos(yaw), 0, -math.sin(yaw)))
    inward = {0: Vector((0, 0, 1)), 2: Vector((0, 0, -1)), 1: Vector((1, 0, 0)), 3: Vector((-1, 0, 0))}[wall_id]

    def at(dx, dy, out=0.06):
        p = c + across * dx + Vector((0, dy, 0)) + inward * out
        return (p.x, p.y, p.z)
    for dx, dy, sx, sy in ((0, -height / 2, WIN_W + 0.16, 0.08), (0, height / 2, WIN_W + 0.16, 0.08), (-WIN_W / 2, 0, 0.08, height),
                           (WIN_W / 2, 0, 0.08, height), (0, 0, 0.05, height), (0, height * 0.22, WIN_W, 0.05)):
        box(name + "_Frame", "timber", at(dx, dy), (sx, sy, 0.1), yaw, bevel=0.01, uv=0.8)
    # Stone sill and an arch of voussoirs over the head.
    box(name + "_Sill", "stone", at(0, -height / 2 - 0.06, 0.1), (WIN_W + 0.4, 0.1, 0.24), yaw, bevel=0.02, uv=0.8)
    stones = 9
    r = WIN_W / 2 + 0.12
    top_center = c + Vector((0, height / 2 - WIN_W * 0.18, 0)) + inward * 0.08
    for k in range(stones):
        a = math.pi * (k + 0.5) / stones
        p = top_center + across * (math.cos(a) * r) + Vector((0, math.sin(a) * r * 0.42, 0))
        box(name + "_Voussoir", "stone", (p.x, p.y, p.z), (0.24, 0.16, 0.18), yaw, bevel=0.02, uv=0.8)


def framing():
    for w in range(4):
        length = 12.0 if w % 2 == 0 else 14.0
        mid = 3.0 if w % 2 == 0 else 4.0
        for y, h, d in ((0.95, 0.08, 0.09), (H - 0.12, 0.2, 0.08)):
            c = on_wall(w, mid, y, d / 2)
            box("Rail", "timber", tuple(c), (length, h, d), wall_yaw(w), bevel=0.01, uv=0.8)
    for cx, cz in ((X0, Z0), (X1, Z0), (X0, Z1), (X1, Z1)):
        box("CornerPost", "timber", (cx, H / 2, cz), (0.26, H, 0.26), bevel=0.02, uv=0.8)
    # Posts between the windows.
    for z in (-1.75, 1.72, 4.17, 6.62, 9.0):
        box("Post", "timber", (X0 + 0.08, H / 2, z), (0.16, H, 0.2), bevel=0.015, uv=0.8)
    for x in (-1.0, 3.1, 7.7):
        box("Post", "timber", (x, H / 2, Z1 - 0.08), (0.2, H, 0.16), bevel=0.015, uv=0.8)
    for x in range(-2, 9, 2):
        box("Beam", "timber", (x, BEAM_BOTTOM + 0.14, 4), (0.24, 0.3, 14.2), bevel=0.02, uv=0.8)
        for z in (0.0, 8.0):
            box("Brace", "timber", (x, BEAM_BOTTOM + 0.45, z), (0.12, 0.5, 0.12), bevel=0.01, uv=0.8)
            for s in (-1, 1):
                box("Knee", "timber", (x, BEAM_BOTTOM - 0.05, z + s * 0.25), (0.1, 0.1, 0.5), 0, bevel=0.01, uv=0.8)
    for z in (1.0, 5.0, 9.0):
        box("CrossBeam", "timber", (3, H - 0.27, z), (12.2, 0.2, 0.18), bevel=0.015, uv=0.8)


# ============================================================ furniture ====

def door_nursery():
    g = "Interact_Door_Nursery"
    zc = Z0 + 0.03
    box("DoorLeaf", "oak", (0.79, 1.15, zc), (1.1, 2.3, 0.07), group=g, bevel=0.01, uv=0.8)
    for y, h in ((0.6, 0.7), (1.6, 0.8)):
        box("DoorPanel", "timber", (0.79, y, zc + 0.045), (0.82, h, 0.03), group=g, bevel=0.012, uv=0.8)
    for y in (0.4, 1.9):
        box("Strap", "iron", (0.79, y, zc + 0.065), (1.0, 0.05, 0.012), group=g, bevel=0.004, uv=0.3)
    soft(K.blob("Knob", B(1.2, 1.05, zc + 0.09), (0.04, 0.04, 0.04), 8, 6), "brass", g, uv=0.2)
    # Stone archway round the door.
    for k in range(9):
        a = math.pi * (k + 0.5) / 9
        p = (0.79 + math.cos(a) * 0.72, 2.3 + math.sin(a) * 0.45, Z0 + 0.06)
        box("ArchStone", "stone", p, (0.26, 0.2, 0.22), bevel=0.02, uv=0.8)
    for x in (0.79 - 0.7, 0.79 + 0.7):
        box("Jamb", "stone", (x, 1.15, Z0 + 0.06), (0.22, 2.3, 0.24), bevel=0.02, uv=0.8)


def entrance():
    box("EntryLeaf", "oak", (X0 + 0.04, 1.1, 10.0), (0.07, 2.2, 1.1), bevel=0.01, uv=0.8)
    box("EntryHead", "timber", (X0 + 0.06, 2.28, 10.0), (0.18, 0.14, 1.34), bevel=0.012, uv=0.8)
    for y, h in ((0.6, 0.7), (1.6, 0.7)):
        box("EntryPanel", "timber", (X0 + 0.09, y, 10.0), (0.03, h, 0.8), bevel=0.01, uv=0.8)


def counter():
    g = "Interact_Counter"
    cx, cz = 7.4, Z1 - 0.38
    box("CounterBody", "oak", (cx, 0.47, cz), (1.7, 0.86, 0.62), group=g, bevel=0.02, uv=0.8)
    box("CounterPlinth", "timber", (cx, 0.05, cz), (1.8, 0.1, 0.7), group=g, bevel=0.015, uv=0.8)
    box("CounterTop", "timber", (cx, 0.95, cz), (1.86, 0.07, 0.76), group=g, bevel=0.025, uv=0.8)
    for row in range(2):
        for col in range(3):
            x = cx - 0.55 + col * 0.55
            y = 0.33 + row * 0.33
            box("Drawer", "oak", (x, y, cz - 0.32), (0.5, 0.28, 0.04), group=g, bevel=0.012, uv=0.6)
            box("DrawerInset", "timber", (x, y, cz - 0.345), (0.42, 0.2, 0.012), group=g, bevel=0.006, uv=0.6)
            handle = K.tube("Handle", K.curve(B(x - 0.07, y, cz - 0.36), B(x, y - 0.025, cz - 0.39), B(x + 0.07, y, cz - 0.36), 5), [0.014] * 5,
                            sides=6)
            soft(handle, "brass", g, uv=0.2)
    for s in (-1, 1):
        box("Pilaster", "timber", (cx + s * 0.86, 0.47, cz - 0.31), (0.08, 0.86, 0.06), group=g, bevel=0.012, uv=0.6)
    # Brass scales and a stack of books on the top.
    soft(K.lathe("ScalesBase", [(0.07, 0.0), (0.06, 0.02), (0.015, 0.03), (0.012, 0.32)], 10, matrix=Matrix.Translation(B(7.1, 0.985, cz))),
         "brass", g, uv=0.2)
    soft(K.tube("ScalesBeam", [B(6.9, 1.3, cz), B(7.1, 1.31, cz), B(7.3, 1.3, cz)], [0.014] * 3, sides=6), "brass", g, uv=0.2)
    for x, dy in ((6.9, 0.0), (7.3, 0.03)):
        soft(K.lathe("ScalesPan", [(0.002, 0.0), (0.07, 0.012), (0.075, 0.02)], 12, matrix=Matrix.Translation(B(x, 1.15 + dy, cz))), "brass", g,
             uv=0.2)
    books(7.85, 0.985, cz, 4, g)


def books(x, y, z, count, group=None, yaw=0.3):
    for k in range(count):
        mat = ("leather_r", "leather_g", "leather_b", "leather_k")[k % 4]
        h = 0.045 + 0.01 * (k % 2)
        w, d = 0.24 - 0.02 * (k % 3), 0.17
        jitter = rng.uniform(-0.15, 0.15)
        box("Book", mat, (x, y + h / 2, z), (w, h, d), yaw + jitter, group=group, bevel=0.006, uv=0.3)
        box("BookPages", "paper", (x + 0.006, y + h / 2, z), (w - 0.02, h * 0.75, d + 0.004), yaw + jitter, group=group, bevel=0.002, uv=0.3)
        y += h


def bottle(x, y, z, size, liquid):
    soft(K.lathe("Bottle", [(0.004, 0.0), (size, 0.01), (size * 1.05, size * 1.6), (size * 0.4, size * 2.2), (size * 0.32, size * 2.9)], 10,
                 matrix=Matrix.Translation(B(x, y, z))), liquid, uv=0.15)
    soft(K.lathe("Cork", [(size * 0.34, size * 2.85), (size * 0.36, size * 3.3)], 8, matrix=Matrix.Translation(B(x, y, z))), "cork", uv=0.1)


def potion_shelves():
    x = X1 - 0.2
    box("ShelfBack", "oak", (X1 - 0.03, 1.75, 4.0), (0.04, 1.8, 1.9), bevel=0.01, uv=0.8)
    for s in (-1, 1):
        box("ShelfSide", "timber", (x, 1.75, 4.0 + s * 0.95), (0.34, 1.8, 0.05), bevel=0.012, uv=0.8)
    liquids = ("potion_g", "potion_p", "potion_a", "potion_b")
    for t, y in enumerate((0.95, 1.4, 1.85, 2.3, 2.62)):
        box("Shelf", "oak", (x, y, 4.0), (0.34, 0.04, 1.9), bevel=0.01, uv=0.8)
        box("ShelfLip", "timber", (x - 0.16, y + 0.03, 4.0), (0.02, 0.05, 1.9), bevel=0.006, uv=0.8)
        if y > 2.5:
            continue
        for i in range(6):
            z = 3.25 + i * 0.3
            if t == 2 and i in (2, 3):
                continue
            bottle(x, y + 0.02, z, 0.035 + 0.01 * ((i + t) % 3), liquids[(i + t) % 4])
        if t == 2:
            books(x, y + 0.02, 4.0, 3, yaw=math.pi / 2)


def hearth():
    zc = Z1
    box("HearthBack", "hearth", (3.0, 0.8, zc - 0.15), (1.8, 1.6, 0.3), bevel=0.03, uv=0.8)
    for s in (-1, 1):
        box("HearthSide", "hearth", (3.0 + s * 0.78, 0.65, zc - 0.38), (0.26, 1.3, 0.62), bevel=0.03, uv=0.8)
    box("Mantel", "oak", (3.0, 1.36, zc - 0.36), (2.0, 0.12, 0.74), bevel=0.02, uv=0.8)
    for k in range(5):
        a = math.pi * (k + 0.5) / 5
        box("HearthArch", "hearth", (3.0 + math.cos(a) * 0.55, 1.05 + math.sin(a) * 0.2, zc - 0.68), (0.24, 0.16, 0.12), bevel=0.02, uv=0.8)
    box("Embers", "embers", (3.0, 0.07, zc - 0.4), (0.9, 0.06, 0.36), bevel=0.02, uv=0.5)
    for k in range(3):
        soft(K.lathe("Log", [(0.05, 0.0), (0.05, 0.6)], 8, matrix=Matrix.Translation(B(2.72 + k * 0.05, 0.09 + 0.04 * (k % 2), zc - 0.4 + (k - 1) * 0.1))
                     @ Matrix.Rotation(math.pi / 2, 4, "Y")), "timber", uv=0.3)
    g = "Interact_Cauldron"
    c = B(3.0, 0.48, zc - 0.4)
    soft(K.lathe("Cauldron", [(0.12, -0.3), (0.28, -0.22), (0.34, -0.05), (0.31, 0.15), (0.28, 0.2), (0.3, 0.23)], 14, folds=0,
                 matrix=Matrix.Translation(c)), "copper", g, uv=0.3)
    soft(K.lathe("CauldronRim", [(0.3, 0.2), (0.33, 0.235), (0.29, 0.25)], 14, closed=True, matrix=Matrix.Translation(c)), "iron", g, uv=0.3)
    soft(K.lathe("Brew", [(0.002, 0.18), (0.28, 0.185), (0.28, 0.2)], 14, matrix=Matrix.Translation(c)), "cauldron_brew", g, uv=0.3)
    for s in (-1, 1):
        soft(K.tube("CauldronHandle", K.curve(c + Vector((s * 0.28, 0, 0.1)), c + Vector((s * 0.4, 0, 0.18)), c + Vector((s * 0.3, 0, 0.26)), 5),
                    [0.025] * 5, sides=6), "iron", g, uv=0.2)
    soft(K.tube("Hook", [c + Vector((0, 0, 0.25)), c + Vector((0, 0, 0.55)), c + Vector((0, 0.1, 0.62))], [0.02] * 3, sides=5), "iron", g, uv=0.2)


def map_board():
    g = "Interact_MapBoard"
    x = X1 - 0.05
    box("BoardFrame", "timber", (x, 1.65, 9.4), (0.07, 1.05, 1.45), group=g, bevel=0.02, uv=0.6)
    box("BoardCork", "cork", (x - 0.04, 1.65, 9.4), (0.03, 0.88, 1.28), group=g, bevel=0.005, uv=0.6)
    box("MapSheet", "parchment", (x - 0.06, 1.7, 9.35), (0.01, 0.6, 0.85), group=g, bevel=0.003, uv=1.0)
    for i in range(4):
        soft(K.blob("Pin", B(x - 0.08, 1.5 + (i % 2) * 0.35, 9.0 + i * 0.25), (0.02, 0.02, 0.02), 6, 4), ("potion_g", "potion_p", "potion_a", "potion_b")[i],
             g, uv=0.1)


def grimoire():
    g = "Interact_Grimoire"
    x = X1 - 0.2
    box("NicheShelf", "oak", (x, 1.45, -1.4), (0.36, 0.05, 0.72), group=g, bevel=0.01, uv=0.6)
    for k in range(2):
        box("GrimoireCover", "leather_r", (x, 1.55, -1.56 + k * 0.32), (0.25, 0.035, 0.32), 0.0, group=g, bevel=0.008, uv=0.3)
    box("GrimoirePages", "paper", (x, 1.58, -1.4), (0.23, 0.05, 0.6), group=g, bevel=0.01, uv=0.3)
    box("GrimoireRunes", "runes", (x, 1.61, -1.4), (0.13, 0.006, 0.42), group=g, bevel=0.002, uv=0.3)
    soft(K.blob("GrimoireClasp", B(x - 0.13, 1.56, -1.4), (0.012, 0.03, 0.02), 6, 4), "brass", g, uv=0.1)


def lantern(i, x, z):
    g = "Lantern%d" % i
    y = BEAM_BOTTOM - 0.55
    soft(K.tube("Chain", [B(x, BEAM_BOTTOM, z), B(x, y + 0.32, z)], [0.012, 0.012], sides=4), "iron", g, uv=0.2)
    soft(K.lathe("LanternCap", [(0.002, 0.34), (0.06, 0.3), (0.13, 0.24), (0.12, 0.22)], 8, matrix=Matrix.Translation(B(x, y, z))), "brass", g, uv=0.2)
    soft(K.lathe("LanternGlass", [(0.002, 0.03), (0.1, 0.05), (0.11, 0.2), (0.002, 0.22)], 8, matrix=Matrix.Translation(B(x, y, z))),
         "lantern_glass", g, uv=0.2)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        box("LanternBar", "brass", (x + math.cos(a) * 0.105, y + 0.13, z + math.sin(a) * 0.105), (0.02, 0.2, 0.02), group=g, bevel=0.005, uv=0.2)
    soft(K.lathe("LanternBase", [(0.12, 0.04), (0.13, 0.02), (0.06, 0.0), (0.002, -0.02)], 8, matrix=Matrix.Translation(B(x, y, z))), "brass", g,
         uv=0.2)


def rug(name, mat, cx, cz, sx, sz):
    obj = K.block(name, B(cx, 0.008, cz), (sx, sz, 0.014))
    part(obj, mat, bevel=0.006, uv=max(sx, sz))
    for side in (-1, 1):
        for k in range(int(sx / 0.16)):
            x = cx - sx / 2 + 0.08 + k * 0.16
            soft(K.tube("Fringe", [B(x, 0.006, cz + side * sz / 2), B(x, 0.004, cz + side * (sz / 2 + 0.07))], [0.012, 0.008], sides=4), mat, uv=0.2)


def plant(x, z, s):
    pot = Matrix.Translation(B(x, 0.0, z)) @ Matrix.Diagonal((s, s, s, 1.0))
    soft(K.lathe("Pot", [(0.12, 0.0), (0.16, 0.05), (0.19, 0.32), (0.22, 0.34), (0.22, 0.38), (0.19, 0.38)], 12, matrix=pot), "terracotta", uv=0.3)
    soft(K.lathe("Soil", [(0.18, 0.33), (0.002, 0.35)], 10, matrix=pot), "soil", uv=0.3)
    for k in range(9):
        a = k * 2.399
        length = (0.35 + 0.25 * rng.random()) * s
        rise = (0.25 + 0.3 * rng.random()) * s
        base = B(x, 0.35 * s, z)
        tip = base + Vector((math.cos(a) * length, math.sin(a) * length, rise))
        mid = base + Vector((math.cos(a) * length * 0.4, math.sin(a) * length * 0.4, rise * 1.25))
        pts = K.curve(base, mid, tip, 6)
        widths = [0.01, 0.06 * s, 0.1 * s, 0.11 * s, 0.07 * s, 0.01]
        soft(K.tube("Leaf", pts, widths, [0.008] * 6, sides=6, up=(math.cos(a), math.sin(a), 0.4)), "leaf" if k % 2 else "leaf2", uv=0.2)


# =================================================================== room ====

def build():
    materials()
    floor_and_ceiling()
    left = [(z, WIN_W, WIN_BOTTOM, WIN_TOP) for z in (0.5, 2.95, 5.4, 7.85)]
    wall(1, 14, Z0, left + [(10.0, 1.1, 0.0, 2.2)])
    wall(0, 12, X0, [(5.6, WIN_W, WIN_BOTTOM, WIN_TOP), (0.79, 1.2, 0.0, 2.4)])
    wall(2, 12, X0, [(0.6, WIN_W, WIN_BOTTOM, WIN_TOP), (5.4, WIN_W, WIN_BOTTOM, WIN_TOP)])
    wall(3, 14, Z0, [(1.2, WIN_W, WIN_BOTTOM, WIN_TOP), (6.8, WIN_W, WIN_BOTTOM, WIN_TOP)])
    for z in (0.5, 2.95, 5.4, 7.85):
        window(1, z, "WindowL")
    window(0, 5.6, "WindowB")
    for x in (0.6, 5.4):
        window(2, x, "WindowF")
    for z in (1.2, 6.8):
        window(3, z, "WindowR")
    framing()
    door_nursery()
    entrance()
    counter()
    potion_shelves()
    hearth()
    map_board()
    grimoire()
    for i, (x, z) in enumerate([(0, 1.5), (4, 1.5), (8, 1.5), (0, 7.5), (4, 7.5), (8, 7.5)]):
        lantern(i, x, z)
    rug("RugEntrance", "rug_b", -1.6, 9.4, 2.2, 1.4)
    rug("RugCentre", "rug_a", 4.4, 6.4, 3.2, 2.2)
    for x, z, s in ((-2.5, -2.5, 1.1), (8.5, 10.5, 1.0), (-2.5, 10.9, 0.8), (1.9, 10.6, 0.9), (4.2, 10.6, 0.9)):
        plant(x, z, s)
    # Merge by group: the clickable parts and each lantern stay whole, the
    # rest is merged per material.
    groups = {}
    for obj in K.PARTS:
        groups.setdefault(obj["group"], []).append(obj)
    for name, objs in groups.items():
        K.join(objs, name.replace("mat:", "Room_"))


if __name__ == "__main__":
    K.reset()
    K.DECIMATE = 0.3
    K.HARD_DECIMATE = 0.35
    build()
    K.export(os.path.join(OUT, "room_front_office_hq.glb"), {"export_animations": False, "export_skins": False, "export_morph": False})
