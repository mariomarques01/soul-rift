"""Cápsula de latão batendo no chão, por síntese. Uso: python3 tools/shell_sfx.py"""
import numpy as np, wave, os
SR=22050; rng=np.random.default_rng(5); x=np.arange(int(SR*.42))/SR; o=np.zeros(len(x))
for s,g in((0,1),(.085,.5),(.15,.28),(.195,.16)):
    u=np.maximum(0,x-s); on=x>=s
    for f,a,d in((3150,1,38),(4720,.7,50),(6890,.45,70),(8300,.3,90)): o+=on*g*a*np.sin(2*np.pi*f*u*(1+.01*g))*np.exp(-u*d)
    o+=on*g*.5*rng.uniform(-1,1,len(x))*np.exp(-u*260)
o=o/np.abs(o).max()*.6; o[-400:]*=np.linspace(1,0,400)
with wave.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','sfx','shell.wav'),'wb') as w: w.setparams((1,2,SR,0,'NONE','')); w.writeframes((o*32767).astype('<i2').tobytes())
