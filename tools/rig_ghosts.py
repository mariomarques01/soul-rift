"""Dá esqueleto aos fantasmas estáticos (GLB) e grava modelo + textura em assets/spectres.
Uso: python3 tools/rig_ghosts.py PASTA_COM_OS_GLB   (precisa de numpy e Pillow; a Noiva também de scipy e fast-simplification)
Cada peça solta do modelo é classificada pelo lugar (cabeça, braço, perna, saia, arma) e presa aos ossos."""
import sys, os, json, struct, io, numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'spectres')
# id: arquivo, altura final, quadril, pescoço, ombro, cotovelo, pulso, coxa, joelho (unidades do original, lado +x), braços descem?
M = {
 'crianca':    ('Crianca-do-Vazio', 1.30, .75, 1.47, (.15, 1.38), (.28, 1.15), (.40, .94), (.16, .70), (.17, .40), 'lr'),
 'sem_rosto':  ('Sem-Rosto', 2.30, 1.05, 1.66, (.20, 1.50), (.33, 1.15), (.45, .93), (.17, .60), (.18, .32), 'lr'),
 'bruxa':      ('Bruxa-Espectral', 2.20, 1.05, 1.66, (.20, 1.50), (.33, 1.15), (.45, .93), (.17, .60), (.18, .32), 'l'),
 'ceifador':   ('Ceifador', 2.60, 1.00, 1.62, (.27, 1.50), (.38, 1.22), (.47, 1.00), (.22, .82), (.26, .45), 'l'),
 'carcereiro': ('Carcereiro', 2.65, 1.00, 1.64, (.27, 1.50), (.42, 1.20), (.55, .98), (.21, .82), (.26, .45), 'lr'),
 'necromante': ('Necromante', 2.60, 1.00, 1.58, (.14, 1.53), (.36, 1.27), (.48, 1.34), (.13, .50), (.24, .28), ''),
 'imitador':   ('Imitador', 1.90, 1.02, 1.62, (.19, 1.53), (.36, 1.25), (.47, 1.05), (.10, 1.00), (.20, .55), 'lr'),
 'devorador':  ('Devorador', 2.60, .95, 1.66, (.42, 1.60), (.75, 1.25), (.98, .98), (.25, .88), (.46, .50), 'lr'),
 'infernal':   ('Infernal', 2.60, 1.00, 1.62, (.25, 1.48), (.42, 1.20), (.54, 1.04), (.18, .95), (.33, .50), 'lr'),
 'rastejante': ('Rastejante', 1.75),
 'bride':      ('Noiva', 2.40, 1.12, 1.68, (.15, 1.58), (.33, 1.33), (.50, 1.12), (0, 0), (0, 0), 'lr'),
 'observer':   ('Observador', 2.60, .95, 1.60, (.20, 1.52), (.48, 1.22), (.76, .95), (0, 0), (0, 0), 'lr') }
LIFT = {'observer': .15} # paira acima do chão
FACE = { 'sem_rosto': (.50, .07, .10), 'necromante': (.5, .1, .14), 'bruxa': (.5, .1, .14), 'crianca': (.5, .15, .1) }

def load(p):
    b = open(p, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; d = {5126: '<f4', 5123: '<u2', 5125: '<u4', 5121: 'u1'}[a['componentType']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(B, d, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    v = j['bufferViews'][j['images'][0]['bufferView']]; o = v.get('byteOffset', 0); return j, acc, Image.open(io.BytesIO(B[o:o + v['byteLength']])).convert('RGB')
def comps(P, I):
    u = np.unique(np.round(P, 4), axis=0, return_inverse=True)[1].ravel(); par = list(range(u.max() + 1))
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for a, b, c in u[I.reshape(-1, 3)]: a = f(a); par[f(b)] = a; par[f(c)] = f(a)
    return np.array([f(x) for x in u])
def seg(P, a, b):
    d = b - a; t = np.clip((P - a) @ d / (d @ d), 0, 1); return t, np.linalg.norm(P - a - t[:, None] * d, axis=1)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def chain(P, J, blend=.07):
    """Pesos ao longo de uma corrente de juntas: transição suave em cada articulação."""
    D = []; T = []; L = [0.]
    for a, b in zip(J[:-1], J[1:]): t, d = seg(P, a, b); D.append(d); T.append(L[-1] + t * np.linalg.norm(b - a)); L.append(L[-1] + np.linalg.norm(b - a))
    k = np.argmin(D, 0); s = np.array(T)[k, np.arange(len(P))]; d = np.array(D).min(0); W = np.zeros((len(P), len(J))); W[:, 0] = 1
    for i in range(1, len(J) - 1): w = ss(L[i] - blend, L[i] + blend, s); W[:, i] = W[:, i - 1] * w; W[:, i - 1] *= 1 - w
    e = s >= L[-1] - 1e-5; W[e] = 0; W[e, -1] = 1; return W, d

def slim(P, N, UV, I, c, flat):
    """Alivia peças muito detalhadas: pérolas, flores e fios viram poucos triângulos; a renda perde menos."""
    import fast_simplification as fs; from scipy.spatial import cKDTree
    O = [[], [], [], []]; n = 0
    for k in np.unique(c):
        ix = np.where(c == k)[0]; f = I.reshape(-1, 3); f = f[c[f[:, 0]] == k]; X = P[ix]; u, a, b = np.unique(np.round(X, 5), axis=0, return_index=True, return_inverse=True); b = b.ravel(); g = b[np.searchsorted(ix, f)]; g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])]
        face = not flat and X[:, 1].min() > 1.6 # o rosto fica inteiro
        v, t = (X[a], g) if face or len(g) < 24 else fs.simplify(X[a].astype('f4'), g.astype('i4'), target_reduction=.72 if flat else .45)[:2]
        q = cKDTree(X).query(v)[1]; O[0].append(v); O[1].append(N[ix][q]); O[2].append(UV[ix][q]); O[3].append(t.astype(int) + n); n += len(v)
    return [np.concatenate(x) for x in O[:3]] + [np.concatenate(O[3]).ravel()]
def bride_uv(P, N, uv, c):
    """Véu usa uma cópia limpa da renda; braços usam os braços pintados na arte."""
    for k in np.unique(c):
        i = c == k; X = P[i]; lo, hi = X.min(0), X.max(0)
        if lo[1] > 1.2 and hi[1] > 1.9 and uv[i, 1].min() > .45: uv[i, 0] -= .40
        elif (lo[0] > .05 or hi[0] < -.05) and hi[0] - lo[0] > .35:
            g = np.sign(X[0, 0]); Q = [np.array((g * x, y, 0.)) for x, y in ((.13, 1.60), (.33, 1.33), (.53, 1.10))]; T = [np.array((.5 + g * x, y)) for x, y in ((.115, .205), (.195, .325), (.325, .415))]
            t, d = zip(*(seg(X * (1, 1, 0), a, b) for a, b in zip(Q[:-1], Q[1:]))); w = np.argmin(d, 0); t = np.array(t)[w, np.arange(len(X))]; A = np.array(T)[w]; B = np.array(T)[w + 1]; e = B - A; e /= np.linalg.norm(e * (1, 1.5), axis=1)[:, None]; side = np.stack([-e[:, 1] * 1.5, e[:, 0] / 1.5], 1)
            D = np.array(Q)[w + 1] - np.array(Q)[w]; D /= np.linalg.norm(D, axis=1)[:, None]; l = N[i, 0] * D[:, 1] - N[i, 1] * D[:, 0]; uv[i] = A + (B - A) * t[:, None] + side * (l * .017)[:, None]
    return uv
WALK = ('crianca', 'carcereiro', 'imitador', 'devorador', 'infernal')
def refine(name, P, W, J, par, ids, cloth, sleeves):
    """Segunda passada (já em metros): coluna dupla, pés, dedos e correntes de ossos no tecido."""
    n = len(P); z = lambda: np.zeros(n)
    def add(b, p, up): J[b] = np.array(p, float); par[b] = up; W[b] = z()
    def move(a, b, w): d = W[a] * w; W[a] = W[a] - d; W[b] = W[b] + d
    def ring(g, up, ix, yt, yb, N, L, share, z0=0.):
        """N correntes de L ossos em volta de um eixo; `share` é quanto de cada vértice vai para o tecido"""
        X = P[ix]; th = np.arctan2(X[:, 0], X[:, 2] - z0); rad = np.hypot(X[:, 0], X[:, 2] - z0); u = np.clip((yt - X[:, 1]) / (yt - yb), 0, 1)
        for k in range(N):
            a = 2 * np.pi * k / N; near = np.cos(th - a) > np.cos(np.pi / N * 1.3)
            def at(lo, hi, d): q = near & (u >= lo) & (u <= hi); return np.median(rad[q]) if q.sum() > 3 else d
            r0 = at(0, .3, .16 * (yt - yb)); r1 = max(at(.65, 1, r0 * 1.3), r0 * .8); A = np.array((np.sin(a) * r0, yt, z0 + np.cos(a) * r0)); B = np.array((np.sin(a) * r1, yb, z0 + np.cos(a) * r1))
            for j in range(L): add(f'c.{g}{k}.{j + 1}', A + (B - A) * j / L, up if j == 0 else f'c.{g}{k}.{j}')
        f = (th / (2 * np.pi) * N) % N; i0 = f.astype(int) % N; t = f - np.floor(f); t = ss(.1, .9, t); lv = [ss(j / L - .02, j / L + .6 / L, u) for j in range(L)] + [np.zeros(len(ix))]
        for j in range(L):
            w = share * (lv[j] - lv[j + 1])
            for k, q in ((i0, 1 - t), ((i0 + 1) % N, t)):
                for kk in range(N): m = k == kk; W[f'c.{g}{kk}.{j + 1}'][ix[m]] += (w * q)[m]
        return share * lv[0]
    hy = J['hips'][1]; down = [b for b in W if b in ('skirt', 'tail', 'veil')]
    if name == 'rastejante':
        for k in [b[3:] for b in list(J) if b.startswith('leg')]:
            ix = np.where(W['leg' + k] + W['shin' + k] > .5)[0]; X = P[ix]; f = X[X[:, 1] < X[:, 1].min() + .12].mean(0); f[1] = .10; add('foot' + k, f, 'shin' + k); move('shin' + k, 'foot' + k, ss(.20, .10, P[:, 1]))
        return
    if name == 'observer': # a cauda em espiral vira uma corrente de quatro ossos
        ix = np.where(W['tail'] + W['hips'] > .01)[0]; yb = P[ix, 1].min(); yt = hy - .05; w = W['tail'] + W['hips']; u = np.clip((yt - P[:, 1]) / (yt - yb), 0, 1); W['tail'] = z(); W['hips'] = z(); lv = [ss(j / 4 - .04, j / 4 + .2, u) for j in range(4)] + [z()]; W['hips'] = w * (1 - lv[0])
        for j in range(4):
            y = yt + (yb - yt) * j / 4; q = ix[np.abs(P[ix, 1] - y) < .12]; add(f'c.tl0.{j + 1}', (0, y, 0), 'hips' if j == 0 else f'c.tl0.{j}'); W[f'c.tl0.{j + 1}'] = w * (lv[j] - lv[j + 1])
    elif cloth is not None and cloth.any():
        ix = np.where(cloth)[0]; take = sum(W.get(b, z()) for b in ('skirt', 'leg.l', 'leg.r', 'shin.l', 'shin.r', 'hips'))[ix]
        for b in ('skirt', 'leg.l', 'leg.r', 'shin.l', 'shin.r', 'hips'):
            if b in W: W[b][ix] = 0
        used = ring('sk', 'hips', ix, hy - .02, P[ix, 1].min(), 8, 2, take); W['hips'][ix] += take - used
    if 'veil' in W:
        ix = np.where(W['veil'] > 0)[0]; t = (W['veil'] + W['chest'] + W['head'])[ix]; W['veil'][ix] = 0; W['chest'][ix] = 0; W['head'][ix] = 0
        used = ring('vl', 'head', ix, J['veil'][1], P[ix, 1].min(), 6, 2, t, -.03); W['head'][ix] += t - used
    for s, ix in sleeves: # mangas longas
        X = P[ix]; yt = X[:, 1].max() - .18; yb = X[:, 1].min(); u = np.clip((yt - X[:, 1]) / (yt - yb), 0, 1); a = X[X[:, 1] > yt - .1].mean(0); b = X[X[:, 1] < yb + .15].mean(0); lv = [ss(0, .35, u), ss(.42, .8, u)]
        for j in (0, 1): add(f'c.sv{"lr".index(s)}.{j + 1}', a + (b - a) * j / 2, f'fore.{s}' if j == 0 else f'c.sv{"lr".index(s)}.1')
        W[f'fore.{s}'][ix] = 1 - lv[0]; W[f'c.sv{"lr".index(s)}.1'][ix] = lv[0] - lv[1]; W[f'c.sv{"lr".index(s)}.2'][ix] = lv[1]
    for b in down: W.pop(b); J.pop(b, None); par.pop(b, None)
    for b in ('skirt', 'tail', 'veil'): J.pop(b, None); par.pop(b, None)
    # coluna: metade da curva no abdome, metade no peito
    y = J['chest'][1] + (J['head'][1] - J['chest'][1]) * .5; add('upper', (0, y, 0), 'chest'); move('chest', 'upper', ss(y - .14, y + .14, P[:, 1]))
    for b in J:
        if b != 'upper' and (b.startswith('arm') or b.startswith('claw') or b == 'head'): par[b] = 'upper'
    for s, k in (('l', 1), ('r', -1)):
        if f'shin.{s}' in J: # tornozelo: a bota inteira gira no pé
            leg = np.where(W[f'shin.{s}'] > .5)[0]; X = P[leg]; h = .075 * P[:, 1].max() if name != 'crianca' else .10; q = X[np.abs(X[:, 1] - h) < .05]; q = q if len(q) else X; c = np.array((q[:, 0].mean(), h, min(q[:, 2].mean(), .02))); add(f'foot.{s}', c, f'shin.{s}')
            for ix in ids:
                if W[f'shin.{s}'][ix].min() > .4 and P[ix, 1].max() < h * 2.9: W[f'foot.{s}'][ix] = W[f'shin.{s}'][ix] + W[f'leg.{s}'][ix]; W[f'shin.{s}'][ix] = 0; W[f'leg.{s}'][ix] = 0
                else: m = np.zeros(n, bool); m[ix] = True; move(f'shin.{s}', f'foot.{s}', ss(h * 1.25, h * .6, P[:, 1]) * m)
        ix = np.where(W.get(f'hand.{s}', z()) > .6)[0]
        if len(ix) and not (s == 'r' and name in ('ceifador', 'bruxa')): # dedos fecham no meio da mão
            o = J[f'hand.{s}']; X = P[ix]; d = X.mean(0) - o; d /= np.linalg.norm(d) + 1e-9; t = (X - o) @ d; L = np.percentile(t, 97); add(f'fing.{s}', o + d * L * .48, f'hand.{s}'); w = z(); w[ix] = ss(.38 * L, .62 * L, t); move(f'hand.{s}', f'fing.{s}', w)

def rig(name, cfg, src):
    j, acc, im = load(os.path.join(src, cfg[0] + '.glb')); V = [[] for _ in range(6)]; n0 = 0 # P N UV C I parte
    for m in j['meshes']:
        for q in m['primitives']:
            if name == 'ceifador' and j['materials'][q['material']]['name'] == 'Luz': continue # os olhos já estão pintados
            a = q['attributes']; P = acc(a['POSITION']).astype(float); I = acc(q['indices']).ravel().astype(int); mt = j['materials'][q['material']]; col = np.array(mt.get('pbrMetallicRoughness', {}).get('baseColorFactor', [1, 1, 1, 1]), float); em = any(mt.get('emissiveFactor', [0]))
            tex = 'baseColorTexture' in mt.get('pbrMetallicRoughness', {}); uv = acc(a['TEXCOORD_0']).astype(float) if tex else np.full((len(P), 2), -.5 if em else -.9); c = comps(P, I); nr = acc(a['NORMAL']).astype(float)
            if name == 'bride': P, nr, uv, I = slim(P, nr, uv, I, c, not tex); c = comps(P, I); uv = bride_uv(P, nr, uv, c) if tex else uv
            C = np.ones((len(P), 4)); C[:, :3] = 1 if tex else col[:3]; C[(np.abs(P[:, 0]) > .42) & (name == 'bride') & (not tex), :3] *= (1.1, .42, .40)
            if name == 'bride' and not tex: y = (P[:, 2] > .07) & (np.abs(P[:, 0]) < .05) & (np.abs(P[:, 1] - 1.825) < .012); uv[y] = -.5; C[y, :3] = (.85, .92, 1)
            V[0].append(P); V[1].append(nr); V[2].append(uv); V[3].append(C); V[4].append(I + n0); V[5].append(c + n0 * 2 + 1); n0 += len(P)
    P, N, UV, C, I, part = [np.concatenate(x) for x in V]
    J = {}; par = {}
    def bone(n, p, up): J[n] = np.array(p, float); par[n] = up
    W = {}
    def put(ix, n, w): W.setdefault(n, np.zeros(len(P)))[ix] += w
    cloth = np.zeros(len(P), bool); sleeves = []
    ids = [np.where(part == k)[0] for k in np.unique(part)]
    bone('root', (0, 0, 0), None)
    if name == 'rastejante':
        bone('hips', (0, 1.1, -.1), 'root'); bone('chest', (0, 1.1, 0), 'hips'); bone('head', (0, 1.22, .18), 'chest'); bone('tail', (0, 1.0, -.25), 'hips'); legs = []
        for ix in ids:
            X = P[ix]
            if len(ix) == 80: # cada perna sobe do corpo até o joelho e desce à pata
                s = 'l' if X[:, 0].mean() > 0 else 'r'; z = X[:, 2].mean(); k = '1' if z > .2 else '2' if z > -.3 else '3'; top = X[X[:, 1] > X[:, 1].max() - .06].mean(0); foot = X[X[:, 1] < X[:, 1].min() + .05].mean(0); hip = X[np.abs(X[:, 0]) < np.abs(X[:, 0]).min() + .05].mean(0)
                if hip[1] > top[1] - .05: hip[1] = top[1] - .3
                bone(f'leg{k}.{s}', hip, 'hips'); bone(f'shin{k}.{s}', top, f'leg{k}.{s}'); legs.append((f'{k}.{s}', hip, top, foot, ix))
        for ix in ids:
            X = P[ix]; c = X.mean(0)
            if len(ix) == 80: continue
            b = min(legs, key=lambda l: np.linalg.norm(c - l[3]))
            if np.linalg.norm(c - b[3]) < .28: put(ix, 'shin' + b[0], 1)
            elif len(ix) == 144: put(ix, 'tail', 1)
            elif c[2] > .2 and abs(c[0]) < .4: put(ix, 'head', 1)
            else: put(ix, 'chest', 1)
        for k, h, t, f, ix in legs: w, _ = chain(P[ix], [h, t, f], .05); w[:, 1] += w[:, 2]; put(ix, 'leg' + k, w[:, 0]); put(ix, 'shin' + k, w[:, 1])
    elif name in ('bride', 'observer'):
        _, _, hy, ny, sh, el, wr, _, _, down = cfg; low = 'skirt' if name == 'bride' else 'tail'; A = {}
        bone('hips', (0, hy, 0), 'root'); bone('chest', (0, hy + .18, 0), 'hips'); bone('head', (0, ny, 0), 'chest'); bone(low, (0, hy - .08, 0), 'hips')
        if name == 'bride': bone('veil', (0, 1.84, -.07), 'head')
        for s, k in (('l', 1), ('r', -1)):
            A[s] = [np.array((q[0] * k, q[1], 0.)) for q in (sh, el, wr)]
            for n, q, u in zip(('arm', 'fore', 'hand'), A[s], ('chest', f'arm.{s}', f'fore.{s}')): bone(f'{n}.{s}', q, u)
        for ix in ids:
            X = P[ix]; lo, hi = X.min(0), X.max(0); c = X.mean(0); s = 'l' if c[0] > 0 else 'r'; mid = lo[0] < -.02 and hi[0] > .02
            if name == 'bride' and hi[1] > 1.9 and lo[1] < 1.6: # véu e cabelo: presos à cabeça, as pontas caem sobre o tronco
                u = ss(1.84, 1.5, X[:, 1]); q = u * ss(1.62, 1.4, X[:, 1]) * .55; put(ix, 'head', 1 - u); put(ix, 'veil', u - q); put(ix, 'chest', q)
            elif lo[1] > ny - .07 and abs(c[0]) < .26: put(ix, 'head', 1)
            elif abs(c[0]) > wr[0] - (.1 if name == 'bride' else .22) and c[1] < wr[1] + .06 and c[1] > wr[1] - .4 and not mid and hi[1] < wr[1] + .12: put(ix, f'hand.{s}', 1)
            elif not mid and hi[0] - lo[0] > .35 and hi[1] > sh[1] and lo[1] < wr[1] + .05:
                w, _ = chain(X, A[s]); w0 = ss(sh[0] - .08, sh[0] + .06, np.abs(X[:, 0])); put(ix, 'chest', w[:, 0] * (1 - w0)); put(ix, f'arm.{s}', w[:, 0] * w0); put(ix, f'fore.{s}', w[:, 1]); put(ix, f'hand.{s}', w[:, 2])
            else: u = ss(hy - .04, hy + .2, X[:, 1]); d = ss(hy, hy * .35, X[:, 1]); h = ss(ny - .05, ny + .05, X[:, 1]); put(ix, 'chest', u * (1 - h)); put(ix, 'head', u * h); put(ix, 'hips', (1 - u) * (1 - d)); put(ix, low, (1 - u) * d); cloth[ix] = (name == 'bride') & (lo[1] < hy * .8)
    else:
        _, _, hy, ny, sh, el, wr, lg, kn, down = cfg; bone('hips', (0, hy, 0), 'root'); bone('chest', (0, hy + .18, 0), 'hips'); bone('head', (0, ny, 0), 'chest'); bone('skirt', (0, hy, 0), 'hips'); A = {}; G = {}
        for s, k in (('l', 1), ('r', -1)):
            a = [np.array((q[0] * k, q[1], 0.)) for q in (sh, el, wr)]
            if s == 'r' and name == 'ceifador': a[2] = np.array((-.47, 1.19, .07)); a[1] = np.array((-.40, 1.22, 0))
            if s == 'r' and name == 'bruxa': a[2] = np.array((-.49, 1.06, .05))
            A[s] = a; G[s] = [np.array((q[0] * k, q[1], 0.)) for q in (lg, kn, (kn[0] * 1.1, .05))]
            for n, q, u in zip(('arm', 'fore', 'hand'), a, ('chest', f'arm.{s}', f'fore.{s}')): bone(f'{n}.{s}', q, u)
            bone(f'leg.{s}', G[s][0], 'hips'); bone(f'shin.{s}', G[s][1], f'leg.{s}')
            if name == 'devorador': bone(f'claw.{s}', (.33 * k, 1.66, -.03), 'chest')
        for ix in ids:
            X = P[ix]; lo, hi = X.min(0), X.max(0); c = X.mean(0); s = 'l' if c[0] > 0 else 'r'; mid = lo[0] < -.02 and hi[0] > .02; ad = min(seg(c[None], A[s][0], A[s][1])[1][0], seg(c[None], A[s][1], A[s][2])[1][0]); hand = np.linalg.norm(c - A[s][2])
            if (name == 'ceifador' and (hi[0] < -.40 or lo[0] < -.6)) or (name == 'bruxa' and hi[0] < -.38 and (lo[0] < -.5)): put(ix, 'hand.r', 1); P[ix] += np.array((.105, 0, .065)) * (name == 'bruxa') # o cajado encosta nos dedos
            elif name == 'devorador' and lo[1] > 1.3 and not mid and abs(c[0]) > .5 and c[1] > 1.45: put(ix, f'claw.{s}', 1)
            elif name == 'necromante' and not mid and np.abs(X[:, 0]).min() > .25 and hi[1] - lo[1] > .6: put(ix, f'fore.{s}', 1); sleeves.append((s, ix)) # manga longa
            elif name == 'devorador' and abs(c[0]) > .78 and c[1] < 1.15 and hi[1] < 1.3: put(ix, f'hand.{s}', 1) # garras das mãos
            elif lo[1] > ny - .06 and abs(c[0]) < .26: put(ix, 'head', 1)
            elif hi[1] <= lg[1] + .16 and not mid and not (hand < .22 and lo[1] > lg[1] * .8): w, _ = chain(X, G[s]); w[:, 1] += w[:, 2]; put(ix, f'leg.{s}', w[:, 0]); put(ix, f'shin.{s}', w[:, 1])
            elif lo[1] < lg[1] * .95 and hi[1] > hy + .05 and not (ad < .16 and name == 'necromante'): # saia: balança e acompanha as pernas
                u = ss(hy - .02, hy * .25, X[:, 1]); up = ss(hy + .02, hy + .2, X[:, 1]); q = ss(-.12, .12, X[:, 0]); put(ix, 'chest', up); put(ix, 'hips', (1 - u) * (1 - up)); put(ix, 'skirt', u * .5 * (1 - up)); put(ix, 'leg.l', u * .5 * q * (1 - up)); put(ix, 'leg.r', u * .5 * (1 - q) * (1 - up)); cloth[ix] = True
            elif not mid and (ad < .17 or hand < .2) and abs(c[0]) > sh[0] * .7:
                w, _ = chain(X, A[s]); 
                if lo[1] > el[1] + .08: put(ix, f'arm.{s}', .6); put(ix, 'chest', .4) # ombreira
                elif hand < .2 and np.abs(hi - lo).max() < .3: put(ix, f'hand.{s}', 1)
                else: w0 = ss(abs(sh[0]) - .10, abs(sh[0]) + .04, np.abs(X[:, 0])); put(ix, 'chest', w[:, 0] * (1 - w0)); put(ix, f'arm.{s}', w[:, 0] * w0); put(ix, f'fore.{s}', w[:, 1]); put(ix, f'hand.{s}', w[:, 2])
            elif c[1] > ny: put(ix, 'head', 1)
            elif c[1] < hy and not mid and hi[1] < hy: put(ix, f'leg.{s}', 1)
            else: u = ss(hy - .05, hy + .25, X[:, 1]); h = ss(ny - .04, ny + .05, X[:, 1]); put(ix, 'hips', 1 - u); put(ix, 'chest', u * (1 - h)); put(ix, 'head', u * h)
    # braços descem para a posição de descanso: as mesmas poses servem a todos
    if name != 'rastejante':
        for s in down:
            k = 1 if s == 'l' else -1; a = A[s]; ang = lambda d, want: np.arctan2(abs(d[0]), -d[1]) - np.radians(want)
            r1 = ang(a[1] - a[0], 13); r2 = ang(a[2] - a[1], 7)
            def R(t): c, n = np.cos(-t * k), np.sin(-t * k); return np.array([[c, -n, 0], [n, c, 0], [0, 0, 1]])
            e2 = a[0] + R(r1) @ (a[1] - a[0]); h2 = e2 + R(r2) @ (a[2] - a[1]); w = {b: W.get(f'{b}.{s}', np.zeros(len(P)))[:, None] for b in ('arm', 'fore', 'hand')}; rest = 1 - sum(w.values())
            P = rest * P + w['arm'] * (a[0] + (P - a[0]) @ R(r1).T) + (w['fore'] + w['hand']) * (e2 + (P - a[1]) @ R(r2).T); N = rest * N + w['arm'] * (N @ R(r1).T) + (w['fore'] + w['hand']) * (N @ R(r2).T)
            J[f'fore.{s}'] = e2; J[f'hand.{s}'] = h2
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    # escala e chão
    k = cfg[1] / (P[:, 1].max() - P[:, 1].min()); y0 = P[:, 1].min(); off = np.array((0, y0 - LIFT.get(name, 0) / k, 0)); P = (P - off) * k
    for b in J: J[b] = (J[b] - off) * k if b != 'root' else J[b]
    refine(name, P, W, J, par, ids, cloth, sleeves)
    names = list(J); wm = np.stack([W.get(b, np.zeros(len(P))) for b in names], 1); wm /= wm.sum(1, keepdims=True); ji = np.argsort(-wm, 1)[:, :4]; jw = np.take_along_axis(wm, ji, 1); jw /= jw.sum(1, keepdims=True)
    write(os.path.join(OUT, name + '.glb'), P, N, UV, C, ji, jw, I, names, J, par); skin(name, im); print(name, 'tris', len(I) // 3, 'ossos', len(names), 'escala %.2f' % k)

def noise(n, f, seed):
    r = np.random.default_rng(seed).random((f, f)); return np.asarray(Image.fromarray((r * 255).astype('u1')).resize((n, n), Image.BICUBIC)) / 255.
def bride_skin(im):
    """Fundo branco vira a cor vizinha; sangue na boca, pescoço, corpete, mãos e escorrendo na saia."""
    from scipy.ndimage import distance_transform_edt, binary_dilation
    n = 1024; a = np.asarray(im.resize((n, n), Image.LANCZOS)).astype(float); mn = a.min(2); bg = (mn > 212) & (a.max(2) - mn < 22); yy, xx = np.mgrid[0:n, 0:n] / n; bg &= np.hypot(xx - .5, (yy - .125) * 1.5) > .12
    ix = distance_transform_edt(binary_dilation(bg, iterations=2), return_distances=False, return_indices=True); a = a[ix[0], ix[1]]
    q = lambda v: int(v * n); a[q(.45):q(.79), q(0):q(.13)] = a[q(.45):q(.79), q(.40):q(.53)]
    b = np.zeros((n, n)); g = np.random.default_rng(7)
    def blob(x, y, rx, ry, v): np.maximum(b, v * np.exp(-((xx - x) / rx) ** 2 - ((yy - y) / ry) ** 2), out=b)
    def drip(x, y, l, w, v): u = np.clip((yy - y) / l, 0, 1); cx = x + .006 * np.sin(yy * 60 + x * 90); np.maximum(b, v * np.exp(-((xx - cx) / (w * (1 - .55 * u))) ** 2) * (yy > y) * ss(1, .8, u), out=b)
    blob(.5, .152, .030, .016, .95); blob(.5, .185, .022, .03, 1); blob(.5, .225, .05, .03, .95); blob(.495, .285, .075, .035, 1); blob(.51, .34, .05, .04, .8)
    for x, y, l, w in ((.482, .15, .06, .004), (.515, .15, .08, .005), (.50, .17, .22, .009), (.47, .25, .14, .006), (.53, .26, .17, .007), (.45, .30, .10, .005)): drip(x, y, l, w, 1)
    for s in (-1, 1): blob(.5 + s * .325, .41, .035, .03, .95); blob(.5 + s * .25, .37, .02, .02, .62)
    for _ in range(15): x = .5 + g.normal() * .15; y = g.uniform(.40, .78); blob(x, y, g.uniform(.012, .04), g.uniform(.015, .045), g.uniform(.6, .95)); drip(x, y, g.uniform(.06, .2), g.uniform(.003, .009), .95)
    blob(.5, .97, .5, .05, .72); k = noise(n, 26, 1) * .5 + noise(n, 90, 2) * .3 + noise(n, 260, 3) * .2; d = b * 1.3 - .12 - k; m = ss(0, .12, d) * .9; lum = a.mean(2) / 255; c = np.stack([12 + lum * (128 - 62 * ss(.1, .5, d)), lum * 15 + 2, lum * 13 + 3], 2); halo = (ss(-.2, 0, d) * (1 - m))[..., None]
    m[q(.45):q(.79), :q(.13)] = 0; halo[q(.45):q(.79), :q(.13)] = 0
    a *= 1 - halo * np.array((.18, .38, .45)); a = a * (1 - m[..., None]) + c * m[..., None]; Image.fromarray(np.clip(a, 0, 255).astype('u1')).save(os.path.join(OUT, 'bride_skin.png'), optimize=True)
def skin(name, im):
    if name == 'bride': return bride_skin(im)
    a = np.asarray(im.resize((768, 768), Image.LANCZOS)).astype(float); mn = a.min(2); mx = a.max(2); white = ss(196, 226, mn) * (1 - ss(18, 46, mx - mn)) # restos de fundo branco entre os tecidos
    if name in FACE:
        x, y, r = FACE[name]; yy, xx = np.mgrid[0:768, 0:768] / 768.; white *= ss(r, r * 1.5, np.hypot(xx - x, yy - y))
    if name in ('ceifador', 'sem_rosto', 'devorador', 'imitador', 'carcereiro'): a *= (1 - .82 * white)[..., None]
    Image.fromarray(np.clip(a, 0, 255).astype('u1')).save(os.path.join(OUT, name + '_skin.png'), optimize=True)

def write(path, P, N, UV, C, ji, jw, I, names, J, par):
    buf = b''; views = []; accs = []
    def add(a, ct, ty, tgt=None, mm=False):
        nonlocal buf
        b = a.tobytes(); v = {'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(b)}
        if tgt: v['target'] = tgt
        views.append(v); buf += b + b'\0' * (-len(b) % 4); d = {'bufferView': len(views) - 1, 'componentType': ct, 'count': len(a), 'type': ty}
        if mm: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        accs.append(d); return len(accs) - 1
    f = lambda a: np.ascontiguousarray(a, '<f4'); at = {'POSITION': add(f(P), 5126, 'VEC3', 34962, True), 'NORMAL': add(f(N), 5126, 'VEC3', 34962), 'TEXCOORD_0': add(f(np.zeros_like(UV)), 5126, 'VEC2', 34962), 'TEXCOORD_1': add(f(UV), 5126, 'VEC2', 34962), 'COLOR_0': add(f(C), 5126, 'VEC4', 34962), 'JOINTS_0': add(ji.astype('<u2'), 5123, 'VEC4', 34962), 'WEIGHTS_0': add(f(jw), 5126, 'VEC4', 34962)}
    ix = add(I.astype('<u2')[:, None], 5123, 'SCALAR', 34963); inv = np.tile(np.eye(4), (len(names), 1, 1)); 
    for i, b in enumerate(names): inv[i, 3, :3] = -J[b]
    ib = add(f(inv.reshape(-1, 16)), 5126, 'MAT4'); nodes = []
    for b in names: p = J[b] - (J[par[b]] if par[b] else 0); nodes.append({'name': b, 'translation': p.tolist(), **({'children': [names.index(c) for c in names if par[c] == b]} if any(par[c] == b for c in names) else {})})
    nodes.append({'name': 'Body', 'mesh': 0, 'skin': 0}); g = {'asset': {'version': '2.0', 'generator': 'rig_ghosts'}, 'scene': 0, 'scenes': [{'nodes': [0, len(nodes) - 1]}], 'nodes': nodes, 'meshes': [{'primitives': [{'attributes': at, 'indices': ix}]}], 'skins': [{'joints': list(range(len(names))), 'inverseBindMatrices': ib}], 'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(buf)}]}
    s = json.dumps(g).encode(); s += b' ' * (-len(s) % 4); open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(s) + len(buf)) + struct.pack('<I4s', len(s), b'JSON') + s + struct.pack('<I4s', len(buf), b'BIN\0') + buf)
for n, c in M.items():
    if len(sys.argv) < 3 or n in sys.argv[2:]: rig(n, c, sys.argv[1])
