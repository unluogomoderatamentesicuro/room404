# scenes.py - the sixteen rooms, described for render.c
# light groups: 0 the room's own lamps, 1 the infrared lamp of the camera, 2 everything else (moon, pilot lights, doors)
# alt=1: the same room when something in it is not where it was
import math, random

class Scene:
    def __init__(s): s.o=[]; s.m={}; s.fog=.02; s.camera=None
    def mat(s,a,pat=0,sc=1,b=0,spec=0,rough=.1,em=0,grp=0):
        k=(a,pat,sc,b,spec,rough,em,grp)
        if k not in s.m: s.m[k]=len(s.m); s.o.append('mat %g %d %g %g %g %g %g %d'%k)
        return s.m[k]
    def box(s,m,x,y,z,w,h,d,r=0):           # centre x,z; base y; sizes
        s.o.append('box %d %g %g %g %g %g %g %g'%(m,x,y+h/2,z,w/2,h/2,d/2,r))
    def cyl(s,m,ax,x,y,z,r,l,rot=0): s.o.append('cyl %d %d %g %g %g %g %g %g'%(m,ax,x,y,z,r,l/2,rot))
    def sph(s,m,x,y,z,r): s.o.append('sph %d %g %g %g %g'%(m,x,y,z,r))
    def light(s,g,x,y,z,I,j=(.1,.02,.1),to=None,ci=-2,co=-2):
        t=to or (x,y-1,z); s.o.append('light %d %g %g %g %g %g %g %g %g %g %g %g %g'%(g,x,y,z,*j,I,*t,ci,co))
    def cam(s,x,y,z,tx,ty,tz,f=44):
        s.camera=(x,y,z); s.o.append('cam %g %g %g %g %g %g %g'%(x,y,z,tx,ty,tz,f))
        s.light(1,x+.3,y+.12,z+.1,30,(.03,.03,.03),(tx,ty-.2,tz),.97,.68)
    def shell(s,w,h,d,wall,floor,ceil,T=.2,back=True,front=True,left=True,right=True):
        s.box(floor,0,-T,d/2,w+2*T,T,d+2*T); s.box(ceil,0,h,d/2,w+2*T,T,d+2*T)
        if back: s.box(wall,0,0,d+T/2,w+2*T,h,T)
        if front: s.box(wall,0,0,-T/2,w+2*T,h,T)
        if left: s.box(wall,-w/2-T/2,0,d/2,T,h,d+2*T)
        if right: s.box(wall,w/2+T/2,0,d/2,T,h,d+2*T)
    def tube(s,x,y,z,l,ax='x',I=14,on=1):   # a neon fitting
        body=s.mat(.6); em=s.mat(.9,em=6 if on else 0,grp=0)
        w,d=(l,.22) if ax=='x' else (.22,l)
        s.box(body,x,y,z,w,.07,d); s.box(em,x,y-.06,z,w*.94 if ax=='x' else .1,.05,d*.94 if ax=='z' else .1)
        if on: s.light(0,x,y-.12,z,I,(w*.45 if ax=='x' else .04,.01,d*.45 if ax=='z' else .04))
    def door(s,x,z,face,w=.95,h=2.1,ang=0,m=None,frame=None,hinge=-1):
        # face 'z' lies in a wall facing the camera, 'x' in a side wall
        m=m if m is not None else s.mat(.34); fr=frame if frame is not None else s.mat(.2); t=.05
        r=0 if face=='z' else 90
        def put(mm,dx,y,dz,ww,hh,dd,rr=0):
            if face=='z': s.box(mm,x+dx,y,z+dz,ww,hh,dd,rr)
            else: s.box(mm,x+dz,y,z+dx,dd,hh,ww,rr)
        put(fr,-w/2-.05,0,0,.1,h+.1,.14); put(fr,w/2+.05,0,0,.1,h+.1,.14); put(fr,0,h,0,w+.2,.1,.14)
        if ang==0:
            put(m,0,0,0,w,h,t); put(s.mat(.75,spec=.5),hinge*-w*.38,1.0,-.06 if face=='z' else 0,.12,.04,.16)
        else:
            put(s.mat(.012),0,0,.03,w,h,.02)
            a=math.radians(ang); cx=hinge*w/2-hinge*math.cos(a)*w/2; cz=-math.sin(a)*w/2
            s.box(m,x+cx,0,z+cz,w,h,t,hinge*ang) if face=='z' else s.box(m,x+cz*(1 if x<0 else 1)*(-1 if x<0 else 1),0,z+cx,t,h,w,hinge*(ang if x>0 else -ang))
    def text(s): return ('fog %g\n'%s.fog)+'\n'.join(s.o)+'\n'

def chair(s,x,z,r=0,m=None,arms=False):
    m=m if m is not None else s.mat(.16); a=math.radians(r)
    def p(dx,dz): return x+dx*math.cos(a)+dz*math.sin(a), z-dx*math.sin(a)+dz*math.cos(a)
    s.box(m,x,.44,z,.46,.06,.46,r); bx,bz=p(0,.22); s.box(m,bx,.6,bz,.44,.46,.05,r)
    for dx in(-.2,.2):
        for dz in(-.2,.2): q=p(dx,dz); s.cyl(m,1,q[0],.22,q[1],.016,.44)
    for dx in(-.2,.2): q=p(dx,.22); s.cyl(m,1,q[0],.55,q[1],.014,.3)

def table(s,m,x,z,w,d,h=.74,r=0,leg=None):
    s.box(m,x,h-.04,z,w,.04,d,r); leg=leg if leg is not None else m
    for dx in(-1,1):
        for dz in(-1,1): s.box(leg,x+dx*(w/2-.05),0,z+dz*(d/2-.05),.05,h-.04,.05)

def reception(alt):
    s=Scene(); W,H,D=10,3.4,9; s.fog=.03
    wall=s.mat(.5,4,1.6,.3); fl=s.mat(.62,1,.6,.22,.12,.06); ce=s.mat(.55,2,.6,.3)
    s.shell(W,H,D,wall,fl,ce,back=False)
    # glass front with the night behind
    for i in range(6): s.box(s.mat(.1),-5+i*2,0,D,.1,H,.12)
    s.box(s.mat(.1),0,2.35,D,10,.08,.12); s.box(s.mat(.1),0,0,D,10,.1,.12)
    s.box(s.mat(.06,em=.055,grp=2),0,-1,D+6,40,12,.1); s.light(2,2.6,3.6,D+3.2,150,(.5,.5,.1),(0,0,4),.2,-.4)
    for i in range(5): s.cyl(s.mat(.02),1,-6+i*3.1,3,D+4.4,.09+.03*(i%2),9)
    dk=s.mat(.3,3,.25,.14); top=s.mat(.55,spec=.15,rough=.1)
    s.box(dk,1.7,0,4.6,3.6,1.06,.5); s.box(top,1.7,1.06,4.6,3.8,.06,.7); s.box(dk,3.4,0,5.6,.5,1.06,1.6); s.box(top,3.4,1.06,5.6,.65,.06,1.8)
    ph=s.mat(.05,spec=.1); s.box(ph,1.0,1.12,4.5,.26,.07,.26,12); s.box(ph,1.0 if not alt else 1.32,1.2 if not alt else 1.13,4.46 if not alt else 4.3,.3,.06,.07,12 if not alt else 62)
    s.box(s.mat(.7),2.3,1.12,4.55,.4,.015,.3,-10); s.box(s.mat(.6),2.0,1.12,4.35,.3,.012,.22,25)
    chair(s,2.2,5.9,200 if not alt else 110)
    so=s.mat(.14); s.box(so,-3.7,0,6.2,.85,.42,2.6); s.box(so,-4.1,.42,6.2,.25,.45,2.6)
    table(s,s.mat(.3),-2.4,6.2,.7,1.2,.4); s.box(s.mat(.65),-2.4,.4,6.0,.3,.02,.25,20)
    s.cyl(s.mat(.1),1,-4.3,.25,8.2,.25,.5); 
    for i in range(9): s.cyl(s.mat(.1),1,-4.3+.28*math.cos(i*2.4),.9+.06*(i%4),8.2+.25*math.sin(i*2.4),.018,1.0)
    s.cyl(s.mat(.75),2,-2.2,2.55,.05,.28,.06)
    s.cyl(s.mat(.8),0,4.96,2.35,3.2,.3,.06); s.cyl(s.mat(.05),0,4.92,2.35,3.2,.02,.06); s.box(s.mat(.04),4.91,2.35,3.2,.02,.22,.02); s.box(s.mat(.04),4.91,2.34,3.28,.02,.02,.16)
    s.box(s.mat(.3),4.9,.0,7.4,.18,1.7,1.0); s.box(s.mat(.7,em=.5,grp=2),4.8,.5,7.4,.02,.9,.8)
    s.door(-5,3.2,'x',ang=0 if not alt else 40)
    s.tube(1.6,3.3,4.2,1.5,'x',20)
    s.cam(-4.2,3.0,.4,.5,.75,6.0,37); return s

def security(alt):
    s=Scene(); W,H,D=6,2.7,4.6; s.fog=.05
    s.shell(W,H,D,s.mat(.3,4,1.2,.2),s.mat(.14,4,.2,.1),s.mat(.35,2,.6,.2))
    dk=s.mat(.2); pn=s.mat(.12)
    s.box(dk,.2,0,4.0,5.0,.76,.9); s.box(pn,.2,.76,4.2,5.0,.05,.6)
    rng=random.Random(4)
    for r in range(3):
        for c in range(5):
            x=-1.75+c*.98; y=.92+r*.56; s.box(s.mat(.09),x,y,4.38,.9,.52,.42)
            g=[.9,.6,1.2,.35,.8,.5,1.0,.0,.7,1.1,.4,.85,.6,.95,.3][r*5+c]
            if alt and r==1 and c==2: g=2.6
            s.box(s.mat(.5,em=g,grp=2) if g else s.mat(.03,spec=.1),x,y+.06,4.15,.72,.4,.02)
            if g>.5:
                s.box(s.mat(.04,em=g*.25,grp=2),x+rng.uniform(-.15,.15),y+.08,4.13,.16+.1*rng.random(),.2,.01)
                s.box(s.mat(.04,em=g*.45,grp=2),x+rng.uniform(-.25,.25),y+.08,4.135,.08,.3,.01)
            if g: s.light(2,x,y+.25,4.0,.8*g,(.25,.15,.01),(x,y,0),.3,-.4)
    for i in range(16): s.box(s.mat(.4 if i%3 else .7,em=.0),-2.0+i*.14,.82,3.82,.07,.03,.07)
    s.cyl(s.mat(.1),1,1.6,.85,3.75,.02,.3); s.sph(s.mat(.1),1.6,1.02,3.7,.04)
    s.box(s.mat(.6),-.9,.82,3.75,.3,.012,.22,15); s.cyl(s.mat(.7),1,.95,.87,3.72,.04,.1)
    chair(s,.1 if not alt else 1.5,2.9 if not alt else 2.3,180 if not alt else 250,s.mat(.1))
    # tape racks
    s.box(s.mat(.1),-2.72,0,2.6,.5,2.3,1.4)
    for j in range(3):
        for k in range(3):
            s.cyl(s.mat(.45,spec=.3),0,-2.45,1.62-j*.6,2.2+k*.42,.16,.04); s.cyl(s.mat(.08),0,-2.43,1.62-j*.6,2.2+k*.42,.05,.05)
        s.box(s.mat(.8,em=.8,grp=2),-2.45,1.36-j*.6,2.4,.03,.03,.3)
    s.box(s.mat(.25),2.75,0,1.6,.4,1.4,.6); s.door(3,2.9,'x',ang=0 if not alt else 55)
    s.box(s.mat(.5),2.97,1.2,1.6,.02,.8,1.1); 
    for i in range(6): s.box(s.mat(.8),2.95,1.3+.1*i,1.3+.12*(i%4),.01,.07,.14)
    s.tube(.2,2.62,2.2,1.2,'x',9)
    s.cam(-1.9,2.35,.2,.0,1.05,3.9,40); return s

def laboratory(alt):
    s=Scene(); W,H,D=9,3,7.5; s.fog=.02
    s.shell(W,H,D,s.mat(.62,2,.2,.4),s.mat(.6,1,.3,.4,.08,.08),s.mat(.6,2,.6,.35))
    b=s.mat(.5); top=s.mat(.08,spec=.18,rough=.06)
    for z in (3.2,5.4):
        s.box(b,.4,0,z,4.6,.84,.8); s.box(top,.4,.84,z,4.8,.06,.95)
        for i in range(5): s.box(s.mat(.4),-1.5+i*.95,.15,z-.41,.8,.6,.02)
        s.box(s.mat(.3),.4,1.3,z,4.4,.04,.25); s.cyl(s.mat(.4),1,-1.7,1.1,z,.02,.5); s.cyl(s.mat(.4),1,2.5,1.1,z,.02,.5)
    g=s.mat(.75,spec=.45,rough=.02); rng=random.Random(9)
    for z in (3.2,5.4):
        for i in range(9):
            x=-1.6+i*.5+rng.uniform(-.1,.1)
            if alt and z==3.2 and i in (3,4): continue
            h=rng.choice([.12,.2,.28]); r=rng.choice([.035,.05,.07]); zz=z+rng.uniform(-.25,.2)
            if i%3==0: s.sph(g,x,.9+r*1.4,zz,r*1.4); s.cyl(g,1,x,.9+r*2.8+.06,zz,.018,.14)
            else: s.cyl(g,1,x,.9+h/2,zz,r,h)
        for i in range(8): s.cyl(g,1,-1.4+i*.5,1.4,z,.04,.14)
    if alt: s.cyl(g,0,-.05,.95,2.95,.05,.28,30)
    s.box(s.mat(.14),2.1,.9,3.2,.3,.36,.35); s.cyl(s.mat(.14),1,2.1,1.35,3.1,.05,.3,0)  # microscope
    s.box(s.mat(.45),-4.0,0,5.6,.9,2.4,2.2); s.box(s.mat(.15,spec=.2,rough=.02),-3.53,1.0,5.6,.02,.9,1.8); s.box(s.mat(.5,em=.35,grp=2),-3.95,1.05,5.6,.05,.8,1.6)
    s.light(2,-3.3,1.6,5.6,3,(.05,.3,.6),(0,1,5.6),.2,-.5)
    s.box(s.mat(.65),3.9,0,6.6,.8,1.9,.8); s.box(s.mat(.4,em=1.2,grp=2),3.5,1.5,6.35,.02,.05,.08)
    s.door(1.6,7.45,'z',ang=0 if not alt else 35); s.box(s.mat(.65,em=.3,grp=2),1.6,1.3,7.4 if not alt else 7.49,.3,.4,.03)
    s.cyl(s.mat(.6),1,3.9,.45,2.2,.28,.9); s.sph(s.mat(.6),3.9,.95,2.2,.28)
    chair(s,-.6,4.3,30,s.mat(.3)); chair(s,1.6,4.35,-20 if not alt else 80,s.mat(.3))
    s.tube(.4,2.92,4.4,2.2,'x',17)
    s.cam(-3.6,2.75,.35,.1,.85,4.6,36); return s

def archive(alt):
    s=Scene(); W,H,D=7,2.7,12; s.fog=.05
    s.shell(W,H,D,s.mat(.3,4,1,.2),s.mat(.22,4,.5,.14),s.mat(.35,2,.6,.25))
    rng=random.Random(11); sh=s.mat(.14)
    for row,x in enumerate((-2.7,-.95,1.0,2.75)):
        for z0 in (3.0,5.4,7.8,10.2):
            if row in(1,2) and z0==10.2: continue
            for y in (.1,.6,1.1,1.6,2.1): s.box(sh,x,y,z0,.5,.03,2.1)
            for dz in(-1.03,1.03): s.box(sh,x,0,z0+dz,.5,2.35,.03)
            for y in (.13,.63,1.13,1.63):
                z=z0-.95
                while z<z0+.85:
                    w=rng.choice([.09,.12,.3,.38]); h=rng.uniform(.26,.4)
                    if rng.random()<.88: s.box(s.mat(round(rng.choice([.2,.32,.45,.55,.65]),2)),x+rng.uniform(-.03,.03),y,z+w/2,.4,h,w*.93)
                    z+=w
    if alt:
        s.box(s.mat(.6),0.05,0,4.4,.32,.1,.42,30); s.box(s.mat(.7),.2,0,4.0,.21,.01,.3,70); s.box(s.mat(.7),-.15,0,3.8,.21,.012,.3,-20); s.box(s.mat(.7),.1,0,4.95,.21,.012,.3,12)
    s.box(s.mat(.3),0,0,11.2,1.0,.76,.5); s.cyl(s.mat(.1),1,.3,.9,11.1,.02,.3); s.sph(s.mat(.1),.2,1.06,11.05,.1)
    s.light(2,.15,.98,11.0,1.6 if not alt else 5,(.03,.01,.03)); 
    s.tube(0,2.6,4,1.2,'z',10); s.tube(0,2.6,8.5,1.2,'z',10)
    s.cam(-.1,2.35,.3,.05,1.15,6,38); return s

def corridor_a(alt):
    s=Scene(); W,H,D=2.6,2.6,24; s.fog=.045
    wl=s.mat(.55,4,1.5,.4); s.shell(W,H,D,wl,s.mat(.55,1,.3,.3,.14,.05),s.mat(.55,2,.6,.3))
    for sgn in(-1,1): s.box(s.mat(.16),sgn*1.29,0,12,.03,1.05,24); s.box(s.mat(.4),sgn*1.28,1.05,12,.04,.05,24)
    for i,z in enumerate((3.4,7.2,11,14.8,18.6)):
        for sgn in(-1,1):
            an=0
            if alt and i==1 and sgn==1: an=70
            s.door(sgn*1.3,z,'x',ang=an,hinge=1,m=s.mat(.28,3,.2,.18)); s.box(s.mat(.8),sgn*1.26,1.5,z-.75,.02,.14,.2)
    for i,z in enumerate((4.6,10.6,17,22.4)): s.tube(0,2.52,z,1.2,'z',10)
    s.door(0,23.9,'z',w=1.5,h=2.15); s.box(s.mat(.5,em=.8,grp=2),-.35,1.2,23.84,.3,.6,.02); s.box(s.mat(.5,em=.8,grp=2),.35,1.2,23.84,.3,.6,.02)
    s.box(s.mat(.5,em=2.4,grp=2),0,2.28,23.6,.6,.2,.05); s.light(2,0,2.2,23.3,8,(.2,.05,.02)); s.light(2,0,1.5,23.4,6,(.4,.3,.02))
    s.cyl(s.mat(.3),0,0,2.35,9,.05,2.4); s.box(s.mat(.4),1.15,0,5.2,.25,.8,.35); 
    s.cyl(s.mat(.5),1,-1.1,.35,12.6,.12,.7)
    s.cam(-.35,2.3,.25,.12,1.12,7,38); return s

def corridor_b(alt):
    s=Scene(); W,H,D=2.8,3,20; s.fog=.06
    wl=s.mat(.42,4,1.0,.25); s.shell(W,H,D,wl,s.mat(.4,6,.5,.28,.2,.04),s.mat(.4,4,1,.25),right=False)
    for i in range(6):
        z=.8+i*3.4; s.box(wl,1.5,0,z,.2,3,1.4); s.box(wl,1.5,0,z+1.7,.2,.95,2.0); s.box(wl,1.5,2.4,z+1.7,.2,.6,2.0)
        s.box(s.mat(.08),1.5,.95,z+1.7,.08,1.45,.05); s.box(s.mat(.08),1.5,1.65,z+1.7,.06,.05,2.0)
        s.box(s.mat(.1),1.36,.1,z+1.7,.12,.6,1.3)
    s.box(s.mat(.03,em=.10,grp=2),9,-2,10,.1,14,60)
    s.light(2,7.5,6.4,4.5,330,(.25,.25,.25),(0,0,10),.2,-.5); s.light(2,7.5,6.4,15,330,(.25,.25,.25),(0,0,14),.2,-.5)
    for z in(4.2,9.4,14.6): s.door(-1.4,z,'x',ang=0 if not(alt and z==9.4) else 60,hinge=1,m=s.mat(.3))
    s.box(s.mat(.4),0,0,19.6,2.8,3,.2); s.box(s.mat(.35),-.2,0,15.9,.55,.5,1.5) if not alt else s.box(s.mat(.35),.25,0,8.2,.55,.5,1.5,25)
    s.box(s.mat(.55),-.2,.5,15.9,.5,.1,1.4) if not alt else s.box(s.mat(.55),.25,.5,8.2,.5,.1,1.4,25)
    s.tube(0,2.9,3.2,1.2,'z',10); s.tube(0,2.9,9.6,1.2,'z',10); s.tube(0,2.9,16,1.2,'z',10)
    s.cam(-.75,2.5,.25,.35,1.12,7,38); return s

def boiler(alt):
    s=Scene(); W,H,D=8,3.6,7; s.fog=.09
    s.shell(W,H,D,s.mat(.3,5,.35,.15),s.mat(.22,4,.8,.1,.06,.2),s.mat(.2,4,.8,.12))
    tk=s.mat(.28,4,.5,.16,.14,.25); rv=s.mat(.2)
    s.cyl(tk,2,.6,1.5,4.9,1.15,3.4); 
    for z in(3.4,4.4,5.4,6.2): s.cyl(rv,2,.6,1.5,z,1.19,.09)
    s.cyl(s.mat(.2),2,.6,1.5,3.16,1.0,.1)
    for i in range(10): s.cyl(s.mat(.4),2,.6+.88*math.cos(i*.628),1.5+.88*math.sin(i*.628),3.1,.045,.06)
    s.box(s.mat(.24),.15,.78,3.06,.8,.5,.12); s.box(s.mat(.5,em=5,grp=2),.15,.86,2.99,.5,.07,.02); s.light(2,.15,.9,2.7,7,(.2,.04,.05)); s.box(s.mat(.4),.6,.95,2.98,.06,.2,.06)
    s.cyl(s.mat(.3),2,1.05,1.75,3.0,.06,.4); s.cyl(s.mat(.55),2,1.05,1.75,2.82,.2,.04); s.cyl(s.mat(.2),2,1.05,1.75,2.81,.15,.05)
    s.cyl(s.mat(.3),1,.75,2.62,3.3,.03,.5); s.cyl(s.mat(.78),2,.75,2.95,3.25,.2,.07); s.box(s.mat(.04),.78,2.93,3.2,.02,.16,.01,0)
    s.box(s.mat(.3),.6,0,4.9,2.0,.45,3.2)
    pm=s.mat(.35,4,.3,.2,.2,.2)
    for x,y,r in((-3.85,3.1,.12),(-3.85,2.75,.08),(-2.4,3.35,.16)): s.cyl(pm,2,x,y,4.6,r,5)
    s.cyl(pm,1,.6,3.1,5.4,.22,1.0); s.cyl(pm,0,-1.2,3.2,5.4,.16,3.6); s.cyl(pm,1,-3.0,1.4,5.4,.14,2.8); s.cyl(pm,0,2.4,2.9,6.6,.12,3.4); s.cyl(pm,1,3.6,1.5,6.4,.12,3)
    s.cyl(pm,0,0,3.35,2.0,.12,8); s.cyl(pm,1,-1.9,1.6,6.6,.09,3.2); s.cyl(pm,1,-2.2,1.6,6.6,.06,3.2)
    s.cyl(s.mat(.5),2,-3.0,1.3 if not alt else 1.3,5.15,.26,.05); s.cyl(s.mat(.15),2,-3.0,1.3,5.14,.2,.06)
    s.box(s.mat(.3),3.6,0,3.4,.6,1.7,.9); 
    for i in range(3): s.box(s.mat(.7,em=1.4 if i!=1 else .2,grp=2),3.28,1.45,3.1+.25*i,.03,.07,.07)
    s.box(s.mat(.1),-2.6,0,2.4,.9,.5,.7,20) 
    s.door(-4,3.6,'x',ang=0 if not alt else 65,hinge=1,m=s.mat(.3)); 
    if alt: s.cyl(s.mat(.4),0,-.9,.06,2.6,.04,1.2,35)
    s.tube(-1.8,3.4,3.4,1.0,'x',10); s.light(0,2.6,3.1,2.4,8,(.1,.1,.1)); s.cyl(s.mat(.8,em=5,grp=0),1,2.6,3.2,2.4,.09,.14)
    s.cam(-3.0,2.35,.3,.15,1.45,4.6,42); return s

def electrical(alt):
    s=Scene(); W,H,D=6,2.8,6.5; s.fog=.03
    s.shell(W,H,D,s.mat(.32,5,.4,.2),s.mat(.25,1,.5,.2),s.mat(.3,4,1,.2))
    rng=random.Random(3)
    def cab(x,z,face,open_=False):
        bd=s.mat(.34,spec=.06,rough=.3)
        if face=='x':
            sx=1 if x<0 else -1
            s.box(bd,x,0,z,.6,2.1,1.1); fx=x+sx*.305
            s.box(s.mat(.1) if open_ else s.mat(.24),fx,.12,z,.02,1.86,.98)
            for j in range(4):
                for k in range(3): s.box(s.mat(.6,em=rng.choice([0,0,1.5,3,.4]),grp=2),fx+sx*.015,1.55+j*.1,z-.3+k*.3,.02,.04,.05)
            for j in range(2): s.cyl(s.mat(.7),0,fx+sx*.01,1.32,z-.25+j*.5,.1,.03)
            s.box(s.mat(.6),fx+sx*.04,.8,z+.38,.07,.18,.05)
            for j in range(6): s.box(s.mat(.12),fx+sx*.012,.3+j*.06,z,.02,.025,.6)
            if open_: 
                s.box(s.mat(.24),fx+sx*.5,.12,z+.55,.98,1.86,.03,20)
                for j in range(12): s.cyl(s.mat(round(rng.uniform(.2,.7),2)),1,fx+sx*.03,1.0,z-.35+j*.06,.012,1.5)
    for i in range(4): cab(-2.65,2.0+i*1.15,'x',alt and i==1)
    for i in range(4): cab(2.65,2.0+i*1.15,'x')
    s.box(s.mat(.28),0,0,6.1,2.4,2.2,.7); 
    for i in range(9): s.box(s.mat(.1),-.9+i*.225,.3,5.74,.08,1.2,.02)
    s.box(s.mat(.8),0,1.75,5.73,.45,.3,.02); s.box(s.mat(.05),0,1.8,5.715,.06,.2,.01)
    for i in range(7): s.cyl(s.mat(.1),2,-2.4+i*.14,2.6-.02*(i%3),3.4,.04,6.4)
    for i in range(5): s.cyl(s.mat(.14),0,0,2.62,1.6+i*1.1,.035,5)
    s.box(s.mat(.4),0,0,4.6,.5,.02,.9) ; s.light(2,-1.9,1.75,3.5,.9,(.05,.1,1.4)); s.light(2,1.9,1.75,3.5,.9,(.05,.1,1.4))
    s.box(s.mat(.12),-.9,0,1.9,.4,.3,.5,15)
    s.tube(0,2.7,3.6,1.6,'z',11)
    s.cam(-.3,2.35,.25,.0,1.1,4,40); return s

def storage(alt):
    s=Scene(); W,H,D=9,4,9; s.fog=.04
    s.shell(W,H,D,s.mat(.35,5,.35,.22),s.mat(.3,4,.9,.2),s.mat(.22,7,.9,.14))
    rng=random.Random(21); cr=s.mat(.36,3,.18,.2); cb=s.mat(.42,4,.8,.34)
    def stack(x,z,n,sz,r):
        y=0
        for i in range(n):
            q=sz*rng.uniform(.85,1.05); s.box(cr if rng.random()<.6 else cb,x+rng.uniform(-.06,.06),y,z+rng.uniform(-.06,.06),q,q*.8,q,r+rng.uniform(-9,9)); y+=q*.8
    for x,z,n,sz in((-3.3,4,3,1.1),(-3.4,5.4,4,1.0),(-3.2,7.2,3,1.3),(-1.6,7.6,3,1.0),(-.3,8.1,4,.95),(1.1,7.7,2,1.2),(3.3,7.6,3,1.2),(3.5,5.8,4,.9),(3.2,4.4,2,1.1),(1.6,5.6,1,1.0),(-1.5,5.2,2,.8)): stack(x,z,n,sz,0)
    # something under a sheet
    sh=s.mat(.72,4,.4,.5); X,Z=(.35,5.4) if not alt else (-.2,3.6)
    s.box(sh,X,0,Z,1.35,.82,.72,14); s.box(sh,X+.05,.82,Z+.1,1.3,.42,.42,14); s.cyl(sh,0,X+.05,1.24,Z+.1,.05,1.3,14); s.box(sh,X,0,Z,1.5,.03,.9,20)
    for x in(-2.4,3.9): s.box(s.mat(.1),x,0,2.4,.04,2.3,.04)
    s.box(s.mat(.25),3.6,0,2.6,1.2,.12,.8); s.box(s.mat(.15),3.6,.12,2.2,1.1,.04,.04); s.cyl(s.mat(.1),1,4.1,.7,2.9,.03,1.2); s.cyl(s.mat(.1),1,3.1,.7,2.9,.03,1.2); s.cyl(s.mat(.1),0,3.6,1.3,2.9,.03,1.0)
    s.box(s.mat(.5,em=1.1,grp=2),2.2,2.6,8.98,1.5,.5,.04)
    for i in range(6): s.box(s.mat(.05),1.5+i*.28,2.55,8.95,.04,.6,.04)
    s.light(2,2.2,3.6,8.6,42,(.5,.2,.05),(.4,0,4),.4,0)
    s.door(-4.5,2.7,'x',ang=0 if not alt else 50,hinge=1)
    s.light(0,0,3.4,4.2,22,(.1,.05,.1)); s.cyl(s.mat(.2),1,0,3.62,4.2,.3,.1); s.sph(s.mat(.9,em=6,grp=0),0,3.5,4.2,.09); s.cyl(s.mat(.1),1,0,3.85,4.2,.012,.4)
    s.cam(-3.5,3.2,.4,.1,.95,5.4,38); return s

def conference(alt):
    s=Scene(); W,H,D=8,2.9,9.5; s.fog=.03
    s.shell(W,H,D,s.mat(.4,3,.8,.3),s.mat(.16,4,.15,.12),s.mat(.55,2,.6,.4))
    tb=s.mat(.2,3,.4,.14,.16,.06); s.box(tb,.2,.7,5.2,1.7,.06,5.2); s.box(s.mat(.1),.2,0,3.6,.5,.7,.5); s.box(s.mat(.1),.2,0,6.8,.5,.7,.5)
    rng=random.Random(2)
    for i in range(4):
        z=3.3+i*1.25; chair(s,-1.05,z,-90+rng.uniform(-8,8),s.mat(.12)); chair(s,1.45,z,90+rng.uniform(-8,8),s.mat(.12))
    if not alt: chair(s,.2,8.2,0,s.mat(.12)); 
    else: chair(s,-2.6,2.6,200,s.mat(.12)); chair(s,.2,8.2,0,s.mat(.12))
    s.box(s.mat(.75),0,.95,9.42,3.6,1.7,.02); s.box(s.mat(.06),0,2.65,9.4,3.8,.1,.1)
    for i in range(6): s.box(s.mat(.7),-.1+rng.uniform(-.1,.9),.76,3.2+i*.8,.21,.006,.3,rng.uniform(-30,30))
    s.box(s.mat(.1),.1,.76,4.6,.3,.16,.4); s.cyl(s.mat(.4),2,.1,.85,4.85,.05,.1); s.light(2,.1,.88,5.0,11,(.02,.02,.02),(0,1.5,9.4),.985,.955); s.light(2,0,1.7,9.2,2.2,(1.2,.6,.02),(0,1,0),.2,-.4)
    s.cyl(s.mat(.8,spec=.3),1,.5,.86,5.6,.06,.2); s.cyl(s.mat(.8),1,-.2,.81,6.2,.035,.1); s.cyl(s.mat(.8),1,.6,.81,6.9,.035,.1)
    for i in range(4): s.box(s.mat(.3),3.96,.9,2.2+i*1.9,.04,1.5,1.5); 
    for i in range(4): 
        for j in range(9): s.box(s.mat(.5),3.9,.98+j*.16,2.2+i*1.9,.04,.05,1.5)
    s.door(-4,3.4,'x',ang=0 if not alt else 50,hinge=1); s.box(s.mat(.2),-3.8,0,7.2,.4,.9,2); s.cyl(s.mat(.5),1,-3.8,1.05,7.2,.12,.3)
    s.tube(.2,2.83,4.6,1.5,'z',12)
    s.cam(-2.9,2.6,.3,.35,.9,5.8,37); return s

def medical(alt):
    s=Scene(); W,H,D=7,2.9,7; s.fog=.025
    s.shell(W,H,D,s.mat(.66,2,.18,.5),s.mat(.6,1,.35,.45,.1,.06),s.mat(.65,2,.6,.45))
    fr=s.mat(.55,spec=.25,rough=.1); X,Z=(.5,4.4)
    s.box(fr,X,.55,Z,.8,.06,2.0); s.box(s.mat(.78),X,.61,Z,.76,.14,1.9); s.box(s.mat(.85),X,.75,Z+.7,.6,.1,.4)
    if alt: s.box(s.mat(.6,4,.2,.5),X+.1,.75,Z-.2,.7,.06,1.0,9); s.box(s.mat(.6),X+.55,.2,Z-.3,.08,.5,.9,9)
    else: s.box(s.mat(.6,4,.2,.5),X,.75,Z-.25,.78,.05,1.2)
    for dx in(-.36,.36):
        for dz in(-.9,.9): s.cyl(fr,1,X+dx,.3,Z+dz,.02,.6)
    s.cyl(fr,0,X,1.0,Z+.98,.02,.8); s.cyl(fr,0,X,.8,Z-.98,.02,.8)
    s.cyl(fr,1,1.5,.9,5.0,.015,1.9); s.box(s.mat(.8),1.5,1.5,5.0,.14,.22,.06); s.cyl(fr,0,1.5,1.83,5,.012,.3)
    # lamp on an arm
    s.cyl(fr,1,.3,2.6,4.2,.03,.6); s.cyl(fr,1,.3,2.22,4.2,.42,.08); s.cyl(s.mat(.9,em=7,grp=0),1,.3,2.17,4.2,.3,.03); s.light(0,.3,2.12,4.2,12,(.25,.01,.25),(.4,0,4.4),.5,-.2)
    cu=s.mat(.5,6,.14,.34); n=9
    for i in range(n): s.box(cu,-1.15 if not alt else -1.15,.35,3.6+i*.28*(1 if not alt else .45),.04+.05*(i%2),1.85,.27*(1 if not alt else .5))
    s.cyl(fr,2,-1.15,2.25,4.7,.012,3.2)
    table(s,fr,-2.6,5.6,.6,1.0,.85); 
    for i in range(5): s.cyl(s.mat(.8,spec=.3),1,-2.75+.14*(i%3),.93,5.3+.18*i,.03,.14)
    s.box(s.mat(.7),3.2,.9,4.6,.5,.9,1.6); s.box(s.mat(.5,spec=.3,rough=.02),2.93,1.0,4.6,.02,.7,1.4)
    s.box(s.mat(.7),3.15,0,4.6,.6,.8,1.8); s.box(s.mat(.15),1.75,.0,6.2,.5,.95,.4); s.box(s.mat(.5,em=2.2,grp=2),1.72,.98,6.0,.34,.22,.02); s.box(s.mat(.2),1.75,.95,6.2,.45,.3,.36); s.light(2,1.7,1.1,5.8,3.4,(.1,.08,.02))
    s.door(-2.4,6.95,'z',ang=0); s.box(s.mat(.6,em=.5,grp=2),-2.4,1.35,6.9,.3,.45,.02); s.light(2,-2.4,1.6,6.6,2.5,(.1,.2,.02))
    chair(s,2.4,2.6,120 if not alt else 190,s.mat(.35))
    
    s.cam(-2.9,2.6,.3,.25,.85,4.6,37); return s

def basement(alt):
    s=Scene(); W,H,D=16,3.6,22; s.fog=.075
    s.shell(W,H,D,s.mat(.28,4,1.2,.14),s.mat(.16,4,1.4,.07,.3,.06),s.mat(.22,7,1.2,.14))
    co=s.mat(.36,4,.8,.22)
    for x in(-5.2,-1.2,2.8,6.6):
        for z in(4.6,8.6,12.6,16.6,20.4): s.box(co,x,0,z,.55,H,.55); s.box(co,x,H-.3,z,.9,.3,.9)
    for x in(-5.2,-1.2,2.8): s.box(co,x,H-.35,11,.4,.35,22)
    s.cyl(s.mat(.3),2,-3.4,3.2,11,.12,22); s.cyl(s.mat(.25),2,-3.0,3.25,11,.07,22)
    s.light(2,2.9,3.1,15.2,34,(.08,.05,.08)); s.cyl(s.mat(.9,em=6,grp=2),1,2.9,3.2,15.2,.07,.14)
    s.light(0,-2.8,3.0,7.4,30,(.08,.05,.08)); s.cyl(s.mat(.9,em=6,grp=0),1,-2.8,3.15,7.4,.08,.14)
    s.light(0,5,3.0,11,22,(.08,.05,.08))
    if alt: chair(s,.9,9.9,160,s.mat(.5)); s.light(2,.9,3.1,9.9,9,(.05,.05,.05),(.9,0,9.9),.9,.6)
    s.box(s.mat(.3),-6.9,0,9.5,1.2,1.0,2.2); s.box(s.mat(.2,3,.2,.1),4.8,0,6.2,1.4,.12,1.2,10); s.box(s.mat(.2,3,.2,.1),4.9,.12,6.2,1.3,.12,1.1,30)
    s.door(-.4,21.9,'z',w=1.2); s.box(s.mat(.3,em=.7,grp=2),-.4,2.3,21.8,.5,.12,.02)
    s.cam(-3.4,2.75,.4,-.2,1.15,8.4,42); return s

def stairwell(alt):
    s=Scene(); W,H,D=5,13,6; s.fog=.05
    w=s.mat(.42,4,1.4,.28); s.shell(W,H,D,w,s.mat(.3,4,1,.2),s.mat(.3))
    st=s.mat(.4,4,.6,.3); ra=s.mat(.09,spec=.2,rough=.15)
    for f in range(4):
        y0=f*3.0
        n=10
        for i in range(n):
            s.box(st,-1.2,y0+i*.15,1.4+i*.3,1.9,.15,.32); s.box(st,1.2,y0+1.5+i*.15,4.1-i*.3,1.9,.15,.32)
        s.box(st,0,y0+1.35,5.2,5,.15,1.7); s.box(st,0,y0+2.85,.6,5,.15,1.3)
        for i in range(0,n,2):
            s.cyl(ra,1,-.28,y0+i*.15+.6,1.4+i*.3,.018,.95); s.cyl(ra,1,.28,y0+1.5+i*.15+.6,4.1-i*.3,.018,.95)
        for i in range(n): s.box(ra,-.28,y0+i*.15+1.02,1.4+i*.3,.06,.16,.32); s.box(ra,.28,y0+1.5+i*.15+1.02,4.1-i*.3,.06,.16,.32)
        s.box(ra,0,y0+2.4,4.4,.62,.05,.05)
        s.box(s.mat(.8,em=2.6 if f in(1,) else 1.2,grp=0),2.46,y0+2.6,5.3,.04,.16,.5); s.light(0,2.25,y0+2.68,5.2,10,(.02,.08,.25))
        if f in(0,2): s.door(1.2,.02,'z')
    s.box(s.mat(.2,em=.7,grp=2),-2.49,8.0,4.6,.04,2.2,1.2)
    for i in range(3): s.box(s.mat(.04),-2.46,8.0,4.3+i*.35,.04,2.2,.04)
    s.light(2,-2.3,9.6,4.6,70,(.02,.6,.4),(2,2,4.4),.4,-.1)
    s.door(1.6,5.95,'z',ang=0 if not alt else 50); s.o[-1]=s.o[-1]
    if alt: s.light(2,1.6,1.4,5.0,12,(.1,.4,.1)); s.box(s.mat(.05),1.2,1.5,4.9,.3,.12,.2,30)
    s.box(s.mat(.6),-1.6,4.9,5.95,.6,.5,.03); s.box(s.mat(.05),-1.6,4.98,5.92,.08,.34,.02)
    s.cam(1.5,7.9,.45,-.32,5.0,4.4,52); return s

def maintenance(alt):
    s=Scene(); W,H,D=7,2.7,6.5; s.fog=.04
    s.shell(W,H,D,s.mat(.35,5,.35,.2),s.mat(.24,4,.7,.14),s.mat(.28,4,.8,.18))
    bn=s.mat(.32,3,.14,.18); s.box(bn,.6,.86,5.9,4.6,.08,.9); 
    for x in(-1.5,.6,2.7): s.box(s.mat(.2),x,0,5.9,.12,.86,.8)
    s.box(s.mat(.46,3,.5,.4),.6,1.15,6.45,4.4,1.2,.04); rng=random.Random(8)
    tl=s.mat(.08,spec=.2,rough=.2)
    for i in range(17):
        if alt and i in(6,7,11): continue
        x=-1.4+i*.25; h=rng.uniform(.18,.5); s.box(tl,x,2.15-h,6.41,rng.choice([.03,.05,.08]),h,.03); 
        if i%3==0: s.box(tl,x,2.12,6.4,.16,.07,.04)
        if i%4==1: s.cyl(tl,2,x,1.6,6.41,.07,.03)
    s.box(s.mat(.15),-.9,.94,5.7,.3,.25,.4); s.box(s.mat(.3),1.4,.94,5.8,.5,.16,.3,12); s.cyl(s.mat(.5),1,2.3,1.02,5.8,.08,.16); s.cyl(s.mat(.6),1,2.6,1.0,5.7,.06,.12)
    s.cyl(s.mat(.1),1,.2,1.2,6.0,.02,.5); s.cyl(s.mat(.1),0,.35,1.45,5.9,.02,.4); s.cyl(s.mat(.15),1,.55,1.4,5.85,.1,.1); s.light(2,.55,1.32,5.82,4,(.03,.01,.03))
    # pump and tank
    s.cyl(s.mat(.3,spec=.1,rough=.2),1,-2.6,.75,5.4,.55,1.5); s.cyl(s.mat(.4),1,-2.6,1.8,5.4,.08,1.7); s.cyl(s.mat(.4),0,-1.9,.5,4.7,.07,1.6); s.cyl(s.mat(.35),2,-1.2,.3,4.4,.22,.6); s.box(s.mat(.2),-1.2,0,4.4,.5,.12,.8)
    for i in range(3): s.cyl(s.mat(.35),2,-3.2+.22*i,2.5,4.2,.06,4.4)
    s.box(s.mat(.65),3.2,.55,4.0,.5,.3,.7); s.cyl(s.mat(.5),1,3.2,.3,4.0,.05,.6); s.cyl(s.mat(.6,spec=.4),1,3.38,1.0,4.0,.02,.3); s.cyl(s.mat(.6,spec=.4),0,3.28,1.14,4.0,.02,.25)
    s.cyl(s.mat(.5),1,2.4,.2,3.0,.2,.4); s.box(s.mat(.3),1.4,0,3.2,.9,.05,.6,30) ; s.cyl(s.mat(.4),1,-.6,.18,2.7,.16,.36)
    s.cyl(s.mat(.4),1,3.2,.8,2.4,.025,1.6,0); s.box(s.mat(.3),3.2,0,2.4,.4,.06,.1)
    s.door(3.5,5.3,'x',ang=0 if not alt else 60)
    if alt: s.box(tl,.9,0,3.6,.05,.03,.5,50)
    s.tube(.4,2.6,4.2,1.2,'x',10)
    s.cam(-2.4,2.15,.3,.2,1.05,5.0,40); return s

def unknown(alt):
    s=Scene(); W,H,D=9,5,16; s.fog=.12
    w=s.mat(.16,4,1.6,.07); s.shell(W,H,D,w,s.mat(.1,4,1.2,.05,.35,.03),s.mat(.1))
    # nested frames that should not fit in the plan
    for i in range(7):
        z=3.4+i*1.75; k=1-.085*i; t=.3; tw=(i*2.2 if not alt else -i*3.4); hh=3.9*k; ww=3.0*k
        m=s.mat(round(.2+.03*i,2),4,.7,.12)
        s.box(m,-ww,0,z,t,hh,t,tw); s.box(m,ww,0,z,t,hh,t,tw); s.box(m,0,hh,z,2*ww+t,t,t,tw)
    s.box(s.mat(.5,em=1.5,grp=2),0 if not alt else .5,0,15.7,.5,2.0,.05); s.light(2,0 if not alt else .5,1.1,15.2,26,(.1,.8,.05)); s.light(2,0,2.2,15.0,20,(.1,.1,.05),(0,.6,3),.5,.0)
    s.light(0,0,4.6,6.2,12,(.2,.05,.2)); s.light(0,0,4.6,12,9,(.2,.05,.2))
    if not alt: s.sph(s.mat(.06,spec=.4,rough=.02),.15,.55,8.1,.55)
    else: s.sph(s.mat(.06,spec=.4,rough=.02),-.5,1.6,6.4,.55)
    s.cam(-.6,2.6,.4,.1,1.6,8,42); return s

def room404(alt):
    s=Scene(); W,H,D=7,3,7; s.fog=.06
    s.shell(W,H,D,s.mat(.4,2,.6,.3),s.mat(.32,2,.6,.2,.1,.08),s.mat(.4,2,.6,.3))
    if not alt: chair(s,0,4.4,0,s.mat(.06))          # one chair, facing the camera
    else: chair(s,0,4.4,180,s.mat(.06))
    table(s,s.mat(.1),-1.5,4.7,.6,.6,.7); s.box(s.mat(.12),-1.5,.7,4.7,.4,.14,.3); s.cyl(s.mat(.6,spec=.2),1,-1.6,.86,4.7,.08,.02); s.cyl(s.mat(.6,spec=.2),1,-1.4,.86,4.7,.08,.02)
    s.cyl(s.mat(.05),1,.0,1.95,3.7,.008,2.1); s.cyl(s.mat(.5,spec=.3),1,0,.95 if not alt else 1.3,3.7,.03,.16)  # a microphone hanging
    s.light(2,0,2.85,4.4,15,(.05,.05,.05),(0,0,4.4),.86,.7); s.light(2,0,2.6,6.6,2.2,(1.5,.05,.05))
    s.light(0,0,2.8,3.4,10,(.2,.02,.2))
    s.cam(0,2.45,.2,0,1.0,4.4,38); return s

ROOMS=[reception,security,laboratory,archive,corridor_a,corridor_b,boiler,electrical,storage,conference,medical,basement,stairwell,maintenance,unknown,room404]
