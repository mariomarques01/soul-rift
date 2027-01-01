"""A Noiva Amaldiçoada: cadáver anatômico, grito, pele com veias, vestido e véu em farrapos."""
from human import *
from sculpt_hunter import hmap,mouth_in
from sculpt_entities import rose
OUT='assets/spectres/'; M='macrodetails/'; E_='expression/units/caucasian/'
SK=V(.60,.475,.46); IV=V(.44,.385,.315); VL=V(.44,.41,.36); HR=V(.215,.21,.190)
T0={M+'caucasian-female-young':.55,M+'caucasian-female-old':.45,M+'universal-female-young-minmuscle-minweight':.55,M+'universal-female-old-minmuscle-minweight':.45,'head/head-fat-decr':.9,'head/head-oval':.3,'nose/nose-scale-horiz-decr':.3,'mouth/mouth-scale-horiz-decr':.25,'neck/neck-scale-horiz-decr':.4,'forehead/forehead-temple-decr':.5}
for q in 'lr': T0.update({f'cheek/{q}-cheek-volume-decr':1.,f'cheek/{q}-cheek-bones-incr':.8,f'cheek/{q}-cheek-inner-decr':.8,f'eyes/{q}-eye-scale-incr':.35,f'eyes/{q}-eye-push1-in':.4,f'armslegs/{q}-hand-fingers-length-incr':1.1,f'armslegs/{q}-hand-fingers-diameter-decr':1.,f'armslegs/{q}-hand-scale-incr':.5})
T1=dict(T0); T1.update({E_+'mouth-open':1.15,E_+'eye-left-opened-up':.9,E_+'eye-right-opened-up':.9,E_+'eyebrows-left-inner-up':.9,E_+'eyebrows-right-inner-up':.9,E_+'mouth-depression-retraction':.35,E_+'nose-compression':.5})
def bmap(b): return 'jaw' if b=='jaw' or b.startswith('tongue') else hmap(b) if not any(b.startswith(k) for k in('upperleg','lowerleg','foot','toe')) else 'hips'

def leaf(p,d,n,r,col,bone,rng):
    d=unit(V(*d)); n=unit(V(*n)-d*(V(*n)@d)+1e-5); t=np.cross(n,d); cu=rng.uniform(-.1,.45); P=np.zeros((3,5,3)); C=np.zeros((3,5,4))
    for y in range(5):
        k=y/4; w=r*.34*np.sin(np.pi*min(1,.10+.90*k))**.75*(1-.25*k) if y<4 else 0
        for x in range(3): X=x-1; P[x,y]=V(*p)+d*r*k+t*X*w+n*(r*(cu*k*k+.10*np.sin(3*k))+abs(X)*w*.55); C[x,y]=[*(np.array(col)*(.60+.45*k)*(.72 if X==0 else 1.05)),1]
    return grid(P,C,np.zeros((3,5,2)),False,bone)
def lace(path,w=1024,h=512):
    """Renda repetível: bordado em cima, furos e barra rasgada embaixo. RG relevo, B tom, A recorte."""
    r=np.random.default_rng(5); N=lambda sy,sx:(lambda a:a/a.std())(gaussian_filter(r.standard_normal((h,w)),(sy,sx),mode=('nearest','wrap'))); v=(np.arange(h)/h)[:,None]*np.ones((1,w)); x=np.arange(w)[None,:]; y=np.arange(h)[:,None]
    vine=np.zeros((h,w))
    for s_,t in((16,.07),(26,.05)): n=N(s_,s_); g=np.hypot(*np.gradient(n)); vine=np.maximum(vine,np.exp(-(n/(g*2.6+1e-6))**2))
    lf=np.zeros((h,w)); yy,xx=np.nonzero((vine>.9)&(r.random((h,w))<.006))
    for a,b in zip(yy,xx):
        th=r.uniform(0,6.28); L=r.uniform(9,17); dx=(x-b+w/2)%w-w/2; dy=y-a; u=dx*np.cos(th)+dy*np.sin(th)-L; q=-dx*np.sin(th)+dy*np.cos(th); lf=np.maximum(lf,np.clip(1-(u/L)**2-(q/(L*.38))**2,0,1)**.5*(1-.45*np.exp(-(q/1.3)**2)))
    e1=N(3,60)[h//2]; e2=N(3,16)[h//3]; e3=N(3,5)[h//4]; sc=np.abs(np.sin(np.arange(w)*np.pi*14/w)); edge=.80+.055*e1+.030*e2+.012*e3+.040*sc; dist=(edge[None]-v) # >0 dentro
    a=dist>0
    P=np.c_[r.uniform(0,w,420),h*(1-r.beta(1.1,2.6,420)*.75)]; R_=r.uniform(2.5,9,420); hole=np.full((h,w),9.)
    for (px,py),q in zip(P,R_): dx=(x-px+w/2)%w-w/2; hole=np.minimum(hole,np.hypot(dx*r.uniform(.7,1.2),(y-py)*r.uniform(.6,1.1))-q)
    a&=hole>0; cord=np.exp(-((hole-2)/1.8)**2)+np.exp(-((dist*h-3)/3.)**2)*(dist>0)
    for _ in range(24): # fios pendurados
        px=r.integers(0,w); L=r.uniform(.03,.13); c=px+3*np.sin(np.arange(h)*.06+px); d=np.abs((x-c[:,None]+w/2)%w-w/2); m=(d<2.4*(1-np.clip((v-edge[px])/L,0,1))+.3)&(v>edge[px]-.03)&(v<min(.985,edge[px]+L)); a|=m; cord[m]=1
    near=sstep(.45,.75,v); H=2.2*vine*(.35+.65*near)+3.6*lf+2.4*cord+.8*N(2,1.2)*.35+1.3*N(40,5)+.9*N(7,7)*.6; gy,gx=np.gradient(H); n=np.stack([-gx*.55,-gy*.55],2); n=n/np.sqrt(1+(n**2).sum(2,keepdims=True)); tone=np.clip(.66+.20*vine*near+.22*lf+.20*cord+.06*N(30,8)-.10*near,0,1)
    im=np.dstack([n*.5+.5,tone,gaussian_filter(a.astype(float),.6)]); Image.fromarray((im.clip(0,1)*255).astype('uint8'),'RGBA').save(path)

def paint(A,h,c,rng,tips):
    e=h.eye('l')[0]; ex,ey,ez=e; P=A.P; X,Y,Z=P[...,0],P[...,1],P[...,2]; ax=np.abs(X); face=sstep(ez-.07,ez-.03,Z)*(Y>c['chin']-.03); G=lambda cx,cy,rx,ry:np.exp(-((ax-cx)/rx)**2-((Y-cy)/ry)**2)*face
    n1,n2,n3=A.noise(2),A.noise(9),A.noise(30); A.c[:]=SK*(1+.06*n1+.09*n2+.10*n3)[...,None]; A.tint(np.clip(.22*n3+.05,0,.3),V(.24,.27,.25)); A.r[:]=.50+.06*n2; A.h+=.00006*n1+.00012*A.noise(4)
    # veias: cristas de ruído em 3D, contínuas entre as ilhas do mapa
    R=np.random.default_rng(7); N=[gaussian_filter(R.standard_normal((72,)*3),s) for s in(1.6,2.6)]; smp=lambda q,k,w:map_coordinates(k,[(q[...,i]*w+20)%70 for i in range(3)],order=3)
    v=sum(np.exp(-(smp(P,N[i]/N[i].std(),w)/.055)**2)*a for i,w,a in((0,85,.8),(1,60,1.)));reg=.30+.55*np.clip(n3,0,1)+.35*(Y<c['chin']); v=np.clip(v*reg,0,1); A.tint(.50*v,V(.25,.12,.18)); A.h+=.00022*v
    # órbitas fundas, faces encovadas, nariz e lábios necrosados
    A.tint(.93*np.clip(1.5*G(ex,ey-.002,.021,.018),0,1),V(.060,.038,.050)); A.tint(.60*G(ex+.002,ey-.018,.025,.020),V(.14,.085,.11)); A.tint(.55*G(.043,c['mouth']+.012,.013,.030),V(.13,.095,.12)); A.tint(.35*G(0,c['nose']-.004,.012,.008),V(.15,.08,.10)); A.tint(.35*G(0,ey+.03,.012,.02),V(.20,.17,.21))
    sc=sstep(-.004,.010,Y-ey-np.interp(np.degrees(np.abs(np.arctan2(X,Z-.03))),[0,30,60,80,110,180],[.085,.080,.045,.010,-.02,-.05])); A.tint(.75*sc,V(.14,.14,.155))
    lip=np.clip(A.x['lip']*2.4-.3,0,1); A.tint(.85*lip,V(.105,.030,.040)); A.r-=.20*lip; A.h-=.00022*lip*(np.abs(np.sin(X*2400+n2))<.35)
    S_=lambda x,y:h.surf(x,y)
    for s in(-1,1): # lágrimas negras e rachaduras
        for k in range(4):
            x=s*(ex-.008+.0055*k); y=ey-.010; L=rng.uniform(.03,.075); q=[S_(x+s*(.0009*i+.0005*np.sin(i*.9+k)),y-L*i/6) for i in range(7)]; A.stroke(q,rng.uniform(.0014,.0026),V(.16,.012,.014),.85)
        for k in range(3): x=s*rng.uniform(.012,.05); y=ey+rng.uniform(.03,.07); q=[S_(x,y)]; 
        for k in range(4):
            x,y=s*rng.uniform(.01,.05),ey+rng.uniform(.028,.075); a=rng.uniform(0,6.28); q=[]
            for i in range(7): q.append(S_(x,y)); a+=rng.normal(0,.55); x+=.0052*np.cos(a); y+=.0052*np.sin(a)
            A.stroke(q,.00095,V(.06,.04,.055),.85,-.0006)
    d=(-.0145+c['mouth'])-Y; A.tint(.65*np.clip(G(0,c['low']-.012,.016,.016)*(.6+.5*n2),0,1),V(.10,.02,.028)) # sangue seco no queixo
    sm=(Y<c['low']+.004)*(Y>c['neck']-.02)*(Z>0)*np.exp(-(X/.024)**2); A.tint(np.clip(1.5*sm*sstep(.085,.0,c['low']-Y)-.25+.35*n2*sm,0,.95),V(.13,.006,.008)); A.r-=.2*sm
    for k in range(17): # fios de sangue: cada um com caminho, largura e comprimento próprios
        x=rng.normal(0,.011); y=c['low']+rng.uniform(-.004,.006); L=rng.choice([.06,.11,.18,.27,.36]); q=[]; dx=np.sign(x)*rng.uniform(0,.0022)
        for i in range(int(L/.010)): pt,_=h.near(V(x,y,.16)); q.append(pt); dx=dx*.9+rng.normal(0,.0009)+np.sign(x)*.00018*(y<c['chin']-.03); x+=dx; y-=.010
        q=np.array(q); w=rng.uniform(.0016,.0042); n_=len(q)
        for u0,u1,f in((0,.45,1.),(.35,.8,.75),(.7,1.,.55)): seg=q[int(u0*n_):max(int(u1*n_),int(u0*n_)+2)]; A.stroke(seg,w*f,V(.15,.006,.008),.95,.0003) if len(seg)>1 else None
        d_=np.linalg.norm(P-q[-1],axis=2); A.tint(.95*sstep(w*1.0,w*.5,d_),V(.17,.008,.010)) # gota na ponta
    chest=(Y<c['neck'])*(ax<.16); rib=np.sin((Y-.35*ax)*175); A.tint(.30*chest*(rib<-.2)*sstep(.012,.03,ax),V(.16,.14,.18)); A.h+=.0006*chest*rib*(ax<.11)
    for t in tips: D=np.linalg.norm(P-t,axis=2); A.tint(.85*np.clip(sstep(.13,.02,D)+.25*n2*(D<.14),0,1),V(.15,.008,.010))
    A.c*=np.clip(1-.12*np.abs(n2),.6,1)[...,None]

def bride():
    rng=np.random.default_rng(8); h=Human(T1,2.04); inner=mouth_in(h); J=h.j
    for g,b in(('helper-lower-teeth','jaw'),('helper-tongue','jaw'),('helper-upper-teeth','head')): i=np.unique(h.F[h.G==g]); h.w[i]=0; h.w[i,h.names.index(b)]=1; h.v[i]=h.v[i]*[.66,1,1]-[0,0,.005] # bochecha encovada: arcada mais estreita
    iv=np.setdiff1d(np.unique(h.F[inner]),np.unique(h.F[~inner&(h.G=='body')])); h.v[iv]*=[.62,1,1]
    P={'jaw':about((1,0,0),11)}
    for s,x in(('.L',1),('.R',-1)):
        P['upperarm01'+s]=((x*.60,-.80,-.02),'lowerarm01'+s); P['lowerarm01'+s]=((x*.47,-.47,.72),'wrist'+s); P['wrist'+s]=((x*.40,-.12,.88),'finger3-1'+s)
        w,a,b=J('wrist'+s),J('finger2-1'+s),J('finger5-1'+s); pn=unit(np.cross(a-w,b-w)); pn=pn if pn@(J('finger3-3'+s,'tail')-J('finger3-1'+s))>0 else -pn; sp=unit(a-b)
        for f in '2345':
            P[f'finger{f}-1{s}']=about(pn*np.sign(np.cross(pn,J('finger3-1'+s)-w)@sp),(3.3-int(f))*9)@about(np.cross(J('finger3-1'+s)-w,pn),-22)
            for k,d in((2,34),(3,26)): P[f'finger{f}-{k}{s}']=('curl',d,pn)
    h.pose(P); h.v[:,1]+=.22; h.collapse(bmap); h.dense(); di=h.di; W={k:v[di] for k,v in h.W.items()}; J=h.j
    B={'root':(None,(0,0,0),(0,.3,0)),'hips':('root',(0,1.36,0),J('spine03')),'chest':('hips',J('spine03')+V(0,.03,.02),J('neck01')),'head':('chest',J('neck02'),J('head','tail')),'jaw':('head',J('jaw'),J('jaw','tail')),'skirt':('hips',(0,1.15,0),(0,.2,0)),'veil':('head',(0,2.20,-.1),(0,1.5,-.5))}
    for s,S_ in(('.l','.L'),('.r','.R')): B['arm'+s]=('chest',J('upperarm01'+S_),J('lowerarm01'+S_)); B['fore'+s]=('arm'+s,J('lowerarm01'+S_),J('wrist'+S_)); B['hand'+s]=('fore'+s,J('wrist'+S_),J('finger3-1'+S_))
    e,er=h.eye('l'); ey=e[1]; hd=V(*B['head'][1]); print('olho relativo à cabeça',(e-hd).round(4),'raio',round(er,4),'| peito',np.round(B['chest'][1],3),'cabeça',hd.round(3))
    fc=h.v[h.F].mean(1); fn=h.normals()[h.F].mean(1); isb=h.G=='body'; lipm=np.maximum(h.mask('mouth/mouth-upperlip-volume-incr'),h.mask('mouth/mouth-lowerlip-volume-incr')); up=h.mask('mouth/mouth-upperlip-volume-incr')>.5; lw=h.mask('mouth/mouth-lowerlip-volume-incr')>.5
    chin=float(h.v[isb_v(h)][:,1][(np.abs(h.v[isb_v(h)][:,0])<.01)&(h.v[isb_v(h)][:,2]>e[2]-.03)&(h.v[isb_v(h)][:,1]<ey-.05)&(h.v[isb_v(h)][:,1]>ey-.18)].min()); nk=J('neck01')[1]; c=dict(chin=chin,mouth=(h.v[up][:,1].mean()+h.v[lw][:,1].mean())/2,low=h.v[lw][:,1].min(),nose=h.v[up][:,1].max()+.012,neck=nk-.01)
    sock=(np.hypot(np.abs(fc[:,0])-e[0],fc[:,1]-ey)<.018)&(fc[:,2]<e[2]); head=isb&(h.fw('head','jaw')>.5)&(fc[:,1]>nk); inn=inner|sock; ncy=(fc[:,1]<chin+.012)&(fc[:,2]<e[2]-.035)&(fn[:,1]>-.72); hm=head&~inn&~ncy; nm=head&~inn&ncy
    hand=isb&(h.fw('hand.l','hand.r')>.5); ny=h.B and 1.66; body=isb&~head&~hand&((fc[:,1]>ny)|(h.fw('arm.l','arm.r','fore.l','fore.r')>.4))
    flat=lambda u0,v0,du,dv,r:(lambda p,vt:np.stack([r[0]+r[2]*(vt[...,0]-u0)/du,r[1]+r[3]*(1-(vt[...,1]-v0)/dv)],-1)); ha=.58
    H=h.part(hm,(.33,)*3,sphere_uv((0,ey-.018,.030),(0,0,1,ha))); K=h.part(nm,(.33,)*3,neck_uv((0,0,-.005),nk-.01,ey-.05,(.775,.72,.22,.14))); D=h.part(body,(.33,)*3,flat(0,.60,.77,.38,(0,ha+.005,.77,.27))); Q=h.part(hand,(.33,)*3,flat(.36,0,.41,.205,(.0,.865,.60,.13)))
    A=Atlas(1024); [A.raster(q,{'lip':lipm[q.vi]}) for q in(H,K,D,Q)]; A.begin(); tips=[J(f'finger{f}-3{s}','tail') for f in '12345' for s in('.L','.R')]; paint(A,h,c,rng,tips); A.save(OUT+'bride'); parts=[H,K,D,Q,h.part(isb&inn&head,(.030,.008,.012))]
    for g,co in(('helper-upper-teeth',(.20,.175,.12)),('helper-lower-teeth',(.17,.145,.10)),('helper-tongue',(.06,.014,.02))): parts.append(h.part(None,co,group=g))
    for s in('.L','.R'): # garras
        for f in '12345': a,b=J(f'finger{f}-3{s}'),J(f'finger{f}-3{s}','tail'); d=unit(b-a); pn=unit(np.array([0,-1,.0])); parts.append(tube([b-d*.016,b+d*.006,b+d*.022-V(0,.003,0),b+d*.036-V(0,.011,0)],.0062,.0006,V(.30,.22,.16),n=6,m=6,bone='hand.'+s[1].lower()))
    # ---- corpete bordado, decote coração e mangas ombro a ombro
    arm=W['arm.l']+W['arm.r']+W['fore.l']+W['fore.r']+W['hand.l']+W['hand.r']; ty=nk-.150; top=lambda x:ty+.026*np.exp(-((np.abs(x)-.078)/.045)**2)-.030*np.exp(-(x/.030)**2)+.030*sstep(.10,.16,np.abs(x))
    T=Sculpt((-.25,1.28,-.20),(.25,ty+.10,.24),.0054,6); f=gaussian_filter(h.field(T,(arm<.5)&(h.dp[:,1]>1.15)&(h.dp[:,1]<nk+.05)),2.2); ax=np.abs(T.X); cin=.016*np.exp(-((T.Y-1.50)/.075)**2)
    zf=float(h.near(V(.07,ty-.06,.25))[0][2]); b=np.minimum(T.ell((.066,ty-.060,zf-.034),(.066,.068,.062)),T.ell((-.066,ty-.060,zf-.034),(.066,.068,.062))); g=f-.0100+cin; h_=np.clip(.5+.5*(b-g)/.03,0,1); g=b*(1-h_)+g*h_-.03*h_*(1-h_)
    T.add(np.maximum.reduce([g,T.Y-top(T.X),1.33-T.Y,ax-.20]),.001,IV*.92)
    for x in(-.105,-.055,.055,.105): T.add(np.maximum.reduce([g-.0035,np.abs(T.X-x*(1+1.0*np.clip(T.Y-1.50,0,1)))-.0036,-T.Z,T.Y-top(T.X)+.03,1.34-T.Y]),.003,IV*.85)
    T.bump(.0007,.007); q=T.mesh(7000,.10); h.skin(q,('chest','hips')); q.c[:,3]=0; q.uv=np.c_[5+np.arctan2(q.p[:,0],q.p[:,2])/(2*np.pi)*1.0,.02+.42*np.abs(((ty+.05-q.p[:,1])*2.6/.42)%2-1)].astype(np.float32); q.c[:,:3]=q.c[:,:3]*.5+IV*.5*q.c[:,:3].mean(1,keepdims=True)**.35; parts.append(q)
    def front(x,y,o=.0): p,n=h.near(V(x,y,.16)); return p+n*o,n
    lv=lambda p,d,n,r,bone,t=1.: parts.append(leaf(p,d,n,r,IV*t*rng.uniform(.85,1.15),bone,rng))
    for x in np.linspace(-.165,.165,27): # folhas do decote, viradas para fora
        y=float(top(x)); p,n=front(x,y,.020+.016*np.exp(-((abs(x)-.07)/.05)**2)); s=np.sign(x) or 1; lv(p,(s*.8,rng.uniform(-.25,.55),.25),n+V(0,.3,0),rng.uniform(.030,.046),'chest')
        if abs(x)<.13: lv(p-V(0,.012,0),(s*.45,-.9,.2),n,rng.uniform(.028,.042),'chest',.9)
    p,n=front(0,ty-.034,.030); parts+=rose(p,n+V(0,.15,0),.047,IV*1.12,rng,'chest')
    for a in(-2.5,-1.9,-1.2,1.2,1.9,2.5,3.14): lv(p-n*.006,(np.sin(a),np.cos(a),.15),n,.060,'chest')
    for i in range(22): # ramo que desce pelo centro até a saia
        y=ty-.085-.0165*i; x=.012*np.sin(i*1.3); p,n=front(x,y,.016); s=1 if i%2 else -1; lv(p,(s*rng.uniform(.5,1.1),-.8,.12),n,rng.uniform(.028,.046)*(1.15 if i>13 else 1),'chest' if y>1.42 else 'hips')
    for i in range(44): # cintura: folhas caindo em V sobre a saia
        a=2*np.pi*i/44; y=1.455-.050*max(0,np.cos(a))**3; p,n=h.near(V(np.sin(a)*.14,y,np.cos(a)*.14)); lv(p+n*.014,(n[0]*.55+rng.uniform(-.4,.4),-1,n[2]*.55),n,rng.uniform(.036,.058),'hips')
    sh,el,wr=(V(*B[k][1]) for k in('arm.l','fore.l','hand.l')); d=unit(el-sh); e1=unit(np.cross(d,V(0,0,1))); e2=np.cross(d,e1)
    for s in(-1,1):
        m=V(s,1,1); b='arm.'+('l' if s>0 else 'r')
        for c0,r0,r1,L in((.045,.060,.088,.095),(.030,.064,.098,.060)): # babado de renda
            nu,nv=25,6; P_=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)); tt=np.linspace(0,2*np.pi,nu)
            for jn,k_ in enumerate(np.linspace(0,1,nv)): r=(r0+(r1-r0)*k_)*(1+.10*k_*np.sin(tt*7)); P_[:,jn]=(sh+d*(c0+L*k_)+np.outer(np.cos(tt)*r,e1)+np.outer(np.sin(tt)*r,e2))*m; C[:,jn]=np.c_[np.outer(.72+.28*np.sin(tt*7),IV),np.zeros(nu)]; U[:,jn]=np.c_[2+tt/(2*np.pi)*2,np.full(nu,.45+.55*k_)]
            q=grid(P_,C,U,False,b); parts.append(q)
        for i in range(20): a=2*np.pi*i/20; o=e1*np.cos(a)+e2*np.sin(a); lv((sh+d*rng.uniform(.030,.055)+o*.064)*m,(d*.9+o*.5+V(.25*rng.normal(),.3*rng.normal(),0))*m,o*m,rng.uniform(.034,.052),b)
    # ---- coroa: rosas claras e ramos para cima
    for i in range(23):
        a=-2.7+5.4*i/22; p,n=h.near(V(np.sin(a)*.085,ey+.082+.014*np.cos(a),np.cos(a)*.105+.02)); o=unit(V(n[0],.55+n[1],n[2]))
        if i%2==0: parts+=rose(p+n*.020,o,rng.uniform(.022,.032),IV*1.15,rng,'head')
        for _ in range(3): lv(p+n*.014,o+V(*rng.normal(0,.55,3))+V(0,.35,0),n,rng.uniform(.026,.044),'head',1.1)
    # ---- cabelo ralo, longo, caindo sobre o rosto
    dp=h.dp; th=np.degrees(np.abs(np.arctan2(dp[:,0],dp[:,2]-.03))); ok=(W['head']>.5)&(dp[:,1]>ey+np.interp(th,[0,30,60,80,110,180],[.085,.080,.045,.010,-.02,-.05])); cand=dp[ok]
    for i in range(420): # escorre pelo crânio, repartido no meio, e despenca
        p,n=h.near(cand[rng.integers(len(cand))]); sd=1 if p[0]+rng.normal(0,.006)>0 else -1; pts=[p+n*.001]; ns=[n]; pos=p; back=sstep(.02,-.05,p[2])
        for k in range(14):
            g=V(sd*.75*(1-back),-1.0,-.45*(1-back)-.1); pos=pos+unit(g-n*(g@n)+1e-4)*.024; b,n=h.near(pos); pos=b; pts.append(b+n*(.0055+.004*min(k,2))); ns.append(n)
            if pos[1]<ey-.035+rng.uniform(-.02,.02): break
        q=pts[-1]; o=unit(V(q[0],0,q[2]-.03)); l=rng.uniform(.55,1.05); sw=rng.uniform(.10,.42); ph=rng.uniform(0,6.3)
        for f in(.2,.4,.6,.8,1.): pts.append(q+o*(.030*f+.05*f*f)+V(sd*sw*f*f*.9+.020*np.sin(ph+f*8)*f**.4,-l*f*(1-.18*sw),-.10*f+.016*np.cos(ph+f*7))); ns.append(o)
        ks=np.linspace(0,len(ns)-1,15).round().astype(int); parts.append(card(pts,rng.uniform(.007,.0145),HR*rng.uniform(.30,1.0),[ns[k] for k in ks],rng,n=15,bone={'head':0,'chest':.75},tip=.4))
    # ---- saia: fundo pregueado até o chão e camadas de renda rasgada em diagonal
    Y0=1.44; Rk=lambda y:.128+.36*(k:=np.clip((Y0-y)/Y0,0,1))+.05*k**.4+.26*k**6
    def sheet(nu,nv,y_top,hem,amp,fr,flare,U0,rep,ph,dark,lift):
        tt=np.linspace(0,2*np.pi,nu); P_=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)); fo=.62*np.sin(tt*fr+1.3*np.sin(tt*3+ph)+ph)+.38*np.sin(tt*(fr*2-3)+ph*2)
        for jn,k in enumerate(np.linspace(0,1,nv)):
            y=y_top+(hem-y_top)*k; r=Rk(y)+lift+flare*k**1.6+amp*(.25+.75*k)*fo*np.clip(Rk(y)/.5,.35,1.3); fl=np.clip(.055-y,0,.15); r=r+fl*1.25; y=np.maximum(y,.006+.012*(fo*.5+.5)*k); P_[:,jn]=np.c_[np.sin(tt)*r,y,np.cos(tt)*r-.02*(1-y/Y0)]; C[:,jn]=np.c_[np.outer((.50+.50*(fo*.5+.5))*(dark+(1-dark)*k**.7),IV),np.zeros(nu)]; U[:,jn]=np.c_[2+tt/(2*np.pi)*rep,np.full(nu,U0+(1-U0)*k)]
        q=grid(P_,C,U,False); w=np.clip((1.36-q.p[:,1])/1.15,0,1)*.9; q.W={'hips':1-w,'skirt':w}; q.n=-q.n; q.t=q.t[:,::-1]; q.n[:,1]=np.abs(q.n[:,1])*.6+.12; parts.append(q)
    th0=lambda nu:np.linspace(0,2*np.pi,nu)
    sheet(145,15,Y0,0*th0(145)-.02,.040,26,0,.30,6,.4,.62,0)
    for t in range(8):
        nu=97; tt=th0(nu); y0=1.445-.172*t; L=.34+.012*t; w=.34*np.sin(tt*2+t*2.4)+.24*np.sin(tt*3-t*1.7+1)+.14*np.sin(tt*7+t); hem=y0-L*(1+.62*w); sheet(nu,9,y0,hem,.024+.002*t,15+t,.030+.006*t,.26,max(2,round(2*np.pi*float(Rk(y0-.2))/.72)),t*1.9,.55,.010+.002*t)
    # ---- véu: folhas longas e transparentes, abertas para os lados
    yt=ey+.090
    for i in range(24):
        x=(i/23*2-1); s=np.sign(x); p=V(x*.088,yt-.05*x*x,-.030-.035*(1-x*x)); l=rng.uniform(.75,1.35); sp=x*.80+rng.uniform(-.12,.12); parts.append(strip([p,p+V(x*.11,-.03,-.10),p+V(sp*.42,-.20*l,-.20*l),p+V(sp*.80,-.50*l+rng.uniform(-.1,.1),-.34*l),p+V(sp*1.0,-.95*l+rng.uniform(-.15,.2),-.42*l)],rng.uniform(.06,.125),VL,(1,rng.uniform(-.3,.3),.1),n=16,m=5,cup=.35,rng=rng,bone={'head':0,'veil':1.0},tip=.55))
    R7=np.random.default_rng(21); sp=[(V(R7.normal(0,.22),R7.uniform(.35,1.35)),R7.uniform(.03,.11),R7.uniform(1.3,3.2),R7.uniform(.55,.95)) for _ in range(15)] # respingos que escorrem
    for q in parts:
        if q.uv2 is not None or q.c[:,3].max()>.9 and len(q.p)>600: continue
        x,y,z=q.p.T; fr=sstep(-.02,.06,z); b=.86*np.exp(-((x-.012*np.sin(y*9))/(.040+.085*np.clip(1.80-y,0,1)))**2)*fr*sstep(.70,1.60,y)*(y<nk); b=np.maximum(b,.66*sstep(.30,.0,y+.09*np.sin(np.arctan2(x,z)*5)+.05*np.sin(np.arctan2(x,z)*13)))
        for c_,r,el_,a_ in sp: dy=y-c_[1]; b=np.maximum(b,a_*np.exp(-((x-c_[0])/r)**2-(dy/(r*np.where(dy<0,el_,.8)))**2)*fr)
        q.uv2=np.c_[-2-np.clip(b,0,1),y*0].astype(np.float32)
    export(OUT+'bride.glb',parts,B)
def isb_v(h):
    if not hasattr(h,'_bv'): h._bv=np.unique(h.F[h.G=='body'])
    return h._bv
if __name__=='__main__': lace(OUT+'lace.png'); bride()
