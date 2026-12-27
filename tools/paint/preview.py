"""The app's faces side by side, drawn from the layers: normal, half closed, almost closed, purring, meow start, meowing, a little annoyed, annoyed, bare fur. → dbg/prev.png
Cat ids, or glow_<id> for Glow Fluff (parts that weren't cut again come from the app)."""
import os, sys, cv2, numpy as np
L = '/home/user/pc/layers/'
APP = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../GlowArt.xcassets/')
def ld(n, p):
    f = f'{n if n.startswith("glow_") else "paint_" + n}_{p}'
    path = f'{L}{f}.png' if os.path.exists(f'{L}{f}.png') else f'{APP}{f}.imageset/{f}.png'
    im = cv2.imread(path, cv2.IMREAD_UNCHANGED).astype(np.float32) / 255
    if im.shape[0] == 1280: return im
    full = np.zeros((1280, 1280, 4), np.float32); full[320:768, 384:896] = im   # FACE in paint.py
    return full
def over(dst, src): a = src[..., 3:4]; return dst * (1 - a) + src[..., :3] * a
rows = []
for n in sys.argv[1:]:
    cat = np.full((1280, 1280, 3), 0.95, np.float32)
    for part in (('glow',) if n.startswith('glow_') else ()) + ('tail', 'body'): cat = over(cat, ld(n, part))
    row = []
    for face in [('eyes', 'mouth'), ('half_lids', 'half_eyes', 'mouth'), ('almost_lids', 'almost_eyes', 'mouth'), ('purr', 'mouth'),
                 ('eyes', 'meowstart'), ('eyes', 'meow'), ('shhstart_eyes', 'shhstart_mouth'), ('shush_eyes', 'shush_mouth'), ()]:
        im = cat
        for f in face: im = over(im, ld(n, f))
        row.append(cv2.resize((im[200:800, 340:940] * 255).astype(np.uint8), (440, 440), interpolation=cv2.INTER_AREA))
    rows.append(np.hstack(row))
cv2.imwrite('/home/user/pc/dbg/prev.png', np.vstack(rows))
