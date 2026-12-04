# Huit planches sculptees en hauteur (2048 x 2048 = 2,8 m x 2,8 m), puis cuites : normale, creux, aretes, peinture au pinceau (filtre de Kuwahara).
import numpy as np
from scipy import ndimage as nd
from PIL import Image
S = 2048; B = 256; rng = np.random.default_rng(11); SORTIE = "C:/Users/berge/navigx-jeux/Carte-dechiree-Unity/Assets/Textures/"
def bruit(h, w, fx, fy, pente=1.6):
    """Bruit periodique : fx, fy = frequences moyennes (cycles par image)."""
    ky = np.fft.fftfreq(h) * h; kx = np.fft.fftfreq(w) * w; k = np.sqrt((kx[None] / fx) ** 2 + (ky[:, None] / fy) ** 2) + 1e-3; a = np.where(k < .35, 0, k ** -pente) * (k < 14)
    r = np.fft.ifft2(np.fft.fft2(rng.standard_normal((h, w))) * a).real; return r / r.std()
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
H = np.zeros((S, S)); V = np.zeros((S, S)); X, Y = np.meshgrid(np.arange(S), np.arange(B)); yy = (Y + .5) / B
for p in range(8):
    flot = bruit(B, S, 5, 1.2, 2.2) * 9; noeuds = []
    for _ in range(rng.integers(1, 4)):
        kx, ky, kr = rng.uniform(0, S), rng.uniform(.22, .78) * B, rng.uniform(13, 27); dx = (X - kx + S / 2) % S - S / 2; dy = Y - ky; d2 = (dx / (kr * 3.2)) ** 2 + (dy / (kr * 1.5)) ** 2; flot += np.sign(dy) * kr * 1.5 * np.exp(-d2) * (1 - np.exp(-np.abs(dy) / 5)); noeuds.append((dx, dy, kr))
    ch = nd.map_coordinates(bruit(B, S, 5, 26, 1.1), [np.clip(Y + flot, 0, B - 1), X], order=1, mode="nearest"); gros = nd.map_coordinates(bruit(B, S, 4, 7, 1.4), [np.clip(Y + flot, 0, B - 1), X], order=1, mode="nearest")
    fil = -np.abs(ch) * .9 + .45; h = fil * .75 + gros * 1.5
    h += bruit(B, S, 9, 2.4, 2.4) * 1.5                                       # coups d'herminette
    pos = np.cumsum(rng.uniform(90, 260, 14)); pos = pos[pos < S - 40]
    for q in pos: # facettes : marches douces en travers
        d = (X - q - (yy - .5) * rng.uniform(-60, 60) + S / 2) % S - S / 2; h += rng.uniform(.6, 2.0) * np.where(d > 0, np.exp(-d / 70.), 0) * st(0, 6, d)
    val = fil * .10 + gros * .085 + bruit(B, S, 3, 1.2, 2.4) * .06 + bruit(B, S, 14, 3, 1.8) * .035
    for dx, dy, kr in noeuds:
        r = np.sqrt(dx ** 2 + (dy * 1.15) ** 2); h += np.exp(-(r / kr) ** 2) * 3.2 - 3.6 * np.exp(-((r - kr * .95) / 3.2) ** 2) + np.sin(r * .9) * 1.0 * np.exp(-(r / kr) ** 2); val -= .30 * np.exp(-(r / (kr * .85)) ** 2) + .16 * np.exp(-((r - kr) / 6) ** 2)
    for _ in range(rng.integers(5, 9)): # fentes
        cx, cy, l, e = rng.uniform(0, S), rng.uniform(.1, .9) * B, rng.uniform(90, 420), rng.uniform(1.4, 3.6); d = (X - cx + S / 2) % S - S / 2; t = d / l; ligne = cy + 7 * np.sin(t * 5 + cx) + 3 * np.sin(t * 13) - .35 * flot; larg = e * np.clip(1 - t ** 2, 0, 1) ** .7; q = np.abs(Y - ligne); f = st(1.6, .2, q / (larg + .35)) * (np.abs(t) < 1); h -= f * 7; val -= f * .34; val += .10 * np.exp(-((Y - ligne + 4.5) / 3) ** 2) * (np.abs(t) < .9)
    for _ in range(rng.integers(6, 12)): # coups et entailles
        cx, cy, a, b = rng.uniform(0, S), rng.uniform(.05, .95) * B, rng.uniform(9, 42), rng.uniform(5, 16); d = (X - cx + S / 2) % S - S / 2; q = (d / a) ** 2 + ((Y - cy) / b) ** 2; h -= 3.2 * np.exp(-q * 1.3); val -= .05 * np.exp(-q)
    # bords arrondis, irreguliers, avec eclats
    for sens in (0, 1):
        di = (Y if sens == 0 else B - 1 - Y).astype(float); irr = (bruit(1, S, 18, 1, 1.5)[0] * 2.4 + bruit(1, S, 70, 1, 1.2)[0] * 1.1)[None]; d = di - 3 - irr
        for _ in range(rng.integers(5, 10)): cx, l, pf = rng.uniform(0, S), rng.uniform(16, 75), rng.uniform(5, 20); q = ((X[0] - cx + S / 2) % S - S / 2) / l; d -= (pf * np.clip(1 - q ** 2, 0, 1) ** .6 * (1 + .25 * np.sin(q * 11)))[None]
        h -= 26 * (1 - st(-6, 15, d)) ** 1.6; val -= .55 * (1 - st(-9, 5, d)); val += .20 * np.exp(-((d - 13) / 5.5) ** 2) * (.4 + .6 * st(-.6, .8, bruit(B, S, 16, 5)))
    H[p * B:(p + 1) * B] = h; V[p * B:(p + 1) * B] = val + rng.uniform(-.07, .07)
H = nd.gaussian_filter(H, .8, mode="wrap")
gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / 2; gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) / 2; k = .62; n = np.stack([-gx * k, -gy * k, np.ones_like(H)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
lar = [nd.gaussian_filter(H, s, mode="wrap") - H for s in (3, 9, 22)]
creux = np.clip(1 - sum(np.clip(q, 0, None) * w for q, w in zip(lar, (.14, .07, .035))), 0, 1); arete = np.clip(sum(np.clip(-q, 0, None) * w for q, w in zip(lar, (.22, .10, .04))), 0, 1)
dessus = n[..., 1] * .5  # lumiere peinte venant d'un cote, comme a la main
val = .52 + V + (creux - 1) * .42 + arete * .34 + dessus * .20
def kuwahara(a, r):
    m = nd.uniform_filter(a, r + 1, mode="wrap"); v = nd.uniform_filter(a * a, r + 1, mode="wrap") - m * m; d = r // 2; best = None
    for sx in (-d, d):
        for sy in (-d, d):
            mm = np.roll(m, (sy, sx), (0, 1)); vv = np.roll(v, (sy, sx), (0, 1))
            if best is None: best, bv = mm, vv
            else: c = vv < bv; best = np.where(c, mm, best); bv = np.where(c, vv, bv)
    return best
val = kuwahara(kuwahara(val, 8), 5); val = val + .55 * (val - nd.gaussian_filter(val, 6, mode="wrap")); val = np.clip(val, 0, 1)
def sauver(nom, *c): Image.fromarray((np.clip(np.stack(c, -1), 0, 1) * 255 + .5).astype(np.uint8)[::-1]).save(SORTIE + nom)
hn = np.clip((H - np.percentile(H, 1)) / (np.percentile(H, 99.5) - np.percentile(H, 1)), 0, 1)
sauver("planches_masques_lumiere.png", val, creux, arete, hn)
sauver("planches_normal.png", n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, n[..., 2] * .5 + .5)
Image.fromarray((val * 255).astype(np.uint8)[::-1]).resize((1024, 1024)).save("C:/Users/berge/navigx-atelier/polissage/planches_vue.png")
print("PLANCHES", val.mean(), val.std(), creux.mean(), arete.mean())
