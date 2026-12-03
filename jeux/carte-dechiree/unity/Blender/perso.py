# Personnage : le cartographe. Sculpte en volumes (champs de distance fondus), maille par surface, peint aux sommets, squelette et poids.
# Regarde vers -Y, gauche du personnage = +X, hauteur 1,80 m. Dessin original.
import bpy, math, random, sys
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True)
SORTIE = sys.argv[sys.argv.index("--") + 1]; RR = random.Random(4)
PEAU = (.56, .255, .135); ROUX = (.30, .075, .018); MANTEAU = (.018, .105, .125); DOUBLURE = (.42, .20, .05); CHEMISE = (.66, .55, .38); CEINT = (.50, .17, .02); CUIR = (.125, .052, .022); PANT = (.115, .085, .075); OR = (.62, .28, .035); NOIRC = (.03, .022, .02)
MT = dict(peau=0., tissu=.1, cuir=.2, metal=.3, poil=.4, oeil=.5, plume=.6)


# ------------------------------------------------------------------ champs de distance
def sm(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def sx(a, b, k): return -sm(-a, -b, k)
def cap(p, a, b, ra, rb=None):
    rb = ra if rb is None else rb; a = np.array(a, float); b = np.array(b, float); ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab + 1e-12), 0, 1); return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
def chaine(p, pts, rs, k=.012):
    d = None
    for a, b, ra, rb in zip(pts[:-1], pts[1:], rs[:-1], rs[1:]): q = cap(p, a, b, ra, rb); d = q if d is None else sm(d, q, k)
    return d
def rotm(rx=0, ry=0, rz=0): return np.array(Matrix.Rotation(math.radians(rz), 3, "Z") @ Matrix.Rotation(math.radians(ry), 3, "Y") @ Matrix.Rotation(math.radians(rx), 3, "X"))
def ell(p, c, r, m=None):
    q = p - np.array(c, float); q = q @ m if m is not None else q; r = np.array(r, float); k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1) + 1e-9; return k0 * (k0 - 1) / k1
def boite(p, c, d, a, m=None):
    q = p - np.array(c, float); q = q @ m if m is not None else q; q = np.abs(q) - np.array(d, float) / 2 + a; return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - a
def mir(p): q = p.copy(); q[..., 0] = np.abs(q[..., 0]); return q
def val3(p, f, g=0):
    q = p * f + g * 7.31; i = np.floor(q).astype(int); u = q - i; u = u * u * (3 - 2 * u); r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1): n = np.sin((i[..., 0] + dx) * 127.1 + (i[..., 1] + dy) * 311.7 + (i[..., 2] + dz) * 74.7) * 43758.5453; n = n - np.floor(n); r = r + n * (u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) * (u[..., 2] if dz else 1 - u[..., 2])
    return r
def mailler(f, lo, hi, v):
    """Surface nets."""
    lo = np.array(lo, float); hi = np.array(hi, float); n = np.ceil((hi - lo) / v).astype(int) + 2; g = np.stack(np.meshgrid(*[lo[k] + np.arange(n[k]) * v for k in range(3)], indexing="ij"), -1); d = f(g)
    s = d < 0; co = [(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)]; N = [m - 1 for m in n]; sl = lambda o: tuple(slice(o[k], o[k] + N[k]) for k in range(3)); C = {o: d[sl(o)] for o in co}; su = sum((C[o] < 0).astype(int) for o in co); act = (su > 0) & (su < 8); idx = -np.ones(N, int); idx[act] = np.arange(act.sum()); A = np.argwhere(act); P = np.zeros((len(A), 3)); W = np.zeros(len(A))
    D = {o: C[o][act] for o in co}
    for o in co:
        for ax in range(3):
            if o[ax]: continue
            q = list(o); q[ax] = 1; a, b = D[o], D[tuple(q)]; x = (a < 0) != (b < 0); t = a / (a - b + 1e-15); e = np.array(o, float)[None].repeat(len(A), 0); e[:, ax] += t; P[x] += e[x]; W[x] += 1
    V = lo + (A + P / W[:, None]) * v; F = []
    for ax in range(3):
        u_, w_ = (ax + 1) % 3, (ax + 2) % 3; s0 = [slice(0, N[k]) for k in range(3)]; s1 = list(s0); s1[ax] = slice(1, N[ax] + 1); x = s[tuple(s0)] != s[tuple(s1)]; I = np.argwhere(x); I = I[(I[:, u_] > 0) & (I[:, w_] > 0)]; du = np.zeros(3, int); du[u_] = 1; dw = np.zeros(3, int); dw[w_] = 1
        q = [idx[tuple((I - a).T)] for a in (du * 0, du, du + dw, dw)]; f_ = np.stack(q, 1); r = s[tuple(I.T)]; f_ = np.where(r[:, None], f_, f_[:, ::-1]); F.append(f_)
    return V, np.concatenate(F)


PIECES = []
def meche(p, pts, rs, can=5, prof=.20, plat=1.0):
    best = None; A = None; rr = None; tt = None; n = len(pts) - 1; T0 = np.array(pts[-1], float) - np.array(pts[0], float); T0 /= np.linalg.norm(T0); X0 = np.cross(T0, [0, 0, 1.]) if abs(T0[2]) < .95 else np.cross(T0, [0, 1., 0]); X0 /= np.linalg.norm(X0); Y0 = np.cross(T0, X0)
    for k, (a, b, ra, rb) in enumerate(zip(pts[:-1], pts[1:], rs[:-1], rs[1:])):
        a = np.array(a, float); b = np.array(b, float); ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab + 1e-12), 0, 1); v = p - a - t[..., None] * ab; l = np.linalg.norm(v, axis=-1); r = ra + (rb - ra) * t; d = l - r; ang = np.arctan2(v @ X0, v @ Y0)
        if best is None: best, A, rr, tt = d, ang, r, (k + t) / n
        else: c = d < best; A = np.where(c, ang, A); rr = np.where(c, r, rr); tt = np.where(c, (k + t) / n, tt); best = np.minimum(best, d)
    return best + rr * prof * (np.abs(np.sin(A * can / 2 + tt * .9)) ** .7 - .55)
def plis(p, n, f, a, g=0.):
    """Plis de tissu a creux pinces, perpendiculaires a n."""
    n = np.array(n, float); f = f * .62; q = (p @ n) * f + 1.3 * np.sin(p[..., 0] * 17 + g) + 1.1 * np.sin(p[..., 2] * 13 + p[..., 1] * 19 + g * 2); q2 = (p @ n) * f * .47 + 1.1 * np.sin(p[..., 0] * 11 + g * 3 + 1) + .9 * np.sin(p[..., 1] * 15 + g); return a * 1.75 * (np.abs(np.sin(q)) ** .42 - .64) + a * 1.0 * (np.abs(np.sin(q2)) ** .38 - .66)
def poser(f, P, n=10, hors=0.):
    """Ramene des points sur la surface d'un volume ; renvoie points et normales."""
    P = np.array(P, float); e = .0012
    for _ in range(n):
        g = np.stack([f(P + np.eye(3)[k] * e) - f(P - np.eye(3)[k] * e) for k in range(3)], -1) / (2 * e); l = np.linalg.norm(g, axis=-1, keepdims=True) + 1e-9; P = P - np.clip(f(P)[..., None], -.02, .02) * g / l / np.maximum(l, .6)
    g = np.stack([f(P + np.eye(3)[k] * e) - f(P - np.eye(3)[k] * e) for k in range(3)], -1); N = g / (np.linalg.norm(g, axis=-1, keepdims=True) + 1e-9); return P + N * hors, N
_PLI = {}
def creuser(d, p, L, f0, cle):
    """Plis tailles un par un, traces sur la surface : sillon net borde de deux bourrelets."""
    if cle not in _PLI:
        _PLI[cle] = []
        for a_, b_, r_ in L:
            q = np.array(a_, float)[None] + (np.array(b_, float) - np.array(a_, float))[None] * np.linspace(0, 1, 7)[:, None]; q[:, 2] += .006 * np.sin(np.linspace(0, np.pi, 7)); Q, _ = poser(f0, q, 25); _PLI[cle].append((Q, r_))
    for Q, r_ in _PLI[cle]:
        m = np.full(p.shape[:-1], 9.); u = np.zeros(p.shape[:-1])
        for k in range(6):
            ab = Q[k + 1] - Q[k]; t = np.clip(((p - Q[k]) @ ab) / (ab @ ab + 1e-12), 0, 1); l = np.linalg.norm(p - Q[k] - t[..., None] * ab, axis=-1); c = l < m; m = np.where(c, l, m); u = np.where(c, (k + t) / 6, u)
        e = np.sin(np.pi * np.clip(u, .03, .97)) ** .6; d = d + r_ * e * (np.exp(-(m / .0115) ** 2) - .75 * np.exp(-((m - .0235) / .0125) ** 2))
    return d
def alleger(V, F, r):
    me = bpy.data.meshes.new("t"); me.from_pydata(V.tolist(), [], [tuple(f) for f in F]); o = bpy.data.objects.new("t", me); bpy.context.collection.objects.link(o); m = o.modifiers.new("d", "DECIMATE"); m.ratio = r; e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); q = e.to_mesh(); V2 = np.array([v.co[:] for v in q.vertices]); F2 = [tuple(p.vertices) for p in q.polygons]; e.to_mesh_clear(); bpy.data.objects.remove(o); return V2, F2
def piece(nom, f, lo, hi, v, couleur, mat, os_, lisse=1, miroir=False):
    V, F = mailler(f, lo, hi, v)
    for _ in range(lisse):
        S = np.zeros_like(V); c = np.zeros(len(V))
        for k in range(4): a, b = F[:, k], F[:, (k + 1) % 4]; np.add.at(S, a, V[b]); np.add.at(c, a, 1)
        V = V * .45 + (S / np.maximum(c, 1)[:, None]) * .55
    if len(V) > 2500: V, F = alleger(V, F, {'tete': .55, 'main': .5, 'barbe': .5, 'cheveux': .28, 'chemise': .12, 'manteau': .24, 'pantalon': .26, 'echarpe': .22, 'baudrier': .18}.get(nom, .32) * (.95 if nom in ('tete', 'main', 'manteau', 'manche', 'pantalon', 'botte', 'chemise', 'manche_chemise', 'echarpe') else .55))
    ajouter(nom, V, F, couleur, mat, os_)
    if miroir: ajouter(nom + "_m", V * [-1, 1, 1], [tuple(f)[::-1] for f in F], couleur, mat, [o.replace("_g", "_d") if o.endswith("_g") else o.replace("_g_", "_d_") for o in os_])
def ajouter(nom, V, F, couleur, mat, os_):
    V = np.asarray(V, float)
    C = np.broadcast_to(np.asarray(couleur(V), float), (len(V), 3)) if callable(couleur) else np.tile(np.array(couleur), (len(V), 1)); PIECES.append((nom, np.asarray(V, float), [tuple(f) for f in F], C, MT[mat], os_)); print("PIECE", nom, len(V))
def teinte(base, *zones):
    """base + [(fonction poids, couleur)]"""
    def f(V):
        c = np.tile(np.array(base, float), (len(V), 1))
        for w, col in zones: k = np.clip(w(V), 0, 1)[:, None]; c = c * (1 - k) + np.array(col) * k
        return c
    return f
def bruitc(V, f, g=0): return val3(V, f, g)
def g_(V, c, r): return np.exp(-(((V - np.array(c)) / np.array(r)) ** 2).sum(-1))

# ------------------------------------------------------------------ squelette (positions de repos)
J = {"racine": (0, 0, 0), "bassin": (0, .010, .945), "dos": (0, .012, 1.075), "torse": (0, .016, 1.235), "cou": (0, .022, 1.470), "tete": (0, .004, 1.560), "tete_bout": (0, .004, 1.80),
     "clav_g": (.030, .0, 1.425), "bras_g": (.182, .016, 1.415), "avant_g": (.372, .036, 1.195), "main_g": (.548, -.010, .990), "main_g_bout": (.600, -.032, .925), "cuisse_g": (.098, .008, .930), "tibia_g": (.118, -.012, .505), "pied_g": (.126, .030, .105), "orteil_g": (.140, -.105, .035), "orteil_g_bout": (.146, -.185, .035)}
OS = {}  # nom : (parent, tete, queue)
def os(n, par, a, b): OS[n] = (par, np.array(a, float), np.array(b, float))
os("racine", None, (0, 0, 0), (0, 0, .12)); os("bassin", "racine", J["bassin"], J["dos"]); os("dos", "bassin", J["dos"], J["torse"]); os("torse", "dos", J["torse"], J["cou"]); os("cou", "torse", J["cou"], J["tete"]); os("tete", "cou", J["tete"], J["tete_bout"])
os("machoire", "tete", (0, -.005, 1.600), (0, -.085, 1.545)); os("barbe1", "machoire", (0, -.085, 1.545), (0, -.095, 1.455)); os("barbe2", "barbe1", (0, -.095, 1.455), (0, -.085, 1.375)); os("queue1", "tete", (0, .100, 1.600), (0, .125, 1.500)); os("queue2", "queue1", (0, .125, 1.500), (0, .118, 1.400)); os("chapeau", "tete", (0, .012, 1.720), (0, .012, 1.84))
DH = np.array(J["main_g_bout"]) - np.array(J["main_g"]); DH /= np.linalg.norm(DH); LH = np.array([.62, -.10, .52]); LH -= LH @ DH * DH; LH /= np.linalg.norm(LH); PH = np.cross(DH, LH)  # doigts, dos de main vers le haut-dehors, travers
PH = PH if PH[1] < 0 else -PH  # travers : vers le pouce (devant)
def mp(a, b, c): return np.array(J["main_g"]) + DH * a + PH * b + LH * c
DOIGTS = {"index": (.095, .039, [.048, .032, .026], .0112), "majeur": (.101, .0130, [.053, .035, .028], .0116), "annul": (.096, -.0130, [.049, .033, .027], .0111), "auric": (.084, -.038, [.038, .026, .023], .0100)}
def doigt(n):
    a, b, l, r = DOIGTS[n]; p = [mp(a, b, .004)]; an = 10.
    for k, q in enumerate(l): an += (8, 16, 14)[k]; t = math.radians(an); d = DH * math.cos(t) - LH * math.sin(t) + PH * b * .9; d /= np.linalg.norm(d); p.append(p[-1] + d * q)
    return p, r
POUCE = [mp(.028, .030, -.010), mp(.058, .062, -.022), mp(.088, .074, -.030), mp(.114, .074, -.034)]
for c, s in (("g", 1), ("d", -1)):
    M = np.array([s, 1, 1])
    for n, par, a, b in (("clav", "torse", "clav_g", "bras_g"), ("bras", "clav_%s", "bras_g", "avant_g"), ("avant", "bras_%s", "avant_g", "main_g"), ("main", "avant_%s", "main_g", "main_g_bout"), ("cuisse", "bassin", "cuisse_g", "tibia_g"), ("tibia", "cuisse_%s", "tibia_g", "pied_g"), ("pied", "tibia_%s", "pied_g", "orteil_g"), ("orteil", "pied_%s", "orteil_g", "orteil_g_bout")): os(n + "_" + c, par % c if "%" in par else par, np.array(J[a]) * M, np.array(J[b]) * M)
    for n in DOIGTS:
        p, r = doigt(n)
        for k in range(3): os("%s%d_%s" % (n, k + 1, c), ("main_" + c) if k == 0 else "%s%d_%s" % (n, k, c), p[k] * M, p[k + 1] * M)
    for k in range(3): os("pouce%d_%s" % (k + 1, c), ("main_" + c) if k == 0 else "pouce%d_%s" % (k, c), POUCE[k] * M, POUCE[k + 1] * M)
    os("oeil_" + c, "tete", np.array((.0365, -.0805, 1.650)) * M, np.array((.0365, -.1105, 1.650)) * M); os("coin_" + c, "tete", np.array((.046, -.100, 1.588)) * M, np.array((.090, -.082, 1.590)) * M); os("joue_" + c, "tete", np.array((.050, -.085, 1.615)) * M, np.array((.070, -.080, 1.640)) * M)
    os("paup_" + c, "tete", np.array((.0365, -.080, 1.650)) * M, np.array((.0365, -.110, 1.650)) * M); os("sourcil_" + c, "tete", np.array((.020, -.104, 1.684)) * M, np.array((.060, -.100, 1.688)) * M)
    os("pan1_" + c, "bassin", np.array((.085, .115, .965)) * M, np.array((.105, .160, .760)) * M); os("pan2_" + c, "pan1_" + c, np.array((.105, .160, .760)) * M, np.array((.120, .195, .545)) * M)
    os("flanc1_" + c, "bassin", np.array((.175, .0, .960)) * M, np.array((.215, -.005, .770)) * M); os("flanc2_" + c, "flanc1_" + c, np.array((.215, -.005, .770)) * M, np.array((.245, -.005, .570)) * M)
TETE = ["tete", "cou"]; CORPS = ["bassin", "dos", "torse", "clav_g", "clav_d", "cou", "cuisse_g", "cuisse_d", "bras_g", "bras_d"]

# ------------------------------------------------------------------ tete
OE = (.0365, -.0805, 1.650); RIDES = "--rides" in sys.argv  # visage propose, pas encore accepte
def f_tete(p0):
    p = mir(p0); d = ell(p0, (0, .018, 1.672), (.089, .108, .103)); d = sm(d, ell(p0, (0, -.028, 1.600), (.070, .080, .078)), .05); d = sm(d, ell(p0, (0, -.066, 1.552), (.040, .036, .030)), .035)
    d = sm(d, ell(p, (.048, -.058, 1.626), (.034, .034, .024), rotm(0, -18, 0)), .022); d = sm(d, ell(p, (.030, -.090, 1.678), (.040, .020, .0125), rotm(0, 10, -18)), .016); d = sm(d, ell(p, (.040, -.030, 1.565), (.034, .050, .030)), .03)
    d = sx(d, -ell(p, (.0375, -.104, 1.650), (.026, .022, .0165), rotm(0, -6, 20)), .014)
    n = chaine(p0, [(0, -.096, 1.678), (0, -.117, 1.650), (0, -.139, 1.622)], [.0125, .0155, .0215], .012); n = sm(n, ell(p0, (0, -.140, 1.617), (.0225, .0205, .0180)), .012); n = sm(n, ell(p, (.0185, -.122, 1.612), (.0130, .0165, .0120)), .010); n = sx(n, -ell(p, (.0095, -.133, 1.600), (.0055, .0085, .0060)), .004); d = sm(d, n, .012)
    d = sx(d, -cap(p, (0, -.112, 1.5795), (.032, -.092, 1.5815), .0052, .0035), .008); d = sm(d, cap(p, (0, -.106, 1.5695), (.022, -.097, 1.573), .0088, .0055), .010); d = sm(d, cap(p, (0, -.110, 1.587), (.020, -.102, 1.586), .0075, .0045), .008)
    for x0, y0, z0, x1, y1, z1 in ((.028, -.114, 1.612, .050, -.094, 1.582), (.012, -.112, 1.668, .010, -.106, 1.700)): d = sx(d, -cap(p, (x0, y0, z0), (x1, y1, z1), .0035, .0025), .010)
    d = sx(d, -ell(p0, (0, -.086, 1.5785), (.027, .036, .0052)), .0025)
    e = ell(p, (.0935, .016, 1.640), (.0125, .026, .036), rotm(12, 0, 22)); e = sx(e, -ell(p, (.101, .012, 1.643), (.009, .0165, .024), rotm(12, 0, 22)), .006); d = sm(d, e, .012)
    if RIDES:
        # rides et volumes du visage : quelques millimetres, la silhouette ne bouge pas
        def sil(d, pts, r, k=.006):
            for a_, b_ in zip(pts[:-1], pts[1:]): d = sx(d, -cap(p, a_, b_, r, r * .8), k)
            return d
        d = sm(d, ell(p, (.056, -.072, 1.634), (.026, .022, .011), rotm(0, -14, -28)), .014)            # pommette
        d = sm(d, ell(p, (.037, -.0985, 1.634), (.020, .0075, .0060), rotm(0, 8, 14)), .007)             # poche sous l'oeil
        d = sil(d, [(.020, -.1075, 1.6285), (.037, -.1060, 1.6240), (.055, -.0900, 1.6300)], .0022, .004) # pli sous la poche
        for q_, z_ in ((-.1, 0), (.0, .007), (.1, .014)): d = sil(d, [(.0665, -.0755, 1.650 + z_ * .6 - .004), (.0820, -.0560, 1.647 + z_ * 1.5 - .008)], .0018, .003)  # pattes d'oie
        for z_, r_ in ((1.706, .0024), (1.718, .0026), (1.730, .0022)): d = sil(d, [(0, -.0935 + (z_ - 1.706) * .55, z_ - .002), (.022, -.0905 + (z_ - 1.706) * .55, z_ + .0015), (.044, -.0790 + (z_ - 1.706) * .55, z_ - .001)], r_, .005)  # front
        d = sil(d, [(.0075, -.1135, 1.690), (.0100, -.1065, 1.708)], .0024, .005)                         # entre les sourcils
        d = sil(d, [(.0240, -.1200, 1.607), (.0300, -.1130, 1.603), (.0270, -.1180, 1.618)], .0018, .004)   # aile du nez
        d = sm(d, cap(p0, (0, -.1105, 1.668), (0, -.1270, 1.640), .0085, .0100), .012)                    # arete du nez
    return sm(d, cap(p0, (0, .026, 1.42), (0, .012, 1.575), .062, .056), .03)
def rouge(V): return g_(V, (0, -.138, 1.617), (.026, .030, .022)) * .75 + (g_(V, (.052, -.085, 1.612), (.026, .04, .02)) + g_(V, (-.052, -.085, 1.612), (.026, .04, .02))) * .55 + (g_(V, (.1, .015, 1.64), (.02, .03, .035)) + g_(V, (-.1, .015, 1.64), (.02, .03, .035))) * .5
piece("tete", f_tete, (-.13, -.18, 1.40), (.13, .15, 1.80), .0029, teinte(PEAU,  (rouge, (.62, .155, .085)), (lambda V: (g_(V, (OE[0], -.1, OE[2] - .012), (.03, .03, .016)) + g_(V, (-OE[0], -.1, OE[2] - .012), (.03, .03, .016))) * .55, (.36, .13, .09)), (lambda V: g_(V, (0, -.104, 1.578), (.030, .02, .013)) * .7, (.42, .10, .07)), (lambda V: np.clip(1.4 - ((V[:, 0] / .027) ** 2 + ((V[:, 1] + .080) / .0285) ** 2 + ((V[:, 2] - 1.5785) / .0085) ** 2) ** .5, 0, 1) * 4, (.055, .010, .010)), (lambda V: (val3(V, 60) > .62) * .10, (.36, .12, .06))), "peau", ["tete", "cou", "machoire", "torse", "coin_g", "coin_d", "joue_g", "joue_d"])
def c_oeil(V):
    s = np.sign(V[:, :1]); q = (V - np.concatenate([s * OE[0], np.full_like(s, OE[1]), np.full_like(s, OE[2])], 1)); q /= np.linalg.norm(q, axis=1, keepdims=True); a = np.degrees(np.arccos(np.clip(-q[:, 1] * .985 - s[:, 0] * q[:, 0] * .05 - q[:, 2] * .0, -1, 1))); c = np.tile([.80, .76, .68], (len(V), 1)); c[a < 36] = (.03, .16, .17); c[a < 30] = (.055, .34, .33); c[a < 15] = (.004, .004, .005); c[np.linalg.norm(q - np.array([.22, -.92, .30]), axis=1) < .13] = (1.6, 1.6, 1.6); return c
def sphere(c, r, n=40):
    V = []; F = []
    for i in range(n + 1):
        for j in range(2 * n): a = math.pi * i / n; b = math.pi * j / n; V.append((c[0] + r * math.sin(a) * math.cos(b), c[1] + r * math.sin(a) * math.sin(b), c[2] + r * math.cos(a)))
    for i in range(n):
        for j in range(2 * n): a = i * 2 * n + j; b = i * 2 * n + (j + 1) % (2 * n); F.append((a, a + 2 * n, b + 2 * n, b))
    return np.array(V), F
for s in (1, -1): V, F = sphere((s * OE[0], OE[1], OE[2]), .0205, 60); ajouter("oeil", V, F, c_oeil, "oeil", ["oeil_" + ("g" if s > 0 else "d")])
def f_paup(p): q = p - np.array(OE); r = np.linalg.norm(q, axis=-1); return sx(sx(np.abs(r - .0222) - .0018, -(q[..., 2] - .0055 - .10 * q[..., 0]), .002), q[..., 1] - .010, .002)
piece("paupiere", f_paup, (.005, -.115, 1.62), (.07, -.06, 1.68), .0014, tuple(np.array(PEAU) * [.86, .74, .72]), "peau", ["paup_g"], 1, True)
def f_paupb(p): q = p - np.array(OE); r = np.linalg.norm(q, axis=-1); return sx(sx(np.abs(r - .0220) - .0016, q[..., 2] + .0100, .002), q[..., 1] - .008, .002)
piece("paupiere_bas", f_paupb, (.005, -.115, 1.62), (.07, -.06, 1.68), .0014, tuple(np.array(PEAU) * [.84, .66, .64]), "peau", ["tete"], 1, True)
def poil(V): return np.array(ROUX) * (.65 + .75 * val3(V * [60, 60, 14], 1.))[:, None] + np.array([.10, .035, .006]) * np.clip(val3(V * [140, 140, 30], 1., 3) * 2 - 1, 0, 1)[:, None]
piece("sourcil", lambda p: sm(chaine(p, [(.014, -.113, 1.678), (.034, -.114, 1.690), (.062, -.094, 1.688), (.074, -.076, 1.676)], [.0075, .0105, .0085, .0035], .008), ell(p, (.036, -.112, 1.696), (.018, .007, .006), rotm(0, 20, -10)), .008) + .002 * np.sin(p[..., 0] * 420 + p[..., 2] * 200), (-.0, -.14, 1.65), (.10, -.05, 1.72), .0022, poil, "poil", ["sourcil_g"], 1, True)
# dents : une en or, une absente
for haut in (1, 0):
    for k in range(7):
        if not haut and k == 2: continue
        a = math.radians((k - 3) * 15); x, y = math.sin(a) * .0265, -.0725 - math.cos(a) * .0265 + (.0015 if haut else .004); z = 1.5850 if haut else 1.5715; l = (.0070, .0078, .0068)[k % 3]; m_ = rotm(0, 0, math.degrees(a) + (k * 37 % 9 - 4)); h_ = .0120 + .0012 * ((k * 5) % 3)
        V, F = mailler(lambda p: boite(p, (x, y, z + (.0012 if haut else -.0012) * 0), (l, .0052, h_), .0018, m_), (x - .009, y - .009, z - .010), (x + .009, y + .009, z + .010), .0009); V, F = alleger(V, F, .25); ajouter("dent", V, F, OR if (haut and k == 4) else (.66, .58, .40), "metal" if (haut and k == 4) else "oeil", ["tete" if haut else "machoire"])
V, F = mailler(lambda p: ell(p, (0, -.074, 1.5685), (.0165, .024, .0062)), (-.02, -.105, 1.555), (.02, -.04, 1.58), .0016); ajouter("langue", V, F, (.42, .11, .10), "peau", ["machoire"])
# barbe en meches
def meches_barbe():
    L = []
    for k in range(15): # cotes et menton
        a = math.radians(-92 + 184 * k / 14); x = math.sin(a) * .080; y = -.034 - math.cos(a) * .066; z = 1.578 + .030 * abs(math.sin(a)) ** 2; l = .075 + .135 * math.cos(a) ** 2; o = .012 * math.sin(k * 2.3); L.append(([(x, y, z), (x * 1.10, y - .012, z - l * .33), (x * .84 + o, y - .016, z - l * .70), (x * .42 + o * 2, y * .95 - .006, z - l)], [.0215, .0235, .0180, .0040]))
    for k in range(11):
        a = math.radians(-70 + 140 * k / 10); x = math.sin(a) * .066; y = -.040 - math.cos(a) * .080; z = 1.556; l = .07 + .085 * math.cos(a); o = .014 * math.sin(k * 3.1 + 1); L.append(([(x, y, z), (x * 1.06 + o * .4, y - .013, z - l * .4), (x * .80 + o, y - .012, z - l * .75), (x * .55 + o * 1.6, y + .002, z - l)], [.0165, .0185, .0130, .0030]))
    for s in (1, -1):
        for k in range(3): z = 1.64 - k * .022; L.append(([(s * .089, -.012 - k * .006, z + .03), (s * .093, -.018 - k * .010, z), (s * .088, -.030 - k * .012, z - .035)], [.010, .0145, .0120]))
    return L
MB = meches_barbe()
def f_barbe(p):
    d = None
    for pts, rs in MB: q = chaine(p, pts, rs, .010); d = q if d is None else sm(d, q, .0045)
    d = sx(d, -ell(p, (0, -.112, 1.5800), (.027, .022, .0125)), .008); return d + .0022 * np.sin(p[..., 0] * 330 + p[..., 2] * 90 + np.sin(p[..., 2] * 70) * 2)
piece("barbe", f_barbe, (-.14, -.17, 1.34), (.14, .04, 1.70), .0034, poil, "poil", ["machoire", "barbe1", "barbe2", "tete"])
def f_mous(p): return sm(chaine(p, [(.003, -.121, 1.598), (.024, -.126, 1.596), (.052, -.112, 1.583), (.080, -.092, 1.580), (.098, -.080, 1.594), (.102, -.078, 1.612)], [.0085, .0140, .0135, .0090, .0062, .0022], .012), chaine(p, [(.006, -.120, 1.594), (.030, -.120, 1.584), (.058, -.104, 1.570)], [.008, .0105, .0040], .010), .004) + .0016 * np.sin(p[..., 2] * 520 + p[..., 0] * 260)
piece("moustache", f_mous, (-.006, -.16, 1.55), (.12, -.06, 1.63), .0024, poil, "poil", ["tete", "coin_g"], 1, True)
def meches_cheveux():
    L = []
    for k in range(17): a = math.radians(38 + 284 * k / 16 - 180 + 180); ca, sa = math.cos(a - math.pi), math.sin(a - math.pi); x = sa * .092; y = .018 + (-ca) * .108 * -1; L.append((a, x, y))
    R_ = []
    for a, x, y in L:
        if y < -.035: continue
        z = 1.735; R_.append(([(x * .92, y * .95, z), (x * 1.06, y * 1.04, 1.67), (x * .98, y * 1.0 + .004, 1.60), (x * .62, y * .86 + .012, 1.555)], [.018, .022, .020, .010]))
    for k in range(4): o = (k - 1.5) * .015; R_.append(([(o, .105, 1.60), (o * 1.5, .132, 1.545), (o * 1.2, .134, 1.48), (o * .3, .118, 1.39 + .01 * k)], [.014, .0185, .0160, .0030]))
    return R_
MC = meches_cheveux()
def f_chev(p):
    d = None
    for pts, rs in MC: q = chaine(p, pts, rs, .010); d = q if d is None else sm(d, q, .006)
    return d + .0020 * np.sin(p[..., 0] * 300 + p[..., 1] * 260 + np.sin(p[..., 2] * 60) * 2)
piece("cheveux", f_chev, (-.14, -.09, 1.36), (.14, .18, 1.80), .0038, poil, "poil", ["tete", "queue1", "queue2"])
piece("ruban", lambda p: sm(ell(p, (0, .118, 1.585), (.030, .024, .014)), np.minimum(cap(mir(p), (.01, .130, 1.585), (.050, .140, 1.600), .010, .015), cap(mir(p), (.01, .132, 1.58), (.034, .146, 1.52), .008, .011)), .010), (-.09, .07, 1.48), (.09, .18, 1.64), .0034, CEINT, "tissu", ["queue1"])
# ------------------------------------------------------------------ chapeau tricorne
def chapeau():
    nt, nr = 120, 14; V = []; F = []
    for i in range(nt):
        a = 2 * math.pi * i / nt; f = (.5 - .5 * math.cos(3 * a)) ** .8; f = f * (1. if True else 1)
        for j in range(nr):
            t = j / (nr - 1); r0 = .098; L = .112 * (1 - .18 * f) + .008 * math.sin(a * 5 + 1); an = math.radians(8 + (82 * f) * st_(.10, .75, t)); r = r0 + 0; x = 0
            if j == 0: V.append((math.sin(a) * r0, .014 - math.cos(a) * r0 * 1.12, 1.722)); rr = r0; zz = 1.722
            else: rr += L / (nr - 1) * math.cos(an); zz += L / (nr - 1) * math.sin(an); V.append((math.sin(a) * rr, .014 - math.cos(a) * rr * 1.12, zz + .004 * math.sin(a * 7 + 2) * t))
    for i in range(nt):
        for j in range(nr - 1): a = i * nr + j; b = ((i + 1) % nt) * nr + j; F.append((a, b, b + 1, a + 1))
    return np.array(V), F, nt, nr
def st_(a, b, x): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def epaissir(V, F, e):
    N = np.zeros_like(V); Fa = np.array(F); n = np.cross(V[Fa[:, 2]] - V[Fa[:, 0]], V[Fa[:, 3]] - V[Fa[:, 1]])
    for k in range(4): np.add.at(N, Fa[:, k], n)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; m = len(V); V2 = np.concatenate([V + N * e / 2, V - N * e / 2]); ar = {}
    for f in F:
        for k in range(4): a, b = f[k], f[(k + 1) % 4]; ar[(a, b)] = ar.get((a, b), 0) + 1
    F2 = [tuple(f) for f in F] + [tuple(i + m for i in f[::-1]) for f in F] + [(a, a + m, b + m, b) for (a, b) in ar if (b, a) not in ar]; return V2, F2
def tube(P, r, n=8, ferme=False):
    P = np.array(P, float); T = np.roll(P, -1, 0) - np.roll(P, 1, 0) if ferme else np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9; V = []; F = []; m = len(P); r = np.broadcast_to(r, (m,)); X = np.cross(T[0], [0, 0, 1.]); X = X if np.linalg.norm(X) > .1 else np.cross(T[0], [1., 0, 0])
    for i in range(m):
        X = X - X @ T[i] * T[i]; X /= np.linalg.norm(X) + 1e-9; Y = np.cross(T[i], X)
        for j in range(n): a = 2 * math.pi * j / n; V.append(P[i] + (X * math.cos(a) + Y * math.sin(a)) * r[i])
    for i in range(m if ferme else m - 1):
        for j in range(n): a = i * n + j; b = i * n + (j + 1) % n; k = ((i + 1) % m) * n; F.append((a, b, k + (j + 1) % n, k + j))
    return np.array(V), F
VC, FC, NT, NR = chapeau(); V, F = epaissir(VC, FC, .009); FEUTRE = (.050, .030, .022); ajouter("bord_chapeau", V, F, lambda V: np.array(FEUTRE) * (.7 + .7 * val3(V, 26))[:, None], "cuir", ["chapeau"])
V, F = tube(VC.reshape(NT, NR, 3)[:, -1], .0075, 8, True); ajouter("galon", V, F, OR, "metal", ["chapeau"])
def f_crown(p): return sx(ell(p, (0, .014, 1.735), (.107, .118, .088)), -(p[..., 2] - 1.715), .006) + .004 * np.sin(p[..., 0] * 40 + 1) * np.sin(p[..., 1] * 34)
piece("calotte", f_crown, (-.13, -.13, 1.69), (.13, .16, 1.85), .0046, lambda V: np.array(FEUTRE) * (.7 + .7 * val3(V, 26))[:, None], "cuir", ["chapeau"])
a = np.linspace(0, 2 * math.pi, 61)[:-1]; V, F = tube(np.stack([np.sin(a) * .106, .014 - np.cos(a) * .118, 1.732 + 0 * a], 1), .010, 8, True); ajouter("ruban_chapeau", V, F, CEINT, "tissu", ["chapeau"])
# plume de goeland
t = np.linspace(0, 1, 22); ax = np.stack([.085 + .030 * t, .045 + .165 * t + .02 * np.sin(t * 3), 1.770 + .105 * np.sin(t * 2.2) - .02 * t], 1); la = .034 * np.sin(math.pi * np.clip(t * .93 + .05, 0, 1)) ** .6; V = []; F = []
for i in range(22):
    for j in range(7): q = (j - 3) / 3; V.append(ax[i] + np.array([q * la[i] * .75, -.004 * abs(q), q * la[i] * .55 - .010 * q * q + .0025 * math.sin(i * 2.1) * q]) + np.array([0, .02, -.004]) * abs(q) * t[i])
for i in range(21):
    for j in range(6): a_ = i * 7 + j; F.append((a_, a_ + 1, a_ + 8, a_ + 7))
V, F = epaissir(np.array(V), F, .003); ajouter("plume", V, F, lambda V: np.where((V[:, 1] > .165)[:, None], np.array([.10, .11, .13]), np.array([.80, .78, .72])) * (.8 + .3 * val3(V, 70))[:, None], "plume", ["chapeau"])
# ------------------------------------------------------------------ torse, chemise
def f_torse(p0, e=0.):
    p = mir(p0); d = ell(p0, (0, .016, 1.300), (.150, .112, .165)); d = sm(d, ell(p0, (0, .014, 1.085), (.134, .112, .125)), .08); d = sm(d, ell(p0, (0, -.030, 1.095), (.112, .098, .095)), .06); d = sm(d, ell(p0, (0, .012, .955), (.142, .112, .095)), .06); d = sm(d, cap(p, (.06, .018, 1.425), (.178, .016, 1.412), .058, .060), .06); d = sm(d, ell(p, (.068, -.050, 1.330), (.070, .050, .058)), .05); d = sm(d, cap(p, (.0, .03, 1.44), (.09, .03, 1.415), .066, .05), .04); return d - e
piece("chemise", lambda p: f_torse(p, .002) + .0035 * np.sin(p[..., 2] * 110 + np.sin(p[..., 0] * 26) * 2.2 + p[..., 0] * 30) * np.exp(-((p[..., 2] - 1.13) / .10) ** 2), (-.26, -.18, .86), (.26, .18, 1.50), .0062, lambda V: np.array(CHEMISE) * (.93 + .13 * val3(V, 9))[:, None], "tissu", CORPS)
piece("col_chemise", lambda p: sm(np.maximum(np.abs(ell(p, (0, .022, 1.462), (.078, .076, .05))) - .006, np.abs(p[..., 2] - 1.468) - .018), boite(mir(p), (.040, -.088, 1.432), (.060, .012, .052), .005, rotm(-28, 24, 18)), .010), (-.13, -.16, 1.34), (.13, .13, 1.52), .0040, lambda V: np.array(CHEMISE) * (.9 + .25 * val3(V, 40))[:, None], "tissu", ["torse", "cou"])
# gilet ouvre, manteau
def ouv(p, z0=1.46, z1=.96): # demi-ouverture devant
    t = np.clip((p[..., 2] - z1) / (z0 - z1), 0, 1); return .050 + .030 * np.sin(math.pi * t) + .030 * t
def f_manteau(p0):
    p = mir(p0); k = np.exp(-((p0[..., 2] - 1.10) / .10) ** 2) + .7 * np.exp(-((p[..., 0] - .155) / .05) ** 2 - ((p0[..., 2] - 1.33) / .08) ** 2); d = np.abs(f_torse(p0, .0185) - .85 * plis(p, (.25, 0, .97), 46, .0046) * k - .85 * plis(p, (.8, 0, .6), 30, .0026, 2.) * (1 - np.clip(k, 0, 1) * .5)) - .0078; d = np.maximum(d, .955 - p0[..., 2]); d = np.maximum(d, p0[..., 2] - 1.475 - .02 * (p0[..., 1] > 0)); d = sx(d, -np.where(p0[..., 1] < .0, np.abs(p0[..., 0]) - ouv(p0), 1.), .006); d = sx(d, cap(p0, (0, .012, 1.40), (0, .0, 1.60), .074, .095) * -1, .006) if False else d
    d = np.maximum(d, -cap(p, (.178, .016, 1.412), (.40, .04, 1.16), .058, .050)) if False else d
    cou_ = np.minimum(np.where(p0[..., 1] > .02, np.abs(p0[..., 0]), 1.), np.minimum(np.where(p0[..., 1] > .0, np.abs(p[..., 0] - .085 - .25 * np.clip(1.28 - p0[..., 2], -.1, .15) ** 2 * 4), 1.), np.abs(p[..., 0] - .172 + .22 * (p0[..., 2] - 1.34) ** 2 * 4))); d = d + .0012 * np.exp(-(cou_ / .0042) ** 2)
    return d
def cmant(V):
    c = np.array(MANTEAU) * (.92 + .16 * val3(V, 9))[:, None]; return c
piece("manteau", f_manteau, (-.28, -.20, .93), (.28, .20, 1.52), .0042, cmant, "tissu", CORPS)
def f_manche0(p): d = chaine(p, [(.150, .016, 1.420), (.215, .020, 1.378), (.300, .030, 1.280), (.378, .036, 1.190)], [.066, .070, .062, .060], .03); d = sm(d, cap(p, (.368, .036, 1.202), (.372, .036, 1.196), .064), .02); return d
def f_manche(p): d = f_manche0(p); d = creuser(d, p, [((.265, -.040, 1.250), (.300, .020, 1.355), .0085), ((.295, -.035, 1.225), (.335, .020, 1.320), .0095), ((.325, -.030, 1.200), (.365, .025, 1.290), .0085), ((.180, -.050, 1.345), (.215, .010, 1.440), .0080), ((.205, -.045, 1.310), (.250, .015, 1.405), .0075), ((.270, .095, 1.250), (.310, .060, 1.340), .0085), ((.310, .098, 1.215), (.345, .060, 1.300), .0085)], f_manche0, 'manche'); return d - plis(p, (.70, 0, -.71), 62, .0034) * np.exp(-((p[..., 0] - .33) / .075) ** 2) - plis(p, (.5, .5, -.71), 40, .0030, 3.)
piece("manche", f_manche, (.08, -.07, 1.10), (.46, .13, 1.52), .0044, cmant, "tissu", ["clav_g", "bras_g", "avant_g", "torse"], 1, True)
AX = np.array(J["main_g"]) - np.array(J["avant_g"]); AX /= np.linalg.norm(AX)
def le(a): return np.array(J["avant_g"]) + AX * a
def f_revers(p): q = p - np.array(J["avant_g"]); t = q @ AX; r = np.linalg.norm(q - t[..., None] * AX, axis=-1); return np.maximum(np.abs(r - (.067 + .10 * np.clip(-t + .03, -.03, .06) * .35)) - .0075, np.abs(t - .004) - .038) - .003
piece("revers", f_revers, (.27, -.07, 1.09), (.47, .14, 1.30), .0046, lambda V: np.array(DOUBLURE) * (.75 + .5 * val3(V, 30))[:, None], "tissu", ["avant_g", "bras_g"], 1, True)
piece("manche_chemise", lambda p: chaine(p, [le(-.02), le(.05), le(.110), le(.150)], [.048, .058, .062, .046], .03) - plis(p, AX, 70, .0056, 1.), (.30, -.10, .98), (.56, .14, 1.28), .0050, lambda V: np.array(CHEMISE) * (.84 + .3 * val3(V, 36))[:, None], "tissu", ["avant_g"], 1, True)
def f_bout(p): q = p - le(.152); t = q @ AX; r = np.linalg.norm(q - t[..., None] * AX, axis=-1); return np.maximum(np.abs(r - .042) - .007, np.abs(t) - .011) - .002
piece("bande_chemise", f_bout, (.38, -.10, .98), (.58, .12, 1.18), .0036, lambda V: np.array(CHEMISE) * .85 * (.9 + .2 * val3(V, 40))[:, None], "tissu", ["avant_g"], 1, True)
# avant-bras et main
def f_main(p):
    d = chaine(p, [le(.06), le(.12), le(.20), le(.265), mp(.01, 0, 0)], [.042, .043, .033, .0270, .028], .02); d = sm(d, boite(p, mp(.054, .0, -.001), (.088, .088, .030), .014, np.stack([DH, PH, LH], 1)), .014); d = sm(d, ell(p, mp(.040, -.034, -.012), (.034, .018, .019)), .012); d = sm(d, ell(p, le(.255) + LH * .016 - PH * .018, (.013,) * 3), .010)
    for n in DOIGTS: d = sm(d, cap(p, mp(.018, DOIGTS[n][1] * .55, .013), mp(DOIGTS[n][0] - .01, DOIGTS[n][1], .012), .0040, .0062), .006) # tendons
    for pts in ([le(.17) + LH * .030, le(.23) + LH * .026 + PH * .006, mp(.02, .010, .016), mp(.06, .020, .017)], [mp(.03, -.004, .017), mp(.062, -.012, .0165)]): d = sm(d, chaine(p, pts, [.0028] * len(pts), .002), .004) # veines
    F = None
    for n in DOIGTS:
        q, r = doigt(n); e = chaine(p, [mp(.052, DOIGTS[n][1] * .86, .002)] + q, [r * 1.05, r * 1.10, r * .98, r * .94, r * .80], .004)
        for k in (1, 2): e = sm(e, ell(p, q[k] + LH * r * .18, (r * 1.10,) * 3), .004)
        e = sm(e, ell(p, q[3] - (q[3] - q[2]) / np.linalg.norm(q[3] - q[2]) * r * .4, (r * .92,) * 3), .003); d = sm(d, ell(p, q[0] + LH * .0075, (r * 1.22, r * 1.15, r * 1.1)), .006); d = sm(d, ell(p, q[0] + LH * .0115, (r * .62, r * .62, r * .55)), .005); d = sm(d, cap(p, q[0] + LH * .0090, q[0] * .30 + mp(.022, 0, .0135) * .70, .0042, .0026), .0055)
        for k in (1, 2): # plis des jointures
            ax = q[k + 1] - q[k - 1]; ax /= np.linalg.norm(ax); up = LH - LH @ ax * ax; up /= np.linalg.norm(up); tr = np.cross(ax, up)
            for o in (-.0032, .0004, .0040): c = q[k] + ax * o + up * r * 1.16; e = sx(e, -cap(p, c - tr * r * .55, c + tr * r * .55, .0011), .0014)
        F = e if F is None else np.minimum(F, e)
    d = sm(d, F, .0050); T = chaine(p, [mp(.012, .016, -.012)] + POUCE, [.024, .0205, .0160, .0150, .0118], .006); T = sm(T, ell(p, POUCE[2] + LH * .002, (.0165,) * 3), .004); d = sm(d, T, .008); return sm(d, ell(p, mp(.034, .034, -.014), (.028, .022, .020)), .012)
def c_main(V): c = np.tile(np.array(PEAU), (len(V), 1)); r = sum(g_(V, q + LH * .01, (.013,) * 3) for n in DOIGTS for q in doigt(n)[0][:3]); r = np.clip(r, 0, 1)[:, None] * .5; return (c * (1 - r) + np.array((.58, .17, .10)) * r) * (.88 + .24 * val3(V, 55))[:, None]
piece("main", f_main, (.36, -.17, .78), (.74, .13, 1.18), .0027, c_main, "peau", ["avant_g", "main_g"] + [n + "%d_g" % k for n in list(DOIGTS) + ["pouce"] for k in (1, 2, 3)], 1, True)
for s in (1, -1):
    for n in list(DOIGTS) + ["pouce"]:
        q, r = doigt(n) if n != "pouce" else (POUCE, .0135); ax = q[3] - q[2]; ax /= np.linalg.norm(ax); up = LH - LH @ ax * ax if n != "pouce" else (PH * .55 + LH * .85); up = up - up @ ax * ax; up /= np.linalg.norm(up); tr = np.cross(ax, up); V, F = sphere((0, 0, 0), 1., 10); V = q[3] - ax * r * .10 + up * r * .62 + V[:, :1] * ax * r * .92 + V[:, 1:2] * tr * r * .68 + V[:, 2:] * up * r * .26
        ajouter("ongle", V * [s, 1, 1], F, (.62, .38, .28), "cuir", [n + "3_" + ("g" if s > 0 else "d")])
q, r = doigt("majeur"); V, F = tube([(q[0] + q[1]) / 2 + (math.cos(a) * PH + math.sin(a) * LH) * .0165 for a in np.linspace(0, 2 * math.pi, 25)[:-1]], .0040, 8, True); ajouter("bague", V, F, OR, "metal", ["majeur1_g"])
# ------------------------------------------------------------------ basques du manteau : coque elliptique qui s'evase
def basque():
    nt, nz = 150, 30; V = []; F = []; ids = {}
    for j in range(nz):
        t = j / (nz - 1)
        for i in range(nt):
            u = i / (nt - 1); d_ = 58 + 62 * t ** .8; a = math.radians(d_ + (360 - 2 * d_) * u); a += math.copysign(.20 * t ** 1.2 * max(0, 1 - abs(u - .5) * 3.2), u - .5); z = .985 - .47 * t * (1 - .10 * math.cos(a) * 0); rx = .156 + .038 * t ** 1.15; ry = .124 + .062 * t ** 1.1; sg = math.sin(a * 9 + 1.3); pl = (.021 * math.copysign(abs(sg) ** .72, sg) + .009 * math.sin(a * 17)) * t ** 1.0; x = math.sin(a) * (rx + pl); y = .012 - math.cos(a) * (ry + pl); fe = abs(u - .5) * (nt - 1); y += .012 * t * math.exp(-(fe / 5) ** 2)
            z += (-.026 * max(0, math.sin(a * 5.3 + 2)) ** 3 + .020 * max(0, math.sin(a * 11.7 + .5)) ** 5 + .010 * math.sin(a * 31)) * t ** 6; V.append((x, y, z))
    for j in range(nz - 1):
        for i in range(nt - 1):
            if i == (nt - 1) // 2 and j > 1: continue
            a = j * nt + i; F.append((a, a + nt, a + nt + 1, a + 1))
    return np.array(V), F, nt, nz
VB, FB, NB, NZ = basque(); V, F = epaissir(VB, FB, .015); m = len(VB)
def cbas(V): c = cmant(V); c[m:] = np.array(DOUBLURE) * (.6 + .5 * val3(V[m:], 24))[:, None]; b = np.clip((.60 - V[:, 2]) / .06, 0, 1)[:, None] * .55; return c * (1 - b) + np.array((.10, .075, .05)) * b
TAILS = ["bassin"] + [n + k for n in ("pan1_", "pan2_", "flanc1_", "flanc2_") for k in "gd"]
N0 = np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]]); dehors = N0 @ (V[F[0][0]] * [1, 1, 0]) > 0
if not dehors:
    _c = cbas
    def cbas(V, _c=_c): c = cmant(V); c[:m] = np.array(DOUBLURE) * (.6 + .5 * val3(V[:m], 24))[:, None]; b = np.clip((.60 - V[:, 2]) / .06, 0, 1)[:, None] * .55; return c * (1 - b) + np.array((.10, .075, .05)) * b
ajouter("basques", V, F, cbas, "tissu", TAILS)
G = VB.reshape(NZ, NB, 3)
for i in (0, NB - 1): V, F = tube(G[:, i], .0078, 8); ajouter("galon_basque", V, F, OR, "metal", TAILS)
V, F = tube(G[-1], .0092, 8); ajouter("basques", V, F, lambda V: np.array(MANTEAU) * .62 * (.9 + .2 * val3(V, 12))[:, None], "tissu", TAILS)
for i_ in (NB // 2 - 1, NB // 2 + 2, NB // 4, 3 * NB // 4): V, F = tube(G[1:, i_], .0052, 6); ajouter("basques", V, F, lambda V: np.array(MANTEAU) * .80 * (.9 + .2 * val3(V, 12))[:, None], "tissu", TAILS)
# galons du devant, boutons, col releve, epaulettes
for s in (1, -1):
    P = []
    for z in np.linspace(1.455, .975, 34):
        x = float(ouv(np.array([[0, 0, z]]))[0]) + .004; ys = np.linspace(-.22, .02, 240); d = f_torse(np.stack([np.full(240, x), ys, np.full(240, z)], 1), .0165); P.append((s * x, ys[np.argmax(d < 0)] - .003, z))
    V, F = tube(P, .0078, 8); ajouter("galon_devant", V, F, OR, "metal", CORPS)
    for k in range(6):
        z = 1.385 - k * .072; x = float(ouv(np.array([[0, 0, z]]))[0]) + .034; ys = np.linspace(-.22, .02, 240); y = ys[np.argmax(f_torse(np.stack([np.full(240, x), ys, np.full(240, z)], 1), .0165) < 0)]; V, F = sphere((0, 0, 0), .0125, 8); V = V * [1, .5, 1] + [s * x, y - .006, z]; ajouter("bouton", V, F, OR, "metal", CORPS)
def f_col(p): q = p - np.array([0, .030, 1.478]); a = np.arctan2(q[..., 0], -q[..., 1]); r = np.sqrt(q[..., 0] ** 2 + q[..., 1] ** 2); z = q[..., 2]; rc = .088 + .36 * np.clip(z + .02, 0, .1) + .012 * np.sin(a * 3); d = np.maximum(np.abs(r - rc) - .0075, np.abs(z - .015) - .040 - .010 * np.cos(a * 2)); return np.maximum(d, .62 - np.abs(a)) if False else sx(d, (.75 - np.abs(a)) * .09, .006)
piece("col", f_col, (-.16, -.14, 1.42), (.16, .18, 1.56), .0046, lambda V: np.where((np.hypot(V[:, 0], V[:, 1] - .03) < .094 + .36 * np.clip(V[:, 2] - 1.458, 0, .1))[:, None], np.array(DOUBLURE), np.array(MANTEAU)) * (.75 + .5 * val3(V, 26))[:, None], "tissu", ["torse", "cou"])
# echarpe de taille, baudrier, boucle, tube a cartes
def f_ech(p): z = p[..., 2] - 1.020 - .012 * np.sin(p[..., 0] * 9); d = np.maximum(f_torse(p, .031) - plis(p, (.12, .05, 1.), 130, .0042, 1.), np.abs(z) - .046); return np.maximum(d, -f_torse(p, .006))
piece("echarpe", f_ech, (-.24, -.20, .95), (.24, .18, 1.10), .0046, lambda V: np.array(CEINT) * (.70 + .55 * val3(V * [1, 1, 3], 24))[:, None], "tissu", ["bassin", "dos"])
piece("noeud", lambda p: sm(ell(p, (.112, -.112, 1.010), (.036, .028, .030)), np.minimum(chaine(p, [(.118, -.118, 1.0), (.135, -.140, .93), (.130, -.135, .83), (.142, -.130, .745)], [.014, .019, .021, .024], .02) + .004 * np.sin(p[..., 0] * 130), chaine(p, [(.105, -.118, 1.0), (.092, -.142, .94), (.096, -.138, .87)], [.013, .018, .022], .02)), .012), (.03, -.20, .70), (.21, -.06, 1.06), .0046, lambda V: np.array(CEINT) * (.70 + .55 * val3(V * [2, 2, 1], 24))[:, None], "tissu", ["bassin", "flanc1_g"])
def f_baud(p): n = np.array([.62, 0, .785]); q = (p - np.array([0, 0, 1.225])) @ n; return np.maximum(np.maximum(f_torse(p, .0305), -f_torse(p, .018)), np.abs(q) - .030)
piece("baudrier", f_baud, (-.26, -.20, .98), (.26, .20, 1.50), .0046, lambda V: np.array(CUIR) * (.7 + .6 * val3(V, 30))[:, None], "cuir", CORPS)
piece("boucle", lambda p: np.maximum(boite(p, (-.004, -.132, 1.228), (.092, .020, .080), .010, rotm(0, 38, 0)), -boite(p, (-.004, -.132, 1.228), (.056, .05, .044), .008, rotm(0, 38, 0))), (-.08, -.20, 1.15), (.08, -.12, 1.31), .0034, OR, "metal", ["torse", "dos"])
TA, TB = np.array((-.205, .165, 1.470)), np.array((.175, .170, 1.020)); TD = (TB - TA) / np.linalg.norm(TB - TA)
def f_tubec(p): q = p - TA; t = q @ TD; r = np.linalg.norm(q - t[..., None] * TD, axis=-1); return np.maximum(r - .043 - .003 * np.sin(t * 46), np.abs(t - .295) - .295) - .004
piece("tube_cartes", f_tubec, (-.27, .10, .95), (.25, .24, 1.54), .0050, lambda V: np.array(CUIR) * 1.5 * (.7 + .6 * val3(V, 26))[:, None], "cuir", ["torse"])
def f_bag(p):
    q = p - TA; t = q @ TD; r = np.linalg.norm(q - t[..., None] * TD, axis=-1); d = None
    for a, l in ((.0, .030), (.585, .030), (.20, .012), (.42, .012)): e = np.maximum(np.abs(r - .050) - .005, np.abs(t - a) - l) if l < .02 else np.maximum(r - .053, np.abs(t - a) - l); d = e if d is None else np.minimum(d, e)
    return d - .002
piece("bagues_tube", f_bag, (-.29, .08, .93), (.27, .25, 1.56), .0046, OR, "metal", ["torse"])
# parchemin qui depasse
t = np.linspace(0, 3.2 * math.pi, 46); rs = .012 + .0035 * t; X_ = np.cross(TD, [0, 1, 0]); X_ /= np.linalg.norm(X_); Y_ = np.cross(TD, X_); V = []; F = []
for k, l in enumerate((-.01, .085)):
    for a_, r_ in zip(t, rs): V.append(TA - TD * (l + .012 * math.sin(a_ * 1.3)) + (X_ * math.cos(a_) + Y_ * math.sin(a_)) * r_ * .85)
for i in range(45): F.append((i, i + 1, 47 + i, 46 + i))
V, F = epaissir(np.array(V), F, .0025); ajouter("parchemin", V, F, lambda V: np.array((.62, .47, .26)) * (.75 + .4 * val3(V, 40))[:, None], "tissu", ["torse"])
# ------------------------------------------------------------------ pantalon, bottes
PP = [((.015, -.118, .915), (.135, -.105, .835), .0105), ((.020, -.115, .880), (.150, -.090, .775), .0085), ((.030, -.105, .845), (.120, -.108, .740), .0065), ((.205, -.03, .900), (.135, -.105, .860), .0075),
      ((.060, -.085, .610), (.190, -.060, .570), .0100), ((.050, -.080, .572), (.185, -.070, .532), .0105), ((.190, -.060, .640), (.100, -.098, .600), .0070), ((.060, -.075, .520), (.150, -.092, .492), .0105), ((.195, -.030, .515), (.110, -.090, .470), .0100), ((.070, -.080, .465), (.160, -.085, .448), .0090),
      ((.040, .090, .600), (.180, .085, .560), .0100), ((.050, .088, .560), (.185, .080, .520), .0100), ((.060, .085, .510), (.170, .085, .475), .0100), ((.030, .125, .900), (.150, .105, .830), .0090)]
def f_pant0(p0): p = mir(p0); d = chaine(p, [(.085, .010, .930), (.108, .002, .760), (.116, -.006, .620), (.118, -.010, .500), (.119, .0, .420)], [.102, .098, .090, .086, .066], .05); return sm(d, ell(p0, (0, .012, .950), (.146, .115, .085)), .05)
def f_pant(p0):
    p = mir(p0); d = chaine(p, [(.085, .010, .930), (.108, .002, .760), (.116, -.006, .620), (.118, -.010, .500), (.119, .0, .420)], [.102, .098, .090, .086, .066], .05); d = sm(d, ell(p0, (0, .012, .950), (.146, .115, .085)), .05); d = sx(d, -(p[..., 0] - .006), .02) if False else d
    return creuser(d, p, PP, f_pant0, 'pant') - plis(p, (.15, .2, .97), 58, .0040) * np.exp(-((p[..., 2] - .47) / .085) ** 2) - plis(p, (.4, .4, .8), 22, .0022, 5.)
piece("pantalon", f_pant, (-.25, -.16, .38), (.25, .16, 1.04), .0062, lambda V: np.array(PANT) * 1.04 * (.92 + .16 * val3(V, 9))[:, None], "tissu", ["bassin", "cuisse_g", "tibia_g", "cuisse_d", "tibia_d"])
def f_botte0(p):
    d = chaine(p, [(.119, .006, .400), (.121, .014, .280), (.125, .026, .150), (.126, .030, .100)], [.074, .066, .058, .060], .04); d = sm(d, ell(p, (.130, -.015, .062), (.056, .105, .052)), .045); d = sm(d, ell(p, (.140, -.115, .050), (.062, .078, .046)), .040); d = sm(d, ell(p, (.126, .062, .050), (.046, .044, .050)), .03); d = sx(d, -(p[..., 2] - .012), .006)
    return d
def f_botte(p):
    d = f_botte0(p)
    d = creuser(d, p, [((.065, -.045, .215), (.185, -.040, .200), .0075), ((.070, -.045, .185), (.185, -.045, .168), .0085), ((.075, -.060, .150), (.180, -.060, .138), .0075), ((.080, .075, .200), (.175, .075, .180), .0070)], f_botte0, 'botte'); return d - plis(p, (.1, .35, .93), 60, .0040) * np.exp(-((p[..., 2] - .185) / .055) ** 2) - plis(p, (.1, .6, .8), 70, .0036, 2.) * np.exp(-((p[..., 1] + .075) / .03) ** 2) * (p[..., 2] < .12)
piece("botte", f_botte, (.03, -.22, -.01), (.23, .13, .44), .0052, lambda V: np.array(CUIR) * (.90 + .20 * val3(V, 10))[:, None] + np.clip((.07 - V[:, 2]) / .05, 0, 1)[:, None] * np.array((.05, .035, .02)), "cuir", ["tibia_g", "pied_g", "orteil_g"], 1, True)
def f_semelle(p): q = p.copy(); q[..., 2] = .06; d2 = sm(sm(ell(q, (.130, -.015, .062), (.058, .107, .06)), ell(q, (.140, -.115, .055), (.066, .082, .05)), .04), ell(q, (.126, .062, .055), (.050, .048, .05)), .03); return np.maximum(d2 - .003, np.abs(p[..., 2] - .011) - .011 - .016 * np.exp(-((p[..., 1] - .075) / .03) ** 2) * 0) - .002
piece("semelle", f_semelle, (.03, -.23, -.02), (.24, .14, .05), .0048, (.035, .022, .015), "cuir", ["pied_g", "orteil_g"], 1, True)
def f_rabat(p): z = p[..., 2]; r = np.hypot(p[..., 0] - .119, (p[..., 1] - .004) * 1.03); rc = .083 + .20 * np.clip(.445 - z, 0, .12) + .004 * np.sin(np.arctan2(p[..., 1], p[..., 0] - .119) * 5); return np.maximum(np.abs(r - rc) - .0075, np.abs(z - .405 - .012 * np.sin(np.arctan2(p[..., 1], p[..., 0] - .119))) - .046) - .003
piece("rabat", f_rabat, (-.01, -.13, .33), (.25, .14, .48), .0050, lambda V: np.array(CUIR) * 1.7 * (.7 + .6 * val3(V, 26))[:, None], "cuir", ["tibia_g"], 1, True)
piece("sangle", lambda p: np.maximum(np.abs(chaine(p, [(.125, .026, .150), (.130, -.05, .085)], [.063, .062], .02)) - .006, np.abs((p - np.array((.128, -.006, .118))) @ np.array([0, .46, .888])) - .014), (.04, -.12, .04), (.22, .11, .20), .0040, lambda V: np.array(CUIR) * .6, "cuir", ["pied_g"], 1, True)
piece("boucle_botte", lambda p: np.maximum(boite(p, (.196, -.010, .120), (.018, .050, .046), .006), -boite(p, (.200, -.010, .120), (.05, .026, .022), .004)), (.16, -.05, .08), (.22, .03, .16), .0030, OR, "metal", ["pied_g"], 1, True)

# ------------------------------------------------------------------ garde-robe : pieces au choix
SB = [([(.010, -.114, 1.676), (.022, -.128, 1.690), (.030, -.128, 1.704)], [.0070, .0085, .0018]), ([(.018, -.116, 1.680), (.034, -.128, 1.692), (.048, -.122, 1.708)], [.0075, .0095, .0018]), ([(.030, -.114, 1.684), (.050, -.120, 1.694), (.066, -.104, 1.708)], [.0075, .0095, .0018]), ([(.044, -.104, 1.686), (.064, -.100, 1.692), (.084, -.080, 1.700)], [.0070, .0085, .0015]), ([(.054, -.094, 1.684), (.072, -.084, 1.682), (.088, -.066, 1.674)], [.0060, .0065, .0015])]
def union(p, L, k, **q):
    d = None
    for pts, rs in L: e = meche(p, pts, rs, **q); d = e if d is None else sm(d, e, k)
    return d

piece("alt_sourcil", lambda p: union(p, SB, .0018, can=5, prof=.24), (-.0, -.15, 1.65), (.11, -.04, 1.73), .0019, poil, "poil", ["sourcil_g"], 1, True)
def meches_barbe2():
    L = []
    for k in range(15): # cotes et menton
        a = math.radians(-92 + 184 * k / 14); x = math.sin(a) * .080; y = -.034 - math.cos(a) * .066; z = 1.578 + .030 * abs(math.sin(a)) ** 2; l = .075 + .135 * math.cos(a) ** 2; o = .012 * math.sin(k * 2.3); L.append(([(x, y, z), (x * 1.10, y - .012, z - l * .33), (x * .84 + o, y - .016, z - l * .70), (x * .42 + o * 2, y * .95 - .006, z - l)], [.0205, .0250, .0190, .0020]))
    for k in range(11):
        a = math.radians(-70 + 140 * k / 10); x = math.sin(a) * .066; y = -.040 - math.cos(a) * .080; z = 1.556; l = .07 + .085 * math.cos(a); o = .014 * math.sin(k * 3.1 + 1); L.append(([(x, y, z), (x * 1.06 + o * .4, y - .013, z - l * .4), (x * .80 + o, y - .012, z - l * .75), (x * .55 + o * 1.6, y + .002, z - l)], [.0165, .0200, .0145, .0016]))
    for s in (1, -1):
        for k in range(3): z = 1.64 - k * .022; L.append(([(s * .089, -.012 - k * .006, z + .03), (s * .093, -.018 - k * .010, z), (s * .088, -.030 - k * .012, z - .035)], [.010, .0145, .0120]))
    return L
MB2 = [(a, [{.0215: .0205, .0235: .0250, .0180: .0190, .0040: .0020, .0165: .0165, .0185: .0200, .0130: .0145, .0030: .0016}.get(round(x, 4), x) for x in r]) for a, r in meches_barbe2()]
def lisser(P, n):
    P = np.array(P, float); u = np.linspace(0, 1, len(P)); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); r = []
    for x in np.linspace(0, len(P) - 1.0001, n): i = int(x); t = x - i; a, b, c, d = Q[i], Q[i + 1], Q[i + 2], Q[i + 3]; r.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(r)
def boucles(nom, L, os_, centre=(0, .015), nb=3, ec=.011, gros=.62, n=15, m=10, plat=.72, miroir=False, frise=.004):
    """Chaque meche devient plusieurs boucles effilees, cannelees, posees les unes sur les autres."""
    RB = np.random.default_rng(5); V = []; F = []; K = []
    for k, (pts, rs) in enumerate(L):
        for j in range(nb):
            f = (j - (nb - 1) / 2); Q = lisser(pts, n); r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(rs)), rs) * gros * RB.uniform(.85, 1.15); t = np.linspace(0, 1, n)
            O = Q - np.stack([np.full(n, centre[0]), np.full(n, centre[1]), Q[:, 2]], 1); O /= np.linalg.norm(O, axis=1, keepdims=True) + 1e-9; T = np.gradient(Q, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9; O = O - (O * T).sum(1, keepdims=True) * T; O /= np.linalg.norm(O, axis=1, keepdims=True) + 1e-9; W = np.cross(T, O)
            Q = Q + W * (f * ec * (1 - .25 * t) + RB.uniform(-.003, .003) + frise * np.sin(t * RB.uniform(5, 9) + RB.uniform(0, 6)) * t)[:, None] + O * ((.004 if j % 2 else -.001) + RB.uniform(-.002, .003) + frise * .8 * np.sin(t * RB.uniform(4, 8) + RB.uniform(0, 6)) * t)[:, None]
            Q = Q + T * (RB.uniform(-.010, .014) * min(1, ec / .0115) ** 1.6 * t ** 2)[:, None]; r = r * np.minimum(1, (1 - t) * 4.2 + .04) * np.minimum(1, .55 + t * 2.5); ph = RB.uniform(0, 6); tw = RB.uniform(-2.2, 2.2); b = len(V); K += [RB.uniform(.66, 1.34)] * (n * m); Q = Q + O * (.016 * min(1, ec / .0115) ** 1.5 * RB.uniform(.2, 1.) * t ** 3)[:, None] + W * (RB.uniform(-.012, .012) * min(1, ec / .0115) * t ** 2)[:, None]
            for i in range(n):
                for q in range(m): an = 2 * math.pi * q / m; rr = r[i] * (.84 + .24 * abs(math.sin(an * 1.5 + ph + tw * t[i])) ** .8); V.append(Q[i] + W[i] * math.cos(an) * rr + O[i] * math.sin(an) * rr * plat)
            for i in range(n - 1):
                for q in range(m): F.append((b + i * m + q, b + i * m + (q + 1) % m, b + (i + 1) * m + (q + 1) % m, b + (i + 1) * m + q))
            F += [tuple(b + q for q in range(m - 1, -1, -1)), tuple(b + (n - 1) * m + q for q in range(m))]
    V = np.array(V); F = [tuple(f_)[::-1] for f_ in F]; K = np.array(K)[:, None]; pk = lambda V_: poil(V_) * K; ajouter(nom, V, F, pk, "poil", os_)
    if miroir: ajouter(nom + "_m", V * [-1, 1, 1], [tuple(f_)[::-1] for f_ in F], pk, "poil", [o.replace("_g", "_d") if o.endswith("_g") else o for o in os_])
def mince(L, k): return [(a, [x * k for x in r]) for a, r in L]
boucles("alt_barbe_meches", MB2, ["machoire", "barbe1", "barbe2", "tete"], nb=3, ec=.0125, gros=.70, frise=.0055)
piece("alt_barbe_meches", lambda p: sx(union(p, mince(MB2, .58), .0016, can=6, prof=.26), -ell(p, (0, -.114, 1.5810), (.028, .024, .0130)), .004), (-.14, -.17, 1.33), (.14, .04, 1.70), .0032, poil, "poil", ["machoire", "barbe1", "barbe2", "tete"])
MM_ = [([(.002, -.128, 1.600), (.026, -.136, 1.600), (.056, -.122, 1.588), (.086, -.100, 1.588), (.106, -.084, 1.606), (.108, -.082, 1.628)], [.0080, .0135, .0140, .0100, .0062, .0012]), ([(.004, -.128, 1.596), (.030, -.130, 1.588), (.062, -.112, 1.572), (.092, -.092, 1.574), (.104, -.084, 1.588)], [.0075, .0125, .0110, .0070, .0012]), ([(.006, -.126, 1.592), (.028, -.124, 1.578), (.054, -.108, 1.558), (.064, -.102, 1.540)], [.0070, .0105, .0080, .0012])]
def f_mous2(p): return union(p, MM_, .0016, can=5, prof=.24)
boucles("alt_moustache_meches", MM_, ["tete", "coin_g"], nb=2, ec=.006, gros=.66, n=13, m=8, miroir=True, frise=.0016)
piece("alt_moustache_meches", lambda p: union(p, mince(MM_, .72), .0016, can=5, prof=.24), (-.006, -.17, 1.52), (.13, -.06, 1.65), .0020, poil, "poil", ["tete", "coin_g"], 1, True)
def meches_cheveux2():
    R_ = []
    for k in range(22):
        a = math.radians(-128 + 256 * k / 21); x = math.sin(a) * .090; y = .020 + math.cos(a) * .106; l = .155 + .03 * math.sin(k * 2.7); o = .010 * math.sin(k * 3.3)
        R_.append(([(x * .90, y * .92, 1.765), (x * 1.07, y * 1.05, 1.715), (x * 1.10 + o, y * 1.06, 1.660), (x * 1.02 + o * 1.5, y * 1.03, 1.765 - l), (x * .90 + o * 2.2, y * 1.02, 1.735 - l)], [.018, .0215, .0215, .0150, .0015]))
    for k in range(6): o = (k - 2.5) * .012; R_.append(([(o, .100, 1.61), (o * 1.7, .134, 1.555), (o * 1.9, .140, 1.485), (o * 1.2, .128, 1.42), (o * .8 + .01 * math.sin(k), .122, 1.365 + .012 * (k % 3))], [.013, .0165, .0165, .0120, .0012]))
    return R_
MC2 = meches_cheveux2()
boucles("alt_cheveux_meches", [([q for q in a[1:]], r[1:]) if k_ < 22 else (a, r) for k_, (a, r) in enumerate(MC2)], ["tete", "queue1", "queue2"], centre=(0, .020), nb=2, ec=.012, gros=.64)
piece("alt_cheveux_meches", lambda p: sx(union(p, mince(MC2, .78), .0016, can=5, prof=.24), p[..., 2] - 1.728, .004), (-.14, -.10, 1.34), (.14, .18, 1.80), .0036, poil, "poil", ["tete", "queue1", "queue2"])
def f_courte(p): d = f_tete(p) - .0105; d = np.maximum(d, p[..., 2] - (1.596 + .55 * np.clip(p[..., 1] + .060, 0, .07) + .02)); d = np.maximum(d, 1.505 - p[..., 2]); d = np.maximum(d, p[..., 1] - .004); d = np.maximum(d, (p[..., 1] + .02) * .6 + (1.53 - p[..., 2]) * .8); d = sx(d, -ell(p, (0, -.112, 1.580), (.030, .030, .0135)), .004); d = sx(d, -ell(p, (0, -.140, 1.617), (.040, .040, .022)), .004); return d + .0020 * np.sin(p[..., 0] * 260 + np.sin(p[..., 2] * 120) * 1.5) + .0012 * np.sin(p[..., 2] * 310 + p[..., 0] * 90)
piece("alt_barbe_courte", f_courte, (-.11, -.16, 1.49), (.11, .02, 1.68), .0028, poil, "poil", ["machoire", "tete"])
def f_haut(p): # coque qui suit le crane, sillons peignes vers l'arriere, ligne de front irreguliere
    x, y, z = p[..., 0], p[..., 1], p[..., 2]; d0 = ell(p, (0, .018, 1.672), (.089, .108, .103)); ph = np.arctan2(x, z - 1.650)
    h = np.interp(y, [-.10, -.082, -.060, -.030, .000, .035, .060, .085, .13], [1.748, 1.738, 1.712, 1.690, 1.684, 1.680, 1.640, 1.585, 1.575]) + .006 * np.sin(ph * 17 + 1.) + .004 * np.sin(ph * 31)
    m = (z - h) * .75; on = ph * 15 + np.sin(y * 26 + ph * 3) * .9; gr = np.abs(np.sin(on)) ** .7
    T = .012 + .010 * np.clip((z - 1.69) / .08, 0, 1) + .007 * np.exp(-((y + .075) / .030) ** 2) + .0075 * (gr - .55) + .0016 * np.sin(on * 5 + y * 60) + .004 * np.sin(y * 45 + np.floor(on / math.pi) * 2.1)
    T = T * (.35 + .65 * np.clip(m / .020, 0, 1)); d = sx(d0 - T, -m, .010)
    q = mir(p); return sm(d, cap(q, (.087, -.020, 1.690), (.089, -.022, 1.640), .010, .005), .010)
piece("alt_cheveux_haut", f_haut, (-.15, -.13, 1.55), (.15, .18, 1.86), .0034, poil, "poil", ["tete"])
def f_mch(p): return chaine(p, [(.150, .016, 1.420), (.215, .020, 1.378), (.300, .030, 1.280), (.378, .036, 1.190), le(.02)], [.060, .064, .058, .056, .052], .03) - plis(p, (.70, 0, -.71), 60, .0058) * .9
piece("alt_manche_haut", f_mch, (.08, -.07, 1.10), (.46, .13, 1.52), .0056, lambda V: np.array(CHEMISE) * (.84 + .3 * val3(V, 36))[:, None], "tissu", ["clav_g", "bras_g", "avant_g", "torse"], 1, True)
def f_band(p): z = p[..., 2] - (1.712 - .20 * (p[..., 1] - .0)); d = np.maximum(np.abs(ell(p, (0, .018, 1.676), (.101, .121, .112))) - .0055, -z); d = np.minimum(d, np.maximum(np.abs(ell(p, (0, .018, 1.676), (.104, .124, .112))) - .0080, np.abs(z - .004) - .016)); k = np.minimum(ell(p, (0, .142, 1.668), (.024, .020, .020)), np.minimum(chaine(p, [(.006, .148, 1.664), (.040, .168, 1.62), (.046, .160, 1.55)], [.012, .020, .016], .01), chaine(p, [(-.006, .148, 1.664), (-.022, .175, 1.60), (-.016, .168, 1.52)], [.012, .020, .015], .01))); return sm(d, k, .008) - plis(p, (.2, .3, 1.), 70, .0018)
piece("alt_bandana", f_band, (-.14, -.13, 1.49), (.14, .20, 1.82), .0038, lambda V: np.array(CEINT) * (.72 + .5 * val3(V, 40))[:, None] + ((np.sin(V[:, 0] * 150) * np.sin(V[:, 2] * 150 + V[:, 1] * 90)) > .72)[:, None] * np.array((.25, .22, .15)), "tissu", ["tete"])
def f_bonnet(p): z = p[..., 2] - (1.705 - .10 * p[..., 1]); d = np.maximum(ell(p, (0, .020, 1.700), (.104, .122, .128)), -z); d = sm(d, chaine(p, [(0, .03, 1.80), (.02, .085, 1.835), (.05, .140, 1.80), (.065, .160, 1.745)], [.070, .045, .030, .016], .04), .03); d = np.minimum(d, np.maximum(np.abs(ell(p, (0, .020, 1.695), (.108, .126, .128))) - .012, np.abs(z - .016) - .024)); return d + .0026 * np.sin(np.arctan2(p[..., 0], p[..., 1] - .02) * 44)
piece("alt_bonnet", f_bonnet, (-.15, -.15, 1.66), (.15, .20, 1.90), .0042, lambda V: np.array(MANTEAU) * 1.2 * (.72 + .5 * val3(V, 40))[:, None], "tissu", ["tete"])
piece("alt_bandeau", lambda p: np.minimum(ell(p, (.040, -.103, 1.652), (.031, .0075, .029), rotm(6, -4, 26)), np.maximum(np.abs(ell(p, (0, .018, 1.672), (.0945, .1135, .30))) - .0035, np.abs((p - np.array((.040, -.10, 1.658))) @ np.array((-.36, .10, .93))) - .0065)), (-.12, -.13, 1.58), (.12, .15, 1.76), .0022, tuple(np.array(CUIR) * .5), "cuir", ["tete"])
V, F = tube([(-.1035, .006 + .0135 * math.sin(a), 1.598 - .0135 + .0135 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 29)[:-1]], .0030, 8, True); ajouter("alt_anneau", V, F, OR, "metal", ["tete"])
def f_lap(p0): # larges revers retournes
    p = mir(p0); z = p0[..., 2]; o = ouv(p0); l = .030 + .055 * np.clip((z - 1.13) / .10, 0, 1) - .075 * np.clip((z - 1.375) / .03, 0, 1) * (p0[..., 1] < 9); x = p[..., 0] - o; d = np.abs(f_torse(p0, .0300 + .006 * np.sin(x * 40))) - .0052; d = np.maximum(d, np.abs(x - l * .5 + .004) - l * .5); d = np.maximum(d, np.abs(z - 1.285) - .165); return np.maximum(d, p0[..., 1] + .005)
piece("alt_revers", f_lap, (-.24, -.22, 1.09), (.24, .02, 1.47), .0042, lambda V: np.array(DOUBLURE) * (.75 + .5 * val3(V, 26))[:, None], "tissu", CORPS)

PC = [((.06, -.105, 1.16), (.17, -.07, 1.11), .0085), ((.02, -.115, 1.12), (.16, -.085, 1.075), .0095), ((.05, -.112, 1.085), (.15, -.09, 1.06), .0080), ((.165, -.07, 1.36), (.09, -.10, 1.27), .0085), ((.17, -.06, 1.33), (.11, -.095, 1.21), .0075), ((.05, .12, 1.16), (.16, .09, 1.10), .0090), ((.16, .08, 1.36), (.08, .11, 1.25), .0085)]
piece("alt_chemise", lambda p: creuser(f_torse(p, .006), mir(p), PC, lambda q_: f_torse(q_, .006), 'chem') - plis(p, (.25, 0, .97), 44, .0050) * np.exp(-((p[..., 2] - 1.09) / .10) ** 2) - plis(p, (.7, .2, .6), 26, .0026, 3.), (-.27, -.19, .95), (.27, .19, 1.50), .0058, lambda V: np.array(CHEMISE) * (.93 + .13 * val3(V, 9))[:, None], "tissu", CORPS)
def f_gant(p): q = p - le(.215); t = q @ AX; r = np.linalg.norm(q - t[..., None] * AX, axis=-1); return np.maximum(np.abs(r - (.040 + .10 * np.clip(.03 - t, 0, .06))) - .0050, np.abs(t - .005) - .036) - .002
piece("alt_gant", f_gant, (.38, -.12, .90), (.62, .12, 1.16), .0036, lambda V: np.array(CUIR) * 1.2 * (.7 + .6 * val3(V, 40))[:, None], "cuir", ["avant_g", "main_g"], 1, True)
# ------------------------------------------------------------------ details modeles : points de couture, rabats, boutons, rivets, lacets
def reech(P, pas):
    P = np.array(P, float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(2, int(d[-1] / pas)); q = np.linspace(0, d[-1], n); return np.stack([np.interp(q, d, P[:, k]) for k in range(3)], 1)
FIL = (.46, .30, .11)
def couture(nom, f, P, os_, pas=.0105, l=.0036, r=.0016, col=FIL, mat="cuir", sens=0, bourrelet=0., miroir=False, NORM=None):
    """Points de fil en relief, un par un, le long d'un trait ramene sur la surface."""
    if f is None: Q = reech(P, pas); N = np.array(NORM)[None].repeat(len(Q), 0) if NORM is not None else (Q - np.array([0, .02, 0])) * [1, 1, 0]; N = N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9)
    else: Q, N = poser(f, reech(P, pas), hors=r * .35)
    T = np.gradient(Q, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9; W = np.cross(N, T); V = []; F = []
    for q, n_, t_, w_ in zip(Q, N, T, W):
        a = t_ * math.cos(sens) + w_ * math.sin(sens); c = np.cross(n_, a); b = len(V)
        for x, k in ((-1., .35), (-.55, .95), (.55, .95), (1., .35)):
            for j in range(5): an = 2 * math.pi * j / 5; V.append(q + a * l * x + (c * math.cos(an) + n_ * math.sin(an)) * r * k + n_ * r * .5 * (1 - x * x))
        for i in range(3):
            for j in range(5): F.append((b + i * 5 + j, b + i * 5 + (j + 1) % 5, b + (i + 1) * 5 + (j + 1) % 5, b + (i + 1) * 5 + j))
        F += [tuple(b + j for j in range(4, -1, -1)), tuple(b + 15 + j for j in range(5))]
    V = np.array(V); ajouter(nom, V, F, col, mat, os_)
    if miroir: ajouter(nom + "_m", V * [-1, 1, 1], [tuple(x)[::-1] for x in F], col, mat, [o.replace("_g", "_d") if o.endswith("_g") else o for o in os_])
    if bourrelet:
        A, NA = poser(f, reech(P, .012), hors=-.0008); V, F = tube(A, bourrelet, 6); cb = lambda V_: np.array(col) * .0 + np.array(BOURRE) * (.8 + .3 * val3(V_, 30))[:, None]; ajouter(nom, V, F, cb, "tissu", os_)
        if miroir: ajouter(nom + "_m", V * [-1, 1, 1], [tuple(x)[::-1] for x in F], cb, "tissu", [o.replace("_g", "_d") if o.endswith("_g") else o for o in os_])
BOURRE = MANTEAU
def clou(nom, f, P, os_, r=.0065, h=.5, col=OR, mat="metal", n=7):
    Q, N = poser(f, np.array(P, float)); V = []; F = []
    for q, n_ in zip(Q, N):
        X = np.cross(n_, [.3, .2, .9]); X /= np.linalg.norm(X); Y = np.cross(n_, X); b = len(V); pr = ((1.0, -.15), (1.0, .18), (.80, .62), (.42, .92), (0.02, 1.))
        for a_, z_ in pr:
            for j in range(n): an = 2 * math.pi * j / n; V.append(q + (X * math.cos(an) + Y * math.sin(an)) * r * a_ + n_ * r * h * z_)
        for i in range(len(pr) - 1):
            for j in range(n): F.append((b + i * n + j, b + i * n + (j + 1) % n, b + (i + 1) * n + (j + 1) % n, b + (i + 1) * n + j))
    ajouter(nom, np.array(V), F, col, mat, os_)
# basques : double rang de points a l'ourlet, rabats de poche arriere avec boutons
for j_, e_ in ((NZ - 3, .0105), (NZ - 5, .0105)): Pb = G[j_] + (G[j_] - np.array([0, .012, 0])) * [1, 1, 0] / np.linalg.norm((G[j_] - np.array([0, .012, 0])) * [1, 1, 0], axis=1, keepdims=True) * e_; couture("basques", None, Pb, TAILS, pas=.0125, l=.0042, r=.0019)
# chapeau : points au bord des ailes, deux coutures de calotte
BC = VC.reshape(NT, NR, 3); couture("bord_chapeau", None, np.vstack([BC[:, -3], BC[:1, -3]]) + [0, 0, .0062], ["chapeau"], pas=.0115, l=.0042, r=.0019, col=(.30, .20, .10), NORM=(0, 0, 1.))
for a_ in (0., math.pi / 2): couture("calotte", f_crown, [(math.cos(a_) * x, math.sin(a_) * x + .014, 1.86) for x in np.linspace(-.085, .085, 22)], ["chapeau"], col=(.20, .13, .07), r=.0018)
# manteau
for sx_ in (1, -1):
    ZS = np.linspace(1.44, .985, 40); XO = ouv(np.stack([0 * ZS, 0 * ZS, ZS], 1))
    couture("manteau", f_manteau, np.stack([sx_ * (XO + .0165), np.full(40, -.15), ZS], 1), CORPS, bourrelet=0)
    couture("manteau", f_manteau, [(sx_ * (.172 - .22 * (z - 1.34) ** 2 * 4), y, z) for y, z in [(-.06 + .02 * math.sin(q), 1.34 + .10 * math.sin(q)) for q in np.linspace(-1.2, 1.5, 14)]], CORPS, bourrelet=.0042)
    couture("manteau", f_manteau, [(sx_ * (.172 - .22 * (z - 1.34) ** 2 * 4), y, z) for y, z in [(.08, 1.34 + .10 * math.sin(q)) for q in np.linspace(-1.2, 1.4, 14)]], CORPS, bourrelet=.0042)
    couture("manteau", f_manteau, [(sx_ * (.085 + .25 * np.clip(1.28 - z, -.1, .15) ** 2 * 4), .12, z) for z in np.linspace(1.42, .98, 24)], CORPS, bourrelet=.0036)
    # rabat de poche, epais, liseret et bouton
    def f_rab(p, sx_=sx_): x = p[..., 0] * sx_ - .132; z = p[..., 2] - 1.062; ha = .046; bas = -.020 - .010 * np.cos(np.clip(x / ha, -1, 1) * math.pi * .5) ; d = np.maximum(np.abs(f_torse(p, .0300)) - .0072, np.abs(x) - ha); d = np.maximum(d, np.maximum(z - .020, bas - z)); return np.maximum(d, p[..., 1] + .0) - .0015
    piece("manteau", f_rab, (min(0, sx_ * .20), -.20, 1.01), (max(0, sx_ * .20), .01, 1.10), .0030, cmant, "tissu", CORPS)
    couture("manteau", f_rab, [(sx_ * (.132 + x), -.14, 1.062 - .012 - .010 * math.cos(x / .046 * math.pi * .5)) for x in np.linspace(-.037, .037, 14)], CORPS, pas=.0085)
    clou("bouton", f_rab, [(sx_ * .132, -.14, 1.053)], CORPS, r=.0105, h=.7)
    clou("bouton", f_manteau, [(sx_ * .048, .13, 1.045)], CORPS, r=.0115, h=.7)
couture("manteau", f_manteau, [(0, .14, z) for z in np.linspace(1.43, .98, 26)], CORPS, bourrelet=.0044)
# manche et parement
def cercle(f, ce, ax, r, n=40): ax = np.array(ax) / np.linalg.norm(ax); X = np.cross(ax, [0, 1, 0]); X /= np.linalg.norm(X); Y = np.cross(ax, X); return [np.array(ce) + (X * math.cos(q) + Y * math.sin(q)) * r for q in np.linspace(0, 2 * math.pi, n)]
OM = ["clav_g", "bras_g", "avant_g", "torse"]
couture("manche", f_manche, [(.16 + .21 * t, -.06, 1.43 - .23 * t) for t in np.linspace(.05, .95, 24)], OM, bourrelet=.0036, miroir=True)
for a_ in (-.026, .034): couture("revers", f_revers, cercle(f_revers, np.array(J["avant_g"]) + AX * a_, AX, .078), ["avant_g", "bras_g"], miroir=True)
for a_ in (-.016, .022):
    Q = np.array(J["avant_g"]) + AX * a_ + np.array([.05, -.05, .05]); clou("revers", f_revers, [Q], ["avant_g", "bras_g"], r=.0095, h=.7); clou("revers_m", lambda p: f_revers(p * [-1, 1, 1]), [Q * [-1, 1, 1]], ["avant_d", "bras_d"], r=.0095, h=.7)
# col de chemise, poignets
couture("bande_chemise", f_bout, cercle(f_bout, le(.152), AX, .047), ["avant_g"], pas=.0085, l=.0028, r=.0012, col=(.40, .31, .18), miroir=True)
# baudrier : deux rangs de points, rivets, trous
nb_ = np.array([.62, 0, .785]); tb_ = np.array([.785, 0, -.62]); cb_ = np.array([0, 0, 1.225])
for o_ in (-.021, .021): couture("baudrier", f_baud, [cb_ + nb_ * o_ + tb_ * t + np.array([0, -.16, 0]) for t in np.linspace(-.20, .20, 30)], CORPS, pas=.0095, l=.0034, r=.0017, col=(.36, .22, .09)); couture("baudrier", f_baud, [cb_ + nb_ * o_ + tb_ * t + np.array([0, .16, 0]) for t in np.linspace(-.20, .20, 30)], CORPS, pas=.0095, l=.0034, r=.0017, col=(.36, .22, .09))
clou("baudrier", f_baud, [cb_ + tb_ * t + np.array([0, -.16, 0]) for t in (-.16, -.115, .085, .125, .165)], CORPS, r=.0075)
# pantalon : couture de cote, bretelle de genou, pieces rapiecees
OP = ["bassin", "cuisse_g", "tibia_g", "cuisse_d", "tibia_d"]; BOURRE = PANT
for sx_ in (1, -1):
    couture("pantalon", f_pant, [(sx_ * .24, 0, z) for z in np.linspace(.93, .44, 40)], OP, col=(.30, .22, .13), bourrelet=.0048)
    def f_pie(p, sx_=sx_): x = p[..., 0] * sx_ - (.125 if sx_ > 0 else .118); z = p[..., 2] - (.62 if sx_ > 0 else .72); a_ = .18 * sx_; u, v = x * math.cos(a_) - z * math.sin(a_), x * math.sin(a_) + z * math.cos(a_); d = np.maximum(np.abs(f_pant(p) - .003) - .0048, np.maximum(np.abs(u) - .040 - .004 * np.sin(v * 70), np.abs(v) - .048 - .004 * np.sin(u * 80))); return np.maximum(d, p[..., 1] + .01)
    piece("pantalon", f_pie, (min(0, sx_ * .22), -.16, .53), (max(0, sx_ * .22), .01, .80), .0034, lambda V: np.array(PANT) * [1.9, 1.45, 1.1] * (.75 + .5 * val3(V, 26))[:, None], "tissu", OP)
    cx_, cz_ = (.125, .62) if sx_ > 0 else (.118, .72)
    for (ax_, az_, bx_, bz_) in ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1)): couture("pantalon", f_pant, [(sx_ * (cx_ + (ax_ + (bx_ - ax_) * t) * .041), -.11, cz_ + (az_ + (bz_ - az_) * t) * .049) for t in np.linspace(.06, .94, 12)], OP, pas=.0125, l=.0075, r=.0021, col=(.42, .30, .15), sens=1.5708)
# bottes : couture arriere, empeigne, trepointe, bouts
OB = ["tibia_g", "pied_g", "orteil_g"]; BOURRE = CUIR
couture("botte", f_botte, [(.124, .10, z) for z in np.linspace(.37, .09, 26)], OB, col=(.38, .24, .10), bourrelet=.0045, miroir=True)
couture("botte", f_botte, [(.128 + .055 * math.sin(q), -.055 - .035 * math.cos(q * .9), .115 - .035 * abs(math.sin(q))) for q in np.linspace(-1.35, 1.35, 22)], OB, col=(.38, .24, .10), bourrelet=.0040, miroir=True)
couture("botte", f_botte, [(.134 + .075 * math.cos(q), -.035 + .16 * math.sin(q), .030) for q in np.linspace(0, 2 * math.pi, 60)], OB, pas=.0115, l=.0040, r=.0022, col=(.42, .28, .12), miroir=True)
couture("rabat", lambda p: f_rabat(p), cercle(None, (.119, .006, .345), (0, 0, 1), .10), ["tibia_g"], col=(.38, .24, .10), miroir=True) if True else None
# chapeau : points le long du bord, barbe et cheveux par defaut en boucles modelees dans la meme silhouette
boucles("barbe", MB, ["machoire", "barbe1", "barbe2", "tete"], nb=3, ec=.0115, gros=.60, frise=.0045)
boucles("cheveux", MC, ["tete", "queue1", "queue2"], centre=(0, .020), nb=2, ec=.010, gros=.64, frise=.004)
boucles("moustache", [([(.003, -.121, 1.598), (.024, -.126, 1.596), (.052, -.112, 1.583), (.080, -.092, 1.580), (.098, -.080, 1.594), (.102, -.078, 1.612)], [.0085, .0140, .0135, .0090, .0062, .0022]), ([(.006, -.120, 1.594), (.030, -.120, 1.584), (.058, -.104, 1.570)], [.008, .0105, .0040])], ["tete", "coin_g"], nb=3, ec=.0052, gros=.60, n=13, m=8, miroir=True, frise=.0012)
boucles("sourcil", [([(.012, -.112, 1.676), (.034, -.115, 1.690), (.062, -.095, 1.689), (.078, -.074, 1.674)], [.0070, .0105, .0085, .0030]), ([(.020, -.112, 1.690), (.040, -.112, 1.700), (.062, -.094, 1.696)], [.006, .0085, .0030])], ["sourcil_g"], nb=3, ec=.0045, gros=.62, n=10, m=7, miroir=True, frise=.0010)
# ------------------------------------------------------------------ assemblage, creux, poids
# groupe de teinte et numero de visibilite de chaque piece
TG = dict(peau=0, poil=1, manteau=2, doublure=3, ceinture=4, pantalon=5, bottes=6, chapeau=7, orr=8, chemise=9, oeil=10, cuir=11, main=12, bandana=13)
def classer(nom, V, C, mt):
    b = nom[4:] if nom.startswith("alt_") else nom; n = b[:-2] if b.endswith("_m") else b; vis = 0
    gt = {"tete": 0, "paupiere": 0, "paupiere_bas": 0, "langue": 14, "dent": 14, "oeil": 10, "main": 12, "ongle": 14, "manteau": 2, "manche": 2, "col": 2, "revers": 3, "basques": 2, "chemise": 9, "col_chemise": 9, "manche_chemise": 9, "bande_chemise": 9, "pantalon": 5, "botte": 6, "rabat": 6, "sangle": 6, "semelle": 14, "echarpe": 4, "noeud": 4, "ruban": 4, "ruban_chapeau": 4, "baudrier": 11, "tube_cartes": 11, "parchemin": 14, "plume": 14, "bord_chapeau": 7, "calotte": 7, "bandana": 13, "bonnet": 13, "bandeau": 11, "revers_col": 3, "gant": 11, "manche_haut": 9}.get(n, 8 if mt == MT["metal"] else 1 if mt == MT["poil"] else 14)
    if nom == "alt_revers": gt = 3
    vis = {"barbe": 1, "moustache": 2, "cheveux": 3, "sourcil": 4, "bord_chapeau": 5, "galon": 5, "calotte": 5, "ruban_chapeau": 5, "plume": 6, "tube_cartes": 7, "bagues_tube": 7, "parchemin": 7, "baudrier": 8, "boucle": 8, "ruban": 9, "alt_sourcil": 10, "alt_barbe_meches": 11, "alt_moustache_meches": 12, "alt_cheveux_meches": 13, "alt_barbe_courte": 14, "alt_cheveux_haut": 15, "alt_bandana": 16, "alt_bonnet": 17, "alt_bandeau": 18, "alt_anneau": 19, "alt_revers": 20, "alt_gant": 21, "manteau": 22, "manche": 22, "col": 22, "basques": 22, "revers": 22, "galon_basque": 22, "galon_devant": 22, "bouton": 22, "echarpe": 23, "noeud": 23, "alt_manche_haut": 24, "alt_chemise": 24}.get(nom[:-2] if nom.endswith("_m") else nom, 0)
    g = np.full(len(V), gt, float)
    if n in ("basques", "col"): d1 = np.linalg.norm(C / (np.linalg.norm(C, axis=1, keepdims=True) + 1e-6) - np.array(DOUBLURE) / np.linalg.norm(DOUBLURE), axis=1); d2 = np.linalg.norm(C / (np.linalg.norm(C, axis=1, keepdims=True) + 1e-6) - np.array(MANTEAU) / np.linalg.norm(MANTEAU), axis=1); g = np.where(d1 < d2, 3., 2.)
    if n == "oeil": g = np.where((C[:, 1] > C[:, 0] * 2.5) & (C[:, 1] < .5), 10., 14.)
    return g, np.full(len(V), vis, float)
GT = []; GV = []
VV = []; FF = []; CC = []; MM = []; PO = []
RAY = {"bassin": 1.3, "dos": 1.2, "torse": 1.5, "tete": 1.2, "cou": .8}
def poids(V, noms):
    W = np.zeros((len(V), len(noms)))
    for k, n in enumerate(noms):
        _, a, b = OS[n]; ab = b - a; t = np.clip(((V - a) @ ab) / (ab @ ab + 1e-12), 0, 1); d = np.linalg.norm(V - a - t[:, None] * ab, axis=1); W[:, k] = 1 / (d / RAY.get(n, 1.) + .004) ** 5
    W /= W.sum(1, keepdims=True); W[W < .03] = 0; return W / W.sum(1, keepdims=True)
if "--gros" in sys.argv: # proposition : mains, avant-bras, bottes et tete exageres (image seulement)
    COUDE, POIGN = np.array(J["avant_g"], float), np.array(J["main_g"], float); LB = np.linalg.norm(POIGN - COUDE); st_ = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    def gonfler(V, nom=""):
        V = np.array(V, float); sg = np.where(V[:, 0] < 0, -1., 1.); P = V * np.stack([sg, np.ones(len(V)), np.ones(len(V))], 1); q = P - COUDE; t = q @ AX; bras = (P[:, 0] > .27) & (P[:, 2] < 1.30)
        axe = COUDE + t[:, None] * AX; pr = P - axe; f = 1 + .26 * st_(-.04, LB * .75, t); R_ = axe + pr * f[:, None]; m_ = st_(LB * .92, LB * 1.06, t); H = POIGN + (P - POIGN) * 1.30; R_ = R_ * (1 - m_[:, None]) + H * m_[:, None]; P = np.where(bras[:, None], R_, P)
        b = 1 - st_(.30, .46, P[:, 2]); ce = np.stack([np.full(len(P), .123), np.full(len(P), -.010)], 1); P[:, :2] = np.where((np.abs(P[:, 0]) < .30)[:, None], ce + (P[:, :2] - ce) * (1 + .20 * b)[:, None], P[:, :2])
        h = st_(1.50, 1.60, P[:, 2]) * (np.hypot(P[:, 0], P[:, 1]) < .34); P = P + (P - np.array([0, .02, 1.55])) * (.11 * h)[:, None]
        e = np.exp(-((P[:, 2] - 1.36) / .12) ** 2) * (P[:, 2] > 1.10) * (P[:, 0] < .30); P[:, 0] *= 1 + .07 * e; n = np.exp(-((P[:, 2] - 1.02) / .07) ** 2); P[:, :2] *= (1 - .05 * n)[:, None]
        return P * np.stack([sg, np.ones(len(V)), np.ones(len(V))], 1)
    PIECES = [(n_, gonfler(V_, n_), F_, C_, m_, o_) for n_, V_, F_, C_, m_, o_ in PIECES]
    for k_ in list(OS): p_, a_, b_ = OS[k_]; G_ = gonfler(np.array([a_, b_])); OS[k_] = (p_, G_[0], G_[1])
ORDRE = list(OS); IDX = {n: i for i, n in enumerate(ORDRE)}
for nom, V, F, C, mt, noms in PIECES:
    g1_, g2_ = classer(nom, V, C, mt); GT += list(g1_); GV += list(g2_); noms = [n for n in noms if n in OS]; b = len(VV); W = poids(V, noms)
    if nom.startswith("basques") or nom.startswith("galon_basque"): # tout suit le bassin en haut, les os de tissu en bas
        k = np.clip((.965 - V[:, 2]) / .06, 0, 1)[:, None]; bi = noms.index("bassin"); W2 = W.copy(); W2[:, bi] = 0; s_ = W2.sum(1, keepdims=True); W2 = np.where(s_ > 1e-6, W2 / np.maximum(s_, 1e-6), 0); W = W2 * k; W[:, bi] += 1 - W.sum(1)
    if nom in ("barbe", "alt_barbe_meches"): k = np.clip((1.600 - V[:, 2]) / .03, 0, 1) * np.clip((-V[:, 1] + .02) / .04, 0, 1); ti = noms.index("tete"); W *= np.where(np.arange(len(noms)) == ti, 1, k[:, None]); W[:, ti] += 1 - W.sum(1)
    if nom.startswith(("moustache", "alt_moustache")): k = np.clip((np.abs(V[:, 0]) - .018) / .045, 0, 1) ** 1.2; W = np.stack([1 - k, k], 1)
    if nom == "tete":
        W[:] = 0; z = V[:, 2]; c_ = np.clip((1.585 - z) / .07, 0, 1); t_ = np.clip((1.465 - z) / .05, 0, 1); W[:, noms.index("cou")] = c_ * (1 - t_); W[:, noms.index("torse")] = t_; W[:, noms.index("tete")] = 1 - c_; mj = np.where((np.abs(V[:, 0]) < .034) & (V[:, 1] < -.045), np.clip((1.5800 - z) / .0030, 0, 1), np.clip((1.578 - z) / .012, 0, 1)) * np.clip((-V[:, 1] - .01) / .04, 0, 1) * np.clip((z - 1.51) / .02, 0, 1); W *= (1 - mj)[:, None]; W[:, noms.index("machoire")] += mj
        for c_, sg in (("g", 1), ("d", -1)):
            for o_, ce, ra, fo in (("coin_", (.048, -.098, 1.586), (.026, .030, .018), .85), ("joue_", (.050, -.085, 1.618), (.026, .030, .016), .70)): k = np.clip(g_(V, (sg * ce[0], ce[1], ce[2]), ra) * fo, 0, 1); W *= (1 - k)[:, None]; W[:, noms.index(o_ + c_)] += k
    VV += [tuple(p) for p in V]; FF += [tuple(i + b for i in f) for f in F]; CC += [tuple(c) for c in C]; MM += [mt] * len(V); PO += [[(IDX[noms[k]], w) for k, w in enumerate(r) if w > 0] for r in W]
me = bpy.data.meshes.new("perso"); me.from_pydata(VV, [], FF); me.update(); ob = bpy.data.objects.new("perso", me); bpy.context.collection.objects.link(ob); me.materials.append(bpy.data.materials.new("perso"))
for p in me.polygons: p.use_smooth = True
arb = BVHTree.FromPolygons([tuple(v) for v in VV], [f for f in FF if GV[f[0]] < 10 or GV[f[0]] in (22, 23)]); ARB = {v_: BVHTree.FromPolygons(VV, [f for f in FF if GV[f[0]] in ((0, 22, 23, v_) if v_ != 24 else (0, 23, 24))]) for v_ in list(range(10, 22)) + [24]}; dirs = []
for k in range(26): z = (k + .5) / 26; a_ = k * 2.39996; rr = math.sqrt(1 - z * z); dirs.append((rr * math.cos(a_), rr * math.sin(a_), z))
no = [v.normal.copy() for v in me.vertices]; ao = np.ones(len(VV)); vois = [[] for _ in VV]
for e in me.edges: a_, b_ = e.vertices; vois[a_].append(b_); vois[b_].append(a_)
courb = np.zeros(len(VV)); NP = np.array(VV)
for i, (p, N) in enumerate(zip(VV, no)):
    if N.length < .5: continue
    X = N.orthogonal().normalized(); Y = N.cross(X); s_ = 0; o = Vector(p) + N * .0025
    for d in dirs:
        h = ARB.get(int(GV[i]), arb).ray_cast(o, X * d[0] + Y * d[1] + N * d[2], .16)[3]
        if h is not None: s_ += (1 - h / .16) ** .8
    ao[i] = 1 - s_ / 26
    if vois[i]: m_ = NP[vois[i]].mean(0) - NP[i]; l_ = np.linalg.norm(NP[vois[i]] - NP[i], axis=1).mean() + 1e-6; courb[i] = -(m_ @ np.array(N)) / l_
for _ in range(2):
    ao = np.array([.5 * ao[i] + .5 * np.mean(ao[v]) if v else ao[i] for i, v in enumerate(vois)]); courb = np.array([.4 * courb[i] + .6 * np.mean(courb[v]) if v else courb[i] for i, v in enumerate(vois)])
ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); u0 = me.uv_layers.new(name="uv0"); u1 = me.uv_layers.new(name="uv1"); u2 = me.uv_layers.new(name="uv2"); u3 = me.uv_layers.new(name="uv3"); u4 = me.uv_layers.new(name="uv4")
for lp in me.loops:
    i = lp.vertex_index; p = VV[i]; ca.data[lp.index].color = (*CC[i], float(np.clip(.5 + courb[i] * 1.4, 0, 1))); u0.data[lp.index].uv = (p[0], p[2]); u2.data[lp.index].uv = (p[1], no[i][0]); u3.data[lp.index].uv = (no[i][1], no[i][2]); u4.data[lp.index].uv = (GT[i], GV[i]); u1.data[lp.index].uv = (float(ao[i]), MM[i])
arm = bpy.data.armatures.new("squelette"); ao_ = bpy.data.objects.new("squelette", arm); bpy.context.collection.objects.link(ao_); bpy.context.view_layer.objects.active = ao_; bpy.ops.object.mode_set(mode="EDIT")
for n in ORDRE: e = arm.edit_bones.new(n); par, a_, b_ = OS[n]; e.head = a_; e.tail = b_; e.roll = 0; e.parent = arm.edit_bones[par] if par else None; e.use_connect = False
bpy.ops.object.mode_set(mode="OBJECT"); GVS = [ob.vertex_groups.new(name=n) for n in ORDRE]
for i, r in enumerate(PO):
    for k, w in sorted(r, key=lambda q: -q[1])[:4]: GVS[k].add([i], float(w), "REPLACE")
ob.parent = ao_; m = ob.modifiers.new("os", "ARMATURE"); m.object = ao_
print("PERSO", len(VV), sum(len(f) - 2 for f in FF), "os", len(ORDRE), "haut", NP[:, 2].max(), "bas", NP[:, 2].min())
bpy.ops.wm.save_as_mainfile(filepath=SORTIE.replace(".fbx", ".blend"))
bpy.ops.export_scene.fbx(filepath=SORTIE, object_types={"MESH", "ARMATURE"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", add_leaf_bones=False, mesh_smooth_type="OFF", use_tspace=False, colors_type="LINEAR", bake_anim=False)
print("PERSO OK")
