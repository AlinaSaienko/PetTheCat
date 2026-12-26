import sys, cv2, numpy as np
L='/home/user/pc/layers/'
def ld(n,p): return cv2.imread(f'{L}paint_{n}_{p}.png',cv2.IMREAD_UNCHANGED).astype(np.float32)/255
def over(dst,src):
    a=src[...,3:4]; return dst*(1-a)+src[...,:3]*a
out=[]
for n in sys.argv[1:]:
    row=[]
    for face in [('eyes','mouth'),('purr','mouth'),('eyes','meow'),('shush_eyes','shush_mouth'),('tailtint',)]:
        bg=np.ones((1280,1280,3),np.float32)*0.78
        t=ld(n,'tail'); b=ld(n,'body')
        if face==('tailtint',):
            tt=t.copy(); tt[...,:3]=tt[...,:3]*0.5+np.array([0,0,1])*0.5
            img=over(over(bg,tt),b)
        else:
            img=over(over(bg,t),b)
            for f in face: img=over(img,ld(n,f))
        row.append(cv2.resize((img*255).astype(np.uint8),(320,320),interpolation=cv2.INTER_AREA))
    out.append(np.concatenate(row,1))
cv2.imwrite('/home/user/pc/dbg/prev.png',np.concatenate(out,0))
