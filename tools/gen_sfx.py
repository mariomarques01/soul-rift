"""Gera todos os sons do jogo por síntese (sem arquivos de terceiros)."""
import numpy as np, wave, os
SR=22050; rng=np.random.default_rng(7)
OUT=os.path.join(os.path.dirname(__file__),'..','assets','sfx')
t=lambda d:np.arange(int(SR*d))/SR
def env(n,a=.005,p=3.):
    x=np.linspace(0,1,n); e=(1-x)**p; k=max(1,int(a*SR)); e[:k]*=np.linspace(0,1,k); return e
def sweep(f0,f1,d,c=1.):
    x=np.linspace(0,1,int(SR*d)); return np.sin(2*np.pi*np.cumsum(f0*(f1/f0)**(x**c))/SR)
def lp(x,f):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+(fr/f)**4),len(x))
def bp(x,a,b):
    X=np.fft.rfft(x); fr=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X*(1/(1+(fr/b)**4))*(1-1/(1+(fr/a)**4)),len(x))
def noise(d): return rng.uniform(-1,1,int(SR*d))
def rev(x,d=.8,m=.35):
    ir=noise(d)*np.linspace(1,0,int(SR*d))**4; n=len(x)+len(ir); y=np.fft.irfft(np.fft.rfft(x,n)*np.fft.rfft(lp(ir,3500),n),n)
    y/=np.abs(y).max()+1e-9; o=np.zeros(n); o[:len(x)]=x/(np.abs(x).max()+1e-9); return o+m*y
def save(n,x,g=.85):
    x=x/(np.abs(x).max()+1e-9)*g; k=min(len(x)//8,300); x=x.copy()
    if not n.startswith('loop'): x[-k:]*=np.linspace(1,0,k)
    with wave.open(f'{OUT}/{n}.wav','wb') as w: w.setparams((1,2,SR,0,'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes())
def loopify(x,f=1.):
    k=int(SR*f); w=np.linspace(0,1,k); y=x[:-k].copy(); y[:k]=x[:k]*np.sqrt(w)+x[-k:]*np.sqrt(1-w); return y
n=lambda d:int(SR*d)
save('shot',rev(sweep(1900,240,.17,.5)*env(n(.17))+.5*bp(noise(.17),800,5000)*env(n(.17),.001,8),.35,.2),.6)
save('shotgun',rev(lp(noise(.4),2600)*env(n(.4),.001,7)*2+sweep(210,42,.4,.5)*env(n(.4)),.6,.35))
save('reload',np.concatenate([bp(noise(.06),1500,6000)*env(n(.06),.001,4),np.zeros(n(.14)),sweep(300,900,.16)*env(n(.16),.02,2)*.5,bp(noise(.07),900,5000)*env(n(.07),.001,4)]),.5)
save('empty',bp(noise(.05),2000,7000)*env(n(.05),.001,5),.35)
save('slash',bp(noise(.28),700,6000)*np.sin(np.linspace(0,np.pi,n(.28)))**3+.2*sweep(2600,900,.28)*env(n(.28),.05,3),.55)
save('hit',lp(noise(.13),1800)*env(n(.13),.001,6)+sweep(520,130,.13)*env(n(.13)),.5)
save('crit',sweep(1300,2600,.16)*env(n(.16))+.6*lp(noise(.16),2500)*env(n(.16),.001,7),.5)
save('hurt',sweep(190,70,.3)*env(n(.3))+.7*lp(noise(.3),900)*env(n(.3),.001,5),.75)
save('dodge',bp(noise(.3),300,2600)*np.sin(np.linspace(0,np.pi,n(.3)))**2,.4)
save('step',lp(noise(.09),500)*env(n(.09),.002,5),.3)
x=t(1.3); scr=sum(np.sin(2*np.pi*np.cumsum(f*(1+.05*np.sin(2*np.pi*(6+i)*x)+.25*np.exp(-3*x)))/SR) for i,f in enumerate([740,790,1110,1480,1567])); save('scream',rev(scr*env(n(1.3),.06,1.4)+1.3*bp(noise(1.3),900,5000)*env(n(1.3),.08,2),1.2,.5),.7)
x=t(1.); save('ghost_die',rev(sweep(900,120,1.,.7)*(1+.5*np.sin(2*np.pi*23*x))*env(n(1.),.01,2)+.5*bp(noise(1.),400,3000)*env(n(1.)),1.2,.6),.6)
save('teleport',rev(sweep(180,2100,.34,2)*np.linspace(0,1,n(.34))**2+.5*bp(noise(.34),700,7000)*np.linspace(0,1,n(.34))**3,.8,.6),.6)
save('charge',(sweep(150,760,.65)+.5*sweep(226,1142,.65))*np.linspace(.1,1,n(.65)),.45)
x=t(2.); beam=sum(np.sin(2*np.pi*f*x*(1+.35*x/2))/(i+1) for i,f in enumerate([220,331,442,663])); save('capture',beam*(.6+.4*np.sin(2*np.pi*14*x))*np.minimum(1,x*4),.45)
ch=np.zeros(n(1.5))
for i,f in enumerate([392,523.3,659.3,784,1046.5]):
    s=n(i*.09); q=len(ch)-s; ch[s:]+=np.sin(2*np.pi*f*np.arange(q)/SR)*env(q,.005,3)
save('reward',rev(ch,1.4,.5),.6)
x=t(1.6); save('burst',rev(sweep(95,28,1.6,.4)*env(n(1.6),.002,2)*1.5+lp(noise(1.6),1400)*env(n(1.6),.001,6),1.5,.5),.9)
save('slam',rev(sweep(120,30,.8,.4)*env(n(.8),.001,2.5)*1.4+lp(noise(.8),900)*env(n(.8),.001,6),1.,.4),.95)
x=t(2.2); save('portal',rev((sweep(60,190,2.2)+.6*sweep(91,287,2.2))*np.sin(np.linspace(0,np.pi,n(2.2)))*(1+.4*np.sin(2*np.pi*9*x))+.4*bp(noise(2.2),300,3000)*np.sin(np.linspace(0,np.pi,n(2.2)))**2,1.5,.5),.7)
x=t(.9); hb=np.zeros(n(.9))
for s,g in((0,1),(.2,.7)):
    k=n(s); q=n(.2); hb[k:k+q]+=g*np.sin(2*np.pi*np.cumsum(np.linspace(75,38,q))/SR)*env(q,.005,2)
save('heart',hb,.8)
wh=np.zeros(n(2.2))
for i in range(9):
    s=n(.1+i*.2); q=n(.16+.1*rng.random()); wh[s:s+q]+=bp(noise(3)[:q],900+500*rng.random(),4200)*np.sin(np.linspace(0,np.pi,q))**2*rng.uniform(.4,1)
save('whisper',rev(wh,1.4,.8),.4)
x=t(1.5); save('creak',rev(np.sign(np.sin(2*np.pi*np.cumsum(38+26*np.sin(2*np.pi*.9*x)+6*rng.standard_normal(len(x)))/SR))*np.sin(np.linspace(0,np.pi,len(x)))*.5,1.,.8),.35)
x=t(1.5); st=sum(np.sin(2*np.pi*f*x*(1+.012*np.sin(2*np.pi*7*x+i)))*(1+.4*np.sign(np.sin(2*np.pi*f*x))) for i,f in enumerate([311,329.6,466.2,493.9,698.5,932.3,1318])); save('sting',rev(st*env(n(1.5),.002,2.2)+3*sweep(110,30,1.5,.4)*env(n(1.5),.001,3)+2*lp(noise(1.5),2500)*env(n(1.5),.001,8),1.6,.45),.98)
save('lock',rev(sweep(480,90,.5)*env(n(.5))+.5*bp(noise(.5),600,3500)*env(n(.5),.001,6),1.,.5),.65)
save('ui',sweep(620,930,.07)*env(n(.07),.004,2),.3)
save('ui_ok',np.concatenate([sweep(520,540,.07)*env(n(.07)),sweep(780,800,.14)*env(n(.14))]),.35)
save('deny',np.concatenate([sweep(240,210,.09)*env(n(.09)),sweep(190,160,.13)*env(n(.13))]),.4)
save('pickup',sweep(880,1760,.12)*env(n(.12)),.3)
x=t(3.4); roar=np.sin(2*np.pi*np.cumsum(62+18*np.sin(2*np.pi*1.1*x)+30*np.exp(-2*x))/SR); roar=np.tanh(3*roar)*(1+.6*lp(noise(3.4),60)*8); save('roar',rev(lp(roar,1500)*np.sin(np.linspace(0,np.pi,len(x)))**.6+lp(noise(3.4),700)*np.sin(np.linspace(0,np.pi,len(x))),1.8,.5)[:n(4)],.9)
def drone(fs,d,nz,sd):
    x=t(d); o=np.zeros(len(x))
    for i,f in enumerate(fs): o+=np.sin(2*np.pi*f*x+sd+i)*(.55+.45*np.sin(2*np.pi*(i%4+1)/(d-1)*x+i*1.7))/(1+i*.35)
    return o/np.abs(o).max()+nz*lp(noise(d),420)*(.6+.4*np.sin(2*np.pi*2/(d-1)*x))*3
save('loop_mansion',loopify(drone([55,55.4,82.3,110.6,116.5,164.8],17,.35,1)),.5)
save('loop_bunker',loopify(drone([49,73.5,98,147,196.5],13,.15,2)),.4)
save('loop_rift',loopify(drone([46.2,69.3,92.8,138.6,185,277.9],13,.3,4)),.55)
d=8*60/132; x=t(d*2); o=np.zeros(len(x)); b=60/132
for i in range(32):
    s=int(i*b/2*SR)
    if i%4==0 or i%16 in(6,11):
        q=min(n(.3),len(o)-s); o[s:s+q]+=1.3*np.sin(2*np.pi*np.cumsum(np.linspace(120,40,q))/SR)*env(q,.002,2)
    if i%8==4:
        q=min(n(.2),len(o)-s); o[s:s+q]+=.55*bp(noise(.2)[:q],600,4000)*env(q,.001,4)
    f=[55,55,58.3,55,65.4,55,58.3,51.9][(i//2)%8]; q=min(n(b/2),len(o)-s); o[s:s+q]+=.45*np.tanh(3*np.sin(2*np.pi*f*np.arange(q)/SR))*env(q,.01,1.2)
k=int(32*b/2*SR); o=o[:k]; save('loop_combat',o,.6)
