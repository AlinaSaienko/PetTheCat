import cv2, numpy as np
def f32(a): return a.astype(np.float32)
def ellmask(shape, c, rx, ry, pad=0, feather=0):
    m=np.zeros(shape[:2],np.uint8)
    cv2.ellipse(m,(int(c[0]),int(c[1])),(int(rx+pad),int(ry+pad)),0,0,360,255,-1)
    if feather: m=cv2.GaussianBlur(m,(0,0),feather)
    return m
def boxmask(shape, box, pad=0):
    m=np.zeros(shape[:2],np.uint8); x0,y0,x1,y1=box
    cv2.rectangle(m,(x0-pad,y0-pad),(x1+pad,y1+pad),255,-1); return m
def fill(img, mask, grain_src_box=None, seed=1):
    """inpaint mask region smoothly (pyramid push-pull) and add fur grain"""
    m=(mask>0)
    out=cv2.inpaint(img,mask,25,cv2.INPAINT_TELEA)
    # smooth the filled area so it has no streaks
    sm=cv2.GaussianBlur(out,(0,0),10)
    mf=cv2.GaussianBlur(f32(m),(0,0),6)[...,None]
    out=f32(out)*(1-mf)+f32(sm)*mf
    if grain_src_box is not None:
        x0,y0,x1,y1=grain_src_box
        patch=f32(img[y0:y1,x0:x1]); hp=patch-cv2.GaussianBlur(patch,(0,0),4)
        th=int(np.ceil(img.shape[0]/hp.shape[0]))+1; tw=int(np.ceil(img.shape[1]/hp.shape[1]))+1
        tile=np.tile(np.concatenate([hp,hp[::-1]],0),(th,tw,1))[:img.shape[0]*1,:img.shape[1]*1] if False else None
        big=np.zeros_like(out)
        ph,pw=hp.shape[:2]
        for y in range(0,img.shape[0],ph):
            for x in range(0,img.shape[1],pw):
                h=min(ph,img.shape[0]-y); w=min(pw,img.shape[1]-x)
                big[y:y+h,x:x+w]=hp[:h,:w]
        out=out+big*mf
    return np.clip(out,0,255).astype(np.uint8)
def extract(sheet, box, pad=10, div=55.0):
    """cut an element (ink/mouth/eye) out of a sheet panel: returns rgb, alpha (0..1) for box+pad"""
    x0,y0,x1,y1=box; X0,Y0,X1,Y1=x0-pad*3,y0-pad*3,x1+pad*3,y1+pad*3
    sub=sheet[Y0:Y1,X0:X1].copy()
    m=np.zeros(sub.shape[:2],np.uint8); cv2.rectangle(m,(pad*2,pad*2),(sub.shape[1]-pad*2,sub.shape[0]-pad*2),255,-1)
    bg=cv2.inpaint(sub,m,15,cv2.INPAINT_TELEA); bg=cv2.GaussianBlur(bg,(0,0),3)
    d=np.abs(f32(sub)-f32(bg)).max(2)
    a=np.clip((d-8)/div,0,1)
    a*= (m>0)
    a=cv2.GaussianBlur(a,(0,0),0.7)
    # un-mix the background: colour = bg + (sub-bg)/a
    with np.errstate(divide='ignore',invalid='ignore'):
        col=f32(bg)+(f32(sub)-f32(bg))/np.maximum(a,1e-3)[...,None]
    col=np.where(a[...,None]>0.02,col,f32(sub))
    return np.clip(col,0,255), a, (X0,Y0)
def place(dst, col, a, anchor_src, anchor_dst, scale, src_origin, tint=None, opaque=False):
    """scale element about anchor and alpha-composite onto dst (float)"""
    h,w=a.shape
    nw,nh=int(w*scale),int(h*scale)
    col2=cv2.resize(col,(nw,nh),interpolation=cv2.INTER_CUBIC); a2=cv2.resize(a,(nw,nh),interpolation=cv2.INTER_CUBIC)
    if tint is not None:
        L=col2.mean(2,keepdims=True)/255.0
        col2=np.clip(np.array(tint,np.float32)[None,None,:]*(0.55+0.9*L),0,255)
    ax=(anchor_src[0]-src_origin[0])*scale; ay=(anchor_src[1]-src_origin[1])*scale
    ox=int(round(anchor_dst[0]-ax)); oy=int(round(anchor_dst[1]-ay))
    a2=np.clip(a2,0,1)[...,None]
    region=dst[oy:oy+nh,ox:ox+nw]
    dst[oy:oy+nh,ox:ox+nw]=region*(1-a2)+col2*a2
    return dst
def extract2(sheet, box, pad=6, div=50.0, mode='diff', shape='box', minarea=150):
    x0,y0,x1,y1=box; P=pad*3; X0,Y0,X1,Y1=x0-P,y0-P,x1+P,y1+P
    sub=sheet[Y0:Y1,X0:X1].copy(); h,w=sub.shape[:2]
    m=np.zeros((h,w),np.uint8)
    if shape=='ellipse': cv2.ellipse(m,(w//2,h//2),(w//2-pad*2,h//2-pad*2),0,0,360,255,-1)
    else: cv2.rectangle(m,(pad*2,pad*2),(w-pad*2,h-pad*2),255,-1)
    bg=cv2.inpaint(sub,cv2.dilate(m,np.ones((5,5),np.uint8)),15,cv2.INPAINT_TELEA); bg=cv2.GaussianBlur(bg,(0,0),3)
    if mode=='ink':
        L=lambda x: cv2.cvtColor(x,cv2.COLOR_BGR2LAB)[:,:,0].astype(np.float32)
        d=L(bg)-L(sub); a=np.clip((d-25)/div,0,1)
    else:
        d=np.abs(f32(sub)-f32(bg)).max(2); a=np.clip((d-12)/div,0,1)
    a*=(m>0)
    # drop specks (glitter, whisker bits)
    lab_n,lab,st,_=cv2.connectedComponentsWithStats((a>0.25).astype(np.uint8))
    keep=np.zeros_like(a)
    for i in range(1,lab_n):
        if st[i,4]>=minarea: keep[lab==i]=1
    keep=cv2.dilate(keep,np.ones((5,5),np.uint8))
    a*=keep
    with np.errstate(divide='ignore',invalid='ignore'):
        col=f32(bg)+(f32(sub)-f32(bg))/np.maximum(a,1e-3)[...,None]
    col=np.where(a[...,None]>0.05,col,f32(sub))
    return np.clip(col,0,255), a, (X0,Y0)
def iris_hue_shift(col, a, target_bgr, sat_min=60):
    hsv=cv2.cvtColor(np.clip(col,0,255).astype(np.uint8),cv2.COLOR_BGR2HSV).astype(np.float32)
    th=cv2.cvtColor(np.uint8([[target_bgr]]),cv2.COLOR_BGR2HSV)[0,0].astype(np.float32)
    sel=(hsv[:,:,1]>sat_min)&(a>0.5)&(hsv[:,:,2]>90)
    if sel.sum()<10: return col
    src_h=np.median(hsv[:,:,0][sel])
    dh=th[0]-src_h
    dh=(dh+90)%180-90
    w=np.clip((hsv[:,:,1]-sat_min*0.5)/sat_min,0,1)*np.clip((hsv[:,:,2]-50)/60,0,1)
    out=hsv.copy(); out[:,:,0]=(hsv[:,:,0]+dh)%180
    out[:,:,1]=np.clip(hsv[:,:,1]*(0.4+0.6*th[1]/255+0.0),0,255)
    rgb_new=cv2.cvtColor(out.astype(np.uint8),cv2.COLOR_HSV2BGR).astype(np.float32)
    return col*(1-w[...,None])+rgb_new*w[...,None]
def eye_mask(img, e, grow=10):
    """the painted eye with its liner and lashes: pixels near the eye that are far from the fur colour around it"""
    H, W = img.shape[:2]; x, y, rx, ry = e
    lab = cv2.cvtColor(img, cv2.COLOR_BGR2LAB).astype(np.float32)
    ring = cv2.ellipse(np.zeros((H, W), np.uint8), (x, y), (rx + 48, ry + 48), 0, 0, 360, 1, -1) - \
           cv2.ellipse(np.zeros((H, W), np.uint8), (x, y), (rx + 30, ry + 30), 0, 0, 360, 1, -1)
    fur = lab[ring > 0]
    med = np.median(fur, 0); spread = np.percentile(np.abs(fur - med).sum(1), 80)
    d = np.abs(lab - med).sum(1 if False else 2)
    search = cv2.ellipse(np.zeros((H, W), np.uint8), (x, y), (rx + 34, ry + 34), 0, 0, 360, 1, -1)
    m = ((d > spread * 1.6 + 12) & (search > 0)).astype(np.uint8)
    m |= cv2.ellipse(np.zeros((H, W), np.uint8), (x, y), (rx - 4, ry - 4), 0, 0, 360, 1, -1)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
    n, lb, st, _ = cv2.connectedComponentsWithStats(m)
    m = (lb == lb[y, x]).astype(np.uint8)
    cn, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    f = np.zeros_like(m); cv2.drawContours(f, cn, -1, 1, -1)
    return cv2.dilate(f, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * grow + 1,) * 2))
def membrane(sub, m, iters_small=600, iters=300):
    """smooth fill of the pixels in m from the pixels round them (Laplace relaxation, coarse then fine)"""
    h, w = m.shape
    out = cv2.inpaint(np.clip(sub, 0, 255).astype(np.uint8), m.astype(np.uint8), 5, cv2.INPAINT_TELEA).astype(np.float32)
    s = 4
    small = cv2.resize(out, (w // s, h // s), interpolation=cv2.INTER_AREA)
    ms = cv2.resize(m.astype(np.uint8), (w // s, h // s), interpolation=cv2.INTER_NEAREST) > 0
    ms = cv2.dilate(ms.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    for _ in range(iters_small):
        b = cv2.blur(small, (3, 3)); small[ms] = b[ms]
    up = cv2.resize(small, (w, h), interpolation=cv2.INTER_CUBIC)
    mm = cv2.dilate(m.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
    out[mm] = up[mm]; out[~m] = sub[~m]
    for _ in range(iters):
        b = cv2.blur(out, (3, 3)); out[m] = b[m]
    return out

def smooth_fill(img, hole, margin=60, two_tone=False):
    """fill `hole` with a smooth membrane from its edge (no streaks), then add fine fur grain like the fur around it.
    two_tone: the fur round the hole is two colours with a clear edge (Cocoa's black and white), so each colour is
    filled on its own and the edge is carried across instead of blurring into grey"""
    H, W = hole.shape
    ys, xs = np.where(hole)
    X0, Y0 = max(xs.min() - margin, 0), max(ys.min() - margin, 0); X1, Y1 = min(xs.max() + margin, W), min(ys.max() + margin, H)
    sub = img[Y0:Y1, X0:X1].astype(np.float32); m = hole[Y0:Y1, X0:X1] > 0
    h, w = m.shape
    if two_tone:
        lum = sub.mean(2)
        ringk = (cv2.dilate(m.astype(np.uint8), np.ones((31, 31), np.uint8)) > 0) & ~m
        thr, _ = cv2.threshold(np.clip(lum[ringk], 0, 255).astype(np.uint8).reshape(-1, 1), 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
        light = (cv2.GaussianBlur(lum, (0, 0), 2) > thr) & ~m
        # which colour each hole pixel takes: the light/dark map carried smoothly across the hole, with a soft edge
        side = membrane(np.dstack([light.astype(np.float32) * 255] * 3), m, 800, 400)[..., 0] / 255
        side = np.clip((cv2.GaussianBlur(side, (0, 0), 2) - 0.5) * 5 + 0.5, 0, 1)
        out_l = membrane(sub, m | ~light, 1500, 600)
        out_d = membrane(sub, m | light, 1500, 600)
        out = sub.copy()
        out[m] = (out_l * side[..., None] + out_d * (1 - side[..., None]))[m]
    else:
        out = membrane(sub, m)
    # fur grain matched to the ring of fur round the hole
    ring = (cv2.dilate(m.astype(np.uint8), np.ones((41, 41), np.uint8)) > 0) & ~(cv2.dilate(m.astype(np.uint8), np.ones((11, 11), np.uint8)) > 0)
    hp = sub - cv2.GaussianBlur(sub, (0, 0), 2.5)
    lum = hp.mean(2)
    # robust spread, so whiskers crossing the ring don't make the grain coarse
    sd = float(1.4826 * np.median(np.abs(lum[ring] - np.median(lum[ring])))) if ring.sum() > 50 else 3.0
    rng = np.random.default_rng(7)
    n = rng.standard_normal((h, w)).astype(np.float32)
    n = cv2.GaussianBlur(n, (0, 0), sigmaX=0.8, sigmaY=2.4)
    n = n / (n.std() + 1e-6) * sd
    mf = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 3)
    grain = np.dstack([n] * 3) * (out / np.maximum(out.mean(2, keepdims=True), 1))
    out = out + grain * mf[..., None]
    res = img.astype(np.float32).copy()
    blend = cv2.GaussianBlur(cv2.dilate(m.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(np.float32), (0, 0), 2)[..., None]
    res[Y0:Y1, X0:X1] = sub * (1 - blend) + out * blend
    return np.clip(res, 0, 255).astype(np.uint8)
