"""Each cat's own painted faces: <id>_purr.png, <id>_meow.png, <id>_annoyed.png, edits of the approved picture <id>.png.
Optional in-between faces: <id>_half.png and <id>_almost.png (eyes closing), <id>_meowstart.png, <id>_shhstart.png.
Each is lined up with the approved picture, and only what really changed is cut out, fur included."""
import os, cv2, numpy as np
from faces import f32, eye_mask

EL = lambda r: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))

STEPS = ('half', 'almost', 'meowstart', 'shhstart')

def aligned(orig, path, E, mouth):
    """the painted face moved onto the approved picture; stops if it needed more than a few pixels"""
    im = cv2.imread(path); H, W = orig.shape[:2]
    if im.shape[:2] != (H, W): im = cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA)
    # compare everything but the face itself
    keep = np.full((H, W), 255, np.uint8)
    keep[min(e[1] - e[3] for e in E) - 60:mouth[3] + 45, E[0][0] - E[0][2] - 45:E[1][0] + E[1][2] + 45] = 0
    g = lambda i: cv2.cvtColor(i, cv2.COLOR_BGR2GRAY).astype(np.float32)
    cc, M = cv2.findTransformECC(g(orig), g(im), np.float32([[1, 0, 0], [0, 1, 0]]), cv2.MOTION_AFFINE, (3, 200, 1e-6), keep, 5)
    pts = np.array([[E[0][0], E[0][1]], [E[1][0], E[1][1]], [mouth[0], mouth[3]]], np.float32)
    shift = float(np.abs(pts @ M[:, :2].T + M[:, 2] - pts).max())
    print('  ', os.path.basename(path), 'match %.4f, moved %.1f px' % (cc, shift))
    # a pale cat on a pale ground has little contrast, so its match reads lower
    if cc < (0.97 if g(orig).std() > 30 else 0.88) or shift > 14: raise SystemExit(path + ': the cat itself moved, make this face again')
    return cv2.warpAffine(im, M, (W, H), flags=cv2.INTER_CUBIC + cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)

def changed(orig, im, E, mouth, grow=7):
    """where the face really differs from the approved picture (eyes, lids, brows, mouth and the fur round them)"""
    H, W = orig.shape[:2]
    d = np.abs(cv2.GaussianBlur(f32(im), (0, 0), 3) - cv2.GaussianBlur(f32(orig), (0, 0), 3))
    d = d.max(2)
    # brows on black fur differ only a little: look closer on dark cats
    x0, x1, y0 = E[0][0], E[1][0], min(e[1] - e[3] for e in E)
    dark = np.median(orig[y0 - 60:y0, x0:x1]) < 60
    thr, strong = (4, 9) if dark else (9, 26)
    zone = np.zeros((H, W), np.uint8)
    for x, y, rx, ry in E: cv2.ellipse(zone, (x, y - 24), (rx + 46, ry + 80), 0, 0, 360, 1, -1)
    cv2.rectangle(zone, (mouth[0] - 25, mouth[1] - 14), (mouth[2] + 25, mouth[3] + 45), 1, -1)
    core = ((d > strong) & (zone > 0)).astype(np.uint8)
    m = ((d > thr) & (zone > 0)).astype(np.uint8)
    n, lb, st, _ = cv2.connectedComponentsWithStats(m)
    out = np.zeros_like(m)
    for i in range(1, n):
        if (core[lb == i]).sum() > 60: out[lb == i] = 1
    out = cv2.morphologyEx(out, cv2.MORPH_CLOSE, EL(8))
    return cv2.dilate(out, EL(grow))

def match(orig, im, m):
    """im inside m with its colours eased to the approved picture's along the edge of m, so no patch shows"""
    m = cv2.dilate(m, EL(3)); ring = (cv2.dilate(m, EL(9)) > 0) & (m == 0)
    diff = cv2.GaussianBlur(f32(orig), (0, 0), 3) - cv2.GaussianBlur(f32(im), (0, 0), 3)
    ring &= np.abs(diff).max(2) < 25   # not a whisker or lash that moved
    mid = np.median(diff[ring], 0); w = ring.astype(np.float32)
    s = cv2.GaussianBlur(w, (0, 0), 22)[..., None]
    # far from the edge of m the shift settles to the usual one, instead of copying one odd spot of the edge
    corr = (cv2.GaussianBlur(np.where(ring[..., None], diff, 0), (0, 0), 22) + 0.05 * mid) / (s + 0.05)
    return np.clip(f32(im) + np.clip(corr, -15, 15), 0, 255)

def lid_line(im, x, y, rx, ry, side):
    """y of the lowered lid's lower edge for every column: the slanted line with fur above it and eye below it"""
    b = cv2.GaussianBlur(f32(im), (0, 0), 1.5); xs = np.arange(int(x - rx * 0.7), int(x + rx * 0.7), 3)
    best = (-1, 0, 0)
    for slope in np.arange(-0.15, 0.75, 0.03) * side:
        for top in range(int(y - ry * 0.95), int(y + ry * 0.25), 2):
            ln = (top + slope * (xs - x)).astype(int)
            diff = np.abs(b[ln + 7, xs] - b[ln - 7, xs]).max(1)
            score = np.minimum(diff, 90).mean()
            if score > best[0]: best = (score, top, slope)
    return best[1] + best[2] * (np.arange(im.shape[1]) - x) + 6

def soft(m, s=2.5): return cv2.GaussianBlur(m.astype(np.float32), (0, 0), s)

def angry(orig, pic, E, mouth, mbox, fur):
    """annoyed face as two layers: the open part of each eye, and everything else (lids, brows, mouth)"""
    H, W = orig.shape[:2]
    # annoyed: the open part of each eye alone (the app turns its hue for later copies), all the rest with the mouth
    ma = changed(orig, pic, E, mouth) | mbox
    for x, y, rx, ry in E: cv2.ellipse(ma, (x, y), (rx + 6, ry + 6), 0, 0, 360, 1, -1)
    ann = match(orig, pic, ma)
    d = np.abs(cv2.GaussianBlur(ann, (0, 0), 1) - cv2.GaussianBlur(fur, (0, 0), 1)).max(2)
    ball = np.zeros((H, W), np.uint8); yy = np.mgrid[0:H, 0:W][0]
    for side, (x, y, rx, ry) in zip((1, -1), E):
        lid = lid_line(ann, x, y, rx, ry, side)
        z = cv2.ellipse(np.zeros((H, W), np.uint8), (x, y), (rx + 2, ry + 2), 0, 0, 360, 1, -1)
        z[yy < lid[None, :]] = 0
        c = cv2.morphologyEx(((d > 24) & (z > 0)).astype(np.uint8), cv2.MORPH_CLOSE, EL(6))
        c = cv2.morphologyEx(c, cv2.MORPH_OPEN, EL(4))
        k, lb, st, _ = cv2.connectedComponentsWithStats(c)
        hull = cv2.convexHull(np.argwhere(lb == 1 + np.argmax(st[1:, 4]))[:, ::-1].astype(np.int32))
        ball |= cv2.fillConvexPoly(np.zeros((H, W), np.uint8), hull, 1) & z
    ball_in = soft(cv2.erode(ball, EL(1)), 1.0)
    rest = soft(ma) * (1 - ball_in)
    # the eyes go underneath with a small overlap, so no gap shows at their edge
    eyes = soft(cv2.dilate(ball, EL(2)), 1.0) * soft(ma)
    return (ann, eyes), (ann, rest)

def opening(orig, im, fur, E, sat, bright):
    """the visible part of half-closed eyes, without lids and lashes (the app turns its hue for later copies),
    and the picture with that part in the approved eye colour, as a repainted sliver can come out in another shade"""
    H, W = orig.shape[:2]; out = np.zeros((H, W), np.uint8)
    hsv = lambda i: cv2.cvtColor(cv2.GaussianBlur(i, (0, 0), 1).astype(np.uint8), cv2.COLOR_BGR2HSV).astype(int)
    ho, hi = hsv(f32(orig)), hsv(im)
    d = np.abs(cv2.GaussianBlur(im, (0, 0), 1) - cv2.GaussianBlur(fur, (0, 0), 1)).max(2)
    im = im.copy(); hf = hsv(fur); away = lambda a, b: np.abs((a - b + 90) % 180 - 90)
    for x, y, rx, ry in E:
        el = lambda k: cv2.ellipse(np.zeros((H, W), np.uint8), (x, y), (int(rx * k), int(ry * k)), 0, 0, 360, 1, -1) > 0
        vivid = lambda h: (h[..., 1] > 90) & (h[..., 2] > 60)
        hue = np.median(ho[..., 0][el(0.75) & vivid(ho)])
        for near, low in ((14, bright), (32, bright), (32, 60)):
            hit = el(1.05) & (hi[..., 1] > sat) & (hi[..., 2] > low) & (away(hi[..., 0], hue) < near) & (d > 24)
            # fur of nearly the same hue (Reindeer): the eye is much stronger in colour
            hit &= (away(hi[..., 0], hf[..., 0]) > 12) | (hi[..., 1] > hf[..., 1] + 25)
            iris = cv2.morphologyEx(hit.astype(np.uint8), cv2.MORPH_OPEN, EL(1))
            if iris.sum() >= 60: break
        else: raise SystemExit('no eye colour found in the half-closed eye')
        hull = cv2.convexHull(np.argwhere(iris)[:, ::-1].astype(np.int32))
        fill = cv2.fillConvexPoly(np.zeros((H, W), np.uint8), hull, 1)
        part = cv2.morphologyEx(((d > 24) & (fill > 0)).astype(np.uint8), cv2.MORPH_CLOSE, EL(4)) & fill
        out |= part
        shift = (hue - np.median(hi[..., 0][iris > 0]) + 90) % 180 - 90
        if abs(shift) > 5:
            h = cv2.cvtColor((im / 255).astype(np.float32), cv2.COLOR_BGR2HSV)
            h[..., 0] = (h[..., 0] + 2 * shift) % 360
            t = soft(cv2.dilate(part, EL(1)), 1.0)[..., None]
            im = im * (1 - t) + cv2.cvtColor(h, cv2.COLOR_HSV2BGR) * 255 * t
        print('   eye colour', int(hue), 'found', int(iris.sum()), 'shift %d' % shift)
    return im, cv2.dilate(out, EL(1))

def step_faces(orig, P, E, mouth, mm, mbox, mp, fur):
    """the in-between faces, and the closed-eyes picture with its area, now covering the open eyes too.
    P: lined-up pictures; mm, mbox: round the mouth and the mouth itself; mp: where the closed eyes differ; fur: the picture without eyes"""
    # The app dissolves open → half → almost → closed, each drawn over the one before,
    # so these three cover the same area, the open eyes included.
    mc = mp.copy()
    for k in ('half', 'almost'): mc |= changed(orig, P[k], E, mouth) & (1 - mm)
    for x, y, rx, ry in E: cv2.ellipse(mc, (x, y), (rx + 8, ry + 8), 0, 0, 360, 1, -1)
    L = {}
    for k in ('half', 'almost'):
        im, eye = opening(orig, match(orig, P[k], mc), fur, E, *((90, 60) if k == 'half' else (60, 110))); eye = soft(eye, 1.0)
        L[k + '_eyes'], L[k + '_lids'] = (im, eye), (im, soft(mc))
    ws = cv2.dilate(changed(orig, P['meowstart'], E, mouth) & mm, EL(2)) | mbox
    L['meowstart'] = (match(orig, P['meowstart'], ws), soft(ws))
    L['shhstart_eyes'], L['shhstart_mouth'] = angry(orig, P['shhstart'], E, mouth, mbox, fur)
    return L, match(orig, P['purr'], mc), mc

def own_faces(orig, folder, n, E, mouth, smooth_fill):
    """layers in source px: {name: (colour, alpha)}, and the picture with plain fur in place of the eyes"""
    P = {k: aligned(orig, f'{folder}/{n}_{k}.png', E, mouth) for k in ('purr', 'meow', 'annoyed') + STEPS if os.path.exists(f'{folder}/{n}_{k}.png')}
    H, W = orig.shape[:2]
    mm = np.zeros((H, W), np.uint8); mm[mouth[1] - 12:mouth[3] + 50, mouth[0] - 30:mouth[2] + 30] = 1
    for x, y, rx, ry in E: cv2.ellipse(mm, (x, y), (rx + 12, ry + 12), 0, 0, 360, 0, -1)
    # closed eyes; the mouth stays the approved one
    mp = changed(orig, P['purr'], E, mouth) & (1 - mm)
    purr = match(orig, P['purr'], mp)
    # plain fur: the closed-eyes picture without its two thin lines
    fur8 = purr.astype(np.uint8)
    g = f32(fur8).mean(2); hp = np.abs(g - cv2.medianBlur(g.astype(np.uint8), 61).astype(np.float32))
    line = np.zeros((H, W), np.uint8)
    for x, y, rx, ry in E:
        z = cv2.ellipse(np.zeros((H, W), np.uint8), (x, y), (rx + 32, ry + 6), 0, 0, 360, 1, -1)
        c = ((hp > 28) & (z > 0)).astype(np.uint8); k, lb, st, _ = cv2.connectedComponentsWithStats(c)
        for i in range(1, k):
            if st[i, 4] > 120: line[lb == i] = 1
    line = cv2.dilate(line, EL(5))
    fur = f32(smooth_fill(fur8, line))
    base = f32(orig) * (1 - soft(mp)[..., None]) + fur * soft(mp)[..., None]
    # meow: only the mouth
    mw = changed(orig, P['meow'], E, mouth) & mm
    mw = cv2.dilate(mw, EL(2)); mbox = np.zeros_like(mw); mbox[mouth[1] - 4:mouth[3] + 4, mouth[0] - 4:mouth[2] + 4] = 1; mw |= mbox
    meow = match(orig, P['meow'], mw)
    L = {'meow': (meow, soft(mw))}
    L['shush_eyes'], L['shush_mouth'] = angry(orig, P['annoyed'], E, mouth, mbox, fur)
    if all(k in P for k in STEPS):
        S, purr, mp = step_faces(orig, P, E, mouth, mm, mbox, mp, fur)
        L.update(S)
    L['purr'] = (purr, soft(mp))
    return L, base
