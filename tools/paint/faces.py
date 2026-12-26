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
