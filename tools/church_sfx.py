"""Sino, trovão e órgão da igreja, por síntese. Uso: python3 tools/church_sfx.py"""
import numpy as np, wave, os
SR=22050; rng=np.random.default_rng(21); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','sfx')
n=lambda d:int(SR*d); t=lambda d:np.arange(n(d))/SR
def band(x,a,b): X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(X/(1+(f/b)**4)*(1-1/(1+(f/a)**4)) if a else X/(1+(f/b)**4),len(x))
def rev(x,d,m): i=rng.uniform(-1,1,n(d))*np.linspace(1,0,n(d))**4; k=len(x)+len(i); y=np.fft.irfft(np.fft.rfft(x,k)*np.fft.rfft(band(i,0,3000),k),k); o=np.zeros(k); o[:len(x)]=x/np.abs(x).max(); return o+m*y/np.abs(y).max()
def save(k,x,g):
    x=x/np.abs(x).max()*g
    if not k.startswith('loop'): e=n(.3); x[-e:]*=np.linspace(1,0,e)
    with wave.open(f'{OUT}/{k}.wav','wb') as w: w.setparams((1,2,SR,0,'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes())
x=t(4.2); f=118; b=sum(a*np.sin(2*np.pi*f*r*x+i)*np.exp(-x*d)*(1+.12*np.sin(2*np.pi*(1.3+.4*i)*x)) for i,(r,a,d) in enumerate([(.5,.8,.7),(1,1,.9),(1.19,.8,1.2),(1.5,.5,1.5),(2,.9,1.4),(2.51,.45,2.2),(2.66,.4,2.5),(3.01,.35,3),(4.1,.3,4),(5.4,.2,6),(6.8,.15,8)])); b+=.5*band(rng.uniform(-1,1,len(x)),900,5000)*np.exp(-x*40); save('bell',rev(b,1.2,.3),.9)
x=t(3.6); q=rng.uniform(-1,1,len(x)); e=sum(a*np.exp(-np.maximum(0,x-s)*k)*(x>=s) for s,a,k in((0,1,7),(.18,.8,5),(.5,.9,2.2),(1.3,.45,1.6))); save('thunder',rev(band(q,0,260)*e*3+band(q,300,3500)*np.exp(-x*9)*.5,1.2,.4),.9)
D=16; k=n(1); x=t(D+1); o=np.zeros(len(x)); ch=[[55,110,130.8,164.8],[51.9,103.8,130.8,155.6],[49,98,116.5,146.8],[46.2,92.5,116.5,138.6]]
for i,c in enumerate(ch+ch[:1]):
    a=np.clip((x-(i*4-.8))/1.6,0,1)*np.clip((i*4+4.8-x)/1.6,0,1)
    for g in c:
        for h,v in((1,1),(2,.5),(3,.22),(4,.18),(8,.05)): o+=a*v*np.sin(2*np.pi*round(g*h*D)/D*x*(1+0*x)+h)*(1+.06*np.sin(2*np.pi*5*x+g))
r=band(rng.uniform(-1,1,len(x)),900,6500); o=o/np.abs(o).max()*.8+r*.10*(1+.4*np.sin(2*np.pi*2/D*x)); w=np.linspace(0,1,k); y=o[:-k].copy(); y[:k]=o[:k]*np.sqrt(w)+o[-k:]*np.sqrt(1-w); save('loop_church',y,.5)
