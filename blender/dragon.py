"""Rigs the dragon model and bakes it for the game. Plain Python, no Blender needed.

pip install numpy scipy pillow zstandard
python blender/dragon.py [preview folder]
Reads assets/dragon.glb (one mesh, one texture, no bones) and writes src/client/Baked/Dragon/*.luau.
"""
import base64, io, json, math, os, struct, sys
import numpy as np, zstandard
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.spatial import cKDTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "src", "client", "Baked", "Dragon")
TEXTURE = 1024
BONE_GAP = 0.075

# ---------- read the model ----------
blob = open(os.path.join(ROOT, "assets", "dragon.glb"), "rb").read()
size = struct.unpack("<I", blob[12:16])[0]
gltf, data = json.loads(blob[20 : 20 + size]), blob[28 + size :]
TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}

def accessor(i):
    a = gltf["accessors"][i]; v = gltf["bufferViews"][a["bufferView"]]
    t = np.dtype(TYPES[a["componentType"]]); k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
    at = v.get("byteOffset", 0) + a.get("byteOffset", 0); step = v.get("byteStride", t.itemsize * k)
    rows = [np.frombuffer(data, t, k, at + r * step) for r in range(a["count"])]
    return np.array(rows), a

prim, node = gltf["meshes"][0]["primitives"][0], gltf["nodes"][0]
raw, _ = accessor(prim["attributes"]["POSITION"])
V = raw * np.array(node["scale"]) + np.array(node["translation"])
N, _ = accessor(prim["attributes"]["NORMAL"]); N = N.astype(float); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
UV, a = accessor(prim["attributes"]["TEXCOORD_0"])
move = gltf["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["extensions"]["KHR_texture_transform"]
UV = UV / (65535 if a.get("normalized") else 1) * np.array(move["scale"]) + np.array(move["offset"])
F = accessor(prim["indices"])[0].reshape(-1, 3).astype(int)
view = gltf["bufferViews"][gltf["images"][0]["bufferView"]]; at = view.get("byteOffset", 0)
image = np.array(Image.open(io.BytesIO(data[at : at + view["byteLength"]])).convert("RGB")).astype(float)

# ---------- texture ----------
# The generator left some flames grey and some patches black. Those take the nearest flame colour.
r, g, b = image[..., 0], image[..., 1], image[..., 2]
spread = image.max(-1) - image.min(-1)
hole = ((spread < 42) & (image.max(-1) < 176)) | (image.max(-1) < 26)
hole = distance_transform_edt(~hole) < 4 # the edge is a blend of both
flame = (r > 200) & (g > 70) & (g < 215) & (b < 90) & ~hole
near = distance_transform_edt(~flame, return_distances=False, return_indices=True)
image[hole] = image[near[0], near[1]][hole]
# The mouth came out as pale as the belly; its floor and roof turn dark red, the teeth stay.
HINGE = np.array([.212, .138, .19])
mid = V[F].mean(1) - HINGE
face = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); face /= np.linalg.norm(face, axis=1, keepdims=True) + 1e-12
turn, reach = np.degrees(np.arctan2(mid[:, 1], mid[:, 0])), np.hypot(mid[:, 0], mid[:, 1])
inside = (np.abs(mid[:, 2]) < .035) & (reach < .115) & ((turn > -70) & (turn < -42) & (face @ [.9, .42, 0] > .78) | (turn > -38) & (turn < -14) & (face @ [-.3, -.95, 0] > .85))
mask = Image.new("L", image.shape[1::-1]); pen = ImageDraw.Draw(mask)
for t in F[inside]: pen.polygon([tuple(p) for p in UV[t] * image.shape[1::-1]], fill=255, outline=255, width=3)
mask = (np.array(mask) > 0) & (image.min(-1) > 70)
image[mask] = image[mask].mean(-1, keepdims=True) / 185 * np.array([128, 16, 22])
print("mouth", inside.sum(), "triangles; repainted %.1f%% of the texture" % (hole.mean() * 100))
texture = Image.fromarray(image.astype(np.uint8)).resize((TEXTURE, TEXTURE), Image.LANCZOS)

def bc1(im):
    """4x4 blocks: two 5:6:5 colours and a 2-bit index per texel. Colours and indices are kept apart; that packs smaller."""
    p = np.array(im).astype(float); n = p.shape[0] // 4
    blocks = p.reshape(n, 4, n, 4, 3).transpose(0, 2, 1, 3, 4).reshape(-1, 16, 3)
    mean = blocks.mean(1, keepdims=True); d = blocks - mean
    axis = np.linalg.eigh(np.einsum("bij,bik->bjk", d, d))[1][:, :, 2]
    k = np.einsum("bij,bj->bi", d, axis)
    ends = [mean[:, 0] + axis * k.min(1)[:, None], mean[:, 0] + axis * k.max(1)[:, None]]
    q = [np.stack([np.clip(np.round(e[:, c] / 255 * m), 0, m) for c, m in enumerate((31, 63, 31))], 1).astype(np.uint16) for e in ends]
    e0, e1 = (x / np.array([31, 63, 31]) * 255 for x in q)
    pal = np.stack([e0, e0 + (e1 - e0) / 3, e0 + (e1 - e0) * 2 / 3, e1], 1)
    best = ((blocks[:, :, None] - pal[:, None]) ** 2).sum(-1).argmin(-1).astype(np.uint32)
    index = (best << (np.arange(16, dtype=np.uint32) * 2)).sum(1).astype("<u4")
    packed = [(x[:, 0] | (x[:, 1] << 5) | (x[:, 2] << 11)).astype("<u2") for x in q]
    return packed[0].tobytes() + packed[1].tobytes() + index.tobytes()

# ---------- skeleton ----------
_, weld = np.unique(raw, axis=0, return_inverse=True); weld = weld.reshape(-1)
W = np.zeros((weld.max() + 1, 3)); W[weld] = V
WN = np.zeros_like(W); np.add.at(WN, weld, N); WN /= np.linalg.norm(WN, axis=1, keepdims=True) + 1e-9
f = weld[F]; e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
graph = coo_matrix((np.linalg.norm(W[e[:, 0]] - W[e[:, 1]], axis=1) + 1e-9, (e[:, 0], e[:, 1])), shape=(len(W),) * 2).tocsr()
graph = graph.maximum(graph.T)
_, island = connected_components(graph, directed=False)
count = np.bincount(island); body = island == count.argmax()

# Rough line down the middle of the body, from the skull to the tail, with the walking distance from the snout.
LINE = [
    (.02, .30, .125, .19), (.11, .22, .16, .19), (.22, .15, .19, .19), (.31, .07, .205, .19), (.37, .01, .19, .19), (.43, -.04, .15, .19),
    (.48, -.062, .09, .19), (.53, -.055, .025, .20), (.58, -.035, -.03, .205), (.63, -.01, -.08, .205), (.68, .0, -.12, .175),
    (.73, -.02, -.14, .15), (.78, -.06, -.125, .115), (.83, -.095, -.09, .10), (.88, -.14, -.04, .09), (.94, -.19, .01, .09),
    (1.0, -.24, .035, .085), (1.05, -.29, .035, .075), (1.11, -.34, .015, .055), (1.17, -.385, -.03, .025), (1.23, -.41, -.07, -.01),
    (1.28, -.42, -.11, -.05), (1.33, -.40, -.13, -.09), (1.38, -.38, -.16, -.13), (1.43, -.34, -.17, -.16), (1.48, -.28, -.17, -.17),
    (1.53, -.22, -.16, -.15), (1.58, -.17, -.14, -.11), (1.63, -.12, -.12, -.08), (1.68, -.08, -.12, -.06), (1.73, -.03, -.12, -.04),
    (1.78, .02, -.13, -.04), (1.83, .07, -.14, -.05), (1.88, .12, -.15, -.05), (1.94, .17, -.17, -.07), (1.99, .21, -.19, -.085),
    (2.04, .25, -.215, -.095), (2.09, .30, -.235, -.11), (2.14, .35, -.24, -.12), (2.18, .385, -.23, -.14), (2.23, .42, -.205, -.17),
    (2.28, .44, -.17, -.21), (2.33, .43, -.14, -.25), (2.38, .41, -.12, -.28), (2.43, .38, -.11, -.31), (2.48, .32, -.11, -.34),
    (2.53, .26, -.12, -.36), (2.58, .20, -.14, -.35), (2.63, .15, -.16, -.32), (2.68, .14, -.19, -.26), (2.73, .14, -.22, -.20), (2.80, .10, -.25, -.165),
]
LINE = np.array(LINE); walked, knots = LINE[:, 0], LINE[:, 1:].copy()
snout = np.where(body)[0]; snout = snout[np.argmax(W[snout] @ np.array([.6, .1, .8]))]
walk = dijkstra(graph, directed=False, indices=snout)
# Pull each knot to where the surface normals around it meet: the axis of the body there.
for _ in range(6):
    new = knots.copy()
    for i in range(3, len(knots) - 1):
        t = knots[min(i + 1, len(knots) - 1)] - knots[i - 1]; t /= np.linalg.norm(t)
        d = W - knots[i]; along = d @ t
        m = body & (np.abs(along) < .03) & (np.linalg.norm(d, axis=1) < .075) & (np.einsum("ij,ij->i", d, WN) > 0) & (np.abs(walk - walked[i]) < .2)
        if m.sum() < 8: continue
        n = WN[m] - np.outer(WN[m] @ t, t); l = np.linalg.norm(n, axis=1); n = n[l > .6] / l[l > .6][:, None]
        p = W[m][l > .6]; c = knots[i]
        for _ in range(4):
            P = np.eye(3)[None] - n[:, :, None] * n[:, None, :]
            off = np.linalg.norm(np.einsum("nij,nj->ni", P, p - c), axis=1); w = 1 / (off + .008)
            A = np.einsum("n,nij->ij", w, P) + np.outer(t, t) * w.sum() * .5 + np.eye(3) * w.sum() * .02
            c = c + np.linalg.solve(A, np.einsum("n,nij,nj->i", w, P, p - c))
        step = c - knots[i]; step -= t * (step @ t); l = np.linalg.norm(step)
        new[i] = knots[i] + step * min(1, .02 / max(l, 1e-9))
    knots[3:-1] = .25 * new[2:-2] + .5 * new[3:-1] + .25 * new[4:]

def resample(points, gap):
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    s = np.linspace(0, t[-1], int(t[-1] / gap) + 1)
    return np.stack([np.interp(s, t, points[:, k]) for k in range(3)], 1), s, t
fine, arc, knot_arc = resample(knots, .005)
for _ in range(12): fine[1:-1] = .25 * fine[:-2] + .5 * fine[1:-1] + .25 * fine[2:]
arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))])

# Where along the body each vertex belongs. Loops pass close to each other, so the walk decides which stretch may claim it.
guess = np.interp(walk, walked, knot_arc)
along = np.zeros(len(W)); offset = np.zeros(len(W))
for i in np.where(body)[0]:
    d = np.linalg.norm(fine - W[i], axis=1) + 4 * np.maximum(0, np.abs(arc - guess[i]) - .12)
    k = d.argmin(); along[i], offset[i] = arc[k], np.linalg.norm(fine[k] - W[i])
# Strips of flame bridge from one loop to the next, so there the walk misleads: take what is closest instead.
for i in np.where(body & (offset > .075) & (walk > 1.0))[0]:
    d = np.linalg.norm(fine - W[i], axis=1); k = d.argmin(); along[i], offset[i] = arc[k], d[k]

# The arms leave the main body at the chest. One is part of the main mesh, the other a loose piece.
SHOULDER = {"arm_l": np.array([-.065, -.085, .225]), "arm_r": np.array([.03, -.035, .15])}
group = np.zeros(len(W), int) # 0 body, 1 jaw, 2 arm_l, 3 arm_r
blend = np.zeros(len(W))
def ramp(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)

second = np.argsort(-count)[1]
tree = cKDTree(W[body]); where = np.where(body)[0]
arm_l = body & (walk > .55) & (walk < 1.0) & (W[:, 2] > .215) & (W[:, 1] < -.05) & (W[:, 0] < -.055)
group[arm_l] = 2; blend[arm_l] = ramp(-.055, -.10, W[arm_l, 0]) * ramp(.21, .235, W[arm_l, 2])
arm_r = island == second
group[arm_r] = 3; blend[arm_r] = ramp(.0, .05, W[arm_r, 0])

# Loose pieces ride on whatever they touch.
for k in range(len(count)):
    m = np.where(island == k)[0]
    if k == count.argmax(): continue
    d, j = tree.query(W[m]); j = where[j]
    root = j[d.argmin()]; local = np.abs(along[j] - along[root]) < .15
    along[m] = np.where(local, along[j], along[root])
    if k != second:
        if group[root] and blend[root] > .5: group[m], blend[m] = group[root], 1
        rest = np.where(island == second)[0]; near = np.linalg.norm(W[m][:, None] - W[rest][None], axis=2).min()
        if near < d.min() and near < .02: group[m], blend[m] = 3, 1
chest = np.interp(.64, walked, knot_arc)
along[(group >= 2) & (blend > 0)] = chest
along[arm_r] = chest
# Skull, horns and whiskers are stiff
head_end = np.interp(.20, walked, knot_arc)

angle = np.degrees(np.arctan2(W[:, 1] - HINGE[1], W[:, 0] - HINGE[0]))
jaw = (along < np.interp(.33, walked, knot_arc)) & (angle < -30) & (angle > -150) & (np.linalg.norm(W - HINGE, axis=1) < .2)
jaw_w = ramp(-34, -42, angle) * ramp(-140, -112, angle)
group[jaw] = 1; blend[jaw] = jaw_w[jaw]

# Bones, evenly spaced. "Up" is away from the pale belly.
total = arc[-1]; n_bones = int(round((total - head_end) / BONE_GAP)) + 1
stops = np.concatenate([[head_end * .5], np.linspace(head_end, total, n_bones)[1:]])
def on_line(s): return np.stack([np.interp(s, arc, fine[:, k]) for k in range(3)], -1)
texel = image[np.clip((UV[:, 1] % 1 * image.shape[0]).astype(int), 0, image.shape[0] - 1), np.clip((UV[:, 0] % 1 * image.shape[1]).astype(int), 0, image.shape[1] - 1)]
pale = np.zeros(len(W), bool); pale[weld[(texel.min(1) > 150)]] = True
position, forward = on_line(stops), []
for s in stops:
    d = on_line(max(s - .03, 0)) - on_line(min(s + .03, total)); forward.append(d / np.linalg.norm(d))
forward = np.array(forward); forward[0] = [.95, -.2, 0]; forward[0] /= np.linalg.norm(forward[0])
position[0] = [.2, .15, .19]
ups = []
for i, s in enumerate(stops):
    m = body & pale & (np.abs(along - s) < .06) & (group == 0) & (offset < .07)
    d = -(W[m] - on_line(along[m])).mean(0) if m.sum() > 5 else (ups[-1] if ups else np.array([0, 1., 0]))
    if i == 0: d = np.array([0, 1., 0])
    d = d - forward[i] * (d @ forward[i]); d /= np.linalg.norm(d)
    ups.append(d)
for _ in range(2):
    s = [ups[0]] + [ups[i - 1] + 2 * ups[i] + ups[i + 1] for i in range(1, len(ups) - 1)] + [ups[-1]]
    ups = [(d - fw * (d @ fw)) / np.linalg.norm(d - fw * (d @ fw)) for d, fw in zip(s, forward)]

names = ["b%d" % i for i in range(len(stops))] + ["jaw", "arm_l", "arm_r"]
extra = {"jaw": (HINGE, forward[0], ups[0], 0)}
for k, p in SHOULDER.items():
    i = int(np.abs(stops - chest).argmin()); extra[k] = (p, forward[i], ups[i], i)

# Two bones per vertex
place = np.interp(along, stops, np.arange(len(stops)))
place[along < head_end * 1.05] = 0
low = np.minimum(np.floor(place).astype(int), len(stops) - 2); part = place - low
first, other, weight = low.copy(), low + 1, part.copy()
for g_, name in ((1, "jaw"), (2, "arm_l"), (3, "arm_r")):
    m = (group == g_) & (blend > 0)
    first[m] = np.round(place[m]); other[m] = names.index(name); weight[m] = blend[m]

# A triangle may not span distant parts of the body, or it is drawn as a long streak. Drop the few that do.
s = along[weld][F]; length = np.linalg.norm(V[F] - V[F[:, [1, 2, 0]]], axis=2).max(1)
streak = (s.max(1) - s.min(1)) > np.maximum(.09, 2.2 * length)
print("dropped", streak.sum(), "streaks of", len(F), "triangles"); F = F[~streak]

# ---------- write ----------
def chunks(name, content):
    packed = zstandard.ZstdCompressor(level=22).compress(content)
    text = base64.b64encode(packed).decode(); parts = [text[i : i + 180000] for i in range(0, len(text), 180000)]
    for i, p in enumerate(parts, 1):
        with open(os.path.join(OUT, f"{name}{i}.luau"), "w", encoding="utf8", newline="\n") as fh:
            fh.write(f'-- Generated by blender/dragon.py. Do not edit by hand.\nreturn "{p}"\n')
    print(name, len(content), "bytes ->", len(text), "characters in", len(parts))
    return len(parts)

os.makedirs(OUT, exist_ok=True)
for old in os.listdir(OUT):
    if old.endswith(".luau") and open(os.path.join(OUT, old), encoding="utf8").readline().startswith("-- Generated by blender/dragon.py"): os.remove(os.path.join(OUT, old))
S = weld
i16 = lambda x, k: np.round(x * k).astype("<i2").tobytes()
mesh = i16(V, 32000) + i16(N, 32000) + np.round(np.clip(UV % 1, 0, 1) * 65535).astype("<u2").tobytes()
mesh += first[S].astype(np.uint8).tobytes() + other[S].astype(np.uint8).tobytes() + np.round(np.clip(weight[S], 0, 1) * 255).astype(np.uint8).tobytes()
mesh += F.astype("<u2").tobytes()
n_mesh = chunks("mesh", mesh); n_tex = chunks("texture", bc1(texture))
row = lambda p, fw, up: "{ " + ", ".join("%.4f" % x for x in (*p, *fw, *up)) + " }"
with open(os.path.join(OUT, "rig.luau"), "w", encoding="utf8", newline="\n") as fh:
    fh.write("-- Generated by blender/dragon.py. Do not edit by hand.\n-- One row per bone: position, forward, up. The model is one unit wide.\nreturn {\n")
    fh.write(f"\tverts = {len(V)},\n\ttriangles = {len(F)},\n\ttexture = {TEXTURE},\n\tmeshParts = {n_mesh},\n\ttextureParts = {n_tex},\n\tspine = {{\n")
    for i in range(len(stops)): fh.write("\t\t" + row(position[i], forward[i], ups[i]) + ",\n")
    fh.write("\t},\n\tlimbs = {\n")
    for k, (p, fw, up, on) in extra.items(): fh.write(f"\t\t{{ name = \"{k}\", on = {on + 1}, at = {row(p, fw, up)} }},\n")
    fh.write("\t},\n}\n")
print("bones", len(names), "length %.2f" % total)

if len(sys.argv) > 1:
    np.savez(os.path.join(sys.argv[1], "rig.npz"), V=V, F=F, UV=UV, first=first[S], other=other[S], weight=weight[S], group=group[S], along=along[S], position=position, forward=forward, ups=np.array(ups), fine=fine, stops=stops)
    texture.save(os.path.join(sys.argv[1], "texture.png"))
