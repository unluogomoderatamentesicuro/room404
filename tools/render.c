// render.c - a small monochrome path tracer for ROOM 404's surveillance pictures
// cc -O3 -ffast-math -o render render.c -lm ; ./render scene.txt out W H spp seed
// writes out_g0.f32 out_g1.f32 out_g2.f32 : one linear picture per light group
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
typedef struct {double x,y,z;} V;
static V v(double x,double y,double z){V r={x,y,z};return r;}
static V add(V a,V b){return v(a.x+b.x,a.y+b.y,a.z+b.z);}
static V sub(V a,V b){return v(a.x-b.x,a.y-b.y,a.z-b.z);}
static V mul(V a,double s){return v(a.x*s,a.y*s,a.z*s);}
static double dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static V cross(V a,V b){return v(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x);}
static V norm(V a){return mul(a,1/sqrt(dot(a,a)));}
typedef struct {double a,b,s,spec,rough,em;int pat,grp,ghost;} M;
typedef struct {int t,ax,m;V c,h;double cs,sn,r;} P; // 0 box 1 cyl 2 sphere
typedef struct {int g;V c,j;double I;V d;double ci,co;int spot;} L;
static M mats[256];static P pr[1024];static L li[64];static int nm,np,nl;
static V cp,ct;static double fov,fog,bar;
static uint64_t st;static double rnd(){st^=st<<13;st^=st>>7;st^=st<<17;return (st>>11)*(1.0/9007199254740992.0);}
static double hash(int x,int y,int z){uint32_t h=x*374761393u+y*668265263u+z*2147483647u;h=(h^(h>>13))*1274126177u;return ((h^(h>>16))&0xffff)/65535.0;}
static double sm(double t){return t*t*(3-2*t);}
static double vn(V p){int x=floor(p.x),y=floor(p.y),z=floor(p.z);double u=sm(p.x-x),w=sm(p.y-y),q=sm(p.z-z),r=0;
 for(int i=0;i<8;i++){r+=hash(x+(i&1),y+((i>>1)&1),z+(i>>2))*((i&1)?u:1-u)*((i&2)?w:1-w)*((i&4)?q:1-q);}return r;}
static double fbm(V p){return .5*vn(p)+.27*vn(mul(p,2.1))+.15*vn(mul(p,4.3))+.08*vn(mul(p,9.1));}
static double hit(P*p,V o,V d,V*n){V q=sub(o,p->c);
 if(p->t==2){double b=dot(q,d),c=dot(q,q)-p->r*p->r,k=b*b-c;if(k<0)return 1e9;k=sqrt(k);double t=-b-k;if(t<1e-4)t=-b+k;if(t<1e-4)return 1e9;*n=norm(add(q,mul(d,t)));return t;}
 double cs=p->cs,sn=p->sn;V o2=v(cs*q.x-sn*q.z,q.y,sn*q.x+cs*q.z),d2=v(cs*d.x-sn*d.z,d.y,sn*d.x+cs*d.z);V nn;double t;
 if(p->t==0){double oo[3]={o2.x,o2.y,o2.z},dd[3]={d2.x,d2.y,d2.z},h[3]={p->h.x,p->h.y,p->h.z};double t0=-1e9,t1=1e9;int a0=0,a1=0;
  for(int i=0;i<3;i++){double iv=1/(fabs(dd[i])<1e-12?1e-12:dd[i]);double a=(-h[i]-oo[i])*iv,b=(h[i]-oo[i])*iv;if(a>b){double w=a;a=b;b=w;}if(a>t0){t0=a;a0=i;}if(b<t1){t1=b;a1=i;}}
  if(t0>t1||t1<1e-4)return 1e9;int ax;if(t0>1e-4){t=t0;ax=a0;}else{t=t1;ax=a1;}
  double hp=oo[ax]+dd[ax]*t;nn=v(0,0,0);double s=hp>0?1:-1;if(ax==0)nn.x=s;else if(ax==1)nn.y=s;else nn.z=s;
 }else{ // cylinder along ax, half length h.x
  double ox,oy,oz,dx,dy,dz; if(p->ax==0){ox=o2.y;oy=o2.x;oz=o2.z;dx=d2.y;dy=d2.x;dz=d2.z;}else if(p->ax==1){ox=o2.x;oy=o2.y;oz=o2.z;dx=d2.x;dy=d2.y;dz=d2.z;}else{ox=o2.x;oy=o2.z;oz=o2.y;dx=d2.x;dy=d2.z;dz=d2.y;}
  double H=p->h.x,best=1e9;V bn=v(0,0,0);double a=dx*dx+dz*dz;
  if(a>1e-12){double b=ox*dx+oz*dz,c=ox*ox+oz*oz-p->r*p->r,k=b*b-a*c;if(k>=0){k=sqrt(k);for(int i=0;i<2;i++){double tt=(-b+(i?k:-k))/a;if(tt>1e-4&&tt<best&&fabs(oy+dy*tt)<=H){best=tt;bn=v((ox+dx*tt)/p->r,0,(oz+dz*tt)/p->r);}}}}
  if(fabs(dy)>1e-9)for(int i=0;i<2;i++){double yy=i?H:-H,tt=(yy-oy)/dy;if(tt>1e-4&&tt<best){double x=ox+dx*tt,z=oz+dz*tt;if(x*x+z*z<=p->r*p->r){best=tt;bn=v(0,i?1:-1,0);}}}
  if(best>1e8)return 1e9;t=best; if(p->ax==0)nn=v(bn.y,bn.x,bn.z);else if(p->ax==1)nn=bn;else nn=v(bn.x,bn.z,bn.y);
 }
 *n=v(cs*nn.x+sn*nn.z,nn.y,-sn*nn.x+cs*nn.z);return t;}
static int trace(V o,V d,double mx,double*t,V*n,int shadow){int id=-1;double b=mx;V nn;
 for(int i=0;i<np;i++){if(shadow&&mats[pr[i].m].ghost)continue;double k=hit(&pr[i],o,d,&nn);if(k<b){b=k;id=i;*n=nn;if(shadow)return id;}}*t=b;return id;}
static double alb(M*m,V p,V n){double a=m->a,s=m->s;V q=mul(p,1/s);double an=fabs(n.y)>.7?1:0;double u,w;if(an){u=q.x;w=q.z;}else if(fabs(n.x)>fabs(n.z)){u=q.z;w=q.y;}else{u=q.x;w=q.y;}
 switch(m->pat){
 case 1:{int k=((int)floor(u)+(int)floor(w))&1;a=k?m->a:m->b;break;}
 case 2:{double fu=u-floor(u),fw=w-floor(w);if(fu<.05||fw<.05)a=m->b;else a=m->a*(.9+.2*hash(floor(u),floor(w),3));break;}
 case 3:{double fu=w-floor(w);a=fu<.08?m->b:m->a*(.75+.5*vn(v(u*.8,floor(w)*7,0)));break;}
 case 4:{double f=fbm(q);a=m->a+(m->b-m->a)*fmin(1,fmax(0,(f-.35)*3));break;}
 case 5:{double fu=w*2-floor(w*2);double ww=w*2;double off=((int)floor(ww)&1)*.5;double fx=u+off-floor(u+off);if(fu<.1||fx<.05)a=m->b;else a=m->a*(.75+.5*hash(floor(u+off),floor(ww),9));break;}
 case 6:{double f=u-floor(u);a=f<.5?m->a:m->b;break;}
 case 7:{double f=w-floor(w);a=f<.5?m->a:m->b;break;}
 }
 if(m->pat!=4){double f=fbm(mul(p,1.3));a*=.72+.5*f;}
 return a<.01?.01:a>.95?.95:a;}
static double phase(L*l,V p,V*dir,double*dist){V c=add(l->c,v(l->j.x*(rnd()*2-1),l->j.y*(rnd()*2-1),l->j.z*(rnd()*2-1)));V d=sub(c,p);double D=sqrt(dot(d,d));*dist=D;*dir=mul(d,1/D);
 double k=l->I/(D*D+.12);if(l->spot){double c2=-dot(*dir,l->d);double s=(c2-l->co)/(l->ci-l->co);if(s<=0)return 0;if(s>1)s=1;k*=s*s*(3-2*s);}return k*exp(-D*fog*.5);}
static V hemi(V n){double a=2*M_PI*rnd(),r=sqrt(rnd()),z=sqrt(1-r*r);V u=norm(fabs(n.x)>.5?cross(n,v(0,1,0)):cross(n,v(1,0,0)));V w=cross(n,u);return add(add(mul(u,r*cos(a)),mul(w,r*sin(a))),mul(n,z));}
int main(int c,char**a){FILE*f=fopen(a[1],"r");char k[32];
 fov=44;fog=.02;bar=.06;
 while(fscanf(f,"%31s",k)==1){
  if(!strcmp(k,"cam"))fscanf(f,"%lf%lf%lf%lf%lf%lf%lf",&cp.x,&cp.y,&cp.z,&ct.x,&ct.y,&ct.z,&fov);
  else if(!strcmp(k,"fog"))fscanf(f,"%lf",&fog);
  else if(!strcmp(k,"mat")){M*m=&mats[nm++];fscanf(f,"%lf%d%lf%lf%lf%lf%lf%d",&m->a,&m->pat,&m->s,&m->b,&m->spec,&m->rough,&m->em,&m->grp);m->ghost=m->em>0;}
  else if(!strcmp(k,"box")){P*p=&pr[np++];double r;p->t=0;fscanf(f,"%d%lf%lf%lf%lf%lf%lf%lf",&p->m,&p->c.x,&p->c.y,&p->c.z,&p->h.x,&p->h.y,&p->h.z,&r);r*=M_PI/180;p->cs=cos(r);p->sn=sin(r);}
  else if(!strcmp(k,"cyl")){P*p=&pr[np++];double r;p->t=1;fscanf(f,"%d%d%lf%lf%lf%lf%lf%lf",&p->m,&p->ax,&p->c.x,&p->c.y,&p->c.z,&p->r,&p->h.x,&r);r*=M_PI/180;p->cs=cos(r);p->sn=sin(r);}
  else if(!strcmp(k,"sph")){P*p=&pr[np++];p->t=2;p->cs=1;fscanf(f,"%d%lf%lf%lf%lf",&p->m,&p->c.x,&p->c.y,&p->c.z,&p->r);}
  else if(!strcmp(k,"light")){L*l=&li[nl++];V t;fscanf(f,"%d%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf",&l->g,&l->c.x,&l->c.y,&l->c.z,&l->j.x,&l->j.y,&l->j.z,&l->I,&t.x,&t.y,&t.z,&l->ci,&l->co);l->spot=l->ci>-1;if(l->spot)l->d=norm(sub(t,l->c));}
 }fclose(f);
 int W=atoi(a[3]),H=atoi(a[4]),S=atoi(a[5]);st=88172645463325252ull+atoi(a[6])*7919ull;for(int i=0;i<20;i++)rnd();
 V fw=norm(sub(ct,cp)),rt=norm(cross(v(0,1,0),fw)),up=cross(fw,rt);double th=tan(fov*M_PI/360),as=(double)W/H;
 float*o[3];for(int g=0;g<3;g++)o[g]=calloc(W*H,4);
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){double ac[3]={0,0,0};for(int s=0;s<S;s++){
   double px=((x+rnd())/W*2-1),py=(1-(y+rnd())/H*2);double r2=px*px*.7+py*py*.3;double kk=1+bar*r2;
   V d=norm(add(add(fw,mul(rt,px*as*th*kk)),mul(up,py*th*kk)));V oo=cp;double T=1;double smp[3]={0,0,0};
   for(int b=0;b<5;b++){double t;V n;int id=trace(oo,d,1e8,&t,&n,0);double D=id<0?30:t;
    if(b==0&&fog>0){double u=rnd()*D;V p=add(oo,mul(d,u));double w=fog*D*exp(-fog*u)*.045;for(int i=0;i<nl;i++){if(li[i].g==1)continue;V dd;double ds;double I=phase(&li[i],p,&dd,&ds);if(I<=0)continue;double tt;V nn;if(trace(p,dd,ds-.02,&tt,&nn,1)>=0)continue;double q=w*I;smp[li[i].g]+=q>.7?.7:q;}}
    if(id<0)break;T*=exp(-fog*t);M*m=&mats[pr[id].m];V p=add(oo,mul(d,t));
    if(m->em>0){if(b==0||b==1&&0)smp[m->grp]+=T*m->em;break;}
    if(dot(n,d)>0)n=mul(n,-1);p=add(p,mul(n,1e-3));
    if(m->spec>0&&rnd()<m->spec){V r=sub(d,mul(n,2*dot(d,n)));if(m->rough>0)r=norm(add(r,mul(hemi(n),m->rough)));oo=p;d=norm(r);
      // glossy highlight from lights is found by following the reflection
      double tt;V nn;int h=trace(oo,d,1e8,&tt,&nn,0);if(h>=0&&mats[pr[h].m].em>0){if(b==0)smp[mats[pr[h].m].grp]+=T*mats[pr[h].m].em*.8;break;}T*=.85;continue;}
    double al=alb(m,p,n);
    for(int i=0;i<nl;i++){V dd;double ds;double I=phase(&li[i],p,&dd,&ds);double cs=dot(n,dd);if(I<=0||cs<=0)continue;double tt;V nn;if(trace(p,dd,ds-.02,&tt,&nn,1)>=0)continue;{double q=T*al*I*cs/M_PI;if(b>0&&q>1.2)q=1.2;smp[li[i].g]+=q;}}
    T*=al;if(b>1){double q=al<.2?.2:al;if(rnd()>q)break;T/=q;}oo=p;d=hemi(n);
   }
   for(int g=0;g<3;g++)ac[g]+=smp[g]>30?30:smp[g];}
  for(int g=0;g<3;g++)o[g][y*W+x]=ac[g]/S;}
 for(int g=0;g<3;g++){char nme[512];snprintf(nme,512,"%s_g%d.f32",a[2],g);FILE*q=fopen(nme,"wb");fwrite(o[g],4,W*H,q);fclose(q);}
 return 0;}
