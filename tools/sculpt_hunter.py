"""O Hunter: corpo anatômico, rosto pintado com relevo, cabelo em mechas e roupa em camadas."""
from human import *
OUT='assets/spectres/'; SK=V(.42,.245,.170); GREY=V(.36,.365,.385)
def hmap(b):
    s='.'+b[-1].lower() if b[-2:] in('.L','.R') else ''; r=b.split('.')[0]
    for k,o in(('upperarm','arm'),('lowerarm','fore'),('wrist','hand'),('finger','hand'),('metacarpal','hand'),('upperleg','leg'),('lowerleg','shin'),('foot','foot'),('toe','foot')):
        if r.startswith(k): return o+s
    if r in('clavicle','shoulder01','spine01','spine02','breast','neck01'): return 'chest'
    if r in('spine03','spine04','spine05','root','pelvis'): return 'hips'
    return 'head'
M='macrodetails/'; E_='expression/units/caucasian/'
T_={M+'caucasian-male-young':.45,M+'caucasian-male-old':.55,M+'universal-male-young-maxmuscle-averageweight':.45,M+'universal-male-old-maxmuscle-averageweight':.30,M+'universal-male-old-maxmuscle-minweight':.25,
 'head/head-rectangular':.25,'chin/chin-width-incr':.25,'chin/chin-prominent-incr':.25,'chin/chin-bones-incr':.35,'nose/nose-hump-incr':.35,'nose/nose-scale-vert-incr':.12,'eyebrows/eyebrows-trans-down':.45,'eyebrows/eyebrows-trans-forward':.3,'mouth/mouth-upperlip-height-decr':.25,'mouth/mouth-lowerlip-volume-decr':.25,'mouth/mouth-angles-down':.15,
 E_+'eyebrows-left-down':.35,E_+'eyebrows-right-down':.35,E_+'eye-left-opened-up':.22,E_+'eye-right-opened-up':.22,E_+'mouth-compression':.15}
for q in 'lr': T_.update({f'cheek/{q}-cheek-bones-incr':.5,f'cheek/{q}-cheek-volume-decr':.45,f'eyes/{q}-eye-bag-incr':.3,f'eyes/{q}-eye-scale-decr':.1})

def face(A,h,rng):
    """Pele, olheiras, lábios, barba por fazer, sobrancelhas, rugas e a cicatriz."""
    e=h.eye('l')[0]; ex,ey,ez=e; P=A.P; X,Y,Z=P[...,0],P[...,1],P[...,2]; ax=np.abs(X); G=lambda cx,cy,rx,ry:np.exp(-((ax-cx)/rx)**2-((Y-cy)/ry)**2)*(Z>ez-.05)
    n1,n2,n3=A.noise(2.2),A.noise(9),A.noise(34); A.c[:]=SK*(1+.05*n1+.06*n2+.07*n3)[...,None]; yn=ey-.045; ym=ey-.073 # nariz, boca
    A.tint(.34*G(.040,ey-.032,.022,.020)+.42*G(0,yn,.017,.014)+.20*G(0,ey+.055,.05,.02),V(.44,.155,.115)); A.tint(.40*G(ex,ey-.014,.019,.0075)+.34*G(.014,ey+.002,.010,.013),V(.20,.085,.095)); A.tint(.30*G(ex,ey+.010,.018,.007),V(.24,.115,.09)); ear=(ax>.072)&(Z<ez-.05)&(np.abs(Y-ey+.01)<.045); A.tint(.35*ear,V(.42,.14,.11))
    lip=np.clip(A.x['lip']*2.2-.35,0,1); A.tint(.75*lip,V(.27,.105,.090)); A.r[:]=.52+.05*n2-.10*G(0,ey-.02,.018,.05)-.06*G(0,ey+.05,.05,.02)-.08*lip
    A.h+=.00007*n1*(1-lip)+.00004*A.noise(1.0); spot=gaussian_filter((rng.random(X.shape)>.9994).astype(float),1.6); A.tint(np.clip(spot*9,0,.35)*(Y>ey-.05),V(.20,.09,.06))
    vl=np.abs(np.sin(X*2600+n2*.8)); A.h-=.00010*lip*(1-vl)**2
    S=lambda x,y:h.surf(x,y)
    def crease(pts,w,d,op=.30): A.stroke([S(*p) for p in spline([(*p,0) for p in pts],14)[:,:2]],w,SK*V(.42,.34,.34),op,-d)
    for s in(-1,1): # pés de galinha, bolsas, sulcos
        for k in(-1,0,1): crease([(s*(ex+.0185),ey+.001+k*.003),(s*(ex+.026),ey+.002+k*.0065),(s*(ex+.034),ey-.001+k*.0105)],.0011,.00045)
        crease([(s*(ex-.014),ey-.0115),(s*ex,ey-.0185),(s*(ex+.015),ey-.0135)],.0014,.0005); crease([(s*(ex-.012),ey-.017),(s*(ex+.001),ey-.0265),(s*(ex+.016),ey-.021)],.0016,.00035,.16)
        crease([(s*.0165,yn+.002),(s*.0245,yn-.012),(s*.0285,ym-.001),(s*.028,ym-.012)],.0020,.0009,.34); crease([(s*.0055,ey+.026),(s*.0065,ey+.016),(s*.0060,ey+.008)],.0013,.0007,.34)
    for k,y in enumerate((ey+.046,ey+.0565,ey+.067)): crease([(-.040+.004*k,y+.0005),(-.020,y+.003),(0,y+.001),(.021,y+.0035),(.041-.004*k,y)],.0013,.0005,.22)
    crease([(-.015,ym-.0165),(0,ym-.0185),(.015,ym-.0165)],.0020,.0006,.25)
    # barba: sombra e fios curtos, grisalhos no queixo
    jaw=sstep(ey-.046,ey-.064,Y)*sstep(ey-.155,ey-.128,Y)*sstep(-.012+ez-.09,ez-.07,Z); side=sstep(.060,.070,ax)*sstep(ey+.02,ey-.01,Y)*(Z>ez-.085)*(Z<ez-.045); cheek=sstep(0,.014,(ey-.052)-Y+.55*(np.clip(ax-.030,0,1)))
    b=np.clip(jaw*np.where(ax<.022,1,cheek)+side,0,1)*(1-lip)*(1-.9*G(0,ym-.0125,.007,.004)); A.tint(.34*b,V(.13,.095,.085))
    yy,xx=np.nonzero((b>.25)&A.m&(rng.random(b.shape)<.115*b)); v=V(0,-1,.1)
    for k in range(2):
        gy=np.clip(yy+k,0,A.n-1); g=rng.random(len(yy)); chin=np.exp(-(X[yy,xx]/.018)**2)*.5+.22; c=np.where((g<chin)[:,None],V(.40,.39,.38),V(.055,.045,.042)); A.c[gy,xx]=A.c[gy,xx]*.35+c*.65; A.h[gy,xx]+=.00016
    for s in(-1,1): # sobrancelhas fio a fio
        for i in range(210):
            u=rng.random(); x=.0125+.041*u; y=ey+.0160+.0098*np.sin(min(u/.68,1+(u-.68)*1.6)*1.571); th=.0046*(1-.72*u**1.6); y+=rng.uniform(-th,th); L=rng.uniform(.006,.010); a=.95-1.05*u+rng.uniform(-.2,.2)-(y-ey-.022)*50; A.stroke([S(s*x,y),S(s*(x+L*np.cos(a)*.5),y+L*np.sin(a)*.5),S(s*(x+L*np.cos(a-.25)),y+L*np.sin(a-.25))],.00052,V(.045,.04,.04) if rng.random()<.76 else V(.25,.24,.24),.85,.00012)
        for u in np.linspace(-1,1,26): x=ex+.0135*u; y=ey+.0062*(1-u*u)**.5; # linha dos cílios
    sc=[S(.0265,ey+.040),S(.0300,ey+.026),S(.0325,ey+.015)]; sc2=[S(.0370,ey-.013),S(.0395,ey-.027),S(.0385,ey-.043)]
    for q in(sc,sc2): q=spline(q,10); A.stroke(q,.0030,V(.40,.17,.14),.55,.0); A.stroke(q,.0014,V(.56,.37,.31),.9,.00055)
    # couro cabeludo escuro sob o cabelo
    th=np.degrees(np.abs(np.arctan2(X,Z-.045))); A.tint(.88*sstep(-.006,.007,Y-hairline(th,ey)+.0025*n2)*(1-ear),V(.075,.072,.078))
def hairline(th,ey): return ey+np.interp(th,[0,14,32,48,62,78,92,104,125,180],[.072,.078,.088,.066,.036,-.004,-.002,-.030,-.075,-.088])

def hair(h,ey,rng):
    d=h.dp; sel=(h.W['head'][h.di]>.5); c=V(0,0,.045); th=np.degrees(np.abs(np.arctan2(d[:,0],d[:,2]-.045))); ok=sel&(d[:,1]>hairline(th,ey)+.002)&~((np.abs(d[:,0])>.074)&(d[:,1]<ey+.030)&(th>70)&(th<112)); I=np.nonzero(ok)[0]; out=[]; cand=d[I]; kept=[]; 
    for k in range(760): # amostragem espalhada
        q=cand[rng.integers(0,len(cand),12)]; kept.append(q[0] if not kept else q[np.argmax(cKDTree(np.array(kept)).query(q)[0])])
    for p in sorted(kept,key=lambda q:q[2]):
        q,n=h.near(p); t=np.degrees(np.abs(np.arctan2(q[0],q[2]-.045))); top=sstep(ey+.045,ey+.085,q[1]); front=.55*sstep(.06,.12,q[2])*top; L=(.040+.050*top+.018*front)*rng.uniform(.8,1.2); g=unit(V(q[0]*1.1+rng.normal(0,.12),-.95+1.05*top,-1.0)); 
        pts=[q-n*.0015];ns=[n]; pos=q.copy(); N=6; lift=(.0045+.010*top+.017*front)*rng.uniform(.6,1.25)
        for i in range(1,N):
            pos=pos+unit(g-n*(g@n)+1e-4)*L/(N-1); b,n=h.near(pos); u=i/(N-1); pos=b; pts.append(b+n*(lift*np.sin(np.pi*min(u*.62+.0,1))**.75+.002)+V(0,.010*front*np.sin(np.pi*u),0)); ns.append(n)
        v=rng.random(); col=GREY*(.20+.26*rng.random()+ (.26 if v>.82 else 0))*(1.0 if top>.5 else .62); out.append(card(pts,rng.uniform(.0045,.0085),col,ns,rng,n=N,tip=.45))
    return out

def hunter():
    rng=np.random.default_rng(12); CT=V(.098,.090,.104); VS=V(.058,.056,.066); LT=V(.085,.052,.034); PT=V(.040,.041,.050); BT=V(.042,.032,.027); GD=V(.36,.26,.12); ST=V(.20,.21,.24)
    h=Human(T_,1.83); h.v[:,1]+=.028; h.v[:,2]-=.012
    P={}
    for s,x in(('.L',1),('.R',-1)):
        P['upperarm01'+s]=((x*.20,-.98,-.03),'lowerarm01'+s); P['lowerarm01'+s]=((x*.045,-.97,.20),'wrist'+s); P['wrist'+s]=((x*.02,-.985,.12),'finger3-1'+s); P['upperleg01'+s]=((x*.055,-1,.0),'lowerleg01'+s); P['lowerleg01'+s]=((x*.02,-1,-.035),'foot'+s)
    w,a,b=h.j('wrist.R'),h.j('finger2-1.R'),h.j('finger5-1.R'); pn=unit(np.cross(a-w,b-w)); t=h.j('finger1-3.R','tail')-(a+b)/2; pn=pn if pn@(h.j('finger3-3.R','tail')-h.j('finger3-1.R'))>0 else -pn
    for s,x,c in(('.R',1,(62,82,48)),('.L',-1,(16,24,16))):
        q=V(x if x>0 else -1,1,1)*pn if x>0 else pn*V(-1,1,1)
        for f in '2345':
            for k in range(3): P[f'finger{f}-{k+1}{s}']=('curl',c[k]*(1+.06*(int(f)-3)),q)
        for k in(2,3): P[f'finger1-{k}{s}']=('curl',(34 if s=='.R' else 12),q)
    eyb=[h.eye(q) for q in 'lr']; h.pose(P); h.collapse(hmap); h.dense(); di=h.di; W={k:v[di] for k,v in h.W.items()}; J=h.j
    B={'root':(None,(0,0,0),(0,.3,0)),'hips':('root',J('root')+V(0,.0,.03),J('spine03')),'chest':('hips',J('spine03')+V(0,0,.02),J('neck01')),'head':('chest',J('neck02'),J('head','tail')),'coat':('hips',(0,1.03,-.02),(0,.4,-.12))}
    for s,S_ in(('.l','.L'),('.r','.R')): B['arm'+s]=('chest',J('upperarm01'+S_),J('lowerarm01'+S_)); B['fore'+s]=('arm'+s,J('lowerarm01'+S_),J('wrist'+S_)); B['hand'+s]=('fore'+s,J('wrist'+S_),J('finger3-1'+S_)); B['leg'+s]=('hips',J('upperleg01'+S_),J('lowerleg01'+S_)); B['shin'+s]=('leg'+s,J('lowerleg01'+S_),J('foot'+S_)); B['foot'+s]=('shin'+s,J('foot'+S_),J('foot'+S_,'tail'))
    print('punho direito',(h.v[h.F[h.fw('hand.r')>.9]].mean((0,1))-V(*B['hand.r'][1])).round(3),{k:np.round(v[1],3).tolist() for k,v in B.items() if k in('hand.r','fore.l','chest','head')})
    # ---- rosto
    e,er=h.eye('l'); ey=e[1]; c0=(0,ey-.010,.035); fc=h.v[h.F].mean(1); hm=(h.fw('head')>.5)|((fc[:,1]>ey-.235)&(np.abs(fc[:,0])<.13)&(h.fw('chest','head')>.9)); inner=mouth_in(h); big=(0,0,1,.875); uv=sphere_uv(c0,big)
    fn=h.normals()[h.F].mean(1); sock=np.hypot(np.abs(fc[:,0])-e[0],fc[:,1]-ey)<.017; sock&=fc[:,2]<e[2]+.0; inner|=sock; nkm=(fc[:,1]<ey-.108)&(fc[:,2]<e[2]-.030-.55*np.clip(fc[:,1]-(ey-.145),0,.05)*0)&(fn[:,1]>-.72); H=h.part(hm&~inner&~nkm,(.40,.40,.40),uv); NK=h.part(hm&~inner&nkm,(.40,.40,.40),neck_uv((0,0,-.005),ey-.24,ey-.06,(.14,.885,.85,.11))); lip=np.maximum(h.mask('mouth/mouth-upperlip-volume-incr'),h.mask('mouth/mouth-lowerlip-volume-incr')); A=Atlas(1024); A.raster(H,{'lip':lip[H.vi]}); A.raster(NK,{'lip':lip[NK.vi]}); A.begin(); face(A,h,rng); parts=[H,NK]
    er_=(.0,.878,.118); Rct=lambda k:(.004+.125*k,.879,.117)
    parts.append(h.part(hm&inner,(.055,.022,.020)))
    for k,(q,s) in enumerate((('l',1),('r',-1))): c,r=h.eye(q); parts.append(eyeball(c,r*.995,(s*.02,-.045,1),Rct(0),'head'))
    A.save(OUT+'hunter',((4,900,120),eye_tex(120,(.12,.20,.27),rng))); parts+=hair(h,ey,rng)
    # ---- luvas
    for s in '.l','.r': g=h.part(h.fw('hand'+s,'fore'+s)*(fc[:,1]<B['hand'+s][1][1]+.05)>.9,BT*1.1); g.p=g.p+g.n*.0028; cf=sstep(.0,.03,g.p[:,1]-B['hand'+s][1][1]); g.c[:,:3]*=(1-.35*cf)[:,None]; parts.append(drape(g,2.2))
    # ---- tronco em camadas
    arm=W['arm.l']+W['arm.r']+W['fore.l']+W['fore.r']+W['hand.l']+W['hand.r']; sy=J('upperarm01.L')[1]; nk=J('neck01')[1]; wy=1.055
    T=Sculpt((-.30,.93,-.235),(.30,nk+.115,.235),.0052,5); bf=h.field(T,(arm<.62)&(h.dp[:,1]>.8)&(h.dp[:,1]<nk+.16)); f1=gaussian_filter(bf,2.2); f2=gaussian_filter(bf,4.5); ax=np.abs(T.X); fr=T.Z>.0
    fold=np.sin((ax*.55+T.Y)*52+T.noise(.06)*1.7); T.add(np.maximum(f1-.009+.0016*fold*(T.Y<1.38),T.Y-(nk+.012)),.001,VS)
    band=lambda d,w,off,th:np.maximum.reduce([f1-off,-(f1-off+th),np.abs(d)-w])
    T.add(np.maximum(band(ax-.078-.10*np.clip(T.Y-1.30,0,1),.0135,.0185,.010),wy-T.Y),.002,LT); T.add(np.maximum(band(T.X*.78+(T.Y-1.27)*.62,.0115,.0215,.010),-T.Z),.002,LT*.8); T.add(band(T.Y-wy,.0200,.0215,.014),.002,LT*.9); T.add(np.maximum(band(T.Y-1.205,.0105,.0205,.010),-T.Z),.002,LT*.85)
    ed=np.interp(T.Y,[.95,1.06,1.25,1.42,1.52,1.60],[.112,.108,.092,.082,.066,.050])+.004*np.sin(T.Y*30); out=f2-.0315+.0042*np.sin((ax*.9+T.Y)*34+T.noise(.07)*2.2)*(T.Y<1.40)*.6; shell=np.maximum.reduce([out,-(out+.0135),np.where(fr,ed-ax,-9),T.Y-(nk+.004),ax-(.212+.006*np.sin(T.Y*40))]); T.add(shell,.001,CT); hem=np.maximum.reduce([np.abs(out-.0005)-.0022,np.where(fr,np.abs(ax-ed-.006)-.0028,9),T.Y-(nk-.03)]); T.add(hem,.002,CT*.7)
    lw=np.interp(T.Y,[1.10,1.20,1.36,sy-.028,sy-.012,sy-.006,nk+.01],[0,.018,.058,.088,.060,.074,.050]); lap=np.maximum.reduce([out-.0105,-(out-.0025),np.where(fr,np.maximum(ed-.006-ax,ax-ed-lw),9),1.12-T.Y,T.Y-(nk-.022)]); T.add(lap,.0015,CT*1.25)
    # gola alta aberta na frente
    nf=gaussian_filter(h.field(T,(h.dp[:,1]>nk-.06)&(h.dp[:,1]<nk+.17)&(np.abs(h.dp[:,0])<.10)&(arm<.1)),5); th=np.arctan2(ax,T.Z-.005); up=np.clip(T.Y-nk,0,.12); off=.026+.20*up; ht=nk+.040-.046*sstep(2.3,1.0,th)+.004*np.sin(th*7); col=np.maximum.reduce([np.abs(nf-off)-.0062,T.Y-ht,(nk-.050)-T.Y,.66+4.5*up-th]); T.add(col,.007,CT*1.1)
    for x,w in((-.128,.030),(.132,.026),(.083,.0)):
        if w: z=.0; zz=np.interp(x,[-.2,-.128,.132,.2],[.07,.112,.110,.07]); T.add(np.maximum.reduce([np.abs(T.X-x)-w,np.abs(T.Y-wy+.030)-.034,np.abs(T.Z-zz)-.022])-.006,.003,LT*1.15); T.add(np.maximum.reduce([np.abs(T.X-x)-w-.002,np.abs(T.Y-wy+.010)-.014,np.abs(T.Z-zz-.003)-.024])-.005,.002,LT*.85); T.add(T.ell((x,wy-.012,zz+.031),(.006,.006,.005)),.001,GD)
    zb=float(h.near(V(0,wy,.2))[0][2])+.021; T.add(np.maximum.reduce([np.abs(T.X)-.024,np.abs(T.Y-wy)-.021,np.abs(T.Z-zb)-.006])-.003,.002,GD); T.sub(np.maximum.reduce([np.abs(T.X)-.013,np.abs(T.Y-wy)-.011,np.abs(T.Z-zb-.010)-.006]),.002,GD*.25)
    T.add(np.maximum.reduce([out-.0045,-(out+.003),np.abs(T.Y-1.030)-.017,np.where(fr,ax-ed-9,-9),np.where(fr,ed+.03-ax,-9)]),.002,CT*.75)
    T.f=np.maximum(T.f,ax-(.214+.005*np.sin(T.Y*40)))
    T.bump(.0005,.009); q=T.mesh(13000,.07); h.skin(q,('chest','hips','head','arm')); parts.append(drape(q))
    # ---- mangas
    w=V(*B['hand.l'][1]); el=V(*B['fore.l'][1]); S=Sculpt((.10,w[1]-.005,-.13),(.40,sy+.10,.17),.0050,7); shp=V(*B['arm.l'][1])+V(-.015,.0,0); af=h.field(S,((W['leg.l']+W['hips'])<.3)&(h.dp[:,0]>.05)); tubo=np.minimum(S.cap(shp,el,.098,.082),S.cap(el,w,.082,.075)); f=gaussian_filter(af,3.2); k=np.exp(-((S.Y-el[1])/.075)**2)+.55*np.exp(-((S.Y-w[1]-.05)/.05)**2)+.25; d=np.sin(S.Y*78+S.X*30*np.sign(S.Z)+S.noise(.05)*2.4); off=.0165+.012*sstep(w[1]+.10,w[1]+.02,S.Y); g=f-off+.0052*d*k; g=np.maximum.reduce([g,w[1]+.018-S.Y,tubo]); S.add(g,.001,CT); cu=np.maximum.reduce([f-off-.004,-(f-off+.006),np.abs(S.Y-w[1]-.040)-.021]); S.add(cu,.002,CT*.72); S.sub(np.maximum(f-off+.010,S.Y-w[1]-.030),.001,CT*.3); S.bump(.0005,.008); q=S.mesh(4200,.07); h.skin(q,('chest','arm','fore','hand')); parts+=[drape(q),drape(q.mirror())]
    # ---- calças e botas
    L=Sculpt((-.005,-.004,-.16),(.28,1.09,.25),.0058,9); lf=h.field(L,(h.dp[:,0]>-.03)&(h.dp[:,1]<1.14)&(arm<.1)); f=gaussian_filter(lf,2.6); kn=J('lowerleg01.L'); k=np.exp(-((L.Y-kn[1])/.09)**2)+.6*np.exp(-((L.Y-.46)/.05)**2)+.35*np.exp(-((L.Y-.93)/.06)**2)+.15; d=np.sin(L.Y*62+(L.X-.1)*34*np.sign(L.Z+.01)+L.noise(.055)*2.1); L.add(np.maximum(f-.0125+.0048*d*k,.40-L.Y),.001,PT)
    kp=np.maximum.reduce([f-.0225,-(f-.008),((L.X-kn[0])/.055)**2+((L.Y-kn[1])/.075)**2-1,.01-L.Z]); L.add(kp,.004,LT*.8)
    bt=f-.0135+.0016*np.sin(L.Y*120+L.noise(.04)*2)*(L.Y<.20)*(L.Y>.06); L.add(np.maximum(bt,L.Y-.445),.001,BT); L.add(np.maximum.reduce([f-.021,-(f-.006),np.abs(L.Y-.432)-.016]),.003,BT*1.5)
    for y in(.36,.285,.205,.135): L.add(np.maximum.reduce([f-.0195,-(f-.008),np.abs(L.Y-y+.10*(L.Z-.01)*(y<.15))-.0085]),.002,BT*1.7); i=np.argmin(np.abs(L.Y[0,:,0]-y)); L.add(L.ell((kn[0]+.045,y,.045),(.010,.011,.010)),.002,ST)
    j=int((.052-L.lo[1])/L.vox); sole=np.maximum.reduce([np.repeat(f[:,j:j+1],L.Y.shape[1],1)-.0185,L.Y-.034,.001-L.Y]); L.add(sole,.003,V(.020,.019,.020)); L.sub(np.maximum.reduce([np.abs(L.Z-(J('foot.L')[2]+.012))-.016,L.Y-.014,np.abs(L.X-.1)-.2]),.004); L.bump(.0005,.008); q=L.mesh(5500,.07); h.skin(q,('hips','leg','shin','foot')); parts+=[drape(q),drape(q.mirror())]
    # ---- cauda: nasce no contorno do casaco, com pregas e forro
    iy=int((1.005-T.lo[1])/T.vox); sec=out[:,iy]; cz=-.005
    def rad(a): r=np.linspace(.06,.30,120); x=(np.sin(a)*r-T.lo[0])/T.vox; z=(cz+np.cos(a)*r-T.lo[2])/T.vox; v=map_coordinates(sec,[x,z],order=1,mode='nearest'); i=np.argmax(v>0); return r[i] if v.max()>0 else .2
    a0=.62
    for s in(-1,1):
        nu,nv=40,18; tt=np.linspace(a0,np.pi+.06,nu)*s; R0=gaussian_filter(np.array([rad(a) for a in tt]),1.2); P_=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)); fo=.6*np.sin(np.abs(tt)*9+.6)+.4*np.sin(np.abs(tt)*17+1)
        for jn,k in enumerate(np.linspace(0,1,nv)):
            r=R0+.001+.115*k**1.1+.026*k**.7*fo; P_[:,jn]=np.c_[np.sin(tt)*r*1.03,1.025-.735*k-.03*k*np.abs(np.sin(tt)),cz+np.cos(tt)*r-.055*k*k]; sh=(.70+.42*(fo*.5+.5))*(1-.22*k); C[:,jn]=np.c_[np.outer(sh,CT*1.15),np.zeros(nu)]; U[:,jn]=np.c_[2+np.abs(tt),np.full(nu,.74*k)]
        g=grid(P_,C,U,False,{'hips':0,'coat':1.25}); parts.append(drape(g))
    export(OUT+'hunter.glb',parts,B); return h,B
def mouth_in(h): # o interior da boca é uma ilha própria no mapa UV
    u=h.vt[h.FT].mean(1); return (h.G=='body')&(u[:,0]>.755)&(u[:,1]<.14)
if __name__=='__main__': fabric(OUT+'fabric_n.png'); hunter()
