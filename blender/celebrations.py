"""Authors the win celebrations and bakes them to Luau.

blender -b --python blender/celebrations.py -- [preview_dir]

Space: the winner's seat, in tile widths. X = their right, Y = up, Z = towards them (Roblox axes).
Timing follows the two reference clips. Tiles 1..13 are the hand from left to right, 14 is the winning tile.
"""
import bpy, math, sys, random, os
from mathutils import Vector, Quaternion, Euler, Matrix

FPS = 30
W, H, D = 1.0, 1.34, 0.74
HAND_Z = 12.1
OPEN_Z = HAND_Z - D / 2 - H / 2
GAP = 1.02
N = 13
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))

def smooth(x):
    x = clamp(x); return x * x * (3 - 2 * x)

def out(x, p=3):
    return 1 - (1 - clamp(x)) ** p

def back(x, s=1.7):
    x = clamp(x) - 1; return x * x * ((s + 1) * x + s) + 1

def seg(t, a, b, ease=smooth):
    return ease((t - a) / (b - a))

def track(t, keys, ease=smooth):
    """keys: [(time, value)], values are tuples or floats; eased between neighbours."""
    if t <= keys[0][0]: return keys[0][1]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            k = ease((t - t0) / (t1 - t0))
            if isinstance(v0, tuple): return tuple(a + (b - a) * k for a, b in zip(v0, v1))
            return v0 + (v1 - v0) * k
    return keys[-1][1]

def fall_curve(push=2.2, gravity=26.0, bounce=0.22):
    """Tilt over time of a standing tile tipped over its far bottom edge. Integrated, with a small rebound."""
    ang, vel, dt, res = 0.0, push, 1 / 600, []
    for _ in range(600):
        res.append(ang)
        vel += gravity * (math.sin(ang) + 0.06) * dt
        ang += vel * dt
        if ang >= math.pi / 2:
            ang = math.pi / 2
            vel = -vel * bounce if abs(vel) > 0.8 else 0.0
    return res

FALL = fall_curve()
FALL_FAST = fall_curve(push=11.0, gravity=60.0, bounce=0.12)

def fallen(curve, dt):
    if dt <= 0: return 0.0
    i = int(dt * 600)
    return curve[i] if i < len(curve) else math.pi / 2

def tipped(x, ang, yaw=0.0, lift=0.0, z=HAND_Z):
    """Pose of a tile standing at x, tipped by `ang` away from the player."""
    c, s = math.cos(ang), math.sin(ang)
    # centre relative to the far bottom edge
    y = H / 2 * c + D / 2 * s
    dz = D / 2 * c - H / 2 * s
    q = Quaternion((0, 1, 0), yaw) @ Quaternion((1, 0, 0), -ang)
    return Vector((x, y + lift, z - D / 2 + dz)), q

def slot(i):  # 1..13, centred
    return (i - (N + 1) / 2) * GAP

END = slot(N) + GAP
random.seed(7)
JIT = [random.uniform(-1, 1) for _ in range(15)]
ID = Quaternion()


# Each clip returns: tiles[14] (pos, quat), right hand, left hand (pos, (pitch, yaw, roll) deg),
# root (x, z, yaw deg, lean deg), head (pitch, yaw, roll deg), waist (pitch, yaw, roll deg)

def domino(t):
    # 0.55 pick up, 1.95 set down at the end of the row, 3.05 the row starts to go, 3.95 last tile.
    pos = track(t, [(0, (10.2, 0.4, 9.4)), (0.45, (10.2, 0.4, 9.4)), (0.85, (9.2, 2.3, 10.2)), (1.35, (8.6, 2.0, 10.9)),
                    (1.75, (END + 0.5, 1.15, HAND_Z)), (1.95, (END, H / 2, HAND_Z))])
    spin = seg(t, 0.55, 1.7, lambda x: out(x, 2))
    q = (Quaternion((1, 0, 0), math.pi / 2 * (1 - seg(t, 0.5, 1.0))) @ Quaternion((0, 0, 1), -4 * math.pi * spin)
         @ Quaternion((0, 1, 0), 2 * math.pi * spin))
    win = (Vector(pos), q)
    nudge = 0.10 * math.sin(clamp((t - 1.95) / 0.16) * math.pi)
    start, step = 3.05, 0.9 / 13
    tiles = []
    for i in range(1, N + 1):
        order = N - i + 1
        x = slot(i) - nudge * (i / N)
        t0 = start + order * step
        a = fallen(FALL, t - t0)
        k = a / (math.pi / 2)
        p, r = tipped(x + 0.06 * JIT[i] * k, a, yaw=0.05 * JIT[i] * k)
        p.z += 0.10 * JIT[i + 1] * k
        settle = seg(t, 4.5, 5.0)  # squared up again so the hand is easy to read
        tiles.append((p.lerp(tipped(slot(i), a)[0], settle), r.slerp(tipped(slot(i), a)[1], settle)))
    if t > 1.95:
        a = fallen(FALL, t - start)
        win = tipped(END, a)
    tiles.append(win)
    sweep = seg(t, 3.0, 3.95, lambda x: x)
    # Right hand carries the tile, plants on the edge, then trails the falling row.
    if t < 1.95:
        rh = (win[0] + Vector((0.35, 0.55, 0.55)), (-35, 10, 0))
        if t < 0.45:
            k = seg(t, 0, 0.45)
            rh = (Vector((5.5, 2.0, 13.4)).lerp(Vector((10.55, 0.95, 9.95)), k), (-35, 10, 0))
    else:
        rh = (Vector(track(t, [(1.95, (END + 0.35, 1.22, HAND_Z + 0.55)), (2.35, (END + 2.0, 0.5, 13.3)), (2.95, (END + 2.0, 0.5, 13.3)),
                               (3.1, (END + 1.2, 2.2, 13.0)), (3.9, (-3.5, 2.6, 13.0)), (4.4, (-9.0, 1.4, 17.2)), (4.9, (-6.4, 0.4, 20.6)), (5.6, (-6.4, 0.2, 20.6))])), (-40, 20, 0))
    lh = (Vector(track(t, [(0, (-6.6, 0.6, 13.4)), (2.1, (-6.6, 0.6, 13.4)), (2.7, (-5.0, -1.0, 15.0)), (3.9, (-8.0, 0.8, 16.0)), (4.4, (-3.0, 0.6, 17.4)), (4.9, (-5.6, 0.6, 14.9)), (5.6, (-5.6, 0.6, 14.9))])), (-30, -15, 0))
    root = track(t, [(0, (0.6, 17.2, 0, 14)), (0.5, (1.6, 16.9, -8, 20)), (1.5, (1.0, 17.0, -4, 14)), (2.1, (1.0, 16.8, 0, 12)), (2.55, (3.6, 16.2, 64, -4)), (2.85, (5.4, 16.7, 58, -10)),
                     (3.05, (4.6, 14.7, 84, 9)), (3.95, (-4.6, 14.9, 104, 5)), (4.4, (-6.0, 17.2, 180, 0)), (4.9, (-6.6, 17.8, 262, 0)), (5.6, (-6.6, 17.8, 268, -2))])
    head = track(t, [(0, (18, 0, 0)), (1.0, (24, -22, 0)), (2.0, (22, -24, 0)), (2.55, (10, -30, 0)), (2.85, (6, -48, 6)), (3.05, (28, -44, -6)), (3.95, (10, -30, 0)),
                     (4.4, (0, 0, 0)), (4.95, (4, 62, -4)), (5.6, (2, 68, -8))])
    waist = track(t, [(0, (6, 0, 0)), (2.55, (2, -10, 0)), (2.85, (0, -20, 10)), (3.05, (6, -6, -14)), (3.4, (4, -10, -6)), (3.95, (4, -6, -4)), (4.4, (0, 0, 0)), (4.95, (0, 16, 0)), (5.6, (0, 18, 0))])
    return tiles, rh, lh, root, head, waist


def slam(t):
    # 0.4 pick up across the table, 1.75 snap into the row, 2.62 press, 2.80 everything is open.
    pos = track(t, [(0, (3.4, 1.1, 8.6)), (0.35, (3.4, 1.1, 8.6)), (0.62, (5.6, 2.6, 8.9)), (0.95, (END + 0.9, 1.9, 10.9)),
                    (1.45, (END + 0.9, 1.5, 11.6)), (1.62, (END + 0.8, H / 2, HAND_Z)), (1.75, (END, H / 2, HAND_Z))])
    rub = seg(t, 0.95, 1.5)
    q = (Quaternion((1, 0, 0), math.pi / 2 * (1 - seg(t, 0.35, 0.8))) @ Quaternion((0, 1, 0), 2 * math.pi * rub)
         @ Quaternion((1, 0, 0), -0.5 * math.sin(math.pi * rub)))
    snap = 0.14 * math.sin(clamp((t - 1.75) / 0.18) * math.pi)
    tiles = []
    for i in range(1, N + 2):
        t0 = 2.62 + 0.035 * abs(JIT[i])
        a = -0.11 * math.sin(clamp((t - 2.36) / 0.26) * math.pi) if t < 2.62 else fallen(FALL_FAST, t - t0)
        x = slot(i) - snap * (i / N) if i <= N else END - snap
        # The whole row hops when it is slammed.
        hop = 0.42 * math.sin(clamp((t - 2.82 - 0.012 * abs(i - 7)) / 0.2) * math.pi)
        if a < 0:
            p, r = tipped(x, a); p.y = H / 2 * math.cos(a) + 0.02
        else:
            p, r = tipped(x, a, lift=max(0, hop))
        tiles.append((p, r))
    if t <= 1.75:
        tiles[13] = (Vector(pos), q)
    if t < 1.8:
        rh = (tiles[13][0] + Vector((0.4, 0.5, 0.6)), (-35, 8, 0))
        if t < 0.35:
            rh = (Vector((6.0, 1.6, 13.4)).lerp(Vector((3.8, 1.6, 9.2)), seg(t, 0, 0.35)), (-35, 8, 0))
    else:
        rh = (Vector(track(t, [(1.8, (END + 0.4, 1.2, HAND_Z + 0.6)), (2.2, (4.6, 2.6, 13.0)), (2.40, (4.4, 1.75, 12.6)), (2.60, (4.4, 2.0, 12.9)),
                               (2.80, (4.4, 1.05, 11.2)), (3.10, (4.4, 1.05, 11.2)), (3.6, (7.0, 0.9, 13.4)), (4.4, (7.4, 0.6, 14.0))])), (-70, 0, 0))
    lh = (Vector(track(t, [(0, (-6.4, 0.6, 13.4)), (1.8, (-6.4, 0.6, 13.4)), (2.2, (-4.6, 2.6, 13.0)), (2.40, (-4.4, 1.75, 12.6)), (2.60, (-4.4, 2.0, 12.9)),
                           (2.80, (-4.4, 1.05, 11.2)), (3.10, (-4.4, 1.05, 11.2)), (3.6, (-6.4, 0.9, 13.4)), (4.4, (-6.8, 0.6, 14.0))])), (-70, 0, 0))
    root = track(t, [(0, (0, 17.4, 0, 10)), (0.4, (0.4, 16.6, 0, 24)), (1.0, (0.4, 17.2, -4, 14)), (2.2, (0, 17.0, 0, 10)), (2.58, (0, 17.2, 0, 4)),
                     (2.80, (0, 16.4, 0, 26)), (3.2, (0, 16.7, 0, 20)), (3.8, (0, 17.4, 0, 6)), (4.4, (0, 17.4, 0, 5))])
    head = track(t, [(0, (16, 0, 0)), (0.4, (12, 8, 0)), (1.1, (24, -26, 0)), (1.75, (22, -26, 0)), (2.3, (20, 0, 0)), (2.8, (16, 0, 0)), (3.2, (-12, 0, 0)),
                     (3.6, (-6, 8, 16)), (4.4, (-6, 10, 20))])
    waist = track(t, [(0, (4, 0, 0)), (0.4, (8, 14, 0)), (1.1, (4, -8, 0)), (2.3, (2, 0, 0)), (2.8, (12, 0, 0)), (3.6, (2, 0, -6)), (4.4, (2, 0, -8))])
    return tiles, rh, lh, root, head, waist


def zigzag(t):
    # Row turns to a sawtooth, 1.45 stab the middle, 2.5-3.1 squeeze from both ends, 3.72 roll open.
    ZIG, SPREAD = 1.2, 1.42
    pos = track(t, [(0, (10.6, 0.7, 10.6)), (0.4, (10.6, 0.7, 10.6)), (0.8, (4.6, 3.0, 11.8)), (1.15, (0.5, 3.6, 12.0)), (1.30, (0.0, 3.8, 12.1)), (1.45, (0.0, 1.0, HAND_Z)),
                    (1.75, (0.0, 1.05, HAND_Z)), (1.95, (2.0, 3.0, 12.3)), (2.35, (8 * SPREAD - 0.2, 1.2, HAND_Z)), (2.5, (7 * SPREAD + 0.35, H / 2, HAND_Z))])
    tw = seg(t, 0.45, 1.3, lambda x: out(x, 2))
    q = Quaternion((0, 1, 0), 4 * math.pi * tw) @ Quaternion((1, 0, 0), math.pi / 2 * (1 - seg(t, 0.4, 0.8)))
    q = q @ Quaternion((0, 0, 1), 2 * math.pi * seg(t, 1.8, 2.35))
    # Hands close in; tiles only move once pushed, so the row collects from both ends.
    close = seg(t, 2.6, 3.12, lambda x: x * x * (2.2 - 1.2 * x))
    left_wall = -(6 * SPREAD + 0.5) + close * ((6 * SPREAD + 0.5) - 7.0 * GAP)
    right_wall = (7 * SPREAD + 0.85) + close * (7.0 * GAP - (7 * SPREAD + 0.85))
    xs = []
    for i in range(1, N + 1):
        c = i - 7
        ripple = seg(t, 1.45 + abs(c) * 0.035, 1.62 + abs(c) * 0.035, back)
        x = slot(i) + (c * ZIG - slot(i)) * seg(t, 0.05 + i * 0.018, 0.30 + i * 0.018) + c * (SPREAD - ZIG) * ripple + (0.28 * (1 if c >= 0 else -1) * ripple if c else 0.28 * ripple)
        xs.append(x)
    xs.append(7 * SPREAD + 0.35)
    # The finished row has 14 tiles, centred, then slides so that the hand sits in its usual slots.
    if t >= 2.5:
        for k in range(14):
            lo = left_wall + 0.5 + k * GAP
            hi = right_wall - 0.5 - (13 - k) * GAP
            xs[k] = max(lo, min(hi, xs[k])) if lo <= hi else (lo + hi) / 2
        final = seg(t, 3.12, 3.4)
        for k in range(14):
            xs[k] += (slot(k + 1) - xs[k]) * final
    tiles = []
    for i in range(1, N + 2):
        c = abs(i - 7)
        yaw = 0.0
        if i <= N:
            yaw = math.radians(45) * seg(t, 0.05 + i * 0.018, 0.30 + i * 0.018, back) * (1 - seg(t, 1.45 + c * 0.035, 1.62 + c * 0.035, back))
        a = fallen(FALL_FAST, t - (3.60 + 0.012 * c))
        hop = 0.3 * max(0, math.sin(clamp((t - 3.80 - 0.012 * c) / 0.18) * math.pi))
        shock = 0.16 * max(0, math.sin(clamp((t - 3.12 - 0.01 * c) / 0.14) * math.pi)) if a == 0 else 0
        stab = 0.22 * max(0, math.sin(clamp((t - 1.45 - 0.035 * c) / 0.16) * math.pi)) if i <= N else 0
        tiles.append(tipped(xs[i - 1], a, yaw=yaw, lift=hop + shock + stab))
    if t < 2.5:
        tiles[13] = (Vector(pos), q)
    lw, rw = min(x for x in xs) - 0.75, xs[13] + 0.75
    if t < 0.4:
        rh = (Vector((6.4, 1.2, 13.4)).lerp(Vector((10.9, 1.2, 11.2)), seg(t, 0, 0.4)), (-35, 0, 0))
    elif t < 2.55:
        rh = (tiles[13][0] + Vector((0.3, 0.85, 0.45)), (-45, 0, 0))
    elif t < 3.3:
        rh = (Vector((rw, 0.8, HAND_Z + 0.2)), (-30, 35, 0))
    else:
        rh = (Vector(track(t, [(3.3, (rw, 0.8, HAND_Z + 0.2)), (3.5, (4.6, 2.0, 12.7)), (3.62, (4.6, 1.85, 12.7)), (3.80, (4.6, 1.05, 11.0)), (4.2, (4.8, 1.05, 11.2)), (4.7, (3.0, 0.9, 13.8)), (5.4, (2.2, 0.8, 14.0))])), (-70, 0, 0))
    if t < 2.55:
        lh = (Vector(track(t, [(0, (-6.4, 0.6, 13.4)), (1.9, (-6.4, 0.6, 13.6)), (2.2, (-10.0, 1.6, 13.0)), (2.55, (lw, 0.8, HAND_Z + 0.2))])), (-30, -35, 0))
    elif t < 3.3:
        lh = (Vector((lw, 0.8, HAND_Z + 0.2)), (-30, -35, 0))
    else:
        lh = (Vector(track(t, [(3.3, (lw, 0.8, HAND_Z + 0.2)), (3.5, (-4.6, 2.0, 12.7)), (3.62, (-4.6, 1.85, 12.7)), (3.80, (-4.6, 1.05, 11.0)), (4.2, (-4.8, 1.05, 11.2)), (4.7, (-3.0, 0.9, 13.8)), (5.4, (-2.2, 0.8, 14.0))])), (-70, 0, 0))
    root = track(t, [(0, (0, 17.2, 0, 10)), (0.4, (1.2, 17.0, -6, 16)), (1.25, (0, 17.3, 0, 6)), (1.45, (0, 16.5, 0, 22)), (1.9, (0, 16.9, 0, 14)), (2.6, (0, 16.5, 0, 16)),
                     (3.12, (0, 16.4, 0, 18)), (3.5, (0, 16.9, 0, 10)), (3.80, (0, 16.2, 0, 26)), (4.2, (0, 16.5, 0, 20)), (4.8, (0, 17.4, 0, 4)), (5.4, (0, 17.4, 0, 3))])
    head = track(t, [(0, (18, 0, 0)), (0.5, (20, -24, 0)), (1.2, (6, -4, 0)), (1.45, (26, 0, 0)), (2.3, (22, -16, 0)), (3.1, (24, 0, 0)), (3.8, (20, 0, 0)), (4.5, (14, 0, 0)), (4.9, (-10, 0, 0)), (5.4, (-8, 0, 5))])
    waist = track(t, [(0, (4, 0, 0)), (0.5, (4, -12, 0)), (1.25, (0, 0, 0)), (1.45, (10, 0, 0)), (2.6, (6, 0, 0)), (3.8, (12, 0, 0)), (4.8, (0, 0, 0)), (5.4, (0, 0, 0))])
    return tiles, rh, lh, root, head, waist


# ---------- the four from the second reference clip ----------
def about(axis, a):
    return Quaternion({"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis], a)

def leant(x, rho, lift=0.0, z=HAND_Z):
    """A tile balanced on one corner, leaning sideways by rho; positive leans to the left."""
    a = abs(rho)
    return Vector((x, W / 2 * math.sin(a) + H / 2 * math.cos(a) + lift, z)), about("z", rho)

def placed(x, z, ang, yaw, lift=0.0):
    """Like tipped(), for a row that does not run along X."""
    p, _ = tipped(0, ang, z=0)
    off = about("y", yaw) @ Vector((0, 0, p.z))
    return Vector((x + off.x, p.y + lift, z + off.z)), about("y", yaw) @ about("x", -ang)

def bump(t, a, d):
    return max(0.0, math.sin(clamp((t - a) / d) * math.pi))

def squeeze(xs, lw, rw):
    """Pushes a row together between two walls; a tile only moves once something touches it."""
    n = len(xs)
    res = []
    for k, x in enumerate(xs):
        lo, hi = lw + 0.5 + k * GAP, rw - 0.5 - (n - 1 - k) * GAP
        res.append(max(lo, min(hi, x)) if lo <= hi else (lo + hi) / 2)
    return res

def push(x):
    x = clamp(x); return x * x * (2.2 - 1.2 * x)

def mix(a, b, k):
    return a[0].lerp(b[0], k), a[1].slerp(b[1], k)

FLAT = math.pi / 2
LEAN = math.radians(40)
STEP = 1 / math.cos(LEAN)
UP = 1.42
CARRY = Vector((0.3, 0.8, 0.5))
FALL_SWEEP = fall_curve(push=6.0, gravity=44.0, bounce=0.16)


def showman(t):
    # 0.4 pick up, 1.5 tap the middle, 2.2-2.65 toss to the left hand, 3.02 set down, 3.75 squeezed,
    # 4.34 open, 4.85-5.5 the winning tile somersaults over the row to its place.
    TAP, TOSS, CATCH, DOWN, SHUT, OPEN, LEAP, LAND = 1.5, 2.2, 2.65, 3.02, 3.75, 4.15, 4.85, 5.5
    first, wide = slot(1) - GAP, -(6 * UP + 0.3) - 1.6
    pos = Vector(track(t, [(0, (3.2, 0.4, 8.8)), (0.4, (3.2, 0.4, 8.8)), (0.85, (2.2, 3.0, 10.6)), (1.2, (0, 3.9, HAND_Z)), (1.40, (0, 3.7, HAND_Z)), (TAP, (0, H * 1.5, HAND_Z)),
                           (1.95, (0, H * 1.5, HAND_Z)), (TOSS, (1.4, 3.6, 13.0)), (CATCH, (-2.5, 3.6, 13.0)), (2.92, (wide - 0.2, 1.3, HAND_Z)), (DOWN, (wide, H / 2, HAND_Z))]))
    fly = clamp((t - TOSS) / (CATCH - TOSS))
    if 0 < fly < 1:
        pos = Vector((1.4 - 3.9 * fly, 3.6 + 9.6 * fly * (1 - fly), 13.0))
    q = about("x", FLAT * (1 - seg(t, 0.4, 0.8))) @ about("y", 4 * math.pi * seg(t, 0.5, 1.25, lambda x: out(x, 2)))
    q = q @ about("z", 4 * math.pi * fly) @ about("x", 2 * math.pi * fly)
    xs, rows = [], []
    for i in range(1, N + 1):
        c = i - 7; side = (c > 0) - (c < 0)
        lean = seg(t, 0.04 + abs(c) * 0.03, 0.26 + abs(c) * 0.03, back)
        rise = seg(t, TAP + 0.02 + abs(c) * 0.05, TAP + 0.24 + abs(c) * 0.05, back)
        x = slot(i) + (c * STEP - slot(i)) * lean
        xs.append(x + (c * UP + 0.3 * side - x) * rise)
        rows.append((side * LEAN * lean * (1 - rise), 0.26 * bump(t, TAP + 0.04 + abs(c) * 0.05, 0.2)))
    order = [wide] + xs
    close = seg(t, 3.2, SHUT, push)
    lw = (wide - 0.5) + close * (first - 0.5 - (wide - 0.5)); rw = (6 * UP + 0.8) + close * (slot(N) + 0.5 - (6 * UP + 0.8))
    if t >= DOWN: order = squeeze(order, lw, rw)
    def lying(k, x):
        a = -0.12 * bump(t, OPEN - 0.24, 0.24) if t < OPEN else fallen(FALL_FAST, t - OPEN - 0.01 * abs(k - 6.5))
        hop = 0.34 * bump(t, OPEN + 0.2 + 0.012 * abs(k - 6.5), 0.18) + 0.22 * bump(t, LAND + 0.018 * (13 - k), 0.16)
        shock = 0.16 * bump(t, SHUT + 0.01 * abs(k - 6.5), 0.14)
        p, r = tipped(x, a, lift=max(hop, shock))
        if a < 0: p.y = H / 2 * math.cos(a) + 0.02
        return p, r
    tiles = []
    for i in range(1, N + 1):
        if t < DOWN:
            p, r = leant(xs[i - 1], *rows[i - 1])
        else:
            p, r = lying(i, order[i])
        tiles.append((p, r))
    if t < DOWN: win = (pos, q)
    else:
        win = lying(0, order[0])
        k = clamp((t - LEAP) / (LAND - LEAP))
        if k > 0:
            a = tipped(first, FLAT); b = tipped(END, FLAT)
            win = (a[0].lerp(b[0], k) + Vector((0, 11.5 * k * (1 - k), -1.6 * math.sin(math.pi * k))), about("z", -4 * math.pi * k) @ about("x", -FLAT + 2 * math.pi * k))
            if k >= 1: win = b
    tiles.append(win)
    fling = [(OPEN - 0.02, 0), (OPEN + 0.12, 1)]
    if t < 0.4: rh = (Vector((6.4, 1.2, 13.4)).lerp(Vector((3.6, 1.2, 9.4)), seg(t, 0, 0.36)), (-40, 0, 0))
    elif t < TOSS: rh = (pos + CARRY, (-40, 0, 0))
    else: rh = (Vector(track(t, [(TOSS, tuple(Vector((1.4, 3.6, 13.0)) + CARRY)), (2.4, (3.2, 5.2, 12.8)), (3.0, (rw + 0.45, 0.85, HAND_Z + 0.2))])), (-30, 30, 0))
    if t < CATCH: lh = (Vector(track(t, [(0, (-6.4, 0.6, 13.4)), (1.9, (-6.4, 0.6, 13.4)), (2.4, (-2.9, 3.4, 13.6)), (CATCH, (-2.8, 3.5, 13.5))])), (track(t, [(1.9, -30.0), (2.4, 25.0)]), -10, 0))
    elif t < DOWN: lh = (pos + Vector((-0.4, 0.6, 0.5)), (-35, -10, 0))
    else: lh = (Vector((lw - 0.4, 0.85, HAND_Z + 0.2)), (-30, -30, 0))
    if t >= 3.0: rh = (Vector((rw + 0.4, 0.85, HAND_Z + 0.2)), (-30, 30, 0))
    if t >= OPEN:
        for s, h in ((1, "r"), (-1, "l")):
            x0 = (rw + 0.4) if s > 0 else (lw - 0.4)
            p = Vector(track(t, [(OPEN, (x0, 0.85, HAND_Z + 0.2)), (OPEN + 0.14, (x0 - 0.8 * s, 0.7, 10.9)), (OPEN + 0.5, (8.4 * s, 6.4, 12.6)), (LEAP - 0.1, (8.0 * s, 6.0, 12.8)), (LAND, (8.8 * s, 3.4, 12.6)), (LAND + 0.5, (9.4 * s, 3.8, 13.0)), (6.6, (9.4 * s, 4.0, 13.2))]))
            r = (track(t, [(OPEN + 0.1, -30.0), (OPEN + 0.5, 50.0), (LAND, 10.0), (LAND + 0.4, 20.0)]), -30 * s, 0)
            if s > 0: rh = (p, r)
            else: lh = (p, r)
    root = track(t, [(0, (0.4, 16.8, 0, 18)), (0.4, (0.6, 16.4, 0, 24)), (1.2, (0, 17.2, 0, 8)), (TAP, (0, 16.6, 0, 20)), (TOSS, (0, 17.2, 0, 6)), (DOWN, (-1.0, 16.8, 0, 14)), (SHUT, (0, 16.5, 0, 17)),
                     (OPEN + 0.18, (0, 16.2, 0, 24)), (LEAP, (0, 17.3, 0, -2)), (LAND, (0, 17.4, 0, -4)), (6.6, (0, 17.4, 0, -6))])
    head = track(t, [(0, (18, 0, 0)), (0.4, (22, -10, 0)), (1.2, (4, 0, 0)), (TAP, (26, 0, 0)), (TOSS, (6, -8, 0)), (2.42, (-16, 0, 0)), (CATCH, (4, 14, 0)), (DOWN, (20, 34, 0)), (SHUT, (22, 0, 0)), (OPEN + 0.2, (18, 0, 0)), (LEAP, (-8, 22, 0)),
                     (5.18, (-20, 0, 0)), (LAND, (2, -26, 0)), (6.0, (-8, 0, 0)), (6.6, (-10, 0, 6))])
    waist = track(t, [(0, (4, 0, 0)), (TAP, (8, 0, 0)), (TOSS, (0, -8, 0)), (CATCH, (0, 8, 0)), (DOWN, (4, 14, 0)), (SHUT, (6, 0, 0)), (LEAP, (-4, 0, 0)), (6.6, (-6, 0, 0))])
    return tiles, rh, lh, root, head, waist


def wild(t):
    # 0.1-0.65 the row parts into two wings, 1.75 snap, 2.2 and 2.55 clap, two spirit hands come in at 2.85,
    # meet over the gap and sweep apart at 3.75; the wings fall under them. 5.7 the wings close into a row.
    TH, X0, Z0, SNAP, SWEEP, SHUT = math.radians(15), 1.15, 10.2, 1.75, 3.75, 5.7
    def wing(i):
        side, d = (-1, 7 - i) if i <= 7 else (1, i - 8)
        s = 0.5 + d * GAP
        return side, d, side * (X0 + s * math.cos(TH)), Z0 + s * math.sin(TH), -side * TH
    part = seg(t, 0.1, 0.65)
    merge_ = seg(t, 5.1, SHUT)
    tiles = []
    for i in range(1, N + 2):
        side, d, x, z, yaw = wing(i)
        dt = t - SWEEP - 0.08 - d * 0.05
        a = fallen(FALL_FAST, dt)
        hop = 0.3 * bump(t, SWEEP + 0.27 + d * 0.05, 0.18)
        shock = 0.13 * bump(t, SNAP + (0.02 * (6 - d) if side > 0 else 9), 0.14)
        sx = slot(i) if i <= N else END
        flat = tipped(sx, FLAT); wide = placed(x, z, a, yaw, max(hop, shock))
        if part < 1 and i <= N: wide = mix(tipped(sx, 0), wide, part)
        tiles.append(mix(wide, flat, merge_))
    _, _, wx, wz, wyaw = wing(N + 1)
    if t < SNAP:
        pos = Vector(track(t, [(0, (10.4, 0.4, 8.0)), (0.6, (10.4, 0.4, 8.0)), (1.0, (9.8, 3.4, 10.4)), (1.4, (9.2, 3.3, 11.2)), (1.63, (wx + 0.9, H / 2 + 0.05, wz + 0.25)), (SNAP, (wx, H / 2, wz))]))
        show = seg(t, 0.75, 1.45, lambda x: out(x, 2))
        q = about("x", FLAT * (1 - seg(t, 0.6, 0.95))) @ about("y", 4 * math.pi * show + wyaw * seg(t, 1.4, 1.63)) @ about("z", 2 * math.pi * show)
        tiles[13] = (pos, q)
    # The winner's own hands
    if t < 0.62:
        k = seg(t, 0.08, 0.62); go = seg(t, 0, 0.1)
        rh = (Vector((5.5, 1.2, 13.4)).lerp(Vector((0.6 + 8.4 * k, 1.1, 12.4)), go), (-20, 60, 0))
        lh = (Vector((-5.5, 1.2, 13.4)).lerp(Vector((-0.6 - 7.4 * k, 1.1, 12.4)), go), (-20, -60, 0))
    else:
        rh = (tiles[13][0] + Vector((0.35, 0.75, 0.5)), (-35, 5, 0))
        lh = (Vector(track(t, [(0.62, (-8.0, 1.1, 12.4)), (1.1, (-6.0, 0.7, 13.6)), (1.8, (-6.0, 0.7, 13.6))])), (-25, -20, 0))
        if t >= 1.85:
            clap = [(1.85, 2.4), (2.05, 2.6), (2.2, 0.32), (2.38, 1.9), (2.55, 0.32), (2.75, 0.9)]
            gap = track(t, clap); y = track(t, [(1.85, 2.4), (2.1, 3.7), (2.6, 3.7)])
            k = seg(t, 2.65, 3.15)
            rh = (Vector((gap, y, 13.9)).lerp(Vector((4.6, 1.2, 13.4)), k), (55 - 75 * k, 12, 0))
            lh = (Vector((-gap, y, 13.9)).lerp(Vector((-4.6, 3.9, 13.6)), k), (55 + 20 * k, -12, 0))
            if t < 2.05:
                j = seg(t, 1.8, 2.05)
                rh = (Vector((wx + 0.35, H / 2 + 0.75, wz + 0.5)).lerp(rh[0], j), rh[1]); lh = (Vector((-6.0, 0.7, 13.6)).lerp(lh[0], j), lh[1])
    # Spirit hands: palms up from both sides, meet, then sweep out and turn over
    guests = []
    for s in (1, -1):
        p = Vector(track(t, [(2.8, (17.5, 4.6, 7.4)), (3.35, (3.1, 2.25, 8.9)), (SWEEP - 0.04, (2.75, 2.1, 9.0)), (SWEEP + 0.42, (11.5, 1.9, 10.4)), (SWEEP + 0.95, (18.0, 5.5, 8.6))]))
        turn = seg(t, SWEEP, SWEEP + 0.35)
        q = about("y", s * FLAT) @ about("x", -0.22 + 0.3 * turn) @ about("z", s * (0.25 - 1.0 * turn))
        guests.append((Vector((p.x * s, p.y, p.z)), q))
    root = track(t, [(0, (0, 17.0, 0, 12)), (0.6, (0, 16.5, 0, 18)), (1.0, (1.2, 17.0, -6, 12)), (SNAP, (1.4, 16.6, -8, 18)), (2.2, (0, 17.3, 0, 4)), (3.2, (0, 17.6, 0, -4)), (SWEEP, (0, 17.6, 0, -5)), (4.1, (0, 17.4, 0, 2)), (5.2, (0, 17.5, 0, -3)), (6.3, (0, 17.5, 0, -5))])
    head = track(t, [(0, (20, 0, 0)), (0.6, (22, 0, 0)), (1.0, (10, -24, 0)), (SNAP, (22, -28, 0)), (2.2, (2, 0, 0)), (2.55, (0, 0, 8)), (3.2, (8, 6, 10)), (SWEEP, (10, 0, 8)), (4.2, (16, 0, 0)), (5.2, (-4, 8, 12)), (6.3, (-6, 10, 14))])
    waist = track(t, [(0, (4, 0, 0)), (SNAP, (6, -10, 0)), (2.2, (0, 0, 0)), (3.2, (-3, 4, 0)), (4.2, (0, 0, 0)), (6.3, (-4, 6, 0))])
    return tiles, rh, lh, root, head, waist, guests


def ace(t):
    # 0.45 pick up, 1.75 touch the far left end, 2.0-2.85 drag it along the row, 3.72 slam, 4.2 slide shut.
    TAP, GO, DONE, SLAM, SHUT = 1.75, 2.0, 2.85, 3.72, 4.2
    xa, xb = slot(1) - 1.0, slot(N) + 1.3
    def sweep(u): return xa + (xb - xa) * (0.35 * u + 0.65 * smooth(u))
    def reach(x):
        lo, hi = 0.0, 1.0
        for _ in range(24):
            m = (lo + hi) / 2
            if sweep(m) < x: lo = m
            else: hi = m
        return GO + (DONE - GO) * lo
    pos = Vector(track(t, [(0, (10.6, 0.4, 9.6)), (0.45, (10.6, 0.4, 9.6)), (0.85, (6.4, 3.7, 11.0)), (1.22, (5.4, 3.6, 11.4)), (1.58, (xa - 0.8, 2.3, 11.9)), (TAP, (xa, 1.35, HAND_Z)), (GO, (xa, 1.35, HAND_Z))]))
    tilt = -0.42 * seg(t, 1.5, TAP)
    q = about("x", FLAT * (1 - seg(t, 0.45, 0.8))) @ about("y", 6 * math.pi * seg(t, 0.5, 1.4, lambda x: out(x, 2))) @ about("z", tilt)
    if t >= GO:
        pos = Vector((sweep(clamp((t - GO) / (DONE - GO))), 1.35 + 0.12 * math.sin((t - GO) * 40) * (t < DONE), HAND_Z))
    if t >= DONE:
        flat = tipped(END + 1.0, FLAT)[0]
        pos = Vector(track(t, [(DONE, (xb, 1.35, HAND_Z)), (3.2, (9.6, 5.4, 11.7)), (3.56, (9.0, 5.9, 11.6)), (SLAM, tuple(flat))], ease=lambda x: smooth(x) if t < 3.56 else x * x))
        turn = seg(t, DONE, 3.6)
        q = about("z", -0.42 * (1 - turn)) @ about("y", 4 * math.pi * turn) @ about("x", -FLAT * seg(t, 3.3, 3.66))
    tiles = []
    for i in range(1, N + 1):
        a = fallen(FALL_SWEEP, t - reach(slot(i) - 0.35))
        push = 0.10 * bump(t, reach(slot(i)), 0.2)
        hop = 0.36 * bump(t, SLAM + 0.02 + 0.022 * (N - i), 0.2) + 0.1 * bump(t, SHUT + 0.012 * (N - i), 0.12)
        tiles.append(tipped(slot(i) + push, a, lift=hop))
    if t < SLAM: win = (pos, q)
    else: win = tipped(END + 1.0 * (1 - seg(t, 3.98, SHUT, lambda x: clamp(x) ** 2)), FLAT, lift=0.0)
    tiles.append(win)
    if t < 0.45: rh = (Vector((6.4, 1.2, 13.4)).lerp(Vector((10.9, 1.2, 10.2)), seg(t, 0, 0.4)), (-38, 0, 0))
    elif t < SHUT: rh = (win[0] + CARRY + Vector((0, 0.1 * (t > SLAM), 0)), (-45 if t < 3.4 else -65, 0 if t < 1.3 or t > 2.9 else 18, 0))
    else: rh = (Vector(track(t, [(SHUT, tuple(win[0] + CARRY)), (4.5, (9.4, 3.6, 12.6)), (4.85, (7.2, 1.0, 13.8)), (5.4, (7.2, 0.9, 13.8))])), (track(t, [(SHUT, -65.0), (4.5, 30.0), (4.85, -20.0)]), 0, 0))
    lh = (Vector(track(t, [(0, (-6.8, 0.7, 14.2)), (4.4, (-6.8, 0.7, 14.2)), (5.0, (-7.2, 1.0, 14.0)), (5.4, (-7.2, 1.0, 14.0))])), (-15, -20, 0))
    root = track(t, [(0, (1.0, 16.8, 0, 14)), (0.45, (2.2, 16.4, -8, 20)), (1.1, (0.8, 17.3, 0, 4)), (TAP, (-2.4, 16.5, 12, 18)), (GO, (-2.4, 16.5, 12, 18)), (DONE, (2.2, 16.6, -10, 14)), (3.5, (1.8, 17.2, -8, 0)), (SLAM, (1.8, 16.2, -6, 25)), (SHUT, (1.4, 16.5, -4, 18)), (4.9, (0, 17.5, 0, -4)), (5.4, (0, 17.5, 0, -6))])
    head = track(t, [(0, (18, -20, 0)), (0.45, (22, -26, 0)), (1.1, (4, -12, 0)), (TAP, (24, 28, 0)), (GO, (24, 28, 0)), (DONE, (20, -28, 0)), (3.5, (-14, -20, 0)), (SLAM, (22, -22, 0)), (SHUT, (18, -24, 0)), (4.7, (-8, 0, 0)), (5.0, (6, 0, 0)), (5.4, (-6, 0, 0))])
    waist = track(t, [(0, (4, -6, 0)), (TAP, (6, 22, 0)), (GO, (6, 22, 0)), (DONE, (4, -14, 0)), (3.5, (-4, -8, 0)), (SLAM, (12, -6, 0)), (4.9, (-2, 0, 0)), (5.4, (-3, 0, 0))])
    return tiles, rh, lh, root, head, waist


def queen(t):
    # 1.6 tap the right end and the wave runs left, 2.55 set down, 3.75 squeezed, 4.42 open, 5.6 the crown lands.
    TAP, DOWN, SHUT, OPEN = 1.6, 2.55, 3.75, 4.22
    right = 6 * STEP
    xs, rows = [], []
    for i in range(1, N + 1):
        d = N - i
        lean = seg(t, 0.05 + d * 0.03, 0.28 + d * 0.03, back)
        rise = seg(t, TAP + 0.03 + d * 0.052, TAP + 0.27 + d * 0.052, back)
        x = slot(i) + ((i - 7) * STEP - slot(i)) * lean
        up = right - (0.35 + d * UP if d else 0)
        xs.append(x + (up - x) * rise)
        rows.append((0.0 if d == 0 else -LEAN * lean * (1 - rise), 0.3 * bump(t, TAP + 0.05 + d * 0.052, 0.2)))
    edge = right + 1.6
    pos = Vector(track(t, [(0, (11.2, 0.4, 9.4)), (0.45, (11.2, 0.4, 9.4)), (0.95, (10.8, 4.8, 11.2)), (1.35, (8.8, 4.6, 11.9)), (TAP, (right, H * 1.5, HAND_Z)), (2.05, (right, H * 1.5, HAND_Z)), (2.3, (edge + 0.8, 2.6, 12.3)), (DOWN, (edge, H / 2, HAND_Z))]))
    q = about("x", FLAT * (1 - seg(t, 0.45, 0.9))) @ about("y", 4 * math.pi * seg(t, 0.55, 1.45)) @ about("z", -2 * math.pi * seg(t, 2.05, 2.5))
    left = xs[0]
    close = seg(t, 2.95, SHUT)
    l0, r0 = right - 0.35 - 12 * UP - 0.6, edge + 0.55
    lw, rw = l0 + close * (slot(1) - 0.5 - l0), r0 + close * (END + 0.5 - r0)
    order = squeeze(xs + [edge], lw, rw) if t >= DOWN else xs + [edge]
    tiles = []
    for k in range(14):
        if t < 2.6 and k < 13:
            tiles.append(leant(order[k], *rows[k])); continue
        c = abs(k - 6.5)
        a = -0.1 * bump(t, OPEN - 0.26, 0.26) if t < OPEN else fallen(FALL_FAST, t - OPEN - 0.022 * c)
        hop = 0.32 * bump(t, OPEN + 0.2 + 0.022 * c, 0.2)
        shock = 0.12 * bump(t, SHUT + 0.01 * c, 0.14)
        p, r = tipped(order[k], a, lift=max(hop, shock))
        if a < 0: p.y = H / 2 * math.cos(a) + 0.02
        tiles.append((p, r))
    if t < DOWN: tiles[13] = (pos, q)
    if t < 0.45: rh = (Vector((6.8, 1.2, 13.4)).lerp(Vector((11.5, 1.2, 10.0)), seg(t, 0, 0.42)), (-35, 0, 0))
    elif t < 2.75: rh = (tiles[13][0] + CARRY, (-35, 8, 0))
    else: rh = (Vector((rw + 0.4, 0.85, HAND_Z + 0.2)), (-30, 30, 0))
    lh = (Vector(track(t, [(0, (-5.8, 0.7, 13.6)), (1.8, (-5.8, 0.7, 13.6)), (2.25, (-6.6, 3.8, 12.6)), (2.6, (-10.6, 2.6, 12.4)), (2.9, (l0 - 0.4, 0.85, HAND_Z + 0.2))])), (-28, -25, 0))
    if t >= 2.9: lh = (Vector((lw - 0.4, 0.85, HAND_Z + 0.2)), (-30, -30, 0))
    if t >= OPEN:
        rh = (Vector(track(t, [(OPEN, (rw + 0.4, 0.85, HAND_Z + 0.2)), (OPEN + 0.2, (rw + 0.6, 0.8, 11.0)), (4.9, (10.6, 1.4, 11.8)), (5.5, (4.4, 3.7, 13.2)), (6.6, (4.5, 3.8, 13.3))])), (track(t, [(OPEN, -30.0), (4.9, -5.0), (5.5, 62.0)]), track(t, [(4.9, 30.0), (5.5, 10.0)]), 0))
        lh = (Vector(track(t, [(OPEN, (lw - 0.4, 0.85, HAND_Z + 0.2)), (OPEN + 0.2, (lw - 0.6, 0.8, 11.0)), (4.9, (-10.6, 1.4, 11.8)), (5.5, (-6.2, 0.9, 13.4)), (6.6, (-6.0, 0.9, 13.4))])), (track(t, [(OPEN, -30.0), (4.9, -5.0), (5.5, -20.0)]), -30, 0))
    root = track(t, [(0, (0.4, 17.0, 0, 12)), (0.45, (2.0, 16.7, -8, 17)), (1.2, (1.0, 17.4, -4, 2)), (TAP, (1.4, 16.9, -6, 13)), (2.1, (1.0, 17.0, -4, 8)), (2.9, (0, 16.7, 0, 12)), (SHUT, (0, 16.5, 0, 15)), (OPEN + 0.2, (0, 16.2, 0, 23)), (4.9, (0, 16.6, 0, 14)), (5.5, (0, 16.9, 0, 7)), (6.6, (0, 16.9, 0, 6))])
    head = track(t, [(0, (16, 0, 0)), (0.45, (18, -26, 0)), (1.2, (2, -20, -6)), (TAP, (22, -22, 0)), (2.1, (14, 20, 0)), (2.7, (8, 26, 0)), (3.2, (16, 0, 0)), (SHUT, (14, 0, 0)), (4.15, (-2, 0, 0)), (OPEN + 0.2, (12, 0, 0)), (4.9, (-8, 0, 0)), (5.5, (-4, 6, 12)), (5.75, (2, 6, 12)), (6.6, (-4, 8, 14))])
    waist = track(t, [(0, (2, 0, 0)), (0.45, (4, -12, 0)), (TAP, (5, -10, 0)), (2.7, (2, 4, 0)), (SHUT, (6, 0, 0)), (OPEN + 0.2, (10, 0, 0)), (5.5, (0, 0, -5)), (6.6, (0, 0, -6))])
    return tiles, rh, lh, root, head, waist


CLIPS = {
    # marks: (time, name, x) in seat space, used for sound, particles and camera kicks
    "domino": (domino, 5.6, [(0.5, "lift", 10.2), (1.95, "snap", END), (3.05, "wave", END), (3.98, "waveEnd", slot(1)), (4.95, "pose", 0)]),
    "slam": (slam, 4.4, [(0.4, "lift", 3.4), (1.75, "snap", END), (2.80, "slam", 0), (3.55, "pose", 0)]),
    "zigzag": (zigzag, 5.4, [(0.05, "shuffle", 0), (1.45, "stab", 0), (3.12, "clack", 0), (3.80, "slam", 0), (4.85, "pose", 0)]),
    "showman": (showman, 6.6, [(0.05, "shuffle", 0), (0.4, "lift", 3.2), (1.5, "tap", 0), (2.2, "toss", 0), (2.65, "catch", -2.5), (3.02, "snap", -10.4), (3.75, "clack", 0), (4.34, "slam", 0), (4.85, "leap", slot(1) - GAP), (5.5, "land", END), (5.75, "pose", 0)]),
    "wild": (wild, 6.3, [(0.1, "shuffle", 0), (0.6, "lift", 10.4), (1.75, "snap", 7.5), (2.2, "clap", 0), (2.55, "clap", 0), (2.8, "spirits", 0), (3.75, "sweep", 0), (3.98, "slam", 0), (5.7, "clack", 0), (5.8, "pose", 0)]),
    "ace": (ace, 5.4, [(0.45, "lift", 10.6), (1.25, "dash", 0), (1.75, "snap", slot(1)), (2.0, "wave", slot(1)), (2.88, "toss", END), (3.72, "slam", END), (4.2, "snap", END), (4.6, "pose", 0)]),
    "queen": (queen, 6.6, [(0.05, "shuffle", 0), (0.45, "lift", 11.2), (1.6, "tap", 6 * STEP), (2.55, "snap", 9.4), (3.75, "clack", 0), (4.42, "slam", 0), (4.9, "crown", 0), (5.6, "pose", 0)]),
}


def bake():
    # One module per clip: Roblox caps a script at 200,000 characters.
    folder = os.path.join(ROOT, "src", "client", "Baked", "Clips")
    os.makedirs(folder, exist_ok=True)
    for name, (fn, dur, marks) in CLIPS.items():
        lines = ["-- Baked by blender/celebrations.py. Do not edit by hand.",
                 "-- One string per frame: 14 tiles x (x y z qx qy qz qw), right hand, left hand (x y z pitch yaw roll),",
                 "-- root (x z yaw lean), head (pitch yaw roll), waist (pitch yaw roll), then two spirit hands like tiles if the clip has them. Lengths in 1/100, quaternions in 1/1000.",
                 "return {", f"\tfps = {FPS},", f"\tduration = {dur},",
                 "\tmarks = { " + ", ".join(f'{{ t = {m[0]}, name = "{m[1]}", x = {m[2]:.2f} }}' for m in marks) + " },", "\tframes = {"]
        for f in range(int(dur * FPS) + 1):
            tiles, rh, lh, root, head, waist, *guests = fn(f / FPS)
            v = []
            for p, q in tiles:
                v += [round(c * 100) for c in p] + [round(c * 1000) for c in (q.x, q.y, q.z, q.w)]
            for p, r in (rh, lh):
                v += [round(c * 100) for c in p] + [round(c) for c in r]
            v += [round(root[0] * 100), round(root[1] * 100), round(root[2]), round(root[3])]
            v += [round(c) for c in head] + [round(c) for c in waist]
            for p, q in guests[0] if guests else ():
                v += [round(c * 100) for c in p] + [round(c * 1000) for c in (q.x, q.y, q.z, q.w)]
            lines.append('\t\t"' + " ".join(map(str, v)) + '",')
        lines += ["\t},", "}"]
        path = os.path.join(folder, name + ".luau")
        with open(path, "w", encoding="utf8", newline="\n") as fh:
            fh.write("\n".join(lines) + "\n")
        print("BAKED", name, os.path.getsize(path) // 1024, "KB")


# ---------- preview scene ----------
C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox -> Blender axes

def to_b(p): return C @ Vector(p)
def quat_b(q): return (C @ q.to_matrix() @ C.transposed()).to_quaternion()

def build_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    def mat(name, col):
        m = bpy.data.materials.new(name); m.diffuse_color = (*col, 1); return m
    ivory, blue, skin, shirt, felt, ink = (mat(n, c) for n, c in (("ivory", (.93, .9, .82)), ("back", (.05, .35, .8)), ("skin", (.85, .6, .45)), ("shirt", (.25, .2, .3)), ("felt", (.05, .25, .18)), ("ink", (.7, .08, .08))))
    def box(name, size, m):
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.name = name
        o.data.transform(Matrix.Diagonal((*size, 1))); o.data.materials.append(m); o.rotation_mode = "QUATERNION"; return o
    tiles = []
    for i in range(14):
        o = box(f"tile{i+1}", (W, D, H), ivory)  # Blender: thickness on Y
        o.data.materials.append(blue); o.data.materials.append(ink)
        for p in o.data.polygons:
            if p.normal.y > 0.5: p.material_index = 1   # away from the player
            if p.normal.y < -0.5: p.material_index = 2
        tiles.append(o)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, -.5)); t = bpy.context.object; t.scale = (27, 27, 1); t.data.materials.append(felt)
    parts = {"rh": box("rh", (.9, 1.5, .5), skin), "lh": box("lh", (.9, 1.5, .5), skin), "g1": box("g1", (1.9, 3.6, .7), blue), "g2": box("g2", (1.9, 3.6, .7), blue), "torso": box("torso", (4.4, 2.2, 4.4), shirt), "head": box("head", (2.6, 2.6, 2.6), skin), "nose": box("nose", (.5, .5, .5), ink)}
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); bpy.context.collection.objects.link(cam)
    cam.location = (0, 6.5, 8.5)
    cam.rotation_euler = (Vector((0, -14.2, 2.0)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 26
    s = bpy.context.scene; s.camera = cam; s.render.engine = "BLENDER_WORKBENCH"; s.display.shading.color_type = "MATERIAL"; s.display.shading.show_shadows = True
    s.render.resolution_x, s.render.resolution_y = 380, 250; s.render.film_transparent = False
    return tiles, parts

def pose(objs, t, fn):
    tiles, parts = objs
    ts, rh, lh, root, head, waist, *guests = fn(t)
    for o, (p, q) in zip(tiles, ts):
        o.location, o.rotation_quaternion = to_b(p), quat_b(q)
    for k, (p, r) in (("rh", rh), ("lh", lh)):
        parts[k].location = to_b(p)
        parts[k].rotation_quaternion = quat_b(Euler([math.radians(a) for a in r], "XYZ").to_quaternion())
    for k, g in zip(("g1", "g2"), guests[0] if guests else [((0, -50, 0), Quaternion())] * 2):
        parts[k].location, parts[k].rotation_quaternion = to_b(g[0]), quat_b(g[1])
    x, z, yaw, lean = root
    base = Quaternion((0, 1, 0), math.radians(yaw)) @ Quaternion((1, 0, 0), -math.radians(lean + waist[0])) @ Quaternion((0, 1, 0), math.radians(waist[1])) @ Quaternion((0, 0, 1), math.radians(waist[2]))
    torso = Vector((x, 2.6, z)) + base @ Vector((0, 0, 0)); parts["torso"].location = to_b(torso); parts["torso"].rotation_quaternion = quat_b(base)
    hq = base @ Quaternion((0, 1, 0), math.radians(head[1])) @ Quaternion((1, 0, 0), -math.radians(head[0])) @ Quaternion((0, 0, 1), math.radians(head[2]))
    hp = torso + base @ Vector((0, 3.6, 0)); parts["head"].location = to_b(hp); parts["head"].rotation_quaternion = quat_b(hq)
    parts["nose"].location = to_b(hp + hq @ Vector((0, 0, -1.4))); parts["nose"].rotation_quaternion = quat_b(hq)

bake()
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if args:
    objs = build_scene(); s = bpy.context.scene
    want = args[1].split(",") if len(args) > 1 else list(CLIPS)
    for name in want:
        fn, dur, _ = CLIPS[name]
        for k in range(28):
            t = dur * k / 27
            pose(objs, t, fn); s.render.filepath = os.path.join(args[0], f"{name}_{k:02d}.png"); bpy.ops.render.render(write_still=True)
