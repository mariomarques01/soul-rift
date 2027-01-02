"""Os mortos da mansão: corpos humanos (MakeHuman, CC0), pálidos e de olhos vazios, com mortalhas, correntes e cabelo.
Uso: MAKEHUMAN=/caminho/makehuman python3 tools/sculpt_ghosts.py [id...]
Cor por vértice, sem textura. COLOR.a: 0 tecido, .5 cabelo, 1 corpo. UV2: pele = mapa do corpo, < -5 = luz própria."""
import os,sys
from human import *
from sculpt_hunter import hmap,mouth_in
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','spectres')+'/'
M='macrodetails/'; E_='expression/units/caucasian/'; U_=M+'universal-'
LIT=-9.
def bmap(b):
    if b=='jaw' or b.startswith('tongue'): return 'jaw'
    if b.startswith('finger') and not b.startswith('finger1') and b.split('-')[1][0] in '23': return 'fing.'+b[-1].lower()
    r=b.split('.')[0]; return 'upper' if r in('spine01','clavicle','shoulder01','breast','neck01') else hmap(b)
def gaunt(k=1.):
    d={'head/head-fat-decr':.8*k,'forehead/forehead-temple-decr':.6*k}
    for q in 'lr': d.update({f'cheek/{q}-cheek-volume-decr':1.1*k,f'cheek/{q}-cheek-bones-incr':.8*k,f'cheek/{q}-cheek-inner-decr':.8*k,f'eyes/{q}-eye-scale-incr':.5,f'eyes/{q}-eye-push1-in':.7,f'armslegs/{q}-hand-fingers-length-incr':.9*k,f'armslegs/{q}-hand-fingers-diameter-decr':.7*k})
    return d
def face(m=1.,brow=.9): return {E_+'mouth-open':m,E_+'eye-left-opened-up':.9,E_+'eye-right-opened-up':.9,E_+'eyebrows-left-inner-up':brow,E_+'eyebrows-right-inner-up':brow}

class Ghost:
    def __init__(s,name,T,height,jaw=8,pose=None,seed=3):
        s.n=name; s.rng=np.random.default_rng(seed); h=s.h=Human(T,height); J=h.j; s.parts=[]
        for g,b in(('helper-lower-teeth','jaw'),('helper-tongue','jaw'),('helper-upper-teeth','head')): i=np.unique(h.F[h.G==g]); h.w[i]=0; h.w[i,h.names.index(b)]=1; h.v[i]=h.v[i]*[.64,1,1]-[0,0,.006]
        s.inner=mouth_in(h); iv=np.setdiff1d(np.unique(h.F[s.inner]),np.unique(h.F[~s.inner&(h.G=='body')])); h.v[iv]*=[.58,1,1]; P={'jaw':about((1,0,0),jaw)}
        for q,x in(('.L',1),('.R',-1)):
            P['upperarm01'+q]=((x*.24,-.97,-.03),'lowerarm01'+q); P['lowerarm01'+q]=((x*.13,-.985,.06),'wrist'+q); P['wrist'+q]=((x*.06,-.99,.08),'finger3-1'+q)
            w,a,b=J('wrist'+q),J('finger2-1'+q),J('finger5-1'+q); pn=unit(np.cross(a-w,b-w)); pn=pn if pn@(J('finger3-3'+q,'tail')-J('finger3-1'+q))>0 else -pn
            for f in '2345':
                for k,d in((2,20),(3,16)): P[f'finger{f}-{k}{q}']=('curl',d,pn)
        if pose: pose(h,P)
        h.pose(P); h.collapse(bmap); h.dense(); s.frame()
    def frame(s):
        h=s.h; J=h.j; y=lambda b:V(0,J(b)[1],J(b)[2]); hp=V(0,J('upperleg01.L')[1]+.05,0)
        s.B=B={'root':(None,(0,0,0),(0,.3,0)),'hips':('root',hp,y('spine03')),'chest':('hips',y('spine03'),y('spine01')),'upper':('chest',y('spine01'),y('neck01')),'head':('upper',y('neck02'),J('head','tail')),'jaw':('head',J('jaw'),J('jaw','tail'))}
        for a,q in(('.l','.L'),('.r','.R')):
            B['arm'+a]=('upper',J('upperarm01'+q),J('lowerarm01'+q)); B['fore'+a]=('arm'+a,J('lowerarm01'+q),J('wrist'+q)); B['hand'+a]=('fore'+a,J('wrist'+q),J('finger3-1'+q)); B['fing'+a]=('hand'+a,J('finger3-2'+q),J('finger3-3'+q,'tail'))
            B['leg'+a]=('hips',J('upperleg01'+q),J('lowerleg01'+q)); B['shin'+a]=('leg'+a,J('lowerleg01'+q),J('foot'+q)); B['foot'+a]=('shin'+a,J('foot'+q),J('foot'+q,'tail'))
        s.ey=h.eye('l')[0][1]; s.nk=J('neck01')[1]; s.hp=hp[1]; s.sh=J('upperarm01.L')[1]
    def w(s,*b): W=s.h.W; z=np.zeros(len(s.h.di)); return sum((W[k][s.h.di] for k in b if k in W),z)
    def near(s,q,k=6): # veste: pesos do corpo embaixo
        h=s.h; d,i=h.tree.query(q.p,k=k); w=1/(d+.01)**2; w/=w.sum(1,keepdims=True); q.W={b:(x[h.di[i]]*w).sum(1) for b,x in h.W.items() if np.ndim(x)}; return q
    def add(s,*q): s.parts+=q; return q[0]
    # ---- pele: pálida, órbitas e boca negras, veias vêm do shader
    def skin(s,col,keep=None,cut=.5,socket=(.006,.006,.008),bruise=(.30,.28,.34),eye=None,eyes=(1,-1),esz=.0062):
        h=s.h; fc=h.v[h.F].mean(1); m=(h.G=='body')&~s.inner; hd=h.fw('head','jaw')>.5; ey,er=h.eye('l'); u=er/.0145; up=unit(V(*h.j('head','tail'))-V(*h.j('head'))); EC=[h.eye(a)[0] for a in 'lr']; sock=np.min([np.linalg.norm(fc-c,axis=1) for c in EC],0)<.0178*u; m&=~sock; m&=hd|(keep(fc,h) if keep else True)
        for part,red in((m&hd,.12),(m&~hd,cut)):
            if not part.any(): continue
            q=h.part(part,col); p,f=q.p,q.t; raw=q.raw; n,W,vi=q.n,q.W,q.vi
            if red>.02:
                v,t=fast_simplification.simplify(p.astype('f4'),f.astype('i4'),target_reduction=red,agg=4); i=cKDTree(p).query(v)[1]; q=Part(v,n[i],q.c[i],q.uv[i]*0,t); q.W={k:x[i] for k,x in W.items()}; q.uv2=raw[i]; vi=vi[i]
            else: q.uv2=raw
            s.paint(q,vi,socket,bruise); s.add(q)
        k=(h.G=='body')&s.inner; q=h.part(k,(.012,.004,.006)); q.uv2=np.full((len(q.p),2),-1.); s.add(q)
        for g,c in(('helper-upper-teeth',(.34,.32,.26)),('helper-lower-teeth',(.30,.28,.22))): q=h.part(None,c,group=g); q.uv2=np.full((len(q.p),2),-1.); s.add(q)
        for side in(1,-1): # olho: esfera negra; às vezes um ponto de luz no fundo
            c,r=h.eye('l' if side>0 else 'r'); f=s.fwd(); s.ball(c-f*r*.80,r*1.42,(.0,.0,.0),'head')
            if eye is not None and side in eyes: s.ball(c+f*r*.50,esz,eye,'head',LIT,6)
    def fwd(s): a,b=s.h.eye('l')[0],s.h.eye('r')[0]; u=V(*s.h.j('head','tail'))-V(*s.h.j('head')); return unit(np.cross(a-b,u))
    def paint(s,q,vi,socket,bruise):
        h=s.h; x,y,z=q.p.T; fr=q.n[:,2]; ec,er=h.eye('l'); G=lambda cx,cy,a,b:np.exp(-((np.abs(x)-cx)/a)**2-((y-cy)/b)**2)*sstep(-.1,.35,fr)*(z>ec[2]-.07); tint=lambda k,c:q.c.__setitem__((slice(None),slice(0,3)),q.c[:,:3]+(V(*c)-q.c[:,:3])*np.clip(k,0,1)[:,None])
        if y.max()<s.nk: return
        lip=np.maximum(h.mask('mouth/mouth-upperlip-volume-incr'),h.mask('mouth/mouth-lowerlip-volume-incr'))[vi]; u=er/.0145; br=np.array(bruise)*q.c[:,:3].mean()
        tint(.75*G(.043*u,ec[1]-.058*u,.014*u,.034*u),br*1.0); tint(1.35*G(ec[0],ec[1]-.006*u,.030*u,.027*u),br*.55); tint(1.7*G(ec[0],ec[1],.0195*u,.0165*u),socket); tint(.55*G(0,ec[1]-.046*u,.012*u,.008*u),br*.5); tint(.9*np.clip(lip*2-.3,0,1),br*.35)
    def ball(s,c,r,col,bone,uv=-1.,seg=10):
        th=np.linspace(0,2*np.pi,seg,endpoint=False); ph=np.linspace(.01,np.pi-.01,max(5,seg//2+1)); P=np.stack([np.outer(np.cos(th),np.sin(ph)),np.outer(np.ones(seg),np.cos(ph)),np.outer(np.sin(th),np.sin(ph))],2); q=grid(V(*c)+P*r,np.tile(np.array([*col,1.]),(seg,len(ph),1)),np.zeros((seg,len(ph),2)),True,bone); q.n=P.reshape(-1,3).astype(np.float32); q.uv2=np.full((len(q.p),2),uv); return s.add(q)
    # ---- pano que cai: suporte do corpo por altura e ângulo, depois dobras e barra rasgada
    def drape(s,y0,y1,keep,col,nu=72,nv=18,off=.02,fold=.03,fr=11,flare=.10,gap=0.,tear=(.1,1.),hem=.12,ph=0.,dark=.55,hang=.985,cz=0.,top=None,sm=1.3,neck=0.,turn=0.):
        h=s.h; X=h.dp[keep]-V(0,0,cz); th=np.linspace(gap,2*np.pi-gap,nu,endpoint=gap>0)+turn; v=np.linspace(0,1,nv); D=np.stack([np.sin(th),np.cos(th)],1); R=np.zeros((nv,nu)); A=np.arctan2(X[:,0],X[:,2]); pr=X[:,[0,2]]@D.T; dl=np.cos(A[:,None]-th[None])>.45; pr=np.where(dl,pr,-9)
        for j,k in enumerate(v):
            y=y0+(y1-y0)*k; m=np.abs(X[:,1]-y)<max(.03,(y0-y1)/nv*.8); R[j]=pr[m].max(0) if m.any() else -9
        for j in range(nv): R[j]=np.where(R[j]>0,R[j],R[j-1] if j else .05)
        for j in range(1,nv): R[j]=np.maximum(R[j],R[j-1]*hang)
        R=gaussian_filter(R,(1.0,sm),mode=('nearest','wrap' if gap==0 else 'nearest')); r=s.rng; ln=1+hem*(np.sin(th*3+ph)*.6+np.sin(th*7+ph*2)*.4)+hem*.6*r.standard_normal(nu); f=.55*np.sin(th*fr+1.4*np.sin(th*2+ph)+ph)+.30*np.sin(th*(fr*2-3)+ph*3)+.15*np.sin(th*(fr*3+2)); P=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2))
        for j,k in enumerate(v):
            a=.12+.88*k**.8; q=R[j]+off+flare*k**1.5+fold*a*f*(1+.35*np.sin(k*5+th*2)); q=q*(1-(1-neck)*(1-sstep(0,.16,k))**1.5) if neck else q; y=y0+(y1-y0)*k*(1+(ln-1)*k); y=y+(top(th)*(1-k) if top else 0); P[:,j]=np.c_[np.sin(th)*q,y,np.cos(th)*q+cz-.05*k*k]; sh=dark+(1-dark)*(f*.5+.5); C[:,j]=np.c_[np.outer(sh*(1-.25*k),col),np.zeros(nu)]; U[:,j]=np.c_[th/(2*np.pi)*6,np.full(nu,tear[0]+(tear[1]-tear[0])*k)]
        q=grid(P,C,U,gap==0); o=(q.n[:,[0,2]]*q.p[:,[0,2]]).sum()
        if o<0: q.n=-q.n; q.t=q.t[:,::-1]
        q.uv2=np.full((len(q.p),2),-2.); return s.add(s.near(q))
    def shell(s,face,off,col,wr=.006,tear=None): # roupa justa: o próprio corpo, afastado e amassado
        h=s.h; fc=h.v[h.F].mean(1); m=(h.G=='body')&~s.inner&face(fc,h); q=h.part(m,col); v,t=fast_simplification.simplify(q.p.astype('f4'),q.t.astype('i4'),target_reduction=.6,agg=4); i=cKDTree(q.p).query(v)[1]; k=Part(v,q.n[i],q.c[i],np.zeros((len(v),2)),t); k.W={b:x[i] for b,x in q.W.items()}; x,y,z=v.T
        d=np.sin(y*46+x*21+2*np.sin(x*17+z*9))*.5+.5*np.sin(y*83-x*37+z*40); k.p=(v+k.n*(off+wr*d)[:,None] if np.ndim(off) else v+k.n*(off+wr*d[:,None])).astype(np.float32); k.c[:,:3]*=(.72+.28*d)[:,None]; k.c[:,3]=0; k.uv=np.c_[np.full(len(v),3.5),tear(v) if tear else np.full(len(v),.1)].astype(np.float32); k.uv2=np.full((len(v),2),-2.); return s.add(k)
    def sleeve(s,col,t0=.12,t1=1.02,r0=.060,r1=.10,drop=.10,tear=(.1,1.),nu=18,nv=12,fold=.014,ph=0.):
        for a,x in(('.l',1),('.r',-1)):
            S,E,K=(V(*s.B[b+a][1]) for b in('arm','fore','hand')); c=spline([S,E,K,K+unit(K-E)*.12],60); u=np.linspace(0,1,nv); th=np.linspace(0,2*np.pi,nu,endpoint=False); P=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)); L=np.linspace(t0,t1,nv)*.86
            for j,k in enumerate(u):
                p=c[min(59,int(L[j]*59))]; r=r0+(r1-r0)*k**1.4; f=np.sin(th*5+ph+k*3)*.6+np.sin(th*3-k*4)*.4; q=r+fold*(.4+.6*k)*f; P[:,j]=p+np.c_[np.cos(th)*q,np.zeros(nu)-drop*k*k*(.5-.5*np.sin(th))*(1+.25*np.sin(th*4+ph)),np.sin(th)*q]; C[:,j]=np.c_[np.outer(.62+.38*(f*.5+.5),col)*(1-.2*k),np.zeros(nu)]; U[:,j]=np.c_[th/(2*np.pi)*3,np.full(nu,tear[0]+(tear[1]-tear[0])*k)]
            q=grid(P,C,U,True); ax=q.p-c[np.argmin(np.linalg.norm(q.p[:,None]-c[None],axis=2),1)]; 
            if (q.n*ax).sum()<0: q.n=-q.n; q.t=q.t[:,::-1]
            k=np.repeat(u[None],nu,0).ravel(); el=np.linalg.norm(E-S)/(np.linalg.norm(E-S)+np.linalg.norm(K-E)+.12); w=sstep(el-.12,el+.12,t0*.86+(t1-t0)*.86*k); q.W={'arm'+a:1-w,'fore'+a:w}; q.uv2=np.full((len(q.p),2),-2.); s.add(q)
    def rag(s,p,l,w,col,out=(0,0,0),bone=None,n=9,side=None):
        r=s.rng; p=V(*p); o=V(*out); q=strip([p,p+o*.3*l+V(0,-.3*l,0),p+o*.6*l+V(r.normal(0,.03),-.65*l,0),p+o*l+V(r.normal(0,.06),-l,0)],w,col,side if side is not None else (1,0,0),n=n,rng=r,bone=bone); q.uv2=np.full((len(q.p),2),-2.); 
        if bone is None: s.near(q)
        return s.add(q)
    def links(s,pts,r=.030,col=(.16,.16,.19),bone=None,th=.30): # corrente
        c=spline(pts,200); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]; n=max(2,int(L[-1]/(r*1.45))); out=[]
        for i in range(n):
            t=(i+.5)/n*L[-1]; k=min(np.searchsorted(L,t),198); p=c[k]; d=unit(c[min(k+1,199)]-c[max(k-1,0)]); a=unit(np.cross(d,V(.31,.2,1))); b=np.cross(d,a); a=a if i%2 else b; a2=np.linspace(0,2*np.pi,9,endpoint=False); b2=np.linspace(0,2*np.pi,5,endpoint=False); nn=np.cross(d,a); P=np.zeros((9,5,3))
            for j,f in enumerate(b2): o=np.outer(np.cos(a2),d*1.35)+np.outer(np.sin(a2),a*.8); P[:,j]=p+o*r*(1+th*np.cos(f))+nn*r*th*np.sin(f)
            P=np.concatenate([P,P[:,:1]],1); C=np.tile(np.array([*(np.array(col)*s.rng.uniform(.7,1.3)),1.]),(9,6,1)); q=grid(P,C,np.zeros((9,6,2)),True,bone); q.uv2=np.full((len(q.p),2),-1.)
            if bone is None:
                s.near(q,3); k=sum(q.W.pop(b) for b in AR if b in q.W); q.W['upper']=q.W.get('upper',0)+k
            out.append(q)
        s.parts+=out
    def hair(s,n,L,col,curtain=0.,w=(.010,.022),back=.0,lines=(.085,.080,.045,.010,-.02,-.05),spread=.05,nn=11):
        h=s.h; r=s.rng; dp=h.dp; k=s.h.eye('l')[1]/.0145; cz=s.B['head'][1][2]+.02; th=np.degrees(np.abs(np.arctan2(dp[:,0],dp[:,2]-cz))); ok=(s.w('head')>.5)&(dp[:,1]>s.ey+k*np.interp(th,[0,30,60,80,110,180],lines)); cand=dp[ok]; s.scalp(col,lambda p:sstep(-.004,.012,p[:,1]-s.ey-k*np.interp(np.degrees(np.abs(np.arctan2(p[:,0],p[:,2]-cz))),[0,30,60,80,110,180],lines)))
        for i in range(n):
            p,m=h.near(cand[r.integers(len(cand))]); sd=1 if p[0]+r.normal(0,.008)>0 else -1; pts=[p+m*.002]; ns=[m]; pos=p; bk=sstep(.02,-.05,p[2]-cz); cf=r.random()<curtain
            for _ in range(12):
                g=V(sd*(.18 if cf else .8)*(1-bk),-1.,(.5 if cf else -.5)*(1-bk)-.1); pos=pos+unit(g-m*(g@m)+1e-4)*.026*k; b,m=h.near(pos); pos=b; pts.append(b+m*.008*k); ns.append(m)
                if pos[1]<s.ey-(.005 if cf else .03)*k+r.uniform(-.02,.02): break
            q=pts[-1]; o=unit(V(q[0],0,q[2]-cz)); l=r.uniform(*L); e=min(1,l/.55); pp=r.uniform(0,6.3)
            for f in(.25,.5,.75,1.): pts.append(q+o*(.03*f+spread*f*f)*e+V((.022*np.sin(pp+f*7)*f**.5+sd*.05*f*f)*e,-l*f,-back*f*f+.016*np.cos(pp+f*6))); ns.append(o)
            ks=np.linspace(0,len(ns)-1,nn).round().astype(int); c=card(pts,r.uniform(*w)*k,V(*col)*r.uniform(.45,1.1),[ns[j] for j in ks],r,n=nn,bone='head',tip=.45); c.uv2=np.full((len(c.p),2),-1.); c.hair=True; s.add(c)
    def scalp(s,col,f):
        for q in s.parts:
            if q.uv2 is not None and q.W and 'head' in q.W and len(q.p)>600 and q.uv2[:,0].min()>=0: k=(f(q.p)*(q.W['head']>.5)*.8)[:,None]; q.c[:,:3]=q.c[:,:3]*(1-k)+V(*col)*.55*k
    # ---- correntes de ossos no pano e no cabelo
    def ring(s,g,up,parts,yt,yb,N,L,share=1.,z0=0.,take=None):
        X=np.concatenate([q.p for q in parts]); th=np.arctan2(X[:,0],X[:,2]-z0); rd=np.hypot(X[:,0],X[:,2]-z0); u=np.clip((yt-X[:,1])/(yt-yb),0,1)
        for k in range(N):
            a=2*np.pi*k/N; nr=np.cos(th-a)>np.cos(np.pi/N*1.3); at=lambda lo,hi,d:(np.median(rd[nr&(u>=lo)&(u<=hi)]) if (nr&(u>=lo)&(u<=hi)).sum()>3 else d); r0=at(0,.3,.14); r1=max(at(.65,1,r0*1.3),r0*.8); A=V(np.sin(a)*r0,yt,z0+np.cos(a)*r0); Z=V(np.sin(a)*r1,yb,z0+np.cos(a)*r1)
            for j in range(L): s.B[f'c.{g}{k}.{j+1}']=(up if j==0 else f'c.{g}{k}.{j}',A+(Z-A)*j/L,A+(Z-A)*(j+1)/L)
        for q in parts:
            th=np.arctan2(q.p[:,0],q.p[:,2]-z0); u=np.clip((yt-q.p[:,1])/(yt-yb),0,1); f=(th/(2*np.pi)*N)%N; i0=f.astype(int)%N; t=sstep(.1,.9,f-np.floor(f)); lv=[sstep(j/L-.02,j/L+.6/L,u) for j in range(L)]+[np.zeros(len(u))]
            W=q.W if q.W else {q.bone if isinstance(q.bone,str) else up:np.ones(len(u))}; q.W={b:x*(1-lv[0]*share) for b,x in W.items()}
            for j in range(L):
                w=share*(lv[j]-lv[j+1])
                for k in range(N): q.W[f'c.{g}{k}.{j+1}']=w*((i0==k)*(1-t)+((i0+1)%N==k)*t)
    def save(s,legs=True,jaw=True):
        for q in s.parts:
            if q.uv2 is None: q.uv2=np.full((len(q.p),2),-1.)
            if isinstance(q.bone,str) or q.W is None: continue
            if not legs: # pernas somem na névoa: o pano inteiro é do quadril
                for b in('leg.l','leg.r','shin.l','shin.r','foot.l','foot.r'):
                    if b in q.W: q.W['hips']=q.W.get('hips',0)+q.W.pop(b)
            q.W={b:np.broadcast_to(x,(len(q.p),)) for b,x in q.W.items() if np.ndim(x) or x}
        if not legs: s.B={b:x for b,x in s.B.items() if b[:3] not in('leg','shi','foo')}
        top=max(q.p[:,1].max() for q in s.parts); print('%s altura %.2f olho %.2f'%(s.n,top,s.ey),end=' | '); export(OUT+s.n+'.glb',s.parts,s.B)

AR=('arm.l','arm.r','fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')
def torso(g,lo=-9,hi=9,arms=.4): return (g.w(*AR)<arms)&(g.h.dp[:,1]>lo)&(g.h.dp[:,1]<hi)
bare=lambda y:(lambda fc,h:(fc[:,1]>y)|(h.fw(*AR)>.35))
fore=lambda fc,h:(h.fw('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')>.5)&(fc[:,1]<h.j('lowerarm01.L')[1]*.35+h.j('wrist.L')[1]*.65)
def both(*f): return lambda fc,h:np.any([k(fc,h) for k in f],0)
def mk(sex,age,mus,wgt,**k): # mistura de velho e jovem
    d={}
    for a,x in(('young',1-age),('old',age)):
        if x: d[f'{M}caucasian-{sex}-{a}']=x; d[f'{U_}{sex}-{a}-{mus}muscle-{wgt}weight']=x
    return d

def observer():
    """Amortalhado: um lençol fúnebre sobre a cabeça e um único olho que atravessa o pano."""
    g=Ghost('observer',{**mk('male',.5,'min','min'),**gaunt(1.2)},2.55,jaw=14); h=g.h; c=(.50,.50,.56); g.skin((.40,.41,.47),fore)
    g.parts=[q for q in g.parts if q.p[:,1].max()<g.nk or q.W and 'fore.l' in q.W and max(q.W['fore.l'])>.5]
    k=h.dp[:,1]>-1; hd=g.w('head','jaw')>.5; top=h.dp[:,1].max(); cz=.02
    # capuz do lençol: cai do alto da cabeça, colado ao rosto, com um rasgo no olho
    q=g.drape(top+.012,g.sh-.05,(g.w(*AR)<.6)&(h.dp[:,1]>g.sh-.25),c,nu=84,nv=30,off=.010,fold=.010,fr=9,flare=.03,tear=(0,.06),hem=.0,cz=cz,hang=.90,sm=1.0); r=np.hypot(q.p[:,0],q.p[:,2]-cz); u=np.clip((top+.012-q.p[:,1])/.10,0,1); s_=np.sqrt(np.clip(1-(1-u)**2,0,1)); q.p[:,0]*=s_; q.p[:,2]=(q.p[:,2]-cz)*s_+cz
    x,y,z=q.p.T; e=V(0.026,g.ey+.004); d=np.hypot((x-e[0])/1.5,y-e[1])/1.35*(1+.25*np.sin(np.arctan2(y-e[1],x-e[0])*5)); fr_=z>cz; hole=(sstep(.040,.020,d)*fr_)[:,None]; q.c[:,:3]=q.c[:,:3]*(1-hole)+V(.006,.005,.01)*hole; q.p[:,2]-=.022*hole[:,0]
    m=np.hypot(x/1.0,(y-(g.ey-.105))/1.9); mo=(sstep(.046,.018,m)*fr_)[:,None]; q.c[:,:3]*=1-.85*mo; q.p[:,2]-=.030*mo[:,0]; m2=(np.exp(-((x+.034)/.022)**2-((y-g.ey)/.018)**2)*fr_)[:,None]; q.c[:,:3]*=1-.72*m2; q.p[:,2]-=.014*m2[:,0]
    zf=q.p[np.argmin(np.hypot(x-e[0],y-e[1])+9*(~fr_)),2]; g.ball((e[0],e[1],zf+.006),.0105,(.50,.18,1.),'head',LIT,10)
    a=g.drape(g.sh+.100,.10,(g.w('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')<.3)&(h.dp[:,1]<g.sh+.09),c,nu=84,nv=22,off=.022,fold=.034,fr=10,flare=.10,tear=(.0,1.),hem=.16,ph=1,neck=.42); b=g.drape(g.sh+.085,.62,(g.w('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')<.3)&(h.dp[:,1]<g.sh+.05),V(*c)*.82,nu=60,nv=14,off=.045,fold=.04,fr=7,flare=.10,tear=(.12,1.1),hem=.3,ph=2,neck=.5)
    for s in(1,-1):
        for i in range(5): t=g.rng.uniform(.1,1); A,E=V(*g.B['arm.l'][1]),V(*g.B['hand.l'][1]); g.rag((A*(1-t)+E*t)*V(s,1,1)+V(0,.03,0),g.rng.uniform(.35,.7),g.rng.uniform(.03,.06),c,(s*.1,0,-.25))
        for k in range(3): y=1.05-.0; 
    for i in range(3): # cordas que prendem a mortalha
        y=g.sh-.18-.24*i; t=np.linspace(0,2*np.pi,15); pts=[]; 
        for x in t: d=V(np.sin(x),0,np.cos(x)); X=np.r_[a.p,b.p]; n=np.abs(X[:,1]-y)<.07; pts.append(V(0,y+.03*np.sin(x*2+i),0)+d*(float((X[n]@d).max())+.006))
        g.add(g.near(tube(pts,.013,.013,(.20,.18,.15),n=30,m=5)))
    g.ring('sk','hips',[a,b],g.hp+.02,.12,8,2); g.save(False)

def bruxa():
    """Enforcada: velha de camisola, corda no pescoço, cabelo branco solto."""
    def P(h,P): P['neck02']=about((0,0,1),9); P['head']=about((0,0,1),10)
    g=Ghost('bruxa',{**mk('female',1.,'min','min'),**gaunt(1.15),**face(1.1),'nose/nose-hump-incr':.8},2.12,jaw=9,pose=P); h=g.h; c=(.40,.44,.42); g.skin((.42,.45,.43),both(bare(g.sh-.05),fore),bruise=(.24,.30,.27))
    g.shell(lambda fc,h:(fc[:,1]>g.hp+.05)&(fc[:,1]<g.sh+.028)&(h.fw('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')<.1),.012,c,.006,lambda p:np.clip(.3+.5*sstep(g.sh-.03,g.sh+.03,p[:,1]),0,1)); a=g.drape(g.sh-.20,.05,torso(g,.5,g.sh-.1),c,nu=84,nv=22,off=.018,fold=.036,fr=12,flare=.17,hem=.16); b=g.drape(g.hp+.14,.45,torso(g,.5,g.sh-.1),V(*c)*.8,nu=72,nv=12,off=.035,fold=.035,fr=9,flare=.14,tear=(.2,1.1),hem=.35,ph=2)
    g.sleeve(c,r0=.062,r1=.125,drop=.22,tear=(.05,1.05)); g.hair(150,(.45,.85),(.58,.60,.58),curtain=.22,spread=.12); rc=(.30,.25,.17); nk=V(*g.B['head'][1]); R=.062
    for k in range(3): g.add(g.near(tube([nk+V(np.sin(t)*R*1.05,-.012+.021*k-.016*np.cos(t),np.cos(t)*R*1.12+.004) for t in np.linspace(0,2*np.pi,13)],.0115,.0115,rc,n=26,m=6)))
    k0=nk+V(R*.9,.02,-.045); tp=[k0+V(.02,-.02,0),k0+V(.05,.06,-.03),k0+V(.10,-.03,-.06),k0+V(.11,-.35,-.05),k0+V(.10,-.75,.0)]; g.ball(k0,.026,rc,'upper'); q=tube(tp,.0125,.011,rc,n=26,m=6,bone='upper'); g.add(q); g.rag(tp[-1],.16,.014,rc,bone='upper')
    hp=[q for q in g.parts if getattr(q,'hair',0)]; g.ring('sk','hips',[a,b],g.hp+.02,.08,8,2); g.ring('vl','head',hp,g.ey-.03,g.ey-.85,6,2,1.,-.02); g.save(False)

def hood(g,col,r=1.,deep=.05,drop=.16):
    h=g.h; c=V(*g.B['head'][1]); k=h.eye('l')[1]/.0145; ce=V(0,g.ey+.012*k,c[2]+.008); nu,nv=36,16; P=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)) # u: volta da nuca à testa; v: da borda para trás
    for i in range(nu):
        t=-np.pi*.80+2*np.pi*.80*i/(nu-1) # ângulo em torno do rosto, 0 = topo
        for j in range(nv):
            v=j/(nv-1); f=np.cos(v*np.pi*.5); z=.135*k*r*(f**.8)+deep*(1-v)**4-.115*k*v; rr=(.122*k*r)*(np.sin(np.clip(.52+v*.55,0,1)*np.pi*.5) if v<.85 else np.sin(.9*np.pi*.5)*(1-v)/.15); rr*=1+.05*np.sin(t*9+v*4)*(1-v*.5); y=np.cos(t)*rr*1.22; x=np.sin(t)*rr
            if np.cos(t)<0: y-=drop*k*(-np.cos(t))**1.5*(1-.3*v); x*=1+.35*(-np.cos(t))
            P[i,j]=ce+V(x,y,z-.02*k*(np.cos(t)<0)); sh=.55+.45*(np.sin(t*9+v*4)*.5+.5); C[i,j]=[*(np.array(col)*sh),0]; U[i,j]=[3.5,.25*(1-v)]
    q=grid(P,C,U,False,'head'); ax=q.p-ce
    if (q.n*ax).sum()<0: q.n=-q.n; q.t=q.t[:,::-1]
    w=sstep(g.ey-.10*k,g.ey-.24*k,q.p[:,1]); q.W={'head':1-w,'upper':w}; q.uv2=np.full((len(q.p),2),-2.); return g.add(q)

def ceifador():
    """Ceifeiro: rosto de cadáver no fundo do capuz, trapos negros que viram fumaça."""
    g=Ghost('ceifador',{**mk('male',1.,'min','min'),**gaunt(1.6),**face(.9,.2)},2.42,jaw=12); h=g.h; c=(.085,.080,.105); g.skin((.46,.45,.47),fore,eye=(.75,.35,1.),bruise=(.18,.16,.2))
    hood(g,c,1.04,.06); g.shell(lambda fc,h:(fc[:,1]>g.hp+.05)&(fc[:,1]<g.sh+.07)&(h.fw('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')<.1),.022,c,.008); a=g.drape(g.sh-.16,.02,torso(g,.5,g.sh-.1),c,nu=84,nv=22,off=.03,fold=.045,fr=10,flare=.20,hem=.22); b=g.drape(g.sh+.05,.75,g.w('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')<.2,V(*c)*1.25,nu=72,nv=14,off=.035,fold=.04,fr=8,flare=.12,tear=(.12,1.1),hem=.4,ph=2,gap=.35)
    g.sleeve(c,r0=.08,r1=.16,drop=.34,tear=(.05,1.05),fold=.02)
    for i in range(16): t=g.rng.uniform(0,6.28); d=V(np.sin(t),0,np.cos(t)); g.rag(d*V(.24,0,.17)+V(0,g.rng.uniform(g.hp-.1,g.sh-.1),0),g.rng.uniform(.6,1.1),g.rng.uniform(.03,.07),c,d*.35,side=(np.cos(t),0,-np.sin(t)))
    H=V(*g.B['hand.r'][1]); H=H+V(0,-.07,.035); wd=(.14,.11,.09); g.add(tube([H+V(.01,-1.05,0),H+V(-.015,-.4,0),H+V(.01,.4,0),H+V(-.01,1.30,0)],.019,.015,wd,n=18,m=7,bone='hand.r')); top=H+V(-.01,1.27,0); n=18; P=np.zeros((5,n,3)); C=np.zeros((5,n,4)) # lâmina em arco para a frente
    for j in range(n):
        k=j/(n-1); ce=top+V(0,.05+.20*np.sin(k*np.pi*.62)-.30*k*k,.02+.95*k); w=.085*(1-k)**.7+.003; dn=unit(V(0,-1,-.35-.6*k))
        for i,(u,o) in enumerate(((0,0),(.35,.010),(1,0),(.35,-.010),(0,0))): P[i,j]=ce+dn*w*u*1.6+V(o*(1-k),0,0); C[i,j]=[*(V(.30,.30,.36)*(.55+.9*u)),1]
    q=grid(P,C,np.zeros((5,n,2)),False,'hand.r'); q.uv2=np.full((len(q.p),2),-1.); g.add(q); g.ball(top,.034,wd,'hand.r'); g.ring('sk','hips',[a,b],g.hp+.02,.06,8,2); g.save(False)

def carcereiro():
    """Acorrentado: o preso que virou guarda. Grilhões, correntes no peito e gaiola de ferro na cabeça."""
    g=Ghost('carcereiro',{**mk('male',.45,'max','average'),**gaunt(.7),**face(1.0,.5),'torso/torso-scale-horiz-incr':.5},2.34,jaw=9); h=g.h; c=(.26,.26,.30); g.skin((.36,.37,.43),both(bare(g.hp-.05)),bruise=(.26,.22,.30)); tr=lambda p:np.clip(.55+.3*np.sin(p[:,0]*16+p[:,1]*9)+.4*sstep(g.hp+.45,g.sh,p[:,1]),0,1)
    g.shell(lambda fc,h:(fc[:,1]>g.hp-.06)&(fc[:,1]<g.sh+.02)&(h.fw(*AR)<.35),.014,c,.007,tr); a=g.drape(g.hp+.10,.10,torso(g,.3,g.hp+.2),c,nu=72,nv=16,off=.022,fold=.03,fr=9,flare=.08,hem=.25,tear=(.1,1.05)); ir=(.13,.13,.155)
    def wrap(y0,y1,tu,x0,off=.03):
        pts=[]
        for t in np.linspace(0,1,int(14*tu)): a_=x0+t*tu*2*np.pi; y=y0+(y1-y0)*t; d=V(np.sin(a_),0,np.cos(a_)); m=(np.abs(h.dp[:,1]-y)<.03)&(g.w(*AR)<.4); pts.append(V(0,y,0)+d*(float((h.dp[m]@d).max())+off))
        g.links(pts,.032,ir)
    wrap(g.sh-.02,g.hp+.12,1.5,.5); wrap(g.sh-.10,g.hp+.0,1.5,3.6,.036)
    for s,b in((1,'.l'),(-1,'.r')): # grilhões com pontas soltas
        K=V(*g.B['hand'+b][1]); 
        for r_ in(.040,.047,.047,.040): pass
        th=np.linspace(0,2*np.pi,13); P=np.stack([np.stack([K[0]+np.cos(th)*r_,np.full(13,K[1]+.045+y_),K[2]+np.sin(th)*r_],1) for r_,y_ in((.046,-.03),(.056,-.028),(.056,.028),(.046,.03))],1); q=grid(P,np.tile(np.array([*ir,1.]),(13,4,1)),np.zeros((13,4,2)),False,'fore'+b); q.n=-q.n if (q.n*(q.p-K)*V(1,0,1)).sum()<0 else q.n; g.add(q); g.links([K+V(s*.05,.03,0),K+V(s*.09,-.20,.02),K+V(s*.07,-.50,-.02),K+V(s*.10,-.85,.03)],.027,ir,'fore'+b)
    c0=V(0,g.ey-.015,V(*g.B['head'][1])[2]+.018); k=h.eye('l')[1]/.0145; bar=lambda pts,r=.0055:g.add(tube(pts,r,r,V(*ir)*1.1,n=22,m=5,bone='head'))
    for y,r_ in((.10,.088),(.03,.120),(-.055,.116),(-.125,.098)): bar([c0+V(np.sin(t)*r_,y,np.cos(t)*r_*1.18)*k for t in np.linspace(0,2*np.pi,17)],.0065)
    for i in range(8): t=2*np.pi*(i+.5)/8; d=V(np.sin(t),0,np.cos(t)*1.18); bar([c0+(d*r_+V(0,y,0))*k for y,r_ in((.145,.01),(.10,.088),(.03,.120),(-.055,.116),(-.125,.098))])
    g.ring('sk','hips',[a],g.hp,.12,8,2); g.save(False)

def necromante():
    """Padre sem nome: batina negra, estola manchada, barba rala; reza pelos mortos errados."""
    g=Ghost('necromante',{**mk('male',1.,'min','min'),**gaunt(1.3),**face(.9)},2.40,jaw=8); h=g.h; c=(.060,.066,.080); g.skin((.46,.47,.46),both(bare(g.nk-.01),fore),eye=(.35,1.,.75),esz=.005)
    low=g.w('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r'); g.shell(lambda fc,h:(fc[:,1]>g.hp+.05)&(fc[:,1]<g.nk+.035)&(h.fw('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')<.1)&(h.fw('head','jaw')<.5),.014,c,.004); a=g.drape(g.sh-.18,.02,torso(g,.5,g.sh-.1),c,nu=84,nv=22,off=.020,fold=.034,fr=12,flare=.16,hem=.10,dark=.4); g.sleeve(c,r0=.066,r1=.13,drop=.22,tear=(.0,.9))
    nk=V(*g.B['head'][1]); g.add(g.near(tube([V(np.sin(t)*.060,g.nk+.030+.008*np.cos(t),nk[2]-.012+np.cos(t)*.066) for t in np.linspace(0,2*np.pi,15)],.014,.014,(.62,.62,.60),n=28,m=6))) # colarinho
    wh=(.50,.49,.44)
    for s in(1,-1): # estola que desce pela frente, com cruzes
        pts=[]
        for y in np.linspace(g.sh+.05,.55,10): p,n=h.near(V(s*(.085+.01*np.sin(y*5)),max(y,g.hp),.3)); z=max(p[2]+.030,.0) if y>g.hp else float(pts[-1][2])+.012; pts.append(V(s*.080,y,z+.012))
        pts=[V(s*.065,g.sh+.075,-.045)]+pts; q=strip(pts,.046,wh,(1,0,0),n=26,m=4,cup=.08,rng=None,tip=1.,uv0=0); q.uv[:,1]*=.5; q.uv[:,0]=3.5; q.uv2=np.full((len(q.p),2),-2.); g.add(g.near(q)); stl=q
        for y in(g.sh-.13,g.hp-.18):
            i=np.argmin(np.abs(q.p[:,1]-y)); z=q.p[np.abs(q.p[:,1]-y)<.05][:,2].max()+.006
            for w_,t_ in((.010,.045),(.030,.010)):
                P=np.array([[[s*.080-w_,y-t_+(.014 if w_>.02 else 0),z],[s*.080-w_,y+t_+(.014 if w_>.02 else 0),z]],[[s*.080+w_,y-t_+(.014 if w_>.02 else 0),z],[s*.080+w_,y+t_+(.014 if w_>.02 else 0),z]]]); k=grid(P,np.tile(np.array([.22,.03,.03,1.]),(2,2,1)),np.zeros((2,2,2)),False); k.n[:]=V(0,0,1); g.add(g.near(k))
        g.sto=getattr(g,'sto',[])+[q]
    g.hair(60,(.16,.34),(.60,.60,.58),lines=(.4,.4,.06,.02,-.02,-.05),w=(.008,.016),spread=.06)
    ch=h.j('jaw','tail') # barba
    for i in range(34): x=g.rng.uniform(-.045,.045); p,n=h.near(V(x,ch[1]+.004+abs(x)*.55,ch[2]+.02)); l=g.rng.uniform(.14,.30)*(1-abs(x)*7); q=card([p,p+V(x*.1,-.3*l,.018),p+V(x*.15,-.65*l,.012),p+V(x*.1,-l,-.01)],g.rng.uniform(.007,.013),V(.58,.58,.56)*g.rng.uniform(.5,1.1),[V(0,0,1)]*2,g.rng,n=7,bone='jaw',tip=.3); q.uv2=np.full((len(q.p),2),-1.); g.add(q)
    g.ring('sk','hips',[a]+g.sto,g.hp+.02,.06,8,2); g.save(False)

def imitador():
    """Eco do caçador: o seu casaco, a sua postura, e um rosto que não deu certo."""
    g=Ghost('imitador',{**mk('male',.4,'average','average'),**gaunt(1.),**face(1.45,.2)},1.92,jaw=12); h=g.h; c=(.17,.18,.22); g.skin((.44,.45,.50),both(bare(g.nk-.07),fore),socket=(.003,.002,.005))
    nf=lambda fc,h:h.fw('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')<.1; g.shell(lambda fc,h:(fc[:,1]>g.hp-.1)&(fc[:,1]<g.nk+.01)&nf(fc,h)&(h.fw('head','jaw')<.5),.012,(.10,.10,.13),.004); g.shell(lambda fc,h:(fc[:,1]<g.hp+.02)&(fc[:,1]>.12)&(h.fw(*AR)<.2),.016,(.085,.09,.12),.006,lambda p:np.clip(1-p[:,1]*2,0,1))
    a=g.drape(g.sh+.055,.42,(g.w('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r','head','jaw')<.2)&(h.dp[:,1]<g.sh+.06)&(g.w('arm.l','arm.r')<.75),c,nu=66,nv=18,off=.022,fold=.022,fr=8,flare=.13,gap=.40,hem=.10,tear=(.0,.95),hang=.97); g.sleeve(c,r0=.066,r1=.060,drop=.0,t1=.90,tear=(.0,.45),fold=.008)
    nk=V(*g.B['head'][1]); P=np.zeros((22,4,3)) # gola alta
    for i in range(22):
        t=.5+(2*np.pi-1.)*i/21
        for j in range(4): k=j/3; r_=.088+.040*k; P[i,j]=V(np.sin(t)*r_,g.nk-.005+.085*k+.01*np.cos(t),nk[2]-.01+np.cos(t)*r_*1.1)
    q=grid(P,np.tile(np.array([*c,0.]),(22,4,1)),np.full((22,4,2),.1),False,'upper'); q.uv[:,0]=3.5; q.uv2=np.full((len(q.p),2),-2.); q.n=-q.n if (q.n*(q.p-nk)*V(1,0,1)).sum()<0 else q.n; g.add(q)
    g.hair(80,(.03,.09),(.10,.10,.13),w=(.010,.018),spread=.02,nn=8); F=V(*g.B['fore.l'][1])*.45+V(*g.B['hand.l'][1])*.55; g.ball(F+V(.045,0,.03),.018,(.85,.30,1.),'fore.l',LIT,8); g.ring('sk','hips',[a],g.hp+.02,.40,8,2); g.save(True)

def rastejante():
    """Quebrada: a moça que caiu da escada. Anda de quatro, cabelo negro cobrindo o rosto."""
    def P(h,P):
        P['root']=about((1,0,0),72); P['spine03']=about((1,0,0),10); P['spine01']=about((1,0,0),-6)
        for b,d in(('neck01',-22),('neck02',-26),('head',-34)): P[b]=about((1,0,0),d)
        for q,x in(('.L',1),('.R',-1)):
            P['upperarm01'+q]=((x*.80,.28,.34),'lowerarm01'+q); P['lowerarm01'+q]=((x*.10,-.97,.22),'wrist'+q); P['wrist'+q]=((x*.35,-.42,.84),'finger3-1'+q)
            P['upperleg01'+q]=((x*.66,.42,.30),'lowerleg01'+q); P['lowerleg01'+q]=((x*.16,-.95,-.34),'foot'+q); P['foot'+q]=((x*.3,-.55,.75),'toe1-1'+q)
    g=Ghost('rastejante',{**mk('female',.15,'min','min'),**gaunt(1.1),**face(1.1),'neck/neck-scale-vert-incr':.9},1.86,jaw=12,pose=P); h=g.h; lo=h.v[isb(h)].min(0); hi=h.v[isb(h)].max(0); d0=V(0,lo[1],(lo[2]+hi[2])/2-.15); h.v-=d0; h.dense(); J=h.j; mid=lambda b:V(0,*J(b)[1:])
    for a,q in(('.l','.L'),('.r','.R')): # braços e pernas são quatro patas
        for o,n in(('arm','leg1'),('fore','shin1'),('hand','foot1'),('leg','leg3'),('shin','shin3'),('foot','foot3')): h.W[n+a]=h.W.pop(o+a)
        h.W['foot1'+a]=h.W['foot1'+a]+h.W.pop('fing'+a)
    h.W['chest']=h.W['chest']+h.W.pop('upper'); hz=mid('spine05'); g.ey=h.eye('l')[0][1]
    B=g.B={'root':(None,(0,0,0),(0,.3,0)),'hips':('root',hz,mid('spine03')),'chest':('hips',mid('spine03'),mid('neck01')),'head':('chest',mid('neck02'),J('head','tail')),'jaw':('head',J('jaw'),J('jaw','tail'))}
    for a,q in(('.l','.L'),('.r','.R')): B['leg1'+a]=('chest',J('upperarm01'+q),J('lowerarm01'+q)); B['shin1'+a]=('leg1'+a,J('lowerarm01'+q),J('wrist'+q)); B['foot1'+a]=('shin1'+a,J('wrist'+q),J('finger3-1'+q)); B['leg3'+a]=('hips',J('upperleg01'+q),J('lowerleg01'+q)); B['shin3'+a]=('leg3'+a,J('lowerleg01'+q),J('foot'+q)); B['foot3'+a]=('shin3'+a,J('foot'+q),J('foot'+q,'tail'))
    g.nk=-9; print('rosto z',round(float(h.eye('l')[0][2]),2)); c=(.46,.47,.48); g.skin((.44,.45,.46),None,cut=.45); tr=lambda fc,h:(h.fw('chest','hips')>.45)|(h.fw('leg3.l','leg3.r')>.5); g.shell(tr,.014,c,.008,lambda p:np.clip(.15+.5*sstep(.25,.45,np.abs(p[:,0])),0,1))
    for i in range(34): # a camisola pende do ventre e dos lados
        t=g.rng.uniform(0,1); s=g.rng.choice([-1,1]); z=g.B['hips'][1][2]-.12+t*(g.B['chest'][2][2]-g.B['hips'][1][2]+.10); p,n=h.near(V(s*g.rng.uniform(.05,.16),hz[1]-.12,z)); g.rag(p-V(0,0,0)+n*.012,g.rng.uniform(.25,.55),g.rng.uniform(.05,.10),c,(s*.12,0,-.12),side=(.3,0,1))
    dp=h.dp; hw=g.w('head')>.6; ht=V(*g.B['head'][1]); ctr=dp[hw].mean(0); fwd=unit((h.eye('l')[0]+h.eye('r')[0])/2-ctr); upv=unit(V(0,1,0)-fwd*fwd[1]); d=unit_rows(dp-ctr); cand=dp[hw&(((d@fwd)<.55)|((d@upv)>.42))&((d@upv)>-.45)]
    for i in range(210): # cai do alto do crânio até o chão, metade sobre o rosto
        p,m=h.near(cand[g.rng.integers(len(cand))]); pos=p; pts=[p+m*.003]; ns=[m]; cf=g.rng.random()<.55; sd=np.sign(p[0]+g.rng.normal(0,.02)) or 1
        for _ in range(12):
            a=(fwd*(1.1 if cf else .1)+V(sd*(.25 if cf else .9),-.9,0)); pos=pos+unit(a-m*(a@m)+1e-4)*.026; b,m=h.near(pos); pos=b; pts.append(b+m*.012); ns.append(m)
            if m[1]<.05 and ((b-ctr)@fwd>.045 or not cf): break
        q=pts[-1]; o=unit(V(q[0]-ctr[0],0,q[2]-ctr[2])); l=min(g.rng.uniform(.45,.95),q[1]-.02)
        for f in(.25,.5,.75,1.): pts.append(q+o*(.035*f)+V(.03*np.sin(i+f*6)*f**.5,-l*f,.012*np.cos(i+f*5))); ns.append(o)
        ks=np.linspace(0,len(ns)-1,11).round().astype(int); k=card(pts,g.rng.uniform(.012,.024),V(.050,.048,.060)*g.rng.uniform(.5,1.5),[ns[j] for j in ks],g.rng,n=11,bone='head',tip=.5); k.uv2=np.full((len(k.p),2),-1.); k.hair=True; g.add(k)
    g.scalp(V(.06,.058,.07),lambda p:np.maximum(1-sstep(.5,.66,unit_rows(p-ctr)@fwd),sstep(.34,.44,unit_rows(p-ctr)@upv)))
    hp=[q for q in g.parts if getattr(q,'hair',0)]; g.ring('vl','head',hp,ctr[1]-.02,.05,6,2,1.,float(ctr[2])); g.save(True)
def isb(h): return np.unique(h.F[h.G=='body'])
def unit_rows(a): return a/(np.linalg.norm(a,axis=1,keepdims=True)+1e-9)

def devorador():
    """Faminto: morreu com fome trancado na despensa. A boca não para de abrir."""
    T={**mk('male',.6,'min','max'),**face(2.0,1.),'stomach/stomach-pregnant-incr':.9,'mouth/mouth-scale-horiz-incr':1.}
    for q in 'lr': T.update({f'eyes/{q}-eye-scale-incr':.3,f'eyes/{q}-eye-push1-in':.8,f'cheek/{q}-cheek-inner-decr':1.,f'armslegs/{q}-hand-fingers-length-incr':1.})
    g=Ghost('devorador',T,2.30,jaw=30); h=g.h; c=(.36,.38,.44)
    # a mandíbula desce e a boca vira um poço
    jw=h.W['jaw']; m=h.v; jy=float(h.j('jaw')[1]); m[:,1]-=.155*jw**.8; m[:,2]-=.012*jw; h.dense(); g.skin((.40,.43,.49),both(bare(g.sh-.06),fore),cut=.5,bruise=(.22,.24,.34));
    low=('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r'); g.shell(lambda fc,h:(fc[:,1]>g.hp-.05)&(fc[:,1]<g.sh+.035)&(h.fw(*low)<.1)&(h.fw('head','jaw')<.5),.018,c,.008,lambda p:np.clip(.2+.6*sstep(g.sh-.02,g.sh+.03,p[:,1]),0,1)); a=g.drape(g.sh-.22,.08,torso(g,.5,g.sh-.1),c,nu=84,nv=20,off=.022,fold=.034,fr=11,flare=.08,hem=.16,dark=.45); g.sleeve(c,r0=.095,r1=.14,drop=.16,tear=(.05,1.05),fold=.02,t1=.85)
    q=a; x,y,z=q.p.T; st=np.exp(-(x/.11)**2-((y-g.sh+.35)/.28)**2)*(z>0)*(.6+.4*np.sin(x*50+y*31)); q.c[:,:3]=q.c[:,:3]*(1-.75*st[:,None])+V(.05,.05,.09)*.75*st[:,None]
    g.hair(46,(.06,.24),(.16,.17,.21),w=(.006,.012),spread=.03,nn=8); g.ring('sk','hips',[a],g.hp+.02,.10,8,2); g.save(False)

def infernal():
    """Queimada viva: o incêndio da ala leste. Carvão com brasa nas rachaduras e fumaça no lugar do cabelo."""
    g=Ghost('infernal',{**mk('female',.6,'average','min'),**gaunt(1.4),**face(1.5)},2.22,jaw=16); h=g.h; g.skin((.075,.062,.060),None,cut=.5,socket=(.9,.22,.03),bruise=(.3,.2,.16),eye=(1.,.55,.15),esz=.0085)
    c=(.060,.048,.046); g.shell(lambda fc,h:(fc[:,1]>g.hp-.05)&(fc[:,1]<g.sh-.02)&(h.fw(*AR)<.25),.014,c,.008,lambda p:np.clip(.45+.35*np.sin(p[:,0]*19+p[:,1]*13)+.25*sstep(g.hp+.3,g.sh,p[:,1]),0,1)); a=g.drape(g.hp+.12,.25,torso(g,.3,g.hp+.2),c,nu=80,nv=18,off=.022,fold=.040,fr=11,flare=.16,hem=.35,tear=(.15,1.15))
    for i in range(14): t=g.rng.uniform(0,6.28); d=V(np.sin(t),0,np.cos(t)); g.rag(d*V(.16,0,.13)+V(0,g.rng.uniform(g.hp,g.hp+.3),0),g.rng.uniform(.3,.7),g.rng.uniform(.03,.06),c,d*.4,side=(np.cos(t),0,-np.sin(t)))
    g.hair(40,(.05,.20),(.05,.04,.04),w=(.005,.010),spread=.03,nn=8); g.ring('sk','hips',[a],g.hp+.02,.22,8,2); g.save(True)

def mae():
    """Mãe da Cripta: santa esquecida, véu negro, quatro braços e um resplendor de costelas e velas. Chora piche."""
    T={**mk('female',.55,'min','min'),**gaunt(1.25),**face(1.25,1.),'neck/neck-scale-vert-incr':.9}; c=(.085,.060,.070); vc=(.060,.045,.055); sk=(.36,.335,.325); low=('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r')
    g=Ghost('mae',T,3.05,jaw=14); h=g.h; g.skin(sk,both(bare(g.sh-.10),fore),eye=(1.,.62,.25),esz=.0075,bruise=(.16,.10,.12)); ey,er=h.eye('l'); u=er/.0145
    for q in g.parts: # lágrimas de piche
        if len(q.p)>600 and q.p[:,1].max()>g.nk:
            x,y,z=q.p.T; k=np.exp(-((np.abs(x)-ey[0]-.003*u*np.sin(y*70))/(.0075*u))**2)*sstep(ey[1]+.004*u,ey[1]-.02*u,y)*sstep(ey[1]-.20*u,ey[1]-.10*u,y)*sstep(0,.3,q.n[:,2])*(z>ey[2]-.07*u); q.c[:,:3]=q.c[:,:3]*(1-k[:,None])+V(.008,.004,.006)*k[:,None]
    # segundo par de braços, mais baixo, em prece
    def P(h,P):
        for q,x in(('.L',1),('.R',-1)): P['upperarm01'+q]=((x*.52,-.80,.22),'lowerarm01'+q); P['lowerarm01'+q]=((-x*.62,.42,.66),'wrist'+q); P['wrist'+q]=((-x*.10,.96,.20),'finger3-1'+q)
    b=Ghost('mae',T,3.05,pose=P,seed=4); h2=b.h; d=V(0,-.26,.0); nm={'arm':'arm2','fore':'fore2','hand':'hand2'}
    for a in('.l','.r'):
        m=(h2.G=='body')&(h2.fw('arm'+a,'fore'+a,'hand'+a,'fing'+a)>.45); q=h2.part(m,sk); q.uv2=q.raw; q.W={nm[k]+a:(q.W[k+a]+(q.W['fing'+a] if k=='hand' else 0)) for k in nm}; t=sum(q.W.values())+1e-6; q.W={k:x/t for k,x in q.W.items()}; q.p=(q.p+d).astype(np.float32); g.add(q)
        for k,v in nm.items(): _,A,Z=b.B[k+a]; g.B[v+a]=({'arm':'upper','fore':'arm2'+a,'hand':'fore2'+a}[k],V(*A)+d,V(*Z)+d)
        S,E,K=(V(*g.B[v+a][1]) for v in nm.values()); cu=spline([S,E,K],40); nu,nv=18,12; th=np.linspace(0,2*np.pi,nu,endpoint=False); Q=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)) # manga do segundo par
        for j in range(nv):
            k=j/(nv-1); i=min(38,int(k*30)); ax=unit(cu[i+1]-cu[i]); n1=unit(np.cross(ax,V(0,0,1))); n2=np.cross(ax,n1); f=np.sin(th*5+k*3)*.6+np.sin(th*3-k*4)*.4; r=.075+.075*k**1.5+.014*f; Q[:,j]=cu[i]+np.outer(np.cos(th)*r,n1)+np.outer(np.sin(th)*r,n2)-V(0,1,0)*(.20*k*k*(.5+.5*np.cos(th)))[:,None]; C[:,j]=np.c_[np.outer(.62+.38*(f*.5+.5),c),np.zeros(nu)]; U[:,j]=np.c_[th/(2*np.pi)*6,np.full(nu,.05+.9*k)]
        q=grid(Q,C,U,True); o=q.p-cu[np.argmin(np.linalg.norm(q.p[:,None]-cu[None],axis=2),1)]
        if (q.n*o).sum()<0: q.n=-q.n; q.t=q.t[:,::-1]
        v=np.tile(np.linspace(0,1,nv),nu); w=sstep(.45,.75,v); q.W={'arm2'+a:1-w,'fore2'+a:w}; q.uv2=np.full((len(q.p),2),-2.); g.add(q)
    g.shell(lambda fc,h:(fc[:,1]>g.hp+.05)&(fc[:,1]<g.sh+.03)&(h.fw(*low)<.1),.018,c,.007); a=g.drape(g.sh-.24,-.10,torso(g,.5,g.sh-.1),c,nu=96,nv=26,off=.022,fold=.05,fr=14,flare=.44,hem=.20,tear=(.0,1.1)); g.sleeve(c,r0=.085,r1=.19,drop=.46,tear=(.05,1.05),fold=.02)
    # véu: cai da cabeça, aberto no rosto
    top=h.dp[:,1].max(); cz=V(*g.B['head'][1])[2]; ve=g.drape(top+.02,g.hp-.35,(g.w(*low)<.3)&(h.dp[:,1]>g.hp-.3),vc,nu=84,nv=30,off=.022,fold=.028,fr=12,flare=.16,gap=.62,tear=(.0,1.05),hem=.14,cz=cz,hang=.97,sm=1.2); y=ve.p[:,1]; e=np.clip((top+.02-y)/.16,0,1); s_=np.sqrt(np.clip(1-(1-e)**2,0,1)); ve.p[:,0]*=s_; ve.p[:,2]=(ve.p[:,2]-cz)*s_+cz
    hc=V(0,g.ey+.03,cz-.10); bone=(.50,.46,.38)
    for i in range(17): # resplendor: costelas em leque
        t=(i-8)/8*1.95; L=(.62 if i%2==0 else .46)*(1-.18*abs(t)/1.95); D=V(np.sin(t),np.cos(t),0); g.add(tube([hc+D*.17,hc+D*(.17+L*.35)+V(0,0,-.07),hc+D*(.17+L*.75)+V(0,0,-.05),hc+D*(.17+L)+V(0,0,.05)],.021,.005,bone,n=16,m=6,bone='head'))
        if i%2==0: e=hc+D*(.17+L*.62)+V(0,0,-.03); g.add(tube([e,e+V(0,.05,0),e+V(0,.11,0)],.015,.013,(.62,.58,.46),n=6,m=6,bone='head')); g.ball(e+V(0,.135,0),.014,(1.,.55,.18),'head',LIT,6)
    for r_ in(.24,.43): g.add(tube([hc+V(np.sin(t),np.cos(t),0)*r_+V(0,0,-.05) for t in np.linspace(-2.0,2.0,21)],.011,.011,(.30,.22,.11),n=44,m=6,bone='head'))
    hd=[q for q in(a,)]; g.hair(70,(.5,1.0),(.05,.04,.045),curtain=.35,w=(.008,.016),spread=.08); g.ring('sk','hips',hd,g.hp+.02,.02,8,2); g.save(False)

def sineiro():
    """O Sineiro: enforcado na corda do próprio sino. Batina rasgada, cordas enroladas no corpo, pescoço quebrado."""
    def P(h,P): P['neck02']=about((0,0,1),14); P['head']=about((0,0,1),16)
    g=Ghost('sineiro',{**mk('male',.75,'average','min'),**gaunt(1.35),**face(1.2,1.),'neck/neck-scale-vert-incr':1.2},2.85,jaw=13,pose=P); h=g.h; c=(.10,.105,.125); rc=(.34,.28,.19); low=('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r'); g.skin((.33,.35,.37),both(bare(g.sh-.03),fore),eye=(.55,.85,1.),esz=.007,bruise=(.20,.16,.24))
    g.shell(lambda fc,h:(fc[:,1]>g.hp+.05)&(fc[:,1]<g.sh+.03)&(h.fw(*low)<.1),.018,c,.007); a=g.drape(g.sh-.22,-.05,torso(g,.5,g.sh-.1),c,nu=90,nv=24,off=.022,fold=.045,fr=12,flare=.24,hem=.26,tear=(.0,1.15)); b=g.drape(g.sh+.06,g.hp+.25,(g.w(*low)<.2)&(h.dp[:,1]<g.sh+.05),V(*c)*.7,nu=72,nv=12,off=.03,fold=.03,fr=9,flare=.10,tear=(.05,1.1),hem=.2,neck=.42); g.sleeve(c,r0=.08,r1=.15,drop=.30,tear=(.05,1.05),fold=.018)
    nk=V(*g.B['head'][1]); R=.072
    for k in range(4): g.add(g.near(tube([nk+V(np.sin(t)*R*1.05,-.02+.024*k-.018*np.cos(t),np.cos(t)*R*1.15+.004) for t in np.linspace(0,2*np.pi,13)],.014,.014,rc,n=26,m=6)))
    g.ball(nk+V(R*.9,.03,-.06),.034,rc,'upper'); X=a.p
    for k in range(4): # cordas no tronco
        y0=g.sh-.16-.17*k; pts=[]
        for t in np.linspace(0,2*np.pi,15): d=V(np.sin(t),0,np.cos(t)); y=y0+.07*np.sin(t+k*1.7); m=(np.abs(h.dp[:,1]-y)<.05)&(g.w(*low)<.2)&(g.w('arm.l','arm.r')<.5); pts.append(V(0,y,0)+d*(float((h.dp[m]@d).max())+.050))
        g.add(g.near(tube(pts,.017,.017,rc,n=34,m=6)))
    for q in('.l','.r'): # pulsos amarrados, pontas soltas
        K=V(*g.B['hand'+q][1])
        for k in range(3): g.add(tube([K+V(np.sin(t)*.046,.03+.028*k,np.cos(t)*.046) for t in np.linspace(0,2*np.pi,11)],.013,.013,rc,n=18,m=5,bone='fore'+q))
        g.add(tube([K+V(.03,.04,.03),K+V(.05,-.25,.03),K+V(.03,-.55,-.02),K+V(.05,-.8,.0)],.013,.009,rc,n=18,m=5,bone='fore'+q))
    for i in range(12): t=g.rng.uniform(0,6.28); d=V(np.sin(t),0,np.cos(t)); g.rag(d*V(.24,0,.17)+V(0,g.rng.uniform(g.hp-.1,g.sh-.2),0),g.rng.uniform(.5,1.0),g.rng.uniform(.03,.07),c,d*.35,side=(np.cos(t),0,-np.sin(t)))
    g.hair(70,(.12,.42),(.16,.16,.17),w=(.007,.014),spread=.05); g.ring('sk','hips',[a],g.hp+.02,.02,8,2); g.save(False)

def blood(g,parts,n,seed,y0,y1,rmax=.10,front=True):
    """Respingos e escorridos de sangue seco na roupa."""
    r=np.random.default_rng(seed); sp=[(r.uniform(-.24,.24),r.uniform(y0,y1),r.uniform(.25,1.)*rmax) for _ in range(n)]
    for q in parts:
        x,y,z=q.p.T; k=np.zeros(len(x))
        for a,b,c in sp:
            an=np.arctan2(y-b,x-a); k=np.maximum(k,sstep(1.15,.65,np.hypot(x-a,y-b)/c*(1+.22*np.sin(an*5+a*40)+.12*np.sin(an*11)))); k=np.maximum(k,sstep(1.,.3,np.abs(x-a-.008*np.sin(y*40))/(c*.20))*sstep(b-c*4.5,b-c*2.,y)*sstep(b+.01,b-.02,y)*.9)
        k=(k*(z>0 if front else 1))[:,None]*.88; q.c[:,:3]=q.c[:,:3]*(1-k)+V(.115,.010,.012)*k
def stiff(q):
    """Avental: acompanha só o tronco, nunca os braços."""
    for k in [k for k in q.W if k.split('.')[0] in('arm','fore','hand','fing')]: q.W['upper']=q.W.get('upper',0)+q.W.pop(k)
def ringtube(g,y,off,r,col,x0=0.,lim=.4):
    """Tira que dá a volta no tronco, rente à roupa."""
    h=g.h; pts=[]
    for t in np.linspace(0,2*np.pi,17): d=V(np.sin(t),0,np.cos(t)); m=(np.abs(h.dp[:,1]-y)<.04)&(g.w(*AR)<lim); pts.append(V(0,y,0)+d*(float((h.dp[m]@d).max())+off))
    return g.add(g.near(tube(pts,r,r,col,n=36,m=6)))
def disc(c,ax,r,col,bone,uv=-1.,n=16,dome=.25):
    a=unit(np.cross(ax,V(0,1,0))); b=np.cross(a,ax); P=np.zeros((n+1,4,3)); th=np.linspace(0,2*np.pi,n+1)
    for j,k in enumerate((1.,.7,.35,.01)): P[:,j]=c+np.outer(np.cos(th)*r*k,a)+np.outer(np.sin(th)*r*k,b)+ax*dome*r*(1-k*k)
    q=grid(P,np.tile(np.array([*col,1.]),(n+1,4,1)),np.zeros((n+1,4,2)),False,bone); q.uv2=np.full((len(q.p),2),uv)
    if (q.n@ax).sum()<0: q.n=-q.n; q.t=q.t[:,::-1]
    return q

def mask(g,col,y0,y1,off=.012,half=1.25,nu=26,nv=12):
    """Máscara de pano sobre nariz e boca, pregueada."""
    h=g.h; ey,er=h.eye('l'); u=er/.0145; hd=h.dp[g.w('head','jaw')>.5]; cz=V(*g.B['head'][1])[2]+.02; P=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); th=np.linspace(-half,half,nu)
    for j in range(nv):
        k=j/(nv-1); y=ey[1]+(y0+(y1-y0)*k)*u; X=hd[np.abs(hd[:,1]-y)<.012*u]
        for i,t in enumerate(th): d=V(np.sin(t),0,np.cos(t)); r=float(((X-V(0,0,cz))@d).max())+off*u; r+=.004*u*np.sin(k*np.pi*6)*np.cos(t)**2; P[i,j]=V(0,y,cz)+d*r; C[i,j]=[*(V(*col)*(.72+.28*np.cos(k*np.pi*6))),1.]
    q=grid(P,C,np.zeros((nu,nv,2)),False,'head'); q.uv2=np.full((len(q.p),2),-1.); ax=q.p-V(0,0,cz)
    if (q.n*ax*V(1,0,1)).sum()<0: q.n=-q.n; q.t=q.t[:,::-1]
    return g.add(q)

def cirurgiao():
    """O Cirurgião: avental de borracha ensanguentado, máscara, touca e o espelho aceso na testa. Uma faca de amputação e dedos de bisturi."""
    g=Ghost('cirurgiao',{**mk('male',.7,'average','min'),**gaunt(1.45),**face(.3,.9),'neck/neck-scale-vert-incr':.9},2.90,jaw=3); h=g.h; c=(.23,.30,.29); rb=(.50,.47,.39); low=('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r'); ey,er=h.eye('l'); u=er/.0145
    g.skin((.42,.42,.41),both(bare(g.nk-.02),fore),eye=(1.,.93,.72),esz=.0065,bruise=(.26,.16,.19))
    g.shell(lambda fc,h:(fc[:,1]>g.hp+.02)&(fc[:,1]<g.nk+.03)&(h.fw(*low)<.1)&(h.fw('head','jaw')<.5),.016,c,.006); a=g.drape(g.sh-.24,.03,torso(g,.5,g.sh-.1),c,nu=88,nv=22,off=.020,fold=.034,fr=12,flare=.14,hem=.16,tear=(.0,1.05)); g.sleeve(c,r0=.078,r1=.105,drop=.08,t1=.86,tear=(.0,.8),fold=.014)
    b=g.drape(g.sh+.0,.30,torso(g,.5,g.sh+.02),rb,nu=60,nv=24,off=.046,fold=.014,fr=6,flare=.12,hem=.08,tear=(.0,.42),gap=1.92,turn=np.pi,dark=.55,hang=.985); stiff(b); ringtube(g,g.hp+.16,.052,.012,(.20,.19,.17))
    for s in(1,-1): p=V(s*.085,g.sh+.0,0); q=h.near(V(s*.09,g.sh-.03,.3))[0]; n=V(*g.B['head'][1]); g.add(g.near(tube([q+V(0,-.03,.05),q+V(-s*.01,.05,.045),V(s*.085,g.nk+.045,n[2]),V(s*.05,g.nk+.05,n[2]-.075),V(0,g.nk+.045,n[2]-.09)],.010,.010,(.20,.19,.17),n=20,m=5)))
    blood(g,[b],26,5,.45,g.sh-.05,.095); blood(g,[a],10,6,.2,g.hp,.08); mask(g,(.34,.40,.38),-.018,-.128); blood(g,g.parts[-1:],3,9,ey[1]-.11*u,ey[1]-.04*u,.022)
    for k in(-.022,-.118): # tiras da máscara
        g.add(tube([V(np.sin(t)*.082*u,ey[1]+(k+.012*abs(t)*(1 if k<-.05 else .3))*u,V(*g.B['head'][1])[2]+.02+np.cos(t)*.094*u) for t in np.linspace(1.2,2*np.pi-1.2,13)],.003*u,.003*u,(.30,.34,.32),n=20,m=4,bone='head'))
    top=h.dp[g.w('head')>.5][:,1].max(); cz=V(*g.B['head'][1])[2]; X=h.dp[(g.w('head')>.5)]; nu,nv=40,12; P=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)) # touca
    for i,t in enumerate(np.linspace(0,2*np.pi,nu,endpoint=False)):
        d=V(np.sin(t),0,np.cos(t)); lo=ey[1]+(.036 if np.cos(t)>0 else .036+.05*np.cos(t))*u
        for j in range(nv): k=j/(nv-1); y=lo+(top+.022-lo)*np.sin(k*np.pi/2); m=np.abs(X[:,1]-min(y,top-.02))<.015; r=max(.002,float(((X[m]-V(0,0,cz+.015))@d).max())+.014)*np.sqrt(max(0,1-max(0,(k-.45)/.55)**2.2)); P[i,j]=V(0,y+.006*np.sin(t*7)*k*(1-k)*4,cz+.015)+d*r; C[i,j]=[*(V(*c)*(.75+.25*np.sin(t*14+k*3))),1.]
    q=grid(P,C,np.zeros((nu,nv,2)),True,'head'); q.uv2=np.full((len(q.p),2),-1.); q.n,q.t=(-q.n,q.t[:,::-1]) if (q.n*(q.p-V(0,ey[1],cz))).sum()<0 else (q.n,q.t); g.add(q)
    st=(.34,.35,.38); g.add(tube([V(np.sin(t)*.088*u,ey[1]+.058*u+.006*np.cos(t),cz+.018+np.cos(t)*.108*u) for t in np.linspace(0,2*np.pi,19)],.0055*u,.0055*u,(.07,.06,.055),n=34,m=5,bone='head'))
    F=V(.0,ey[1]+.075*u,cz+.018+.120*u); ax=unit(V(0,-.12,1)); g.add(disc(F,ax,.040*u,st,'head',-1.,20,-.35)); g.add(disc(F+ax*.004,ax,.030*u,(1.,.93,.70),'head',LIT,18,-.30)) # espelho frontal
    H=V(*g.B['hand.r'][1])+V(0,-.085,.030); g.add(tube([H+V(0,.11,-.01),H+V(0,.03,0),H+V(0,-.08,.01)],.017,.021,(.10,.065,.04),n=12,m=8,bone='hand.r')) # faca de amputação
    n=20; P=np.zeros((5,n,3)); C=np.zeros((5,n,4))
    for j in range(n):
        k=j/(n-1); ce=H+V(0,-.08-.66*k,.012+.10*k*k); w=.036*(1-.15*k)*(1 if k<.8 else np.sqrt(max(0,1-((k-.8)/.2)**2)))+.001
        for i,(v,o) in enumerate(((0,0),(.25,.0055),(1,0),(.25,-.0055),(0,0))): P[i,j]=ce+V(o,0,(v*2-.6)*w); bl=sstep(.25,.95,k+.18*np.sin(j*1.7)); C[i,j]=[*(V(.46,.47,.50)*(.55+.7*v)*(1-.7*bl)+V(.12,.008,.01)*.7*bl),1]
    q=grid(P,C,np.zeros((5,n,2)),False,'hand.r'); q.uv2=np.full((len(q.p),2),-1.); g.add(q)
    for f,x in zip('2345',(-.5,-.17,.17,.5)): # bisturis no lugar das pontas dos dedos
        T=V(*h.j(f'finger{f}-3.L','tail')); D=unit(T-V(*h.j(f'finger{f}-2.L'))); D=unit(D+V(0,-.9,0)); sd=V(1,0,0); P=np.zeros((5,8,3)); C=np.zeros((5,8,4))
        for j in range(8):
            k=j/7; ce=T-D*.03+D*.24*k; w=.0095*(1-k**3)+.0006
            for i,(v,o) in enumerate(((-1,0),(0,.0028),(1,0),(0,-.0028),(-1,0))): P[i,j]=ce+V(0,0,1)*w*v+sd*o; C[i,j]=[*(V(.50,.52,.56)*(.7+.4*abs(v))*(1-.55*(k>.55))+V(.10,.006,.008)*(k>.55)),1]
        q=grid(P,C,np.zeros((5,8,2)),False,'fing.l'); q.uv2=np.full((len(q.p),2),-1.); g.add(q); g.add(tube([T-D*.05,T-D*.02,T+D*.012],.0105,.009,(.25,.25,.27),n=6,m=6,bone='fing.l'))
    for i in range(7): t=g.rng.uniform(1.8,4.4); d=V(np.sin(t),0,np.cos(t)); g.rag(d*V(.20,0,.15)+V(0,g.rng.uniform(g.hp-.1,g.hp+.3),0),g.rng.uniform(.4,.8),g.rng.uniform(.03,.05),c,d*.25,side=(np.cos(t),0,-np.sin(t)))
    g.ring('sk','hips',[a,b],g.hp+.0,.02,8,2); g.save(False)

def enfermeira():
    """A Enfermeira: uniforme antigo, touca com cruz, ataduras no lugar do rosto. Só anda quando ninguém olha."""
    def P(h,P): P['neck02']=about((0,0,1),-9); P['head']=about((0,0,1),-15)
    g=Ghost('enfermeira',{**mk('female',.35,'min','min'),**gaunt(1.2),**face(1.5,.4),'neck/neck-scale-vert-incr':.8},2.05,jaw=17,pose=P); h=g.h; c=(.36,.38,.37); ap=(.50,.49,.45); low=('fore.l','fore.r','hand.l','hand.r','fing.l','fing.r'); ey,er=h.eye('l'); u=er/.0145; g.skin((.44,.44,.45),both(bare(g.nk-.02),fore,lambda fc,h:fc[:,1]<.62),bruise=(.28,.18,.22))
    g.shell(lambda fc,h:(fc[:,1]>g.hp-.02)&(fc[:,1]<g.nk+.02)&(h.fw(*low)<.1)&(h.fw('head','jaw')<.5),.013,c,.004); a=g.drape(g.hp+.20,.50,torso(g,.3,g.sh-.1),c,nu=84,nv=18,off=.018,fold=.024,fr=14,flare=.12,hem=.07,tear=(.0,.6)); g.sleeve(c,r0=.060,r1=.062,drop=.02,t1=.50,tear=(.0,.35),fold=.012)
    b=g.drape(g.sh-.06,.60,torso(g,.4,g.sh-.05),ap,nu=46,nv=20,off=.034,fold=.012,fr=6,flare=.10,hem=.06,tear=(.0,.35),gap=2.12,turn=np.pi,dark=.5); stiff(b); ringtube(g,g.hp+.15,.036,.016,ap); blood(g,[a,b],22,12,.55,g.sh-.05,.085)
    hd=h.dp[g.w('head','jaw')>.5]; ctr=hd.mean(0); cz=ctr[2] # ataduras: voltas tortas pela cabeça, a boca fica aberta
    for k,(y,tl,w) in enumerate(((.052,.16,.019),(.022,-.20,.020),(-.004,.12,.020),(.036,.30,.018),(-.026,-.10,.016),(.012,.02,.021))):
        nu=40; P=np.zeros((nu+1,3,3)); C=np.zeros((nu+1,3,4))
        for i,t in enumerate(np.linspace(0,2*np.pi,nu+1)):
            d=V(np.sin(t),0,np.cos(t))
            for j in range(3): yy=ey[1]+(y+(j-1)*w+tl*.10*np.sin(t+k))*u; m=np.abs(hd[:,1]-np.clip(yy,hd[:,1].min()+.02,hd[:,1].max()-.01))<.012*u; r=float(((hd[m]-V(0,0,cz))@d).max())+(.006+.0016*k+(.002 if j==1 else 0))*u; P[i,j]=V(0,yy,cz)+d*r; s_=.62+.38*g.rng.random()*.5; C[i,j]=[*(V(.56,.53,.45)*s_),1.]
        q=grid(P,C,np.zeros((nu+1,3,2)),False,'head'); q.uv2=np.full((len(q.p),2),-1.); q.n,q.t=(-q.n,q.t[:,::-1]) if (q.n*(q.p-V(0,0,cz))*V(1,0,1)).sum()<0 else (q.n,q.t); x,yy,z=q.p.T
        for s in(1,-1): e=(np.exp(-((x-s*ey[0])/(.019*u))**2-((yy-ey[1]+.004*u)/(.018*u))**2)*(z>cz))[:,None]; dr=(np.exp(-((x-s*ey[0])/(.007*u))**2)*(yy<ey[1])*(z>cz)*.8)[:,None]; e=np.maximum(e,dr); q.c[:,:3]=q.c[:,:3]*(1-e)+V(.085,.007,.010)*e
        g.add(q)
    top=hd[:,1].max(); W=.088*u; P=np.zeros((13,5,3)); C=np.zeros((13,5,4)) # touca engomada
    for i,t in enumerate(np.linspace(-1.35,1.35,13)):
        for j in range(5): k=j/4; P[i,j]=V(np.sin(t)*W*(1+.22*k),top-.035*u+.075*u*k*(.55+.45*np.cos(t)),cz+.012*u+np.cos(t)*.070*u*(1+.10*k)); C[i,j]=[*(V(.66,.66,.62)*(.8+.2*k)),1.]
    for f in(0,1): q=grid(P-V(0,0,.004)*f,C,np.zeros((13,5,2)),False,'head'); q.uv2=np.full((len(q.p),2),-1.); o=(q.n*(q.p-V(0,0,cz))*V(1,0,1)).sum(); q.n,q.t=(-q.n,q.t[:,::-1]) if (o<0)==(f==0) else (q.n,q.t); g.add(q)
    for w_,t_ in((.005,.016),(.016,.005)):
        z=cz+.012*u+.0715*u*1.06+.004; y=top+.004*u; K=np.array([[[x*w_*u,y+s*t_*u,z] for s in(-1,1)] for x in(-1,1)]); q=grid(K,np.tile(np.array([.34,.015,.02,1.]),(2,2,1)),np.zeros((2,2,2)),False,'head'); q.n[:]=V(0,0,1); q.uv2=np.full((4,2),-1.); g.add(q); q2=grid(K[::-1],np.tile(np.array([.34,.015,.02,1.]),(2,2,1)),np.zeros((2,2,2)),False,'head'); q2.n[:]=V(0,0,1); q2.uv2=np.full((4,2),-1.); g.add(q2)
    H=V(*g.B['hand.r'][1])+V(0,-.08,.03); gl=(.42,.46,.44); g.add(tube([H+V(0,.02,-.02),H+V(0,.0,.05),H+V(0,-.01,.14)],.020,.020,gl,n=10,m=8,bone='hand.r')); g.add(tube([H+V(0,-.01,.14),H+V(0,-.02,.20),H+V(0,-.035,.34)],.0035,.0015,(.5,.5,.54),n=8,m=5,bone='hand.r')); g.add(tube([H+V(0,.02,-.02),H+V(0,.03,-.08)],.006,.018,(.4,.4,.42),n=5,m=6,bone='hand.r')) # seringa
    g.hair(54,(.10,.30),(.055,.045,.045),w=(.008,.015),spread=.03); g.ring('sk','hips',[a,b],g.hp+.02,.50,8,2); g.save(True)

def braco():
    """Braço que rasga a pedra da cripta: sai do meio do úmero, palma para baixo (-Y), mão para +Z. O shader arm dobra cotovelo, punho e dedos."""
    D=(.10,-.99,.04)
    def P(h,P): P['upperarm01.L']=(D,'lowerarm01.L'); P['lowerarm01.L']=(D,'wrist.L'); P['wrist.L']=(D,'finger3-1.L')
    g=Ghost('braco',{**mk('male',1.,'min','min'),**gaunt(1.5)},2.0,pose=P); h=g.h; J=h.j; r=g.rng; A,E,W,K=J('upperarm01.L'),J('lowerarm01.L'),J('wrist.L'),J('finger3-1.L'); ax=unit(W-A); O=A+(E-A)*.42
    pn=unit(np.cross(J('finger2-1.L')-W,J('finger5-1.L')-W)); pn=pn if pn@(J('finger3-3.L','tail')-K)>0 else -pn; y=unit(-pn+ax*(pn@ax)); R=np.stack([np.cross(y,ax),y,ax],1); loc=lambda p:(np.asarray(p)-O)@R; z=[float(loc(q)[2]) for q in(E,W,K)]
    m=(h.G=='body')&(h.fw('arm.l','fore.l','hand.l','fing.l')>.5); q=h.part(m,(.46,.455,.45)); ce=loc(q.p); keep=ce[q.t].mean(1)[:,2]>-.07; raw=q.raw; v,t=fast_simplification.simplify(q.p.astype('f4'),q.t[keep].astype('i4'),target_reduction=.60,agg=4); i=cKDTree(q.p).query(v)[1]; L=loc(v); c=q.c[i].copy(); zz=L[:,2]
    c[:,:3]*=(.25+.75*sstep(-.05,.14,zz))[:,None]; kn=np.min([np.linalg.norm(L-loc(J(f'finger{f}-{k}.L')),axis=1) for f in '2345' for k in '123'],0); c[:,:3]*=(1-.30*sstep(.016,.006,kn))[:,None]; tp=np.min([np.linalg.norm(L-loc(J(f'finger{f}-3.L','tail')),axis=1) for f in '12345'],0); k=sstep(.045,.005,tp)[:,None]; c[:,:3]=c[:,:3]*(1-k*.85)+V(.05,.04,.045)*k*.85; c[:,3]=1
    e=Part(L.astype(np.float32),(q.n[i]@R).astype(np.float32),c,np.zeros((len(v),2)),t); e.uv2=raw[i]; ps=[e]
    for f in '12345': # garras
        a,b=loc(J(f'finger{f}-3.L')),loc(J(f'finger{f}-3.L','tail')); d=unit(b-a); u=tube([b-d*.016+V(0,.004,0),b+d*.006+V(0,.004,0),b+d*.034-V(0,.006,0)],.0062,.0006,(.20,.17,.13),n=6,m=6); u.uv2=np.full((len(u.p),2),-1.); ps.append(u)
    nu,nv=22,9; th=np.linspace(0,2*np.pi,nu,endpoint=False) # manga podre, presa no úmero
    Q=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2))
    for j in range(nv):
        k=j/(nv-1); f=np.sin(th*5+k*4)*.6+np.sin(th*3-k*3)*.4; rr=.060+.018*k+.010*f; Q[:,j]=np.c_[np.cos(th)*rr,np.sin(th)*rr,np.full(nu,-.06+(z[0]+.05)*k)]; C[:,j]=np.c_[np.outer(.45+.55*(f*.5+.5),(.17,.15,.125))*(.4+.6*k),np.zeros(nu)]; U[:,j]=np.c_[np.full(nu,3.5),np.full(nu,.05+.95*k)]
    q=grid(Q,C,U,True); o=(q.n*(q.p*V(1,1,0))).sum(); q.n,q.t=(-q.n,q.t[:,::-1]) if o<0 else (q.n,q.t); q.uv2=np.full((len(q.p),2),-2.); ps.append(q)
    for s0,w in((z[1]-.075,.020),(z[1]-.045,.018),(z[0]+.10,.022)): # voltas de atadura no antebraço
        mk_=L[np.abs(zz-s0)<.02]; ct=mk_.mean(0); rd=np.linalg.norm((mk_-ct)[:,:2],axis=1).max()*.98; Q=np.zeros((16,3,3)); C=np.zeros((16,3,4)); t2=np.linspace(0,2*np.pi,16,endpoint=False)
        for j in range(3): Q[:,j]=ct*V(1,1,0)+np.c_[np.cos(t2)*(rd+.003),np.sin(t2)*(rd+.003),s0+(j-1)*w*.6+.012*np.sin(t2+s0*40)]; C[:,j]=np.c_[np.outer(.7+.3*r.random(16),(.34,.30,.23)),np.ones(16)]
        q=grid(Q,C,np.zeros((16,3,2)),True); q.n=((q.p-ct)*V(1,1,0)/rd).astype(np.float32); q.uv2=np.full((len(q.p),2),-1.); ps.append(q); q=strip([ct*V(1,1,0)+V(rd,0,s0),ct*V(1,1,0)+V(rd+.02,-.05,s0+.01),ct*V(1,1,0)+V(rd+.01,-.16,s0-.01)],.016,(.30,.26,.20),(0,0,1),n=7,rng=r); q.uv2=np.full((len(q.p),2),-2.); ps.append(q)
    for q in ps: q.W=None; q.bone='root'
    g.parts=ps; g.B={'root':(None,(0,0,0),(0,0,.3))}; print('cotovelo %.3f punho %.3f nós %.3f ponta %.3f'%(*z,L[:,2].max()),sum(len(q.t) for q in ps)); g.save(True)

def amortalhado():
    """Os Amortalhados: enterrados vivos nas paredes, rosto afundado na mortalha, boca aberta num grito sem ar."""
    def P(h,P): P['neck02']=about((0,0,1),7); P['head']=about((0,0,1),9)
    g=Ghost('amortalhado',{**mk('male',1.,'min','min'),**gaunt(1.7),**face(1.7,1.)},1.95,jaw=20,pose=P); h=g.h; c=(.40,.385,.33); g.skin((.47,.47,.46),both(bare(g.nk-.10),fore),cut=.88,bruise=(.20,.18,.20))
    hood(g,c,.98,.02,.20); a=g.drape(g.sh+.03,.04,torso(g,.3,g.sh+.05),c,nu=46,nv=14,off=.026,fold=.036,fr=9,flare=.12,hem=.24,tear=(.0,1.08)); g.sleeve(V(*c)*.9,r0=.07,r1=.12,drop=.30,tear=(.05,1.05),fold=.018,nu=12,nv=7)
    for i in range(3): # cordas que amarravam o corpo
        y=g.hp+.42-.21*i; X=a.p[np.abs(a.p[:,1]-y)<.05]; th=np.linspace(0,2*np.pi,21); pts=[]
        for t in th: d=V(np.sin(t),0,np.cos(t)); pts.append(d*(float((X@d).max())+.004)+V(0,y+.035*np.sin(t+i*2),0))
        q=tube(pts,.011,.011,(.13,.10,.07),n=26,m=4); q.W=None; g.near(q); q.uv2=np.full((len(q.p),2),-1.); g.add(q)
    for i in range(9): t=g.rng.uniform(0,6.28); d=V(np.sin(t),0,np.cos(t)); g.rag(d*V(.20,0,.15)+V(0,g.rng.uniform(g.hp-.1,g.sh-.15),0),g.rng.uniform(.5,.9),g.rng.uniform(.03,.06),V(*c)*.8,d*.3,side=(np.cos(t),0,-np.sin(t)))
    g.ring('sk','hips',[a],g.hp+.02,.06,8,2); g.save(False)

if __name__=='__main__':
    for k in sys.argv[1:] or ['observer','bruxa','ceifador','carcereiro','necromante','imitador','rastejante','devorador','infernal','mae','sineiro','cirurgiao','enfermeira','braco','amortalhado']: globals()[k]()
