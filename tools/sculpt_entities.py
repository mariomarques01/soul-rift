import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from sculpt import *
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','spectres')+'/'
S1=lambda q:(-q[0],q[1],q[2])

def observer():
    cl=(.075,.062,.10); dk=(.022,.016,.032); sk=(.115,.10,.14); claw=(.05,.042,.065); rng=np.random.default_rng(4)
    sh=(.265,2.0,-.02); el=(.50,1.50,-.02); wr=(.60,1.06,.24)
    B={'root':(None,(0,0,0),(0,.3,0)),'hips':('root',(0,1.25,0),(0,1.45,0)),'chest':('hips',(0,1.55,0),(0,2.0,0)),'head':('chest',(0,2.14,.0),(0,2.6,0)),'tail':('hips',(0,1.0,0),(0,.3,-.1))}
    for s in 'lr':
        m=(lambda q:q) if s=='l' else S1; B['arm.'+s]=('chest',m(sh),m(el)); B['fore.'+s]=('arm.'+s,m(el),m(wr)); B['hand.'+s]=('fore.'+s,m(wr),m((.64,.72,.40)))
    # capuz e pescoço
    H=Sculpt((-.40,1.88,-.64),(.40,2.90,.40),.0075,2)
    H.add(H.ell((0,2.42,-.03),(.250,.300,.275)),.02,cl); H.add(H.cap((0,2.62,-.04),(.03,2.72,-.32),.17,.060),.10,cl); H.add(H.cap((.03,2.72,-.32),(.07,2.47,-.57),.062,.006),.06,cl); H.add(H.cap((-.10,2.22,-.05),(-.23,2.03,-.05),.12,.10),.06,cl); H.add(H.cap((.10,2.22,-.05),(.23,2.03,-.05),.12,.10),.06,cl)
    H.add(H.cap((0,2.27,.02),(0,2.02,-.01),.125,.19),.06,cl); H.add(H.cap((0,2.70,.10),(0,2.58,.245),.09,.035),.07,cl) # aba pontuda sobre o olho
    for k in range(5): y=2.24-k*.05; H.add(H.cap((-.13-k*.012,y+.02,.06),(.13+k*.012,y-.025,.085),.026,.022),.018,cl) # voltas de pano no pescoço
    a=np.arctan2(H.X,H.Z+.04); f=np.sin(a*15+H.Y*13*np.sign(H.X)+H.noise(.09,(1,2.5,1))*.9); H.f=H.f-.0060*np.sign(f)*np.abs(f)**.7*(np.abs(H.f)<.05)
    H.sub(H.ell((0,2.405,.24),(.215,.150,.20)),.022,dk); H.sub(H.ell((0,2.42,.03),(.19,.19,.19)),.02,dk)
    for s in(-1,1): H.add(H.cap((-.0,2.545,.215),(s*.19,2.42,.10),.019,.014),.02,sk); H.add(H.cap((0,2.285,.205),(s*.19,2.40,.10),.018,.014),.02,sk) # pálpebras
    H.bump(.0009,.007); parts=[H.mesh(9500,.15).to(['head','chest'])]
    # tronco seco, com faixas cruzadas
    T=Sculpt((-.40,1.05,-.24),(.40,2.14,.26),.008,5)
    T.add(T.ell((0,1.82,-.005),(.20,.235,.125)),.03,cl); T.add(T.cap((0,1.66,0),(0,1.28,0),.115,.085),.08,cl)
    for s in(-1,1):
        T.add(T.cap((s*.05,2.03,-.01),(s*.275,2.0,-.02),.075,.078),.05,cl); T.add(T.ell((s*.085,1.87,.085),(.085,.07,.045)),.03,cl)
        for k in range(5): y=1.80-k*.055; T.add(T.cap((s*.155,y+.03,.03),(s*.03,y-.02,.118-k*.006),.011,.008),.014,sk)
    for s,y0 in((1,1.98),(-1,1.94)): # faixas em X
        for k in range(3): T.add(T.cap((s*.21,y0-k*.055,.075),(-s*.12,y0-.42-k*.05,.105),.021,.017),.012,np.array(cl)*(1.25-.15*k))
    for k in range(5): y=1.43-k*.04; T.add(T.cap((-.105,y+.012,.045),(.105,y-.012,.05),.020,.018),.012,np.array(cl)*1.1)
    f=np.sin((T.X*.7+T.Y*.6+T.Z*.3)*85+T.noise(.05)*1.5); T.f=T.f-.0026*f*(np.abs(T.f)<.04); T.bump(.0008,.007); parts.append(T.mesh(9000).to(['hips','chest']))
    # braço: osso, tendão e cotovelo
    A=Sculpt((.17,.98,-.16),(.72,2.10,.34),.0065,7); A.add(A.ell(sh,(.085,.09,.085)),.02,cl); A.add(A.cap(sh,el,.058,.037),.03,cl); A.add(A.ell(el,(.050,.056,.052)),.02,sk); A.add(A.cap(el,wr,.043,.026),.02,sk); a,b=V(*el),V(*wr)
    for o in((.022,0,.012),(-.018,.0,.016),(.004,0,-.028)): A.add(A.cap(a+V(*o),b+V(*o)*.7,.016,.011),.008,np.array(sk)*1.15)
    for k in range(6): q=a+(b-a)*(.18+k*.07); A.add(A.cap(q+V(-.04,.012,.01),q+V(.04,-.014,.02),.014,.012),.010,cl) # bandagem
    A.bump(.0017,.009,(1,3,1),True); A.bump(.0006,.006); arm=A.mesh(4200).to(['chest','arm.l','fore.l','hand.l']); hd=hand(wr,(.10,-.80,.55),(-.75,.05,.45),(.45,.35,.75),1.42,sk,claw,flare=1.15,curl=1.05,sharp=1.35,faces=5600).to('hand.l')
    parts+=[arm,arm.mirror(),hd,hd.mirror()]
    # saia rasgada em camadas
    for L,(r0,r1,y0,y1,sd) in enumerate([(.10,.40,1.34,.06,1),(.118,.50,1.38,.30,2)]):
        nu,nv=72,16; g=np.random.default_rng(sd); th=np.linspace(0,2*np.pi,nu,endpoint=False); v=np.linspace(0,1,nv); P=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)); ln=1+.22*np.sin(th*3+sd)+.14*g.standard_normal(nu)
        for j,k in enumerate(v):
            fold=np.sin(th*11+1.5*np.sin(th*2))*.5+.5*np.sin(th*19+sd); r=(r0+(r1-r0)*k**1.25)*(1+.20*k*fold); P[:,j]=np.c_[np.cos(th)*r,y0+(y1-y0)*k*np.clip(ln,.6,1.35),np.sin(th)*r*.85-.16*k*k]; s=.45+.55*(fold*.5+.5); C[:,j]=np.c_[np.outer(s*(1-.3*k),cl)*1.25,np.zeros(nu)]; U[:,j]=np.c_[th/(2*np.pi)*8,np.full(nu,.12+.88*k)]
        parts.append(grid(P,C,U,True,{'hips':0,'tail':.9}))
    for i in range(16): # tiras soltas da cintura
        a=rng.uniform(0,6.28); p=V(np.cos(a)*.12,1.36-rng.uniform(0,.12),np.sin(a)*.1); o=V(np.cos(a),0,np.sin(a)); l=rng.uniform(.5,1.05); parts.append(strip([p,p+o*.10+V(0,-.3*l,0),p+o*.24+V(0,-.65*l,-.1),p+o*.40+V(rng.uniform(-.1,.1),-.95*l,-.25)],rng.uniform(.03,.075),cl,(-np.sin(a),0,np.cos(a)),rng=rng,bone={'hips':0,'tail':.9}))
    for s in(-1,1): # farrapos dos braços e ombros
        for i in range(6): t=rng.uniform(.0,1); p=V(*sh)*(1-t)+V(*el)*t; p=p*V(s,1,1)+V(0,-.02,-.03); l=rng.uniform(.28,.62); parts.append(strip([p,p+V(s*.03,-.3*l,-.07),p+V(s*.04,-.65*l,-.17),p+V(s*.10,-.95*l,-.30)],rng.uniform(.03,.055),cl,(.4*s,0,1),n=10,rng=rng,bone='arm.'+('l' if s>0 else 'r')))
        for i in range(4): p=V(s*rng.uniform(.06,.24),2.04,-.09); parts.append(strip([p,p+V(s*.03,-.22,-.10),p+V(s*.06,-.55,-.20),p+V(s*.12,-.95,-.36)],rng.uniform(.06,.10),cl,(1,0,0),rng=rng,bone='chest'))
    export(OUT+'observer.glb',parts,B)

def rose(c,n,r,col,rng,bone):
    c,n=V(*c),unit(V(*n)); s=unit(np.cross(n,V(.3,1,.2))); u=np.cross(n,s); o=[]
    for L,(k,rr,op) in enumerate([(5,1.,.95),(4,.72,.55),(3,.42,.2)]):
        for i in range(k):
            a=2*np.pi*i/k+L*.5+rng.uniform(-.2,.2); d=s*np.cos(a)+u*np.sin(a); t=np.cross(n,d); P=np.zeros((4,4,3)); C=np.zeros((4,4,4))
            for x in range(4):
                for y in range(4):
                    X=(x/3*2-1); Y=y/3; w=r*rr*.62*np.sin(np.pi*(.18+.62*Y))*(1-.1*Y); P[x,y]=c+d*(r*rr*Y*op*(1-.25*X*X))+t*X*w+n*(r*rr*(.15+Y*(1-op*.7)+.25*X*X*(1-op)-.25*op*Y*Y*Y)); C[x,y]=[*(np.array(col)*(.55+.85*Y)*(1-.08*L)),1]
            o.append(grid(P,C,np.zeros((4,4,2)),False,bone))
    return o

def bride():
    sk=(.37,.37,.39); sd=(.13,.105,.13); iv=(.36,.325,.255); vl=(.40,.385,.35); hr=(.36,.365,.38); dk=(.05,.012,.02); rng=np.random.default_rng(8)
    sh=(.155,1.635,-.01); el=(.335,1.385,-.02); wr=(.475,1.245,.20)
    B={'root':(None,(0,0,0),(0,.3,0)),'hips':('root',(0,1.12,0),(0,1.25,0)),'chest':('hips',(0,1.30,0),(0,1.62,0)),'head':('chest',(0,1.76,-.005),(0,2.05,0)),'jaw':('head',(0,1.89,.01),(0,1.79,.09)),'skirt':('hips',(0,.85,0),(0,.2,0)),'veil':('head',(0,1.98,-.1),(0,1.3,-.5))}
    for s in 'lr':
        m=(lambda q:q) if s=='l' else S1; B['arm.'+s]=('chest',m(sh),m(el)); B['fore.'+s]=('arm.'+s,m(el),m(wr)); B['hand.'+s]=('fore.'+s,m(wr),m((.55,1.2,.36)))
    # rosto: cadavérico, boca aberta
    H=Sculpt((-.13,1.66,-.15),(.13,2.13,.155),.0032,3); H.add(H.ell((0,1.985,-.018),(.083,.098,.103)),.01,sk); H.add(H.ell((0,1.91,.022),(.062,.095,.070)),.035,sk)
    for s in(-1,1):
        H.add(H.ell((s*.047,1.918,.055),(.022,.014,.022)),.022,sk); H.add(H.cap((s*.012,1.972,.083),(s*.056,1.976,.058),.0105,.009),.014,sk); H.add(H.cap((s*.060,1.895,.005),(s*.026,1.795,.048),.014,.011),.022,sk) # maçã, sobrancelha, mandíbula
        H.add(H.cap((s*.020,1.72,.0),(s*.008,1.66,.032),.012,.012),.02,sk)
    H.add(H.ell((0,1.787,.056),(.024,.016,.018)),.018,sk); H.add(H.cap((0,1.965,.080),(0,1.917,.099),.0075,.0105),.012,sk); H.add(H.cap((0,1.82,-.02),(0,1.66,-.02),.040,.046),.03,sk)
    for s in(-1,1): H.add(H.ell((s*.0105,1.913,.090),(.007,.0065,.009)),.006,sk); H.sub(H.ell((s*.0305,1.950,.079),(.0195,.0150,.022)),.014,sd); H.sub(H.ell((s*.055,1.868,.045),(.018,.034,.026)),.026,sd); H.sub(H.ell((s*.0068,1.908,.100),(.0032,.0036,.006)),.003,dk)
    H.sub(H.ell((0,1.846,.070),(.0205,.0375,.045)),.008,dk); H.sub(H.ell((0,1.850,.035),(.024,.032,.03)),.006,dk)
    for s in(-1,1): H.add(H.cap((0,1.8865,.085),(s*.0195,1.868,.070),.0042,.0035),.005,(.17,.07,.085)); H.add(H.cap((0,1.806,.080),(s*.0185,1.826,.068),.0045,.0035),.005,(.17,.07,.085)) # lábios
    for i in range(7): x=(i-3)*.0052; L=.0105 if i in(1,5) else .007; H.add(H.cap((x,1.882-.4*abs(x),.078-3*x*x*10),(x,1.882-.4*abs(x)-L,.078-3*x*x*10),.0024,.0011),.0008,(.50,.46,.36)); H.add(H.cap((x,1.811+.4*abs(x),.072-3*x*x*10),(x,1.818+.4*abs(x),.073-3*x*x*10),.0022,.0011),.0008,(.46,.42,.33))
    vein=np.abs(H.noise(.016))<.07; H.c=np.where((vein&(H.Y>1.70))[...,None],H.c*V(.72,.66,.82),H.c); H.bump(.0006,.005); parts=[H.mesh(13000,.12).to(['head','jaw'])]
    # pele: colo, ombros; corpete de renda
    T=Sculpt((-.25,1.0,-.17),(.25,1.76,.20),.0058,6); T.add(T.ell((0,1.50,-.01),(.135,.17,.088)),.02,sk); T.add(T.cap((0,1.64,-.02),(0,1.74,-.018),.050,.043),.04,sk)
    for s in(-1,1):
        T.add(T.cap((s*.03,1.645,-.01),(s*.155,1.635,-.01),.036,.044),.04,sk); T.add(T.cap((s*.012,1.632,.052),(s*.15,1.655,.015),.0095,.008),.014,sk); T.add(T.ell((s*.062,1.505,.066),(.060,.060,.050)),.03,sk)
        for k in range(3): T.add(T.cap((s*.015,1.595-k*.02,.070),(s*.09,1.605-k*.022,.055),.006,.004),.010,sk)
    T.add(T.cap((0,1.42,0),(0,1.17,.005),.100,.076),.06,iv); T.add(T.ell((0,1.10,0),(.125,.09,.105)),.06,iv); m=(T.Y<1.535+.02*np.cos(T.X*40)); lace=np.sin(T.X*70+np.sin(T.Y*50)*1.5)*np.sin(T.Y*64); d=np.where(m,.006+.0022*lace+.003*np.cos(T.X*58)*(T.Y<1.42),0); T.f=T.f-d; T.c=np.where((m&(T.Y>1.0))[...,None],V(*iv)*(1+.22*lace[...,None]),T.c); T.bump(.0009,.006); parts.append(T.mesh(8500,.18).to(['hips','chest']))
    A=Sculpt((.09,1.17,-.10),(.54,1.71,.27),.005,7); A.add(A.cap(sh,el,.039,.027),.03,sk); A.add(A.ell(sh,(.045,.046,.044)),.02,sk); A.add(A.ell(el,(.031,.032,.031)),.016,sk); A.add(A.cap(el,wr,.030,.0195),.02,sk); a,b=V(*el),V(*wr)
    for o in((.012,.006,0),(-.010,-.004,.008)): A.add(A.cap(a+V(*o),b+V(*o)*.7,.012,.008),.008,sk)
    v2=np.abs(A.noise(.018))<.06; A.c=np.where(v2[...,None],A.c*V(.70,.64,.82),A.c); A.bump(.001,.008); arm=A.mesh(2600,.12).to(['chest','arm.l','fore.l','hand.l']); hd=hand(wr,(.45,-.10,.85),(-.45,.55,.30),(.15,.85,-.1),.80,sk,(.12,.095,.11),flare=1.35,curl=.75,vox=.0048,faces=4600).to('hand.l'); parts+=[arm,arm.mirror(),hd,hd.mirror()]
    # coroa e decote de rosas secas
    for i in range(15): a=-2.5+5.0*i/14; p=V(np.sin(a)*.092,2.035+.012*np.cos(a),np.cos(a)*.105-.02); parts+=rose(p,(np.sin(a),.65,np.cos(a)),rng.uniform(.022,.034),iv,rng,'head')
    for i in range(13): a=-1.35+2.7*i/12; p=V(np.sin(a)*.150,1.545+.045*abs(np.sin(a))**2,np.cos(a)*.085+.030); parts+=rose(p,(np.sin(a),.35,np.cos(a)+.2),rng.uniform(.024,.036),iv,rng,'chest')
    for s in(-1,1): parts+=rose((s*.19,1.60,.02),(s,.4,.2),.045,iv,rng,'arm.'+('l' if s>0 else 'r'))
    # cabelo branco escorrido
    for i in range(64):
        a=rng.uniform(.75,5.53); a=a if rng.random()<.8 else rng.choice([.80,5.48]); rr=rng.uniform(.9,1.05); p=V(np.sin(a)*.084*rr,2.02+rng.uniform(-.02,.03),np.cos(a)*.10*rr-.02); o=V(np.sin(a),0,np.cos(a)); l=rng.uniform(.35,.85); f=.5 if np.cos(a)>.2 else 1.
        parts.append(tube([p,p+o*.030+V(0,-.16*l,-.01),p+o*.055+V(rng.uniform(-.02,.02),-.50*l,-.05*f),p+o*(.06+.10*rng.random())+V(rng.uniform(-.06,.06),-l,-.16*f)],rng.uniform(.0055,.010),.0012,np.array(hr)*rng.uniform(.5,1.05),n=10,m=4,bone={'head':0,'chest':.75}))
    # saia em camadas, com pregas fundas
    for L,(r0,r1,y0,y1,sd_) in enumerate([(.11,.62,1.14,.02,1),(.118,.60,1.15,.30,2),(.124,.47,1.16,.56,3)]):
        nu,nv=96,18; g=np.random.default_rng(sd_); th=np.linspace(0,2*np.pi,nu,endpoint=False); P=np.zeros((nu,nv,3)); C=np.zeros((nu,nv,4)); U=np.zeros((nu,nv,2)); ln=1+.10*np.sin(th*4+sd_)+.09*g.standard_normal(nu)
        for j,k in enumerate(np.linspace(0,1,nv)):
            fo=.6*np.sin(th*13+1.2*np.sin(th*3+sd_))+.4*np.sin(th*23+sd_); r=(r0+(r1-r0)*(k**.72))*(1+.13*np.sqrt(k)*fo); P[:,j]=np.c_[np.cos(th)*r,y0+(y1-y0)*(k**1.15)*np.clip(ln,.7,1.25),np.sin(th)*r-.08*k*k]; s=.38+.62*(fo*.5+.5); C[:,j]=np.c_[np.outer(s*(1-.38*k)*(1-.10*(2-L)),iv),np.zeros(nu)]; U[:,j]=np.c_[th/(2*np.pi)*9,np.full(nu,.10+.90*k)]
        parts.append(grid(P,C,U,True,{'hips':0,'skirt':.9}))
    for i in range(34): a=rng.uniform(0,6.28); o=V(np.cos(a),0,np.sin(a)); q=rng.uniform(.0,.5); p=o*(.13+q*.34)+V(0,1.13-q*.72,0); l=rng.uniform(.25,.55); parts.append(strip([p,p+o*.10+V(0,-.28*l,0),p+o*.18+V(0,-.65*l,0),p+o*.30+V(0,-l,-.05)],rng.uniform(.035,.08),iv,(-np.sin(a),0,np.cos(a)),n=9,rng=rng,bone={'hips':.3,'skirt':.9}))
    # véu: folhas largas rasgadas, voando para trás e para os lados
    for i in range(17):
        x=(i/16*2-1); p=V(x*.088,2.055-.05*x*x,-.055-.03*(1-x*x)); l=rng.uniform(.8,1.45); sp=x*.75+rng.uniform(-.15,.15); parts.append(strip([p,p+V(x*.10,-.05,-.14),p+V(sp*.5,-.24*l,-.34*l),p+V(sp*.95,-.45*l+rng.uniform(-.1,.14),-.62*l),p+V(sp*1.25,-.72*l+rng.uniform(-.15,.25),-.86*l)],rng.uniform(.055,.12),vl,(1,rng.uniform(-.3,.3),.1),n=16,m=5,cup=.35,rng=rng,bone={'head':0,'veil':1.0},tip=.55))
    for s in(-1,1):
        for i in range(5): t=rng.uniform(.1,.9); p=(V(*sh)*(1-t)+V(*el)*t)*V(s,1,1); parts.append(strip([p,p+V(s*.02,-.10,-.06),p+V(s*.06,-.24,-.18),p+V(s*.12,-.36,-.34)],rng.uniform(.025,.045),vl,(.5*s,0,1),n=9,rng=rng,bone='arm.'+('l' if s>0 else 'r')))
    export(OUT+'bride.glb',parts,B)

if __name__=='__main__':
    w=sys.argv[1:] or ['observer','bride']
    for k in w: globals()[k]()
