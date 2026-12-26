"""Cut the painted classic + Christmas cats into app layers (paint_<id>_body/tail/eyes/mouth/purr/meow/shush_eyes/shush_mouth).
Same frame as Glow Fluff / Wild Cubs: 1280 px = 320 design units, floor at y 242 (1088 px), centre x 100 (640 px)."""
import sys, os, json, cv2, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from faces import *

SRC = '/home/user/pc/src/'; OUT = '/home/user/pc/layers/'; DBG = '/home/user/pc/dbg/'
os.makedirs(OUT, exist_ok=True)
sheet = cv2.imread('/home/user/pc/sheet_glow.png')

def bgr(h): return ((h) & 255, (h >> 8) & 255, (h >> 16) & 255)
# eyes (cx, cy, rx, ry) in source px; nose; mouth box; lid (RGB hex); iris (RGB hex)
C = {
 'blue':        dict(eyes=[(355,370,62,60),(590,395,62,62)], nose=(460,425), mouth=(392,437,515,485), lid=0x3D4150, iris=0xF2B53A),
 'siamese':     dict(eyes=[(395,430,68,62),(615,400,62,62)], nose=(505,450), mouth=(455,460,555,500), lid=0x4E3B30, iris=0x5AA8EE),
 'ginger':      dict(eyes=[(362,395,65,66),(605,395,62,62)], nose=(488,440), mouth=(435,450,540,490), lid=0x6E3A14, iris=0x6FB04A),
 'black':       dict(eyes=[(340,400,62,62),(590,440,68,65)], nose=(455,462), mouth=(405,475,500,520), lid=0xC9A8B0, iris=0xF5C543),
 'white':       dict(eyes=[(390,440,55,55),(610,410,55,55)], nose=(498,462), mouth=(458,470,542,500), lid=0x7D746B, iris=0x4A90E0),
 'greytabby':   dict(eyes=[(368,390,55,55),(590,415,55,58)], nose=(472,455), mouth=(418,465,522,500), lid=0x45413A, iris=0xE0B030),
 'gingerbread': dict(eyes=[(348,395,65,62),(600,440,60,60)], nose=(465,460), mouth=(418,470,507,505), lid=0x5E3415, iris=0x4FA070),
 'reindeer':    dict(eyes=[(365,445,62,60),(610,430,60,60)], nose=(490,472), mouth=(445,492,535,530), lid=0x3A2416, iris=0xE8A33D),
 'elf':         dict(eyes=[(390,480,55,55),(595,510,55,55)], nose=(482,528), mouth=(440,538,522,568), lid=0x7E756D, iris=0x6FB04A),
 'frost':       dict(eyes=[(380,455,58,58),(610,430,55,58)], nose=(505,482), mouth=(463,495,550,525), lid=0x4A4672, iris=0x6CB4EE),
 'cocoa':       dict(eyes=[(360,365,62,62),(595,390,62,62)], nose=(470,425), mouth=(418,445,512,475), lid=0xB89AA4, iris=0xF2C14E),
 'midnight':    dict(eyes=[(360,460,62,62),(615,455,62,62)], nose=(490,498), mouth=(450,515,532,545), lid=0xE2A6D0, iris=0xFFC94D),
}
SC = 0.95; CAN = 1280

# Christmas cats: which painted pixels take a later copy's accent colour (the app tints them).
# hsv in OpenCV units (H 0-180); box = x0, y0, x1, y1 in source px
def red(h, s_, v): return ((h < 9) | (h > 172)) & (s_ > 120) & (v > 90)
ACCENT = {
 'cocoa':       lambda h, s_, v, Y, X: red(h, s_, v) & (Y > 560),
 'gingerbread': lambda h, s_, v, Y, X: red(h, s_, v) & (Y > 600) & (Y < 800) & (X > 400) & (X < 560),
 'reindeer':    lambda h, s_, v, Y, X: red(h, s_, v) & (Y > 600) & (Y < 720),
 'elf':         lambda h, s_, v, Y, X: (h > 35) & (h < 85) & (s_ > 70) & (Y < 340),
 'frost':       lambda h, s_, v, Y, X: (h > 60) & (h < 105) & (s_ > 22) & (v > 110) & (Y > 560),
 'midnight':    lambda h, s_, v, Y, X: (h > 70) & (h < 165) & (s_ > 60) & (v > 150) & ((Y < 330) | (X > 640)),
}

def matte(img):
    """alpha and un-mixed colour of a cat painted on a flat light background"""
    H, W = img.shape[:2]
    f = img.astype(np.float32)
    border = np.concatenate([f[:8].reshape(-1,3), f[-8:].reshape(-1,3), f[:, :8].reshape(-1,3), f[:, -8:].reshape(-1,3)])
    bg = np.median(border, 0)
    d = np.abs(f - bg).max(2)
    g = f.mean(2)
    mu = cv2.blur(g, (5, 5)); sd = np.sqrt(np.maximum(cv2.blur(g * g, (5, 5)) - mu * mu, 0))
    flat = sd < 2.2
    if bg.min() < 235:
        # a coloured background (White): its soft floor shadow is the same hue, only darker
        ch = f / np.maximum(f.sum(2, keepdims=True), 1); bch = bg / bg.sum()
        shadow = (np.abs(ch - bch).max(2) < 0.012) & (g < bg.mean() + 2)
        # under the paws: anything peach-coloured is the shadow
        yy = np.arange(H)[:, None] > H * 0.86
        shadow |= yy & ((f[..., 2] - f[..., 0]) > 22)
        d = np.where(shadow, 0, d); flat |= shadow
    low = ((d < 14) & flat).astype(np.uint8)
    low = cv2.morphologyEx(low, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(low, connectivity=4)
    bgm = np.zeros((H, W), bool)
    for i in range(1, n):
        x, y, w, h, a = st[i]
        touches = x == 0 or y == 0 or x + w == W or y + h == H
        # enclosed background pockets (between tail and body): big and very flat
        pocket = a > 1200 and np.median(d[lab == i]) < 4 and y > H * 0.5
        if touches or pocket: bgm |= lab == i
    # soft edge: a band around the background takes alpha from how far it is from the background colour
    inside = ~bgm
    band = cv2.dilate(bgm.astype(np.uint8), np.ones((9, 9), np.uint8)).astype(bool) & inside
    a = inside.astype(np.float32)
    a[band] = np.clip((d[band] - 10) / 45.0, 0, 1) ** 1.3
    a = cv2.GaussianBlur(a, (0, 0), 0.8) * (cv2.dilate(inside.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0)
    with np.errstate(divide='ignore', invalid='ignore'):
        col = bg + (f - bg) / np.maximum(a, 1e-3)[..., None]
    col = np.where(a[..., None] > 0.05, np.clip(col, 0, 255), f)
    return col, a, bg

def to_canvas(rgba, cx, floor):
    M = np.float32([[SC, 0, 640 - cx * SC], [0, SC, 1088 - floor * SC]])
    return cv2.warpAffine(rgba, M, (CAN, CAN), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
def rgba(col, a):
    a8 = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    c = np.clip(col, 0, 255).astype(np.uint8); c[a8 == 0] = 0   # nothing stored where it is see-through (smaller files)
    return np.dstack([c, a8])

def elem(box, anchor, dst_anchor, scale, shape, tint=None, mode='diff', div=50, minarea=150, solidify=False, hue=None):
    col, a, o = extract2(sheet, box, pad=6, mode=mode, div=div, shape=shape, minarea=minarea)
    if solidify:
        m = (a > 0.35).astype(np.uint8); cn, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        f = np.zeros_like(m); cv2.drawContours(f, cn, -1, 1, -1); a = np.maximum(a, cv2.GaussianBlur(f.astype(np.float32), (0, 0), 1.0))
    if hue is not None:
        col = iris_hue_shift(col, a, hue)
        a = cv2.erode(a, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)))
        a = cv2.GaussianBlur(a, (0, 0), 1.2)
    return col, a, o, anchor, dst_anchor, scale, tint

def render_elems(shape_hw, elems):
    colacc = np.zeros(shape_hw + (3,), np.float32); aacc = np.zeros(shape_hw, np.float32)
    for col, a, o, anc, dst, sc, tint in elems:
        h, w = a.shape; nw, nh = int(w * sc), int(h * sc)
        c2 = cv2.resize(col, (nw, nh), interpolation=cv2.INTER_CUBIC); a2 = np.clip(cv2.resize(a, (nw, nh), interpolation=cv2.INTER_CUBIC), 0, 1)
        if tint is not None:
            L = c2.mean(2, keepdims=True) / 255.0; t = np.array(tint, np.float32)[None, None, :]
            c2 = np.clip(t * (0.8 + 0.5 * L) if t.mean() > 150 else t * (0.55 + 0.9 * L), 0, 255)
        ox = int(round(dst[0] - (anc[0] - o[0]) * sc)); oy = int(round(dst[1] - (anc[1] - o[1]) * sc))
        sl = (slice(oy, oy + nh), slice(ox, ox + nw))
        A = a2; ca = colacc[sl]; aa = aacc[sl]
        outa = A + aa * (1 - A)
        colacc[sl] = np.where(outa[..., None] > 0, (c2 * A[..., None] + ca * aa[..., None] * (1 - A[..., None])) / np.maximum(outa, 1e-4)[..., None], 0)
        aacc[sl] = outa
    return colacc, aacc

def tail_split(A, eyes):
    """x of the line between body and tail for each row: middle of the background gap, carried straight down once they touch"""
    H, W = A.shape
    m = A > 0.5
    xs = {}
    x_min = int(max(e[0] for e in eyes)) + 60
    start_y = int(max(e[1] for e in eyes)) + 80
    for y in range(start_y, H):
        row = m[y, x_min:]
        runs = []; inrun = False
        for x, v in enumerate(row):
            if v and not inrun: start = x; inrun = True
            if not v and inrun: runs.append((start, x)); inrun = False
        if inrun: runs.append((start, len(row)))
        runs = [r for r in runs if r[1] - r[0] > 6]
        if len(runs) >= 2 and runs[1][0] - runs[0][1] > 4:
            xs[y] = x_min + (runs[0][1] + runs[1][0]) / 2
    if not xs: raise SystemExit('no tail gap found')
    ref = np.median(list(xs.values()))
    xs = {k: v for k, v in xs.items() if abs(v - ref) < 60}
    ys = sorted(xs); last = ys[-1]
    # above the gap only the tail tip is in the row: carry the top of the gap up
    # smooth, then carry the lowest gap down to the floor
    line = []; cur = xs[ys[0]]
    for y in range(min(ys[0], start_y - 140), H):
        if y <= last:
            near = [xs[k] for k in range(y - 30, y + 31) if k in xs]
            if near: cur = float(np.median(near))
        else:
            cur = xs[last]
        line.append((y, cur))
    return line, ys[0], last

meta = {}
names = sys.argv[1:] or list(C)
for n in names:
    c = C[n]
    img = cv2.imread(SRC + n + '.png')
    col, A, bg = matte(img)
    H, W = A.shape
    E = c['eyes']
    em = np.zeros((H, W), np.uint8)
    for (x, y, rx, ry) in E: em |= ellmask((H, W), (x, y), rx, ry, pad=16)
    x0, y0, x1, y1 = c['mouth']; mm = boxmask((H, W), (x0, y0, x1, y1), pad=6)
    fx = int((E[0][0] + E[1][0]) / 2); ey = int(min(E[0][1], E[1][1]))
    grain = (fx - 45, ey - 140, fx + 45, ey - 80)
    base = fill(np.clip(col, 0, 255).astype(np.uint8), em | mm, grain_src_box=grain).astype(np.float32)
    ys_, xs_ = np.where(A > 0.9)
    floor = ys_.max() - 6
    cx = fx
    sp = E[1][0] - E[0][0]
    # tail: right of the split line, below the head
    line, gap_top, gap_low = tail_split(A, E)
    if 'split' in c:
        # hand-drawn line (y, x) pairs, straight between them
        pts = c['split']; gap_top, gap_low = pts[0][0], c.get('gap_low', pts[-2][0])
        line = [(y, float(np.interp(y, [p[0] for p in pts], [p[1] for p in pts]))) for y in range(pts[0][0], H)]
    dbgi = (np.dstack([A] * 3) * col * 0.6 + 80).astype(np.uint8)
    for y, x in line[::3]: cv2.circle(dbgi, (int(x), y), 2, (0, 0, 255), -1)
    cv2.imwrite(DBG + n + '_split.jpg', cv2.resize(dbgi, (512, 512)))
    tailm = np.zeros((H, W), np.uint8)
    for y, x in line: tailm[y, int(x):] = 1
    hy = int((E[0][1] + E[1][1]) / 2) - 20
    head = np.zeros_like(tailm); cv2.ellipse(head, (cx, hy), (int(sp * 1.25), int(sp * 1.05)), 0, 0, 360, 1, -1)
    tailfull = (tailm & (A > 0.01)).astype(np.float32)
    tailm[head > 0] = 0
    tailm = tailm & (A > 0.01)
    k, lb, st, _ = cv2.connectedComponentsWithStats(tailm)
    i = 1 + np.argmax(st[1:, 4]); tailm = (lb == i).astype(np.float32)
    tf = cv2.GaussianBlur(tailm, (0, 0), 1.5)
    under = cv2.dilate(tailm, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (61, 61))) * (A > 0.9)
    tail_a = np.maximum.reduce([A * tf, A * cv2.GaussianBlur(under, (0, 0), 2), A * cv2.GaussianBlur(tailfull * (1 - head), (0, 0), 1.5)])
    body_a = A * (1 - tf)
    # eye and mouth layers from the cat itself
    ef = cv2.GaussianBlur(ellmask((H, W), E[0][:2], *E[0][2:], pad=5) | ellmask((H, W), E[1][:2], *E[1][2:], pad=5), (0, 0), 2.5) / 255.0
    mf = cv2.GaussianBlur(boxmask((H, W), (x0, y0, x1, y1), pad=4).astype(np.float32), (0, 0), 2.5) / 255.0
    # painted faces from the Glow style sheet, scaled to this cat's eyes
    sc_p = sp / 213.0; sc_m = sp / 205.0; sc_s = sp / 214.0
    dy = np.mean([e[3] for e in E]) / 80.0
    nose = c['nose']; lid = bgr(c['lid']); iris = bgr(c['iris'])
    purr = render_elems((H, W), [
        elem((90, 405, 210, 450), (150, 428), (E[0][0], E[0][1] + 8 * dy), sc_p, 'box', tint=lid, mode='ink', div=40),
        elem((305, 405, 425, 450), (363, 428), (E[1][0], E[1][1] + 8 * dy), sc_p, 'box', tint=lid, mode='ink', div=40)])
    meow = render_elems((H, W), [elem((719, 462, 800, 528), (760, 462), (nose[0], nose[1] + 12), sc_m * 0.8, 'ellipse', solidify=True)])
    shush_e = render_elems((H, W), [
        elem((1098, 410, 1226, 492), (1162, 451), (E[0][0], E[0][1] + 10 * dy), sc_s, 'ellipse', div=40, minarea=400, solidify=True, hue=iris),
        elem((1311, 410, 1441, 492), (1376, 451), (E[1][0], E[1][1] + 10 * dy), sc_s, 'ellipse', div=40, minarea=400, solidify=True, hue=iris),
        elem((1185, 375, 1225, 410), (1162, 451), (E[0][0], E[0][1] + 10 * dy), sc_s, 'box', tint=lid, mode='ink', div=40, minarea=60),
        elem((1315, 375, 1355, 410), (1376, 451), (E[1][0], E[1][1] + 10 * dy), sc_s, 'box', tint=lid, mode='ink', div=40, minarea=60)])
    shush_m = render_elems((H, W), [elem((1226, 470, 1308, 540), (1268, 470), (nose[0], nose[1] + 10), sc_s * 0.8, 'ellipse', solidify=True)])
    L = {'body': rgba(base, body_a), 'tail': rgba(col, tail_a), 'eyes': rgba(col, ef * A), 'mouth': rgba(col, mf * A),
         'purr': rgba(*purr), 'meow': rgba(*meow), 'shush_eyes': rgba(*shush_e), 'shush_mouth': rgba(*shush_m)}
    if n in ACCENT:
        hsv = cv2.cvtColor(np.clip(col, 0, 255).astype(np.uint8), cv2.COLOR_BGR2HSV).astype(np.float32)
        Y, X = np.mgrid[0:H, 0:W]
        m = ACCENT[n](hsv[..., 0], hsv[..., 1], hsv[..., 2], Y, X).astype(np.uint8)
        m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        mf2 = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 1.0)
        lum = cv2.cvtColor(np.clip(col, 0, 255).astype(np.uint8), cv2.COLOR_BGR2GRAY).astype(np.float32)
        ref = np.percentile(lum[m > 0], 85) if m.sum() > 50 else 128
        grey = np.clip(lum / ref, 0, 1.15) * 225
        g3 = np.dstack([grey] * 3)
        L['accent'] = rgba(g3, mf2 * body_a)
        L['tail_accent'] = rgba(g3, mf2 * tail_a)
        print(n, 'accent px', int(m.sum()))
    for k2, v in L.items(): cv2.imwrite(f'{OUT}paint_{n}_{k2}.png', to_canvas(v, cx, floor))
    d = lambda p: [round((p[0] - cx) * SC / 4 + 100, 1), round((p[1] - floor) * SC / 4 + 242, 1)]
    # where the tail leaves the body: the bottom of the gap, a little lower and inside
    lx = dict(line)[gap_low]
    hinge = d((lx + 10, min(floor - 10, gap_low + 120)))
    # touch spots along the tail: centre of the tail mask every ~40 source px
    tps = []
    for y in range(gap_top, int(floor), 40):
        xx = np.where(tailm[y] > 0)[0]
        if len(xx): tps.append(d(((xx.min() + xx.max()) / 2, y)))
    ys2, xs2 = np.where(A > 0.5)
    top = ys2.min()
    meta[n] = dict(eyes=[d(e[:2]) for e in E], eyeHalf=round(np.mean([e[3] for e in E]) * SC / 4, 1), hinge=hinge,
                   nose=d(nose), tail=tps, top=d((0, top))[1])
    print(n, json.dumps(meta[n]))
old = json.load(open(OUT + 'meta.json')) if os.path.exists(OUT + 'meta.json') else {}
old.update(meta)
json.dump(old, open(OUT + 'meta.json', 'w'), indent=1)
