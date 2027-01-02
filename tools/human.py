"""Corpo humano anatômico para as entidades: malha e morfos do MakeHuman (CC0), pose, roupa por cima e pele pintada.
Precisa do repositório makehumancommunity/makehuman em $MAKEHUMAN."""
import os,json
from sculpt import *
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt
from PIL import Image
MH=os.environ.get('MAKEHUMAN','/home/user/makehumancommunity/makehuman')+'/makehuman/data/'
def between(a,b):
    a,b=unit(np.array(a,float)),unit(np.array(b,float)); v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c+1e-9)
def about(ax,deg):
    k=unit(np.array(ax,float)); t=np.radians(deg); K=np.array([[0,-k[2],k[1]],[k[2],0,-k[0]],[-k[1],k[0],0]]); return np.eye(3)+np.sin(t)*K+(1-np.cos(t))*K@K
def sstep(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)

class Human:
    def __init__(s,targets,height):
        v=[];vt=[];F=[];FT=[];G=[];g=''
        for l in open(MH+'3dobjs/base.obj'):
            if l.startswith('v '): v.append([float(x) for x in l.split()[1:4]])
            elif l.startswith('vt '): vt.append([float(x) for x in l.split()[1:3]])
            elif l.startswith('g '): g=l.split()[1]
            elif l.startswith('f '): q=[x.split('/') for x in l.split()[1:]]; q=q if len(q)==4 else q+[q[2]]; F.append([int(x[0])-1 for x in q]); FT.append([int(x[1])-1 for x in q]); G.append(g)
        s.v=np.array(v); s.vt=np.array(vt); s.F=np.array(F); s.FT=np.array(FT); s.G=np.array(G); s.base=s.v.copy()
        for t,w in targets.items():
            if w: i,d=s.target(t); s.v[i]+=d*w
        sk=json.load(open(MH+'rigs/default.mhskel')); s.B=sk['bones']; s.Jn=sk['joints']; W=json.load(open(MH+'rigs/default_weights.mhw'))['weights']; s.names=list(s.B); s.w=np.zeros((len(v),len(s.names)),np.float32)
        for k,l in W.items():
            a=np.array(l); s.w[a[:,0].astype(int),s.names.index(k)]=a[:,1]
        body=np.unique(s.F[s.G=='body']); lo,hi=s.v[body,1].min(),s.v[body,1].max(); k=height/(hi-lo); s.v=(s.v-[0,lo,0])*k; s.scale=k
        # auxiliares (olhos, dentes) sem peso seguem a cabeça
        e=s.w.sum(1)<1e-4; s.w[e,s.names.index('head')]=1; s.w/=s.w.sum(1,keepdims=True)
    def target(s,t):
        a=np.array([[float(x) for x in l.split()] for l in open(MH+'targets/'+t+'.target') if l.strip() and l[0]!='#']).reshape(-1,4); return a[:,0].astype(int),a[:,1:4]
    def mask(s,*ts): # onde um morfo atua: serve para achar lábios, nariz etc.
        m=np.zeros(len(s.v))
        for t in ts: i,d=s.target(t); m[i]=np.maximum(m[i],np.linalg.norm(d,axis=1))
        return m/(m.max()+1e-9)
    def j(s,b,e='head'): return s.v[s.Jn[s.B[b][e]]].mean(0)
    def eye(s,side): i=np.unique(s.F[s.G=='helper-%s-eye'%side]); c=(s.v[i].max(0)+s.v[i].min(0))/2; return c,np.ptp(s.v[i,0])/2
    def pose(s,P):
        """P: osso -> direção alvo (align) ou ('curl',graus,palma) ou matriz. Tudo nos eixos de repouso."""
        R={};T={}; done=[]
        def go(b):
            if b in R: return
            p=s.B[b]['parent']; 
            if p: go(p)
            Rp,Tp=(R[p],T[p]) if p else (np.eye(3),np.zeros(3)); h=s.j(b); L=np.eye(3); q=P.get(b)
            if q is not None:
                if isinstance(q,np.ndarray) and q.shape==(3,3): L=q
                elif isinstance(q,tuple) and q[0]=='curl': L=about(np.cross(s.j(b,'tail')-h,q[2]),q[1])
                else: e=s.j(q[1],'head') if len(q)==2 else s.j(b,'tail'); q=q[0] if len(q)==2 else q; L=between(e-h,Rp.T@np.array(q,float))
            R[b]=Rp@L; T[b]=Rp@(h-L@h)+Tp
        for b in s.names: go(b)
        o=np.zeros_like(s.v)
        for i,b in enumerate(s.names):
            w=s.w[:,i]; m=w>0
            if m.any(): o[m]+=w[m,None]*(s.v[m]@R[b].T+T[b])
        s.v=o
    def collapse(s,fn): # ossos do MakeHuman -> ossos do jogo
        D={}
        for i,b in enumerate(s.names): k=fn(b); D[k]=D.get(k,0)+s.w[:,i]
        s.W=D; return D
    def normals(s):
        t=np.r_[s.F[:,[0,1,2]],s.F[:,[0,2,3]]]; t=t[np.repeat(s.G=='body',1).tolist()*2]; n=np.zeros_like(s.v); f=np.cross(s.v[t[:,1]]-s.v[t[:,0]],s.v[t[:,2]]-s.v[t[:,0]])
        for k in range(3): np.add.at(n,t[:,k],f)
        return n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-12)
    def dense(s): # pontos e normais densos da superfície, para virar volume
        q=s.F[s.G=='body']; n=s.normals(); P=[];N=[];I=[]
        for a in(.17,.5,.83):
            for b in(.17,.5,.83):
                w=[(1-a)*(1-b),a*(1-b),a*b,(1-a)*b]; P.append(sum(w[k]*s.v[q[:,k]] for k in range(4))); N.append(sum(w[k]*n[q[:,k]] for k in range(4))); I.append(q[:,0])
        P,N=np.concatenate(P),np.concatenate(N); s.dp,s.dn,s.di=P,N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-9),np.concatenate(I); s.tree=cKDTree(P); return s
    def surf(s,x,y,lo=.06): # ponto da frente do rosto em (x,y)
        if not hasattr(s,'ft'): k=(s.dp[:,2]>lo)&(s.dn[:,2]>.1)&(s.dp[:,1]>s.eye('l')[0][1]-.16); s.fp=s.dp[k]; s.ft=cKDTree(s.fp[:,:2])
        d,i=s.ft.query([x,y],k=5); w=1/(d+1e-4); return np.array([x,y,(s.fp[i,2]*w).sum()/w.sum()])
    def near(s,p): d,i=s.tree.query(p); return s.dp[i],s.dn[i]
    def field(s,S,keep=None,smooth=0.): # distância com sinal do corpo numa grade Sculpt
        tr,p,n=s.tree,s.dp,s.dn
        if keep is not None: k=keep; p,n=p[k],n[k]; tr=cKDTree(p)
        Q=np.c_[S.X.ravel(),S.Y.ravel(),S.Z.ravel()]; d,i=tr.query(Q,k=3,workers=-1,distance_upper_bound=.16); bad=~np.isfinite(d[:,0]); i=np.where(np.isfinite(d),i,i[:,:1]); i[bad]=0
        g=np.einsum('nkj,nkj->nk',Q[:,None]-p[i],n[i]); sg=np.sign(np.median(g,1)); f=np.where(bad,.16,np.where(d[:,0]<.012,g.mean(1),sg*d[:,0])).reshape(S.X.shape).astype(np.float32)
        return gaussian_filter(f,smooth/S.vox) if smooth else f
    def skin(s,part,ok,k=8): # pesos da roupa vindos do corpo embaixo, só dos ossos permitidos
        m=sum(x[s.di] for b,x in s.W.items() if b.split('.')[0] in ok)>.97; ix=np.nonzero(m)[0]; d,i=cKDTree(s.dp[ix]).query(part.p,k=k); i=ix[i]; w=1/(d+.01)**2; w/=w.sum(1,keepdims=True); part.W={b:(x[s.di[i]]*w).sum(1) for b,x in s.W.items() if np.ndim(x)}; return part
    def part(s,face,col=(.5,.5,.5),uvmap=None,group='body',a=1.):
        """Recorta faces da malha. uvmap: função (uv)->uv do atlas."""
        m=(s.G==group)&face if face is not None else s.G==group; F,FT=s.F[m],s.FT[m]; cu=uvmap(s.v[F],s.vt[FT]) if uvmap else np.zeros(F.shape+(2,)); K=np.c_[F.ravel(),np.round(cu.reshape(-1,2)*1e5).astype(int)]; _,ui,inv=np.unique(K,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(F.shape); vi=F.ravel()[ui]; ti=FT.ravel()[ui]; n=s.normals() if group=='body' else s.gnormals(m)
        q=Part(s.v[vi],n[vi],np.c_[np.tile(np.array(col,float),(len(vi),1)),np.full(len(vi),a)],s.vt[ti]*0,np.r_[inv[:,[0,1,2]],inv[:,[0,2,3]]]); q.W={b:x[vi] for b,x in s.W.items() if np.ndim(x)}; q.vi=vi; q.uv2=cu.reshape(-1,2)[ui] if uvmap else None; q.raw=s.vt[ti]; return q
    def gnormals(s,m):
        t=np.r_[s.F[m][:,[0,1,2]],s.F[m][:,[0,2,3]]]; n=np.zeros_like(s.v); f=np.cross(s.v[t[:,1]]-s.v[t[:,0]],s.v[t[:,2]]-s.v[t[:,0]])
        for k in range(3): np.add.at(n,t[:,k],f)
        return n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-12)
    def fw(s,*bs): # peso médio por face em certos ossos do jogo
        w=sum(s.W[b] for b in bs); return w[s.F].mean(1)

def sphere_uv(c,rect):
    """Projeção esférica com mais resolução no rosto. rect=(x,y,l,a) do atlas."""
    def f(p,vt):
        d=p-np.array(c); th=np.arctan2(d[...,0],d[...,2]); flip=(np.ptp(th,1)>np.pi)[:,None]; th=np.where(flip&(th<0),th+2*np.pi,th); t=th/np.pi; u=.5+.5*(1.5*t-.5*t*np.abs(t)**1.0)*.96/1.03; ph=np.arctan2(d[...,1],np.hypot(d[...,0],d[...,2]))/(np.pi/2); v=.5-.5*(1.25*ph-.25*ph*np.abs(ph)); return np.stack([rect[0]+rect[2]*np.clip(u,0,1),rect[1]+rect[3]*np.clip(v,0,1)],-1)
    return f

def neck_uv(c,y0,y1,rect):
    def f(p,vt):
        th=np.arctan2(p[...,0]-c[0],p[...,2]-c[2]); flip=(np.ptp(th,1)>np.pi)[:,None]; th=np.where(flip&(th<0),th+2*np.pi,th); return np.stack([rect[0]+rect[2]*np.clip(.5+th/np.pi*.46,0,1),rect[1]+rect[3]*np.clip((y1-p[...,1])/(y1-y0),0,1)],-1)
    return f

class Atlas:
    """Pele pintada: rasteriza a malha no espaço UV e avalia cor e relevo por ponto 3D."""
    def __init__(s,n): s.n=n; s.P=np.zeros((n,n,3)); s.N=np.zeros((n,n,3)); s.m=np.zeros((n,n),bool); s.h=np.zeros((n,n)); s.x={}; s.rng=np.random.default_rng(4)
    def raster(s,part,extra={}):
        n=s.n; uv=part.uv2*[n,n]; ks=list(extra); E=np.stack([extra[k] for k in ks],1) if ks else np.zeros((len(uv),0)); D=np.c_[part.p,part.n,E]; M=np.zeros((n,n,D.shape[1]))
        for t in part.t:
            a,b,c=uv[t]; x0,y0=np.floor(np.minimum(np.minimum(a,b),c)-1).astype(int).clip(0); x1,y1=np.ceil(np.maximum(np.maximum(a,b),c)+1).astype(int).clip(0,n); den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
            if abs(den)<1e-9 or x1<=x0 or y1<=y0: continue
            X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5); l0=((b[1]-c[1])*(X-c[0])+(c[0]-b[0])*(Y-c[1]))/den; l1=((c[1]-a[1])*(X-c[0])+(a[0]-c[0])*(Y-c[1]))/den; l2=1-l0-l1; e=-.02; k=(l0>=e)&(l1>=e)&(l2>=e)
            if k.any(): yy,xx=np.nonzero(k); M[yy+y0,xx+x0]=l0[k][:,None]*D[t[0]]+l1[k][:,None]*D[t[1]]+l2[k][:,None]*D[t[2]]; s.m[yy+y0,xx+x0]=True
        new=np.linalg.norm(M[...,3:6],axis=2)>0; s.P[new]=M[new][:,:3]; s.N[new]=M[new][:,3:6]
        for i,k in enumerate(ks): s.x.setdefault(k,np.zeros((n,n)))[new]=M[...,6+i][new]
    def begin(s): # preenche as bordas
        i=distance_transform_edt(~s.m,return_distances=False,return_indices=True); s.idx=i; f=lambda a:a[i[0],i[1]]; s.P=f(s.P); s.N=f(s.N); s.N/=np.linalg.norm(s.N,axis=2,keepdims=True)+1e-9; s.x={k:f(a) for k,a in s.x.items()}; s.c=np.zeros((s.n,s.n,3)); s.r=np.full((s.n,s.n),.6); g=lambda a:(np.linalg.norm(np.gradient(s.P,axis=1),axis=2),np.linalg.norm(np.gradient(s.P,axis=0),axis=2)); s.sx,s.sy=[np.clip(gaussian_filter(q,2),1e-4,.004) for q in g(0)]
    def noise(s,px,sx=1,sy=1): n=gaussian_filter(s.rng.standard_normal((s.n,s.n)),(px*sy,px*sx)); return n/n.std()
    def tint(s,m,col): s.c+=(np.array(col)-s.c)*np.clip(m,0,1)[...,None]
    def stroke(s,pts3,w,col,op=1.,relief=0.): # fio/risco pintado entre pontos 3D
        d=np.full(s.P.shape[:2],9.); a=np.array(pts3)
        c=a.mean(0); near=np.linalg.norm(s.P-c,axis=2)<np.linalg.norm(a-c,axis=1).max()+.01; near&=s.m; Q=s.P[near]
        if not len(Q): return
        o=np.full(len(Q),9.)
        for p,q in zip(a[:-1],a[1:]): v=q-p; t=np.clip((Q-p)@v/(v@v+1e-12),0,1); o=np.minimum(o,np.linalg.norm(Q-p-t[:,None]*v,axis=1))
        k=np.clip(1-o/w,0,1)**.7*op; s.c[near]+=(np.array(col)-s.c[near])*k[:,None]; s.h[near]+=relief*k
    def save(s,path,eyes=None):
        dx=np.gradient(s.h,axis=1)/s.sx; dy=np.gradient(s.h,axis=0)/s.sy; n=np.stack([-dx,-dy,np.ones_like(dx)],2); n/=np.linalg.norm(n,axis=2,keepdims=True); c=np.clip(s.c,0,1)
        if eyes: (x,y,w),e=eyes; c[y:y+w,x:x+w]=e[...,:3]; s.r[y:y+w,x:x+w]=e[...,3]; n[y:y+w,x:x+w]=[0,0,1]
        srgb=np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-6)**(1/2.4)-.055); I=np.dstack([srgb,np.clip(s.r,0,1)]); Image.fromarray((I*255).round().astype('uint8'),'RGBA').save(path+'_skin.png'); Image.fromarray(((n*.5+.5)*255).round().astype('uint8')).save(path+'_skin_n.png')

def eye_tex(w,iris,rng,white=(.50,.47,.45),blood=.5):
    y,x=np.mgrid[0:w,0:w]; x=(x+.5)/w*2-1; y=(y+.5)/w*2-1; r=np.hypot(x,y); a=np.arctan2(y,x); E=np.zeros((w,w,4)); c=np.tile(np.array(white,float),(w,w,1)); n=gaussian_filter(rng.standard_normal((w,w)),1.2); n/=n.std()
    v=np.abs(np.sin(a*11+n*.5+3*np.sin(r*5)))<.10; c=c*(1-blood*.55*(v*sstep(.5,.95,r))[...,None]*np.array([.2,1,1])); c*=(1-.55*sstep(.6,1.,r))[...,None]
    R=.47; fib=.62+.38*np.sin(a*46+4*np.sin(a*9)+r*9)+.12*n; ic=np.array(iris)[None,None]*(fib*(.55+1.0*sstep(.15,.42,r)))[...,None]; ic=ic+np.array([.16,.10,.03])*(np.exp(-((r-.21)/.06)**2))[...,None]; k=1-sstep(R-.03,R+.03,r); c=c*(1-k[...,None])+ic*k[...,None]; c*=(1-.75*np.exp(-((r-R)/.045)**2))[...,None]; c*=sstep(.16,.20,r)[...,None]; c*=(1-.45*sstep(-.1,.75,y))[...,None] # sombra da pálpebra
    E[...,:3]=c; E[...,3]=.08; return E
def eyeball(c,r,fwd,rect,bone):
    nu,nv=24,12; th=np.linspace(0,2*np.pi,nu,endpoint=False); ph=np.linspace(.001,1.75,nv); D=np.zeros((nu,nv,3))
    for j,p in enumerate(ph): D[:,j]=np.c_[np.sin(p)*np.cos(th),np.sin(p)*np.sin(th),np.full(nu,np.cos(p))]
    R=between((0,0,1),fwd); bul=1+.045*np.exp(-(ph/.36)**2)[None,:,None]; P=np.array(c)+(D*r*bul)@R.T; q=grid(P,np.ones((nu,nv,4))*[.40,.40,.40,1],np.zeros((nu,nv,2)),True,bone); q.n=(D@R.T).reshape(-1,3).astype(np.float32); x,y,w=rect; k=np.minimum(1,np.hypot(D[...,0],D[...,1]))*np.where(D[...,2]<0,1.,1.); uv=D[...,:2]*(.485); q.uv2=(np.array([x,y])+w*(.5+uv)).reshape(-1,2); q.t=q.t[:,::-1] if np.einsum('ij,ij->',np.cross(q.p[q.t[:,1]]-q.p[q.t[:,0]],q.p[q.t[:,2]]-q.p[q.t[:,0]]),q.n[q.t[:,0]])<0 else q.t; return q
def card(pts,w,col,nrm,rng,n=7,bone='head',tip=.5):
    """Mecha: fita fina; o shader desenha os fios (alfa .5)."""
    c=spline(pts,n); T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9; P=np.zeros((3,n,3)); C=np.zeros((3,n,4)); U=np.zeros((3,n,2)); N=np.zeros((3,n,3)); sd=rng.integers(0,40)
    for j in range(n):
        k=j/(n-1); u=unit(np.array(nrm[min(j,len(nrm)-1)] if np.ndim(nrm)>1 else nrm)); s=unit(np.cross(T[j],u)); ww=w*(1-(1-tip)*k**2)
        for i in range(3): x=i-1; P[i,j]=c[j]+s*x*ww-u*abs(x)*ww*.30; N[i,j]=unit(u+s*x*.55); C[i,j]=[*(np.array(col)*(.55+.45*min(1,k*3))),.5]; U[i,j]=[sd+i*.5*.98+.01,k]
    q=grid(P,C,U,False,bone); q.n=N.reshape(-1,3).astype(np.float32); return q
def drape(q,sc=1.): # coordenada de tecido estável para o relevo da trama
    a=np.arctan2(q.p[:,0],q.p[:,2]); q.uv2=np.c_[-1.01-(np.abs(q.p[:,0])+np.abs(q.p[:,2]))*sc*5,q.p[:,1]*5*sc]; return q
def fabric(path,n=256):
    """Trama repetível (relevo) para casaco, couro e tecidos."""
    r=np.random.default_rng(2); y,x=np.mgrid[0:n,0:n]/n*2*np.pi; g=lambda s:(lambda a:a/a.std())(gaussian_filter(r.standard_normal((n,n)),s,mode='wrap')); h=.55*np.sin(x*32+y*32)+.35*np.sin(x*32-y*32)*.5+.5*g(1.2)+1.1*g(5)+1.4*g(13); dx=np.roll(h,-1,1)-np.roll(h,1,1); dy=np.roll(h,-1,0)-np.roll(h,1,0); v=np.stack([-dx*.16,-dy*.16,np.ones_like(h)],2); v/=np.linalg.norm(v,axis=2,keepdims=True); Image.fromarray(((v*.5+.5)*255).astype('uint8')).save(path)
