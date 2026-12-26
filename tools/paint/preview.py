"""The app's faces side by side, drawn from the layers: normal, purring, meowing, annoyed, bare fur. → dbg/prev.png"""
import sys, cv2, numpy as np
L = '/home/user/pc/layers/'
def ld(n, p): return cv2.imread(f'{L}paint_{n}_{p}.png', cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
def over(dst, src): a = src[..., 3:4]; return dst * (1 - a) + src[..., :3] * a
rows = []
for n in sys.argv[1:]:
    cat = over(over(np.full((1280, 1280, 3), 0.95, np.float32), ld(n, 'tail')), ld(n, 'body'))
    row = []
    for face in [('eyes', 'mouth'), ('purr', 'mouth'), ('eyes', 'meow'), ('shush_eyes', 'shush_mouth'), ()]:
        im = cat
        for f in face: im = over(im, ld(n, f))
        row.append(cv2.resize((im[200:800, 340:940] * 255).astype(np.uint8), (440, 440), interpolation=cv2.INTER_AREA))
    rows.append(np.hstack(row))
cv2.imwrite('/home/user/pc/dbg/prev.png', np.vstack(rows))
