"""The enlarged shop building, 24 x 18 m (Blender, run in background):

    blender --background --factory-startup --python tools/build_room_xl.py

Keeps the old room's interactive pieces (the hearth and cauldron, the
grimoire, the map board, the door to the nursery, the potion wall shelf,
the six brass lanterns, the rugs) from room_front_office_hq.glb, moved to
their places in the bigger building, and builds a new shell around them:
    - a 24 x 18 m oak plank floor crossed by two paved stone aisles,
    - 4 m walls (plaster over a stone wainscot) with the tall windows where
      the game expects them (RoomBuilder._compute_windows), a door on the
      left wall near the front,
    - tie beams at 2.85 m (hanging plants and lanterns hook on them), then a
      cathedral glass roof in oak rafters and wrought-iron glazing bars up
      to a 6.5 m ridge,
    - a wooden mezzanine gallery along the right wall at 3.4 m with a
      balustrade and a side staircase.
Material names match the old room (FloorPlanks, Plaster, Stone, Timber, Oak,
Iron, StainedGlass...), so RoomLook dresses them the same way.
Exports assets/models/room_front_office_xl.glb (room origin: x from -3 to 21,
z from -3 to 15).
"""
import bpy
import bmesh
import math
from mathutils import Vector, Matrix

ROOT = r"C:/Users/DELL/Documents/botanical-haven/assets/models/"
X0, X1, Z0, Z1 = -3.0, 21.0, -3.0, 15.0
WALL = 4.0
RIDGE = 6.5
BEAM_Y = 2.85
WIN_W, WIN_B, WIN_T, WIN_S = 2.2, 0.35, 3.25, 2.45

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=ROOT + "room_front_office_hq.glb")

# glTF (Godot) Y-up is Blender Z-up: Godot (x, y, z) -> Blender (x, -z, y).
def B(x, y, z):
    return Vector((x, -z, y))


keep_move = {
    # Godot offset per object.
    "Interact_Cauldron": (0.0, 0.0, 4.0), "Room_hearth": (0.0, 0.0, 4.0), "Room_embers": (0.0, 0.0, 4.0),
    "Interact_Grimoire": (12.0, 0.0, 0.0), "Interact_MapBoard": (12.0, 0.0, 0.0),
    "Room_cork": (12.0, 0.0, 0.0), "Room_potion_a": (12.0, 0.0, 0.0), "Room_potion_b": (12.0, 0.0, 0.0),
    "Room_potion_g": (12.0, 0.0, 0.0), "Room_potion_p": (12.0, 0.0, 0.0), "Room_leather_b": (12.0, 0.0, 0.0),
    "Room_leather_g": (12.0, 0.0, 0.0), "Room_leather_r": (12.0, 0.0, 0.0), "Room_paper": (12.0, 0.0, 0.0),
    "Interact_Door_Nursery": (0.0, 0.0, 0.0), "Room_rug_a": (5.0, 0.0, 2.0), "Room_rug_b": (0.0, 0.0, 3.0),
}
lanterns = []
materials = {m.name: m for m in bpy.data.materials}
for obj in list(bpy.data.objects):
    if obj.type != "MESH":
        continue
    name = obj.name
    if name.startswith("Lantern"):
        lanterns.append(obj)
        continue
    if name in keep_move:
        dx, dy, dz = keep_move[name]
        obj.data.transform(Matrix.Translation(B(dx, dy, dz)))
        continue
    bpy.data.objects.remove(obj, do_unlink=True)

# Six more lanterns over the new half of the shop.
for k, obj in enumerate(list(lanterns)):
    copy = obj.copy()
    copy.data = obj.data.copy()
    copy.data.transform(Matrix.Translation(B(12.0, 0.0, 4.0 if k >= 3 else 3.0)))
    copy.name = "Lantern%d" % (6 + k)
    bpy.context.scene.collection.objects.link(copy)


def mat(name, color, rough=0.7, metal=0.0, alpha=1.0, emit=None, strength=1.0):
    if name in materials:
        return materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    c = tuple(int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)) + (1.0,)
    bsdf.inputs["Base Color"].default_value = c
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND"
    if emit:
        e = tuple(int(emit[i:i + 2], 16) / 255 for i in (1, 3, 5)) + (1.0,)
        bsdf.inputs["Emission Color"].default_value = e
        bsdf.inputs["Emission Strength"].default_value = strength
    materials[name] = m
    return m


FLOOR = mat("FloorPlanks", "#9a6b43", 0.6)
PLASTER = mat("Plaster", "#e8dcc6", 0.9)
STONE = mat("Stone", "#9a948a", 0.9)
TIMBER = mat("Timber", "#5a3a22", 0.7)
OAK = mat("Oak", "#8a6a48", 0.7)
IRON = mat("Iron", "#2a2a2e", 0.45, 0.8)
GLASS = mat("StainedGlass", "#f2d9a0", 0.2, emit="#ffd890", strength=0.6)
ROOF = mat("RoofGlass", "#e8f4f2", 0.05, alpha=0.18)
PAVING = mat("PavingStone", "#a8a092", 0.85)


class Mesh:
    """Accumulates boxes (in Godot coordinates) into one mesh object."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []

    def box(self, centre, size, material, rot_y=0.0, rot_x=0.0):
        if material not in self.mats:
            self.mats.append(material)
        idx = self.mats.index(material)
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        corners = [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz), (-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]
        rx = Matrix.Rotation(rot_x, 3, "X")
        ry = Matrix.Rotation(rot_y, 3, "Y")
        verts = []
        for c in corners:
            v = ry @ (rx @ Vector(c)) + Vector(centre)
            verts.append(self.bm.verts.new(B(v.x, v.y, v.z)))
        for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)):
            face = self.bm.faces.new([verts[i] for i in f])
            face.material_index = idx

    def quad(self, pts, material):
        if material not in self.mats:
            self.mats.append(material)
        verts = [self.bm.verts.new(B(*p)) for p in pts]
        face = self.bm.faces.new(verts)
        face.material_index = self.mats.index(material)

    def finish(self):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me)
        for m in self.mats:
            me.materials.append(m)
        obj = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


W, D = X1 - X0, Z1 - Z0
CX, CZ = (X0 + X1) / 2, (Z0 + Z1) / 2

# Floor and paved aisles.
floor = Mesh("Room_floor")
floor.box((CX, -0.03, CZ), (W, 0.06, D), FLOOR)
floor.finish()
paving = Mesh("Room_paving")
paving.box((CX, 0.004, 6.0), (W - 1.0, 0.01, 1.8), PAVING)
paving.box((9.0, 0.004, CZ), (1.8, 0.01, D - 1.0), PAVING)
for k in range(10):
    paving.box((-1.0 + k * 2.3, 0.008, 6.0), (0.04, 0.01, 1.8), STONE)
paving.finish()

# Windows the game expects (RoomBuilder._compute_windows with 24 x 18).
windows = []
z = 0.5
while z + WIN_W / 2 + 0.3 <= Z1:
    if z + WIN_W / 2 < 13.3:  # leave the door bay free
        windows.append((1, z))
    z += WIN_S
x = X0 + 8.6
while x + WIN_W / 2 + 0.3 <= X1:
    windows.append((0, x))
    x += WIN_S
for t in (0.3, 0.7):
    windows.append((2, X0 + W * t))
    windows.append((3, Z0 + D * t))
door = (1, 14.0, 1.3, 2.4)  # wall, along, width, height
nursery_door = (0, 0.79, 1.3, 2.3)

walls = Mesh("Room_plaster")
stone = Mesh("Room_stone")
glass = Mesh("Room_glass")
frames = Mesh("Room_timber")


def openings_on(wall):
    out = [(a - WIN_W / 2, a + WIN_W / 2, WIN_B, WIN_T) for (w, a) in windows if w == wall]
    if wall == door[0]:
        out.append((door[1] - door[2] / 2, door[1] + door[2] / 2, 0.0, door[3]))
    if wall == nursery_door[0]:
        out.append((nursery_door[1] - nursery_door[2] / 2, nursery_door[1] + nursery_door[2] / 2, 0.0, nursery_door[3]))
    return sorted(out)


def wall_box(wall, a0, a1, y0, y1, material, mesh, t=0.25):
    if a1 - a0 < 0.01 or y1 - y0 < 0.01:
        return
    mid, length = (a0 + a1) / 2, a1 - a0
    if wall == 0:
        mesh.box((mid, (y0 + y1) / 2, Z0 - t / 2), (length, y1 - y0, t), material)
    elif wall == 2:
        mesh.box((mid, (y0 + y1) / 2, Z1 + t / 2), (length, y1 - y0, t), material)
    elif wall == 1:
        mesh.box((X0 - t / 2, (y0 + y1) / 2, mid), (t, y1 - y0, length), material)
    else:
        mesh.box((X1 + t / 2, (y0 + y1) / 2, mid), (t, y1 - y0, length), material)


for wall in range(4):
    start, end = (X0, X1) if wall % 2 == 0 else (Z0, Z1)
    holes = openings_on(wall)
    cursor = start
    for (a0, a1, y0, y1) in holes:
        # Solid wall up to the opening, then above and below it.
        wall_box(wall, cursor, a0, 0.0, 1.1, STONE, stone)
        wall_box(wall, cursor, a0, 1.1, WALL, PLASTER, walls)
        wall_box(wall, a0, a1, y1, WALL, PLASTER, walls)
        if y0 > 0.0:
            wall_box(wall, a0, a1, 0.0, y0, STONE, stone)
        cursor = a1
    wall_box(wall, cursor, end, 0.0, 1.1, STONE, stone)
    wall_box(wall, cursor, end, 1.1, WALL, PLASTER, walls)
    # Glass and an oak frame in each window opening.
    for (a0, a1, y0, y1) in holes:
        if y0 == 0.0:
            continue
        wall_box(wall, a0, a1, y0, y1, GLASS, glass, t=0.03)
        for (b0, b1, c0, c1) in ((a0, a0 + 0.08, y0, y1), (a1 - 0.08, a1, y0, y1), (a0, a1, y0, y0 + 0.08), (a0, a1, y1 - 0.08, y1),
                                 ((a0 + a1) / 2 - 0.03, (a0 + a1) / 2 + 0.03, y0, y1), (a0, a1, (y0 + y1) / 2 - 0.03, (y0 + y1) / 2 + 0.03)):
            wall_box(wall, b0, b1, c0, c1, TIMBER, frames, t=0.12)
walls.finish()
stone.finish()
glass.finish()

# Tie beams at 2.85 m every 2 m (where hanging plants hook), posts, wall plate.
x = X0 + 1.0
while x <= X1 - 0.4:
    frames.box((x, BEAM_Y + 0.1, CZ), (0.2, 0.2, D), TIMBER)
    x += 2.0
for zz in (Z0 + 0.1, Z1 - 0.1):
    frames.box((CX, WALL - 0.1, zz), (W, 0.2, 0.2), TIMBER)
for xx in (X0 + 0.1, X1 - 0.1):
    frames.box((xx, WALL - 0.1, CZ), (0.2, 0.2, D), TIMBER)

# The cathedral glass roof: ridge along X, oak rafters, iron glazing bars.
roof = Mesh("Room_roof")
half = D / 2
pitch = math.atan2(RIDGE - WALL, half)
slope = math.hypot(half, RIDGE - WALL)
for side in (-1, 1):
    # The glass slope (one thin box per side).
    zc = CZ + side * half / 2
    yc = (WALL + RIDGE) / 2
    roof.box((CX, yc, zc), (W, 0.02, slope), ROOF, rot_x=-side * pitch)
    x = X0
    while x <= X1 + 0.01:
        roof.box((x, yc - 0.06, zc), (0.12, 0.16, slope), OAK, rot_x=-side * pitch)
        x += 2.0
    for k in range(1, 5):
        t = k / 5
        zz = CZ + side * half * (1 - t)
        yy = WALL + (RIDGE - WALL) * t
        roof.box((CX, yy - 0.04, zz), (W, 0.04, 0.04), IRON)
roof.box((CX, RIDGE, CZ), (W, 0.18, 0.18), OAK)
# Gable ends: glass triangles framed in oak.
for xx in (X0, X1):
    for side in (-1, 1):
        roof.quad([(xx, WALL, CZ + side * half), (xx, WALL, CZ), (xx, RIDGE, CZ)], ROOF)
    roof.box((xx, (WALL + RIDGE) / 2, CZ), (0.12, RIDGE - WALL, 0.12), OAK)
roof.finish()

# The mezzanine gallery along the right wall, with a balustrade and stairs.
mezz = Mesh("Room_oak")
MX0, MZ0, MZ1, MY = X1 - 3.4, Z0, 9.0, 3.4
mezz.box(((MX0 + X1) / 2, MY, (MZ0 + MZ1) / 2), (X1 - MX0, 0.12, MZ1 - MZ0), OAK)
for zz in (MZ0 + 0.3, (MZ0 + MZ1) / 2, MZ1 - 0.2):
    mezz.box((MX0 + 0.15, MY / 2, zz), (0.2, MY, 0.2), TIMBER)
mezz.box((MX0, MY + 0.5, (MZ0 + MZ1) / 2), (0.08, 0.06, MZ1 - MZ0), TIMBER)
zz = MZ0 + 0.3
while zz < MZ1:
    mezz.box((MX0, MY + 0.27, zz), (0.04, 0.5, 0.04), IRON)
    zz += 0.45
mezz.box(((MX0 + X1) / 2, MY + 0.5, MZ1), (X1 - MX0, 0.06, 0.08), TIMBER)
# Stairs down from the gallery towards the front, along the right wall.
steps = 17
for k in range(steps):
    yy = MY - (k + 0.5) * MY / steps
    mezz.box((X1 - 0.65, yy, MZ1 + 0.15 + k * 0.27), (1.1, 0.06, 0.3), OAK)
mezz.box((X1 - 1.25, MY / 2, MZ1 + steps * 0.27 / 2), (0.06, 0.06, steps * 0.29), TIMBER, rot_x=math.atan2(MY, steps * 0.27))
mezz.finish()
frames.finish()

bpy.ops.export_scene.gltf(filepath=ROOT + "room_front_office_xl.glb", export_format="GLB", export_apply=True)
tris = 0
for obj in bpy.data.objects:
    if obj.type == "MESH":
        obj.data.calc_loop_triangles()
        tris += len(obj.data.loop_triangles)
print("EXPORTED room_front_office_xl", tris, "triangles")
