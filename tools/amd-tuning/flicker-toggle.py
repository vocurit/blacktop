# One-frame flicker finder for a screen recording: extract frames first
#   ffmpeg -i rec.mp4 -vf scale=1270:-2 frames/%04d.png ; python flicker-toggle.py frames
# Lists frames whose 16x16 blocks differ from BOTH neighbours while the neighbours agree
# (score, index, file, x, y). Then lay out 5+ consecutive frames side by side to classify.
import glob,numpy as np,sys
from PIL import Image
fs=sorted(glob.glob(sys.argv[1]+'/*.png'))
fr=[];names=[]
prev=None
for f in fs:
    a=np.asarray(Image.open(f).convert('L'),dtype=np.float32)
    if prev is not None and np.abs(a-prev).mean()<0.4: continue  # duplicate frame
    fr.append(a);names.append(f);prev=a
print('unique frames',len(fr))
B=16
res=[]
for k in range(1,len(fr)-1):
    p,c,n=fr[k-1],fr[k],fr[k+1]
    t=np.minimum(np.abs(c-p),np.abs(c-n))-np.abs(p-n)  # differs from both neighbours, neighbours agree
    t=np.clip(t,0,None)[30:]  # skip title bar
    h,w=t.shape; t=t[:h//B*B,:w//B*B].reshape(h//B,B,w//B,B).mean(axis=(1,3))
    i=np.unravel_index(t.argmax(),t.shape)
    res.append((float(t.max()),k,names[k][-8:-4],int(i[1]*B),int(i[0]*B+30)))
for r in sorted(res,reverse=True)[:25]: print([round(r[0],1)]+list(r[1:]))
