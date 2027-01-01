"""Escultura por campos de distância: anatomia, tecido rasgado, pesos de osso e GLB.
Uso: python3 tools/sculpt_entities.py   (numpy, scipy, scikit-image, fast-simplification)"""
import numpy as np, json, struct
from scipy.ndimage import map_coordinates, gaussian_filter
from skimage.measure import marching_cubes
import fast_simplification
V=lambda *a:np.array(a,np.float32)
def unit(v): return v/(np.linalg.norm(v)+1e-9)

class Sculpt:
    def __init__(s,lo,hi,vox,seed=1):
        s.lo=V(*lo); s.vox=vox; s.n=np.ceil((V(*hi)-s.lo)/vox).astype(int)
        ax=[s.lo[i]+np.arange(s.n[i],dtype=np.float32)*vox for i in range(3)]; s.X,s.Y,s.Z=np.meshgrid(*ax,indexing='ij')
        s.f=np.full(s.X.shape,9.,np.float32); s.c=np.zeros(s.X.shape+(3,),np.float32); s.rng=np.random.default_rng(seed)
    # --- formas
    def cap(s,a,b,ra,rb=None,flat=None):
        rb=ra if rb is None else rb; a,b=V(*a),V(*b); d=b-a; L=float(d@d)+1e-9
        t=np.clip(((s.X-a[0])*d[0]+(s.Y-a[1])*d[1]+(s.Z-a[2])*d[2])/L,0,1)
        return np.sqrt((s.X-a[0]-t*d[0])**2+(s.Y-a[1]-t*d[1])**2+(s.Z-a[2]-t*d[2])**2)-(ra+(rb-ra)*t)
    def ell(s,c,r,rot=0.,axis=0):
        x,y,z=s.X-c[0],s.Y-c[1],s.Z-c[2]
        if rot:
            k,l=np.cos(rot),np.sin(rot)
            if axis==0: y,z=k*y+l*z,-l*y+k*z
            elif axis==2: x,y=k*x+l*y,-l*x+k*y
            else: x,z=k*x-l*z,l*x+k*z
        q=np.sqrt((x/r[0])**2+(y/r[1])**2+(z/r[2])**2); g=np.sqrt((x/r[0]**2)**2+(y/r[1]**2)**2+(z/r[2]**2)**2)+1e-6
        return q*(q-1)/g
    # --- operações
    def add(s,d,k,col):
        h=np.clip(.5+.5*(s.f-d)/max(k,1e-5),0,1); s.f=s.f*(1-h)+d*h-k*h*(1-h); s.c+=(V(*col)-s.c)*h[...,None]; return s
    def sub(s,d,k,col=None):
        h=np.clip(.5-.5*(s.f+d)/max(k,1e-5),0,1); s.f=s.f*(1-h)-d*h+k*h*(1-h)
        if col is not None: s.c+=(V(*col)-s.c)*(h**.7)[...,None]
        return s
    def noise(s,scale,stretch=(1,1,1)):
        sg=[max(.6,scale*t/s.vox) for t in stretch]; n=gaussian_filter(s.rng.standard_normal(s.f.shape).astype(np.float32),sg); return n/(n.std()+1e-9)
    def bump(s,amp,scale,stretch=(1,1,1),ridge=False):
        m=np.abs(s.f)<.06; n=s.noise(scale,stretch); n=(1-np.abs(n))*1.0 if ridge else n; s.f=np.where(m,s.f-amp*np.clip(n,-2.5,2.5),s.f); return s
    def mesh(s,faces,dirt=.25):
        f=np.pad(s.f,1,constant_values=1.); v,t,_,_=marching_cubes(f,0.); v=(v-1).astype(np.float32); t=t[:,::-1]
        if len(t)>faces: v,t=fast_simplification.simplify(v.astype(np.float32),t.astype(np.int32),target_count=faces,agg=4)
        smp=lambda a,p,o=1: map_coordinates(a,p.T,order=o,mode='nearest')
        g=np.gradient(s.f); nr=np.stack([smp(q,v) for q in g],1); nr/=np.linalg.norm(nr,axis=1,keepdims=True)+1e-9
        # AO: quanto o campo cresce ao longo da normal
        ao=np.ones(len(v))
        for d,w in((.012,.9),(.03,.8),(.07,.55),(.14,.35)):
            ao-=w*np.clip((d-smp(s.f,v+nr*d/s.vox))/d,0,1)*.55
        ao=np.clip(ao,.12,1); col=np.stack([smp(s.c[...,i],v) for i in range(3)],1)
        gr=smp(s.noise(.05),v)*.5+smp(s.noise(.018),v)*.5; col=np.clip(col*(1+dirt*gr[:,None])*ao[:,None]**1.15,0,1)
        p=v*s.vox+s.lo; fn=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]); 
        if (fn*nr[t[:,0]]).sum()<0: t=t[:,::-1]
        return Part(p,nr,np.c_[col,np.ones(len(p))],np.zeros((len(p),2)),t)

class Part:
    def __init__(s,p,n,c,uv,t,bone=None): s.p,s.n,s.c,s.uv,s.t,s.bone=p.astype(np.float32),n.astype(np.float32),c.astype(np.float32),uv.astype(np.float32),np.asarray(t,np.int64),bone; s.W=None; s.uv2=None
    def to(s,b): s.bone=b; return s
    def mirror(s):
        f=V(-1,1,1); q=Part(s.p*f,s.n*f,s.c.copy(),s.uv.copy(),s.t[:,::-1].copy())
        q.bone={k.replace('.l','.r'):w for k,w in s.bone.items()} if isinstance(s.bone,dict) else s.bone.replace('.l','.r') if isinstance(s.bone,str) else [b.replace('.l','.r') for b in s.bone] if s.bone else None; q.W={k.replace('.l','.r') if k.endswith('.l') else k.replace('.r','.l'):w for k,w in s.W.items()} if s.W else None; q.uv2=s.uv2; return q

def grid(P,C,UV,closed=False,bone=None):
    """Folha paramétrica (nu,nv,3) -> malha. Cor com alfa 0 = tecido que rasga no shader."""
    a,b=P.shape[:2]; du=np.roll(P,-1,0)-np.roll(P,1,0) if closed else np.gradient(P,axis=0); dv=np.gradient(P,axis=1); n=np.cross(du,dv); n/=np.linalg.norm(n,axis=2,keepdims=True)+1e-9
    i,j=np.meshgrid(np.arange(a if closed else a-1),np.arange(b-1),indexing='ij'); i2=(i+1)%a; q=lambda x,y:(x*b+y).ravel()
    t=np.r_[np.c_[q(i,j),q(i2,j),q(i,j+1)],np.c_[q(i2,j),q(i2,j+1),q(i,j+1)]]
    return Part(P.reshape(-1,3),n.reshape(-1,3),C.reshape(-1,4),UV.reshape(-1,2),t,bone)

def spline(pts,n):
    pts=np.array(pts,np.float32); k=len(pts)-1; o=[]
    for t in np.linspace(0,k,n):
        i=min(int(t),k-1); u=t-i; p0,p1,p2,p3=pts[max(i-1,0)],pts[i],pts[i+1],pts[min(i+2,k)]
        o.append(.5*((2*p1)+(-p0+p2)*u+(2*p0-5*p1+4*p2-p3)*u*u+(-p0+3*p1-3*p2+p3)*u**3))
    return np.array(o)

def strip(pts,w,col,side=None,n=14,m=4,cup=.25,fall=1.,rng=None,bone=None,tip=.35,uv0=0.):
    """Tira de tecido: caminho, largura, leve concavidade, torção."""
    c=spline(pts,n); T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9
    sd=unit(V(*(side if side is not None else (1,0,0)))); P=np.zeros((m,n,3)); C=np.zeros((m,n,4)); UV=np.zeros((m,n,2)); ph=0 if rng is None else rng.uniform(0,6.3)
    for j in range(n):
        k=j/(n-1); s=unit(sd-T[j]*(sd@T[j])); nn=np.cross(T[j],s); a=.5*np.sin(ph+k*3.2)*k; s2=s*np.cos(a)+nn*np.sin(a); n2=np.cross(T[j],s2); ww=w*(1-(1-tip)*k**1.6)
        for i in range(m):
            x=i/(m-1)*2-1; P[i,j]=c[j]+s2*x*ww+n2*(cup*ww*(x*x-.4)+.12*ww*np.sin(ph+x*4+k*7)); sh=(.62+.38*abs(x))*(1-.35*k*fall); C[i,j]=[*(np.array(col)*sh),0]; UV[i,j]=[i/(m-1),uv0+(1-uv0)*k]
    return grid(P,C,UV,False,bone)

def tube(pts,r0,r1,col,n=12,m=5,bone=None,solid=1.):
    c=spline(pts,n); T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9; P=np.zeros((m,n,3)); C=np.zeros((m,n,4)); UV=np.zeros((m,n,2)); ref=V(.3,.2,1)
    for j in range(n):
        s=unit(np.cross(T[j],ref)); u=np.cross(s,T[j]); k=j/(n-1)
        for i in range(m): a=2*np.pi*i/m; P[i,j]=c[j]+(s*np.cos(a)+u*np.sin(a))*(r0+(r1-r0)*k); C[i,j]=[*(np.array(col)*(1-.45*(1-k)**3)),solid]; UV[i,j]=[.5,k]
    return grid(P,C,UV,True,bone)

def hand(w,d,s,n,size,col,claw,flare=1.,curl=1.,vox=.0055,faces=5200,sharp=1.,seed=3,fat=1.):
    """Mão ossuda. w=pulso, d=direção, s=lado do polegar, n=dorso."""
    w,d,s,n=V(*w),unit(V(*d)),unit(V(*s)),unit(V(*n)); pts=[]; z=size; R=[]
    for i in range(4):
        o=(i-1.5); L=[1,1.1,1.05,.86][i]; b=w+d*.115*z-s*o*.036*z*flare+n*.004*z; j1=b+(d*.125+n*.045*curl-s*o*.03*flare)*z*L; j2=j1+(d*.10-n*.03*curl-s*o*.014*flare)*z*L; t=j2+(d*.12*sharp-n*.10*curl)*z*L; R.append((b,j1,j2,t))
    b=w+d*.035*z+s*.035*z; j1=b+(d*.07+s*.075*flare-n*.005)*z; j2=j1+(d*.075+s*.035*flare-n*.02*curl)*z; R.append((b,j1,j2,j2+(d*.09*sharp-n*.05*curl)*z))
    pts=np.array([p for r in R for p in r]+[w-d*.06*z]); lo=pts.min(0)-.04*z; hi=pts.max(0)+.04*z; S=Sculpt(lo,hi,vox*z**.5,seed)
    S.add(S.cap(w-d*.05*z,w+d*.03*z,.030*z*fat,.034*z*fat),.01,col)
    for i,(b,j1,j2,t) in enumerate(R):
        if i<4: S.add(S.cap(w+d*.02*z,b,.026*z*fat,.020*z*fat),.022*z,col) # metacarpo
        S.add(S.cap(b,j1,.0165*z*fat,.0125*z*fat),.008*z,col); S.add(S.cap(j1,j2,.0135*z*fat,.0105*z*fat),.006*z,col)
        for q,r in((b,.0215),(j1,.0185),(j2,.0145)): S.add(S.ell(q,(r*z*(1 if fat==1 else fat*.86),)*3),.007*z,np.array(col)*1.12)
        m=j2+(t-j2)*.45+n*.012*z*curl; S.add(S.cap(j2,m,.0115*z*fat,.0085*z*fat),.004*z,claw); S.add(S.cap(m,t,.0085*z*fat,(.0012 if fat==1 else .012)*z),.003*z,claw)
    S.bump(.0009*z,.006); S.bump(.0012*z,.012,(1,1,1),True); return S.mesh(faces)

def weigh(part,bones):
    """4 pesos por vértice. Nome fixo, dict de mistura por altura, ou automático pelo osso mais perto."""
    names=list(bones); N=len(part.p); J=np.zeros((N,4),np.uint8); W=np.zeros((N,4),np.float32); b=part.bone
    if part.W is not None: # pesos prontos: osso -> vetor
        D=np.zeros((N,len(names)),np.float32)
        for k,w in part.W.items(): D[:,names.index(k)]+=w
        o=np.argsort(-D,1)[:,:4]; J[:]=o; W[:]=np.take_along_axis(D,o,1); W/=W.sum(1,keepdims=True)+1e-9; return J,W
    if isinstance(b,str): J[:,0]=names.index(b); W[:,0]=1; return J,W
    if isinstance(b,dict): # {"raiz":(v0,v1), ...}: mistura ao longo de UV.y
        ks=list(b); k=np.clip(part.uv[:,1],0,1); J[:,0]=names.index(ks[0]); J[:,1]=names.index(ks[1]); W[:,1]=np.clip(k*b[ks[1]],0,1); W[:,0]=1-W[:,1]; return J,W
    D=np.zeros((N,len(names)))
    for i,nm in enumerate(names):
        a,e=V(*bones[nm][1]),V(*bones[nm][2]); d=e-a; t=np.clip((part.p-a)@d/(d@d+1e-9),0,1); D[:,i]=np.linalg.norm(part.p-a-t[:,None]*d,axis=1)+.004
        if b is not None and nm not in b: D[:,i]=99
    w=1/D**7; o=np.argsort(-w,1)[:,:4]; J[:]=o; W[:]=np.take_along_axis(w,o,1); W/=W.sum(1,keepdims=True); return J,W

def export(path,parts,bones):
    """bones: nome -> (pai, cabeça, ponta). Ossos sem rotação de repouso: fácil de posar no jogo."""
    P,N,C,U,T,J,W,U2=[],[],[],[],[],[],[],[]; o=0
    for q in parts: j,w=weigh(q,bones); P.append(q.p);N.append(q.n);C.append(q.c);U.append(q.uv);T.append(q.t+o);J.append(j);W.append(w);U2.append(q.uv2 if q.uv2 is not None else np.c_[-1.01-np.abs(q.uv[:,0])*.35,q.uv[:,1]*.5]);o+=len(q.p)
    P,N,C,U,T,J,W,U2=map(np.concatenate,(P,N,C,U,T,J,W,U2)); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9; C=(np.clip(C,0,1)*65535).astype('<u2'); names=list(bones); ib=[]
    for n in names: m=np.eye(4,dtype='<f4'); m[3,:3]=-V(*bones[n][1]); ib.append(m)
    arr=[(P.astype('<f4'),5126,'VEC3',34962),(N.astype('<f4'),5126,'VEC3',34962),(C,5123,'VEC4',34962),(U.astype('<f4'),5126,'VEC2',34962),(J.astype('u1'),5121,'VEC4',34962),(W.astype('<f4'),5126,'VEC4',34962),(T.astype('<u4').reshape(-1),5125,'SCALAR',34963),(np.array(ib,'<f4').reshape(-1,16),5126,'MAT4',None),(U2.astype('<f4'),5126,'VEC2',34962)]
    buf=b'';bv=[];ac=[]
    for a,ct,ty,tg in arr:
        b=a.tobytes(); v={'buffer':0,'byteOffset':len(buf),'byteLength':len(b)}; 
        if tg: v['target']=tg
        bv.append(v); x={'bufferView':len(bv)-1,'componentType':ct,'type':ty,'count':len(a)}
        if ct==5123: x['normalized']=True
        if len(ac)==0: x['min']=P.min(0).tolist();x['max']=P.max(0).tolist()
        ac.append(x); buf+=b+b'\0'*(-len(b)%4)
    nodes=[{'name':n,'translation':[float(x) for x in V(*bones[n][1])-(V(*bones[bones[n][0]][1]) if bones[n][0] else 0)],'children':[i for i,m in enumerate(names) if bones[m][0]==n]} for n in names]
    for n in nodes: 
        if not n['children']: del n['children']
    k=len(names); nodes.append({'name':'Body','mesh':0,'skin':0}); at=dict(POSITION=0,NORMAL=1,COLOR_0=2,TEXCOORD_0=3,JOINTS_0=4,WEIGHTS_0=5,TEXCOORD_1=8)
    j={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[0,k]}],'nodes':nodes,'meshes':[{'name':'Body','primitives':[{'attributes':at,'indices':6}]}],'skins':[{'joints':list(range(k)),'inverseBindMatrices':7,'skeleton':0}],'buffers':[{'byteLength':len(buf)}],'bufferViews':bv,'accessors':ac}
    h=json.dumps(j,separators=(',',':')).encode(); h+=b' '*(-len(h)%4); open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(h)+len(buf))+struct.pack('<II',len(h),0x4E4F534A)+h+struct.pack('<II',len(buf),0x4E4942)+buf)
    print(path.split('/')[-1],len(P),'vért.',len(T),'tri.',round((len(buf)+len(h))/1e6,2),'MB')
