"""Builds the tile, table, hand and particle meshes and exports them.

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

# ---------- hands ----------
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
for n, m in dict(tile_body=ivory, tile_back=green, table_rim=wood, table_trim=goldm, table_leg=wood, coin=goldm, petal=pink, shard=pink, crown=goldm, crown_gems=red, hand_r=goldm, hand_l=goldm, hand_cuff_r=red, hand_cuff_l=red).items(): MODELS[n].data.materials.append(m)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "assets", "models.blend"))
if args:
    def copy(n, m):
        o = MODELS[n].copy(); o.matrix_world = m; bpy.context.collection.objects.link(o)
    for o in MODELS.values(): o.location.z -= 200
    for k, n in enumerate(("hand_r", "hand_cuff_r", "hand_l", "hand_cuff_l", "crown", "crown_gems")): copy(n, Matrix.Translation(((-15.5, -15.5, -7.5, -7.5, -11.5, -11.5)[k], -2, 3)) @ Matrix.Rotation(0.9 if k < 4 else 0.3, 4, "X") @ Matrix.Scale(1.6, 4))
    for loc, e, z in (((-14, -16, 14), 5200, 6), ((16, -4, 10), 4200, 6), ((0, 18, 16), 5200, 8)):
        l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = z; lo = bpy.data.objects.new("l", l); lo.location = loc; lo.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler(); bpy.context.collection.objects.link(lo)
    s = bpy.context.scene; s.world = bpy.data.worlds.new("w"); s.render.engine = "CYCLES"; s.cycles.samples = 12; s.cycles.use_denoising = True; s.render.resolution_x, s.render.resolution_y = 900, 600
    for k, (pos, look, lens) in enumerate([((-11.5, -20, 6), (-11.5, -2, 3), 40)]):
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); bpy.context.collection.objects.link(cam); cam.location = pos; cam.rotation_euler = (Vector(look) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
        s.camera = cam; s.render.filepath = args[0].replace(".png", f"{k}.png"); bpy.ops.render.render(write_still=True)
