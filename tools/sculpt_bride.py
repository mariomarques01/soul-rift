"""A Noiva Amaldiçoada: cadáver anatômico, grito, pele com veias, vestido e véu em farrapos."""
from human import *
from sculpt_hunter import hmap,mouth_in
from sculpt_entities import rose
OUT='assets/spectres/'; M='macrodetails/'; E_='expression/units/caucasian/'
SK=V(.43,.44,.46); IV=V(.36,.325,.255); VL=V(.40,.385,.35); HR=V(.36,.365,.38)
T0={M+'caucasian-female-young':.55,M+'caucasian-female-old':.45,M+'universal-female-young-minmuscle-minweight':.55,M+'universal-female-old-minmuscle-minweight':.45,'head/head-fat-decr':.9,'head/head-oval':.3,'nose/nose-scale-horiz-decr':.3,'mouth/mouth-scale-horiz-decr':.25,'neck/neck-scale-horiz-decr':.4,'forehead/forehead-temple-decr':.5}
for q in 'lr': T0.update({f'cheek/{q}-cheek-volume-decr':1.,f'cheek/{q}-cheek-bones-incr':.8,f'cheek/{q}-cheek-inner-decr':.8,f'eyes/{q}-eye-scale-incr':.35,f'eyes/{q}-eye-push1-in':.4,f'armslegs/{q}-hand-fingers-length-incr':1.1,f'armslegs/{q}-hand-fingers-diameter-decr':1.,f'armslegs/{q}-hand-scale-incr':.5})
T1=dict(T0); T1.update({E_+'mouth-open':1.15,E_+'eye-left-opened-up':.9,E_+'eye-right-opened-up':.9,E_+'eyebrows-left-inner-up':.9,E_+'eyebrows-right-inner-up':.9,E_+'mouth-depression-retraction':.35,E_+'nose-compression':.5})
def bmap(b): return 'jaw' if b=='jaw' or b.startswith('tongue') else hmap(b) if not any(b.startswith(k) for k in('upperleg','lowerleg','foot','toe')) else 'hips'

def paint(A,h,c,rng,tips):
    e=h.eye('l')[0]; ex,ey,ez=e; P=A.P; X,Y,Z=P[...,0],P[...,1],P[...,2]; ax=np.abs(X); face=sstep(ez-.07,ez-.03,Z)*(Y>c['chin']-.03); G=lambda cx,cy,rx,ry:np.exp(-((ax-cx)/rx)**2-((Y-cy)/ry)**2)*face
    n1,n2,n3=A.noise(2),A.noise(9),A.noise(30); A.c[:]=SK*(1+.06*n1+.09*n2+.10*n3)[...,None]; A.tint(np.clip(.22*n3+.05,0,.3),V(.24,.27,.25)); A.r[:]=.50+.06*n2; A.h+=.00006*n1+.00012*A.noise(4)
    # veias: cristas de ruído em 3D, contínuas entre as ilhas do mapa
    R=np.random.default_rng(7); N=[gaussian_filter(R.standard_normal((72,)*3),s) for s in(1.6,2.6)]; smp=lambda q,k,w:map_coordinates(k,[(q[...,i]*w+20)%70 for i in range(3)],order=3)
    v=sum(np.exp(-(smp(P,N[i]/N[i].std(),w)/.055)**2)*a for i,w,a in((0,85,.8),(1,60,1.)));reg=.30+.55*np.clip(n3,0,1)+.35*(Y<c['chin']); v=np.clip(v*reg,0,1); A.tint(.38*v,V(.16,.15,.24)); A.h+=.00022*v
    # órbitas fundas, faces encovadas, nariz e lábios necrosados
    A.tint(.93*np.clip(1.5*G(ex,ey-.002,.021,.018),0,1),V(.060,.038,.050)); A.tint(.60*G(ex+.002,ey-.018,.025,.020),V(.14,.085,.11)); A.tint(.55*G(.043,c['mouth']+.012,.013,.030),V(.13,.095,.12)); A.tint(.35*G(0,c['nose']-.004,.012,.008),V(.15,.08,.10)); A.tint(.35*G(0,ey+.03,.012,.02),V(.20,.17,.21))
    sc=sstep(-.004,.010,Y-ey-np.interp(np.degrees(np.abs(np.arctan2(X,Z-.03))),[0,30,60,80,110,180],[.085,.080,.045,.010,-.02,-.05])); A.tint(.75*sc,V(.14,.14,.155))
    lip=np.clip(A.x['lip']*2.4-.3,0,1); A.tint(.85*lip,V(.105,.030,.040)); A.r-=.20*lip; A.h-=.00022*lip*(np.abs(np.sin(X*2400+n2))<.35)
    S_=lambda x,y:h.surf(x,y)
    for s in(-1,1): # lágrimas negras e rachaduras
        for k in range(4):
            x=s*(ex-.008+.0055*k); y=ey-.010; L=rng.uniform(.03,.075); q=[S_(x+s*(.0009*i+.0005*np.sin(i*.9+k)),y-L*i/6) for i in range(7)]; A.stroke(q,rng.uniform(.0014,.0026),V(.035,.020,.028),.80)
        for k in range(3): x=s*rng.uniform(.012,.05); y=ey+rng.uniform(.03,.07); q=[S_(x,y)]; 
        for k in range(4):
            x,y=s*rng.uniform(.01,.05),ey+rng.uniform(.028,.075); a=rng.uniform(0,6.28); q=[]
            for i in range(7): q.append(S_(x,y)); a+=rng.normal(0,.55); x+=.0052*np.cos(a); y+=.0052*np.sin(a)
            A.stroke(q,.00095,V(.06,.04,.055),.85,-.0006)
    d=(-.0145+c['mouth'])-Y; A.tint(.65*np.clip(G(0,c['low']-.012,.016,.016)*(.6+.5*n2),0,1),V(.10,.02,.028)) # sangue seco no queixo
    chest=(Y<c['neck'])*(ax<.16); rib=np.sin((Y-.35*ax)*175); A.tint(.30*chest*(rib<-.2)*sstep(.012,.03,ax),V(.16,.14,.18)); A.h+=.0006*chest*rib*(ax<.11)
    for t in tips: D=np.linalg.norm(P-t,axis=2); A.tint(.9*sstep(.075,.018,D),V(.045,.032,.042))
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
    h.pose(P); h.collapse(bmap); h.dense(); di=h.di; W={k:v[di] for k,v in h.W.items()}; J=h.j
    B={'root':(None,(0,0,0),(0,.3,0)),'hips':('root',(0,1.12,0),J('spine03')),'chest':('hips',J('spine03')+V(0,.03,.02),J('neck01')),'head':('chest',J('neck02'),J('head','tail')),'jaw':('head',J('jaw'),J('jaw','tail')),'skirt':('hips',(0,.85,0),(0,.2,0)),'veil':('head',(0,1.98,-.1),(0,1.3,-.5))}
    for s,S_ in(('.l','.L'),('.r','.R')): B['arm'+s]=('chest',J('upperarm01'+S_),J('lowerarm01'+S_)); B['fore'+s]=('arm'+s,J('lowerarm01'+S_),J('wrist'+S_)); B['hand'+s]=('fore'+s,J('wrist'+S_),J('finger3-1'+S_))
    e,er=h.eye('l'); ey=e[1]; hd=V(*B['head'][1]); print('olho relativo à cabeça',(e-hd).round(4),'raio',round(er,4),'| peito',np.round(B['chest'][1],3),'cabeça',hd.round(3))
    fc=h.v[h.F].mean(1); fn=h.normals()[h.F].mean(1); isb=h.G=='body'; lipm=np.maximum(h.mask('mouth/mouth-upperlip-volume-incr'),h.mask('mouth/mouth-lowerlip-volume-incr')); up=h.mask('mouth/mouth-upperlip-volume-incr')>.5; lw=h.mask('mouth/mouth-lowerlip-volume-incr')>.5
    chin=float(h.v[isb_v(h)][:,1][(np.abs(h.v[isb_v(h)][:,0])<.01)&(h.v[isb_v(h)][:,2]>e[2]-.03)&(h.v[isb_v(h)][:,1]<ey-.05)&(h.v[isb_v(h)][:,1]>ey-.18)].min()); nk=J('neck01')[1]; c=dict(chin=chin,mouth=(h.v[up][:,1].mean()+h.v[lw][:,1].mean())/2,low=h.v[lw][:,1].min(),nose=h.v[up][:,1].max()+.012,neck=nk-.01)
    sock=(np.hypot(np.abs(fc[:,0])-e[0],fc[:,1]-ey)<.018)&(fc[:,2]<e[2]); head=isb&(h.fw('head','jaw')>.5)&(fc[:,1]>nk); inn=inner|sock; ncy=(fc[:,1]<chin+.012)&(fc[:,2]<e[2]-.035)&(fn[:,1]>-.72); hm=head&~inn&~ncy; nm=head&~inn&ncy
    hand=isb&(h.fw('hand.l','hand.r')>.5); ny=h.B and 1.30; body=isb&~head&~hand&((fc[:,1]>ny)|(h.fw('arm.l','arm.r','fore.l','fore.r')>.4))
    flat=lambda u0,v0,du,dv,r:(lambda p,vt:np.stack([r[0]+r[2]*(vt[...,0]-u0)/du,r[1]+r[3]*(1-(vt[...,1]-v0)/dv)],-1)); ha=.58
    H=h.part(hm,(.33,)*3,sphere_uv((0,ey-.018,.030),(0,0,1,ha))); K=h.part(nm,(.33,)*3,neck_uv((0,0,-.005),nk-.01,ey-.05,(.775,.72,.22,.14))); D=h.part(body,(.33,)*3,flat(0,.60,.77,.38,(0,ha+.005,.77,.27))); Q=h.part(hand,(.33,)*3,flat(.36,0,.41,.205,(.0,.865,.60,.13)))
    A=Atlas(1024); [A.raster(q,{'lip':lipm[q.vi]}) for q in(H,K,D,Q)]; A.begin(); tips=[J(f'finger{f}-3{s}','tail') for f in '12345' for s in('.L','.R')]; paint(A,h,c,rng,tips); A.save(OUT+'bride'); parts=[H,K,D,Q,h.part(isb&inn&head,(.030,.008,.012))]
    for g,co in(('helper-upper-teeth',(.20,.175,.12)),('helper-lower-teeth',(.17,.145,.10)),('helper-tongue',(.06,.014,.02))): parts.append(h.part(None,co,group=g))
    for s in('.L','.R'): # garras
        for f in '12345': a,b=J(f'finger{f}-3{s}'),J(f'finger{f}-3{s}','tail'); d=unit(b-a); pn=unit(np.array([0,-1,.0])); parts.append(tube([b-d*.016,b+d*.006,b+d*.022-V(0,.003,0),b+d*.036-V(0,.011,0)],.0062,.0006,V(.05,.04,.045),n=6,m=6,bone='hand.'+s[1].lower()))
    # ---- corpete rendado, colado ao corpo
    arm=W['arm.l']+W['arm.r']+W['fore.l']+W['fore.r']+W['hand.l']+W['hand.r']; T=Sculpt((-.24,1.10,-.19),(.24,1.68,.22),.0052,6); f=gaussian_filter(h.field(T,(arm<.5)&(h.dp[:,1]>1.0)&(h.dp[:,1]<1.8)),2.0); ax=np.abs(T.X); ty=nk-.175; top=ty+.030*np.cos(T.X*24)*(T.Z>0)+.05*sstep(.08,.15,ax)
    cin=.012*np.exp(-((T.Y-1.27)/.07)**2); lace=np.sin(T.X*78+np.sin(T.Y*55)*1.5)*np.sin(T.Y*70); g=f-.0095+cin-.0016*lace; T.add(np.maximum.reduce([g,T.Y-top,1.14-T.Y,ax-.19]),.001,IV); m=np.abs(T.f)<.03; T.c=np.where(m[...,None],IV*(1+.28*lace[...,None]),T.c)
    for x in(-.10,-.052,0,.052,.10): T.add(np.maximum.reduce([f-.0135+cin,np.abs(T.X-x*(1+1.1*np.clip(T.Y-1.27,0,1)))-.0042,-T.Z,T.Y-top+.01,1.15-T.Y]),.003,IV*.8)
    for k in range(9): y=1.20+k*.030; [T.add(np.maximum.reduce([np.abs(T.Z-T.X*0)-9,T.cap((-s*.014,y,.10),(s*.014,y+.022,.10),.0028)*0+np.maximum(np.abs((T.Y-y-.011)-s*T.X*.8)-.0026,ax-.016),f-.0165+cin,-T.Z]),.001,IV*.62) for s in(-1,1)]
    T.bump(.0006,.006); T.c*=np.clip(1+.16*T.noise(.05),.55,1.3)[...,None]; q=T.mesh(8000,.12); h.skin(q,('chest','hips')); parts.append(q); up_y=lambda a:(lambda p:p)(a)
    # ---- rosas: coroa e decote
    for i in range(17): a=-2.6+5.2*i/16; p0=V(np.sin(a)*.085,ey+.082+.012*np.cos(a),np.cos(a)*.105+.02); p,n=h.near(p0); parts+=rose(p+n*.020,(n[0],.35+n[1],n[2]),rng.uniform(.026,.038),IV*1.05,rng,'head')
    for i in range(15): a=-1.45+2.9*i/14; x=np.sin(a)*.150; p0=V(x,ty+.030*np.cos(x*24)+.05*float(sstep(.08,.15,abs(x))),np.cos(a)*.12+.02); p,n=h.near(p0); parts+=rose(p+n*.014,(n[0],.25,n[2]),rng.uniform(.021,.033),IV,rng,'chest')
    # ---- cabelo ralo, longo, caindo sobre o rosto
    dp=h.dp; th=np.degrees(np.abs(np.arctan2(dp[:,0],dp[:,2]-.03))); ok=(W['head']>.5)&(dp[:,1]>ey+np.interp(th,[0,30,60,80,110,180],[.085,.080,.045,.010,-.02,-.05])); cand=dp[ok]
    for i in range(300): # escorre pelo crânio, repartido no meio, e despenca
        p,n=h.near(cand[rng.integers(len(cand))]); sd=1 if p[0]+rng.normal(0,.006)>0 else -1; pts=[p+n*.001]; ns=[n]; pos=p; back=sstep(.02,-.05,p[2])
        for k in range(14):
            g=V(sd*.75*(1-back),-1.0,-.45*(1-back)-.1); pos=pos+unit(g-n*(g@n)+1e-4)*.024; b,n=h.near(pos); pos=b; pts.append(b+n*(.0055+.004*min(k,2))); ns.append(n)
            if pos[1]<ey-.035+rng.uniform(-.02,.02): break
        q=pts[-1]; o=unit(V(q[0],0,q[2]-.03)); l=rng.uniform(.28,.75)
        for f in(.3,.65,1.): pts.append(q+o*(.018*f+.045*f*f)+V(rng.normal(0,.022)*f,-l*f,-.03*f)); ns.append(o)
        ks=np.linspace(0,len(ns)-1,12).round().astype(int); parts.append(card(pts,rng.uniform(.005,.0105),HR*rng.uniform(.22,.70),[ns[k] for k in ks],rng,n=12,bone={'head':0,'chest':.75},tip=.4))
    # ---- saia em camadas, com pregas fundas; farrapos e véu
    for L,(r0,r1,y0,y1,sd_) in enumerate([(.112,.62,1.20,.02,1),(.120,.60,1.205,.30,2),(.126,.47,1.21,.56,3)]):
        nu,nv=96,18; g=np.random.default_rng(sd_); t=np.linspace(0,2*np.pi,nu,endpoint=False); P_=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)); ln=1+.10*np.sin(t*4+sd_)+.09*g.standard_normal(nu)
        for j,k in enumerate(np.linspace(0,1,nv)):
            fo=.6*np.sin(t*13+1.2*np.sin(t*3+sd_))+.4*np.sin(t*23+sd_); r=(r0+(r1-r0)*(k**.72))*(1+.13*np.sqrt(k)*fo); P_[:,j]=np.c_[np.cos(t)*r,y0+(y1-y0)*(k**1.15)*np.clip(ln,.7,1.25),np.sin(t)*r-.08*k*k+.01]; s=.38+.62*(fo*.5+.5); C[:,j]=np.c_[np.outer(s*(1-.42*k)*(1-.10*(2-L)),IV),np.zeros(nu)]; U[:,j]=np.c_[t/(2*np.pi)*9,np.full(nu,.10+.90*k)]
        parts.append(grid(P_,C,U,True,{'hips':0,'skirt':.9}))
    for i in range(38): a=rng.uniform(0,6.28); o=V(np.cos(a),0,np.sin(a)); q=rng.uniform(.0,.5); p=o*(.135+q*.34)+V(0,1.18-q*.72,0); l=rng.uniform(.25,.55); parts.append(strip([p,p+o*.10+V(0,-.28*l,0),p+o*.18+V(0,-.65*l,0),p+o*.30+V(0,-l,-.05)],rng.uniform(.035,.08),IV,(-np.sin(a),0,np.cos(a)),n=9,rng=rng,bone={'hips':.3,'skirt':.9}))
    yt=ey+.098
    for i in range(17):
        x=(i/16*2-1); p=V(x*.088,yt-.05*x*x,-.035-.03*(1-x*x)); l=rng.uniform(.8,1.45); sp=x*.75+rng.uniform(-.15,.15); parts.append(strip([p,p+V(x*.10,-.05,-.14),p+V(sp*.5,-.24*l,-.34*l),p+V(sp*.95,-.45*l+rng.uniform(-.1,.14),-.62*l),p+V(sp*1.25,-.72*l+rng.uniform(-.15,.25),-.86*l)],rng.uniform(.055,.12),VL,(1,rng.uniform(-.3,.3),.1),n=16,m=5,cup=.35,rng=rng,bone={'head':0,'veil':1.0},tip=.55))
    sh,el,wr=(V(*B[k][1]) for k in('arm.l','fore.l','hand.l'))
    for s in(-1,1):
        b='.'+('l' if s>0 else 'r')
        for i in range(8): t=rng.uniform(.05,.9); p=(sh*(1-t)+el*t+V(0,-.02,-.01))*V(s,1,1); parts.append(strip([p,p+V(s*.02,-.10,-.06),p+V(s*.06,-.24,-.18),p+V(s*.12,-.36,-.34)],rng.uniform(.025,.045),VL,(.5*s,0,1),n=9,rng=rng,bone='arm'+b))
        for i in range(4): t=rng.uniform(.3,.9); p=(el*(1-t)+wr*t+V(0,-.015,0))*V(s,1,1); parts.append(strip([p,p+V(0,-.10,-.02),p+V(s*.02,-.22,-.06)],rng.uniform(.018,.03),VL,(.5*s,0,1),n=7,rng=rng,bone='fore'+b))
    export(OUT+'bride.glb',parts,B)
def isb_v(h):
    if not hasattr(h,'_bv'): h._bv=np.unique(h.F[h.G=='body'])
    return h._bv
if __name__=='__main__': bride()
