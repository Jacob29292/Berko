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
    n = np.array(n, float); q = (p @ n) * f + 1.3 * np.sin(p[..., 0] * 17 + g) + 1.1 * np.sin(p[..., 2] * 13 + p[..., 1] * 19 + g * 2); return a * (np.abs(np.sin(q)) ** .55 - .6)
def alleger(V, F, r):
    me = bpy.data.meshes.new("t"); me.from_pydata(V.tolist(), [], [tuple(f) for f in F]); o = bpy.data.objects.new("t", me); bpy.context.collection.objects.link(o); m = o.modifiers.new("d", "DECIMATE"); m.ratio = r; e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); q = e.to_mesh(); V2 = np.array([v.co[:] for v in q.vertices]); F2 = [tuple(p.vertices) for p in q.polygons]; e.to_mesh_clear(); bpy.data.objects.remove(o); return V2, F2
def piece(nom, f, lo, hi, v, couleur, mat, os_, lisse=1, miroir=False):
    V, F = mailler(f, lo, hi, v)
    for _ in range(lisse):
        S = np.zeros_like(V); c = np.zeros(len(V))
        for k in range(4): a, b = F[:, k], F[:, (k + 1) % 4]; np.add.at(S, a, V[b]); np.add.at(c, a, 1)
        V = V * .45 + (S / np.maximum(c, 1)[:, None]) * .55
    if len(V) > 2500: V, F = alleger(V, F, {'tete': .55, 'main': .5, 'barbe': .5, 'cheveux': .28, 'chemise': .12, 'manteau': .30, 'pantalon': .26, 'echarpe': .22, 'baudrier': .18}.get(nom, .32))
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
    os("paup_" + c, "tete", np.array((.0365, -.080, 1.650)) * M, np.array((.0365, -.110, 1.650)) * M); os("sourcil_" + c, "tete", np.array((.020, -.104, 1.684)) * M, np.array((.060, -.100, 1.688)) * M)
    os("pan1_" + c, "bassin", np.array((.085, .115, .965)) * M, np.array((.105, .160, .760)) * M); os("pan2_" + c, "pan1_" + c, np.array((.105, .160, .760)) * M, np.array((.120, .195, .545)) * M)
    os("flanc1_" + c, "bassin", np.array((.175, .0, .960)) * M, np.array((.215, -.005, .770)) * M); os("flanc2_" + c, "flanc1_" + c, np.array((.215, -.005, .770)) * M, np.array((.245, -.005, .570)) * M)
TETE = ["tete", "cou"]; CORPS = ["bassin", "dos", "torse", "clav_g", "clav_d", "cou", "cuisse_g", "cuisse_d", "bras_g", "bras_d"]

# ------------------------------------------------------------------ tete
OE = (.0365, -.0805, 1.650)
def f_tete(p0):
    p0 = p0.copy(); p0[..., 0] += .004 * np.sin(p0[..., 2] * 30); p = mir(p0); d = ell(p0, (0, .020, 1.680), (.088, .106, .100)); d = sm(d, ell(p0, (0, -.022, 1.598), (.070, .078, .080)), .045); d = sm(d, ell(p0, (0, -.070, 1.550), (.044, .038, .032)), .03); d = sm(d, ell(p, (.056, -.018, 1.572), (.026, .050, .040)), .022)
    d = sm(d, ell(p, (.051, -.066, 1.622), (.030, .030, .021), rotm(10, -22, 12)), .012); d = sm(d, ell(p, (.032, -.094, 1.680), (.040, .020, .0135), rotm(0, 14, -20)), .009); d = sm(d, ell(p0, (0, -.098, 1.676), (.016, .014, .018)), .012)
    d = sx(d, -ell(p, (.0375, -.108, 1.651), (.0275, .025, .0170), rotm(0, -8, 22)), .008)
    n = chaine(p0, [(0, -.098, 1.680), (.003, -.122, 1.654), (.0, -.134, 1.640), (-.002, -.152, 1.616)], [.0120, .0165, .0150, .0205], .008); n = sm(n, ell(p0, (-.002, -.153, 1.612), (.0235, .0205, .0180)), .008); n = sm(n, ell(p, (.0225, -.128, 1.608), (.0140, .0190, .0135), rotm(0, 0, 18)), .006); n = sx(n, -ell(p, (.0115, -.140, 1.594), (.0070, .0110, .0080)), .003); n = sx(n, -cap(p, (.0275, -.112, 1.622), (.030, -.112, 1.602), .0028), .004); d = sm(d, n, .007)
    d = sx(d, -cap(p, (0, -.114, 1.5800), (.034, -.092, 1.5835), .0056, .0030), .004); d = sm(d, cap(p, (0, -.108, 1.5690), (.024, -.098, 1.5735), .0100, .0055), .006); d = sm(d, cap(p, (0, -.112, 1.588), (.022, -.103, 1.587), .0080, .0045), .005)
    # rides : sillons pinces
    for pts, r in (([(.028, -.120, 1.618), (.046, -.104, 1.600), (.056, -.088, 1.576)], .0030), ([(.0105, -.118, 1.672), (.0085, -.114, 1.704)], .0022), ([(.066, -.074, 1.652), (.084, -.052, 1.660)], .0020), ([(.066, -.074, 1.647), (.085, -.050, 1.645)], .0020), ([(.064, -.076, 1.641), (.081, -.056, 1.630)], .0018), ([(0, -.098, 1.712), (.040, -.087, 1.717), (.070, -.060, 1.710)], .0024), ([(0, -.092, 1.732), (.038, -.083, 1.737), (.066, -.056, 1.728)], .0022), ([(.022, -.106, 1.628), (.040, -.101, 1.622), (.058, -.086, 1.630)], .0024), ([(.026, -.104, 1.618), (.044, -.098, 1.611)], .0020)): d = sx(d, -chaine(p, pts, [r * .5] + [r] * (len(pts) - 2) + [r * .35], .002), .0035)
    d = sm(d, chaine(p, [(.020, -.106, 1.633), (.038, -.104, 1.627), (.056, -.090, 1.634)], [.0045, .0065, .0045], .004), .005) # poches
    e = ell(p, (.098, .016, 1.640), (.0115, .030, .043), rotm(12, 0, 26)); e = sx(e, -ell(p, (.107, .010, 1.645), (.009, .0185, .029), rotm(12, 0, 26)), .004); e = sm(e, cap(p, (.101, -.006, 1.655), (.1015, -.002, 1.628), .0055, .004), .004); e = sm(e, ell(p, (.095, .004, 1.600), (.009, .014, .015)), .008); d = sm(d, e, .008)
    d = sx(d, -cap(p0, (.052, -.092, 1.648), (.062, -.068, 1.598), .0024, .0016), .0025) # balafre
    c = sm(cap(p0, (0, .026, 1.40), (0, .012, 1.575), .066, .058), np.minimum(cap(p, (.030, -.010, 1.44), (.050, .01, 1.56), .016, .014), cap(p0, (0, -.040, 1.46), (0, -.046, 1.50), .012, .010)), .010)
    return sm(d, c, .022)
def rouge(V): return g_(V, (0, -.150, 1.614), (.030, .032, .024)) * .80 + (g_(V, (.052, -.085, 1.612), (.026, .04, .02)) + g_(V, (-.052, -.085, 1.612), (.026, .04, .02))) * .55 + (g_(V, (.1, .015, 1.64), (.02, .03, .035)) + g_(V, (-.1, .015, 1.64), (.02, .03, .035))) * .5
piece("tete", f_tete, (-.13, -.19, 1.39), (.13, .15, 1.80), .0029, teinte(PEAU, (lambda V: np.clip((1.60 - V[:, 2]) / .03, 0, 1) * np.clip((-V[:, 1]) / .06, 0, 1) * .45, (.33, .19, .13)), (lambda V: np.exp(-((np.abs(V[:, 0] - (.052 + .010 * (1.648 - V[:, 2]) / .05)) / .004) ** 2)) * ((V[:, 2] > 1.598) & (V[:, 2] < 1.65) & (V[:, 1] < -.05)) * .7, (.66, .36, .30)), (lambda V: (val3(V, 85) > .66) * ((V[:, 1] < -.03) & (V[:, 2] > 1.59) & (V[:, 2] < 1.70)) * .22, (.36, .13, .06)), (rouge, (.62, .155, .085)), (lambda V: (g_(V, (OE[0], -.1, OE[2] - .012), (.03, .03, .016)) + g_(V, (-OE[0], -.1, OE[2] - .012), (.03, .03, .016))) * .55, (.36, .13, .09)), (lambda V: g_(V, (0, -.104, 1.578), (.030, .02, .013)) * .7, (.42, .10, .07)), (lambda V: (val3(V, 60) > .62) * .10, (.36, .12, .06))), "peau", ["tete", "cou", "machoire", "torse"])
def c_oeil(V):
    s = np.sign(V[:, :1]); q = (V - np.concatenate([s * OE[0], np.full_like(s, OE[1]), np.full_like(s, OE[2])], 1)); q /= np.linalg.norm(q, axis=1, keepdims=True); a = np.degrees(np.arccos(np.clip(-q[:, 1] * .985 - s[:, 0] * q[:, 0] * .05 - q[:, 2] * .0, -1, 1))); c = np.tile([.80, .76, .68], (len(V), 1)); c[a < 36] = (.03, .16, .17); c[a < 30] = (.055, .34, .33); c[a < 15] = (.004, .004, .005); c[np.linalg.norm(q - np.array([.22, -.92, .30]), axis=1) < .13] = (1.6, 1.6, 1.6); return c
def sphere(c, r, n=40):
    V = []; F = []
    for i in range(n + 1):
        for j in range(2 * n): a = math.pi * i / n; b = math.pi * j / n; V.append((c[0] + r * math.sin(a) * math.cos(b), c[1] + r * math.sin(a) * math.sin(b), c[2] + r * math.cos(a)))
    for i in range(n):
        for j in range(2 * n): a = i * 2 * n + j; b = i * 2 * n + (j + 1) % (2 * n); F.append((a, a + 2 * n, b + 2 * n, b))
    return np.array(V), F
for s in (1, -1): V, F = sphere((s * OE[0], OE[1], OE[2]), .0205); ajouter("oeil", V, F, c_oeil, "oeil", ["tete"])
def f_paup(p): q = p - np.array(OE); r = np.linalg.norm(q, axis=-1); return sx(sx(np.abs(r - .0222) - .0018, -(q[..., 2] - .0055 - .10 * q[..., 0]), .002), q[..., 1] - .010, .002)
piece("paupiere", f_paup, (.005, -.115, 1.62), (.07, -.06, 1.68), .0014, tuple(np.array(PEAU) * [.86, .74, .72]), "peau", ["paup_g"], 1, True)
def f_paupb(p): q = p - np.array(OE); r = np.linalg.norm(q, axis=-1); return sx(sx(np.abs(r - .0220) - .0016, q[..., 2] + .0100, .002), q[..., 1] - .008, .002)
piece("paupiere_bas", f_paupb, (.005, -.115, 1.62), (.07, -.06, 1.68), .0014, tuple(np.array(PEAU) * [.84, .66, .64]), "peau", ["tete"], 1, True)
def poil(V): return np.array(ROUX) * (.65 + .75 * val3(V * [60, 60, 14], 1.))[:, None] + np.array([.10, .035, .006]) * np.clip(val3(V * [140, 140, 30], 1., 3) * 2 - 1, 0, 1)[:, None]
SB = [([(.010, -.114, 1.676), (.022, -.128, 1.690), (.030, -.128, 1.704)], [.0070, .0085, .0018]), ([(.018, -.116, 1.680), (.034, -.128, 1.692), (.048, -.122, 1.708)], [.0075, .0095, .0018]), ([(.030, -.114, 1.684), (.050, -.120, 1.694), (.066, -.104, 1.708)], [.0075, .0095, .0018]), ([(.044, -.104, 1.686), (.064, -.100, 1.692), (.084, -.080, 1.700)], [.0070, .0085, .0015]), ([(.054, -.094, 1.684), (.072, -.084, 1.682), (.088, -.066, 1.674)], [.0060, .0065, .0015])]
def union(p, L, k, **q):
    d = None
    for pts, rs in L: e = meche(p, pts, rs, **q); d = e if d is None else sm(d, e, k)
    return d
piece("sourcil", lambda p: union(p, SB, .0018, can=5, prof=.24), (-.0, -.15, 1.65), (.11, -.04, 1.73), .0018, poil, "poil", ["sourcil_g"], 1, True)
# barbe en meches
def meches_barbe():
    L = []
    for k in range(15): # cotes et menton
        a = math.radians(-92 + 184 * k / 14); x = math.sin(a) * .080; y = -.034 - math.cos(a) * .066; z = 1.578 + .030 * abs(math.sin(a)) ** 2; l = .075 + .135 * math.cos(a) ** 2; o = .012 * math.sin(k * 2.3); L.append(([(x, y, z), (x * 1.10, y - .012, z - l * .33), (x * .84 + o, y - .016, z - l * .70), (x * .42 + o * 2, y * .95 - .006, z - l)], [.0205, .0250, .0190, .0020]))
    for k in range(11):
        a = math.radians(-70 + 140 * k / 10); x = math.sin(a) * .066; y = -.040 - math.cos(a) * .080; z = 1.556; l = .07 + .085 * math.cos(a); o = .014 * math.sin(k * 3.1 + 1); L.append(([(x, y, z), (x * 1.06 + o * .4, y - .013, z - l * .4), (x * .80 + o, y - .012, z - l * .75), (x * .55 + o * 1.6, y + .002, z - l)], [.0165, .0200, .0145, .0016]))
    for s in (1, -1):
        for k in range(3): z = 1.64 - k * .022; L.append(([(s * .089, -.012 - k * .006, z + .03), (s * .093, -.018 - k * .010, z), (s * .088, -.030 - k * .012, z - .035)], [.010, .0145, .0120]))
    return L
MB = meches_barbe()
def f_barbe(p):
    d = union(p, MB, .0016, can=6, prof=.26); return sx(d, -ell(p, (0, -.114, 1.5810), (.028, .024, .0130)), .004)
piece("barbe", f_barbe, (-.14, -.17, 1.33), (.14, .04, 1.70), .0029, poil, "poil", ["machoire", "barbe1", "barbe2", "tete"])
MM_ = [([(.002, -.128, 1.600), (.026, -.136, 1.600), (.056, -.122, 1.588), (.086, -.100, 1.588), (.106, -.084, 1.606), (.108, -.082, 1.628)], [.0080, .0135, .0140, .0100, .0062, .0012]), ([(.004, -.128, 1.596), (.030, -.130, 1.588), (.062, -.112, 1.572), (.092, -.092, 1.574), (.104, -.084, 1.588)], [.0075, .0125, .0110, .0070, .0012]), ([(.006, -.126, 1.592), (.028, -.124, 1.578), (.054, -.108, 1.558), (.064, -.102, 1.540)], [.0070, .0105, .0080, .0012])]
def f_mous(p): return union(p, MM_, .0016, can=5, prof=.24)
piece("moustache", f_mous, (-.006, -.17, 1.52), (.13, -.06, 1.65), .0019, poil, "poil", ["tete", "machoire"], 1, True)
def meches_cheveux():
    R_ = []
    for k in range(22):
        a = math.radians(-128 + 256 * k / 21); x = math.sin(a) * .090; y = .020 + math.cos(a) * .106; l = .155 + .03 * math.sin(k * 2.7); o = .010 * math.sin(k * 3.3)
        R_.append(([(x * .90, y * .92, 1.765), (x * 1.07, y * 1.05, 1.715), (x * 1.10 + o, y * 1.06, 1.660), (x * 1.02 + o * 1.5, y * 1.03, 1.765 - l), (x * .90 + o * 2.2, y * 1.02, 1.735 - l)], [.018, .0215, .0215, .0150, .0015]))
    for k in range(6): o = (k - 2.5) * .012; R_.append(([(o, .100, 1.61), (o * 1.7, .134, 1.555), (o * 1.9, .140, 1.485), (o * 1.2, .128, 1.42), (o * .8 + .01 * math.sin(k), .122, 1.365 + .012 * (k % 3))], [.013, .0165, .0165, .0120, .0012]))
    return R_
MC = meches_cheveux()
def f_chev(p):
    return sx(union(p, MC, .0016, can=5, prof=.24), p[..., 2] - 1.728, .004)
piece("cheveux", f_chev, (-.14, -.10, 1.34), (.14, .18, 1.80), .0032, poil, "poil", ["tete", "queue1", "queue2"])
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
piece("chemise", lambda p: f_torse(p, .002) + .0035 * np.sin(p[..., 2] * 110 + np.sin(p[..., 0] * 26) * 2.2 + p[..., 0] * 30) * np.exp(-((p[..., 2] - 1.13) / .10) ** 2), (-.26, -.18, .86), (.26, .18, 1.50), .0062, lambda V: np.array(CHEMISE) * (.82 + .3 * val3(V, 30))[:, None], "tissu", CORPS)
piece("col_chemise", lambda p: sm(np.maximum(np.abs(ell(p, (0, .022, 1.462), (.078, .076, .05))) - .006, np.abs(p[..., 2] - 1.468) - .018), boite(mir(p), (.040, -.088, 1.432), (.060, .012, .052), .005, rotm(-28, 24, 18)), .010), (-.13, -.16, 1.34), (.13, .13, 1.52), .0040, lambda V: np.array(CHEMISE) * (.9 + .25 * val3(V, 40))[:, None], "tissu", ["torse", "cou"])
# gilet ouvre, manteau
def ouv(p, z0=1.46, z1=.96): # demi-ouverture devant
    t = np.clip((p[..., 2] - z1) / (z0 - z1), 0, 1); return .050 + .030 * np.sin(math.pi * t) + .030 * t
def f_manteau(p0):
    p = mir(p0); d = np.abs(f_torse(p0, .0165)) - .0058; d = np.maximum(d, .955 - p0[..., 2]); d = np.maximum(d, p0[..., 2] - 1.475 - .02 * (p0[..., 1] > 0)); d = sx(d, -np.where(p0[..., 1] < .0, np.abs(p0[..., 0]) - ouv(p0), 1.), .006); d = sx(d, cap(p0, (0, .012, 1.40), (0, .0, 1.60), .074, .095) * -1, .006) if False else d
    d = np.maximum(d, -cap(p, (.178, .016, 1.412), (.40, .04, 1.16), .058, .050)) if False else d
    k = np.exp(-((p0[..., 2] - 1.10) / .10) ** 2) + .6 * np.exp(-((p[..., 0] - .155) / .05) ** 2 - ((p0[..., 2] - 1.33) / .08) ** 2); return d - plis(p, (.25, 0, .97), 46, .0050) * k - plis(p, (.8, 0, .6), 30, .0030, 2.) * (1 - k * .5)
def cmant(V):
    c = np.array(MANTEAU) * (.72 + .55 * val3(V, 22))[:, None]; return c
piece("manteau", f_manteau, (-.28, -.20, .93), (.28, .20, 1.52), .0056, cmant, "tissu", CORPS)
def f_manche(p): d = chaine(p, [(.150, .016, 1.420), (.215, .020, 1.378), (.300, .030, 1.280), (.378, .036, 1.190)], [.066, .070, .062, .060], .03); d = sm(d, cap(p, (.368, .036, 1.202), (.372, .036, 1.196), .064), .02); return d - plis(p, (.70, 0, -.71), 62, .0068) * np.exp(-((p[..., 0] - .33) / .075) ** 2) - plis(p, (.5, .5, -.71), 40, .0034, 3.)
piece("manche", f_manche, (.08, -.07, 1.10), (.46, .13, 1.52), .0056, cmant, "tissu", ["clav_g", "bras_g", "avant_g", "torse"], 1, True)
AX = np.array(J["main_g"]) - np.array(J["avant_g"]); AX /= np.linalg.norm(AX)
def le(a): return np.array(J["avant_g"]) + AX * a
def f_revers(p): q = p - np.array(J["avant_g"]); t = q @ AX; r = np.linalg.norm(q - t[..., None] * AX, axis=-1); return np.maximum(np.abs(r - (.067 + .10 * np.clip(-t + .03, -.03, .06) * .35)) - .0075, np.abs(t - .004) - .038) - .003
piece("revers", f_revers, (.27, -.07, 1.09), (.47, .14, 1.30), .0046, lambda V: np.array(DOUBLURE) * (.75 + .5 * val3(V, 30))[:, None], "tissu", ["avant_g", "bras_g"], 1, True)
piece("manche_chemise", lambda p: chaine(p, [le(-.02), le(.05), le(.110), le(.150)], [.048, .058, .062, .046], .03) - plis(p, AX, 70, .0062, 1.), (.30, -.10, .98), (.56, .14, 1.28), .0050, lambda V: np.array(CHEMISE) * (.84 + .3 * val3(V, 36))[:, None], "tissu", ["avant_g"], 1, True)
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
        e = sm(e, ell(p, q[3] - (q[3] - q[2]) / np.linalg.norm(q[3] - q[2]) * r * .4, (r * .92,) * 3), .003); d = sm(d, ell(p, q[0] + LH * .0075, (r * 1.22, r * 1.15, r * 1.1)), .006)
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
            u = i / (nt - 1); d_ = 58 + 62 * t ** .8; a = math.radians(d_ + (360 - 2 * d_) * u); a += math.copysign(.20 * t ** 1.2 * max(0, 1 - abs(u - .5) * 3.2), u - .5); z = .985 - .47 * t * (1 - .10 * math.cos(a) * 0); rx = .156 + .038 * t ** 1.15; ry = .124 + .062 * t ** 1.1; pl = (.016 * math.sin(a * 9 + 1.3) + .010 * math.sin(a * 17)) * t ** 1.1; x = math.sin(a) * (rx + pl); y = .012 - math.cos(a) * (ry + pl); fe = abs(u - .5) * (nt - 1); y += .012 * t * math.exp(-(fe / 5) ** 2)
            z += (-.026 * max(0, math.sin(a * 5.3 + 2)) ** 3 + .020 * max(0, math.sin(a * 11.7 + .5)) ** 5 + .010 * math.sin(a * 31)) * t ** 6; V.append((x, y, z))
    for j in range(nz - 1):
        for i in range(nt - 1):
            if i == (nt - 1) // 2 and j > 1: continue
            a = j * nt + i; F.append((a, a + nt, a + nt + 1, a + 1))
    return np.array(V), F, nt, nz
VB, FB, NB, NZ = basque(); V, F = epaissir(VB, FB, .011); m = len(VB)
def cbas(V): c = cmant(V); c[m:] = np.array(DOUBLURE) * (.6 + .5 * val3(V[m:], 24))[:, None]; b = np.clip((.60 - V[:, 2]) / .06, 0, 1)[:, None] * .55; return c * (1 - b) + np.array((.10, .075, .05)) * b
TAILS = ["bassin"] + [n + k for n in ("pan1_", "pan2_", "flanc1_", "flanc2_") for k in "gd"]
N0 = np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]]); dehors = N0 @ (V[F[0][0]] * [1, 1, 0]) > 0
if not dehors:
    _c = cbas
    def cbas(V, _c=_c): c = cmant(V); c[:m] = np.array(DOUBLURE) * (.6 + .5 * val3(V[:m], 24))[:, None]; b = np.clip((.60 - V[:, 2]) / .06, 0, 1)[:, None] * .55; return c * (1 - b) + np.array((.10, .075, .05)) * b
ajouter("basques", V, F, cbas, "tissu", TAILS)
G = VB.reshape(NZ, NB, 3)
for i in (0, NB - 1): V, F = tube(G[:, i], .0078, 8); ajouter("galon_basque", V, F, OR, "metal", TAILS)
# galons du devant, boutons, col releve, epaulettes
for s in (1, -1):
    P = []
    for z in np.linspace(1.455, .975, 34):
        x = float(ouv(np.array([[0, 0, z]]))[0]) + .004; ys = np.linspace(-.22, .02, 240); d = f_torse(np.stack([np.full(240, x), ys, np.full(240, z)], 1), .0165); P.append((s * x, ys[np.argmax(d < 0)] - .003, z))
    V, F = tube(P, .0078, 8); ajouter("galon_devant", V, F, OR, "metal", CORPS)
    for k in range(6):
        z = 1.385 - k * .072; x = float(ouv(np.array([[0, 0, z]]))[0]) + .034; ys = np.linspace(-.22, .02, 240); y = ys[np.argmax(f_torse(np.stack([np.full(240, x), ys, np.full(240, z)], 1), .0165) < 0)]; V, F = sphere((0, 0, 0), .0125, 8); V = V * [1, .5, 1] + [s * x, y - .006, z]; ajouter("bouton", V, F, OR, "metal", CORPS)
def f_lap(p0): # larges revers retournes
    p = mir(p0); z = p0[..., 2]; o = ouv(p0); l = .030 + .055 * np.clip((z - 1.13) / .10, 0, 1) - .075 * np.clip((z - 1.375) / .03, 0, 1) * (p0[..., 1] < 9); x = p[..., 0] - o; d = np.abs(f_torse(p0, .0300 + .006 * np.sin(x * 40))) - .0052; d = np.maximum(d, np.abs(x - l * .5 + .004) - l * .5); d = np.maximum(d, np.abs(z - 1.285) - .165); return np.maximum(d, p0[..., 1] + .005)
piece("revers_col", f_lap, (-.24, -.22, 1.09), (.24, .02, 1.47), .0042, lambda V: np.array(DOUBLURE) * (.75 + .5 * val3(V, 26))[:, None], "tissu", CORPS)
def f_col(p): q = p - np.array([0, .034, 1.474]); a = np.arctan2(q[..., 0], -q[..., 1]); r = np.sqrt(q[..., 0] ** 2 + q[..., 1] ** 2); z = q[..., 2]; rc = .086 + .02 * (1 + np.cos(a)) * .3 + .95 * np.clip(.030 - np.abs(z - .030), -.06, .03) * -1 + .030; rc = .092 + 1.6 * (z - .012) ** 2 * 10 * .6 + .008 * np.sin(a * 3); d = np.maximum(np.abs(r - rc) - .0080, np.abs(z - .010) - .046 - .008 * np.cos(a * 2)); return sx(d, (.95 - np.abs(a)) * .09, .005)
piece("col", f_col, (-.18, -.16, 1.41), (.18, .20, 1.55), .0042, lambda V: np.where((np.hypot(V[:, 0], V[:, 1] - .034) < .094)[:, None], np.array(MANTEAU) * .8, np.array(DOUBLURE)) * (.75 + .5 * val3(V, 26))[:, None], "tissu", ["torse", "cou"])
def f_couture(p): q = p - np.array((.172, .016, 1.412)); n = np.array((.80, 0, -.60)); t = q @ n; r = np.linalg.norm(q - t[..., None] * n, axis=-1); return np.maximum(np.abs(r - .079) - .0060, np.abs(t - .004) - .0065) - .002
piece("couture_epaule", f_couture, (.06, -.09, 1.30), (.29, .12, 1.52), .0040, tuple(np.array(MANTEAU) * 1.5), "tissu", ["clav_g", "bras_g", "torse"], 1, True)
# echarpe de taille, baudrier, boucle, tube a cartes
def f_ech(p): z = p[..., 2] - 1.020 - .012 * np.sin(p[..., 0] * 9); d = np.maximum(f_torse(p, .031 + .004 * np.sin(z * 190 + p[..., 0] * 18)), np.abs(z) - .046); return np.maximum(d, -f_torse(p, .006))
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
def f_pant(p0):
    p = mir(p0); d = chaine(p, [(.085, .010, .930), (.108, .002, .760), (.116, -.006, .620), (.118, -.010, .500), (.119, .0, .420)], [.102, .098, .090, .086, .066], .05); d = sm(d, ell(p0, (0, .012, .950), (.146, .115, .085)), .05); d = sx(d, -(p[..., 0] - .006), .02) if False else d
    d = sm(d, boite(p0, (.112, -.092, .560), (.085, .03, .085), .008, rotm(-8, 0, 12)), .004); return d - plis(p, (.15, .2, .97), 58, .0085) * np.exp(-((p[..., 2] - .47) / .085) ** 2) - plis(p, (.5, .3, .8), 40, .0052, 2.) * np.exp(-((p[..., 2] - .86) / .07) ** 2) - plis(p, (.4, .4, .8), 22, .0030, 5.)
piece("pantalon", f_pant, (-.25, -.16, .38), (.25, .16, 1.04), .0062, lambda V: np.array(PANT) * (.70 + .6 * val3(V, 24))[:, None] + (np.abs(np.sin(V[:, 0] * 120)) > .86)[:, None] * np.array((.06, .045, .035)), "tissu", ["bassin", "cuisse_g", "tibia_g", "cuisse_d", "tibia_d"])
s_ = PIECES[-1]; C_ = np.array(s_[3], copy=True); V_ = s_[1]; k_ = (np.abs(V_[:, 0] - .112) < .042) & (np.abs(V_[:, 2] - .56) < .044) & (V_[:, 1] < -.06); C_[k_] = np.array((.17, .085, .04)); b_ = np.clip((.50 - V_[:, 2]) / .14, 0, 1)[:, None] * .55; PIECES[-1] = s_[:3] + (C_ * (1 - b_) + np.array((.085, .062, .042)) * b_,) + s_[4:]
def f_botte(p):
    d = chaine(p, [(.119, .006, .400), (.121, .014, .280), (.125, .026, .150), (.126, .030, .100)], [.074, .066, .058, .060], .04); d = sm(d, ell(p, (.130, -.015, .062), (.056, .105, .052)), .045); d = sm(d, ell(p, (.140, -.115, .050), (.062, .078, .046)), .040); d = sm(d, ell(p, (.126, .062, .050), (.046, .044, .050)), .03); d = sx(d, -(p[..., 2] - .012), .006)
    return d - plis(p, (.1, .35, .93), 60, .0075) * np.exp(-((p[..., 2] - .185) / .055) ** 2) - plis(p, (.1, .6, .8), 70, .0040, 2.) * np.exp(-((p[..., 1] + .075) / .03) ** 2) * (p[..., 2] < .12)
piece("botte", f_botte, (.03, -.22, -.01), (.23, .13, .44), .0052, lambda V: np.array(CUIR) * (.65 + .7 * val3(V, 26))[:, None] + np.clip((.07 - V[:, 2]) / .05, 0, 1)[:, None] * np.array((.05, .035, .02)), "cuir", ["tibia_g", "pied_g", "orteil_g"], 1, True)
def f_semelle(p): q = p.copy(); q[..., 2] = .06; d2 = sm(sm(ell(q, (.130, -.015, .062), (.058, .107, .06)), ell(q, (.140, -.115, .055), (.066, .082, .05)), .04), ell(q, (.126, .062, .055), (.050, .048, .05)), .03); return np.maximum(d2 - .003, np.abs(p[..., 2] - .011) - .011 - .016 * np.exp(-((p[..., 1] - .075) / .03) ** 2) * 0) - .002
piece("semelle", f_semelle, (.03, -.23, -.02), (.24, .14, .05), .0048, (.035, .022, .015), "cuir", ["pied_g", "orteil_g"], 1, True)
def f_rabat(p): z = p[..., 2]; r = np.hypot(p[..., 0] - .119, (p[..., 1] - .004) * 1.03); rc = .083 + .20 * np.clip(.445 - z, 0, .12) + .004 * np.sin(np.arctan2(p[..., 1], p[..., 0] - .119) * 5); return np.maximum(np.abs(r - rc) - .0075, np.abs(z - .405 - .012 * np.sin(np.arctan2(p[..., 1], p[..., 0] - .119))) - .046) - .003
piece("rabat", f_rabat, (-.01, -.13, .33), (.25, .14, .48), .0050, lambda V: np.array(CUIR) * 1.7 * (.7 + .6 * val3(V, 26))[:, None], "cuir", ["tibia_g"], 1, True)
piece("sangle", lambda p: np.maximum(np.abs(chaine(p, [(.125, .026, .150), (.130, -.05, .085)], [.063, .062], .02)) - .006, np.abs((p - np.array((.128, -.006, .118))) @ np.array([0, .46, .888])) - .014), (.04, -.12, .04), (.22, .11, .20), .0040, lambda V: np.array(CUIR) * .6, "cuir", ["pied_g"], 1, True)
piece("boucle_botte", lambda p: np.maximum(boite(p, (.196, -.010, .120), (.018, .050, .046), .006), -boite(p, (.200, -.010, .120), (.05, .026, .022), .004)), (.16, -.05, .08), (.22, .03, .16), .0030, OR, "metal", ["pied_g"], 1, True)

# ------------------------------------------------------------------ caricature : tete et mains plus fortes, epaules larges et voutees, ventre, mollets fins, grosses bottes
RH = np.array(Matrix.Rotation(math.radians(-7), 3, "X") @ Matrix.Rotation(math.radians(6), 3, "Y"))
def lis(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def warp(V):
    V = np.array(V, float); x, y, z = V[:, 0].copy(), V[:, 1].copy(), V[:, 2].copy(); ax = np.abs(x)
    bras = lis(.17, .24, ax) * lis(.86, 1.0, z + (ax - .2) * 1.1); jambe = 1 - lis(.86, 1.0, z)
    k = lis(1.15, 1.38, z) * (1 - lis(1.44, 1.50, z)); x = x * (1 + .13 * k * (1 - bras)) + np.sign(x) * .024 * bras; y = y + (y * .10) * k * (1 - bras) # carrure
    v = np.exp(-((z - 1.07) / .10) ** 2) * (1 - bras) * lis(-.02, -.10, y) if False else np.exp(-((z - 1.08) / .10) ** 2) * (1 - bras) * np.clip(-y / .10, 0, 1.3); y = y - .030 * v; x = x * (1 + .05 * np.exp(-((z - 1.08) / .09) ** 2) * (1 - bras))
    m = np.exp(-((z - .27) / .13) ** 2) * jambe; cx = np.sign(x) * .120; x = cx + (x - cx) * (1 - .10 * m); y = .010 + (y - .010) * (1 - .10 * m)
    b = (1 - lis(.10, .20, z)) * jambe; cx = np.sign(x) * .130; x = cx + (x - cx) * (1 + .20 * b); y = -.01 + (y + .01) * (1 + .17 * b); z = np.where(z < .22, z * (1 + .14 * (1 - lis(.06, .22, z))), z)
    t = lis(1.45, 1.53, z) * (1 - bras); c = np.array((0, .010, 1.470)); e = .13 * t; x = c[0] + (x - c[0]) * (1 + e); y = c[1] + (y - c[1]) * (1 + e * .9); z = c[2] + (z - c[2]) * (1 + e * .85)
    h = lis(1.18, 1.52, z); y = y - .052 * h * (1 - .45 * bras); z = z - .026 * lis(1.40, 1.55, z) # voute
    P = np.stack([x, y, z], 1)
    for s in (1, -1): # mains
        w0 = np.array(J["main_g"]) * [s, 1, 1] + [s * .024, 0, 0]; d = DH * [s, 1, 1]; q = P - w0; u = q @ d; r = np.linalg.norm(q - u[:, None] * d, axis=1); k = lis(-.05, .015, u) * (r < .16) * (P[:, 2] < 1.06) * (P[:, 0] * s > .40); P = P + q * (.17 * k)[:, None]
    return P
PIECES = [(n, warp((V - np.array((0, .012, 1.72))) @ RH.T * 1.07 + np.array((0, .008, 1.722))) if "chapeau" in o else warp(V), F, C, m, o) for n, V, F, C, m, o in PIECES]
for k_ in OS: par_, a_, b_ = OS[k_]; OS[k_] = (par_, warp(a_[None])[0], warp(b_[None])[0])
# ------------------------------------------------------------------ assemblage, creux, poids
VV = []; FF = []; CC = []; MM = []; PO = []
RAY = {"bassin": 1.3, "dos": 1.2, "torse": 1.5, "tete": 1.2, "cou": .8}
def poids(V, noms):
    W = np.zeros((len(V), len(noms)))
    for k, n in enumerate(noms):
        _, a, b = OS[n]; ab = b - a; t = np.clip(((V - a) @ ab) / (ab @ ab + 1e-12), 0, 1); d = np.linalg.norm(V - a - t[:, None] * ab, axis=1); W[:, k] = 1 / (d / RAY.get(n, 1.) + .004) ** 5
    W /= W.sum(1, keepdims=True); W[W < .03] = 0; return W / W.sum(1, keepdims=True)
ORDRE = list(OS); IDX = {n: i for i, n in enumerate(ORDRE)}
for nom, V, F, C, mt, noms in PIECES:
    noms = [n for n in noms if n in OS]; b = len(VV); W = poids(V, noms)
    if nom.startswith("basques") or nom.startswith("galon_basque"): # tout suit le bassin en haut, les os de tissu en bas
        k = np.clip((.965 - V[:, 2]) / .06, 0, 1)[:, None]; bi = noms.index("bassin"); W2 = W.copy(); W2[:, bi] = 0; s_ = W2.sum(1, keepdims=True); W2 = np.where(s_ > 1e-6, W2 / np.maximum(s_, 1e-6), 0); W = W2 * k; W[:, bi] += 1 - W.sum(1)
    if nom == "barbe": k = np.clip((1.590 - V[:, 2]) / .03, 0, 1) * np.clip((-V[:, 1] - .03) / .04, 0, 1); ti = noms.index("tete"); W *= np.where(np.arange(len(noms)) == ti, 1, k[:, None]); W[:, ti] += 1 - W.sum(1)
    if nom == "couture_epaule" or nom == "couture_epaule_m": pass
    if nom == "tete":
        W[:] = 0; z = V[:, 2]; c_ = np.clip((1.585 - z) / .07, 0, 1); t_ = np.clip((1.445 - z) / .05, 0, 1); W[:, noms.index("cou")] = c_ * (1 - t_); W[:, noms.index("torse")] = t_; W[:, noms.index("tete")] = 1 - c_; mj = np.clip((1.566 - z) / .012, 0, 1) * np.clip((-V[:, 1] - .06) / .04, 0, 1) * np.clip((z - 1.51) / .02, 0, 1); W *= (1 - mj)[:, None]; W[:, noms.index("machoire")] += mj
    VV += [tuple(p) for p in V]; FF += [tuple(i + b for i in f) for f in F]; CC += [tuple(c) for c in C]; MM += [mt] * len(V); PO += [[(IDX[noms[k]], w) for k, w in enumerate(r) if w > 0] for r in W]
me = bpy.data.meshes.new("perso"); me.from_pydata(VV, [], FF); me.update(); ob = bpy.data.objects.new("perso", me); bpy.context.collection.objects.link(ob); me.materials.append(bpy.data.materials.new("perso"))
for p in me.polygons: p.use_smooth = True
arb = BVHTree.FromPolygons(VV, FF); dirs = []
for k in range(26): z = (k + .5) / 26; a_ = k * 2.39996; rr = math.sqrt(1 - z * z); dirs.append((rr * math.cos(a_), rr * math.sin(a_), z))
no = [v.normal.copy() for v in me.vertices]; ao = np.ones(len(VV)); vois = [[] for _ in VV]
for e in me.edges: a_, b_ = e.vertices; vois[a_].append(b_); vois[b_].append(a_)
courb = np.zeros(len(VV)); NP = np.array(VV)
for i, (p, N) in enumerate(zip(VV, no)):
    if N.length < .5: continue
    X = N.orthogonal().normalized(); Y = N.cross(X); s_ = 0; o = Vector(p) + N * .0025
    for d in dirs:
        h = arb.ray_cast(o, X * d[0] + Y * d[1] + N * d[2], .16)[3]
        if h is not None: s_ += (1 - h / .16) ** .8
    ao[i] = 1 - s_ / 26
    if vois[i]: m_ = NP[vois[i]].mean(0) - NP[i]; l_ = np.linalg.norm(NP[vois[i]] - NP[i], axis=1).mean() + 1e-6; courb[i] = -(m_ @ np.array(N)) / l_
for _ in range(2):
    ao = np.array([.5 * ao[i] + .5 * np.mean(ao[v]) if v else ao[i] for i, v in enumerate(vois)]); courb = np.array([.4 * courb[i] + .6 * np.mean(courb[v]) if v else courb[i] for i, v in enumerate(vois)])
ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); u0 = me.uv_layers.new(name="uv0"); u1 = me.uv_layers.new(name="uv1"); u2 = me.uv_layers.new(name="uv2"); u3 = me.uv_layers.new(name="uv3")
for lp in me.loops:
    i = lp.vertex_index; p = VV[i]; ca.data[lp.index].color = (*CC[i], float(np.clip(.5 + courb[i] * 1.4, 0, 1))); u0.data[lp.index].uv = (p[0], p[2]); u2.data[lp.index].uv = (p[1], no[i][0]); u3.data[lp.index].uv = (no[i][1], no[i][2]); u1.data[lp.index].uv = (float(ao[i]), MM[i])
arm = bpy.data.armatures.new("squelette"); ao_ = bpy.data.objects.new("squelette", arm); bpy.context.collection.objects.link(ao_); bpy.context.view_layer.objects.active = ao_; bpy.ops.object.mode_set(mode="EDIT")
for n in ORDRE: e = arm.edit_bones.new(n); par, a_, b_ = OS[n]; e.head = a_; e.tail = b_; e.roll = 0; e.parent = arm.edit_bones[par] if par else None; e.use_connect = False
bpy.ops.object.mode_set(mode="OBJECT"); GV = [ob.vertex_groups.new(name=n) for n in ORDRE]
for i, r in enumerate(PO):
    for k, w in sorted(r, key=lambda q: -q[1])[:4]: GV[k].add([i], float(w), "REPLACE")
ob.parent = ao_; m = ob.modifiers.new("os", "ARMATURE"); m.object = ao_
print("PERSO", len(VV), sum(len(f) - 2 for f in FF), "os", len(ORDRE), "haut", NP[:, 2].max(), "bas", NP[:, 2].min())
bpy.ops.wm.save_as_mainfile(filepath=SORTIE.replace(".fbx", ".blend"))
bpy.ops.export_scene.fbx(filepath=SORTIE, object_types={"MESH", "ARMATURE"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", add_leaf_bones=False, mesh_smooth_type="OFF", use_tspace=False, colors_type="LINEAR", bake_anim=False)
print("PERSO OK")
