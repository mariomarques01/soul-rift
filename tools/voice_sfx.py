"""Falas do exorcismo (latim, voz sintética eSpeak NG) e sons da câmera espiritual.
Uso: pip install espeakng-loader numpy; python3 tools/voice_sfx.py"""
import ctypes, os, wave, numpy as np, espeakng_loader as e
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx'); R = 22050; rng = np.random.default_rng(5)
L = ctypes.CDLL(e.get_library_path()); buf = []
CB = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.POINTER(ctypes.c_short), ctypes.c_int, ctypes.c_void_p)
@CB
def cb(w, n, ev):
    if w and n > 0: buf.append(ctypes.string_at(w, n * 2))
    return 0
SR = L.espeak_Initialize(2, 0, e.get_data_path().encode(), 0); L.espeak_SetSynthCallback(cb); assert SR == R
def say(v, t, rate, pitch, rg):
    buf.clear(); assert L.espeak_SetVoiceByName(v.encode()) == 0, v
    for k, x in ((1, rate), (3, pitch), (4, rg)): L.espeak_SetParameter(k, x, 0)
    b = t.encode(); L.espeak_Synth(b, len(b) + 1, 0, 1, 0, 1, None, None); L.espeak_Synchronize()
    return np.frombuffer(b''.join(buf), np.int16) / 32768.
def eq(x, lo=0, hi=0, q=3):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / R) + 1e-6
    if lo: X *= 1 / np.sqrt(1 + (lo / f) ** (2 * q))
    if hi: X *= 1 / np.sqrt(1 + (f / hi) ** (2 * q))
    return np.fft.irfft(X, len(x))
def slow(x, k): return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x) # mais grave e mais lento
def church(x, t60=1.5, wet=.3):
    n = int(R * t60); ir = eq(rng.standard_normal(n), 180, 3200) * 10 ** (-3 * np.arange(n) / n); ir[:int(.012 * R)] = 0; ir /= np.sqrt((ir ** 2).sum())
    m = len(x) + n; return np.r_[x, np.zeros(n)] + wet * np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
def put(n, x, g=.9):
    k = int(.25 * R); x = x.copy(); x[-k:] *= np.linspace(1, 0, k); x = np.tanh(x / np.abs(x).max() * 1.5); x *= g / np.abs(x).max()
    w = wave.open(os.path.join(OUT, n + '.wav'), 'wb'); w.setparams((1, 2, R, 0, 'NONE', '')); w.writeframes((x * 32767).astype('<i2').tobytes()); w.close(); print(n, round(len(x) / R, 2))
def add(*it):
    n = max(len(x) + int(d * R) for x, d, g in it); y = np.zeros(n)
    for x, d, g in it: o = int(d * R); y[o:o + len(x)] += x / (np.abs(x).max() + 1e-9) * g
    return y
def chant(n, t, rate=124):
    m = slow(say('la+m3', t, rate, 26, 62), .93); d = slow(say('la+m7', t, rate, 14, 45), .90); w = slow(say('la+whisper', t, rate, 30, 30), .93)
    y = add((eq(m, 110, 5200), 0, 1.), (eq(d, 70, 2200), .012, .55), (eq(w, 900, 7000), .02, .30)); y = np.tanh(y * 1.8); put(n, church(y)[:len(y) + int(.9 * R)])
chant('exorcism_1', 'Exorcizo te, immunde spiritus!'); chant('exorcism_2', 'Redi ad abyssum, in nomine lucis!'); chant('imago', 'Imago te tenet!', 132)
T = lambda d: np.arange(int(d * R)) / R
t = T(.8); f = 1500 * (7.2 ** (t / .8)); put('flash_charge', np.sin(2 * np.pi * np.cumsum(f) / R) * (.15 + t) + .25 * np.sin(2 * np.pi * 120 * t) * t, .4)
t = T(1.5); pop = eq(rng.standard_normal(len(t)), 90, 6500) * np.exp(-t / .035) + .8 * np.sin(2 * np.pi * 70 * np.exp(-t * 9) * t) * np.exp(-t / .09)
gl = sum(np.sin(2 * np.pi * a * t) * np.exp(-t / b) * .07 for a, b in ((3120, .5), (4710, .34), (6230, .25), (2240, .6))); click = np.r_[np.zeros(int(.16 * R)), eq(rng.standard_normal(int(.02 * R)), 2000) * .4]
put('flash_pop', church(add((pop, 0, 1), (gl, .01, .2), (click, 0, .35)), .8, .2)[:int(1.7 * R)])
t = T(2.2); hs = eq(rng.standard_normal(len(t)), 1100, 6500) * np.minimum(1, t / .3) * np.exp(-t / .8); cr = np.zeros(len(t))
for i in rng.integers(0, len(t) - 300, 150): cr[i:i + 200] += rng.standard_normal(200) * np.exp(-np.arange(200) / 30) * rng.uniform(.2, 1) * np.exp(-i / R / .9)
put('ash', hs * .6 + eq(cr, 900) * .7 + .4 * eq(rng.standard_normal(len(t)), 60, 260) * np.exp(-t / .5), .75)
