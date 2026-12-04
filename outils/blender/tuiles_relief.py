# Relief sculpté des tuiles « style_* » : hauteur périodique (éclats de pierre, fentes et nœuds du bois, mèches de paille,
# coups de truelle), carte de normales à 512 px/m (OpenGL) et creux repeints dans la couleur. À lancer APRÈS peindre_tuiles.py.
#   python -I tuiles_relief.py <dossier tuiles>
import os
import sys

import numpy as np
from PIL import Image

D, T = sys.argv[1], 512
fx = np.fft.fftfreq(T)[None, :]; fy = np.fft.fftfreq(T)[:, None]


def bruit(g, sx, sy, angle=0.0):
    """Bruit périodique gaussien, étalé de sx, sy pixels (écart-type 1)."""
    b = np.fft.fft2(np.random.default_rng(g).normal(size=(T, T)))
    c, s = np.cos(angle), np.sin(angle)
    u, v = c * fx + s * fy, -s * fx + c * fy
    h = np.real(np.fft.ifft2(b * np.exp(-2 * np.pi ** 2 * ((u * sx) ** 2 + (v * sy) ** 2))))
    return (h - h.mean()) / h.std()


def cellules(g, n):
    """Worley périodique : distance au 1er et au 2e point, numéro du 1er."""
    r = np.random.default_rng(g); P = r.uniform(0, T, (n, 2))
    yy, xx = np.mgrid[0:T, 0:T]
    d1 = np.full((T, T), 1e9); d2 = d1.copy(); k1 = np.zeros((T, T), int)
    for k, (x, y) in enumerate(P):
        dx = np.abs(xx - x); dx = np.minimum(dx, T - dx); dy = np.abs(yy - y); dy = np.minimum(dy, T - dy)
        d = np.hypot(dx, dy)
        m = d < d1
        d2 = np.where(m, d1, np.minimum(d2, d)); k1 = np.where(m, k, k1); d1 = np.where(m, d, d1)
    return d1, d2, k1


def lisse(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bois(g, fentes=1.0, noeuds=3):
    """Fil selon x : nervures larges, fentes nettes, nœuds qui écartent le fil."""
    r = np.random.default_rng(g)
    yy, xx = np.mgrid[0:T, 0:T].astype(float)
    dec = np.zeros((T, T)); kn = np.zeros((T, T)); kc = np.zeros((T, T))
    for _ in range(noeuds):
        x, y, q = r.uniform(0, T), r.uniform(0, T), r.uniform(16, 26)
        dx = (xx - x + T / 2) % T - T / 2; dy = (yy - y + T / 2) % T - T / 2
        e = np.exp(-((dx / (q * 2.6)) ** 2 + (dy / (q * 1.6)) ** 2))
        dec += np.sign(dy) * e * q * 0.9
        rr = np.hypot(dx / 1.5, dy)
        kn += np.where(rr < q, 0.5 + 0.5 * np.cos(rr / q * 9.4), 0) * lisse(q - rr, 0, 5); kc += lisse(q - rr, 0, 5)
    nerv = bruit(g + 1, 150, 9) * 0.55 + bruit(g + 2, 90, 3.6) * 0.3
    idx = ((yy + dec).astype(int)) % T
    nerv = np.take_along_axis(nerv, idx, axis=0)
    f = bruit(g + 3, 120, 4.2); f = np.take_along_axis(f, idx, axis=0)
    fente = lisse(f, 1.75, 2.5) * fentes
    h = nerv * 0.42 - fente * 2.6 - kc * 0.4 + kn * 0.9
    return h, np.clip(fente + 0.35 * lisse(-nerv, 0.7, 1.8) + 0.5 * kc, 0, 1)


def pierre(g, n=16):
    """Facettes de taille, éclats aux bords, quelques fissures."""
    r = np.random.default_rng(g)
    d1, d2, k = cellules(g, n)
    yy, xx = np.mgrid[0:T, 0:T]
    px, py = r.normal(size=n), r.normal(size=n)
    h = bruit(g + 1, 46, 46) * 1.5
    bord = d2 - d1
    h += (px[k] * np.sin(2 * np.pi * xx / T) + py[k] * np.sin(2 * np.pi * yy / T)) * 0.25 + r.uniform(-0.8, 0.8, n)[k] * lisse(bord, 0, 16)
    e1, e2, _ = cellules(g + 7, 34)
    ecl = lisse(13 - e1, 0, 9) * (r.random(34)[cellules(g + 7, 34)[2]] < 0.55)
    fis = lisse(2.6 - np.abs(bruit(g + 3, 34, 34)) * 22, 0, 2.4) * lisse(bruit(g + 4, 70, 70), 0.5, 1.1)
    h = h - ecl * 1.5 - fis * 2.0 + bruit(g + 5, 7, 7) * 0.16
    return h, np.clip(ecl * 0.55 + fis + 0.35 * lisse(5 - bord, 0, 5), 0, 1)


def paille(g):
    """Mèches selon y : touffes, brins, quelques brins couchés."""
    m = bruit(g, 20, 130); b = bruit(g + 1, 4.2, 80); c = bruit(g + 2, 2.2, 46)
    cou = lisse(bruit(g + 3, 3.0, 60, 0.35), 1.9, 2.5) + lisse(bruit(g + 4, 3.0, 60, -0.4), 1.9, 2.5)
    h = m * 1.1 + b * 0.8 + c * 0.35 + cou * 1.8
    return h, np.clip(lisse(-(m * 0.6 + b), 0.7, 1.9) - cou, 0, 1)


def truelle(g):
    a = np.maximum(bruit(g, 60, 16, 0.5), bruit(g + 1, 60, 16, -0.7))
    d1, _, _ = cellules(g + 2, 16)
    trou = lisse(6 - d1, 0, 4)
    return a * 0.6 + bruit(g + 3, 30, 30) * 0.4 - trou * 1.2, np.clip(trou * 0.8 + 0.25 * lisse(-a, -0.2, 0.8), 0, 1)


def ardoise(g):
    a = bruit(g, 60, 26); b = np.floor(a * 1.6) / 1.6
    return b * 0.9 + a * 0.25 + bruit(g + 1, 80, 3.5) * 0.14, lisse(np.abs(a * 1.6 - np.round(a * 1.6)), 0.4, 0.5) * 0.4


L = {"style_pierre": (pierre(11), 1.1, 0.5), "style_pierre_claire": (pierre(31), 1.0, 0.42), "style_brique": (pierre(51, 8), 0.7, 0.4),
     "style_chaux": (truelle(71), 0.55, 0.1), "style_chaume": (paille(91), 1.0, 0.42), "style_chaume_sec": (paille(111), 0.9, 0.34),
     "style_bois": (bois(131), 1.0, 0.6), "style_meuble": (bois(151, 0.6, 2), 0.75, 0.5), "style_sol": (bois(171, 0.8, 3), 0.85, 0.5), "style_bardeau": (bois(191, 1.0, 2), 1.0, 0.55),
     "style_boiserie": (bois(211, 0.8, 1), 0.85, 0.45), "style_boiserie_ocre": (bois(231, 0.8, 1), 0.85, 0.45), "style_boiserie_rouge": (bois(251, 0.8, 1), 0.85, 0.45), "style_boiserie_verte": (bois(271, 0.8, 1), 0.85, 0.45),
     "style_ardoise": (ardoise(291), 0.9, 0.5), "style_feuille": (bois(311, 0.2, 0), 0.4, 0.2)}
for nom, ((h, creux), force, peint) in L.items():
    f = os.path.join(D, "tuile_%s.png" % nom)
    if not os.path.exists(f):
        continue
    h = h * 6.0 * force
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    k = 0.13 if "chaume" in nom else 0.3 if "chaux" in nom else 0.6
    n = np.dstack([-gx * k, gy * k, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(np.clip((n * 0.5 + 0.5) * 255, 0, 255).astype("u1")).save(os.path.join(D, "tuile_%s_n.png" % nom))
    im = np.asarray(Image.open(f).convert("RGB")).astype(float)
    violet = np.array([0.52, 0.42, 0.5])
    c = (creux * peint)[..., None]
    g_ = sum(map(ord, nom))      # plages de teinte : chaud, froid, vert, posées en touches à bord net
    for k_, (s0, seuil, t_) in enumerate(((34, 0.5, (1.07, 0.98, 0.9)), (28, 0.6, (0.92, 0.97, 1.06)), (18, 0.9, (1.06, 1.03, 0.94)), (14, 1.0, (0.88, 0.86, 0.92)))):
        etire = 3.0 if nom in ("style_bois", "style_meuble", "style_sol", "style_bardeau") or "boiserie" in nom else 1.0
        sx_, sy_ = (s0, s0 * 3) if "chaume" in nom else (s0 * etire, s0)
        mou = "chaux" in nom or "pierre" in nom or "brique" in nom      # enduit et pierre : passages fondus, jamais des taches
        m_ = lisse(bruit(g_ + 400 + k_, sx_ * (1.6 if mou else 1), sy_ * (1.6 if mou else 1)), seuil - (0.5 if mou else 0), seuil + (1.2 if mou else 0.3))[..., None]
        im = im * (1 + m_ * (np.array(t_) - 1) * (0.5 if mou else 0.65))
    haut = np.clip(h / (np.abs(h).max() + 1e-6), 0, 1)[..., None]
    im = im * (1 - c * (1 - violet)) * (1 + 0.14 * haut)
    Image.fromarray(np.clip(im, 0, 255).astype("u1")).save(f)
    print("RELIEF", nom, "pente moyenne %.2f" % float(np.hypot(gx, gy).mean() * k))
