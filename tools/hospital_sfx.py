"""Sons do hospital, por síntese. Uso: python3 tools/hospital_sfx.py"""
import numpy as np, wave, os
SR=22050; rng=np.random.default_rng(33); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','sfx')
n=lambda d:int(SR*d); t=lambda d:np.arange(n(d))/SR
def band(x,a,b): X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+(f/b)**4)*(1-1/(1+(f/a)**4)) if a else X/(1+(f/b)**4),len(x))
def rev(x,d,m): i=rng.uniform(-1,1,n(d))*np.linspace(1,0,n(d))**4; k=len(x)+len(i); y=np.fft.irfft(np.fft.rfft(x,k)*np.fft.rfft(band(i,0,3500),k),k); o=np.zeros(k); o[:len(x)]=x/np.abs(x).max(); return o+m*y/np.abs(y).max()
def save(k,x,g):
    x=x/np.abs(x).max()*g
    if not k.startswith('loop'): e=min(len(x),n(.05)); x[-e:]*=np.linspace(1,0,e)
    with wave.open(f'{OUT}/{k}.wav','wb') as w: w.setparams((1,2,SR,0,'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes())
N=lambda d:rng.uniform(-1,1,n(d))
x=t(.16); save('beep',rev(np.sin(2*np.pi*985*x)*np.minimum(1,x*200)*np.minimum(1,(.16-x)*60)+.2*np.sin(2*np.pi*1970*x)*np.minimum(1,(.16-x)*60),.5,.25),.5)
x=t(2.2); save('flat',rev(np.sin(2*np.pi*985*x)*np.minimum(1,x*90)*np.clip((2.2-x)*2,0,1),.6,.25),.45)
x=t(.9); e=np.zeros(len(x)); # lâmpada fluorescente que falha e pega
for s,a in((0,.9),(.09,.4),(.16,.8),(.31,.5),(.36,1.)): e+=a*np.exp(-np.maximum(0,x-s)*55)*(x>=s)
hum=sum(np.sin(2*np.pi*120*k*x)/k for k in(1,2,3,5,7)); save('tube',rev(band(N(.9),1500,8000)*e+.14*hum*((x>.05)&(x<.13)|(x>.30))*np.clip((.9-x)*4,0,1),.3,.2),.6)
x=t(1.15); k=band(N(1.15),300,2600)*(.35+.65*(np.sin(2*np.pi*17*x)>0))*np.minimum(1,x*6)*np.clip((.95-x)*12,0,1)*.5; c=band(N(1.15),180,5000)*np.exp(-np.maximum(0,x-.93)*26)*(x>.93)*2.4+sum(np.sin(2*np.pi*f*x)*np.exp(-np.maximum(0,x-.93)*9)*(x>.93) for f in(212,347,561))*.5; save('drawer',rev(k+c,.8,.35),.85)
x=t(2.6); f=1500+380*np.sin(2*np.pi*1.45*x)+120*np.sin(2*np.pi*2.9*x+1); q=np.sin(2*np.pi*np.cumsum(f)/SR)*np.maximum(0,np.sin(2*np.pi*1.45*x))**3; r=band(N(2.6),60,420)*(.6+.4*np.sin(2*np.pi*9*x)); save('wheels',rev((q*.55+r*1.6)*np.minimum(1,x*4)*np.clip((2.6-x)*2,0,1),.9,.35),.7)
x=t(1.1); z=np.sign(np.sin(2*np.pi*60*x))*band(N(1.1),700,9000)*np.exp(-x*5)+np.sin(2*np.pi*(90-50*x)*x)*np.exp(-x*9)*2.2+band(N(1.1),0,300)*np.exp(-x*14)*6; save('zap',rev(z,.9,.3),.9)
x=t(1.0); f=300+1500*np.clip(x/.85,0,1)**1.4; save('paddle',(np.sin(2*np.pi*np.cumsum(f)/SR)+.3*np.sin(4*np.pi*np.cumsum(f)/SR))*np.minimum(1,x*3)*np.clip((1-x)*12,0,1),.35)
x=t(.55); save('cloth',band(N(.55),700,5200)*np.sin(np.pi*np.clip(x/.5,0,1))**1.5*(1+.7*np.sin(2*np.pi*23*x)),.6)
D=16; k=n(1); x=t(D+1); o=np.zeros(len(x)) # zumbido da rede, vento no duto, um monitor ao longe e cordas graves
for h,v in((60,1),(120,.55),(180,.22),(240,.2),(360,.08)): o+=v*np.sin(2*np.pi*h*x)*(1+.10*np.sin(2*np.pi*3/D*x+h))
o*=.16; w=band(N(D+1),120,900); w/=np.abs(w).max(); o+=.30*w*(1+.6*np.sin(2*np.pi*2/D*x))
for i,c in enumerate([[73.4,77.8,110],[69.3,77.8,103.8],[65.4,69.3,98],[69.3,73.4,110],[73.4,77.8,110]]):
    a=np.clip((x-(i*4-1))/2,0,1)*np.clip((i*4+5-x)/2,0,1)
    for g in c: o+=.16*a*(np.sin(2*np.pi*round(g*D)/D*x)+.35*np.sin(2*np.pi*round(g*2*D)/D*x+1)+.12*np.sin(2*np.pi*round(g*3*D)/D*x+2))*(1+.2*np.sin(2*np.pi*4*x+g))
for i in range(int((D+1)/1.6)+1):
    s=i*1.6; m=(x>=s)&(x<s+.13); o[m]+=.07*np.sin(2*np.pi*985*(x[m]-s))*np.sin(np.pi*(x[m]-s)/.13)
w=np.linspace(0,1,k); y=o[:-k].copy(); y[:k]=o[:k]*np.sqrt(w)+o[-k:]*np.sqrt(1-w); save('loop_hospital',y,.5)
