# Quatre matieres peintes et sculptees, repetables : R = valeur peinte, G = creux, B = arete, A = hauteur.
import numpy as np
from scipy import ndimage as nd
from PIL import Image
S = 1024; rng = np.random.default_rng(5); SORTIE = "C:/Users/berge/navigx-jeux/Carte-dechiree-Unity/Assets/Textures/"
def bruit(fx, fy, pente=1.6, coupe=14):
    k = np.fft.fftfreq(S) * S; q = np.sqrt((k[None] / fx) ** 2 + (k[:, None] / fy) ** 2) + 1e-3; a = np.where(q < .35, 0, q ** -pente) * (q < coupe); r = np.fft.ifft2(np.fft.fft2(rng.standard_normal((S, S))) * a).real; return r / r.std()
def cellules(n, jeu=.9):
    g = np.stack(np.meshgrid(np.arange(n), np.arange(n), indexing="ij"), -1).reshape(-1, 2) + .5 + rng.uniform(-.5, .5, (n * n, 2)) * jeu; P = g / n * S; P9 = np.concatenate([P + [dx * S, dy * S] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    from scipy.spatial import cKDTree
    Y, X = np.mgrid[:S, :S]; d, _ = cKDTree(P9).query(np.stack([Y.ravel(), X.ravel()], 1), k=2); return d[:, 0].reshape(S, S) * n / S, (d[:, 1] - d[:, 0]).reshape(S, S) * n / S
def kuwahara(a, r):
    m = nd.uniform_filter(a, r + 1, mode="wrap"); v = nd.uniform_filter(a * a, r + 1, mode="wrap") - m * m; d = r // 2; best = None
    for sx in (-d, d):
        for sy in (-d, d):
            mm = np.roll(m, (sy, sx), (0, 1)); vv = np.roll(v, (sy, sx), (0, 1))
            if best is None: best, bv = mm, vv
            else: c = vv < bv; best = np.where(c, mm, best); bv = np.where(c, vv, bv)
    return best
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
Y, X = np.mgrid[:S, :S]; tau = 2 * np.pi
def finir(nom, h, val, r1, r2, fk):
    h = nd.gaussian_filter(h, .7, mode="wrap"); lar = [nd.gaussian_filter(h, s, mode="wrap") - h for s in (3, 8, 18)]; e = h.std() + 1e-6; creux = np.clip(1 - sum(np.clip(q, 0, None) * w for q, w in zip(lar, (.9, .5, .25))) / e, 0, 1); ar = np.clip(sum(np.clip(-q, 0, None) * w for q, w in zip(lar, (1.0, .5, .25))) / e, 0, 1); gy = np.gradient(h)[0] / e
    v = .5 + val + (creux - 1) * .34 + ar * .24 + gy * .22; v = kuwahara(v, r1); v = kuwahara(v, r2) if r2 else v; v = np.clip(v + fk * (v - nd.gaussian_filter(v, 5, mode="wrap")), 0, 1); v = np.clip(v - v.mean() + .5, 0, 1); hn = np.clip((h - np.percentile(h, 1)) / (np.percentile(h, 99) - np.percentile(h, 1)), 0, 1)
    Image.fromarray((np.stack([v, creux, ar, hn], -1) * 255 + .5).astype(np.uint8)[::-1]).save(SORTIE + "perso_%s_lumiere.png" % nom); print(nom, round(v.mean(), 2), round(v.std(), 2)); return v
# tissu : serge a gros fils, coups de brosse, usure, fils tires
on = bruit(5, 5, 2.) * 3; n = 128; ch = np.sin((X + on) * tau * n / S); tr = np.sin((Y + on * .7) * tau * n / S); da = ((np.floor((X + on) * n / S) + np.floor((Y + on * .7) * n / S)) % 2); h = np.where(da > 0, np.abs(ch), np.abs(tr)) * .9; c1, c2 = cellules(7); us = bruit(6, 6, 1.5); h += .5 * bruit(40, 8, 1.2) + .8 * bruit(4, 5, 2.2); val = .10 * bruit(5, 4, 2.) + .07 * bruit(18, 6, 1.4) - .10 * st(1.1, 1.8, us) + .12 * st(1.2, 2., bruit(9, 9, 1.4))
for _ in range(26): x0, y0, l, a = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(40, 190), rng.uniform(-.5, .5); dx = (X - x0 + S / 2) % S - S / 2; dy = (Y - y0 + S / 2) % S - S / 2; q = np.abs(dy * np.cos(a) - dx * np.sin(a)); p = dx * np.cos(a) + dy * np.sin(a); f = st(2.6, .6, q) * (np.abs(p) < l); h += f * 1.1; val += f * .12
T = finir("tissu", h, val, 6, 4, .7)
# cuir : grain, craquelures, griffures
a, b = cellules(64, .95); a2, b2 = cellules(13, .9); h = st(.0, .28, b) * 1.1 + st(.0, .10, b2 + .02 * bruit(30, 30, 1.2)) * 1.8 + .7 * bruit(5, 5, 2.2); val = .12 * bruit(5, 5, 2.) + .06 * bruit(22, 22, 1.4) - .10 * (1 - st(0, .10, b2))
for _ in range(34): x0, y0, l, a_ = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(25, 150), rng.uniform(0, 3.14); dx = (X - x0 + S / 2) % S - S / 2; dy = (Y - y0 + S / 2) % S - S / 2; q = np.abs(dy * np.cos(a_) - dx * np.sin(a_) + 6 * np.sin(dx * .02)); p = dx * np.cos(a_) + dy * np.sin(a_); f = st(3.0, .5, q) * np.clip(1 - (p / l) ** 2, 0, 1); h -= f * 1.4; val += f * .20
C = finir("cuir", h, val, 6, 5, .6)
# poil : faisceaux verticaux, pointes, brins clairs
fl = bruit(4, 2, 2.2) * 16; xs = (X + fl) % S; brins = np.zeros((S, S)); base = bruit(90, 2.2, 1.0); fa = bruit(16, 1.6, 1.4)
yy = Y; xi = (X + fl).astype(int) % S; base = base[yy, xi]; fa = fa[yy, xi]; h = -np.abs(base) * 1.0 + fa * 1.6; val = .13 * fa + .10 * -np.abs(base) + .08 * bruit(5, 5, 2.)
for _ in range(90): x0, y0, l = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(60, 260); dx = (X + fl - x0 + S / 2) % S - S / 2 + 10 * np.sin(Y * tau / S * 2 + x0); dy = (Y - y0 + S / 2) % S - S / 2; f = st(3.6, .8, np.abs(dx)) * np.clip(1 - (dy / l) ** 2, 0, 1); h += f * 1.2; val += f * rng.choice([.16, .20, -.18])
P = finir("poil", h, val, 5, 4, .9)
# peau : pores, rougeurs, taches, petits plis
a, b = cellules(96, .95); h = st(0, .25, b) * .6 + .9 * bruit(9, 9, 1.8) + .5 * bruit(30, 9, 1.4); por, _ = cellules(120, .95); h -= st(.22, .08, por) * 1.0; val = .10 * bruit(7, 7, 1.9) + .05 * bruit(26, 26, 1.4) - .08 * st(1.4, 2.2, bruit(34, 34, 1.2))
K = finir("peau", h, val, 6, 4, .4)
Image.fromarray((np.block([[T, C], [P, K]]) * 255).astype(np.uint8)).resize((1200, 1200)).save("C:/Users/berge/navigx-atelier/polissage/matieres_vue.png")
