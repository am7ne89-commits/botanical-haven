"""High-detail Blender toolkit for Botanical Haven's assets (characters,
creatures, rooms). Imported by the tools/blender_hq_*.py builders.

Modelling standards it enforces:
  - no raw primitives: every part starts as a low cage and gets a
    Subdivision Surface (level 2); hard parts get a Bevel first (support
    loops, soft rounded edges) and a planar Decimate after (flat areas stay
    light); everything is smooth shaded, hard parts by angle;
  - organic shaping: tubes along curves for hair, brows, lips and straps,
    lathes with folds for robes, and programmatic "sculpting" (proportional
    pushes along the normals: eye sockets, nose bridge, cheekbones);
  - procedural PBR materials: every material is a shader-node network
    (Noise, Voronoi, ColorRamp, Bump, roughness variation, metallic, a
    subsurface weight on skin, wax and leaves). glTF cannot carry node
    networks, so each one is baked by Cycles onto a seamless tile (the
    noise is sampled on a 4D torus, so it repeats without seams): colour,
    roughness and normal maps, then mapped on the meshes with box
    projection at world scale. Godot gets real textures: wood grain, stone
    depth, brass sheen, glowing glass.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

TAU = 2.0 * math.pi
PARTS = []
_TILES = {}
TEX = 512
## Game-resolution pass after the level-2 subdivision: a Collapse decimate
## keeps the smooth subdivided silhouette with fewer triangles (the
## integrated GPU it runs on). 1.0 = keep everything.
DECIMATE = 0.35
## The same pass on hard parts after the planar clean-up (rooms).
HARD_DECIMATE = 1.0


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PARTS.clear()
    _TILES.clear()


def lin(color):
    """sRGB colour (as picked on screen) -> linear (what Blender wants)."""
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in color[:3])


# =============================================================== nodes ====

class Nodes:
    """Small helper to write shader-node networks."""

    def __init__(self, material):
        self.tree = material.node_tree
        self.nodes = self.tree.nodes
        self.links = self.tree.links

    def node(self, kind, **values):
        n = self.nodes.new(kind)
        for key, value in values.items():
            if key in n.inputs:
                n.inputs[key].default_value = value
            else:
                setattr(n, key, value)
        return n

    def link(self, output, target):
        self.links.new(output, target)

    def math(self, op, a, b=0.0, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                self.link(v, n.inputs[i])
        return n.outputs[0]

    def mix(self, a, b, fac):
        n = self.node("ShaderNodeMix", data_type="RGBA")
        for socket, v in ((n.inputs[6], a), (n.inputs[7], b), (n.inputs[0], fac)):
            if isinstance(v, (int, float)):
                socket.default_value = v
            elif isinstance(v, tuple):
                socket.default_value = (*v, 1.0) if len(v) == 3 else v
            else:
                self.link(v, socket)
        return n.outputs[2]

    def ramp(self, fac, stops):
        n = self.node("ShaderNodeValToRGB")
        r = n.color_ramp
        r.interpolation = "EASE"
        while len(r.elements) < len(stops):
            r.elements.new(0.5)
        for e, (pos, color) in zip(r.elements, stops):
            e.position = pos
            e.color = (*lin(color), 1.0) if isinstance(color, tuple) else (color, color, color, 1.0)
        self.link(fac, n.inputs[0])
        return n.outputs[0]

    def torus(self):
        """Seamless coordinates: the tile's UV wrapped on a 4D torus, as a
        3D vector plus W, so noise repeats exactly at the tile's edges."""
        if hasattr(self, "_torus"):
            return self._torus
        coord = self.node("ShaderNodeTexCoord")
        sep = self.node("ShaderNodeSeparateXYZ")
        self.link(coord.outputs["UV"], sep.inputs[0])
        r = 1.0 / TAU
        u = self.math("MULTIPLY", sep.outputs[0], TAU)
        v = self.math("MULTIPLY", sep.outputs[1], TAU)
        comb = self.node("ShaderNodeCombineXYZ")
        self.link(self.math("MULTIPLY", self.math("COSINE", u), r), comb.inputs[0])
        self.link(self.math("MULTIPLY", self.math("SINE", u), r), comb.inputs[1])
        self.link(self.math("MULTIPLY", self.math("COSINE", v), r), comb.inputs[2])
        w = self.math("MULTIPLY", self.math("SINE", v), r)
        self._torus = (comb.outputs[0], w, sep.outputs[0], sep.outputs[1])
        return self._torus

    def noise(self, scale, detail=4.0, rough=0.55, distortion=0.0, offset=0.0):
        vec, w, _u, _v = self.torus()
        n = self.node("ShaderNodeTexNoise", noise_dimensions="4D", Scale=scale, Detail=detail, Roughness=rough, Distortion=distortion)
        self.link(vec, n.inputs["Vector"])
        self.link(self.math("ADD", w, offset) if offset else w, n.inputs["W"])
        return n.outputs["Fac"]

    def voronoi(self, scale, feature="F1", metric="EUCLIDEAN", output="Distance", randomness=1.0):
        vec, w, _u, _v = self.torus()
        n = self.node("ShaderNodeTexVoronoi", voronoi_dimensions="4D", feature=feature, distance=metric, Scale=scale, Randomness=randomness)
        self.link(vec, n.inputs["Vector"])
        self.link(w, n.inputs["W"])
        return n.outputs[output]

    def stripes(self, axis, count, wobble=None, wobble_amount=0.0, sharp=1.0):
        """0..1 bands across the tile (count must be an integer to tile)."""
        _vec, _w, u, v = self.torus()
        coord = u if axis == "u" else v
        if wobble is not None:
            coord = self.math("ADD", coord, self.math("MULTIPLY", wobble, wobble_amount))
        s = self.math("SINE", self.math("MULTIPLY", coord, TAU * count))
        s = self.math("ADD", self.math("MULTIPLY", s, 0.5), 0.5)
        if sharp != 1.0:
            s = self.math("POWER", s, sharp)
        return s


# =========================================================== materials ====

def _kind_network(nb, kind, p):
    """Returns (color, roughness, height, metallic, emission) for a kind of
    material; p holds its colours and settings."""
    c1 = p.get("c1", (0.8, 0.8, 0.8))
    c2 = p.get("c2", tuple(x * 0.7 for x in c1))
    metal = 0.0
    emission = None
    if kind == "wood":
        warp = nb.noise(p.get("warp_scale", 3.0), 4.0, 0.6)
        grain = nb.stripes("u", p.get("rings", 30), warp, p.get("warp", 0.12), 1.3)
        fine = nb.noise(p.get("fine", 60.0), 2.0, 0.5)
        fac = nb.math("ADD", nb.math("MULTIPLY", grain, 0.75), nb.math("MULTIPLY", fine, 0.25))
        mid = tuple((a + b) / 2 for a, b in zip(c1, c2))
        color = nb.ramp(fac, [(0.0, mid), (0.5, c1), (1.0, tuple(min(1, x * 1.08) for x in c1))])
        rough = nb.ramp(fac, [(0.0, p.get("rough", 0.55) + 0.12), (1.0, p.get("rough", 0.55) - 0.08)])
        height = nb.math("ADD", nb.math("MULTIPLY", grain, 0.6), nb.math("MULTIPLY", fine, 0.4))
    elif kind == "stone":
        cells = nb.voronoi(p.get("scale", 5.0), "DISTANCE_TO_EDGE")
        edge = nb.math("POWER", nb.math("MINIMUM", nb.math("MULTIPLY", cells, 8.0), 1.0), 0.6)
        grit = nb.noise(p.get("grit", 24.0), 6.0, 0.65)
        fac = nb.math("MULTIPLY", edge, nb.math("ADD", nb.math("MULTIPLY", grit, 0.5), 0.6))
        color = nb.ramp(fac, [(0.0, tuple(x * 0.45 for x in c2)), (0.45, c2), (1.0, c1)])
        rough = nb.ramp(grit, [(0.0, 0.95), (1.0, 0.75)])
        height = fac
    elif kind == "plaster":
        blot = nb.noise(p.get("scale", 4.0), 5.0, 0.6)
        grit = nb.noise(40.0, 3.0, 0.6)
        fac = nb.math("ADD", nb.math("MULTIPLY", blot, 0.7), nb.math("MULTIPLY", grit, 0.3))
        color = nb.ramp(fac, [(0.3, c2), (0.7, c1)])
        rough = nb.ramp(fac, [(0.0, 0.95), (1.0, 0.85)])
        height = nb.math("MULTIPLY", fac, 0.5)
    elif kind == "metal":
        metal = 1.0
        smear = nb.noise(p.get("scale", 6.0), 4.0, 0.6)
        dents = nb.voronoi(p.get("hammer", 18.0), "F1")
        color = nb.ramp(smear, [(0.2, c2), (0.8, c1)])
        rough = nb.ramp(smear, [(0.0, p.get("rough", 0.28) + 0.15), (1.0, p.get("rough", 0.28) - 0.08)])
        height = nb.math("MULTIPLY", dents, p.get("hammered", 0.4))
    elif kind == "leather":
        crack = nb.voronoi(p.get("scale", 30.0), "F2")
        blot = nb.noise(5.0, 4.0, 0.6)
        fac = nb.math("MULTIPLY", crack, nb.math("ADD", blot, 0.5))
        color = nb.ramp(fac, [(0.0, c2), (0.8, c1)])
        rough = nb.ramp(blot, [(0.0, 0.5), (1.0, 0.72)])
        height = crack
    elif kind == "cloth":
        n = p.get("weave", 48)
        warp = nb.stripes("u", n)
        weft = nb.stripes("v", n)
        weave = nb.math("MAXIMUM", warp, weft)
        folds = nb.noise(p.get("scale", 3.0), 3.0, 0.5)
        fac = nb.math("ADD", nb.math("MULTIPLY", weave, 0.25), nb.math("MULTIPLY", folds, 0.75))
        color = nb.ramp(fac, [(0.2, c2), (0.75, c1)])
        rough = nb.ramp(weave, [(0.0, 0.9), (1.0, 0.75)])
        height = nb.math("ADD", nb.math("MULTIPLY", weave, 0.5), nb.math("MULTIPLY", folds, 0.5))
        if p.get("stars"):
            stars = nb.math("LESS_THAN", nb.voronoi(p.get("stars"), "F1"), 0.06)
            color = nb.mix(color, p.get("star_color", (0.95, 0.8, 0.4)), stars)
    elif kind == "skin":
        mottle = nb.noise(p.get("scale", 8.0), 4.0, 0.55)
        pores = nb.noise(90.0, 2.0, 0.5)
        color = nb.ramp(mottle, [(0.25, c2), (0.75, c1)])
        rough = nb.ramp(pores, [(0.0, 0.5), (1.0, 0.62)])
        height = nb.math("MULTIPLY", pores, 0.3)
    elif kind == "hair":
        warp = nb.noise(4.0, 3.0, 0.5)
        strands = nb.stripes("u", p.get("strands", 90), warp, 0.05)
        clumps = nb.stripes("u", 12, warp, 0.1)
        fac = nb.math("ADD", nb.math("MULTIPLY", strands, 0.45), nb.math("MULTIPLY", clumps, 0.55))
        color = nb.ramp(fac, [(0.0, c2), (0.6, c1), (1.0, tuple(min(1, x * 1.25) for x in c1))])
        rough = nb.ramp(fac, [(0.0, 0.55), (1.0, 0.32)])
        height = fac
    elif kind == "fur":
        warp = nb.noise(6.0, 3.0, 0.5)
        strands = nb.stripes("u", p.get("strands", 70), warp, 0.12)
        patches = nb.noise(p.get("scale", 3.0), 4.0, 0.6)
        fac = nb.math("ADD", nb.math("MULTIPLY", strands, 0.4), nb.math("MULTIPLY", patches, 0.6))
        color = nb.ramp(fac, [(0.15, c2), (0.75, c1)])
        rough = nb.ramp(strands, [(0.0, 0.85), (1.0, 0.65)])
        height = strands
    elif kind == "scales":
        cells = nb.voronoi(p.get("scale", 26.0), "DISTANCE_TO_EDGE")
        bump = nb.math("POWER", nb.math("MINIMUM", nb.math("MULTIPLY", cells, 6.0), 1.0), 0.5)
        tone = nb.noise(4.0, 3.0, 0.5)
        fac = nb.math("MULTIPLY", bump, nb.math("ADD", nb.math("MULTIPLY", tone, 0.4), 0.7))
        color = nb.ramp(fac, [(0.0, c2), (0.8, c1)])
        rough = nb.ramp(bump, [(0.0, 0.7), (1.0, 0.4)])
        height = bump
    elif kind == "feather":
        warp = nb.noise(5.0, 2.0, 0.5)
        barbs = nb.stripes("u", p.get("barbs", 60), warp, 0.04)
        shade = nb.stripes("v", 1)
        fac = nb.math("ADD", nb.math("MULTIPLY", barbs, 0.35), nb.math("MULTIPLY", shade, 0.65))
        color = nb.ramp(fac, [(0.0, c2), (1.0, c1)])
        rough = nb.ramp(barbs, [(0.0, 0.7), (1.0, 0.5)])
        height = barbs
    elif kind == "leaf":
        veins = nb.stripes("u", p.get("veins", 10), nb.noise(3.0), 0.05, 8.0)
        blot = nb.noise(6.0, 4.0, 0.55)
        fac = nb.math("ADD", nb.math("MULTIPLY", blot, 0.7), nb.math("MULTIPLY", veins, 0.3))
        color = nb.ramp(fac, [(0.1, c2), (0.8, c1)])
        rough = nb.ramp(blot, [(0.0, 0.6), (1.0, 0.42)])
        height = veins
    elif kind == "rug":
        n = p.get("weave", 64)
        weave = nb.math("MAXIMUM", nb.stripes("u", n), nb.stripes("v", n))
        bands = nb.stripes("v", p.get("bands", 6), None, 0.0, 6.0)
        diamonds = nb.math("ABSOLUTE", nb.math("SUBTRACT", nb.math("ADD", nb.stripes("u", 8), nb.stripes("v", 8)), 1.0))
        c3 = p.get("c3", (0.9, 0.8, 0.55))
        color = nb.mix(nb.mix(c1, c2, nb.math("GREATER_THAN", diamonds, 0.75)), c3, bands)
        color = nb.mix(color, (0.0, 0.0, 0.0), nb.math("MULTIPLY", weave, 0.12))
        rough = nb.ramp(weave, [(0.0, 0.95), (1.0, 0.85)])
        height = weave
    elif kind == "glass":
        cells = nb.voronoi(p.get("scale", 6.0), "F1", output="Color")
        edge = nb.voronoi(p.get("scale", 6.0), "DISTANCE_TO_EDGE")
        lead = nb.math("LESS_THAN", edge, 0.04)
        sep = nb.node("ShaderNodeSeparateColor")
        nb.link(cells, sep.inputs[0])
        palette = nb.ramp(sep.outputs[0], [(0.0, (0.85, 0.35, 0.3)), (0.25, (0.95, 0.75, 0.3)), (0.5, (0.35, 0.6, 0.4)),
                                           (0.75, (0.35, 0.5, 0.85)), (1.0, (0.7, 0.45, 0.8))])
        color = nb.mix(palette, (0.08, 0.07, 0.06), lead)
        rough = nb.ramp(lead, [(0.0, 0.12), (1.0, 0.6)])
        height = nb.math("SUBTRACT", 1.0, lead)
        emission = color
    elif kind == "glow":
        swirl = nb.noise(p.get("scale", 4.0), 4.0, 0.6, 1.5)
        color = nb.ramp(swirl, [(0.2, c2), (0.8, c1)])
        rough = nb.ramp(swirl, [(0.0, 0.15), (1.0, 0.25)])
        height = nb.math("MULTIPLY", swirl, 0.2)
        emission = color
    elif kind == "crystal":
        facets = nb.voronoi(p.get("scale", 8.0), "F1", output="Distance")
        color = nb.ramp(facets, [(0.0, c1), (1.0, c2)])
        rough = nb.ramp(facets, [(0.0, 0.08), (1.0, 0.2)])
        height = facets
        emission = color
    elif kind == "paper":
        blot = nb.noise(p.get("scale", 5.0), 5.0, 0.6)
        fibre = nb.noise(70.0, 2.0, 0.5)
        color = nb.ramp(nb.math("ADD", nb.math("MULTIPLY", blot, 0.8), nb.math("MULTIPLY", fibre, 0.2)), [(0.2, c2), (0.8, c1)])
        rough = nb.ramp(fibre, [(0.0, 0.9), (1.0, 0.8)])
        height = fibre
    elif kind == "iris":
        coord = nb.node("ShaderNodeTexCoord")
        sep = nb.node("ShaderNodeSeparateXYZ")
        nb.link(coord.outputs["UV"], sep.inputs[0])
        dx = nb.math("SUBTRACT", sep.outputs[0], 0.5)
        dy = nb.math("SUBTRACT", sep.outputs[1], 0.5)
        radius = nb.math("MULTIPLY", nb.math("SQRT", nb.math("ADD", nb.math("MULTIPLY", dx, dx), nb.math("MULTIPLY", dy, dy))), 2.0)
        angle = nb.math("ARCTAN2", dy, dx)
        streaks = nb.math("ADD", nb.math("MULTIPLY", nb.math("SINE", nb.math("MULTIPLY", angle, 40.0)), 0.5), 0.5)
        fac = nb.math("ADD", nb.math("MULTIPLY", radius, 0.8), nb.math("MULTIPLY", streaks, 0.2))
        color = nb.ramp(fac, [(0.0, tuple(min(1, x * 1.35) for x in c1)), (0.6, c1), (0.9, c2), (1.0, (0.05, 0.04, 0.04))])
        rough = nb.ramp(radius, [(0.0, 0.08), (1.0, 0.12)])
        height = streaks
    else:  # "smooth": glossy lacquer, eyes, wax
        blot = nb.noise(p.get("scale", 5.0), 3.0, 0.5)
        color = nb.ramp(blot, [(0.2, c2), (0.8, c1)])
        rough = nb.ramp(blot, [(0.0, p.get("rough", 0.3) - 0.05), (1.0, p.get("rough", 0.3) + 0.05)])
        height = nb.math("MULTIPLY", blot, 0.2)
    return color, rough, height, p.get("metallic", metal), emission


def _bake(obj, material, image, bake_type, pass_filter=None):
    nodes = material.node_tree.nodes
    node = nodes.new("ShaderNodeTexImage")
    node.image = image
    nodes.active = node
    kwargs = {"type": bake_type, "margin": 2}
    if pass_filter:
        kwargs["pass_filter"] = pass_filter
    bpy.ops.object.bake(**kwargs)
    nodes.remove(node)


def pbr(name, kind, size=None, **p):
    """A baked procedural PBR material (cached by name). The material keeps
    the node network's look as three textures: colour, roughness, normal."""
    if name in _TILES:
        return _TILES[name]
    size = size or p.pop("tex", TEX)
    scene = bpy.context.scene
    try:
        scene.render.engine = "CYCLES"
    except TypeError:
        pass
    scene.cycles.device = "CPU"
    scene.cycles.samples = 4
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0, 0, -50))
    plane = bpy.context.active_object
    source = bpy.data.materials.new(name + "_proc")
    source.use_nodes = True
    nb = Nodes(source)
    bsdf = next(n for n in source.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    color, rough, height, metal, emission = _kind_network(nb, kind, p)
    nb.link(color, bsdf.inputs["Base Color"])
    nb.link(rough, bsdf.inputs["Roughness"])
    # Baked with metallic off: a metal's diffuse colour pass would be black.
    bsdf.inputs["Metallic"].default_value = 0.0
    bump = nb.node("ShaderNodeBump", Strength=p.get("bump", 0.45), Distance=0.02)
    nb.link(height, bump.inputs["Height"])
    nb.link(bump.outputs["Normal"], bsdf.inputs["Normal"])
    plane.data.materials.append(source)
    bpy.ops.object.select_all(action="DESELECT")
    plane.select_set(True)
    bpy.context.view_layer.objects.active = plane
    images = {}
    for key, colorspace in (("col", "sRGB"), ("rgh", "Non-Color"), ("nrm", "Non-Color")):
        img = bpy.data.images.new("%s_%s" % (name, key), size, size)
        img.colorspace_settings.name = colorspace
        images[key] = img
    _bake(plane, source, images["col"], "DIFFUSE", {"COLOR"})
    _bake(plane, source, images["rgh"], "ROUGHNESS")
    _bake(plane, source, images["nrm"], "NORMAL")
    for img in images.values():
        img.pack()
    bpy.data.objects.remove(plane, do_unlink=True)
    # The material Godot gets: image textures.
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nb = Nodes(mat)
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    col = nb.node("ShaderNodeTexImage")
    col.image = images["col"]
    rgh = nb.node("ShaderNodeTexImage")
    rgh.image = images["rgh"]
    nrm = nb.node("ShaderNodeTexImage")
    nrm.image = images["nrm"]
    nmap = nb.node("ShaderNodeNormalMap", Strength=p.get("normal_strength", 1.0))
    nb.link(col.outputs["Color"], bsdf.inputs["Base Color"])
    nb.link(rgh.outputs["Color"], bsdf.inputs["Roughness"])
    nb.link(nrm.outputs["Color"], nmap.inputs["Color"])
    nb.link(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Subsurface Weight"].default_value = p.get("sss", 0.0)
    if emission is not None or p.get("glow"):
        nb.link(col.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = p.get("glow", 1.0)
    if p.get("alpha", 1.0) < 1.0:
        bsdf.inputs["Alpha"].default_value = p["alpha"]
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
    _TILES[name] = mat
    return mat


def flat(name, color, rough=0.4, emission=None, strength=0.0):
    """Only for tiny glints (catchlights): pure white light has no texture."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*lin(color), 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*lin(emission), 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


# ============================================================== cages =====

def _link_mesh(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    return obj


def blob(name, center, size, segments=10, rings=6, axes=None):
    """A low ellipsoid cage (subdivided later). axes: (x, y, z) unit vectors."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0)
    obj = bpy.context.active_object
    obj.name = name
    m = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    if axes:
        m = Matrix((axes[0], axes[1], axes[2])).transposed().to_4x4() @ m
    obj.matrix_world = Matrix.Translation(Vector(center)) @ m
    return obj


def block(name, center, size, rotation=(0, 0, 0)):
    """A box cage for hard-surface parts (bevelled + subdivided later)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    obj = bpy.context.active_object
    obj.name = name
    obj.matrix_world = (Matrix.Translation(Vector(center)) @ Matrix.Rotation(rotation[2], 4, "Z") @ Matrix.Rotation(rotation[1], 4, "Y")
                        @ Matrix.Rotation(rotation[0], 4, "X") @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    return obj


def lathe(name, profile, segments=12, folds=0, fold_depth=0.0, center=(0, 0, 0), caps=True, closed=False, matrix=None):
    """A surface of revolution from [(radius, z)]; folds ripple the radius
    (robes), more towards the hem (the lowest points)."""
    bm = bmesh.new()
    rings = []
    zs = [z for _r, z in profile]
    ztop, zlow = max(zs), min(zs)
    for r, z in profile:
        k = (ztop - z) / max(ztop - zlow, 1e-6)
        ring = []
        for i in range(segments):
            a = TAU * i / segments
            rr = max(r, 0.002) * (1.0 + (fold_depth * k * math.sin(a * folds) if folds else 0.0))
            ring.append(bm.verts.new((center[0] + rr * math.cos(a), center[1] + rr * math.sin(a), center[2] + z)))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:]))
    if closed:
        pairs.append((rings[-1], rings[0]))
    for a, b in pairs:
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if caps and not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _link_mesh(name, bm)
    if matrix is not None:
        obj.matrix_world = matrix
    return obj


def tube(name, points, widths, thick=None, sides=6, up=(0, 0, 1), caps=True):
    """A tapered tube along a polyline (hair strands, brows, lips, straps).
    widths: one per point; thick: flattening (same count, or None = round)."""
    pts = [Vector(p) for p in points]
    thick = thick or widths
    bm = bmesh.new()
    rings = []
    upv = Vector(up)
    side = None
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if side is None:
            side = d.cross(upv)
            if side.length < 1e-5:
                side = d.cross(Vector((1, 0, 0)))
        else:
            # Parallel transport: the frame follows the curve without twisting.
            side = side - d * side.dot(d)
            if side.length < 1e-5:
                side = d.cross(upv)
        side.normalize()
        normal = side.cross(d).normalized()
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            ring.append(bm.verts.new(p + side * math.cos(a) * widths[i] * 0.5 + normal * math.sin(a) * thick[i] * 0.5))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((a[k], a[j], b[j], b[k]))
    if caps:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _link_mesh(name, bm)


def curve(p0, p1, p2, count=6):
    """Points on a quadratic Bezier (for tubes)."""
    a, b, c = Vector(p0), Vector(p1), Vector(p2)
    return [a * (1 - t) ** 2 + b * 2 * (1 - t) * t + c * t * t for t in (i / (count - 1) for i in range(count))]


# ========================================================== finishing =====

def _select(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def _apply_all(obj):
    for m in list(obj.modifiers):
        if m.type != "ARMATURE":
            bpy.ops.object.modifier_apply(modifier=m.name)


def project(obj, scale=0.5):
    """Box-projected UVs at world scale (tile repeats every `scale` m)."""
    _select(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=scale, correct_aspect=True, clip_to_bounds=False, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def finish(obj, material, bone=None, style="soft", levels=2, bevel=0.012, segments=2, solid=0.0, uv=0.5, groups=(), planar=True,
           uv_fn=None, decimate=None):
    """Bakes a cage into a finished part: modifiers (Solidify, Bevel,
    Subdivision level 2, planar Decimate), smooth shading, UVs, material,
    vertex groups (the bone it follows, plus any feature groups)."""
    _select(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if solid:
        m = obj.modifiers.new("Solidify", "SOLIDIFY")
        m.thickness = solid
        m.offset = 0.0
    if style == "hard":
        m = obj.modifiers.new("Bevel", "BEVEL")
        m.width = bevel
        m.segments = segments
        m.limit_method = "ANGLE"
        m.harden_normals = False
    m = obj.modifiers.new("Subdivision", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    if style == "hard" and planar:
        d = obj.modifiers.new("Planar", "DECIMATE")
        d.decimate_type = "DISSOLVE"
        d.angle_limit = math.radians(1.0)
        if HARD_DECIMATE < 1.0:
            d2 = obj.modifiers.new("GameResHard", "DECIMATE")
            d2.decimate_type = "COLLAPSE"
            d2.ratio = HARD_DECIMATE
    elif (DECIMATE if decimate is None else decimate) < 1.0:
        d = obj.modifiers.new("GameRes", "DECIMATE")
        d.decimate_type = "COLLAPSE"
        d.ratio = DECIMATE if decimate is None else decimate
    _apply_all(obj)
    if style == "hard":
        if planar:
            # Dissolve leaves n-gons: triangulate them back for clean shading.
            t = obj.modifiers.new("Tri", "TRIANGULATE")
            t.min_vertices = 5
            _apply_all(obj)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    else:
        bpy.ops.object.shade_smooth()
    if uv_fn:
        uv_fn(obj)
    else:
        project(obj, uv)
    obj.data.materials.clear()
    obj.data.materials.append(material)
    every = list(range(len(obj.data.vertices)))
    if bone:
        obj.vertex_groups.new(name=bone).add(every, 1.0, "REPLACE")
    for g in groups:
        obj.vertex_groups.new(name=g).add(every, 1.0, "REPLACE")
    PARTS.append(obj)
    return obj


def tag(obj, group):
    obj.vertex_groups.new(name=group).add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")


def sculpt(obj, strokes):
    """Proportional pushes along the vertex normals: [(center, radius,
    depth)] (negative depth digs in: eye sockets; positive raises: nose
    bridge, cheekbones). Smooth falloff."""
    mesh = obj.data
    for center, radius, depth in strokes:
        c = Vector(center)
        for v in mesh.vertices:
            d = (v.co - c).length
            if d < radius:
                t = 1.0 - d / radius
                v.co += v.normal * depth * (t * t * (3 - 2 * t))
    mesh.update()


def planar_uv(obj, center, ax_x, ax_z, half_w, half_h):
    """UVs facing the front (irises): 0..1 across the disc."""
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new()
    layer = me.uv_layers.active.data
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co - Vector(center)
            layer[li].uv = (0.5 + co.dot(ax_x) / (2 * half_w), 0.5 + co.dot(ax_z) / (2 * half_h))


def join(objects, name):
    _select(objects[0])
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    obj.data.name = name
    return obj


def export(path, extra=None):
    options = {"filepath": path, "export_format": "GLB", "use_selection": False, "export_apply": False, "export_yup": True,
               "export_animations": True, "export_skins": True, "export_morph": True, "export_morph_normal": True,
               "export_animation_mode": "ACTIONS", "export_texcoords": True, "export_normals": True,
               "export_tangents": True, "export_try_sparse_sk": True, "export_image_format": "AUTO"}
    options.update(extra or {})
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    bpy.ops.export_scene.gltf(**{k: v for k, v in options.items() if k in known})
    tris = 0
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("EXPORTED", os.path.basename(path), tris, "triangles", os.path.getsize(path) // 1024, "KB")
