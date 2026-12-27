"""Builds the tile, table, dragon and particle meshes and exports them.

blender -b --python blender/models.py -- [preview.png]
Writes assets/models.blend, assets/<name>.glb and src/client/Baked/Meshes/<name>.luau (vertices for EditableMesh).
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, D = 1.0, 1.34, 0.74
bpy.ops.wm.read_factory_settings(use_empty=True)
MODELS = {}

def finish(name, bm, smooth=35, recalc=True):
    me = bpy.data.meshes.new(name)
    if recalc: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(smooth))
    MODELS[name] = o; return o

def rounded_box(size, r, segs, cut=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=segs, profile=0.5, affect="EDGES")
    if cut:
        co, no = cut
        g = bm.verts[:] + bm.edges[:] + bm.faces[:]
        r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=co, plane_no=no, clear_outer=True)
        edges = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        bmesh.ops.edgeloop_fill(bm, edges=edges)
    return bm

# Tile: ivory front and coloured back, split like a real two-layer tile. Player side is -Y in Blender.
SPLIT = D / 2 - D * 0.34
finish("tile_body", rounded_box((W, D, H), 0.105, 4, ((0, SPLIT, 0), (0, 1, 0))), 40)
finish("tile_back", rounded_box((W, D, H), 0.105, 4, ((0, SPLIT, 0), (0, -1, 0))), 40)

def square_ring(profile, half, corner, segs=8):
    """Sweeps a closed (outward, up) profile around a rounded square."""
    path = []
    c = half - corner
    for q in range(4):
        cx, cy = [(c, c), (-c, c), (-c, -c), (c, -c)][q]
        for k in range(segs + 1):
            a = math.pi / 2 * (q + k / segs)
            path.append((cx, cy, math.cos(a), math.sin(a)))
    bm = bmesh.new(); rings = []
    for cx, cy, nx, ny in path:
        rings.append([bm.verts.new((cx + nx * (corner + o), cy + ny * (corner + o), z)) for o, z in profile])
    n, m = len(rings), len(profile)
    for i in range(n):
        for j in range(m):
            bm.faces.new((rings[i][j], rings[(i + 1) % n][j], rings[(i + 1) % n][(j + 1) % m], rings[i][(j + 1) % m]))
    return bm

HALF = 13.4
# Moulded rim, raised lip outside, stepping down to the felt.
rim = [(-0.15, -0.6), (-0.15, 0.10), (0.05, 0.34), (0.45, 0.50), (0.95, 0.52), (1.35, 0.36), (1.55, 0.02), (1.45, -0.42), (1.75, -0.62), (1.75, -1.35), (1.35, -1.75), (0.7, -1.9), (-0.15, -1.9)]
finish("table_rim", square_ring(rim, HALF, 1.6, 14), 50)
trim = [(-0.32, 0.02), (-0.32, 0.12), (-0.10, 0.16), (-0.02, 0.12), (-0.02, 0.02)]
bm = square_ring(trim, HALF, 1.6, 14)
low = square_ring([(1.72, -0.55), (1.84, -0.5), (1.9, -0.66), (1.84, -0.82), (1.72, -0.78)], HALF, 1.6, 14)
me = bpy.data.meshes.new("tmp"); low.to_mesh(me); bm.from_mesh(me); low.free()
# Corner ornaments: a stepped fan on each corner of the rim
for q in range(4):
    a = math.pi / 4 + q * math.pi / 2
    d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-d.y, d.x, 0))
    base = d * ((HALF - 1.6) * math.sqrt(2) + 1.6 + 0.65)
    for k in range(-2, 3):
        ang = k * 0.42; ln = 1.15 - 0.16 * abs(k)
        t = (d * -math.cos(ang) + s * math.sin(ang))
        side = Vector((-t.y, t.x, 0))
        p0 = base + d * 0.55
        pts = [p0 + side * 0.05, p0 + t * ln * 0.62 + side * 0.2, p0 + t * ln, p0 + t * ln * 0.62 - side * 0.2, p0 - side * 0.05]
        lo = [bm.verts.new(p + Vector((0, 0, 0.44))) for p in pts]; hi = [bm.verts.new(p + Vector((0, 0, 0.60))) for p in pts]
        bm.faces.new(hi); bm.faces.new(lo[::-1])
        for i in range(5): bm.faces.new((lo[i], lo[(i + 1) % 5], hi[(i + 1) % 5], hi[i]))
finish("table_trim", bm, 30)

def lathe(profile, segs=40):
    bm = bmesh.new(); rings = [[bm.verts.new((r * math.cos(2 * math.pi * i / segs), r * math.sin(2 * math.pi * i / segs), z)) for i in range(segs)] for r, z in profile]
    for a, b in zip(rings, rings[1:]):
        for i in range(segs): bm.faces.new((a[i], a[(i + 1) % segs], b[(i + 1) % segs], b[i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); return bm
# Pedestal in tile widths; the floor is 3.1 / 0.45 = 6.89 below the felt
finish("table_leg", lathe([(6.2, -6.88), (6.2, -6.5), (5.6, -6.2), (4.2, -5.9), (2.6, -5.3), (2.1, -4.6), (2.3, -3.9), (3.0, -3.3), (2.4, -2.9), (3.6, -2.3), (5.4, -1.9), (5.4, -1.5)]), 40)

finish("coin", lathe([(0.42, -0.06), (0.5, -0.03), (0.5, 0.03), (0.42, 0.06), (0.36, 0.03), (0.1, 0.03)], 20), 30)
bm = bmesh.new()
rows = []
for i in range(7):
    t = i / 6; w = 0.34 * math.sin(math.pi * min(1, t * 0.86 + 0.10)) ** 0.8
    rows.append([bm.verts.new((x * w, t - 0.5, 0.16 * (t - 0.5) ** 2 * 4 * 0.6 + 0.10 * x * x)) for x in (-1, 0, 1)])
for a, b in zip(rows, rows[1:]):
    for j in range(2): bm.faces.new((a[j], a[j + 1], b[j + 1], b[j])); 
finish("petal", bm)
bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=False, segments=5, radius1=0.26, radius2=0.0, depth=0.8, matrix=Matrix.Translation((0, 0, 0.4)))
bmesh.ops.create_cone(bm, cap_ends=False, segments=5, radius1=0.0, radius2=0.26, depth=0.35, matrix=Matrix.Translation((0, 0, -0.175)))
finish("shard", bm, 5)

# Crown: a flared band whose upper edge runs up into eight points, with stones on the tips and around the band.
bm = bmesh.new(); SEG = 96; rings = []
for i in range(SEG):
    a = 2 * math.pi * i / SEG; k = abs(((i / SEG * 8) % 1) * 2 - 1) ** 1.7; tall = 0.62 + 0.78 * k * (1.18 if (i + 6) // 12 % 2 == 0 else 0.86)
    ring = []
    for r, z in ((1.0, 0), (1.07, 0.04), (1.07, 0.16), (1.0, 0.2), (1.01, 0.42), (1.06, 0.46), (1.06, 0.55), (1.02, 0.58), (1.02 + 0.2 * k, tall), (0.95 + 0.2 * k, tall), (0.93, 0.5), (0.92, 0)):
        ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
    rings.append(ring)
for i in range(SEG):
    p, q = rings[i], rings[(i + 1) % SEG]
    for j in range(12): bm.faces.new((p[j], q[j], q[(j + 1) % 12], p[(j + 1) % 12]))
finish("crown", bm, 32)
bm = bmesh.new()
for i in range(8):
    a = 2 * math.pi * i / 8; big = i % 2 == 0; tip = 0.62 + 0.78 * (1.18 if big else 0.86)
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.14 if big else 0.1, matrix=Matrix.Translation((1.2 * math.cos(a), 1.2 * math.sin(a), tip + 0.08)))
    b = a + math.pi / 8
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.12, matrix=Matrix.Translation((1.02 * math.cos(b), 1.02 * math.sin(b), 0.31)) @ Matrix.Rotation(b, 4, "Z") @ Matrix.Diagonal((0.6, 1.2, 0.9, 1)))
finish("crown_gems", bm, 10)

# ---------- dragon ----------
def ball(loc, scale, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1, location=loc, rotation=rot); o = bpy.context.object; o.scale = scale; return o

def tube(points, radii, segs=8):
    bm = bmesh.new(); rings = []
    pts = [Vector(p) for p in points]
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized(); b = d.cross(a)
        rings.append([bm.verts.new(p + (a * math.cos(2 * math.pi * k / segs) + b * math.sin(2 * math.pi * k / segs)) * radii[i]) for k in range(segs)])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(segs): bm.faces.new((r0[k], r0[(k + 1) % segs], r1[(k + 1) % segs], r1[k]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); return bm

def merge(bms):
    out = bmesh.new()
    for b in bms:
        m = bpy.data.meshes.new("t"); b.to_mesh(m); b.free(); out.from_mesh(m)
    return out

def curve(p0, p1, p2, p3, n):
    P = [Vector(p) for p in (p0, p1, p2, p3)]
    return [P[0] * (1 - t) ** 3 + P[1] * 3 * t * (1 - t) ** 2 + P[2] * 3 * t * t * (1 - t) + P[3] * t ** 3 for t in [i / (n - 1) for i in range(n)]]

# Spirit hand, palm up, fingers along +Y (-Z in Roblox), thumb to its right; the other one is mirrored.
def spirit_hand(side):
    s = 1 if side == "r" else -1; parts = []
    # Metacarpals fan out from a slim wrist and fuse into the palm; the fingers run on from them.
    parts.append(tube([(0, -2.4, -0.04), (0, -1.9, -0.02), (0, -1.45, 0), (0.02, -1.0, 0)], [0.44, 0.40, 0.42, 0.5], 16))
    for x0, x, ln, r, fan in ((0.2, 0.60, 1.62, 0.185, 0.17), (0.07, 0.20, 1.86, 0.195, 0.04), (-0.08, -0.20, 1.72, 0.185, -0.08), (-0.22, -0.57, 1.32, 0.16, -0.22)):
        parts.append(tube([(x0, -1.35, 0), (x0 * 0.5 + x * 0.5, -0.75, 0.02), (x, 0.05, 0.0), (x + fan * 0.1, 0.35, 0.0)], [0.36, 0.36, 0.29, 0.22], 14))
        pts = [(x + fan * k * ln, 0.2 + ln * k * (1 - 0.05 * k), 0.36 * k ** 2) for k in (0, 0.22, 0.42, 0.52, 0.68, 0.8, 0.93, 1.0)]
        parts.append(tube(pts, [r * 1.12, r * 0.98, r * 1.08, r * 0.96, r * 0.86, r * 0.9, r * 0.66, r * 0.3], 14))
    # Thumb with its mound
    parts.append(tube([(0.15, -1.25, 0.1), (0.52, -0.92, 0.16), (0.86, -0.52, 0.24), (1.14, -0.12, 0.34), (1.36, 0.28, 0.42), (1.5, 0.62, 0.44), (1.54, 0.74, 0.44)], [0.34, 0.37, 0.29, 0.22, 0.22, 0.15, 0.07], 14))
    parts.append(tube([(-0.32, -1.2, 0.08), (-0.45, -0.7, 0.1), (-0.5, -0.2, 0.06)], [0.26, 0.3, 0.2], 12))
    bm = merge(parts); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if s < 0:
        for v in bm.verts: v.co.x = -v.co.x
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    o = finish("tmp_hand", bm, 60); del MODELS["tmp_hand"]
    for kind, props in (("REMESH", dict(mode="VOXEL", voxel_size=0.04)), ("SMOOTH", dict(factor=0.6, iterations=7)), ("DECIMATE", dict(ratio=0.11))):
        mod = o.modifiers.new(kind, kind)
        for k, v in props.items(): setattr(mod, k, v)
    bm = bmesh.new(); bm.from_object(o, bpy.context.evaluated_depsgraph_get()); bpy.data.objects.remove(o)
    finish("hand_" + side, bm, 80)
    # A broad bracelet, separate so it can shine differently
    cuff = lathe([(0.44, 0), (0.60, 0.02), (0.62, 0.1), (0.54, 0.15), (0.54, 0.45), (0.62, 0.5), (0.62, 0.58), (0.46, 0.6)], 36)
    bmesh.ops.transform(cuff, matrix=Matrix.Translation((0, -2.35, -0.03)) @ Matrix.Rotation(-math.pi / 2, 4, "X"), verts=cuff.verts)
    finish("hand_cuff_" + side, cuff, 30)
for side in "rl": spirit_hand(side)

# The head looks along -Y with +Z up. Skull and jaw are lofted from hard-edged half sections, mirrored, then
# softened just enough to keep the brow, cheekbones and lips sharp.
def loft(sections, crease=0.55, levels=2):
    """sections: [(y, [(x, z), ...])] from the back forwards; the first and last point of each lie on the middle."""
    bm = bmesh.new(); rings = []
    for y, half in sections:
        rings.append([bm.verts.new((x, y, z)) for x, z in half] + [bm.verts.new((-x, y, z)) for x, z in half[-2:0:-1]])
    n = len(rings[0])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(n): bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    me = bpy.data.meshes.new("loft"); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    at = me.attributes.new("crease_edge", "FLOAT", "EDGE")
    for e in at.data: e.value = crease
    o = bpy.data.objects.new("loft", me); bpy.context.collection.objects.link(o)
    m = o.modifiers.new("s", "SUBSURF"); m.levels = m.render_levels = levels
    out = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    r = bmesh.new(); r.from_mesh(out); return r

skull = loft([
    (1.8, [(0, 1.0), (.5, .95), (.95, .55), (1.1, 0), (.9, -.6), (.5, -.85), (0, -.9)]),
    (1.0, [(0, 1.3), (.55, 1.35), (1.3, .95), (1.5, .1), (1.2, -.62), (.6, -.72), (0, -.68)]),
    (0.3, [(0, 1.2), (.6, 1.45), (1.45, 1.25), (1.2, .35), (1.3, -.36), (.8, -.3), (0, -.2)]),
    (-.45, [(0, .92), (.45, 1.25), (1.42, 1.12), (.84, .5), (1.12, -.12), (.76, -.12), (0, .02)]),
    (-.95, [(0, .7), (.36, .92), (.95, .72), (.66, .34), (.96, -.12), (.66, -.14), (0, .02)]),
    (-1.8, [(0, .58), (.28, .72), (.55, .5), (.6, .16), (.78, -.18), (.54, -.18), (0, -.02)]),
    (-2.6, [(0, .56), (.32, .74), (.54, .5), (.56, .12), (.68, -.24), (.46, -.24), (0, -.06)]),
    (-3.2, [(0, .66), (.3, .9), (.56, .58), (.5, .1), (.56, -.34), (.36, -.3), (0, -.12)]),
    (-3.7, [(0, .34), (.16, .36), (.32, .18), (.34, -.06), (.3, -.56), (.18, -.5), (0, -.46)])])
finish("dragon_head", skull, 28)
JAW = Vector((0, 0.5, -0.45))  # hinge; the jaw is exported around it so it can swing
jaw = loft([
    (1.0, [(0, -.75), (.7, -.75), (1.1, -.66), (1.05, -1.15), (.5, -1.4), (0, -1.42)]),
    (-.2, [(0, -.62), (.6, -.52), (.98, -.4), (.92, -.9), (.45, -1.16), (0, -1.2)]),
    (-1.5, [(0, -.56), (.45, -.42), (.72, -.28), (.66, -.72), (.35, -.96), (0, -1.0)]),
    (-2.6, [(0, -.56), (.32, -.44), (.54, -.32), (.48, -.74), (.26, -.95), (0, -1.0)]),
    (-3.35, [(0, -.46), (.2, -.36), (.32, -.28), (.28, -.62), (.14, -.8), (0, -.84)])])
bmesh.ops.translate(jaw, vec=-JAW, verts=jaw.verts); finish("dragon_jaw", jaw, 28)

def spike(p0, p1, r, bend=(0, 0, 0), n=7, segs=6):
    a, b = Vector(p0), Vector(p1); m = (a + b) / 2 + Vector(bend)
    pts = [a * (1 - t) ** 2 + m * 2 * t * (1 - t) + b * t * t for t in [i / (n - 1) for i in range(n)]]
    return tube(pts, [r * (1 - (i / (n - 1)) ** 1.4) + 0.008 for i in range(n)], segs)

horns, fangs, low = [], [], []
def lip(y, pts):  # x and z of the lip line at y
    for (y0, x0, z0), (y1, x1, z1) in zip(pts, pts[1:]):
        if y1 <= y <= y0:
            k = (y0 - y) / (y0 - y1); return x0 + (x1 - x0) * k, z0 + (z1 - z0) * k
UPPER = [(.3, 1.2, -.3), (-.45, 1.0, -.1), (-.95, .85, -.12), (-1.8, .68, -.17), (-2.6, .58, -.22), (-3.2, .47, -.3), (-3.7, .22, -.5)]
LOWER = [(.3, .9, -.45), (-.2, .82, -.46), (-1.5, .6, -.34), (-2.6, .44, -.38), (-3.35, .24, -.34)]
for s in (1, -1):
    # Great horns, swept back and hooked up
    horns.append(tube(curve((.72 * s, .55, 1.15), (1.5 * s, 2.0, 2.5), (2.1 * s, 4.0, 2.2), (1.5 * s, 5.6, 3.9), 16), [.4 * (1 - (i / 15) ** 1.5) + .012 for i in range(16)], 10))
    horns.append(spike((1.25 * s, .8, .8), (2.5 * s, 3.1, 1.7), .27, (.35 * s, .1, -.1), 9, 8))
    horns.append(spike((1.4 * s, .7, .1), (2.6 * s, 2.5, .2), .24, (.4 * s, 0, 0)))
    horns.append(spike((1.2 * s, .8, -.5), (2.2 * s, 2.3, -1.0), .21, (.3 * s, 0, 0)))
    # Brow blades and cheek spurs
    for k, (x, y, z, l) in enumerate(((1.36, -.3, 1.14, .75), (1.4, .1, 1.24, .95), (1.0, .5, 1.42, 1.0))):
        horns.append(spike((x * s, y, z), ((x + .3) * s, y + l, z + l * .75), .16))
    for y in (-1.3, -1.9, -2.5): horns.append(spike((.34 * s, y, .7), (.42 * s, y + .4, 1.05), .1, n=5))
    # Teeth: long fangs in front, the rest uneven
    for y, l, r in ((-3.45, .5, .11), (-3.12, 1.05, .16), (-2.75, .42, .1), (-2.42, .66, .12), (-2.08, .4, .1), (-1.72, .56, .11), (-1.38, .36, .09), (-1.04, .46, .1), (-.7, .32, .09), (-.35, .28, .08)):
        x, z = lip(y, UPPER); fangs.append(spike((x * s, y, z + .1), (x * .93 * s, y + .16 * l, z - l), r, (.02 * s, -.08, 0), 6))
    for y, l, r in ((-3.22, .42, .1), (-2.92, .85, .14), (-2.55, .4, .1), (-2.2, .52, .1), (-1.85, .34, .09), (-1.5, .44, .09), (-1.1, .3, .08), (-.7, .3, .08)):
        x, z = lip(y, LOWER); low.append(spike((x * s, y, z - .1), (x * 1.02 * s, y + .12 * l, z + l), r, (.02 * s, -.06, 0), 6))
    for y, z, l in ((-2.9, -.85, .7), (-2.2, -.95, .85), (-1.4, -1.0, .8), (-.5, -1.15, .75)):
        low.append(spike((.24 * s, y, z), (.42 * s, y + l * .8, z - l), .13))
horns.append(spike((0, -3.05, .8), (0, -2.75, 1.75), .2, (0, -.25, 0)))
for y, z, l in ((-.2, 1.05, .8), (.5, 1.2, 1.1), (1.2, 1.25, 1.3)): horns.append(spike((0, y, z), (0, y + l, z + l), .2))
finish("dragon_gold", merge(horns), 40); finish("dragon_teeth", merge(fangs), 40)
low = merge(low); bmesh.ops.translate(low, vec=-JAW, verts=low.verts); finish("dragon_fangs", low, 40)
# Flesh of the mouth: a ribbed palate on the skull, the floor and a forked tongue on the jaw
def flesh(rows, ridge):
    bm = bmesh.new(); g = []
    for i, (y, w, z) in enumerate(rows):
        g.append([bm.verts.new((w * k / 3, y, z + ridge * (1 - (k / 3) ** 2) + (.03 if i % 2 else 0) * (1 if ridge < 0 else -1))) for k in range(-3, 4)])
    for a, b in zip(g, g[1:]):
        for k in range(6):
            f = (a[k], a[k + 1], b[k + 1], b[k]); bm.faces.new(f)
            bm.faces.new([bm.verts.new(v.co - Vector((0, 0, .02))) for v in f][::-1])
    return bm
def rows(line, inset, dz, n=14):
    out = []
    for i in range(n):
        y = line[0][0] + (line[-1][0] - line[0][0]) * i / (n - 1); x, z = lip(min(max(y, line[-1][0]), line[0][0]), line); out.append((y, x - inset, z + dz))
    return out
finish("dragon_maw", flesh(rows(UPPER[:-1], .1, -.03), .0), 60, False)
floor_ = flesh(rows(LOWER, .08, .03), .0)
tongue = [tube(curve((0, .2, -.35), (0, -1.2, -.05), (0, -2.0, -.5), (0, -2.7, -.1), 12), [.3, .32, .32, .31, .3, .28, .26, .24, .21, .18, .15, .1], 8)]
for s in (1, -1): tongue.append(spike((.04 * s, -2.6, -.14), (.26 * s, -3.4, .2), .1, (0, 0, -.05)))
tongue = merge(tongue + [floor_]); bmesh.ops.translate(tongue, vec=-JAW, verts=tongue.verts); finish("dragon_tongue", tongue, 60, False)
eyes = []
for s in (1, -1):
    m = Matrix.Translation((.93 * s, -.62, .72)) @ Matrix.Rotation(-.35 * s, 4, "Y") @ Matrix.Rotation(.45, 4, "X") @ Matrix.Diagonal((.16, .36, .13, 1))
    b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=12, v_segments=8, radius=1, matrix=m); eyes.append(b)
b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=12, v_segments=8, radius=1, matrix=Matrix.Translation((0, .15, -.45)) @ Matrix.Diagonal((.6, .7, .24, 1))); eyes.append(b)  # fire in the throat
finish("dragon_eyes", merge(eyes))

# One body segment, two units long, ridged like overlapping plates. Travels along -Y.
bm = bmesh.new(); prof = [(0.80, -1.0), (0.98, -0.5), (1.02, 0.2), (1.16, 0.85), (1.24, 1.15), (0.86, 1.15)]; rings = []; K = 24
for r, y in prof:
    rings.append([bm.verts.new((r * (1 + .05 * (k % 2)) * math.cos(2 * math.pi * k / K), y + (0.2 * (k % 2) if r > 1.1 else 0), r * (1 + .05 * (k % 2)) * 0.96 * math.sin(2 * math.pi * k / K))) for k in range(K)])
for a, b in zip(rings, rings[1:]):
    for k in range(K): bm.faces.new((a[k], a[(k + 1) % K], b[(k + 1) % K], b[k]))
bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1]); finish("dragon_segment", bm, 30)
fins = [spike((0, -.2, .85), (0, 1.5, 2.7), .3, (0, -.35, .1), 8, 6)]
for s in (1, -1):
    fins.append(spike((.62 * s, .1, .75), (1.15 * s, 1.35, 1.65), .19)); fins.append(spike((1.0 * s, .3, .1), (1.75 * s, 1.4, .25), .17))
belly = bmesh.new(); vs = []
for y, r in ((-0.95, 0.84), (0.0, 1.08), (1.0, 1.3)):
    vs.append([belly.verts.new((r * math.sin(t), y, -r * 0.965 * math.cos(t))) for t in (-0.75, -0.38, 0, 0.38, 0.75)])
for a, b in zip(vs, vs[1:]):
    for k in range(4): belly.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
finish("dragon_fin", merge(fins + [belly]), 30)

# Wings: an arm, four fingers and a sagging membrane with a torn-looking hollow edge. Root at the origin.
for side, s in (("l", 1), ("r", -1)):
    V = lambda x, y, z: Vector((x * s, y, z))
    root, elbow, wrist = V(0, 0, 0), V(2.4, 1.0, 1.0), V(4.7, -1.2, 1.9)
    tips = [V(10.4, 1.4, 2.4), V(9.2, 4.6, .9), V(6.6, 6.4, -.1), V(3.4, 6.2, -.5)]; back = V(0, 4.0, -.2)
    bones = [tube([root, elbow], [.34, .24], 8), tube([elbow, wrist], [.25, .2], 8), spike(wrist, wrist + V(.5, -1.5, .5), .16)]
    for i, t in enumerate(tips):
        mid = (wrist + t) / 2 + Vector((0, 0, .7 - .12 * i))
        bones.append(tube([wrist * (1 - k) ** 2 + mid * 2 * k * (1 - k) + t * k * k for k in [j / 9 for j in range(10)]], [.17 * (1 - j / 10) + .02 for j in range(10)], 6))
    skin = bmesh.new()
    def web(o0, a, o1, b, hollow, n=8, m=6):
        rows = []
        for i in range(n + 1):
            u = i / n; row = []
            for j in range(m + 1):
                w = j / m; e0, e1 = o0.lerp(a, u), o1.lerp(b, u); p = e0.lerp(e1, w)
                arch = 4 * w * (1 - w)
                p = p.lerp(o0.lerp(o1, w), hollow * arch * u ** 3) + Vector((0, 0, (.7 * (1 - w) + .7 * w) * 2 * u * (1 - u) * .5 - .45 * arch * u))
                row.append(p)
            rows.append(row)
        for off in (.03, -.03):
            g = [[skin.verts.new(p + Vector((0, 0, off))) for p in r] for r in rows]
            for r0, r1 in zip(g, g[1:]):
                for j in range(m):
                    f = (r0[j], r0[j + 1], r1[j + 1], r1[j]); skin.faces.new(f if off > 0 else f[::-1])
    for t0, t1 in zip(tips, tips[1:]): web(wrist, t0, wrist, t1, .3)
    web(wrist, tips[3], elbow, back.lerp(tips[3], .45), .2); web(elbow, back.lerp(tips[3], .45), root, back, .12)
    finish("dragon_wing_" + side, skin, 60, False)  # two layers facing apart, so it shows from both sides
    finish("dragon_bone_" + side, merge(bones), 45)
    # Foreleg: heavy shoulder and forearm, four spread toes with hooked claws. Also used, larger, behind.
    limb = [(0, -.2, .3, .7), (.35, .1, -.1, 1.05), (.8, .5, -.7, 1.0), (1.25, .95, -1.3, .72), (1.4, 1.1, -1.75, .55), (1.38, .95, -2.3, .66), (1.25, .7, -2.95, .52), (1.15, .5, -3.5, .36), (1.12, .3, -3.85, .42)]
    leg = tube([V(x, y, z) for x, y, z, _ in limb], [r for *_, r in limb], 14); nails = [spike(V(1.45, 1.4, -1.7), V(1.9, 2.7, -1.5), .24)]
    toes = [leg]
    for dx, dy, dz in ((-.75, -.95, -.55), (-.25, -1.3, -.6), (.3, -1.25, -.55), (.8, -.8, -.5)):
        k0, k1 = V(1.12 + dx * .3, .2, -3.95), V(1.12 + dx, .2 + dy, -3.9 + dz * .4); k2 = V(1.12 + dx * 1.25, .2 + dy * 1.35, -4.2 + dz)
        toes.append(tube([k0, (k0 + k1) / 2 + Vector((0, 0, .16)), k1, k2], [.26, .25, .22, .17], 8)); nails.append(spike(k2, k2 + V(dx * .25, dy * .3, -.95), .17, (dx * .15 * s, dy * .28, .1)))
    toes.append(tube([V(1.12, .5, -3.9), V(1.15, 1.2, -4.2)], [.24, .16], 8)); nails.append(spike(V(1.15, 1.2, -4.2), V(1.15, 1.6, -5.0), .15))
    finish("dragon_arm_" + side, merge(toes), 50); finish("dragon_claw_" + side, merge(nails), 40)

# ---------- export ----------
def to_rbx(v): return (v[0], v[2], -v[1])
HEADER = ("-- Generated by blender/models.py. Do not edit by hand.\n"
          "-- v: x y z per vertex (1/1000), n: normal per vertex (1/100), f: triangles, one-based. Units are tile widths.\n")
folder = os.path.join(ROOT, "src", "client", "Baked", "Meshes")
os.makedirs(folder, exist_ok=True)
for name, o in MODELS.items():
    m = o.modifiers.new("t", "TRIANGULATE")
    me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    verts, vi, tris = [], {}, []
    cn = me.corner_normals
    for p in me.polygons:
        tri = []
        for li in p.loop_indices:
            co = tuple(round(c * 1000) for c in to_rbx(me.vertices[me.loops[li].vertex_index].co)); no = tuple(round(c * 100) for c in to_rbx(cn[li].vector))
            key = (co, no)
            if key not in vi: vi[key] = len(verts) + 1; verts.append(key)
            tri.append(vi[key])
        if len(set(tri)) == 3: tris.append(tri)
    v = " ".join(str(c) for k in verts for c in k[0]); n = " ".join(str(c) for k in verts for c in k[1]); f = " ".join(str(i) for t in tris for i in t)
    with open(os.path.join(folder, name + ".luau"), "w", encoding="utf8", newline="\n") as fh:
        fh.write(HEADER + f'return {{\n\tv = "{v}",\n\tn = "{n}",\n\tf = "{f}",\n}}\n')
    print("MESH", name, len(verts), "verts", len(tris), "tris")
    o.modifiers.remove(m)
os.makedirs(os.path.join(ROOT, "assets"), exist_ok=True)
for name, o in MODELS.items():
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", name + ".glb"), use_selection=True, export_format="GLB")

# ---------- preview ----------
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def mat(n, c, metal=0, rough=0.4, emit=0):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    if emit: b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = emit
    return m
ivory, green, red, goldm, wood, eye, pink = mat("i", (.9, .86, .75)), mat("g", (.02, .25, .13)), mat("r", (.35, .01, .015), 0, .3), mat("go", (.9, .55, .14), 1, .25), mat("w", (.12, .05, .03)), mat("e", (1, .8, .2), 0, .3, 6), mat("p", (.9, .3, .45))
for n, m in dict(tile_body=ivory, tile_back=green, table_rim=wood, table_trim=goldm, table_leg=wood, coin=goldm, petal=pink, shard=pink, dragon_head=red, dragon_jaw=red, dragon_gold=goldm, dragon_teeth=ivory, dragon_fangs=ivory, dragon_eyes=eye, dragon_segment=red, dragon_fin=goldm, dragon_wing_l=pink, dragon_wing_r=pink, dragon_bone_l=red, dragon_arm_l=red, dragon_arm_r=red, dragon_claw_l=ivory, dragon_claw_r=ivory, dragon_maw=pink, dragon_tongue=pink, dragon_bone_r=red, crown=goldm, crown_gems=red, hand_r=goldm, hand_l=goldm, hand_cuff_r=red, hand_cuff_l=red).items(): MODELS[n].data.materials.append(m)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "assets", "models.blend"))
if args:
    def copy(n, m):
        o = MODELS[n].copy(); o.matrix_world = m; bpy.context.collection.objects.link(o)
    for o in MODELS.values(): o.location.z -= 200
    for k, n in enumerate(("hand_r", "hand_cuff_r", "hand_l", "hand_cuff_l", "crown", "crown_gems")): copy(n, Matrix.Translation(((-15.5, -15.5, -7.5, -7.5, -11.5, -11.5)[k], -2, 3)) @ Matrix.Rotation(0.9 if k < 4 else 0.3, 4, "X") @ Matrix.Scale(1.6, 4))
    hinge = Matrix.Translation(JAW) @ Matrix.Rotation(.62, 4, "X")
    for n in ("dragon_head", "dragon_gold", "dragon_teeth", "dragon_eyes", "dragon_maw"): copy(n, Matrix())
    for n in ("dragon_jaw", "dragon_fangs", "dragon_tongue"): copy(n, hinge)
    at = 1.6
    for i, k in enumerate((1.12, 1.2, 1.35, 1.6, 2.0, 2.35, 2.35, 2.2, 2.0, 1.85, 1.6)):
        l = min(k, 1.25); at += .75 * l; m = Matrix.Translation((0, at, -.1 * i)); at += .75 * l
        for n in ("dragon_segment", "dragon_fin"): copy(n, m @ Matrix.Diagonal((k, l, k, 1)))
        if i == 5:
            for side, q in (("l", 1), ("r", -1)):
                for n in ("dragon_wing_", "dragon_bone_"): copy(n + side, m @ Matrix.Translation((1.5 * q, 0, 1.3)) @ Matrix.Rotation(-.5 * q, 4, "Y") @ Matrix.Scale(1.5, 4))
                for n in ("dragon_arm_", "dragon_claw_"): copy(n + side, m @ Matrix.Translation((1.6 * q, 0, -.6)) @ Matrix.Scale(1.3, 4))
    for loc, e, z in (((-14, -16, 14), 5200, 6), ((16, -4, 10), 4200, 6), ((0, 18, 16), 5200, 8)):
        l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = z; lo = bpy.data.objects.new("l", l); lo.location = loc; lo.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler(); bpy.context.collection.objects.link(lo)
    s = bpy.context.scene; s.world = bpy.data.worlds.new("w"); s.render.engine = "CYCLES"; s.cycles.samples = 12; s.cycles.use_denoising = True; s.render.resolution_x, s.render.resolution_y = 900, 600
    for k, (pos, look, lens) in enumerate((((-11.5, -20, 6), (-11.5, -2, 3), 40), ((13, -19, 1), (0, 4, 1), 26))):
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); bpy.context.collection.objects.link(cam); cam.location = pos; cam.rotation_euler = (Vector(look) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
        s.camera = cam; s.render.filepath = args[0].replace(".png", f"{k}.png"); bpy.ops.render.render(write_still=True)
