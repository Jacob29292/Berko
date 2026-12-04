# Navire de La carte dechiree, deuxieme version, dessin original. Proue vers +y, flottaison z=0, 1 unite = 1 m.
# Chaque planche est une vraie piece a aretes cassees. Sommets : rgb = teinte, a = usure d'arete ;
# UV0 = (longueur, travers) en metres ; UV1 = (creux, hasard de la piece).
import bpy, sys, math, random
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True)
R = random.Random(7); PAS_FIN = .42; MARCHE = "--marche" in sys.argv  # modele simple : collisions et ombres
SORTIE = sys.argv[sys.argv.index("--") + 1]
BOIS = (.30, .142, .055); CLAIR = (.50, .285, .105); SOMBRE = (.105, .047, .024); NOIR = (.02, .014, .012)
VERT = (.012, .135, .135); ROUGE = (.27, .032, .022); OR = (.46, .185, .022); FER = (.022, .022, .025); CORDE = (.40, .26, .115)


class Lot:
    def __init__(s, nom): s.pli = []; s.nom = nom; s.v = []; s.f = []; s.c = []; s.uv = []; s.h = []; s.m = []; s.fu = []
    def piece(s, V, F, C, UV, mat, h=None, FU=None):
        b = len(s.v); h = R.random() if h is None else h
        s.v += [tuple(p) for p in V]; s.c += [tuple(c) for c in C]; s.uv += [tuple(u) for u in UV]; s.h += [h] * len(V)
        s.f += [tuple(i + b for i in f) for f in F]; s.m += [mat] * len(F); s.fu += FU if FU else [None] * len(F)


LOTS = {}
def lot(n): return LOTS.setdefault(n, Lot(n))
def nz(a): a = np.asarray(a, float); return a / (np.linalg.norm(a, axis=-1, keepdims=True) + 1e-12)
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def courbe(xs, ys):
    xs = np.array(xs, float); ys = np.array(ys, float); m = np.gradient(ys, xs)
    def f(x):
        x = np.clip(x, xs[0], xs[-1]); i = np.clip(np.searchsorted(xs, x) - 1, 0, len(xs) - 2); h = xs[i + 1] - xs[i]; t = (x - xs[i]) / h
        return (2*t**3 - 3*t**2 + 1)*ys[i] + (t**3 - 2*t**2 + t)*h*m[i] + (-2*t**3 + 3*t**2)*ys[i+1] + (t**3 - t**2)*h*m[i+1]
    return f


def ecarter(P, pas):
    """Reechantillonne un chemin a pas regulier."""
    P = np.asarray(P, float); d = np.linalg.norm(np.diff(P, axis=0), axis=1); u = np.concatenate([[0], np.cumsum(d)])
    n = max(2, int(math.ceil(u[-1] / pas)) + 1); q = np.linspace(0, u[-1], n)
    return np.stack([np.interp(q, u, P[:, k]) for k in range(3)], 1)


def planche(L, P, cote, w, e, col, mat="bois", c=.025, pas=.8, reech=True, jeu=.06, bombe=0):
    """Piece de bois le long de P. cote = direction de la largeur w ; e = epaisseur ; aretes cassees de c."""
    P = np.asarray(P, float)
    n0 = len(P)
    if mat in ("bois", "peint") and min(float(np.mean(w)), float(np.mean(e))) > .13 and c >= .03: c = max(c, .20 * min(float(np.mean(w)), float(np.mean(e))))  # grosses pieces : aretes bien arrondies
    if reech: P = ecarter(P, pas)
    x0 = np.linspace(0, 1, n0); x1 = np.linspace(0, 1, len(P)); cote = np.asarray(cote, float)
    if cote.ndim == 2 and len(cote) != len(P): cote = np.stack([np.interp(x1, x0, cote[:, k]) for k in range(3)], 1)
    if np.ndim(w) and len(w) != len(P): w = np.interp(x1, x0, w)
    n = len(P); T = nz(np.gradient(P, axis=0)); S = np.broadcast_to(np.asarray(cote, float), (n, 3)); S = nz(S - (S * T).sum(1, keepdims=True) * T); N = np.cross(S, T)
    w = np.broadcast_to(np.asarray(w, float), (n,)) / 2; e = np.broadcast_to(np.asarray(e, float), (n,)) / 2
    long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); hz = R.random()
    tint = np.array(col) * (1 + (hz - .5) * 2 * jeu) * np.array([1 + R.uniform(-.03, .03), 1, 1 + R.uniform(-.04, .04)])
    if long[-1] > .7 and max(w) > .02: # main d'homme : largeur, vrille et ligne jamais parfaites
        q_ = np.linspace(0, 1, n) * long[-1]; ph = hz * 40; gr_ = 1. if c >= .05 else 0.; w = w * (1 + (.035 + .055 * gr_) * np.sin(q_ * 1.9 + ph) + (.022 + .03 * gr_) * np.sin(q_ * 4.7 + ph * 2)); e = e * (1 + .075 * gr_ * np.sin(q_ * 2.6 + ph * 1.3)); an_ = (.016 * np.sin(q_ * 1.1 + ph * 3) + R.uniform(-.010, .010))[:, None] * (1 if max(w) < .35 else .4); S, N = S * np.cos(an_) + N * np.sin(an_), N * np.cos(an_) - S * np.sin(an_)
        if n > 2: P = P + S * ((.006 + .020 * gr_) * np.sin(q_ * 2.3 + ph) * np.sin(math.pi * np.linspace(0, 1, n)))[:, None] + N * ((.005 + .014 * gr_) * np.sin(q_ * 1.7 + ph * 1.7) * np.sin(math.pi * np.linspace(0, 1, n)))[:, None]
    bandes = [R.randrange(8) for _ in range(4)]; u0_ = R.random() * 2.8; wm, em = float(np.mean(w)), float(np.mean(e)); fin = mat in ("bois", "peint") and wm > .055 and em > .028 and long[-1] > .35 and L.nom != "roue" and not MARCHE
    # entailles : sur chacune des 4 aretes, (position, demi-longueur, profondeur) ; fentes : sur dessus et dessous
    eclats = [[] for _ in range(4)]; fentes = [[] for _ in range(4)]; mn = min(wm, em) * (1 if long[-1] > 1.1 else .45)
    if fin:
        for k_ in range(4):
            for _ in range(int(long[-1] * 1.15 + R.random())): eclats[k_].append((R.uniform(0, long[-1]), R.uniform(.035, .16), R.uniform(.3, 1.) ** 1.3 * min(.055, mn * .5)))
            if R.random() < .55: eclats[k_].append((R.choice([0, long[-1]]) , R.uniform(.05, .16), R.uniform(.6, 1.2) * min(.060, mn * .5)))
            if (wm if k_ in (0, 2) else em) > .075:
                for _ in range(int(long[-1] * .55 + R.random())): fentes[k_].append((R.uniform(0, long[-1]), R.uniform(.12, .55), R.uniform(.35, 1.) * min(.020, mn * .35)))
                if R.random() < .6: fentes[k_].append((R.choice([0, long[-1]]), R.uniform(.15, .45), min(.026, mn * .5)))
    gx_ = [R.uniform(-.45, .45) for _ in range(4)]; gf_ = [R.uniform(0, 6) for _ in range(4)]
    def prof(L_, l, pointu=1.):
        m_ = 0.
        for q0, dl, dp in L_:
            t_ = abs(l - q0) / dl
            if t_ < 1: m_ = max(m_, dp * (1 - t_ ** 1.6) ** pointu)
        return m_
    def facette(k_, l): # coups d'herminette : creux doux, longueurs inegales
        return .0042 * abs(math.sin(l * 7.3 + gf_[k_] + 1.3 * math.sin(l * 2.1 + gf_[k_] * 2))) + .0030 * math.sin(l * 3.1 + gf_[k_] * 3) if fin else 0.
    M = 28; ND = 7; godron = not MARCHE and mat == "or" and long[-1] > .7 and max(wm, em) < .11
    def section(a, b, l, vif):
        """Points dans l'ordre horaire : dessus, droite, dessous, gauche ; 7 par face."""
        cc0 = min(c, a * .45, b * .45); ec = [prof(eclats[k_], l, .8) if vif else 0. for k_ in range(4)]  # aretes : 0 haut-droite, 1 bas-droite, 2 bas-gauche, 3 haut-gauche
        r = []
        for f in range(4):
            h_, o_ = (a, b) if f in (0, 2) else (b, a); c0 = min(cc0 + ec[(f + 3) % 4] * 1.1, h_ * .8); c1 = min(cc0 + ec[f] * 1.1, h_ * .8); d_ = min(2.0 * cc0, h_ * .3)
            g = gx_[f] * h_ + .12 * h_ * math.sin(l * 2.3 + gf_[f]); lo_, hi_ = -h_ + c0 + d_, h_ - c1 - d_; lo_, hi_ = (lo_, hi_) if hi_ > lo_ + .01 else (-.004, .004); g = min(max(g, lo_ + (hi_ - lo_) * .15), hi_ - (hi_ - lo_) * .15); fp = prof(fentes[f], l, .5) if vif else 0.; ff = facette(f, l) if vif else 0.; dg = min(.004 + fp * .45, (hi_ - lo_) * .12)
            for t_, z_, u_ in ((-h_ + c0, 0., 1), (lo_, 0., 0), (g - dg, ff * .6, 0), (g, ff + fp, 0), (g + dg, ff * .6, 0), (hi_, 0., 0), (h_ - c1, 0., 1)):
                q_ = o_ - z_ - (.25 * ec[(f + 3) % 4] if t_ <= lo_ + 1e-6 and u_ else 0) - (.25 * ec[f] if t_ >= hi_ - 1e-6 and u_ else 0); x_, y_ = ((t_, q_), (q_, -t_), (-t_, -q_), (-q_, t_))[f]; r.append((x_, y_, u_ if u_ else (-.6 if z_ > .006 else 0.)))
        if godron and vif:
            bout = min(1, min(l, long[-1] - l) / .06); g_ = []
            for x, y, u in r: an_ = math.atan2(y / b, x / a); g_.append((x * (1 - .20 * bout + .24 * bout * abs(math.sin(l * 17 + an_)) ** .7), y * (1 - .20 * bout + .24 * bout * abs(math.sin(l * 17 + an_)) ** .7), .8 if abs(math.sin(l * 17 + an_)) > .8 else 0.))
            r = g_
        return r
    def anneau(i, k, recul, vif=True): a, b = max(.004, w[i] - k), max(.004, e[i] - k); o = P[i] + T[i] * recul; return [(o + S[i] * x + N[i] * y, u, x + y) for x, y, u in section(a, b, long[i] + recul, vif)]
    if godron:
        Lq = np.linspace(0, long[-1], max(6, int(long[-1] / .045))); I_ = lambda A_: np.stack([np.interp(Lq, long, A_[:, k]) for k in range(3)], 1)
        P, S, N = I_(P), nz(I_(S)), nz(I_(N)); T = nz(I_(T)); w = np.interp(Lq, long, w); e = np.interp(Lq, long, e); long = Lq; n = len(Lq)
    # anneaux supplementaires la ou une entaille ou une fente commence, culmine et finit
    if fin:
        sup = []
        for L_ in eclats:
            for q0, dl, _ in L_: sup += [q0 - dl, q0 - dl * .5, q0, q0 + dl * .5, q0 + dl]
        for L_ in fentes:
            for q0, dl, _ in L_: sup += [q0 - dl, q0, q0 + dl]
        base_ = list(np.arange(.0, long[-1], PAS_FIN)); Lq = np.array(sorted(x for x in base_ + sup if c * 2.2 < x < long[-1] - c * 2.2)); garde = []
        for x in Lq:
            if not garde or x - garde[-1] > .034: garde.append(x)
        Lq = np.concatenate([[0], garde, [long[-1]]]); I_ = lambda A_: np.stack([np.interp(Lq, long, A_[:, k]) for k in range(3)], 1)
        P, S, N = I_(P), nz(I_(S)), nz(I_(N)); T = nz(I_(T)); w = np.interp(Lq, long, w); e = np.interp(Lq, long, e); long = Lq; n = len(Lq)
    rings = [(anneau(0, c, 0, False), 0, 1.)] + [(anneau(0, 0, c), c, .7)] + [(anneau(i, 0, 0), long[i], 0.) for i in range(1, n - 1)] + [(anneau(n - 1, 0, -c), long[-1] - c, .7), (anneau(n - 1, c, 0, False), long[-1], 1.)]
    cz = section(wm, em, -9., False); KX = [(x / wm, y / em) for x, y, _ in cz]
    V = []; C = []; UV = []; F = []; FU = []
    for r, l, us in rings:
        for p, u, t in r: V.append(p); sb = .30 if u < -.3 else 1.; C.append((*(tint * sb), max(u, us, 0) * .95)); UV.append((l + hz * 37, t + hz * 11))
    m = len(rings)
    for k in range(m - 1):
        for j in range(M):
            a = k * M + j; j2 = (j + 1) % M; b = k * M + j2; F.append((a, b, b + M, a + M)); l0, l1 = rings[k][1], rings[k + 1][1]; f_ = j // ND
            vv = lambda jj: (KX[jj][0] if f_ in (0, 2) else KX[jj][1]) * .5 + .5
            FU.append([(l_ + u0_ + f_ * .7, (bandes[f_] + .012 + .976 * vv(jj)) * .35) for jj, l_ in ((j, l0), (j2, l0), (j2, l1), (j, l1))])
    F.append(tuple(range(M - 1, -1, -1))); F.append(tuple((m - 1) * M + j for j in range(M)))
    for q_ in (range(M - 1, -1, -1), range(M)): FU.append([(u0_ + .3 + KX[j][1] * em, (bandes[0] + .5 + .42 * KX[j][0]) * .35) for j in q_])
    L.piece(V, F, C, UV, mat, hz, FU)


def bloc(L, c, d, col, mat="bois", cc=.03, rz=0, **k):
    """Boite centree en c, dimensions d (x,y,z) ; fil dans le sens le plus long."""
    d = np.array(d, float); c = np.array(c, float); ax = np.eye(3); co, s = math.cos(rz), math.sin(rz); M = np.array([[co, -s, 0], [s, co, 0], [0, 0, 1]]); ax = (M @ ax.T).T
    i = int(np.argmax(d)); j = (i + 1) % 3; l = (i + 2) % 3
    planche(L, [c - ax[i] * d[i] / 2, c + ax[i] * d[i] / 2], ax[j], d[j], d[l], col, mat, cc, **k)


def tour(L, base, profil, col, mat="bois", n=14, axe=(0, 0, 1), cols=None):
    """Piece tournee : profil [(rayon, hauteur)]."""
    A = nz(np.array(axe, float)); X = nz(np.cross(A, [0, 1, 0] if abs(A[1]) < .9 else [1, 0, 0])); Y = np.cross(A, X); base = np.array(base, float); hz = R.random()
    rm = max(r for r, _ in profil); n = max(n, 40 if rm > .35 else 28 if rm > .18 else 18 if rm > .07 else 12 if rm > .04 else n)
    if not cols: # tournage : chaque ressaut est adouci (coupe des coins)
        for _ in range(2 if rm > .12 else 1 if rm > .035 else 0):
            q_ = [profil[0]]
            for (r0, z0), (r1, z1) in zip(profil[:-1], profil[1:]): q_ += [(r0 * .78 + r1 * .22, z0 * .78 + z1 * .22), (r0 * .22 + r1 * .78, z0 * .22 + z1 * .78)]
            profil = q_ + [profil[-1]]
    ir = .014 if mat == "bois" else .005; ph_ = hz * 50; H_ = [z for _, z in profil]; ht = max(H_) - min(H_)
    martele = mat in ("fer", "or") and rm > .055 and not cols; fentes_ = [(R.uniform(0, 6.28), R.uniform(.3, 1.), R.uniform(0, 1)) for _ in range(3)] if mat == "bois" and rm > .10 and ht > .25 else []
    if martele and ht > .12: # assez d'anneaux pour que les coups de marteau se voient
        q_ = [profil[0]]
        for (r0, z0), (r1, z1) in zip(profil[:-1], profil[1:]):
            k_ = max(1, int(math.hypot(r1 - r0, z1 - z0) / .06)); q_ += [(r0 + (r1 - r0) * t_ / k_, z0 + (z1 - z0) * t_ / k_) for t_ in range(1, k_ + 1)]
        profil = q_
    def creux_(a, z, r):
        if martele: # bosses plates, arretes molles : fer battu
            u_, v_ = a * r / .075, z / .075; return -.0052 * (abs(math.sin(u_ * 1.7 + math.sin(v_ * 1.3 + ph_) * 1.1)) * abs(math.sin(v_ * 1.9 + math.sin(u_ * 1.1 - ph_) * 1.2))) ** .6 * min(1, rm / .12)
        d_ = 0.
        for a0, f_, c_ in fentes_:
            e_ = abs((a - a0 - .12 * math.sin(z * 9 + a0) + math.pi) % (2 * math.pi) - math.pi); z_ = (z - min(H_)) / ht; m_ = max(0, 1 - abs(z_ - c_) / (.22 + .3 * f_)); d_ -= .018 * f_ * m_ ** .6 * max(0, 1 - e_ / .16)
        return d_
    V = []; C = []; UV = []; F = []; rs = [r for r, _ in profil]
    for k, (r, z) in enumerate(profil):
        av = rs[max(0, k - 1)]; ap = rs[min(len(rs) - 1, k + 1)]; us = float(np.clip((r - (av + ap) / 2) * 90, 0, 1))
        cl = cols[k] if cols else col
        for j in range(n):
            a = 2 * math.pi * j / n; ri = max(.002, r * (1 + ir * math.sin(a * 3 + ph_ + z * 3) + ir * .6 * math.sin(a * 5 - ph_ + z * 7)) + (creux_(a, z, r) if r > .04 else 0)); V.append(base + A * z + (X * math.cos(a) + Y * math.sin(a)) * ri); C.append((*(np.array(cl) * (1 + (hz - .5) * .1)), us * .8)); UV.append((z + hz * 9, (int(hz * 8) + .06 + .88 * (1 - abs(((j / n + .25) % 1) * 2 - 1))) * .35))
    for k in range(len(profil) - 1):
        for j in range(n): a = k * n + j; b = k * n + (j + 1) % n; F.append((a, b, b + n, a + n))
    F.append(tuple(range(n - 1, -1, -1))); F.append(tuple((len(profil) - 1) * n + j for j in range(n)))
    L.piece(V, F, C, UV, mat, hz)
    if mat == "fer" and rm > .13 and .05 < ht < .30: # cerclage : rivets
        zr = (max(H_) + min(H_)) / 2; nr = max(5, int(rm * 2 * math.pi / .24))
        for k in range(nr): a = 2 * math.pi * (k + hz) / nr; d_ = X * math.cos(a) + Y * math.sin(a); tour(L, base + A * zr + d_ * (rm - .008), [(.026, 0), (.025, .010), (.016, .022), (.004, .026)], FER, "fer", 6, d_)


def corde(L, P, r=.045, col=CORDE, n=7, pas=1.2, mou=0, mat="corde"):
    P = np.asarray(P, float); droit_c = len(P) == 2; fin_c = (len(P) > 2 and r < .075) or (len(P) == 2 and r >= .045 and r < .14)
    if mat == "corde" and .03 <= r <= .065: r = r * 1.25; n = max(n, 8)
    if mou and len(P) == 2:
        t = np.linspace(0, 1, 13)[:, None]; P = P[0] * (1 - t) + P[1] * t; P[:, 2] -= mou * 4 * t[:, 0] * (1 - t[:, 0])
    elif len(P) == 2: P = ecarter(P, pas * 3)
    else: P = ecarter(P, min(pas * .15, .085, .03 if mat == 'fer' and len(P) < 40 and not MARCHE else 1) if r < .2 else pas)
    T = nz(np.gradient(P, axis=0)); ref = np.array([0, 0, 1.]) if abs(T[0][2]) < .9 else np.array([1., 0, 0]); V = []; C = []; UV = []; F = []
    l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); hz = R.random()
    ecoute = mat == "corde_voile" and droit_c and r >= .03; tors = (mat == "corde" or ecoute) and r >= .026 and (fin_c or ecoute) and not MARCHE
    if tors:
        lq = np.arange(0, l[-1], max(.022, r * .62) if len(P) > 4 and l[-1] < 40 and not droit_c else max(.05, r * 1.05)); P = np.stack([np.interp(lq, l, P[:, k]) for k in range(3)], 1); T = nz(np.gradient(P, axis=0)); l = lq; n = 12
    Xp = None
    for i in range(len(P)):
        X = nz(np.cross(T[i], ref)) if Xp is None else nz(Xp - T[i] * (Xp @ T[i])); Xp = X if tors else None; Y = np.cross(T[i], X)
        for j in range(n):
            a = 2 * math.pi * j / n; rr = r * (.80 + .26 * abs(math.cos(1.5 * (a - l[i] / r * .62))) ** .8) if tors else r; V.append(P[i] + (X * math.cos(a) + Y * math.sin(a)) * rr); sb = .42 if tors and rr < r * .90 else 1.; C.append((col[0] * sb, col[1] * sb, col[2] * sb, 0)); UV.append((l[i], j / n))
    for k in range(len(P) - 1):
        for j in range(n): a = k * n + j; b = k * n + (j + 1) % n; F.append((a, b, b + n, a + n))
    F.append(tuple(range(n - 1, -1, -1))); F.append(tuple((len(P) - 1) * n + j for j in range(n)))
    L.piece(V, F, C, UV, mat, hz)


def poulie(L, c, t=.2):
    for s in (-1, 1): tour(L, np.array(c) + [s * t * .22 - t * .12, 0, 0], [(t * .55, 0), (t * .8, t * .08), (t * .8, t * .18), (t * .55, t * .26)], SOMBRE, n=10, axe=(1, 0, 0))


# ------------------------------------------------------------------ forme de coque
ZK = -3.2; BM = 5.6; UQ = .345
sec = courbe([0, .06, .16, .30, .45, .58, .72, .86, 1], [.05, .30, .60, .84, .965, 1, .985, .945, .915])
def zs(u): u = np.asarray(u, float); return 3.95 + np.where(u > .48, 2.75 * np.abs((u - .48) / .52) ** 2.1, 2.5 * np.abs((.48 - u) / .48) ** 2)
def zq(u): return 6.75 + 2.0 * np.clip((UQ - np.asarray(u, float)) / UQ, 0, 1) ** 1.9
def ys(t): return -15.4 - 2.5 * np.clip(t, 0, 2) ** 1.15
def yb(t): tt = np.clip(t, 0, 1.1); return 12.4 + 4.9 * tt ** .85 - .6 * st(.8, 1.1, tt)
def coque(u, t):
    """Point tribord (x>0) : u 0 poupe .. 1 proue ; t 0 quille .. 1 lisse .. 2 haut du chateau."""
    u = np.asarray(u, float); t = np.asarray(t, float); u, t = np.broadcast_arrays(u, t); tb = np.clip(t, 0, 1)
    y = ys(t) + (yb(t) - ys(t)) * u
    z = np.where(t <= 1, ZK + (zs(u) - ZK) * tb, zs(u) + (zq(u) - zs(u)) * (t - 1))
    s = np.where(t <= 1, sec(tb), .915 - .19 * np.clip(t - 1, 0, 1) ** 1.2)
    n = 1.75 + 1.5 * tb; av = 1 - np.clip((u - .5) / .5, 0, 1) ** n
    av = av * (1 - .0) ; k = .10 + .68 * st(.1, .75, tb); ar = 1 - (1 - k) * np.clip((.46 - u) / .46, 0, 1) ** 2.0
    return np.stack([np.maximum(.16, BM * s * av * ar), y, z], -1)
def uq_fin(t): return UQ + .055 * (1 - (t - 1)) ** 2
def demi(y, z):
    u = .5; t = .6
    for _ in range(40):
        u = float(np.clip((y - ys(t)) / (yb(t) - ys(t)), 0, 1)); a = float(zs(u)); t = (z - ZK) / (a - ZK) if z <= a else 1 + (z - a) / (float(zq(u)) - a); t = float(np.clip(t, 0, 2))
    return float(coque(u, t)[0]), u, t
def normale(u, t):
    e = 1e-3; a = coque(np.clip(u + e, 0, 1), t) - coque(np.clip(u - e, 0, 1), t); b = coque(u, np.clip(t + e, 0, 2)) - coque(u, np.clip(t - e, 0, 2)); return nz(np.cross(a, b) * -1)
def ligne(t, u0, u1, n=60, dehors=0., s=1, dz=0.):
    u = np.linspace(u0, u1, n); p = coque(u, t); N = normale(u, np.broadcast_to(t, u.shape)); N = np.where(N[:, :1] < 0, -N, N); p = p + N * dehors; p[:, 2] += dz; p[:, 0] *= s; return p, N * np.array([s, 1, 1])

SABORDS = [1.3, 3.4, 5.5]
def coupes(t, e=.0):
    """Intervalles de u a couper a la hauteur t (e = demi hauteur de la piece)."""
    r = []
    for q in SABORDS:
        u = (q - float(ys(t))) / float(yb(t) - ys(t)); z = ZK + (float(zs(u)) - ZK) * t; du = .54 / float(yb(t) - ys(t))
        if t <= 1 and 2.6 + .25 < z + e and z - e < 2.6 + 1.10: r.append((u - du, u + du))
    return r
def decouper(a, b, trous):
    L_ = [(a, b)]
    for x, y in trous: L_ = [q for (m, n) in L_ for q in ((m, min(n, x)), (max(m, y), n)) if q[1] - q[0] > .006]
    return L_
BRASL = []; K = lot("coque")
def bordage(t0, t1, col, u0, u1, e=.15, dehors=0., couleur=None):
    tm = (t0 + t1) / 2
    for s in (-1, 1):
        u = u0 + (R.uniform(0, .05))*0; bords = [u0]
        while True:
            u = bords[-1] + R.uniform(.14, .24)
            if u > u1 - .07: break
            bords.append(u)
        bords.append(u1)
        for a, b in [q for x_, y_ in zip(bords[:-1], bords[1:]) for q in decouper(x_, y_, coupes(tm, .13))]:
            n = max(4, int((b - a) * 34 / .75)); uu = np.linspace(a + .0006, b - .0006, n); p0 = coque(uu, t0); p1 = coque(uu, t1); P = (p0 + p1) / 2; W = np.linalg.norm(p1 - p0, axis=1) - .026; S = nz(p1 - p0)
            N = normale(uu, np.full(n, tm)); N = np.where(N[:, :1] < 0, -N, N); P = P + N * (dehors + R.uniform(-.020, .026)); P[:, 0] *= s; S[:, 0] *= s
            planche(K, P, S, W, e, col, reech=False, c=.034, jeu=.26 if col in (BOIS, SOMBRE) else .17, mat="peint" if col in (VERT, ROUGE) else "bois")
            for k_ in (1, n - 2):
                if tm > .40 and n > 4:
                    for f_ in (-.28, .28): q_ = P[k_] + S[k_] * W[k_] * f_; n_ = N[k_] * np.array([s, 1, 1]); tour(K, q_ + n_ * (e / 2 - .008), [(.030, 0), (.028, .012), (.016, .022), (.004, .024)], FER, "fer", 5, n_)
tt = np.linspace(0, 1, 17)
for i in range(16):
    tm = (tt[i] + tt[i + 1]) / 2
    z = ZK + (3.95 - ZK) * tm
    if tm < .435: col = ROUGE
    elif tm < .66: col = BOIS
    elif tm < .70: col = SOMBRE
    elif tm < .88: col = VERT
    else: col = BOIS
    bordage(tt[i], tt[i + 1], col, 0, .9985)
for i, (a, b) in enumerate(zip(np.linspace(1, 2, 6)[:-1], np.linspace(1, 2, 6)[1:])):
    bordage(a, b, VERT if 1 <= i <= 3 else BOIS, 0, float(uq_fin((a + b) / 2)))
# preceintes : grosses pieces courbes
for t, w, e, col in ((.445, .38, .40, SOMBRE), (.665, .46, .50, SOMBRE), (.702, .13, .54, OR), (.885, .34, .38, SOMBRE), (.908, .10, .42, OR)):
    for s in (-1, 1):
      for ua, ub_ in decouper(0, .997, coupes(t, w / 2)):
        P, N = ligne(t, ua, ub_, 60, .06 + max(0, e / 2 - .16), s); planche(K, P, np.cross(np.gradient(P, axis=0), N), w, e, col, mat="or" if col == OR else "bois", c=.05, pas=.6)
for s in (-1, 1):
    P, N = ligne(1., 0, uq_fin(1.) , 30, .10, s); planche(K, P, np.cross(np.gradient(P, axis=0), N), .30, .30, SOMBRE, c=.05)
    P, N = ligne(1.03, 0, uq_fin(1.03), 30, .14, s); planche(K, P, np.cross(np.gradient(P, axis=0), N), .07, .34, OR, mat="or")
# doublure continue derriere les bordages : plus de jour entre les planches
def doublure(ta, tb, uf, nt):
    for s in (-1, 1):
        V = []; F = []; nu = 60
        for t in np.linspace(ta, tb, nt):
            uu = np.linspace(0, uf(t), nu); q = coque(uu, t); N = normale(uu, np.full(nu, t)); N = np.where(N[:, :1] < 0, -N, N); pr_ = np.where(t < .62, .21, np.where(uu < .35, .18, .105)); q = q - N * pr_[:, None]; q[:, 0] = np.maximum(.02, q[:, 0]) * s; q[:, 1] += .12 * (1 - uu) ** 8; V += list(q)
        for j in range(nt - 1):
            for i in range(nu - 1):
                a = j * nu + i; m = (V[a] + V[a + nu + 1]) / 2
                if not any(abs(m[1] - q) < .62 and 2.75 < m[2] < 3.80 for q in SABORDS): F.append((a, a + 1, a + nu + 1, a + nu))
        K.piece(V, F, [(.30, .165, .085, 0)] * len(V), [(v[1], v[2]) for v in V], "bois")
def vaigrage(zs_, y0, y1, haut, mat_col, retrait):
    if MARCHE: return
    for j, (za, zb) in enumerate(zip(zs_[:-1], zs_[1:])):
        zm = (za + zb) / 2
        for s in (-1, 1):
            y = y0; yf = y1
            while y1 > 10 and yf > y0 and demi(yf, zm)[0] - retrait < .52: yf -= .1
            while y < yf - .2:
                f = min(yf, y + R.uniform(1.8, 3.4)); f = yf if yf - f < .7 else f; q = np.linspace(y, f, max(2, int((f - y) / .3) + 1)); w_ = np.array([demi(v, zm)[0] - retrait for v in q]); P = np.stack([s * w_, q, np.full(len(q), zm)], 1)
                dw = np.array([demi(v, zb)[0] - demi(v, za)[0] for v in q]); cote = nz(np.stack([s * dw, 0 * q, np.full(len(q), zb - za)], 1)); larg = np.sqrt(dw ** 2 + (zb - za) ** 2) - .022
                fen = any(abs((y + f) / 2 - v) < (f - y) / 2 + .75 for v in (-13.6, -10.6)) and 3.55 < zm < 4.95 and y1 < 0
                if len(q) > 1 and w_.min() > .5:
                    if not fen: planche(K, P, cote, larg, .10, mat_col, c=.012, pas=.6, jeu=.15)
                    else:
                        for m_, n_ in decouper(y, f, [(-14.35, -12.85), (-11.35, -9.85)]):
                            q2 = np.linspace(m_, n_, max(2, int((n_ - m_) / .3) + 1)); w2 = np.array([demi(v, zm)[0] - retrait for v in q2]); d2 = np.array([demi(v, zb)[0] - demi(v, za)[0] for v in q2]); c2 = nz(np.stack([s * d2, 0 * q2, np.full(len(q2), zb - za)], 1))
                            if n_ - m_ > .3: planche(K, np.stack([s * w2, q2, np.full(len(q2), zm)], 1), c2, np.sqrt(d2 ** 2 + (zb - za) ** 2) - .022, .10, mat_col, c=.012, pas=.6, jeu=.15)
                y = f
ZCV, ZPV = -.30, 2.6
doublure(0, 1, lambda t: .985, 26); doublure(1, 1.97, lambda t: float(uq_fin(t)) - .004, 12)
vaigrage(np.linspace(ZCV + .02, ZPV - .20, 6), -11.0, 9.8, 0, BOIS, .262); vaigrage(np.linspace(ZPV + .05, 5.95 - .25, 7), -16.4, -7.3, 0, BOIS, .245); vaigrage(np.linspace(ZPV + .05, 4.22, 5), 8.75, 15.5, 0, BOIS, .30)
def vaigrage_proue(z0, rangs, nj):
    """Planches et membrures a l'interieur du pavois avant, le long de la tonture."""
    if MARCHE: return
    def pt(u, f, ret, s):
        z = z0 + (float(zs(u)) - .06 - z0) * f; t = min(1., (z - ZK) / (float(zs(u)) - ZK)); p = coque(u, t); n_ = normale(u, t); n_ = n_ if n_[0] > 0 else -n_
        q = p - n_ * np.array([1, 1, 0]) / max(.3, np.linalg.norm(n_[:2])) * ret; return np.array([s * max(.03, q[0]), q[1], z])
    for s in (-1, 1):
        for j in range(rangs):
            u = .775 + .01 * (j % 2)
            while u < .955:
                f = min(.965, u + R.uniform(.06, .11)); f = .965 if .965 - f < .03 else f; U = np.linspace(u, f - .0006, max(3, int((f - u) / .012)))
                a = np.array([pt(v, j / rangs, .165, s) for v in U]); b = np.array([pt(v, (j + 1) / rangs, .165, s) for v in U])
                planche(K, (a + b) / 2, nz(b - a), np.linalg.norm(b - a, axis=1) - .020, .09, BOIS, c=.014, pas=.5, jeu=.15); u = f
        for u in np.linspace(.79, .93, nj): planche(K, np.array([pt(u, f, .28, s) for f in np.linspace(0, .97, 7)]), nz(pt(u + .004, .5, .28, s) - pt(u - .004, .5, .28, s)), .24, .20, SOMBRE, c=.05, pas=.5)
vaigrage_proue(4.47, 4, 4)
# etrave et quille
P = np.array([[0, float(yb(t)) + .06, float(ZK + (zs(1.) - ZK) * t)] for t in np.linspace(0, 1, 20)])
planche(K, P, [1, 0, 0], .55, .75, SOMBRE, c=.07, pas=.5)
planche(K, [[0, -16, ZK], [0, 12.6, ZK]], [1, 0, 0], .5, .6, ROUGE, c=.06, mat="peint")
# console centrale sous le goeland
t = np.linspace(0, 1, 20); planche(K, np.stack([0 * t, 14.6 + 4.2 * t ** .9, 1.9 + 2.25 * t ** 1.7], 1), [1, 0, 0], .50, .55 * (1 - .4 * t).mean(), SOMBRE, c=.06, reech=False)
# lisse de plat-bord
for s in (-1, 1):
    P, N = ligne(1., uq_fin(1.) - .004, .985, 70, -.04, s, .10); planche(K, P, N * np.array([1, 1, 0]), .64, .28, SOMBRE, c=.06, pas=.5)
    P, N = ligne(1., uq_fin(1.), .985, 70, -.04, s, -.04); planche(K, P, N * np.array([1, 1, 0]), .40, .07, OR, mat="or", c=.02, pas=.6)
    # flanc avant du chateau : grande volute descendante
    tq = np.linspace(1, 2, 18); P = coque(uq_fin(tq), tq); P[:, 0] = (P[:, 0] + .02) * s; P[:, 1] += .06; planche(K, P, [1, 0, 0], .46, .34, SOMBRE, c=.06, pas=.3)
    a = np.linspace(0, 4.6 * math.pi / 2, 30); rr = np.linspace(.56, .12, 30); c0 = P[0] + [0, .34, .40]; Q = np.stack([np.full(30, c0[0]), c0[1] + rr * np.sin(a) * 1.0, c0[2] - rr * np.cos(a)], 1); planche(K, Q, [1, 0, 0], .42, .24, OR, mat="or", c=.04, pas=.12)
    # dedans : vaigrage du pavois, montants
    for j, (d0, d1) in enumerate(((2.62, 2.98), (3.0, 3.36), (3.38, 3.74), (3.76, 4.05))):
        U = np.linspace(.36, .80, 40); pts = []
        for u in U:
            z = (d0 + d1) / 2; tz = min(1, (z - ZK) / (float(zs(u)) - ZK)); p = coque(u, tz); pts.append([s * (p[0] - .20), p[1], z])
        pts = np.array(pts)
        yy = pts[:, 1]
        for m, n in decouper(yy[0], yy[-1], [(q - .56, q + .56) for q in SABORDS] if j < 3 else []):
            k_ = max(2, int((n - m) / .6) + 1); q_ = np.linspace(m, n, k_); pl = np.stack([np.interp(q_, yy, pts[:, 0]), q_, pts[0, 2] + 0 * q_], 1)
            for a in range(0, k_ - 1, 5): planche(K, pl[a:a + 6], [0, 0, 1], d1 - d0 - .015, .08, BOIS, c=.015, reech=False, jeu=.15)
    for y in np.arange(-6.2, 8.4, 1.55):
        if min(abs(y - q) for q in SABORDS) < .85: continue
        w, u, t = demi(y, 3.3); bloc(K, (s * (w - .34), y, 3.28), (.22, .24, 1.45), SOMBRE, cc=.04)

# ------------------------------------------------------------------ ponts
D = lot("ponts")
def pont(z, y0, y1, col=CLAIR, pas=.58, marge=.10, trous=(), ep=.14):
    xs = np.arange(-6, 6.01, pas) + pas / 2; Y = np.arange(y0, y1 + .01, .2); H = np.array([demi(y, z)[0] - marge for y in Y])
    V = []; F = []
    for y_, h_ in zip(Y, H): V += [(-max(h_, .02), y_, z - ep - .035), (max(h_, .02), y_, z - ep - .035)]
    for k_ in range(len(Y) - 1):
        ym_ = Y[k_] + .1
        if not any(ty0 - .75 < ym_ < ty1 for (_, _, ty0, ty1) in trous): F.append((2 * k_, 2 * k_ + 1, 2 * k_ + 3, 2 * k_ + 2))
        else:
            for (tx0, tx1, ty0, ty1) in trous: b_ = len(V); V += [(tx0, Y[k_], z - ep - .035), (tx0, Y[k_ + 1], z - ep - .035), (tx1, Y[k_], z - ep - .035), (tx1, Y[k_ + 1], z - ep - .035)]; F += [(2 * k_, b_, b_ + 1, 2 * k_ + 2), (b_ + 2, 2 * k_ + 1, 2 * k_ + 3, b_ + 3)]
    D.piece(V, F, [(*SOMBRE, 0)] * len(V), [(v[1], v[0]) for v in V], "bois")
    for x in xs:
        ok = H > abs(x) + pas * .3
        if not ok.any(): continue
        a, b = Y[ok][0], Y[ok][-1]; morceaux = [(a, b)]
        for (tx0, tx1, ty0, ty1) in trous:
            if tx0 - .01 < x < tx1 + .01: morceaux = [q for (m, n) in morceaux for q in ((m, min(n, ty0)), (max(m, ty1), n)) if q[1] - q[0] > .25]
        for m, n in morceaux:
            c = m
            while c < n - .05:
                f = min(n, c + R.uniform(2.8, 5.6)); f = n if n - f < 1 else f
                planche(D, [[x, c, z - ep / 2 + R.uniform(-.008, .008)], [x, f - .012, z - ep / 2 + R.uniform(-.008, .008)]], [1, 0, 0], pas - .014, ep, col, c=.014, pas=1.0, jeu=.17); [tour(D, (x + dx_, yy_, z - .008), [(.030, 0), (.029, .010), (.017, .020), (.004, .021)], FER, 'fer', 5) for dx_ in (-pas * .27, pas * .27) for yy_ in (c + .12, f - .13) if f - c > .5]; c = f
ZP, ZF, ZD = 2.6, 4.45, 5.95
def plafond(z, y0, y1, pas=.50, trou=None):
    if MARCHE: return
    zc = z - .185; Y = np.arange(y0, y1 + .01, .25); H = np.array([max(.1, demi(y, z - .2)[0] - .30) for y in Y])
    for x in np.arange(-6, 6, pas) + pas / 2:
        ok = H > abs(x) + pas * .4
        if not ok.any(): continue
        a, b = Y[ok][0], Y[ok][-1]; mor = [(a, b)]
        if trou and trou[0] - .1 < x < trou[1] + .1: mor = [(m, n) for m, n in ((a, trou[2] - .8), (trou[3] + .8, b)) if n - m > .4]
        for m, n in mor:
            c = m
            while c < n - .1:
                f = min(n, c + R.uniform(2.0, 4.0)); f = n if n - f < .8 else f; planche(D, [[x, c, zc], [x, f - .015, zc]], [1, 0, 0], pas - .03, .035, BOIS, c=.010, pas=1.0, jeu=.14); c = f
    for y in np.arange(y0 + .6, y1 - .3, 1.7):
        w = max(.2, demi(y, z - .25)[0] - .34)
        if trou and trou[2] - .95 < y < trou[3] + .95: continue
        planche(D, [[-w, y, zc - .045], [w, y, zc - .045]], [0, 1, 0], .24, .075, SOMBRE, c=.03, pas=.5)
ECOUT = (-1.5, 1.5, -2.4, .9 - 2.2 + .2)
pont(ZP, -17, 14.4, trous=[(-1.3, 1.3, 2.4, 5.2)])
pont(ZF, 8.6, 16.2, CLAIR)
pont(ZD, -18, -6.7, CLAIR)
plafond(ZD, -16.6, -7.2); plafond(ZP, -11.2, 10.0, trou=(-1.3, 1.3, 2.4, 5.2)); plafond(ZF, 8.9, 13.5)
# cale : panneau ouvert, escalier, plancher, membrures
ZC = -.30
for s in (-1, 1): bloc(D, (s * 1.50, 3.8, ZP + .13), (.36, 3.4, .40), SOMBRE, cc=.09)
bloc(D, (0, 2.28, ZP + .13), (3.3, .36, .40), SOMBRE, cc=.09); bloc(D, (0, 5.3, ZP + .02), (3.0, .26, .12), SOMBRE, cc=.03)
pont(ZC, -11.5, 10.4, BOIS, marge=.30)
for y in np.arange(-10.8, 10.2, 1.75):
    for s in (-1, 1):
        pts = np.array([[s * (demi(y, z)[0] - .33), y, z] for z in np.linspace(ZC, ZP - .2, 9)]); planche(D, pts, [0, 1, 0], .26, .26, SOMBRE, c=.05)
    if not 1.9 < y < 5.6: t = np.linspace(-1, 1, 9); w = demi(y, ZP - .3)[0] - .2; planche(D, np.stack([t * w, np.full(9, y), ZP - .34 + .05 * (1 - t ** 2)], 1), [0, 1, 0], .28, .26, SOMBRE, c=.05)
# gouttieres le long de la coque
for z, y0, y1 in ((ZP, -6.8, 8.6), (ZF, 8.8, 15.6), (ZD, -17.4, -6.8)):
    for s in (-1, 1):
        P = np.array([[s * (demi(y, z + .05)[0] - .20), y, z + .04] for y in np.arange(y0, y1, .5)]); planche(D, P, [1, 0, 0], .34, .16, SOMBRE, c=.04)
# poutre et mur avant du chateau
def mur(y, z0, z1, portes, sens):
    H = demi(y, (z0 + z1) / 2)[0] - .12; x = -H
    while x < H:
        w = R.uniform(.34, .46); w = min(w, H - x); xm = x + w / 2; dedans = [p for p in portes if p[0] - .02 < xm < p[1] + .02]
        bas = [(z0, z1)]
        for p in dedans: bas = [(a, b) for (m, n) in bas for (a, b) in ((m, p[2]), (p[3], n)) if b - a > .06]
        for a, b in bas: planche(D, [[xm, y + R.uniform(-.015, .015), a], [xm, y, b]], [1, 0, 0], w - .014, .14, BOIS, c=.02, pas=1, jeu=.15)
        x += w
HM = ZD - ZP
mur(-7.2, ZP, ZD - .14, [(-.85, .85, ZP, ZP + 2.35), (-2.35, -1.45, ZP + 1.05, ZP + 2.1), (1.45, 2.35, ZP + 1.05, ZP + 2.1)], 1)
mur(8.8, ZP, ZF - .14, [(-.8, .8, ZP, ZP + 1.62)], -1)
def poteau(x, y, z0, z1, l=.34): planche(D, [[x, y, z0], [x, y, z1]], [1, 0, 0], l * 1.25, l * 1.25, SOMBRE, c=.06, pas=.6)
for x in (-4.2, -1.05, 1.05, 4.2): poteau(x, -7.08, ZP, ZD, .36)
for x in (-1.0, 1.0, -3.4, 3.4): poteau(x, 8.72, ZP, ZF, .32)
for z, y, h in ((ZD - .10, -6.82, .44), (ZF - .10, 8.52, .40)):
    w = demi(y, z)[0] - .1; t = np.linspace(-1, 1, 25); planche(D, np.stack([t * w, np.full(25, y), z + 0 * t], 1), [0, 1, 0], .42, h, SOMBRE, c=.06, pas=.5); planche(D, np.stack([t * w, np.full(25, y + (.27 if y < 0 else -.27)), z + 0 * t], 1), [0, 0, 1], .10, .05, OR, mat="or", c=.02)
def linteau(x0, x1, y, z): t = np.linspace(0, 1, 15); planche(D, np.stack([x0 + (x1 - x0) * t, np.full(15, y), z + .20 * np.sin(math.pi * t)], 1), [0, 1, 0], .30, .30, SOMBRE, c=.05, pas=.2)
linteau(-1.15, 1.15, -7.05, ZP + 2.42); linteau(-1.1, 1.1, 8.7, ZP + 1.66)
for s in (-1, 1):
    x = s * 1.9
    for dx in (-.5, 0, .5): bloc(D, (x + dx, -7.06, ZP + 1.57), (.10, .16, 1.15), OR, mat="or", cc=.02)
    for dz in (1.02, 1.57, 2.12): bloc(D, (x, -7.06, ZP + dz), (1.1, .18, .10), OR, mat="or", cc=.02)
    bloc(D, (x, -7.12, ZP + 1.57), (.95, .03, 1.1), (1, .62, .22), mat="verre")
# escaliers
def escalier(x, y0, z0, y1, z1, l, n, rampe_=True):
    for k in range(n):
        f = (k + 1) / n; y = y0 + (y1 - y0) * (k + .5) / n; z = z0 + (z1 - z0) * f; bloc(D, (x, y, z - .06), (l, abs(y1 - y0) / n + .07, .12), CLAIR, cc=.03, jeu=.15)
        bloc(D, (x, y + (y1 - y0) / n * .42, z - (z1 - z0) / n / 2 - .06), (l, .05, (z1 - z0) / n), BOIS, cc=.01)
    for s in (-1, 1):
        planche(D, [[x + s * (l / 2 + .05), y0 - (y1 - y0) * .05, z0 + .05], [x + s * (l / 2 + .05), y1, z1 - .05]], [0, 0, 1], .52, .22, SOMBRE, c=.06, pas=.6)
        if not rampe_: continue
        a = np.array([x + s * (l / 2 + .05), y0, z0]); b = np.array([x + s * (l / 2 + .05), y1, z1]); t = np.linspace(0, 1, 16)[:, None]; P = a + (b - a) * t + [0, 0, 1.0]; P[:, 2] += -.14 * np.sin(math.pi * t[:, 0]); planche(D, P, [1, 0, 0], .32, .26, SOMBRE, c=.08, pas=.3)
        for f in np.linspace(.04, .96, 5 if n > 7 else 3): balustre(a + (b - a) * f + [0, 0, .27], .62 - .12 * math.sin(math.pi * f), ep=.85, pied=False)
        tour(D, [b[0], b[1] + (y0 - y1) * .02, b[2] - .1], [(.20, 0), (.20, .3), (.15, .37), (.14, .88), (.22, 1.05), (.25, 1.22), (.20, 1.38), (.04, 1.48)], BOIS)
        tour(D, a + [0, 0, 0], [(.23, 0), (.23, .25), (.18, .31), (.15, .7), (.21, .9), (.17, 1.0), (.28, 1.15), (.22, 1.38), (.04, 1.48)], BOIS)
def balustre(b, h, L=None, ep=1., pied=True):
    if h < .20: return
    ep = ep * min(1, .55 + h * .75)
    q = [(.10, 0), (.10, .06), (.06, .10), (.075, .16), (.115, .30), (.115, .38), (.07, .56), (.05, .68), (.085, .74), (.085, .80), (.055, .86), (.10, .92), (.10, 1)]
    if not pied: q[:2] = [(.045, 0), (.05, .06)]
    tour(L or D, b, [(r * 1.50 * ep, z * h) for r, z in q], CLAIR, n=10)
escalier(0, 2.55, ZC, 5.15, ZP, 1.7, 9, False)
for s in (-1, 1): escalier(s * 3.15, -2.4, ZP, -6.7, ZD, 1.5, 11)
for s in (-1, 1): escalier(s * 2.25, 6.3, ZP, 8.5, ZF, 1.3, 6)
# grande rampe du bord du chateau : arc de cercle, remonte au milieu, plonge aux escaliers
def rampe(x0, x1, y, z, h, L=None):
    t = np.linspace(0, 1, 40); c = np.abs(t * 2 - 1); zz = z + h + .22 * (1 - c ** 2) + .0; yy = y + .0 * t; P = np.stack([x0 + (x1 - x0) * t, np.full(40, y), zz], 1); P[:, 2] -= .30 * st(.86, 1, c)
    planche(D, P, [0, 1, 0], .54, .40, SOMBRE, c=.11, pas=.2); P2 = P + [0, 0, -.25]; planche(D, P2, [0, 1, 0], .34, .09, OR, mat="or", c=.02, pas=.3)
    n = int(abs(x1 - x0) / .80)
    for k in range(1, n): f = k / n; zt = np.interp(f, t, P[:, 2]); balustre((x0 + (x1 - x0) * f, y, z + .02), zt - z - .31, ep=1.25)
    for k in (0, 39): tour(D, (P[k][0], y, z), [(.32, 0), (.32, .20), (.22, .28), (.20, .66), (.31, .84), (.31, P[k][2] - z + .1), (.40, P[k][2] - z + .18), (.38, P[k][2] - z + .40), (.20, P[k][2] - z + .58), (.04, P[k][2] - z + .62)], SOMBRE, n=16)
rampe(-2.2, 2.2, -6.75, ZD, 1.02); rampe(-1.4, 1.4, 8.62, ZF, .95)
# rambarde laterale du chateau, sur le pavois
for s in (-1, 1):
    U = np.linspace(.012, UQ - .002, 34); p = coque(U, 2.); P = p.copy(); P[:, 0] = (P[:, 0] - .03) * s; P[:, 2] += .10; planche(D, P, [1, 0, 0], .60, .27, SOMBRE, c=.06)
    P2 = P + [0, 0, .62]; P2[-6:, 2] -= .5 * np.linspace(0, 1, 6) ** 2; planche(D, P2, [1, 0, 0], .50, .32, SOMBRE, c=.10, pas=.35)
    for k in range(1, 32, 2): balustre((P[k][0], P[k][1], P[k][2] + .08), P2[k][2] - P[k][2] - .16, ep=1.15)
    # dedans du chateau
    for j in range(4):
        pts = np.array([[s * (demi(y, ZD + .15 + j * .24)[0] - .16), y, ZD + .17 + j * .24] for y in np.arange(-17, -7, .8)]); pts = pts[pts[:, 2] < np.array([float(zq(max(0, (q[1] + 17.7) / 34.))) for q in pts])]
        if len(pts) > 2: planche(D, pts, [0, 0, 1], .225, .07, BOIS, c=.015, reech=False)

# ------------------------------------------------------------------ poupe
A = lot("decor")
for t0, t1 in zip(np.linspace(.30, 2, 27)[:-1], np.linspace(.30, 2, 27)[1:]):
    tm = (t0 + t1) / 2; a = coque(0., t0); b = coque(0., t1); x = (a[0] + b[0]) / 2; col = ROUGE if tm < .435 else VERT if .70 < tm < .9 or 1.75 < tm else BOIS
    c = -x
    while c < x - .02:
        f = min(x, c + R.uniform(1.6, 3)); f = x if x - f < .8 else f; m = (a + b) / 2; planche(A, [[c, m[1], m[2]], [f - .01, m[1], m[2]]], b - a, np.linalg.norm((b - a)[1:]) - .012, .15, col, mat="peint" if col in (VERT, ROUGE) else "bois", c=.02, jeu=.14); c = f
def yst(z): _, u, t = demi(-19, z); return float(ys(t))
for s in (-1, 1):
    tc = np.linspace(.28, 2, 40); P = coque(0., tc); P[:, 0] = (P[:, 0] - .02) * s; P[:, 1] -= .02; planche(A, P, [1, 0, 0], .46, .44, SOMBRE, c=.07, pas=.4); P = P + [s * .10, -.16, 0]; planche(A, P[10:], [1, 0, 0], .12, .20, OR, mat="or", c=.03, pas=.4)
V = []; F = []
tl = np.linspace(.2, 1.97, 24)
for t in tl: q = coque(0., t); V += [(-q[0] + .05, q[1] + .13, q[2]), (q[0] - .05, q[1] + .13, q[2])]
for j in range(23): F.append((2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2))
A.piece(V, F, [(*SOMBRE, 0)] * len(V), [(v[0], v[2]) for v in V], "bois")
# couronnement arque
a = coque(0., 2.); w = a[0] + .12; t = np.linspace(-1, 1, 41); zc = a[2] + .25 + 1.35 * np.cos(t * math.pi / 2) ** 1.4
for k in range(7):
    z0 = a[2] + k * .22; m = np.interp(z0 + .2, zc[:21], t[:21]) * -1
    if z0 + .1 < zc.max(): x = w * abs(t[np.argmax(zc > z0 + .18)]); planche(A, [[-x, a[1] - .02, z0 + .11], [x, a[1] - .02, z0 + .11]], [0, 0, 1], .21, .16, VERT, mat="peint", c=.02)
planche(A, np.stack([t * w, np.full(41, a[1] - .05), zc], 1), [0, 1, 0], .46, .30, SOMBRE, c=.08, pas=.25); planche(A, np.stack([t * w * .97, np.full(41, a[1] - .24), zc - .2], 1), [0, 0, 1], .10, .10, OR, mat="or", c=.03, pas=.25)
for s in (-1, 1):
    an = np.linspace(0, 2.6 * math.pi, 34); rr = np.linspace(.64, .13, 34); Q = np.stack([s * (w + .10 + rr * np.sin(an) - .2), np.full(34, a[1] - .1), zc[0] + .42 - rr * np.cos(an)], 1); planche(A, Q, [0, 1, 0], .62, .28, OR, mat="or", c=.05, pas=.12)
V = []
for q_, z_ in zip(t * w * .98, zc): V += [(q_, a[1] + .10, a[2] - .1), (q_, a[1] + .10, z_ - .05)]
A.piece(V, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(40)], [(*VERT, 0)] * len(V), [(v[0], v[2]) for v in V], "peint")
# rose des vents sculptee (embleme du jeu)
cz = a[2] + .72; cy = a[1] - .16
an = np.linspace(0, 2 * math.pi, 41); planche(A, np.stack([.92 * np.cos(an), np.full(41, cy - .06), cz - .05 + .92 * np.sin(an)], 1), [0, 1, 0], .26, .20, OR, mat="or", c=.04, reech=False)
for k in range(8):
    an = k * math.pi / 4; l = 1.22 if k % 2 == 0 else .76; d = np.array([math.sin(an), 0, math.cos(an)]); q = np.array([math.cos(an), 0, -math.sin(an)]); c0 = np.array([0, cy, cz - .05])
    V = [c0 + d * l, c0 + q * .20 + d * .24, c0 + [0, -.34, 0], c0 - q * .20 + d * .24, c0 + [0, .05, 0]]; A.piece(V, [(0, 1, 2), (0, 2, 3)], [(*OR, .6)] * 2 + [(*OR, 1)] + [(*OR, .6)] * 2, [(0, 0)] * 5, "or")
# galerie de fenetres
zf0, zf1 = 3.35, 5.15
for z, e in ((zf0 - .22, .5), (zf1 + .30, .55), (6.55, .4)):
    x = demi(-19, z)[0] + .2; t = np.linspace(-1, 1, 21); planche(A, np.stack([t * x, yst(z) - .16 + .0 * t, z + .10 * t ** 2], 1), [0, 1, 0], e, .26, SOMBRE, c=.07); planche(A, np.stack([t * x, yst(z) - .18 - e / 2 + .04 + 0 * t, z + .16 + .10 * t ** 2], 1), [0, 1, 0], .10, .08, OR, mat="or", c=.02)
for k in range(5):
    x = (k - 2) * 1.35; y0 = yst(zf0) - .12; y1 = yst(zf1) - .12
    A.piece([(x - .46, y0, zf0), (x + .46, y0, zf0), (x + .46, y1, zf1), (x - .46, y1, zf1)], [(0, 1, 2, 3)], [(1, .62, .22, 0)] * 4, [(0, 0), (1, 0), (1, 1), (0, 1)], "verre")
    A.piece([(x - .46, y0 + .40, zf0), (x + .46, y0 + .40, zf0), (x + .46, y1 + .40, zf1), (x - .46, y1 + .40, zf1)], [(0, 1, 2, 3)], [(1, .62, .22, 0)] * 4, [(0, 0), (1, 0), (1, 1), (0, 1)], "jour")
    for dx in (-.46, 0, .46): planche(A, [[x + dx, y0 + .44, zf0 - .06], [x + dx, y1 + .44, zf1 + .06]], [1, 0, 0], .14 if dx else .06, .12, SOMBRE, c=.02)
    for f in (0, .5, 1): planche(A, [[x - .5, y0 + (y1 - y0) * f + .44, zf0 + (zf1 - zf0) * f], [x + .5, y0 + (y1 - y0) * f + .44, zf0 + (zf1 - zf0) * f]], [0, 0, 1], .12 if f != .5 else .06, .12, SOMBRE, c=.02)
    for dx in (-.46, .46): planche(A, [[x + dx, y0 - .04, zf0], [x + dx, y1 - .04, zf1]], [1, 0, 0], .16, .16, OR, mat="or", c=.03)
    for dx in (-.15, .15): planche(A, [[x + dx, y0 - .02, zf0], [x + dx, y1 - .02, zf1]], [1, 0, 0], .05, .07, SOMBRE, c=.01)
    for f in (.33, .66): planche(A, [[x - .46, y0 + (y1 - y0) * f - .02, zf0 + (zf1 - zf0) * f], [x + .46, y0 + (y1 - y0) * f - .02, zf0 + (zf1 - zf0) * f]], [0, 0, 1], .05, .07, SOMBRE, c=.01)
    t = np.linspace(-1, 1, 13); planche(A, np.stack([x + t * .54, np.full(13, y1 - .06), zf1 + .02 + .30 * (1 - t ** 2)], 1), [0, 1, 0], .34, .22, OR, mat="or", c=.03, reech=False)
for k in range(6): x = (k - 2.5) * 1.35; tour(A, (x, yst(zf0) - .24, zf0 - .1), [(.24, -.05), (.24, .2), (.14, .30), (.20, .55), (.17, .85), (.12, 1.45), (.19, 1.55), (.13, 1.62), (.25, 1.78), (.25, 2.06)], CLAIR, n=10, axe=(0, yst(zf1) - yst(zf0), zf1 - zf0))
if not MARCHE: # mur interieur des fenetres, bouts de la cale
    zz_ = np.linspace(ZP + .04, ZD - .26, 8)
    for za, zb in zip(zz_[:-1], zz_[1:]):
        zm = (za + zb) / 2; yw = yst(zm) + .30; wl = demi(yw + .4, zm)[0] - .30; tr_ = [(k * 1.35 - .56, k * 1.35 + .56) for k in range(-2, 3)] if zf0 - .16 < zm < zf1 + .16 else []
        for m_, n_ in decouper(-wl, wl, tr_):
            if n_ - m_ > .10: planche(A, [[m_ + .006, yst((za + zb) / 2) + .30, zm], [n_ - .006, yst(zm) + .30, zm]], nz([0, yst(zb) - yst(za), zb - za]), zb - za - .02, .07, BOIS, c=.012, pas=.6, jeu=.15)
    for yb_, sg in ((10.36, -1), (-11.46, 1)):
        for za, zb in zip(np.linspace(ZC, ZP - .2, 6)[:-1], np.linspace(ZC, ZP - .2, 6)[1:]):
            zm = (za + zb) / 2; wl = demi(yb_, zm)[0] - .2
            if wl > .3: planche(D, [[-wl, yb_, zm], [wl, yb_, zm]], [0, 0, 1], zb - za - .02, .08, BOIS, c=.012, pas=.6, jeu=.15)
# fenetres de flanc (deux par bord)
for s in (-1, 1):
    for y in (-13.6, -10.6):
        z0, z1 = 3.75, 4.75; q = []
        for dy, z in ((-.55, z0), (.55, z0), (.55, z1), (-.55, z1)): q.append(np.array([s * (demi(y + dy, z)[0] + .10), y + dy, z]))
        A.piece(q, [(0, 1, 2, 3)], [(1, .62, .22, 0)] * 4, [(0, 0), (1, 0), (1, 1), (0, 1)], "verre")
        qi = [v - np.array([s * .42, 0, 0]) for v in q]; A.piece(qi, [(0, 1, 2, 3)], [(1, .62, .22, 0)] * 4, [(0, 0), (1, 0), (1, 1), (0, 1)], "jour")
        for a0, b0 in ((0, 1), (1, 2), (2, 3), (3, 0)): planche(A, [qi[a0] - [s * .04, 0, 0], qi[b0] - [s * .04, 0, 0]], [s, 0, .0] if a0 % 2 else [s, 0, .2], .14, .14, SOMBRE, c=.03)
        for a0, b0 in ((0, 1), (1, 2), (2, 3), (3, 0)): planche(A, [q[a0] + [s * .04, 0, 0], q[b0] + [s * .04, 0, 0]], [s, 0, .0] if a0 % 2 else [s, 0, .2], .20, .18, OR, mat="or", c=.04)
        planche(A, [(q[0] + q[1]) / 2 + [s * .03, 0, 0], (q[2] + q[3]) / 2 + [s * .03, 0, 0]], [0, 1, 0], .06, .08, SOMBRE, c=.01)
        planche(A, [(q[0] + q[3]) / 2 + [s * .03, 0, 0], (q[1] + q[2]) / 2 + [s * .03, 0, 0]], [0, 0, 1], .06, .08, SOMBRE, c=.01)
# gouvernail
P = np.array([[0, float(ys(t)) - .35, float(ZK + (zs(0.) - ZK) * t)] for t in np.linspace(0, .62, 12)]); planche(A, P, [0, 1, 0], np.linspace(1.5, .8, len(P)), .34, SOMBRE, c=.06, reech=False)
# lanternes de poupe
def lanterne(x, y, z, e=1.):
    e = e * 1.22
    tour(A, (x, y, z), [(.07 * e, 0), (.07 * e, .5 * e), (.20 * e, .6 * e), (.24 * e, .66 * e)], OR, "or", 8); tour(A, (x, y, z + .66 * e), [(.20 * e, 0), (.29 * e, .3 * e), (.29 * e, .52 * e), (.20 * e, .7 * e)], (1, .66, .25), "lampe", 8)
    for k in range(8): an = k * math.pi / 4; corde(A, [[x + .21 * e * math.cos(an), y + .21 * e * math.sin(an), z + .66 * e], [x + .31 * e * math.cos(an), y + .31 * e * math.sin(an), z + .96 * e], [x + .31 * e * math.cos(an), y + .31 * e * math.sin(an), z + 1.18 * e], [x + .21 * e * math.cos(an), y + .21 * e * math.sin(an), z + 1.37 * e]], .022 * e, OR, 5, 1.5, mat="or")
    tour(A, (x, y, z + 1.36 * e), [(.30 * e, 0), (.27 * e, .06 * e), (.12 * e, .24 * e), (.07 * e, .36 * e), (.09 * e, .42 * e), (.01, .54 * e)], OR, "or", 8)
lanterne(0, a[1] - .05, zc.max() + .1, 1.25)
for s in (-1, 1): lanterne(s * w * .62, a[1] - .05, float(np.interp(w * .62, (np.linspace(-1, 1, 41) * w)[20:], zc[20:])) + .10, .95)
for s in (-1, 1): lanterne(s * 2.2, -6.75, ZD + 1.22, .62)

# ------------------------------------------------------------------ barre, habitacle, cabestan, canons
bar = lot("roue"); yb0 = -9.6; zb = ZD + .98
def roue():
    c = np.array([0, yb0, zb]); an = np.linspace(0, 2 * math.pi, 49)
    def jante(r, hr, hy, col, m, joints=0, tors=0): # anneau ferme, sans raccord : section arrondie, joints de bois tailles, ou torsade doree
        nt = 240 if not MARCHE else 48; ns = 20; V = []; F = []; C = []; U = []; tei = [R.uniform(.88, 1.1) for _ in range(8)]
        for i in range(nt):
            q = 2 * math.pi * i / nt; k_ = (q / (2 * math.pi) * 8 + .5) % 8; dj = abs(k_ - round(k_)) * 2 * math.pi / 8 * r; cr = .011 * math.exp(-(dj / .009) ** 2) if joints and not MARCHE else 0; t_ = tei[int(k_)] if joints else 1
            for j in range(ns):
                a = 2 * math.pi * j / ns; ca, sa = math.cos(a), math.sin(a); e_ = .55; x = math.copysign(abs(ca) ** e_, ca) * (hr - cr); y = math.copysign(abs(sa) ** e_, sa) * (hy - cr)
                if tors and not MARCHE: g = .80 + .26 * abs(math.sin(q * 20 + a * 1.5)) ** .7; x, y = ca * hr * g, sa * hy * g
                elif joints: x *= 1 + .03 * math.sin(q * 3 + 1) + .02 * math.sin(q * 7); y *= 1 + .03 * math.sin(q * 5)
                V.append(((r + x) * math.cos(q), yb0 + y, zb + (r + x) * math.sin(q))); ar_ = .6 if joints and min(abs(ca), abs(sa)) > .55 else 0.; C.append((*(np.array(col) * t_ * (.45 if cr > .004 else 1)), ar_)); U.append((r * q, a / 6.28 * .5))
        for i in range(nt):
            for j in range(ns): p_ = i * ns + j; q_ = i * ns + (j + 1) % ns; n_ = (i + 1) % nt; F.append((p_, n_ * ns + j, n_ * ns + (j + 1) % ns, q_))
        bar.piece(V, F, C, U, m)
    jante(.61, .085, .090, BOIS, "bois", 1); jante(.49, .034, .075, OR, "or", 0, 1); jante(.28, .062, .085, BOIS, "bois", 1)
    for k in range(8):
        q = k * math.pi / 4; d = np.array([math.cos(q), 0, math.sin(q)]); tour(bar, c, [(.052, .08), (.070, .16), (.046, .25), (.066, .35), (.048, .46), (.070, .57), (.054, .67), (.046, .71), (.072, .80), (.070, .91), (.044, .97), (.01, .985)], CLAIR, n=10, axe=d)
    tour(bar, c + [0, -.2, 0], [(.10, 0), (.19, .04), (.19, .14), (.24, .17), (.24, .24), (.19, .27), (.19, .36), (.10, .40)], OR, "or", 16, (0, 1, 0))
roue()
for dy in (-.42, .42):
    t = np.linspace(0, 1, 12)
    for s in (-1, 1): planche(A, np.stack([s * (.55 - .38 * t ** .6), np.full(12, yb0 + dy), ZD + t * .98], 1), [0, 1, 0], .20, .24, SOMBRE, c=.05, reech=False)
    tour(A, (0, yb0 + dy - .12, zb), [(.22, 0), (.25, .03), (.25, .21), (.22, .24)], SOMBRE, n=14, axe=(0, 1, 0))
bloc(A, (0, yb0, ZD + .10), (1.5, 1.3, .20), SOMBRE, cc=.06); bloc(A, (0, yb0, ZD + .24), (1.3, 1.1, .08), OR, mat="or", cc=.03)
tour(A, (0, yb0 - .6, zb), [(.06, 0), (.06, 1.2)], FER, "fer", 10, (0, 1, 0)); bloc(A, (0, yb0, ZD + .62), (.5, .8, .6), BOIS, cc=.05)
# habitacle avec boussole
hx, hy = -1.25, -10.0
tour(A, (hx, hy, ZD), [(.40, 0), (.40, .10), (.28, .18), (.22, .5), (.25, .7), (.42, .82), (.44, .92), (.38, .96)], SOMBRE, n=16); tour(A, (hx, hy, ZD + .94), [(.36, 0), (.36, .05), (.30, .06), (.30, .03)], OR, "or", 20); tour(A, (hx, hy, ZD + .968), [(.30, 0), (.30, .012)], (.85, .78, .60), "toile", 20)
AI = lot("aiguille"); AI.pivot = (hx, hy, ZD + .985)
for k in range(4):
    q = k * math.pi / 2; d = np.array([math.sin(q), math.cos(q), 0]); e = np.array([d[1], -d[0], 0]); AI.piece([d * .26, e * .05, -e * .05], [(0, 1, 2)], [(*(ROUGE if k == 0 else NOIR), 0)] * 3, [(0, 0)] * 3, "toile")
# cabestan
cb = (0, -1.2, ZP)
CB = lot("cabestan"); CB.pivot = cb
tour(CB, cb, [(.70, 0), (.70, .12), (.46, .18), (.34, .5), (.40, .8), (.58, .86), (.60, 1.08), (.52, 1.14), (.20, 1.18)], BOIS, n=18)
for k in range(8): q = k * math.pi / 4; tour(CB, np.array(cb) + [0, 0, .97], [(.045, .5), (.055, .9), (.05, 1.25), (.07, 1.3), (.02, 1.36)], CLAIR, n=8, axe=(math.cos(q), math.sin(q), 0))
for k in range(8): q = k * math.pi / 4; planche(CB, [np.array(cb) + [.45 * math.cos(q), .45 * math.sin(q), .16], np.array(cb) + [.40 * math.cos(q), .40 * math.sin(q), .84]], [-math.sin(q), math.cos(q), 0], .12, .12, SOMBRE, c=.03)
def canon(s, y):
    w = demi(y, ZP + .9)[0]; x0 = s * (w - 1.55); z = ZP + .72; ax = (s, 0, .03)
    CA = lot("canon_%d" % len([n for n in LOTS if n.startswith("canon")])); CA.pivot = (x0 + s * .3, y, z)
    tour(CA, (x0 - s * .62, y, z), [(.02, -.20), (.10, -.17), (.11, -.10), (.06, -.04), (.16, 0), (.27, .06), (.30, .12), (.30, .20), (.25, .24), (.245, .62), (.28, .64), (.28, .74), (.235, .76), (.21, 1.3), (.24, 1.32), (.24, 1.40), (.20, 1.42), (.18, 1.95), (.24, 2.02), (.26, 2.10), (.22, 2.18), (.13, 2.18), (.12, 1.9)], FER, "fer", 18, ax)
    for dy in (-.33, .33):
        planche(A, [[x0 - s * .75, y + dy, ZP + .34], [x0 - s * .1, y + dy, ZP + .46], [x0 + s * .62, y + dy, ZP + .55]], [0, 0, 1], .48, .22, BOIS, c=.05, pas=.3)
        for dx in (-.5, .45): tour(A, (x0 + s * dx, y + dy * 1.28 - .07, ZP + .20), [(.18, -.02), (.235, .02), (.235, .15), (.18, .19)], SOMBRE, n=14, axe=(0, 1, 0))
    for dx in (-.5, .45): bloc(A, (x0 + s * dx, y, ZP + .22), (.16, .9, .14), SOMBRE, cc=.03)
    bloc(A, (x0 - s * .2, y, ZP + .42), (.3, .52, .16), SOMBRE); tour(CA, (x0 + s * .3, y - .42, z), [(.07, 0), (.07, .84)], FER, "fer", 10, (0, 1, 0))
    # sabord : cadre qui traverse la muraille et mantelet releve
    W = w + .12
    for dy in (-.62, .62): bloc(A, (s * (w - .06), y + dy, ZP + .66), (.56, .26, 1.28), SOMBRE, cc=.06); bloc(A, (s * (W + .1), y + dy * .88, ZP + .67), (.10, .07, .95), OR, mat="or", cc=.02)
    bloc(A, (s * (w - .06), y, ZP + .07), (.52, 1.4, .36), SOMBRE, cc=.04); bloc(A, (s * (w - .06), y, ZP + 1.27), (.58, 1.62, .34), SOMBRE, cc=.07)
    planche(A, [[s * (W + .16), y, ZP + 1.20], [s * (W + .95), y, ZP + 1.62]], [0, 1, 0], 1.12, .12, ROUGE, mat="peint", c=.03)
    for dy in (-.35, .35): planche(A, [[s * (W + .10), y + dy, ZP + 1.27], [s * (W + .80), y + dy, ZP + 1.63]], [0, 1, 0], .09, .05, FER, mat="fer", c=.01)
for y in SABORDS:
    for s in (-1, 1): canon(s, y)
def pendante(L, c, axe, h=.55, n=5, r=.032):
    """Glene de cordage pendue a un cabillot."""
    t = np.linspace(0, 1, 16 * n); q = t * 2 * math.pi * n; ax = np.array(axe, float); P = np.array(c, float) + np.outer(np.sin(q) * (.15 + .03 * np.sin(q * .37)), ax); P[:, 2] -= h * .5 * (1 - np.cos(q)) * (1 + .05 * np.sin(q * .21)); P += np.outer((t - .5) * .16, np.cross(ax, [0, 0, 1])); corde(L, P, r, n=5, pas=.5)
def cabillot(L, c): tour(L, np.array(c) + [0, 0, -.24], [(.018, 0), (.030, .05), (.026, .22), (.045, .25), (.030, .30), (.042, .42), (.030, .48), (.01, .5)], CLAIR, n=8)
def ratelier(x0, x1, y, z, h=.95):
    for x in (x0, x1): planche(D, [[x, y, z], [x, y, z + h + .12]], [1, 0, 0], .28, .28, SOMBRE, c=.06); tour(D, (x, y, z + h + .10), [(.16, 0), (.21, .06), (.17, .17), (.03, .23)], SOMBRE, n=10)
    planche(D, [[x0 - .18, y, z + h], [x1 + .18, y, z + h]], [0, 1, 0], .30, .20, SOMBRE, c=.06, pas=.4)
    for k, x in enumerate(np.linspace(x0 + .22, x1 - .22, 5)): cabillot(D, (x, y, z + h + .05)); pendante(D, (x, y + .13, z + h - .02), (1, 0, 0), h=.42 + .10 * (k % 3), n=4)
ratelier(-1.35, 1.35, 2.0, ZP); ratelier(-1.1, 1.1, 11.35, ZF); ratelier(-1.05, 1.05, -12.95, ZD, .85)
for s in (-1, 1):
    for y in (-.1, -.75, -1.4, -2.0, 7.0, 7.7, 8.2):
        w_, u_, t_ = demi(y, 3.6); zr = float(zs(u_)); cabillot(D, (s * (w_ - .36), y, zr - .10)); pendante(D, (s * (w_ - .44), y, zr - .16), (0, 1, 0), h=.60, n=5)
    P, N = ligne(1., uq_fin(1.) + .02, .95, 13, -.04, s, .10) # ferrures de la lisse
    for q_, n_ in zip(P, N):
        d_ = nz(n_ * [1, 1, 0]); planche(D, [q_ - d_ * .375 + [0, 0, .148], q_ + d_ * .375 + [0, 0, .148]], np.cross(d_, [0, 0, 1]), .17, .045, FER, mat="fer", c=.008, reech=False)
        for e_ in (-.375, .375): planche(D, [q_ + d_ * e_ + [0, 0, .168], q_ + d_ * e_ + [0, 0, -.17]], np.cross(d_, [0, 0, 1]), .17, .045, FER, mat="fer", c=.008, reech=False)
        for e_ in (-.17, .17): tour(D, q_ + d_ * e_ + [0, 0, .166], [(.038, 0), (.030, .018), (.008, .028)], FER, "fer", 6)
for y in SABORDS: # bragues, palans et ferrures des affuts
    for s in (-1, 1):
        w = demi(y, ZP + .9)[0]; x0 = s * (w - 1.55); xm = s * (w - .30)
        for dy in (-.82, .82): tour(A, (xm - s * .06, y + dy, ZP + .80), [(.03, 0), (.05, .02), (.05, .05), (.03, .07)], FER, "fer", 8, (s, 0, 0)); an = np.linspace(0, 2 * math.pi, 25); corde(A, np.stack([xm - s * .06 + 0 * an, y + dy + .085 * np.sin(an), ZP + .74 + .085 * np.cos(an)], 1), .022, FER, 8, 1, mat="fer")
        t = np.linspace(-1, 1, 25); corde(A, np.stack([xm - s * .08 + (x0 - s * .80 - xm) * (1 - np.abs(t) ** 2.2), y + t * .82 + .12 * np.sin(t * 3), ZP + .70 - .36 * np.sin(math.pi * (np.abs(t) * .9)) * (np.abs(t) > .25) * .9 + .02], 1), .038, n=6, pas=1.2)
        for dy in (-.33, .33):
            for fx in (-.45, .25): bloc(A, (x0 + s * fx, y + dy, ZP + .47 + fx * .08), (.10, .19, .44), FER, mat="fer", cc=.012)
            corde(A, [[xm - s * .1, y + dy * 1.9, ZP + .55], [x0 + s * .15, y + dy * 1.25, ZP + .52]], .022, mou=.07); poulie(A, (xm - s * .35, y + dy * 1.8, ZP + .52), .13)
for x in (-1.48, 1.48): # equerres du panneau de cale
    for y in (2.3,): bloc(D, (x, y, ZP + .31), (.36, .36, .03), FER, mat="fer", cc=.01); [tour(D, (x + a_, y + b_, ZP + .322), [(.03, 0), (.02, .015)], FER, "fer", 6) for a_ in (-.1, .1) for b_ in (-.1, .1)]
# tonneaux, caisses, boulets, glenes
def tonneau(x, y, z, h=.95, r=.36):
    tour(A, (x, y, z), [(r * .80, 0), (r * .84, .03), (r * .96, h * .28), (r, h * .5), (r * .96, h * .72), (r * .84, h - .03), (r * .80, h), (r * .74, h), (r * .74, h - .04)], BOIS, n=16)
    for f, k in ((.14, .915), (.32, .985), (.68, .985), (.86, .915)): tour(A, (x, y, z + h * f - .03), [(r * k + .012, 0), (r * k + .022, .01), (r * k + .022, .06), (r * k + .012, .07)], FER, "fer", 16)
for x, y in ((-3.7, 7.3), (-3.1, 8.0), (3.6, 7.5), (1.5, -6.3), (-1.55, -6.4)): tonneau(x, y, ZP)
def caisse(x, y, z, l, rz):
    bloc(A, (x, y, z + l / 2), (l * .9, l * .9, l * .9), BOIS, cc=.02, rz=rz)
    for dx in (-1, 1):
        for dy in (-1, 1): c, s = math.cos(rz), math.sin(rz); px, py = dx * l * .45, dy * l * .45; bloc(A, (x + c * px - s * py, y + s * px + c * py, z + l / 2), (.11, .11, l), SOMBRE, rz=rz)
caisse(4.25, -1.5, ZP, .8, .2); caisse(-4.25, -1.6, ZP, .7, -.3); [tonneau(x, y, ZC, h_) for x, y, h_ in ((-3.4, 8.2, .95), (-2.7, 8.7, .85), (2.9, 8.3, .95), (3.4, -9.2, .95), (2.7, -9.6, .9), (-3.5, -9.0, .95))]; caisse(-3.1, -8.1, ZC, .8, .2); caisse(3.3, 7.2, ZC, .75, -.2); caisse(-3.2, -8.1, ZC + .8, .6, .5); lanterne(-1.1, 1.0, ZC, .9); lanterne(1.2, -6.4, ZC, .9); lanterne(-1.2, 7.6, ZC, .9); caisse(-3.9, -15.9, ZD, .75, .3); tonneau(3.9, -15.8, ZD); tonneau(3.1, -16.1, ZD, .8, .3)
def glene(x, y, z, r=.36, n=4):
    t = np.linspace(0, 1, 26 * n); q = t * 2 * math.pi * n; rr = r * (1 - .10 * np.sin(q * .5)); corde(A, np.stack([x + rr * np.cos(q), y + rr * np.sin(q), z + .05 + .085 * n * t], 1), .05, n=6)
for x, y, z in ((3.5, .0, ZP), (-3.5, .0, ZP), (1.4, 10.6, ZF), (-1.5, 10.4, ZF), (2.6, -13.6, ZD), (-2.6, -13.6, ZD)): glene(x, y, z)
# ancres
for s in (-1, 1):
    y = 10.5; w_, u_, t_ = demi(y, 4.4); zr = float(zs(u_)); xb = s * (w_ + 1.15); planche(A, [[s * (w_ - 1.0), y, zr + .38], [xb + s * .25, y, zr + .52]], [0, 1, 0], .34, .34, SOMBRE, c=.06); planche(A, [[s * (w_ + .02), y, zr - .9], [s * (w_ + .75), y, zr + .30]], [0, 1, 0], .22, .24, SOMBRE, c=.04)
    AN = lot("ancre_" + ("t" if s > 0 else "b")); AN.pivot = (xb, y, zr - .75); BRASL.append(("ancre_" + ("t" if s > 0 else "b"), (0, 0, 0), (xb, y, zr + .4)))
    zt_ = zr - .75; corde(A, [[xb, y, zr + .55], [s * (w_ - .4), y - .5, zr + .6], [s * (w_ - 1.2), y - .9, ZF + .2]], .05)
    an = np.linspace(0, 2 * math.pi, 17); corde(AN, np.stack([np.full(17, xb), y + .20 * np.sin(an), zt_ - .18 + .20 * np.cos(an)], 1), .045, FER, 6, 1, mat="fer")
    z0_ = zt_ - 2.35; tour(AN, (xb, y, z0_), [(.13, 0), (.11, 1.2), (.085, 2.05), (.04, 2.1)], FER, "fer", 10); bloc(AN, (xb, y, zt_ - .55), (.20, 1.7, .22), SOMBRE, cc=.04)
    an = np.linspace(-1.15, 1.15, 17); planche(AN, np.stack([np.full(17, xb), y + .95 * np.sin(an), z0_ + .95 - .95 * np.cos(an)], 1), [1, 0, 0], .17, .20, FER, mat="fer", c=.03, reech=False)
    for q in (-1, 1):
        an = q * 1.0; c0 = np.array([xb, y + .88 * math.sin(an), z0_ + .95 - .88 * math.cos(an)]); d_ = np.array([0, -q * .45, .55]); AN.piece([c0 - d_ * .45 + [.26, 0, 0], c0 - d_ * .45 - [.26, 0, 0], c0 + d_ * .55, c0 + [0, -q * .10, -.06]], [(0, 1, 2), (0, 2, 3), (1, 3, 2), (0, 3, 1)], [(*FER, .6)] * 4, [(0, 0)] * 4, "fer")
TR = lot("modele_trou"); V = [(0, 0, 0)]; n_ = 15
for k in range(n_): a = 2 * math.pi * k / n_; r_ = .34 * (1 + .32 * math.sin(k * 2.4) * math.cos(k * 1.3)); V.append((.015, math.cos(a) * r_ * 1.25, math.sin(a) * r_))
TR.piece(V, [(0, k + 1, (k + 1) % n_ + 1) for k in range(n_)], [(.004, .003, .003, 0)] * len(V), [(0, 0)] * len(V), "peint")
for k in range(n_):
    a = 2 * math.pi * k / n_ + .1; c_ = np.array([.03, math.cos(a) * .42, math.sin(a) * .34]); d_ = np.array([.10 + .10 * (k % 3), -math.cos(a) * (.14 + .05 * (k % 2)), -math.sin(a) * (.12 + .04 * (k % 3))]); planche(TR, [c_, c_ + d_], np.cross(d_, [1, 0, 0]), .10, .04, CLAIR if k % 2 else BOIS, c=.008, pas=.2)
RU = lot("modele_rustine")
for k, (y_, z_, a_, l_) in enumerate(((0, .22, .06, 1.30), (.03, -.02, -.05, 1.38), (-.02, -.26, .09, 1.28), (0, 0, 1.25, 1.05))): d_ = np.array([0, math.cos(a_), math.sin(a_)]) * l_ / 2; c_ = np.array([.09 + (.06 if k == 3 else 0), y_, z_]); planche(RU, [c_ - d_, c_ + d_], [0, -math.sin(a_), math.cos(a_)], .24, .06, CLAIR, c=.015, pas=.4); [tour(RU, c_ + d_ * f_ + [.03, 0, 0], [(.030, 0), (.024, .016), (.006, .022)], FER, "fer", 6, (1, 0, 0)) for f_ in (-.85, .85)]
SE = lot("modele_seau"); tour(SE, (0, 0, 0), [(.12, 0), (.125, .02), (.155, .30), (.155, .32), (.135, .32), (.11, .04)], BOIS, n=16); [tour(SE, (0, 0, z_), [(r_, 0), (r_ + .01, .006), (r_ + .012, .03), (r_, .036)], FER, "fer", 16) for z_, r_ in ((.05, .130), (.22, .147))]; t = np.linspace(0, math.pi, 13); corde(SE, np.stack([np.cos(t) * .155, 0 * t, .31 + np.sin(t) * .17], 1), .014, n=6, pas=1)
for k, (s, y) in enumerate([(s, y) for y in (-8.4, -5.0, -1.2, 6.6) for s in (-1, 1)]): BRASL.append(("trou", (s * 1., 0, 0), (s * (demi(y, .28)[0] - .03), y, .28)))
NIV = []
for z in np.linspace(ZC, ZP - .25, 7): # forme de la surface d'eau a chaque hauteur
    for y in np.arange(-12.4, 11.01, .9): NIV.append(demi(y, z)[0] - .12)
BRASL.append(("niveaux", (7, len(np.arange(-12.4, 11.01, .9)), -12.4), (.9, ZC, ZP - .25))); BRASL.append(("largeurs",) + (tuple(NIV[:3]), tuple(NIV[3:])))
# cloches d'ornement : gros clous des preceintes
for t in (.445, .665, .885):
    for s in (-1, 1):
        P, N = ligne(t, .02, .97, 34, .20 if t < .88 else .16, s)
        for p, n_ in zip(P, N): tour(A, p, [(.075, 0), (.07, .035), (.03, .06)], FER, "fer", 8, n_)

# ------------------------------------------------------------------ greement
G = lot("greement"); VO = lot("voiles_foc")
def lisse(y):
    """Dessus de la lisse a la position y : (x, z)."""
    if y > -5.2: u = demi(y, 3.6)[1]; z = float(zs(u)); return demi(y, z - .02)[0] - .04, z + .20
    u = .1
    for _ in range(20): u = (y - float(ys(2.))) / float(yb(2.) - ys(2.))
    return float(coque(u, 2.)[0]) - .03, float(zq(u)) + (.84 if y < -7.6 else .22)
BRAS = {"misaine": 0.6, "grand": -7.7, "artimon": -17.0}
MATS = {"misaine": (9.9, ZF, 25.0, .44, [(14.4, 12.4, 8.1), (21.0, 9.4, 15.0)]), "grand": (.6, ZP, 28.5, .50, [(15.4, 14.6, 8.4), (23.6, 10.8, 16.1)]), "artimon": (-14.2, ZD, 24.0, .38, [(15.2, 10.0, 9.6), (20.6, 7.6, 15.8)])}
def mat_(nom, y, z0, z1, r, vergues):
    tour(G, (0, y, z0 - 2), [(r * 1.12, 0), (r * 1.1, (z1 - z0) * .30), (r * .86, (z1 - z0) * .58 + 2)], BOIS, n=18); zt = z0 + (z1 - z0) * .58; zn = zt
    tour(G, (0, y, zn - .6), [(r * .74, 0), (r * .60, (z1 - zn) * .5), (r * .36, z1 - zn + .6)], CLAIR, n=14)
    for k in range(11):
        an = 2 * math.pi * (k + .5) / 11; d = np.array([math.cos(an), math.sin(an), 0]); zz = np.linspace(ZP - .2, zt - .9, 14); zb0 = z0 - 2; zm1 = (z1 - z0) * .30; rr = np.interp(zz - zb0, [0, zm1, (z1 - z0) * .58 + 2], [r * 1.12, r * 1.1, r * .86])
        P = np.array([0, y, 0]) + d * (rr[:, None] - .01) + np.array([0, 0, 1.]) * zz[:, None]; planche(G, P, [-d[1], d[0], 0], 2 * math.pi * rr / 11 * .985, .075, BOIS, c=.018, reech=False, jeu=.16)
    tour(G, (0, y, ZC if y > -11 else ZP), [(r * 1.12, 0), (r * 1.12, (ZP - ZC) + .1)], BOIS, n=18); tour(G, (0, y, ZC if y > -11 else ZP), [(r * 1.7, 0), (r * 1.7, .12), (r * 1.4, .2), (r * 1.2, .3)], SOMBRE, n=20)
    if z0 > ZP: tour(G, (0, y, ZP - .2), [(r * 1.1, 0), (r * 1.1, z0 - ZP)], BOIS, n=18); tour(G, (0, y, ZP), [(r * 1.7, 0), (r * 1.7, .12), (r * 1.4, .2), (r * 1.2, .3)], SOMBRE, n=20)
    for z in np.arange(z0 + .66, zt, 1.9): tour(G, (0, y, z), [(r * 1.16, 0), (r * 1.25, .03), (r * 1.25, .15), (r * 1.16, .18)], FER, "fer", 18)
    tour(G, (0, y, z0), [(r * 2.0, 0), (r * 2.0, .14), (r * 1.6, .22), (r * 1.40, .42), (r * 1.36, .54), (r * 1.1, .58)], SOMBRE, n=20)
    for z in (z0 + 2.2, z0 + 2.9): tour(G, (0, y, z), [(r * 1.16, -.04), (r * 1.46, .04), (r * 1.46, .34), (r * 1.16, .42)], VERT if z < z0 + 2.5 else OR, "peint" if z < z0 + 2.5 else "or", 18)
    for k, z in enumerate(np.arange(z0 + .7, zt - .6, .42)): # echelons cloues sur le mat, face arriere
        bloc(G, (0, y - r * 1.16 - .08, z), (.62, .16, .11), CLAIR, cc=.03, jeu=.2)
    # hune
    tour(G, (0, y, zn - .45), [(r * 1.1, 0), (1.25, .30), (1.35, .34), (1.35, .48), (1.2, .5)], BOIS, n=20)
    for k in range(14): q = 2 * math.pi * k / 14; balustre((1.18 * math.cos(q), y + 1.18 * math.sin(q), zn + .04), .72, G, .8)
    an = np.linspace(0, 2 * math.pi, 33); planche(G, np.stack([1.2 * np.cos(an), y + 1.2 * np.sin(an), np.full(33, zn + .84)], 1), [0, 0, 1], .16, .20, SOMBRE, c=.04, reech=False)
    tour(G, (0, y, z1), [(.16, 0), (.2, .06), (.2, .2), (.08, .3), (.02, .4)], OR, "or", 12)
    # flamme
    t = np.linspace(0, 1, 24); Vv = []; Cc = []; U_ = []; F_ = []
    for i, q in enumerate(t): l = 4.2 if nom == "grand" else 3.; x = .45 * math.sin(q * 7) * q ** .8; h = .42 * (1 - q) + .04; Vv += [(x, y + .1 + q * l, z1 + .3 + .25 * math.sin(q * 5) * q + h), (x, y + .1 + q * l, z1 + .3 + .25 * math.sin(q * 5) * q - h * .6)]; Cc += [(*ROUGE, 0)] * 2; U_ += [(q * 4, 0), (q * 4, .5)]
    for i in range(23): F_.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
    FL = lot("flamme_" + nom); FL.pivot = (0, y, z1 + .3); FL.piece([(v[0], v[1] - y, v[2] - z1 - .3) for v in Vv], F_, Cc, U_, "pavillon")
    VG = lot("vergue_" + nom); VG.pivot = (0, y, 0)
    for k, (z, l, zb_) in enumerate(vergues):
        yv = y + r * 1.15 + .25; q = np.linspace(-1, 1, 25); rr = .31 * (1 - .50 * np.abs(q) ** 1.6) * (1 if k == 0 else .8)
        tour(VG, (-l / 2, yv, z), [(rr[i], (q[i] + 1) * l / 2) for i in range(25)], BOIS, n=12, axe=(1, 0, 0))
        for x in (-l * .40, -l * .22, 0, l * .22, l * .40): tour(VG, (x - .11, yv, z), [(.28 if abs(x) > 2 else .34, 0), (.33 if abs(x) > 2 else .39, .04), (.33 if abs(x) > 2 else .39, .18), (.28, .22)], FER, "fer", 12, (1, 0, 0))
        for s in (-1, 1): # balancines, bras, cargues
            corde(VG, [[s * l * .46, yv, z + .15], [0, y, z + (3.2 if k == 0 else 2.2)]], .04); poulie(VG, (s * l * .45, yv - .2, z - .2))
            by = BRAS[nom] - k * .7 if nom != "artimon" else BRAS[nom] + k * .7; hx_, zz = lisse(by); BRASL.append((nom, (s * l * .47, yv - .1 - y, z - .1), (s * hx_, by, zz + .05))); tour(G, (s * hx_, by, zz - .04), [(.10, 0), (.07, .08), (.05, .14), (.10, .26), (.03, .31)], SOMBRE, n=8)
        voile(nom, k, y + r + .55, z - .34, zb_, l * (.90 if k == 0 else .88), l * (.96 if k == 0 else 1.06))
        for x in np.linspace(-.42, .42, 13): an = np.linspace(0, 2 * math.pi, 12); corde(VG, np.stack([np.full(12, x * l) + .03 * an / 6, yv + .36 * np.cos(an), z - .10 + .42 * np.sin(an)], 1), .045, n=5, pas=1.5)
def voile(nom, k, y, z1, z0, w1, w0):
    VO = lot("voiles_" + nom); VO.pivot = (0, MATS[nom][0], 0); d0 = len(VO.v); nx, nv = 85, 57; V = []; C = []; UV = []; F = []; g = (2.5 if nom == 'misaine' else 3.4) if k == 0 else 2.4; H = z1 - z0; hz = R.random()
    for j in range(nv):
        v = j / (nv - 1)
        for i in range(nx):
            u = i / (nx - 1); q = abs(u * 2 - 1); w = w1 + (w0 - w1) * v ** 1.2 - .5 * math.sin(math.pi * v); x = (u - .5) * w
            pli = .05 * math.sin(u * math.pi * 26 + 2 * math.sin(v * 5)) * (1 - v) ** .6 + .07 * math.sin(u * 37 + v * 9) * v * (.3 + q)
            b = g * (1 - q ** 2.6) ** .9 * (math.sin(math.pi * min(1, v * .93 + .02) ** .80) * .92 + .10 * v) + pli
            # gros plis de traction : eventail depuis les coins du bas, froncis sous la vergue, poches entre les laizes
            for cx_ in (0., 1.): dx_ = abs(u - cx_) * 1.0; dv_ = 1.02 - v; an_ = math.atan2(dx_ * w, dv_ * H + .01); rr_ = math.hypot(dx_, dv_); pli += .13 * math.sin(an_ * 13 + cx_ * 2) * math.exp(-(rr_ / .50) ** 2) * min(1, rr_ * 7) * min(1, q < 1 and (1 - q) * 14)
            pli += .10 * abs(math.sin(u * math.pi * 12)) ** .7 * (1 - v) ** 1.6 * (1 - q ** 8) + .06 * abs(math.sin(u * math.pi * 9)) * math.sin(math.pi * v) * (1 - q ** 6); b += pli * 1.0 - (.05 * math.sin(u * math.pi * 26 + 2 * math.sin(v * 5)) * (1 - v) ** .6 + .07 * math.sin(u * 37 + v * 9) * v * (.3 + q)) * .5
            z = z1 - H * v + (.95 * (1 - q ** 2) * v ** 4 if True else 0) - .12 * math.sin(u * math.pi * 12) ** 2 * (1 - v) ** 8
            if j == nv - 1: z += R.uniform(-.06, .10)
            V.append((x, y + b, z)); C.append((.80, .70, .50, 1. if j == 0 or j == nv - 1 or i in (0, nx - 1) else 0.)); UV.append((u, 1 - v))
    VG_ = np.array(V).reshape(nv, nx, 3); mv_ = ("voile_grande" if k == 0 else "voile_petite") + "_" + nom
    def Sf(u_, v_): # point de la toile
        x_, y_ = np.clip(u_, 0, 1) * (nx - 1), np.clip(v_, 0, 1) * (nv - 1); i_, j_ = int(min(x_, nx - 2)), int(min(y_, nv - 2)); a_, b_ = x_ - i_, y_ - j_; return (VG_[j_, i_] * (1 - a_) + VG_[j_, i_ + 1] * a_) * (1 - b_) + (VG_[j_ + 1, i_] * (1 - a_) + VG_[j_ + 1, i_ + 1] * a_) * b_
    # trous : toile arrachee, bords en lambeaux
    trous_ = [(R.uniform(.12, .88), R.uniform(.22, .85), R.uniform(.018, .042), R.uniform(0, 6)) for _ in range(0)]
    def perce(u_, v_):
        for a_, b_, r_, f_ in trous_:
            d_ = math.hypot((u_ - a_) * w1, (v_ - b_) * H) / (r_ * w1); q_ = math.atan2(v_ - b_, u_ - a_)
            if d_ < .97 + .35 * math.sin(q_ * 3 + f_) + .25 * math.sin(q_ * 5 + f_ * 2): return True
        return False
    for j in range(1, nv - 1): # les points proches d'un trou glissent sur son bord : contour net
        for i in range(1, nx - 1):
            u_, v_ = i / (nx - 1), j / (nv - 1)
            for a_, b_, r_, f_ in trous_:
                dx_, dy_ = (u_ - a_) * w1, (v_ - b_) * H; q_ = math.atan2(v_ - b_, u_ - a_); lim = r_ * w1 * (1 + .35 * math.sin(q_ * 3 + f_) + .25 * math.sin(q_ * 5 + f_ * 2)); d_ = math.hypot(dx_, dy_) + 1e-6
                if abs(d_ - lim) < .60 * w1 / (nx - 1): e_ = lim / d_; V[j * nx + i] = tuple(Sf(a_ + dx_ * e_ / w1, b_ + dy_ * e_ / H)); UV[j * nx + i] = (a_ + dx_ * e_ / w1, 1 - (b_ + dy_ * e_ / H))
    for j in range(nv - 1):
        for i in range(nx - 1):
            a = j * nx + i
            if not perce((i + .5) / (nx - 1), 1 - (1 - (j + .5) / (nv - 1))): F.append((a, a + 1, a + nx + 1, a + nx))
    VO.piece(V, F, C, UV, mv_)
    def ruban(pts, larg, ep, teinte=1., perp=None):
        """Bande de toile epaisse posee a cheval sur la voile ; pts en (u, v)."""
        P_ = np.array([Sf(*q_) for q_ in pts]); T_ = nz(np.gradient(P_, axis=0)); Vr = []; Cr = []; Ur = []; Fr = []
        for q_, (u_, v_), t_ in zip(P_, pts, T_):
            du_ = Sf(u_ + .01, v_) - Sf(u_ - .01, v_); dv_ = Sf(u_, v_ + .01) - Sf(u_, v_ - .01); n_ = nz(np.cross(du_, dv_)); l_ = nz(np.cross(n_, t_))
            for x_, y_ in ((-1, .35), (-.62, 1), (.62, 1), (1, .35), (1, -.35), (.62, -1), (-.62, -1), (-1, -.35)): Vr.append(q_ + l_ * x_ * larg / 2 + n_ * y_ * ep / 2); Cr.append((.80 * teinte, .70 * teinte, .50 * teinte, 0)); Ur.append((u_, 1 - v_))
        for a_ in range(len(pts) - 1):
            for b_ in range(8): Fr.append((a_ * 8 + b_, a_ * 8 + (b_ + 1) % 8, (a_ + 1) * 8 + (b_ + 1) % 8, (a_ + 1) * 8 + b_))
        Fr += [tuple(range(7, -1, -1)), tuple((len(pts) - 1) * 8 + b_ for b_ in range(8))]; VO.piece(Vr, Fr, Cr, Ur, mv_, hz)
    ta = np.linspace(0, 1, 40)
    for c_ in range(1, 9): ruban([(c_ / 9, t_) for t_ in ta], .13, .075, .84)
    for c_ in (0.010, .990): ruban([(c_, t_) for t_ in ta], .22, .070, .74)
    for v_ in (.012, .985): ruban([(t_, v_) for t_ in np.linspace(0, 1, 60)], .24, .080, .74)
    for v_ in ((.28, .44) if k == 0 else (.28,)): ruban([(t_, v_) for t_ in np.linspace(0, 1, 60)], .18, .060, .80) # bandes de ris
    for cx_ in (0, 1): # renforts de coin : triangles etages
        for e_ in (.06, .12, .18): ruban([(abs(cx_ - t_ * e_), 1 - (1 - t_) * e_ * 1.4) for t_ in np.linspace(0.02, 1, 12)], .14, .064, .74)
    for _ in range(1 if k == 0 else 0): # pieces cousues : carre de toile epais, bord roule, gros points
        pu, pv, la, ha, an = R.uniform(.12, .86), R.uniform(.15, .82), R.uniform(.030, .055), R.uniform(.045, .085), R.uniform(-.25, .25); te = R.uniform(.62, 1.05); ng = 7; Vr = []; Cr = []; Ur = []; Fr = []
        uvp = lambda x_, y_: (pu + (x_ * math.cos(an) - y_ * math.sin(an)) * la, pv + (x_ * math.sin(an) + y_ * math.cos(an)) * ha)
        for c2 in (1, -1):
            for a_ in range(ng):
                for b_ in range(ng):
                    x_, y_ = a_ / (ng - 1) * 2 - 1, b_ / (ng - 1) * 2 - 1; u_, v_ = uvp(x_ * (1 + .06 * math.sin(y_ * 5 + pu * 40)), y_ * (1 + .06 * math.sin(x_ * 4 + pv * 40))); n_ = nz(np.cross(Sf(u_ + .01, v_) - Sf(u_ - .01, v_), Sf(u_, v_ + .01) - Sf(u_, v_ - .01))); bd = max(abs(x_), abs(y_)); Vr.append(Sf(u_, v_) + n_ * c2 * (.034 - .020 * (bd > .95))); Cr.append((.80 * te, .70 * te, .50 * te, 0)); Ur.append((u_, 1 - v_))
        for c2 in (0, 1):
            for a_ in range(ng - 1):
                for b_ in range(ng - 1): o_ = c2 * ng * ng + a_ * ng + b_; q_ = (o_, o_ + 1, o_ + ng + 1, o_ + ng); Fr.append(q_ if c2 else q_[::-1])
        tour_ = [(a_, 0) for a_ in range(ng)] + [(ng - 1, b_) for b_ in range(1, ng)] + [(a_, ng - 1) for a_ in range(ng - 2, -1, -1)] + [(0, b_) for b_ in range(ng - 2, 0, -1)]
        for a_, b_ in zip(tour_, tour_[1:] + tour_[:1]): x0_, x1_ = a_[0] * ng + a_[1], b_[0] * ng + b_[1]; Fr.append((x0_, x1_, x1_ + ng * ng, x0_ + ng * ng))
        VO.piece(Vr, Fr, Cr, Ur, mv_, hz)
        for c_ in range(4):
            for t_ in np.linspace(-.9, .9, 9 if c_ % 2 else 7):
                pa = [uvp(*((t_, e_) if c_ == 0 else (e_, t_) if c_ == 1 else (t_, -e_) if c_ == 2 else (-e_, t_))) for e_ in (.84, 1.16)]; n_ = nz(np.cross(Sf(pu + .01, pv) - Sf(pu - .01, pv), Sf(pu, pv + .01) - Sf(pu, pv - .01)))
                for c2 in (1, -1): A_, B_ = Sf(*pa[0]) + n_ * c2 * .040, Sf(*pa[1]) + n_ * c2 * .016; corde(VO, [A_, (A_ + B_) / 2 + n_ * c2 * .016, B_], .014, (.20, .14, .08), n=4, pas=9, mat="corde_voile")
    for a_, b_, r_, f_ in trous_: # lambeaux autour des trous
        for c_ in range(9):
            q_ = c_ * .698 + f_; e_ = r_ * (1 + .35 * math.sin(q_ * 3 + f_) + .25 * math.sin(q_ * 5 + f_ * 2)) * 1.05; u0, v0 = a_ + math.cos(q_) * e_, b_ + math.sin(q_) * e_ * w1 / H; A_ = Sf(u0, v0); B_ = Sf(u0 + .006, v0 + .004); C_ = A_ * .45 + Sf(a_, b_) * .55 + np.array([0, R.uniform(-.10, .10), -.12]); n3 = np.array([0, .012, 0])
            VO.piece([A_ + n3, B_ + n3, C_, A_ - n3, B_ - n3], [(0, 1, 2), (4, 3, 2), (0, 2, 3), (1, 4, 2)], [(.62, .52, .36, 0)] * 5, [(u0, 1 - v0)] * 5, mv_, hz)
    V = np.array(V).reshape(nv, nx, 3); corde(VO, V[:, 0], .05, n=6, pas=3, mat="corde_voile"); corde(VO, V[:, -1], .05, n=6, pas=3, mat="corde_voile"); corde(VO, V[-1], .05, n=6, pas=3, mat="corde_voile")
    for v in (16, 25) if k == 0 else (16,): # garcettes
        for i in range(5, nx - 3, 5): p = V[v, i]; corde(VO, [p + [0, .03, .02], p + [0, .10, -.18], p + [R.uniform(-.05, .05), .08, -.50]], .022, n=5, pas=2, mat="corde_voile")
    VO.pli += [(z1 - q[2], q[1] - y) for q in VO.v[d0:]]
for n_, d_ in MATS.items(): mat_(n_, *d_)
# beaupre, etais, focs
bp0, bp1 = np.array([0, 12.2, 4.9]), np.array([0, 25.5, 9.4]); dd = bp1 - bp0; Lb = np.linalg.norm(dd)
tour(G, bp0, [(.02, -.03), (.30, -.02), (.42, .03), (.46, .14), (.44, Lb * .45), (.30, Lb * .75), (.17, Lb), (.05, Lb + .05)], BOIS, n=18, axe=dd)
if not MARCHE: # cerclage du pied et rousture
    tour(G, bp0 + dd * .02, [(.44, 0), (.50, .03), (.50, .20), (.44, .24)], FER, "fer", 24, dd)
    ax_ = nz(dd); X_ = np.array([1., 0, 0]); Y_ = np.cross(ax_, X_)
    for f0_ in (.20, .27): q_ = np.linspace(0, 2 * math.pi * 6, 6 * 24); corde(G, bp0 + dd * f0_ + ax_ * (q_ / (2 * math.pi) * .085)[:, None] + (X_ * np.cos(q_)[:, None] + Y_ * np.sin(q_)[:, None]) * .485, .042, n=7, pas=3)
for f in (.34, .42, .62, .80): tour(G, bp0 + dd * f, [(.42 - .25 * max(0, f - .4), 0), (.50 - .25 * max(0, f - .4), .04), (.50 - .25 * max(0, f - .4), .26), (.42 - .25 * max(0, f - .4), .30)], OR if f > .5 else FER, "or" if f > .5 else "fer", 16, dd)
ym, zm = MATS["misaine"][0], MATS["misaine"][2]
etais = [(bp1 * .98 + bp0 * .02, [0, ym, zm - .6]), (bp0 + dd * .68, [0, ym + .3, 15.9])]
for a_, b_ in etais: corde(G, [a_, b_], .06)
corde(G, [[0, .6, 15.95], [0, ym, 16.0]], .06); corde(G, [[0, .6, 24.4], [0, ym, 24.2]], .045); corde(G, [[0, -14.2, 15.55], [0, .6, 15.9]], .06); corde(G, [[0, -14.2, 21.4], [0, .6, 21.0]], .045)
for s in (-1, 1): hx_, zz = lisse(13.2); corde(G, [bp0 + dd * .9, [s * hx_, 13.2, zz]], .05)
# bittes du beaupre
for s in (-1, 1): planche(D, [[s * .68, 12.6, ZF - .1], [s * .68, 12.6, 6.1]], [1, 0, 0], .34, .34, SOMBRE, c=.05)
planche(D, [[-1.2, 12.5, 5.75], [1.2, 12.5, 5.75]], [0, 1, 0], .34, .34, SOMBRE, c=.06)
def foc(a_, b_, recul, zbas, g, pt_):
    d0 = len(VO.v)
    a_ = np.array(a_, float); b_ = np.array(b_, float); n = 24 if MARCHE else 72; V = []; C = []; UV = []; F = []; pt = a_ + (b_ - a_) * .10; tp = a_ + (b_ - a_) * .86; ec = np.array([.0, pt[1] - recul, zbas])
    for j in range(n + 1):
        v = j / n; l = tp + (pt - tp) * v; m = tp + (ec - tp) * v; m[2] += .0
        for i in range(n + 1): u = i / n; p = l + (m - l) * u; b = 1.25 * g * math.sin(math.pi * u) ** .9 * v ** .8 * (1 - .35 * v); la_ = u * 7; cs_ = abs(la_ - round(la_)); rr_ = math.hypot(1 - u, 1 - v); an_ = math.atan2(1 - u, 1.02 - v); bord_ = min(1, u * 9, (1 - u) * 9, v * 9, (1 - v) * 9); b += (.085 * (1 - (2 * cs_) ** 2) * math.sin(math.pi * u) ** .5 * v - .030 * math.exp(-(cs_ / .035) ** 2) + .11 * math.sin(an_ * 15) * math.exp(-(rr_ / .45) ** 2) * min(1, rr_ * 6) + .05 * math.sin(v * 31 + u * 4) * (1 - u) ** 2 * u * 4) * bord_ * (0 if MARCHE else 1); p = p + [b + .0, 0, .5 * math.sin(math.pi * u) * v ** 6]; V.append(p); C.append((.80, .70, .50, 1. if i in (0, n) or j == n else 0.)); UV.append((u, 1 - v))
    for j in range(n):
        for i in range(n): q = j * (n + 1) + i; F.append((q, q + 1, q + n + 2, q + n + 1))
    VO.piece(V, F, C, UV, "voile_foc"); Vn = np.array(V).reshape(n + 1, n + 1, 3)
    if not MARCHE: # ralingues cousues sur les trois bords
        for bd_ in (Vn[:, 0], Vn[:, -1], Vn[-1]): corde(VO, bd_[::3], .045, n=6, pas=3, mat="corde_voile")
    for q in VO.v[d0:]: f_ = np.clip((q[2] - pt[2]) / (tp[2] - pt[2]), 0, 1); l_ = pt + (tp - pt) * f_; VO.pli.append((0., q[1] - l_[1]))
    for s in (-1, 1): # ecoutes : vers l'arriere, sur la lisse du pont principal ; chaque anneau de corde suit la voile d'un bloc
        d1 = len(VO.v); ra = np.array([s * lisse(pt_)[0], pt_, lisse(pt_)[1]]); corde(VO, [ec, ra], .026, mat="corde_voile")
        for q in VO.v[d1:]: f_ = float(np.clip((q[2] - ra[2]) / (ec[2] - ra[2]), 0, 1)); c_ = ra + (ec - ra) * f_; VO.pli.append((0., (c_[1] - pt[1] - (tp - pt)[1] * float(np.clip((c_[2] - pt[2]) / (tp[2] - pt[2]), 0, 1))) * f_))
        tour(G, (ra[0], pt_, ra[2] - .04), [(.10, 0), (.07, .08), (.05, .14), (.10, .26), (.03, .31)], SOMBRE, n=8)
foc(*etais[0], 8.6, 9.2, 1.5, 4.5); foc(*etais[1], 5.4, 8.0, 1.1, 6.2)
while len(VO.pli) < len(VO.v): VO.pli.append((0., 0.))
# haubans a enflechures
for nom, (y, z0, z1, r, _) in MATS.items():
    zh = z0 + (z1 - z0) * .58 - .4
    for s in (-1, 1):
        pieds = []
        for k in range(5):
            yy = y - .6 - k * (.5 if nom == 'grand' else .58);
            if yy > -6.6 and yy < 9: zz = float(zs(.5)) + .3
            else: zz = None
            w_, u_, t_ = demi(yy, 3.4); ht = float(zs(u_)) if u_ > UQ else float(zq(u_)); w_ = demi(yy, ht - .05)[0]; b = np.array([s * (w_ + .32), yy, ht + .05]); pieds.append(b); h = np.array([s * .35, y - .1, zh]); corde(G, [b + [0, 0, .7], h], .055)
            for q in (0, .62): poulie(G, b + [0, 0, q], .24)
            for dx in (-.05, .05): corde(G, [b + [0, dx, .02], b + [0, dx, .64]], .022, n=5)
            corde(G, [b, [s * (demi(yy, ht - 1.2)[0] + .16), yy, ht - 1.2]], .04, FER, mat="fer")
        pm = (pieds[0] + pieds[-1]) / 2; planche(G, [pieds[0] + [-s * .12, .5, -.06], pieds[-1] + [-s * .12, -.5, -.06]], [1, 0, 0], .62, .16, SOMBRE, c=.05)
        nb = int((zh - pieds[0][2] - 2) / .5); h = np.array([s * .35, y - .1, zh])
        for i in range(nb):
            f = (i + 1.5) * .5 / (zh - pieds[0][2]);
            if f > .9: break
            corde(G, [p + [0, 0, .7] + (h - p - [0, 0, .7]) * f for p in pieds], .028, n=5, pas=3)

# figure de proue : le goeland deja sculpte, remis a l'echelle de la nouvelle etrave
try:
    bpy.ops.import_scene.fbx(filepath="C:/Users/berge/navigx-jeux/Carte-dechiree-Unity/Assets/Modeles/navire_complet.fbx")
    ob = bpy.data.objects["navire_habillage"]; me = ob.data; co = np.array([ob.matrix_world @ v.co for v in me.vertices]); mi = [i for i, m in enumerate(me.materials) if m and "goeland" in m.name]; ca = me.color_attributes[0].data if me.color_attributes else None
    ids = {}; V = []; F = []; C = []
    for p in me.polygons:
        if (p.material_index not in mi or co[p.vertices[0]][1] < 8) and co[p.vertices[0]][1] < 14.9: continue
        f = []
        for li, vi in zip(p.loop_indices, p.vertices):
            if vi not in ids:
                ids[vi] = len(V); V.append(co[vi]); k = ca[li if me.color_attributes[0].domain == "CORNER" else vi].color[:3] if ca else (.85, .84, .80); C.append((*(k if p.material_index in mi else OR), 0))
            f.append(ids[vi])
        F.append(f)
    V = np.array(V); print("GOELAND", len(V), V.min(0), V.max(0), np.array(C)[:, :3].mean(0)); piv = np.array([0, V[:, 1].max(), V[:, 2].max()]); e = 1.34; V = (V - piv) * e; V[:, 0] *= 1.16; V = V + [0, 20.75, 5.55]
    # sculpture adoucie : volumes fondus, plumes arrondies, teintes reprises au plus proche
    from mathutils.kdtree import KDTree
    kd = KDTree(len(V)); [kd.insert(Vector(q_), i_) for i_, q_ in enumerate(V) if max(C[i_][:3]) > .12 and (max(C[i_][:3]) - min(C[i_][:3])) / max(C[i_][:3]) <= .28]; kd.balance()
    CA = np.array([c_[:3] for c_ in C]); sat = (CA.max(1) - CA.min(1)) / (CA.max(1) + 1e-4); vif = (sat > .28) | (CA.max(1) < .12); fv = [f_ for f_ in F if vif[list(f_)].mean() > .5]; fb = [f_ for f_ in F if vif[list(f_)].mean() <= .5]
    for coul in sorted({tuple(np.round(CA[f_[0]], 2)) for f_ in fv}): # bec, yeux, sourcils : gardes tels quels, seulement arrondis
        fc = [f_ for f_ in fv if tuple(np.round(CA[f_[0]], 2)) == coul]; im = {}; vv = []; ff = []
        for f_ in fc:
            g_ = []
            for i_ in f_:
                k_ = tuple(np.round(V[i_], 3))
                if k_ not in im: im[k_] = len(vv); vv.append(tuple(V[i_]))
                if im[k_] not in g_: g_.append(im[k_])
            if len(g_) > 2: ff.append(tuple(g_))
        mv = bpy.data.meshes.new("b"); mv.from_pydata(vv, [], ff); ov = bpy.data.objects.new("b", mv); bpy.context.collection.objects.link(ov); mo_ = ov.modifiers.new("s", "SUBSURF"); mo_.levels = mo_.render_levels = 1; m3 = ov.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); V3 = [tuple(v_.co) for v_ in m3.vertices]
        print("GOELAND VIF", coul, len(V3)); lot("goeland").piece(V3, [tuple(p_.vertices) for p_ in m3.polygons], [(*CA[fc[0][0]], 0)] * len(V3), [(q_[1], q_[2]) for q_ in V3], "goeland")
    mg = bpy.data.meshes.new("g"); mg.from_pydata([tuple(q_) for q_ in V], [], [tuple(f_) for f_ in fb]); og = bpy.data.objects.new("g", mg); bpy.context.collection.objects.link(og)
    for ty, kw in (("REMESH", dict(mode="VOXEL", voxel_size=.017)), ("SMOOTH", dict(factor=.5, iterations=6)), ("DECIMATE", dict(ratio=.075))):
        mo_ = og.modifiers.new(ty, ty); [setattr(mo_, a_, b_) for a_, b_ in kw.items()]
    me2 = og.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); V2 = [tuple(v_.co) for v_ in me2.vertices]; F2 = [tuple(p_.vertices) for p_ in me2.polygons]; print("GOELAND LISSE", len(V2), len(F2))
    C2 = []
    for q_ in V2:
        pr_ = kd.find_n(Vector(q_), 1); w_ = np.array([1 / (d_ + .004) ** 2 for _, _, d_ in pr_]); C2.append(tuple((np.array([C[i_] for _, i_, _ in pr_]) * w_[:, None]).sum(0) / w_.sum()))
    lot("goeland").piece(V2, F2, C2, [(q_[1], q_[2]) for q_ in V2], "goeland")
except Exception as ex: print("GOELAND ECHEC", ex)

# ------------------------------------------------------------------ creux (lancer de rayons), objets, export
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
VV = []; FF = []
for n_, l_ in LOTS.items():
    if n_.startswith(("voiles", "flamme", "aiguille")): continue
    b = len(VV); VV += l_.v; FF += [tuple(i + b for i in f) for f in l_.f]
arbre = BVHTree.FromPolygons(VV, FF); dirs = []
for k in range(20): z = (k + .5) / 20; a_ = k * 2.39996; rr = math.sqrt(1 - z * z); dirs.append((rr * math.cos(a_), rr * math.sin(a_), z))
tri = 0
for n_, l_ in LOTS.items():
    me = bpy.data.meshes.new(n_); me.from_pydata([tuple(map(float, p)) for p in l_.v], [], l_.f); noms = sorted(set(l_.m))
    for m in noms: me.materials.append(bpy.data.materials.new("nav_" + m))
    for p, m in zip(me.polygons, l_.m): p.material_index = noms.index(m); p.use_smooth = True
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces) if not n_.startswith("voiles") else None; bm.to_mesh(me); bm.free(); me.update()
    me.set_sharp_from_angle(angle=math.radians(50)); ao = np.ones(len(l_.v))
    if not n_.startswith(("voiles", "flamme", "aiguille")):
        nrm = [v.normal.copy() for v in me.vertices]
        for i, p in enumerate(l_.v):
            N = nrm[i]
            if N.length < .5: continue
            X = N.orthogonal().normalized(); Y = N.cross(X); o = Vector(p) + N * .03; s_ = 0.
            for d in dirs:
                h = arbre.ray_cast(o, X * d[0] + Y * d[1] + N * d[2], 1.6)[3]
                if h is not None: s_ += (1 - h / 1.6) ** .7
            ao[i] = 1 - s_ / 20
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); u0 = me.uv_layers.new(name="uv0"); u1 = me.uv_layers.new(name="uv1")
    fcoin = [None] * len(me.loops)
    for p_, fu_ in zip(me.polygons, l_.fu):
        if fu_: 
            orig = {vi: uv_ for vi, uv_ in zip(l_.f[p_.index], fu_)}
            for li in p_.loop_indices: fcoin[li] = orig[me.loops[li].vertex_index]
    for lp in me.loops:
        i = lp.vertex_index; ca.data[lp.index].color = l_.c[i]; u0.data[lp.index].uv = l_.uv[i] if fcoin[lp.index] is None else fcoin[lp.index]; u1.data[lp.index].uv = l_.pli[i] if n_.startswith("voiles") else (ao[i], l_.h[i])
    if n_.startswith(("vergue", "voiles_", "canon", "cabestan", "ancre")) and hasattr(l_, "pivot"): me.transform(__import__("mathutils").Matrix.Translation([-q for q in l_.pivot]))
    o_ = bpy.data.objects.new(n_, me); o_.location = getattr(l_, "pivot", (0, 0, 0)); bpy.context.collection.objects.link(o_); k = sum(len(f) - 2 for f in l_.f); tri += k; print("LOT", n_, len(l_.v), k)
r_ = bpy.data.objects["roue"]
r_.data.transform(__import__("mathutils").Matrix.Translation((0, -yb0, -zb))); r_.location = (0, yb0, zb)
print("TRIANGLES", tri)
bpy.ops.wm.save_as_mainfile(filepath=SORTIE.replace(".fbx", ".blend"))
bpy.ops.export_scene.fbx(filepath=SORTIE, object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", bake_space_transform=True, mesh_smooth_type="OFF", use_tspace=False, colors_type="LINEAR", bake_anim=False)
open(SORTIE.replace('Blender/navire2.fbx', 'Assets/Textures/navire2.txt'), 'w').write('\n'.join(' '.join([n] + ['%.4f' % c for c in tuple(a) + tuple(b)]) for n, a, b in BRASL))
print("NAVIRE2 OK", len(BRASL))
