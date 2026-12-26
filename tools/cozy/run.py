import sys; sys.path.insert(0,'.')
from scene import *
import cv2,numpy as np
cfg=[('ginger',['donut'],None),('black',[],None),('frost',['donut','tunnel','plant','lights','mouse'],'sunny'),
     ('white',['basket','tree','lamp','bunting','yarn'],'cabin'),('cocoa',['cloud','post','shelf','clock','feather'],'attic'),
     ('siamese',['box','hammock','fountain','frame','fish'],'balcony'),('blue',['donut','tree','bowl','lights','jingle'],'sunny'),
     ('elf',['teacup','tunnel','fishrug','bunting','carrot'],'cabin'),('midnight',['sofa','post','starcushion','clock','robot'],'attic'),
     ('greytabby',['strawberry','hammock','plant','frame','springs'],'balcony'),('gingerbread',['heatpad','tree','lamp','lights','bag'],'sunny'),
     ('reindeer',['donut'],None)]
tiles=[];zo=[]
for j,(cat,items,room) in enumerate(cfg):
    im=scene(cat,items,room,cozy=bool(items or room),phase=j*0.9)
    tiles.append(cv2.resize(im,(330,717),interpolation=cv2.INTER_AREA))
    beds=[i for i in items if ITEMS[i][0]=='bed']
    if beds:
        for ph in (0.0,1.6,3.2):
            z=scene(cat,beds,None,phase=ph,amp=0.16*0.55,chrome=False)
            zo.append(cv2.resize(z[int(956*0.28):int(956*0.83),:],(220,int(220*0.55*956/440))))
rows=[np.concatenate(tiles[i:i+4],1) for i in range(0,12,4)]
cv2.imwrite('/home/user/pc/dbg/sim_all.jpg',np.concatenate(rows,0),[cv2.IMWRITE_JPEG_QUALITY,85])
zr=[np.concatenate(zo[i:i+6],1) for i in range(0,len(zo)-len(zo)%6,6)]
cv2.imwrite('/home/user/pc/dbg/sim_beds.jpg',np.concatenate(zr,0),[cv2.IMWRITE_JPEG_QUALITY,85])
