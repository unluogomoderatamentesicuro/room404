# sounds.py - every recorded sound in the building, made from nothing: python3 sounds.py <outdir>
# modal and stick-slip synthesis for the objects, a formant synthesizer for the voices. needs numpy and scipy.
import sys, os, wave, numpy as np
from scipy.signal import lfilter, butter, sosfilt, fftconvolve
SR=48000; OUT=sys.argv[1] if len(sys.argv)>1 else '../data/sounds'; os.makedirs(OUT,exist_ok=True)
R=np.random.default_rng(404); total=[0]
def save(name,x,peak=.8,sr=SR):
    x=np.asarray(x,float); x=x-np.mean(x); n=len(x); f=min(int(sr*.004),n//4); x[:8]*=np.linspace(0,1,8); x[-f*2:]*=np.linspace(1,0,f*2)
    x=x/(np.max(np.abs(x))+1e-9)*peak
    w=wave.open(f'{OUT}/{name}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x*32767+R.uniform(-.5,.5,n)).astype('<i2').tobytes()); w.close(); total[0]+=n*2
def N(d,sr=SR): return R.standard_normal(int(d*sr))
def t(d,sr=SR): return np.arange(int(d*sr))/sr
def bp(x,lo,hi,o=2,sr=SR): return sosfilt(butter(o,[max(lo,15)/(sr/2),min(hi/(sr/2),.98)],'band',output='sos'),x)
def lp(x,f,o=2,sr=SR): return sosfilt(butter(o,min(f/(sr/2),.98),output='sos'),x)
def hp(x,f,o=2,sr=SR): return sosfilt(butter(o,f/(sr/2),'high',output='sos'),x)
def res(x,f,dec,sr=SR):                       # a mode: frequency, seconds to -60 dB
    r=np.exp(-6.9/(dec*sr)); w=2*np.pi*f/sr; return lfilter([1-r],[1,-2*r*np.cos(w),r*r],x)
def modes(x,fs,decs,amps,sr=SR): return sum(a*res(x,f,d,sr) for f,d,a in zip(fs,decs,amps))
def env(n,a,d,sr=SR): k=np.arange(n)/sr; return np.minimum(1,k/max(a,1e-5))*np.exp(-k/d)
def put(buf,x,at,g=1): 
    i=int(at*SR); n=min(len(x),len(buf)-i)
    if n>0: buf[i:i+n]+=x[:n]*g
def hit(d,ms,tone=4000):                       # a contact pulse with a soft or hard face
    x=np.zeros(int(d*SR)); n=max(3,int(ms*.001*SR)); x[:n]=np.hanning(n); return x+lp(N(d),tone)*env(len(x),.0005,ms*.0012)*.4
def rr(a,b): return R.uniform(a,b)
def wobble(n,rate,sr=SR): k=max(2,int(n/sr*rate)+2); return np.interp(np.linspace(0,k-1,n),np.arange(k),R.standard_normal(k))

# ---- footsteps: heel, roll, toe
def step(kind):
    d=.62 if kind in('metal','wet') else .42; y=np.zeros(int(d*SR)); gap=rr(.06,.11)
    for at,g in((0,1),(gap,rr(.25,.5))):
        if kind=='tile': h=hit(.3,1.2,6000); x=modes(h,[rr(95,130),rr(310,420),rr(900,1300),rr(2400,3100)],[.09,.06,.035,.02],[7,2.2,1.3,.8])
        elif kind=='concrete': h=hit(.3,2.2,2600); x=modes(h,[rr(75,100),rr(200,280),rr(520,700)],[.08,.05,.03],[8,3,1])+bp(h,800,3800)*.10
        elif kind=='metal': h=hit(.6,1.4,6000); x=modes(h,[rr(110,150),rr(370,420),rr(760,830),rr(1480,1600),rr(2500,2900)],[.14,.42,.5,.32,.2],[7,2.4,1.7,1.1,.6])
        elif kind=='wood': h=hit(.4,2.4,2400); x=modes(h,[rr(70,95),rr(150,200),rr(280,360),rr(600,760)],[.16,.12,.08,.05],[8,6,3,1])
        elif kind=='wet': h=hit(.5,3,2200); x=modes(h,[rr(80,110),rr(240,320)],[.07,.05],[7,2]); s=bp(N(.5),900,5200)*env(int(.5*SR),.012,rr(.04,.08)); x=x+s[:len(x)]*.16
        put(y,x,at,g)
    sc=bp(N(.2),1400,6500)*np.hanning(int(.2*SR))**2; put(y,sc,gap*.6,{'tile':.02,'concrete':.05,'metal':.02,'wood':.02,'wet':.05}[kind]); return y
for k,n in(('tile',5),('concrete',5),('metal',5),('wood',4),('wet',4)):
    for i in range(n): save(f'step_{k}_{i+1}',step(k),.8)

# ---- stick and slip
def creak(d,f0,f1,fs,decs,rough=.25,gaps=True):
    n=int(d*SR); k=np.linspace(0,1,n); f=f0*(f1/f0)**(k**rr(.6,1.6))*2**(wobble(n,9)*rough); ph=np.cumsum(f)/SR
    x=np.zeros(n); ix=np.flatnonzero(np.diff(np.floor(ph))>0); x[ix]=R.uniform(.35,1,len(ix)); x=lp(x,5200,1)
    a=np.clip(np.sin(np.pi*k)**.6*(.6+.5*wobble(n,6)),0,1.4)
    if gaps: a*=np.clip(wobble(n,5)*1.4+.9,0,1)
    return modes(x*a,fs,decs,[1]*len(fs))
def wood(): b=rr(260,380); return [b,b*1.83,b*2.9,b*4.4,b*6.6],[.05,.04,.03,.025,.02]
def iron(): b=rr(330,520); return [b,b*1.51,b*2.37,b*3.8,b*5.2],[.3,.24,.2,.12,.08]
for i in range(3): save(f'creak_wood_{i+1}',creak(rr(1.2,2.4),rr(26,50),rr(60,160),*wood()),.6)
for i in range(3): save(f'creak_metal_{i+1}',creak(rr(1.6,2.8),rr(50,90),rr(120,420),*iron(),.15),.55)
def latch(hard=1): y=np.zeros(int(.3*SR)); [put(y,modes(hit(.25,.7,7000),[rr(700,900),rr(1900,2300),rr(3400,4200)],[.05,.04,.03],[2,1.4,1]),a,g) for a,g in((0,.7),(rr(.05,.08),1*hard))]; return y
def thud(f,d=.5): h=hit(d,5,900); return modes(h,[f,f*1.9,f*3.1,f*5.2],[.28,.16,.1,.06],[9,4,2,1])+bp(N(d),120,900)*env(int(d*SR),.001,.05)*.12
for i in range(4):
    y=np.zeros(int(2.4*SR)); put(y,latch(),0,.5); put(y,creak(rr(1.1,1.8),rr(18,34),rr(50,130),*(wood() if i%2 else iron()),.3),rr(.16,.3),rr(.5,1)); save(f'door_open_{i+1}',y,.6)
for i in range(4):
    y=np.zeros(int(2.2*SR)); c=creak(.8,rr(60,110),rr(24,40),*(wood() if i%2 else iron()),.3); put(y,c,0,.55); put(y,thud(rr(58,85)),.82,3.2); put(y,latch(),.83,.8); save(f'door_close_{i+1}',y,.75)
for i in range(2):
    y=np.zeros(int(1.6*SR)); put(y,thud(rr(44,56),1.4),0,4); put(y,modes(hit(1.2,2,3000),[rr(180,220),rr(460,520),rr(980,1100)],[.8,.6,.4],[2,1.2,.7]),.004,1); put(y,latch(),.03,.5); save(f'door_heavy_{i+1}',y,.8)

# ---- knocks, pipes, structure
def pipe(L,d=1.6): f=rr(*L); h=hit(d,rr(.8,2),5200); return modes(h,[f,f*2.02,f*2.98,f*4.1,f*5.4,f*7.1],[d*.9,d*.8,d*.6,d*.4,d*.3,d*.2],[2,2.2,1.7,1.2,.8,.5])+thud(rr(90,130),d)*.25
for i in range(5): save(f'knock_pipe_{i+1}',pipe((190,420)),.7)
for i in range(4): h=hit(.4,2.2,3200); save(f'knock_wood_{i+1}',modes(h,[rr(120,150),rr(240,300),rr(480,600),rr(900,1200)],[.12,.1,.06,.04],[6,5,2.5,1.2]),.75)
for i in range(3): save(f'knock_low_{i+1}',lp(thud(rr(34,48),1.2),700),.85)
for i in range(2):
    y=np.zeros(int(2.2*SR)); a=0; g=1
    for k in range(7): put(y,pipe((70,130),1.2),a,g); a+=.09+.035*k; g*=.72
    save(f'pipe_hammer_{i+1}',y,.75)
for i in range(3):
    n=int(3.4*SR); k=np.linspace(0,1,n); x=bp(N(3.4),300,2600)*(1+.5*wobble(n,30))*np.sin(np.pi*k)**1.4; f=rr(380,700); save(f'pipe_water_{i+1}',modes(x,[f,f*1.7,f*2.4,f*3.9],[.05,.04,.03,.02],[2,2,1,1])+x*.06,.45)
for i in range(6):
    f=rr(650,1500); d=.5; k=t(d); bend=f*(1+rr(.3,.8)*np.minimum(1,k/rr(.03,.07))); y=np.sin(2*np.pi*np.cumsum(bend)/SR)*env(len(k),.002,rr(.02,.04)); y+=np.roll(y,int(.011*SR))*.3; y+=hp(N(d),3000)*env(len(k),.0005,.004)*.2; save(f'drip_{i+1}',y,.6)

# ---- objects
for i in range(4):
    n=int(rr(1.4,2.6)*SR); k=np.linspace(0,1,n); x=N(n/SR); a=np.sin(np.pi*k)**.7*np.clip(.5+.8*wobble(n,11),0,2); f=rr(90,160)
    y=modes(x*a,[f,f*2.3,f*3.7,f*6.1],[.08,.06,.04,.03],[2,1.6,1,.6])+bp(x,200,1800)*a*.05; y+=creak(n/SR,rr(30,60),rr(40,90),*wood(),.4)[:n]*.8; save(f'drag_{i+1}',y,.6)
for i in range(3):
    y=np.zeros(int(1.6*SR)); a=0
    for j in range(R.integers(1,4)): f=rr(1700,2900); put(y,modes(hit(1.4,.4,12000),[f,f*1.62,f*2.31,f*3.4],[rr(.4,.9),.5,.3,.2],[1,.7,.5,.3]),a,rr(.4,1)); a+=rr(.05,.3)
    save(f'glass_{i+1}',y,.5)
for i in range(4): y=np.zeros(int(.35*SR)); put(y,modes(hit(.3,.5,8000),[rr(500,800),rr(1500,2100),rr(3000,4200),140],[.03,.025,.02,.06],[2,1.5,1,3]),0); put(y,modes(hit(.2,.5,8000),[rr(700,900),rr(2100,2600)],[.02,.02],[1,1]),rr(.012,.03),.4); save(f'relay_{i+1}',y,.7)
for i in range(3):
    y=np.zeros(int(1.0*SR)); put(y,creak(.35,rr(60,120),rr(120,300),*wood(),.3),0,.8); put(y,modes(hit(.3,1.2,5000),[rr(170,240),rr(520,700),rr(1300,1700)],[.06,.05,.03],[3,2,1]),rr(.4,.5),1); save(f'chair_{i+1}',y,.6)
for i in range(3): n=int(rr(.5,1.1)*SR); a=np.clip(wobble(n,40),0,3)*np.sin(np.pi*np.linspace(0,1,n)); save(f'paper_{i+1}',bp(N(n/SR),1600,8500)*a,.35)
for i in range(2):
    y=np.zeros(int(1.6*SR)); a=0; g=1
    for j in range(6): f=rr(800,1300); put(y,modes(hit(.9,.5,9000),[f,f*1.7,f*2.6,f*4.1],[.3,.24,.18,.1],[1.4,1.2,.9,.5]),a,g); a+=rr(.22,.3)*.72**j; g*=.6
    save(f'metal_drop_{i+1}',y,.6)
for i in range(2):
    y=np.zeros(int(1.2*SR)); 
    for j in range(R.integers(9,15)): f=rr(2200,5200); put(y,modes(hit(.3,.25,14000),[f,f*1.4],[.1,.06],[1,.6]),rr(0,.9),rr(.2,1))
    save(f'keys_{i+1}',y,.35)
for i in range(2):
    n=int(2.8*SR); k=np.linspace(0,1,n); y=creak(2.8,rr(7,12),rr(12,22),*iron(),.2,False)+bp(N(2.8),150,900)*np.sin(np.pi*k)*.02; save(f'trolley_{i+1}',y,.5)
for i in range(2): n=int(1.3*SR); a=np.sin(np.pi*np.linspace(0,1,n))*np.clip(.6+wobble(n,24),0,2); save(f'curtain_{i+1}',bp(N(1.3),900,4200)*a*.3+creak(1.3,60,140,[2100,3300,4700],[.05,.04,.03],.3)*.5,.4)
for i in range(2):
    y=np.zeros(int(1.5*SR))
    for j in range(26): put(y,modes(hit(.06,.3,9000),[rr(900,1600),rr(2500,4000)],[.015,.01],[1,1]),rr(0,1.3),rr(.1,.6)*np.sin(np.pi*j/26))
    save(f'scrabble_{i+1}',y,.3)
for i in range(2):
    y=np.zeros(int(2.6*SR)); a=.05
    while a<2.3:
        if R.random()<.1: a+=rr(.2,.5)
        put(y,modes(hit(.12,.4,7000),[rr(400,480),rr(1300,1500),rr(2700,3200)],[.03,.03,.02],[2,1.5,1]),a,rr(.5,1)); a+=.095
    save(f'teleprinter_{i+1}',y,.5)
y=np.zeros(int(3.2*SR)); ex=np.zeros_like(y); ex[(np.arange(0,1.9,1/23.)*SR).astype(int)]=1; ex[(np.arange(0,1.9,1/23.)*SR+SR/46).astype(int)]=.8
save('phone_ring_1',modes(lp(ex,9000),[1180,1495,2910,3720,5200],[.9,.8,.6,.5,.3],[1,.9,.6,.4,.2]),.5)
y=np.zeros(int(.9*SR)); put(y,modes(hit(.5,1,6000),[240,610,1500],[.05,.04,.03],[2,1.5,1]),.02); put(y,modes(hit(.5,.6,8000),[1180,1495],[.2,.2],[.15,.1]),.03); put(y,latch(),.2,.3); save('phone_lift_1',y,.5)
for i in range(2): n=int(2.2*SR); f=rr(140,200)*2**(np.linspace(0,1,n)*rr(.3,1)); k=np.linspace(0,1,n); x=np.sign(np.sin(2*np.pi*np.cumsum(f)/SR))*.2+N(2.2)*.1; save(f'motor_{i+1}',bp(x,120,2400)*np.minimum(1,k*6)*np.minimum(1,(1-k)*3),.4)
for i in range(2):
    n=int(4.5*SR); k=np.linspace(0,1,n); x=lp(N(4.5),240)*(np.exp(-k*3)*np.minimum(1,k*9))*(1+.6*wobble(n,7)); save(f'thunder_{i+1}',lp(x,140),.7)

# ---- a waltz nobody turned off: plucked tines, a worn record
Q=.46; bars=[(45,[60,64,69]),(45,[60,64,69]),(50,[62,65,69]),(50,[62,65,69]),(40,[59,62,68]),(40,[59,62,68]),(45,[60,64,69]),(40,[59,64,68])]
mel=[76,0,72,74,0,71,72,0,0,69,0,0, 77,0,74,76,0,72,74,0,0,71,0,0, 74,0,71,72,0,69,71,0,0,68,0,0, 69,0,72,71,0,0,69,0,0,0,0,0]
y=np.zeros(int(26*SR)); P=lambda m:440*2**((m-69)/12)
def tine(m,d=1.8): f=P(m)*2**(rr(-.06,.06)/12); return modes(hit(d,.5,9000),[f,f*2.003,f*3.01,f*5.43,f*8.9],[d,d*.6,d*.4,d*.2,d*.1],[1,.45,.2,.22,.1])
a=.3
for b in range(16):
    r,ch=bars[b%8]; put(y,tine(r+12,2.4),a,.8)
    for q in(1,2): [put(y,tine(m),a+q*Q+rr(-.008,.008),.3) for m in ch]
    for q in range(3):
        if b*3+q<len(mel) and mel[b*3+q]: put(y,tine(mel[b*3+q]+(12 if b>7 else 0)*0,2.4),a+q*Q+rr(-.01,.01),.9)
    a+=3*Q*(1+.0009*b)
n=len(y); pos=np.arange(n)+np.cumsum(0.006*np.sin(2*np.pi*.55*t(26)[:n])+.002*wobble(n,3)); y=np.interp(pos,np.arange(n),y); y=bp(y,220,3400)+(R.random(n)<.00012)*rr(.004,.01)+bp(N(26),300,3000)*.0004*np.max(np.abs(y))
z=lp(y,3600)[::3]; save('music_1',z,.5,16000)

# ---- the voices: a formant synthesizer of 1981, ten kilohertz, one pitch
F={ # f1 f2 f3  voiced noise noisef  ms
'i':(280,2250,2900,1,0,0,110),'I':(400,1950,2550,1,0,0,75),'e':(460,1950,2500,1,0,0,120),'E':(560,1770,2490,1,0,0,95),'a':(740,1250,2500,1,0,0,125),'V':(640,1190,2390,1,0,0,90),
'A':(620,950,2540,1,0,0,135),'o':(480,850,2450,1,0,0,125),'U':(440,1020,2240,1,0,0,80),'u':(310,850,2250,1,0,0,120),'x':(500,1450,2500,.85,0,0,60),'R':(480,1270,1650,.9,0,0,110),
'r':(330,1150,1550,.75,0,0,65),'l':(360,1000,2700,.75,0,0,65),'w':(290,620,2200,.75,0,0,65),'y':(270,2200,3000,.75,0,0,55),'n':(270,1500,2300,.4,0,0,70),'m':(260,950,2200,.4,0,0,75),'N':(280,2100,2500,.4,0,0,75),
's':(320,1700,2600,0,.75,4300,105),'z':(300,1700,2600,.35,.4,4200,80),'S':(320,1800,2600,0,.8,2700,105),'f':(320,1200,2300,0,.28,3300,85),'v':(300,1200,2300,.45,.12,3000,60),'T':(320,1400,2500,0,.22,3800,80),'D':(300,1300,2400,.45,.08,3200,50),
'h':(520,1500,2500,0,.28,1500,55),'p':(320,800,2200,0,0,0,60),'t':(350,1800,2700,0,0,0,55),'k':(350,1900,2400,0,0,0,65),'b':(250,800,2200,.25,0,0,50),'d':(250,1700,2600,.25,0,0,45),'g':(250,1900,2300,.25,0,0,50),' ':(500,1500,2500,0,0,0,150),',':(500,1500,2500,0,0,0,330)}
BURST={'p':(900,.4),'t':(3800,.9),'k':(2000,.7),'b':(700,.25),'d':(3200,.45),'g':(1900,.35)}
def speak(s,f0=104,sp=1.0,fs=12000,shift=1.0,whisper=0,flat=.5):
    seg=[(c,F[c]) for c in s]; tr=[]; n=0
    for i,(c,p) in enumerate(seg): d=int(p[6]*sp*.001*fs*(1.25 if i==len(seg)-1 else 1)); tr.append((n,d,c,p)); n+=d
    pts=[]; 
    for a,d,c,p in tr: 
        e=min(.028*fs,d*.35); pts+=[(a+e,p),(a+d-e,p)]
    xs=[q[0] for q in pts]; k=np.arange(n); C=[np.interp(k,xs,[q[1][j] for q in pts]) for j in range(5)]; nf=np.interp(k,xs,[q[1][5] or 2500 for q in pts])
    pit=f0*2**((-.16*k/n*flat*2+.05*wobble(n,4,fs)*flat)); ph=np.cumsum(pit)/fs; saw=(ph%1); g=np.where(saw<.62,saw/.62*(1-saw/.62)*4,0); g=np.diff(np.concatenate([[0],g]))*2.2
    v=g*C[3]*(1-whisper)+R.standard_normal(n)*.06*C[3]*(.25+whisper*2); out=np.zeros(n); B=60; st=[[0,0] for _ in range(4)]
    asp=R.standard_normal(n)*.35*np.where(nf<2000,C[4],0)
    fr=np.zeros(n); zi=[0,0]
    x=v+asp*.5
    for a in range(0,n,B):
        b=min(n,a+B); y=x[a:b]
        for j,(f,bw) in enumerate(((C[0][a]*shift,80),(C[1][a]*shift,110),(C[2][a]*shift,170),(3500*shift,260))):
            r=np.exp(-np.pi*bw/fs); w=2*np.pi*min(f,fs*.46)/fs; a1=-2*r*np.cos(w); a2=r*r; y,st[j]=lfilter([1+a1+a2],[1,a1,a2],y,zi=st[j])
        out[a:b]=y
        r=np.exp(-np.pi*900/fs); w=2*np.pi*min(nf[a],fs*.45)/fs; q,zi=lfilter([1-r,0,-(1-r)],[1,-2*r*np.cos(w),r*r],R.standard_normal(b-a)*C[4][a:b]*(nf[a:b]>=2000),zi=zi); fr[a:b]=q
    y=out*.8+fr*.55
    for a,d,c,p in tr:
        if c in BURST:
            f,g0=BURST[c]; m=int(.022*fs); i=a+d-m; b=R.standard_normal(m)*np.exp(-np.arange(m)/(m*.3)); b=bp(np.concatenate([b,np.zeros(200)]),f*.7,min(f*1.4,fs*.48),1,fs)
            y[a:i]*=.12; e=min(n,i+len(b)); y[i:e]+=b[:e-i]*g0*.5
    return y
def say(name,s,f0=104,sp=1.0,**k):
    y=speak(s,f0,sp,**k); y=bp(np.concatenate([np.zeros(300),y,np.zeros(1200)]),220,4200,1,12000); y=np.tanh(y/np.max(np.abs(y))*1.6); q=96.; y=np.round(y*q)/q
    save(name,y,.55,12000)
NUM=['wVn','tu','Tri','for','faiv','sIks','sEvxn','et','nain','tEn','xlEvxn','twElv','TRtin','fortin','fIftin','sIkstin']
for i,s in enumerate(NUM): say(f'num_{i+1:02d}',s.replace('et','eIt') if i==7 else s,100,1.12)
say('num_zero','ziro',100,1.1)
PH=dict(room='rum',attention='xtEnSxn',closed='Dx bIldIN Iz klozd',doors='pliz kloz al dorz',nothing='nVTIN tu rIport',notfound='nat faund',shift='End xv SIft',again='se xgEn',anyone='Iz Der Eniwxn',
listening='hu Iz lIsxnIN',answer='du nat aensR'.replace('ae','a'),present='prEzxnt',noanswer='no ansR',camera='kamRx',line='Dx lain Iz opxn',wait='pliz wet',hear='wi kan hir yu',hour='Dx aur Iz for')
for k,s in PH.items(): say('say_'+k,s,98,1.1)
def murmur(sec,f0,**k):
    V='iIeEaVAouUx'; Cn='rlwnmszSfvTdbgktp'; s=''
    while len(s)<sec*9.5:
        w=''.join(Cn[R.integers(len(Cn))]+V[R.integers(len(V))]+(Cn[R.integers(6)] if R.random()<.4 else '') for _ in range(R.integers(1,4))); s+=w+(',' if R.random()<.16 else ' ' if R.random()<.35 else '')
    y=speak(s,f0,rr(.82,1.0),flat=1.6,**k)[:int(sec*12000)]; return y
for i,(f,sh,wh) in enumerate(((96,.95,0),(172,1.12,0),(118,1.0,0),(205,1.2,0),(110,1.0,1),(150,1.1,1))):
    y=murmur(7,f,shift=sh,whisper=wh); n=len(y); y*=np.minimum(1,np.minimum(np.arange(n),n-np.arange(n))/9000.); save(f'murmur_{i+1}' if not wh else f'whisper_{i-3}',bp(y,150,3600,1,12000),.5,12000)
print(len(os.listdir(OUT)),'files',round(total[0]/1e6,2),'MB')
