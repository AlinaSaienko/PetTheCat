"""Draws the pet screen the way the app does (same formulas as CatArt.roomFrame, CozyLayout, CozyBedFront,
drawGlowCat + TailBend), so layouts can be checked without a simulator."""
import re, math, numpy as np, cv2
R='/home/user/petthecat/'
cat_src=open(R+'Catalog.swift').read(); shop=open(R+'ShopView.swift').read(); glow=open(R+'GlowArt.swift').read()
ITEMS={m.group(1):(m.group(2),float(m.group(3))) for m in re.finditer(r'CozyItem\(id: "(\w+)", name: "[^"]+", spot: \.(\w+), price: \d+, aspect: ([\d.]+)\)',cat_src)}
BEDS={}
for m in re.finditer(r'"(\w+)": Bed\((?:cx: ([\d.]+), )?seat: ([\d.]+), hole: (nil|ellipse\(([\d., ]+)\)), width: ([\d.]+)(, solid: true)?\)',shop):
    BEDS[m.group(1)]=dict(cx=float(m.group(2) or 0.5),seat=float(m.group(3)),hole=[float(v) for v in m.group(5).split(',')] if m.group(5) else None,width=float(m.group(6)),solid=bool(m.group(7)))
P={}
for m in re.finditer(r'"(\w+)": Painted\(eyes: .*?hinge: \(([\d.]+), ([\d.]+)\)',glow,re.S): P[m.group(1)]=(float(m.group(2)),float(m.group(3)))
def load(path):
    a=cv2.imread(path,cv2.IMREAD_UNCHANGED)
    if a.shape[2]==3: a=np.dstack([a,np.full(a.shape[:2],255,np.uint8)])
    return a.astype(np.float32)/255
def art(n):
    import glob; f=glob.glob(f'{R}Assets.xcassets/{n}.imageset/*')
    f=[x for x in f if not x.endswith('.json')][0]; return load(f)
def layer(cat,part): return load(f'{R}GlowArt.xcassets/paint_{cat}_{part}.imageset/paint_{cat}_{part}.png')
def over(dst,src,x,y,w,h,mask=None):
    w,h=int(round(w)),int(round(h))
    if w<=0 or h<=0: return
    im=cv2.resize(src,(w,h),interpolation=cv2.INTER_AREA)
    a=im[...,3:].copy()
    if mask is not None: a=a*mask[...,None]
    x,y=int(round(x)),int(round(y)); H,W=dst.shape[:2]
    x0,y0=max(x,0),max(y,0); x1,y1=min(x+w,W),min(y+h,H)
    if x1<=x0 or y1<=y0: return
    s=(slice(y0-y,y1-y),slice(x0-x,x1-x)); d=(slice(y0,y1),slice(x0,x1))
    dst[d]=dst[d]*(1-a[s])+im[s][...,:3]*a[s]
def room_frame(W,H): return min(W*0.75,H*0.44), H*0.64
def frame(iid,W,H,bed=None):
    spot,asp=ITEMS[iid]; u,fl=room_frame(W,H); mid=W/2
    if spot=='bed':
        b=BEDS[iid]; fw=b['width']*u; fh=fw/asp; return (mid-b['cx']*fw, fl-b['seat']*fh, fw, fh)
    catTop=fl-0.97*u
    bf=frame(bed,W,H) if bed else None
    def fit(mw,mh):
        fw=mw; fh=fw/asp
        if fh>mh: fh=mh; fw=fh*asp
        return fw,fh
    # the cat's paws reach about 0.10u below its floor line; a bed's bottom edge is lower still
    under=max(fl+0.10*u, (bf[1]+bf[3]) if bf else 0)+0.012*H
    last=H*0.875
    if spot=='wall':
        bottom=min(catTop, bf[1] if bf else catTop)-0.012*H; top=max(H*0.13,bottom-0.17*H); fw,fh=fit(W*0.56,bottom-top); return (mid-fw/2,bottom-fh,fw,fh)
    if spot=='climb':
        right=W*0.31
        if bf: right=min(right,max(W*0.20,bf[0]+0.06*bf[2]))
        fw,fh=fit(right-0.01*W,H*0.36); return (0.01*W, fl-0.24*u-fh, fw, fh)
    if spot=='floor':
        fw,fh=fit(W*0.30,min(H*0.16,last-under)); return (W*0.97-fw, under, fw, fh)
    if spot=='toy':
        big=iid in ('bag','track'); fw,fh=fit(W*(0.38 if big else 0.22),min(H*(0.15 if big else 0.10),last-under)); return (W*0.03, max(under, fl+0.13*H-fh), fw, fh)
def bed_front_mask(iid,w,h):
    b=BEDS[iid]
    if not b['hole']: return None
    cx,cy,rx,ry=b['hole']; m=np.zeros((h,w),np.float32); rx=max(rx,0.37/b['width'])
    arc=[(cx*w+rx*w*math.cos(a),cy*h+ry*h*math.sin(a)) for a in np.linspace(math.pi,0,25)]
    if b['solid']:
        cv2.fillPoly(m,[np.int32([(0,h),(0,cy*h)]+arc+[(w,cy*h),(w,h)])],1.0); return cv2.GaussianBlur(m,(0,0),1.5)
    pts=[(cx*w-rx*w,h)]+arc+[(cx*w+rx*w,h)]
    cv2.fillPoly(m,[np.int32(pts)],1.0)
    return cv2.GaussianBlur(m,(0,0),1.5)
def tail_bend(tail,body,hinge_px,amp,phase):
    """TailBend: weights from distance to the body along the tail, wave from base to tip"""
    n=80; ba=cv2.resize(body[...,3],(n,n),interpolation=cv2.INTER_AREA); ta=cv2.resize(tail[...,3],(n,n),interpolation=cv2.INTER_AREA)
    src=np.where(ba>90/255,0,255).astype(np.uint8)
    d=cv2.distanceTransform(src,cv2.DIST_L2,3)
    tip=max(d[ta>60/255].max() if (ta>60/255).any() else 0, 10/4)
    wgt=np.clip((d-0.5)/tip,0,1)
    S=tail.shape[0]; wf=cv2.resize(wgt,(S,S),interpolation=cv2.INTER_LINEAR)
    t=-amp*(0.40*wf*math.sin(phase)+0.60*wf*wf*np.sin(phase-1.9*wf))
    yy,xx=np.mgrid[0:S,0:S].astype(np.float32); dx=xx-hinge_px[0]; dy=yy-hinge_px[1]
    c,s=np.cos(t),np.sin(t)
    mx=hinge_px[0]+dx*c-dy*s; my=hinge_px[1]+dx*s+dy*c
    return cv2.remap(tail,mx.astype(np.float32),my.astype(np.float32),cv2.INTER_LINEAR,borderValue=0)
def shadow(img,x,y,w,h):
    H,W=img.shape[:2]; m=np.zeros((H,W),np.float32)
    cv2.ellipse(m,(int(x+w/2),int(y+h-w*0.02)),(int(w*0.41),int(max(2,w*0.05))),0,0,360,1,-1)
    m=cv2.GaussianBlur(m,(0,0),max(2,w*0.03))*0.22
    img[:]=img*(1-m[...,None])+np.array([0x18,0x20,0x5A])[None,None,:]/255*m[...,None]
def scene(cat,items,room=None,W=440,H=956,phase=0.0,amp=0.16*0.55,cozy=True,chrome=True):
    img=np.full((H,W,3),(0.902,0.941,0.969),np.float32)[...,::-1].copy()  # cream
    img[:]=np.array([247,241,233])[::-1]/255
    if room:
        r=art('room_'+room); sc=max(W/r.shape[1],H/r.shape[0]); rw,rh=r.shape[1]*sc,r.shape[0]*sc
        over(img,r,(W-rw)/2,(H-rh)/2,rw,rh)
    bedid=next((i for i in items if ITEMS[i][0]=='bed'),None)
    order=['wall','climb','bed','floor']
    for sp in order:
        for i in items:
            if ITEMS[i][0]==sp:
                x,y,w,h=frame(i,W,H,bedid)
                if sp in ('floor',) or (sp=='climb' and i!='hammock'): shadow(img,x,y,w,h)
                over(img,art('cozy_'+i),x,y,w,h)
    u,fl=room_frame(W,H) if cozy else (min(W*0.88,H*0.55),H*0.72)
    k=u/220; ox=W/2-10*k
    fx,fy=ox-160*k,fl-272*k; fs=320*k
    tail=layer(cat,'tail'); body=layer(cat,'body')
    hx,hy=P[cat]; S=tail.shape[0]; hp=((hx+60)/320*S,(hy+30)/320*S)
    tb=tail_bend(tail,body,hp,amp,phase)
    # floor shadow
    sh=np.zeros((H,W),np.float32)
    if not any(ITEMS[i][0]=="bed" for i in items): cv2.ellipse(sh,(int(ox+(2-100)*k+104*k),int(fl+(240-242)*k+10*k)),(int(104*k),int(10*k)),0,0,360,1,-1)
    sh=cv2.GaussianBlur(sh,(0,0),4*k)*0.2; img=img*(1-sh[...,None])+np.array([0x20,0x30,0x7A])[None,None,:]/255*sh[...,None]
    for L in (tb,body,layer(cat,'eyes'),layer(cat,'mouth')): over(img,L,fx,fy,fs,fs)
    for i in items:
        if ITEMS[i][0]=='bed':
            x,y,w,h=frame(i,W,H); m=bed_front_mask(i,int(round(w)),int(round(h)))
            if m is not None: over(img,art('cozy_'+i),x,y,w,h,mask=m)
    for i in items:
        if ITEMS[i][0]=='toy':
            x,y,w,h=frame(i,W,H,bedid); shadow(img,x,y,w,h); over(img,art('cozy_'+i),x,y,w,h)
    if chrome:
        def pill(x0,y0,x1,y1,col=(0.85,0.82,0.78)):
            cv2.rectangle(img,(int(x0),int(y0)),(int(x1),int(y1)),col,-1)
        for cx_,cy_ in [(32,72),(32,122),(W-32,72)]: cv2.circle(img,(cx_,cy_),22,(0.80,0.84,0.88),-1)
        pill(70,60,W-70,84); pill(0,H*0.905,W,H*0.955)
    return (np.clip(img,0,1)*255).astype(np.uint8)
