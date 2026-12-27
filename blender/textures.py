"""Paints the particle textures. blender -b --python blender/textures.py
White on transparent so Roblox can tint them. smoke is a 4x4 flipbook."""
import bpy, numpy as np, os, math
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rng = np.random.default_rng(3)

def grid(n):
    a = (np.arange(n) + .5) / n * 2 - 1; x, y = np.meshgrid(a, -a); return x, y, np.hypot(x, y), np.arctan2(y, x)

def value_noise(n, cells, seed, wrap=False):
    r = np.random.default_rng(seed).random((cells + 1, cells + 1))
    if wrap: r[-1] = r[0]; r[:, -1] = r[:, 0]
    t = np.arange(n) / n * cells; i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f)
    a = r[np.ix_(i, i)] * (1 - f) + r[np.ix_(i, i + 1)] * f; b = r[np.ix_(i + 1, i)] * (1 - f) + r[np.ix_(i + 1, i + 1)] * f
    return a * (1 - f[:, None]) + b * f[:, None]

def fbm(n, cells, seed, octs=5):
    s, a, tot = 0, 1, 0
    for o in range(octs): s = s + a * value_noise(n, cells * 2 ** o, seed + o); tot += a; a *= .5
    return s / tot

def save(name, alpha, bright=None):
    n = alpha.shape[0]; px = np.ones((n, n, 4), np.float32)
    if bright is not None: px[..., :3] = np.clip(bright, 0, 1)[..., None]
    px[..., 3] = np.clip(alpha, 0, 1); im = bpy.data.images.new(name, n, n, alpha=True); im.pixels = px[::-1].ravel()
    im.filepath_raw = os.path.join(ROOT, "assets", name + ".png"); im.file_format = "PNG"; im.save(); print("TEX", name)

os.makedirs(os.path.join(ROOT, "assets"), exist_ok=True)
x, y, r, a = grid(512)
edge = np.clip((1 - r) * 8, 0, 1)
save("fx_glow", np.exp(-r * r * 7) * edge)
n = fbm(512, 5, 11)
R = r + (n - .5) * .10
save("fx_ring", (np.exp(-((R - .80) / .028) ** 2) + .45 * np.exp(-np.clip(.80 - R, 0, 9) / .10) * (R < .80)) * edge)
rays = np.zeros_like(r)
for k in range(26):
    d = np.abs((a - rng.uniform(-math.pi, math.pi) + math.pi) % (2 * math.pi) - math.pi); L = rng.uniform(.5, .98)
    rays += np.exp(-(d * r / rng.uniform(.006, .02)) ** 2) * np.clip(1 - r / L, 0, 1) * rng.uniform(.4, 1)
save("fx_burst", (rays + np.exp(-r * r * 40)) * edge)
save("fx_streak", np.exp(-(x / (.05 + .10 * (y * .5 + .5))) ** 2) * np.clip((y + 1) / 1.6, 0, 1) ** 1.6 * np.clip((1 - y) * 6, 0, 1))
# Dry brush stroke behind the RON! callout
hairs = value_noise(512, 90, 5)[:, :1] * np.ones((1, 512)); streaks = np.repeat(np.random.default_rng(8).random((160, 1)), 4, 0)[:512]
streaks = np.interp(np.arange(512), np.arange(0, 640, 4), np.random.default_rng(8).random(160))[:, None]
body = np.clip((.52 - np.abs(y + .08 * np.sin(x * 2.2)) + (fbm(512, 7, 21) - .5) * .25) * 9, 0, 1)
dry = np.clip((x + 1.05) * 6, 0, 1) * np.clip((1.02 - x + (streaks - .5) * .9) * 3.2, 0, 1) * np.clip(1.6 - (streaks > .72) * (x * .5 + .6) * 1.7, 0, 1)
save("fx_brush", body * dry)
px, py = x * 1.0, y
w = .52 * np.sin(np.clip((py + .92) / 1.84, 0, 1) * math.pi) ** .8 * (1 - .25 * py)
pet = np.clip((w - np.abs(px)) * 26, 0, 1) * np.clip((.86 - py - .16 * np.exp(-(px / .09) ** 2)) * 26, 0, 1)
save("fx_petal", pet, .78 + .22 * np.clip(.6 - py * .5 + .1 * np.cos(px * 60), 0, 1))
# Smoke flipbook, 16 frames: expands and breaks up
S = 256; sheet = np.zeros((1024, 1024)); shade = np.ones((1024, 1024)); _, _, rr, _ = grid(S); big = fbm(1024, 6, 40, 6); big2 = fbm(1024, 9, 60, 6)
for f in range(16):
    t = f / 15; ox = 40 + f * 14; nn = big[ox:ox + S, 100:100 + S]; n2 = big2[300 - f * 10:300 - f * 10 + S, 200:200 + S]
    rad = .30 + .52 * (1 - (1 - t) ** 2); dens = np.clip((rad - rr + (nn - .5) * .75) * 3.4, 0, 1) * np.clip(1.25 - t * 1.3 + (n2 - .5) * 1.6 * t, 0, 1) * np.clip((1 - rr) * 6, 0, 1)
    i, j = divmod(f, 4); sheet[i * S:(i + 1) * S, j * S:(j + 1) * S] = dens; shade[i * S:(i + 1) * S, j * S:(j + 1) * S] = .65 + .5 * nn
save("fx_smoke", sheet, shade)
