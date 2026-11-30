# bake.py - render.c's linear pictures -> the 8 bit light layers the script composes on the device
# python3 bake.py <dir of rNN_S_gG.f32, 768x256> <images dir>
import sys, numpy as np
SRC,OUT=sys.argv[1:3]
def load(n,s,g): return np.fromfile(f'{SRC}/r{n:02d}_{s}_g{g}.f32',np.float32).reshape(256,768)
def down(x,k): h,w=x.shape; return x[:h//k*k,:w//k*k].reshape(h//k,k,w//k,k).mean((1,3))
def blur(x): p=np.pad(x,1,'edge'); return (p[:-2,1:-1]+p[2:,1:-1]+p[1:-1,:-2]+p[1:-1,2:]+4*x)/8
def pgm(name,x): open(f'{OUT}/{name}.pgm','wb').write(b'P5\n%d %d\n255\n'%(x.shape[1],x.shape[0])+x.astype(np.uint8).tobytes())
quad=[[],[],[]]; wall=[[],[],[]]
for n in range(1,17):
    for g in range(3):
        base=load(n,0,g); k=np.percentile(base,96)+1e-6; lo=np.percentile(base,3)*.75
        for s in (0,1):
            y=np.clip((load(n,s,g)-lo)/(k-lo),0,None); y=np.clip(y*(1+y/9)/(1+y*.45),0,1)
            d=np.sqrt(down(y,4)); d=np.clip(d+.55*(d-blur(d)),0,1); pgm(f'room_{n:02d}_{s}{"abc"[g]}',np.round(d*255))
            if s==0:
                q=down(d[:,32:160],2); q=np.clip(q+.4*(q-blur(q)),0,1); quad[g].append(np.round(q*255)); w=down(d[:,32:160],4); w=np.clip(w+.5*(w-blur(w)),0,1); wall[g].append(np.round(w*255))
for g in range(3): pgm('quad_'+'abc'[g],np.vstack(quad[g])); pgm('wall_'+'abc'[g],np.vstack(wall[g]))
