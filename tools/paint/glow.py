"""In-between faces for the Glow Fluff cats: glow_<id>_{half,almost}_{lids,eyes}, meowstart, shhstart_{eyes,mouth},
and purr again with its fur, so it covers the same area as the closing eyes. The other layers stay as they are.
The faces are edits (Figma, "Edit with prompt") of the redrawn cats: <id>_{half,almost,meowstart,shhstart}.png in OWN."""
import os, sys, cv2, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from own import aligned, changed, step_faces, STEPS

SRC = '/mnt/project-files/glow-build/redraw/'   # the approved pictures, see-through round the cat
OWN = '/mnt/project-files/cat-redraw/faces/glow-exports/'
APP = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../GlowArt.xcassets/')
OUT = '/home/user/pc/layers/'
# eyes (cx, cy, rx, ry), mouth box, in source px
C = {
 'peach':     dict(eyes=[(341,436,80,80),(640,442,82,80)], mouth=(442,495,528,527)),
 'coral':     dict(eyes=[(345,433,78,78),(628,425,76,78)], mouth=(440,495,532,517)),
 'bubblegum': dict(eyes=[(335,442,85,80),(625,442,82,80)], mouth=(435,500,517,530)),
 'mint':      dict(eyes=[(344,420,78,80),(634,424,78,80)], mouth=(445,480,522,502)),
 'vanilla':   dict(eyes=[(344,445,78,77),(632,442,78,77)], mouth=(445,492,530,517)),
 'stardust':  dict(eyes=[(322,455,88,86),(612,455,86,86)], mouth=(425,505,515,540)),
}
SC = 0.94; CAN = 1280
FACE = (384, 320, 896, 768)   # as in paint.py

for n in sys.argv[1:] or C:
    E, mouth = C[n]['eyes'], C[n]['mouth']
    src = cv2.imread(f'{SRC}{n}.png', -1).astype(np.float32); a = src[..., 3:] / 255; H, W = a.shape[:2]
    on_grey = src[..., :3] * a + 240 * (1 - a)
    orig = np.clip(on_grey, 0, 255).round().astype(np.uint8)
    # the same placing as when the layers were cut
    yy, xx = np.mgrid[0:H, 0:W]; edge = np.minimum.reduce([xx, yy, W - 1 - xx, H - 1 - yy])
    A = a[..., 0] * np.clip(edge / 22, 0, 1)
    floor = np.where(A > 0.9)[0].max() - 6; cx = int((E[0][0] + E[1][0]) / 2)
    T = np.float32([[SC, 0, 640 - cx * SC], [0, SC, 1088 - floor * SC]])
    def app(part):
        im = cv2.imread(f'{APP}glow_{n}_{part}.imageset/glow_{n}_{part}.png', -1)
        if im.shape[0] != CAN:
            full = np.zeros((CAN, CAN, 4), np.uint8); full[FACE[1]:FACE[3], FACE[0]:FACE[2]] = im; im = full
        return cv2.warpAffine(im, T, (W, H), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP).astype(np.float32)
    # bare fur and the closed eyes are the app's own
    m = np.zeros((H, W), np.uint8)
    for x, y, rx, ry in E: cv2.ellipse(m, (x, y), (rx + 14, ry + 14), 0, 0, 360, 1, -1)
    m[mouth[1] - 4:mouth[3] + 4, mouth[0] - 4:mouth[2] + 4] = 0
    m = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 3)[..., None]
    fur = on_grey * (1 - m) + app('body')[..., :3] * m
    P = {k: aligned(orig, f'{OWN}{n}_{k}.png', E, mouth) for k in STEPS}
    closed = f'{OWN}{n}_closed.png'   # written on the first run: later the app's purr has its fur already
    if not os.path.exists(closed):
        p = app('purr'); pa = p[..., 3:] / 255
        cv2.imwrite(closed, np.clip(fur * (1 - pa) + p[..., :3] * pa, 0, 255).round().astype(np.uint8))
    P['purr'] = cv2.imread(closed)
    mm = np.zeros((H, W), np.uint8); mm[mouth[1] - 12:mouth[3] + 50, mouth[0] - 30:mouth[2] + 30] = 1
    for x, y, rx, ry in E: cv2.ellipse(mm, (x, y), (rx + 12, ry + 12), 0, 0, 360, 0, -1)
    mbox = np.zeros_like(mm); mbox[mouth[1] - 4:mouth[3] + 4, mouth[0] - 4:mouth[2] + 4] = 1
    L, purr, mc = step_faces(orig, P, E, mouth, mm, mbox, changed(orig, P['purr'], E, mouth) & (1 - mm), fur)
    L['purr'] = (purr, cv2.GaussianBlur(mc.astype(np.float32), (0, 0), 2.5))
    for k, (col, al) in L.items():
        a8 = (np.clip(al * A, 0, 1) * 255).astype(np.uint8); c = np.clip(col, 0, 255).astype(np.uint8); c[a8 == 0] = 0
        im = cv2.warpAffine(np.dstack([c, a8]), T, (CAN, CAN), flags=cv2.INTER_CUBIC, borderValue=(0, 0, 0, 0))
        x0, y0, x1, y1 = FACE; im = im[y0:y1, x0:x1]
        # repainted fur can reach the sides of the box (lashes don't): let it run out softly there
        side = np.minimum(np.arange(x1 - x0), np.arange(x1 - x0)[::-1])
        cut = im[..., 3][:, side < 14] > 0
        im[..., 3] = (im[..., 3] * np.clip(side / 14, 0, 1)).astype(np.uint8)
        assert not im[[0, -1], :, 3].any(), f'{n}_{k} reaches outside FACE'
        if cut.any(): print('  ', k, 'faded at the side:', int(cut.sum()), 'px')
        cv2.imwrite(f'{OUT}glow_{n}_{k}.png', im)
    print(n, 'done')
