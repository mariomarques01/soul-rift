"""Sons realistas: gravações CC0 do acervo ESC-50 + modelo físico de disparo.
ESC50=caminho do clone; python3 tools/real_sfx.py [regex: grava só estes]. Recusa qualquer clipe que não seja CC0."""
import numpy as np, wave, os, re, sys
SR=44100; rng=np.random.default_rng(11); E=os.environ.get('ESC50','/home/user/karolpiczak/esc-50'); R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); OUT=R+'/assets/sfx/'
LIC={m[1]:m for m in re.finditer(r"- \[(.+?)\.ogg\]: clip derived from (.+?) \((http\S*?)\) by (.*?) \[(.+?)\]",open(E+'/LICENSE',encoding='utf8').read())}; used={}
n=lambda d:int(SR*d)
def clip(f,a=0.,b=5.,p=1.):
    """trecho a..b (s) tocado na velocidade p (p<1: mais grave e lento), nivelado"""
    k=re.sub(r'-\d+$','',f); assert LIC[k][5]=='CC0',(f,LIC[k][5]); used[k]=LIC[k]
    w=wave.open(f'{E}/audio/{f}.wav'); x=np.frombuffer(w.readframes(w.getnframes()),'<i2')/32768.; x=x[n(a):n(b)]
    x=np.interp(np.arange(0,len(x)-1,p),np.arange(len(x)),x); return fade(x/(np.abs(x).max()+1e-9))
def fade(x,a=.004,b=.02):
    x=np.array(x,float); k,j=min(len(x)//2,n(a)),min(len(x)//2,n(b)); x[:k]*=np.linspace(0,1,k); x[-j:]*=np.linspace(1,0,j); return x
def flt(x,lo=0,hi=0,q=3):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR)+1e-6; H=1.
    if hi: H=H/(1+(f/hi)**(2*q))**.5
    if lo: H=H/(1+(lo/f)**(2*q))**.5
    return np.fft.irfft(X*H,len(x))
def mix(d,*it):
    """(som, início s, ganho)"""
    y=np.zeros(n(d))
    for x,s,g in it: i=n(s); k=min(len(x),len(y)-i); y[i:i+k]+=x[:k]*g
    return y
noise=lambda d:rng.standard_normal(n(d)); dec=lambda d,tau:np.exp(-np.arange(n(d))/SR/tau)
def tone(f0,f1,d,c=1.): x=np.linspace(0,1,n(d)); return np.sin(2*np.pi*np.cumsum(f0*(f1/f0)**(x**c))/SR)
def room(x,t60=.9,wet=.3,size=1.,dark=3800,pre=.0):
    """sala: reflexões nas paredes + cauda que perde agudos com o tempo"""
    L=n(t60*1.1); ir=np.zeros(L)
    for _ in range(14): i=n(rng.uniform(.006,.055)*size); ir[min(i,L-1)]+=rng.choice([-1,1])*rng.uniform(.3,.9)*.018/(.01+i/SR)
    ta=rng.standard_normal(L); t=np.arange(L)/SR; e=10**(-3*t/t60); ta=flt(ta,90,dark)*e*.6+flt(ta,90,dark*.35)*10**(-3*t/(t60*1.3))*.9; ta*=np.minimum(1,t/.02); ir+=ta*.11; ir=np.r_[np.zeros(n(pre)),ir]
    N=len(x)+len(ir); w=np.fft.irfft(np.fft.rfft(x,N)*np.fft.rfft(ir,N),N); w/=np.abs(w).max()+1e-9; y=w*wet*np.abs(x).max(); y[:len(x)]+=x; return y
sat=lambda x,g:np.tanh(x*g)/np.tanh(g)
def save(name,x,g=.85,sr=32000):
    if len(sys.argv)>1 and not re.fullmatch(sys.argv[1],name): return
    x=flt(x,25); x=x/(np.abs(x).max()+1e-9)*g
    if sr!=SR: x=flt(x,0,sr*.45,8); x=np.interp(np.arange(0,len(x)-1,SR/sr),np.arange(len(x)),x)
    if not name.startswith('loop'):
        q=np.nonzero(np.abs(x)>.0025)[0]; x=x[:q[-1]+1]; k=min(len(x)//3,int(sr*.05)); x[-k:]*=np.linspace(1,0,k)**2
    with wave.open(OUT+name+'.wav','wb') as w: w.setparams((1,2,sr,0,'NONE','')); w.writeframes((x.clip(-1,1)*32767).astype('<i2').tobytes())
def click(f,d=.03): return sum(tone(a*rng.uniform(.96,1.04),a*.99,d)*dec(d,tau)*g for a,tau,g in((f,.006,1),(f*1.63,.004,.7),(f*2.41,.003,.5)))+flt(noise(d),2500)*dec(d,.0018)*.6

# ---- disparos: estalo supersônico, sopro do gás (curva de Friedlander), corpo grave, mecanismo e eco
def gun(big,seed):
    global rng; rng=np.random.default_rng(seed); D=1.1; k=1+big; t=np.arange(n(D))/SR
    cr=np.zeros(n(D)); m=n(.00035*k); cr[:2*m]=np.r_[np.linspace(0,1,m//3),np.linspace(1,-1,2*m-m//3)]; cr+=flt(noise(D),1800)*dec(D,.0035*k)*.55
    tp=.0016*k*1.6; bl=(1-t/tp)*np.exp(-t/tp)*1.6+flt(noise(D),140,3600/k**.6)*dec(D,.020*k)*.75+flt(noise(D),60,900)*dec(D,.055*k)*.55
    th=tone(128/k**.5,46/k**.3,D,.35)*dec(D,.045*k)*(.9+.5*big); real=flt(clip('5-160614-A-48',2.37,3.1,.82/k**.35),70,5200); real=real*np.exp(-np.arange(len(real))/SR/(.10*k))
    y=sat(mix(D,(cr,0,1.5),(bl,.0004,1.5),(th,.0006,1.),(real,.001,.8)),2.6)
    me=mix(D,(click(2300*rng.uniform(.95,1.05)),.048,.10),(click(1500),.083,.13)) if not big else mix(D,(click(900,.05),.30,.0),)
    return room(y+me,1.15 if big else .8,.42 if big else .33,1.3 if big else 1.,4200)
ring=lambda fs,d,tau:sum(tone(f,f*.998,d)*dec(d,tau*(.6+.8*rng.random()))*rng.uniform(.5,1) for f in fs)/len(fs)
def silver(big,seed):
    """disparo de prata: estalo seco, soco nos médios (o celular não toca grave), ferrolho, cápsula no chão e um fio de prata na cauda"""
    global rng; rng=np.random.default_rng(seed); D=1.5; k=1+.9*big; v=rng.uniform(.96,1.04)
    cr=flt(noise(D),1500,9500)*dec(D,.0028*k); cr[:n(.0006)]+=np.linspace(2.4,-1.6,n(.0006))
    punch=tone(520*v/k**.4,150/k**.3,D,.25)*dec(D,.030*k)+.6*tone(980*v/k**.4,310,D,.25)*dec(D,.016*k); sub=tone(118/k**.5,42/k**.3,D,.35)*dec(D,.075*k)
    gas=flt(noise(D),220,3000/k**.5)*dec(D,.034*k)+.55*flt(noise(D),90,850)*dec(D,.11*k); real=flt(clip('5-160614-A-48',2.37,3.1,.86/k**.3),110,6000); real=real*np.exp(-np.arange(len(real))/SR/(.13*k))
    y=sat(mix(D,(cr,0,1.5),(punch,.0004,1.15),(sub,.0006,1.1),(gas,.0008,1.25),(real,.001,.9)),3.2)
    y=room(y,1.5 if big else 1.1,.5 if big else .42,1.7 if big else 1.35,4800); y=mix(len(y)/SR+.3,(y,0,1.),(flt(y,250,2400),.118*k**.3,.13),(flt(y,250,1500),.205*k**.3,.07)) # eco do salão
    bolt=mix(.16,(click(1850*v,.05),0,.9),(flt(noise(.05),1500,7000)*np.hanning(n(.05)),.01,.14),(click(1250*v,.06),.052,1.)) if not big else mix(.5,(click(780,.07),.0,1.),(flt(noise(.1),500,4500)*np.hanning(n(.1)),.04,.25),(click(640,.08),.17,1.2))
    shell=mix(.5,*[(ring((4150*v,6230*v,7900*v) if not big else (1900*v,3100*v,4400*v),.16,.022),t,g) for t,g in((.0,1.),(.105,.55),(.17,.3),(.21,.16))])
    return mix(len(y)/SR,(y,0,1.),(bolt,.05 if not big else .33,.11 if not big else .15),(shell,.47+.05*rng.random() if not big else .82,.055),(ring((2637,3951,5274),1.1,.30)*np.minimum(1,np.arange(n(1.1))/SR/.03),.02,.05))
for i in range(3): save(f'shot_{i+1}',fade(silver(0,20+i)[:n(1.5)],.0001,.5),.96,44100); save(f'shotgun_{i+1}',fade(silver(1,40+i)[:n(2.3)],.0001,.8),.98,44100)
rng=np.random.default_rng(3); R0=gun(1,77)
met=lambda f,a,b,p:flt(clip(f,a,b,p),350)
save('reload',room(mix(.95,(click(1900,.05),.0,.7),(flt(noise(.09),900,6000)*np.sin(np.linspace(0,np.pi,n(.09))),.03,.10),(met('3-170312-A-31',.28,.42,.55),.07,.5),(flt(noise(.12),700,5000)*np.sin(np.linspace(0,np.pi,n(.12))),.36,.14),(click(1100,.06),.47,1.),(met('3-170312-A-31',.28,.42,.42),.47,.7),(flt(noise(.05),1200,7000)*np.linspace(0,1,n(.05)),.66,.16),(click(1700,.05),.70,.9),(click(1250,.05),.745,1.)),.35,.2),.6)
save('reload_shotgun',room(mix(1.5,*[(click(820*rng.uniform(.9,1.1),.06),.06+.24*i,.7) for i in range(4)],*[(flt(noise(.06),500,3500)*np.sin(np.linspace(0,np.pi,n(.06))),.02+.24*i,.12) for i in range(4)],(flt(noise(.11),500,4500)*np.linspace(.2,1,n(.11)),1.02,.25),(click(620,.08),1.12,1.),(flt(noise(.09),500,4500)*np.linspace(.2,1,n(.09)),1.2,.22),(click(760,.08),1.29,1.)),.4,.22),.65)
save('empty',room(mix(.2,(click(2100,.04),0,1)),.3,.15),.4)
# impactos
for i in range(3): save(f'hit_{i+1}',room(sat(mix(.35,(flt(noise(.2),200,2600)*dec(.2,.016),0,1.),(tone(150,70,.2)*dec(.2,.035),0,.9),(flt(clip('2-158746-A-2',.5+.4*i,.9+.4*i,.9),200,2500),.01,.35)),1.6),.4,.2),.6)
save('crit',room(mix(.7,(flt(clip('3-203371-A-39',0,.5,.9),1500),0,.5),(flt(noise(.3),150,3000)*dec(.3,.03),0,1.),(tone(170,50,.3)*dec(.3,.06),0,1.)),.6,.25),.65)
save('slash',mix(.5,(flt(noise(.3),500,7500)*np.sin(np.linspace(0,np.pi,n(.3)))**4,0,1.),(click(3400,.3)*0+tone(3900,3700,.3)*dec(.3,.07)*.05,.14,1.)),.6)
save('dodge',flt(mix(.5,(flt(noise(.32),180,1900)*np.sin(np.linspace(0,np.pi,n(.32)))**2,0,1.),(clip('1-223162-A-25',.1,.35,.9),.2,.35)),60),.5)
st=[('1-223162-A-25',.1,.36,1.),('1-223162-A-25',.1,.36,.86),('4-198962-A-25',2.34,2.66,1.05),('5-51149-A-25',.72,1.02,1.),('5-51149-A-25',2.36,2.68,.95)]
for i,(f,a,b,p) in enumerate(st): save(f'step_{i+1}',room(flt(clip(f,a,b,p),60,2600),.4,.14),.5)
save('hurt',room(mix(.8,(flt(clip('4-155650-A-24',.1,.45,.72),110,2600),.02,.8),(tone(110,50,.25)*dec(.25,.05),0,1.),(flt(noise(.2),150,1500)*dec(.2,.02),0,.8)),.4,.15),.8)
save('choke',room(mix(3.2,(flt(clip('3-146873-A-24',.1,1.,.82),150,3800),0,.7),(flt(clip('5-232816-A-23',.5,1.8,.9),150,3800),.55,.9),(flt(clip('1-63679-A-24',.1,.8,.8),150,3500),1.5,.7),(flt(clip('5-232816-A-23',4.0,5.,.85),150,3500),2.1,.9)),.5,.2),.8)
save('gasp',room(flt(clip('3-166125-A-23',1.2,2.3,1.),150,6000),.5,.18),.7)
# ---- vozes dos fantasmas
def ring(x,f,w=.5): return x*(1-w+w*np.sin(2*np.pi*f*np.arange(len(x))/SR))
def scream(i):
    a=[('5-151085-A-20',3.9,5.,.70),('3-151080-A-20',4.2,5.,.58),('4-185575-A-20',2.5,3.1,.56)][i]; b=[('3-233151-A-2',0,1.6,.78),('4-133047-A-5',1.3,1.9,.62),('1-260640-A-2',.15,2.,.72)][i]
    x=mix(2.3,(clip(*a),.02,1.),(clip(a[0],a[1],a[2],a[3]*.749),.0,.55),(clip(*b),.05,.8),(ring(clip(*b),73),.03,.5),(flt(noise(1.5),1500,7000)*np.sin(np.linspace(0,np.pi,n(1.5)))**2,0,.10)); return room(sat(x,2.4),2.1,.5,1.6,5200)
for i in range(3): save(f'scream_{i+1}',scream(i),.95)
growl=lambda p,g=1.:sat(mix(2.6,(flt(clip('5-261464-A-23',0,1.6,p),60,3200),0,1.),(flt(clip('2-158746-A-2',.5,1.8,p*.62),50,1500),.05,.7),(ring(flt(clip('2-52001-A-28',1.55,2.,p*.5),50,1200),31,.7),.1,.8)),2.+g)
save('growl',room(growl(.72),1.3,.35,1.3,3000),.85); save('roar',room(sat(mix(3.,(growl(.52,2),0,1.),(clip('3-233151-A-2',0,1.6,.42),.05,.9),(clip('5-156999-A-19',1.1,3.,.9),.0,.5),(tone(60,32,2.)*dec(2.,.7),0,.8)),2.2),2.2,.45,1.6,3600),.97)
save('breath',room(mix(2.6,(flt(clip('5-261464-A-23',0,1.3,.85),120,5000),0,.8),(flt(clip('5-235593-A-23',1.,2.,.75),200,5200),1.1,.8)),.5,.15),.75)
save('laugh',room(mix(3.2,(clip('5-259514-A-26',0,.75,.8),0,1.),(clip('1-72695-A-26',.35,1.5,.74),.75,.9),(clip('4-167571-A-26',.1,1.5,.9),.1,.35)),2.4,.6,1.8,3800),.8)
save('cry',room(flt(clip('3-151081-A-20',2.4,4.9,.62),150,3000),2.8,.9,2.,2600),.6)
save('ghost_die',room(sat(mix(2.6,(clip('3-151081-A-20',3.6,4.6,.5)*np.linspace(1,.2,n(2.)+50)[:len(clip('3-151081-A-20',3.6,4.6,.5))] if False else clip('3-151081-A-20',3.6,4.6,.52),0,1.),(clip('3-233151-A-2',.3,1.5,.5),.1,.5),(flt(noise(1.6),300,2400)*dec(1.6,.5),0,.18)),1.8)*np.r_[np.linspace(1,.15,n(2.6))],2.6,.65,1.8,3200),.8)
def voice(txt,f0,d,br=1.):
    """vogais por formantes: voz soprada (f0=0) ou cantada"""
    V=dict(a=(760,1250,2600),e=(480,1850,2550),i=(300,2250,3000),o=(460,850,2500),u=(330,750,2350),s=(5200,7000,8800)); L=n(d); y=np.zeros(L); T=np.arange(L)/SR; g=noise(d)*br if not f0 else sum(np.sin(2*np.pi*f0*k*T*(1)+rng.uniform(0,6)+2.2*np.sin(2*np.pi*5.1*T+rng.uniform(0,6))*k*.05)/k for k in range(1,26))+noise(d)*.12
    q=L//len(txt)
    for i,c in enumerate(txt):
        w=np.zeros(L); a,b=i*q,min(L,(i+1)*q+q//3); w[a:b]=np.sin(np.linspace(0,np.pi,b-a))**1.2; s=g*w; y+=sum(flt(s,f*.90,f*1.10,4)*h for f,h in zip(V[c],(1.,.7,.4)))*(.5 if c=='s' else 1)
    return y/(np.abs(y).max()+1e-9)
for i,(a,b) in enumerate((('sai','aiuesi'),('uoe','saiusa'),('isa','oesiau'))): save(f'whisper_{i+1}',room(mix(2.4,(voice(a,0,.8),.05,1.),(voice(b,0,1.35),.85,.9),(flt(clip('3-112557-A-23',2.5,3.1,.9),300,6000),1.9,.25)),1.2,.5,1.2,5200),.75)
# ---- sustos e casa
bow=sum(np.sign(tone(f,f*1.03,1.7))*rng.uniform(.5,1) for f in(587,622,659,698,932,988,1047,1397,1480))*np.minimum(1,np.arange(n(1.7))/SR/.01)*dec(1.7,.55); bow=flt(bow,400,6500)/9
for i,s in enumerate((0,2)): save(f'sting_{i+1}',room(sat(mix(2.5,(bow,0,.9),(clip('5-156999-A-19',1.12,2.6,1.2),0,.9),(tone(95,27,1.6,.4)*dec(1.6,.4),0,1.5),(clip('3-203371-A-39',0,.6,.8),.0,.35),(scream(s),.02,.9)),2.4),1.9,.35,1.5),.99)
save('creak',room(flt(clip('4-132839-A-33',0,2.6,.8),120,6000),1.3,.3,1.3),.6); save('door_slam',room(sat(mix(1.2,(flt(clip('2-118624-A-30',.46,.85,.7),40,5000),0,1.),(tone(85,38,.5,.5)*dec(.5,.09),0,1.1)),1.8),1.4,.4,1.5,2800),.9)
save('lock',room(sat(mix(1.4,(flt(clip('2-118624-A-30',.46,.85,.75),40,5000),0,1.),(tone(90,40,.5,.5)*dec(.5,.1),0,1.),(click(700,.1),.16,.6),(click(540,.1),.30,.6)),1.6),1.5,.4,1.5),.9)
save('knock',room(flt(clip('3-144510-A-30',0,.95,.8),50,4000),1.1,.35,1.3),.85); save('glass',room(clip('2-141563-A-39',.1,1.7,.95),.9,.25),.7)
save('slam',room(sat(mix(1.4,(clip('1-223162-A-25',.1,.4,.5),0,1.),(tone(95,30,.8,.4)*dec(.8,.16),0,1.4),(flt(noise(.5),60,1400)*dec(.5,.05),0,.9)),2.),1.5,.35,1.5,2600),.95)
save('bodyfall',room(sat(mix(.9,(clip('1-223162-A-25',.1,.4,.62),0,1.),(tone(90,40,.3)*dec(.3,.07),0,1.),(clip('4-198962-A-25',2.3,2.7,.7),.16,.7)),1.6),.7,.25,1.2,2400),.85)
# ---- poderes
save('burst',room(sat(mix(2.4,(clip('5-156999-A-19',1.1,3.3,.85),0,1.),(tone(80,24,2.,.4)*dec(2.,.5),0,1.3),(scream(1)[:n(1.4)],.0,.25)),1.8),2.,.4,1.6,3000),.95)
save('teleport',room(mix(1.,(flt(noise(.3),300,7000)*np.linspace(0,1,n(.3))**3,0,.8),(tone(110,40,.5)*dec(.5,.1),.3,1.),(flt(noise(.4),200,3000)*dec(.4,.06),.3,.6)),1.1,.45,1.4),.7)
suck=flt(clip('5-117773-A-16',2.4,4.2,1.3),80,3500); suck=suck*np.linspace(.05,1,len(suck))**2
save('charge',mix(1.3,(suck,0,1.),(tone(55,120,1.2)*np.linspace(0,1,n(1.2))**2,0,.5)),.65)
save('push',room(sat(mix(1.5,(flt(noise(.16),200,4000)*np.linspace(0,1,n(.16))**2,0,.5),(tone(75,24,1.1,.4)*dec(1.1,.22),.16,1.6),(flt(noise(.6),50,1800)*dec(.6,.07),.16,1.)),2.),1.6,.4,1.6,2200),.95)
save('levitate',room(mix(3.,(flt(clip('5-117773-A-16',1.5,4.5,.9),60,1600)*np.hanning(len(clip('5-117773-A-16',1.5,4.5,.9))),0,.8),(voice('uuuuu',58,2.9),0,.7),(tone(38,62,2.9)*np.hanning(n(2.9)),0,.8)),1.8,.5,1.6,2400),.75)
bell=lambda f,d:sum(np.sin(2*np.pi*f*r*np.arange(n(d))/SR)*dec(d,tau)*g for r,tau,g in((.5,1.6,.5),(1,1.2,1),(1.183,.9,.6),(1.506,.7,.5),(2,.6,.7),(2.51,.35,.3),(3.01,.25,.25)))
choir=mix(3.2,*[(voice('aaaaaa',f,3.1)*np.sin(np.linspace(0,np.pi,n(3.1)))**.7,.02*i,.5) for i,f in enumerate((146.8,220,293.7,370))])
save('purify',room(mix(3.4,(choir,0,.9),(bell(293.7,2.6),.05,.35),(clip('1-48298-A-46',3.1,4.9,1.),.0,.25)),2.8,.5,2.,6000),.85); save('dome',room(mix(2.8,(bell(220,2.6),0,.8),(choir[:n(2.6)],.0,.6),(tone(70,40,1.,.5)*dec(1.,.25),0,.9)),2.6,.5,2.,6000),.85)
save('chain',room(mix(1.1,*[(click(rng.uniform(1700,3600),.07),.03+i*.055*rng.uniform(.7,1.3),rng.uniform(.4,1)) for i in range(16)]),.8,.3),.6)
save('capture',mix(2.2,(flt(clip('5-117773-A-16',2.,4.2,1.1),150,4500),0,.7),(voice('uouou',92,2.1),0,.6),(tone(90,240,2.1)*np.hanning(n(2.1)),0,.3)),.6)
save('portal',room(sat(mix(3.2,(flt(clip('5-117773-A-16',1.8,4.8,1.),50,4000)*np.hanning(len(clip('5-117773-A-16',1.8,4.8,1.))),0,1.),(tone(34,70,3.)*np.hanning(n(3.)),0,1.),(clip('5-156999-A-19',1.1,3.2,.6),.5,.4)),1.5),2.4,.5,1.8,3000),.9)
save('warp',room(sat(mix(3.6,(suck,0,1.2),(tone(40,420,1.5,2.5)*np.linspace(0,1,n(1.5))**2,0,.5),(tone(90,22,1.9,.35)*dec(1.9,.5),1.5,1.7),(clip('5-156999-A-19',1.12,3.2,.8),1.5,1.),(flt(clip('5-117773-A-16',2.,4.,.7),80,2500)*np.linspace(1,0,len(clip('5-117773-A-16',2.,4.,.7)))**2,1.5,.6)),1.8),2.4,.4,1.8,3600),.97)
hb=mix(.9,(tone(62,38,.2)*dec(.2,.05),0,1.),(flt(noise(.1),30,160)*dec(.1,.03),0,.5),(tone(70,44,.18)*dec(.18,.04),.22,.75)); save('heart',flt(hb,25,400),.9)
# ---- ambiente da mansão (emenda sem corte)
def loopify(x,f=2.): k=n(f); w=np.linspace(0,1,k); y=x[:-k].copy(); y[:k]=x[:k]*np.sqrt(w)+x[-k:]*np.sqrt(1-w); return y
W=lambda f,p:clip(f,0,5,p)/1.
wd=np.zeros(n(22)); i=0.
for f,p in(('3-117504-A-16',.55),('3-117504-B-16',.6),('3-117504-A-16',.5)):
    x=fade(flt(W(f,p),60,1500),2.,2.); wd[n(i):n(i)+len(x)]+=x[:len(wd)-n(i)]; i+=len(x)/SR-2.
T=np.arange(n(22))/SR; dr=sum(np.sin(2*np.pi*f*T+2*np.sin(2*np.pi*.07*T+f))*(.6+.4*np.sin(2*np.pi*T*.045*(j+1))) for j,f in enumerate((41.2,43.6,61.7,65.4)))/4
am=mix(22,(wd,0,.55),(dr,0,.30),(room(flt(clip('5-191497-A-33',.3,2.3,.7),90,1800),2.5,1.2,2.,1500),5.,.10),(room(flt(clip('4-107117-A-33',1.,2.,.6),90,1700),2.5,1.2,2.,1500),13.,.07),(room(flt(clip('3-151081-A-20',3.7,4.5,.5),150,1000),3.,1.6,2.,900),16.,.05)); save('loop_mansion',loopify(am),.55,22050)
# prata queimando o espectro: impacto molhado, chiado de brasa e um tinido curto
rng=np.random.default_rng(61); fz=flt(noise(.9),2600,9000)*dec(.9,.16)*(rng.random(n(.9))**6*3+.25); save('sizzle',room(sat(mix(.9,(fz,.0,.5),(ring((1975,2960,4430),.5,.07),0,.45),(flt(noise(.15),180,1400)*dec(.15,.022),0,.8)),4.),.6,.25),.6)
if len(sys.argv)>1: sys.exit()
open(R+'/assets/licenses/ESC-50-clipes-CC0.txt','w').write('Trechos de gravações em domínio público (CC0), do acervo ESC-50 (https://github.com/karolpiczak/ESC-50),\ncortados, processados e misturados por tools/real_sfx.py.\n\n'+'\n'.join(f'{k}: {m[2]}, por {m[4]} ({m[3]})' for k,m in sorted(used.items()))+'\n')
print(len(used),'clipes CC0')
