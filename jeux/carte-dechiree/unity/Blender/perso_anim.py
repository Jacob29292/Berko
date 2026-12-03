# Animations du cartographe : poses cles exagerees, pieds et mains places par cinematique inverse, retard en chaine (dos, tete),
# et ressorts pour la barbe, la queue de cheveux, le chapeau et les pans du manteau. 30 images par seconde.
import bpy, math, sys
import numpy as np
from mathutils import Vector, Matrix, Quaternion
BLEND, SORTIE = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.open_mainfile(filepath=BLEND)
arm = bpy.data.objects["squelette"]; ob = bpy.data.objects["perso"]; B = arm.data.bones; NOMS = [b.name for b in B]
REST = {b.name: np.array(b.matrix_local) for b in B}; PAR = {b.name: b.parent.name if b.parent else None for b in B}; TET = {b.name: np.array(b.head_local) for b in B}; QUE = {b.name: np.array(b.tail_local) for b in B}
FPS = 30; TAU = 2 * math.pi
def rx(a): return Matrix.Rotation(math.radians(a), 3, "X")
def rot(x=0, y=0, z=0): return np.array(Matrix.Rotation(math.radians(z), 3, "Z") @ Matrix.Rotation(math.radians(y), 3, "Y") @ Matrix.Rotation(math.radians(x), 3, "X"))
def axe(a, v): return np.array(Matrix.Rotation(a, 3, Vector(v)))
def nz(v): v = np.asarray(v, float); return v / (np.linalg.norm(v) + 1e-12)
def arc(a, b): return np.array(Vector(nz(a)).rotation_difference(Vector(nz(b))).to_matrix())
def st(a, b, x): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def cle(t, K):
    """Interpolation douce entre cles [(temps, valeur)] avec acceleration et freinage."""
    if t <= K[0][0]: return np.asarray(K[0][1], float)
    for (a, u), (b, v) in zip(K[:-1], K[1:]):
        if t <= b: s = st(a, b, t); return np.asarray(u, float) * (1 - s) + np.asarray(v, float) * s
    return np.asarray(K[-1][1], float)
def cleo(t, K, o=.14):
    """Comme cle, avec elan avant et depassement apres (poses qui claquent)."""
    if t <= K[0][0]: return np.asarray(K[0][1], float)
    for (a, u), (b, v) in zip(K[:-1], K[1:]):
        if t <= b: x = (t - a) / (b - a); s = x * x * (3 - 2 * x) - o * math.sin(math.pi * x) * math.sin(TAU * x) * 1.25; return np.asarray(u, float) * (1 - s) + np.asarray(v, float) * s
    return np.asarray(K[-1][1], float)
# avant = -Y ; x>0 : gauche du personnage. Rotations du corps dans le repere du monde, appliquees autour de la tete de l'os.
class Pose:
    def __init__(s): s.r = {}; s.bas = np.zeros(3); s.pieds = {}; s.mains = {}; s.doigts = {"g": .25, "d": .25}; s.paup = 0.; s.sourc = 0.; s.genou = {"g": 12, "d": 12}; s.coude = {}
    def add(s, n, x=0, y=0, z=0): s.r[n] = rot(x, y, z) @ s.r.get(n, np.eye(3)); return s
def resoudre(P):
    """Renvoie {os: matrice 4x4 dans l'armature}."""
    M = {}
    def poser(n, R_monde=None):
        p = PAR[n]; base = M[p] @ np.linalg.inv(REST[p]) @ REST[n] if p else REST[n].copy()
        if n == "bassin": base = base.copy(); base[:3, 3] += P.bas
        if R_monde is not None: b = np.eye(4); b[:3, :3] = R_monde @ base[:3, :3]; b[:3, 3] = base[:3, 3]; base = b
        M[n] = base
    for n in NOMS:
        c = n[-1] if n[-2] == "_" else ""
        if n.startswith("cuisse") and c in P.pieds:
            poser(n); hip = M[n][:3, 3].copy(); cib, dirp = P.pieds[c]; kn = "tibia_" + c; pn = "pied_" + c; l1 = np.linalg.norm(TET[kn] - TET[n]); l2 = np.linalg.norm(TET[pn] - TET[kn]); cib = np.array(cib, float); d = cib - hip; L = min(np.linalg.norm(d), (l1 + l2) * .9985); d = nz(d); ca = (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L); a = math.acos(max(-1, min(1, ca))); out = math.radians(P.genou[c]) * (1 if c == "g" else -1); pol = np.array([math.sin(out), -math.cos(out), 0]); pol = M["bassin"][:3, :3] @ np.linalg.inv(REST["bassin"][:3, :3]) @ pol; pol = nz(pol - pol @ d * d); kp = hip + l1 * (d * math.cos(a) + pol * math.sin(a)); fin = hip + d * L
            poser(n, arc(M[n][:3, :3] @ np.linalg.inv(REST[n][:3, :3]) @ (TET[kn] - TET[n]), kp - hip)); poser(kn); poser(kn, arc(M[kn][:3, :3] @ np.linalg.inv(REST[kn][:3, :3]) @ (TET[pn] - TET[kn]), fin - kp)); continue
        if n.startswith("tibia") and c in P.pieds: continue
        if n.startswith("pied") and c in P.pieds: poser(n); R = np.array(P.pieds[c][1]); m = np.eye(4); m[:3, :3] = R @ REST[n][:3, :3]; m[:3, 3] = M[n][:3, 3]; M[n] = m; continue
        if n.startswith("bras") and c in P.mains:
            poser(n); sh = M[n][:3, 3].copy(); cib, Rm = P.mains[c][:2]; kn = "avant_" + c; pn = "main_" + c; l1 = np.linalg.norm(TET[kn] - TET[n]); l2 = np.linalg.norm(TET[pn] - TET[kn]); d = np.array(cib, float) - sh; L = min(np.linalg.norm(d), (l1 + l2) * .995); d = nz(d); a = math.acos(max(-1, min(1, (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L)))); s = 1 if c == "g" else -1; pol = np.array(P.coude.get(c, (s * .75, .45, -.75))); pol = nz(pol - pol @ d * d); kp = sh + l1 * (d * math.cos(a) + pol * math.sin(a)); fin = sh + d * L
            poser(n, arc(M[n][:3, :3] @ np.linalg.inv(REST[n][:3, :3]) @ (TET[kn] - TET[n]), kp - sh)); poser(kn); poser(kn, arc(M[kn][:3, :3] @ np.linalg.inv(REST[kn][:3, :3]) @ (TET[pn] - TET[kn]), fin - kp)); continue
        if n.startswith("avant") and c in P.mains: continue
        if n.startswith("main") and c in P.mains and P.mains[c][1] is not None: # direction des doigts, normale du dos de la main
            poser(n); dd, dn = P.mains[c][1]; s = 1 if c == "g" else -1; R0 = np.stack([DH * [s, 1, 1], PH * [s, 1, 1], LH * [s, 1, 1]], 1); X = nz(dd); Z = nz(np.array(dn) - np.array(dn) @ X * X); Y = np.cross(Z, X) * (1 if np.linalg.det(R0) > 0 else -1); R = np.stack([X, Y, Z], 1) @ np.linalg.inv(R0); m = np.eye(4); m[:3, :3] = R @ REST[n][:3, :3]; m[:3, 3] = M[n][:3, 3]; M[n] = m; continue
        if n[:-3] in ("index", "majeur", "annul", "auric") or n.startswith("pouce"):
            poser(n); k = int(n[-3]); f = P.doigts[c]; s = 1 if c == "g" else -1; hm = M["main_" + c][:3, :3] @ np.linalg.inv(REST["main_" + c][:3, :3]); ax = hm @ (PH * [s, 1, 1]); ph = {"index": -.06, "majeur": 0, "annul": .05, "auric": .10}.get(n[:-3], 0); g = min(1.1, max(-.1, f + ph * (1 if .05 < f < .95 else 0)))
            if n.startswith("pouce"): ang = (18, 26, 30)[k - 1] * g; ax = hm @ (nz(np.cross(DH, PH) * .25 + DH * .95) * [s, 1, 1]); poser(n, axe(math.radians(ang) * s * SIG_P, nz(ax)))
            else: ang = (72, 88, 62)[k - 1] * g; poser(n, axe(math.radians(ang) * s * SIG, nz(ax)))
            continue
        if n.startswith("paup"): poser(n, axe(math.radians(P.paup * 46), M["tete"][:3, :3] @ np.linalg.inv(REST["tete"][:3, :3]) @ np.array([1., 0, 0]))); continue
        if n.startswith("sourcil"): poser(n); M[n] = M[n].copy(); M[n][:3, 3] += M["tete"][:3, :3] @ np.linalg.inv(REST["tete"][:3, :3]) @ np.array([0, 0, P.sourc * .011]); continue
        poser(n, P.r.get(n))
    return M
DH = nz(QUE["main_g"] - TET["main_g"]); LH = np.array([.62, -.10, .52]); LH = nz(LH - LH @ DH * DH); PH = np.cross(DH, LH); PH = PH if PH[1] < 0 else -PH
# signe de la flexion : les doigts plient vers la paume (-LH)
def _test(sig): v = axe(math.radians(40) * sig, PH) @ DH; return v @ LH
SIG = 1 if _test(1) < _test(-1) else -1
_tp = TET["pouce2_g"] - TET["pouce1_g"]; SIG_P = 1 if (axe(.5, nz(np.cross(DH, PH) * .25 + DH * .95)) @ _tp) @ (-LH) > (axe(-.5, nz(np.cross(DH, PH) * .25 + DH * .95)) @ _tp) @ (-LH) else -1
RESSORTS = {"barbe1": (60, 7, .45, .75), "barbe2": (42, 5.5, .8, 1.), "queue1": (50, 6, .5, .8), "queue2": (34, 5, .9, 1.), "chapeau": (1500, 46, .0, .02), "pan1_g": (40, 5.5, .5, .9), "pan2_g": (26, 4.4, 1., 1.), "pan1_d": (40, 5.5, .5, .9), "pan2_d": (26, 4.4, 1., 1.), "flanc1_g": (46, 6, .4, .8), "flanc2_g": (30, 4.6, .9, 1.), "flanc1_d": (46, 6, .4, .8), "flanc2_d": (30, 4.6, .9, 1.)}
def ressorts(F, boucle, vit=None, vent=(0, 0, 0)):
    """Corrige les matrices des os souples ; vit : vitesse d'avance du personnage (le vent relatif souffle vers +Y)."""
    dt = 1 / FPS; n = len(F); etat = {}; sortie = [None] * n; tours = 3 if boucle else 1
    for tour in range(tours):
        for i in range(n):
            M = {k: v.copy() for k, v in F[i].items()}; t = i / FPS
            for b in NOMS:
                p = PAR[b]
                if b not in RESSORTS:
                    if p in RESSORTS: M[b] = M[p] @ np.linalg.inv(REST[p]) @ REST[b]
                    continue
                k, c, g, w = RESSORTS[b]; base = M[p] @ np.linalg.inv(REST[p]) @ REST[b]; te = base[:3, 3]; l = np.linalg.norm(QUE[b] - TET[b]); dr = base[:3, :3] @ np.linalg.inv(REST[b][:3, :3]) @ (QUE[b] - TET[b]); cib = te + dr
                if b not in etat: etat[b] = [cib.copy(), np.zeros(3), te.copy()]
                x, v, _ = etat[b]
                for _ in range(4):
                    h = dt / 4; air = np.array([0, (vit or 0) * 1.0, 0]) + np.array(vent) * (1 + .5 * math.sin(t * 4.1 + hash(b) % 7) + .3 * math.sin(t * 9.3)); a = k * (cib - x) - c * v + np.array([0, 0, -9.8 * g * .35]) + air * w * .75
                    if b.startswith(("pan", "flanc")): # reste hors des jambes
                        a += np.array([0, 0, 0])
                    v = v + a * h; x = x + v * h; d = x - te; x = te + nz(d) * l
                if b.startswith(("pan", "flanc")):
                    for s in ("g", "d"):
                        for o, ray in (("cuisse_" + s, .125), ("tibia_" + s, .110)):
                            A = M[o][:3, 3]; C_ = M[{"cuisse": "tibia", "tibia": "pied"}[o[:-2]] + "_" + s][:3, 3]; ab = C_ - A; tt = max(0, min(1, (x - A) @ ab / (ab @ ab))); q = x - A - ab * tt; dq = np.linalg.norm(q)
                            if dq < ray: x = x + q / (dq + 1e-6) * (ray - dq); x = te + nz(x - te) * l
                etat[b] = [x, v, te]; R = arc(dr, x - te); m = np.eye(4); m[:3, :3] = R @ base[:3, :3]; m[:3, 3] = te; M[b] = m
            sortie[i] = M
    return sortie
ACTIONS = []; DEB = [0]; bpy.context.scene.render.fps = FPS; arm.animation_data_create(); TOUT = bpy.data.actions.new('tout'); arm.animation_data.action = TOUT
def clip(nom, duree, f, boucle=True, vit=None, vent=(0, 0, 0)):
    n = int(round(duree * FPS)); F = [resoudre(f(i / n if boucle else i / max(1, n - 1), i / FPS)) for i in range(n)]; F = ressorts(F, boucle, vit, vent)
    if boucle: F.append(F[0])
    act = TOUT; d0 = DEB[0]; pb = arm.pose.bones; av = {}
    for i, M in enumerate(F):
        for b in NOMS:
            p = PAR[b]; loc = np.linalg.inv(M[p]) @ M[b] if p else M[b]; rl = np.linalg.inv(REST[p]) @ REST[b] if p else REST[b]; bm = Matrix((np.linalg.inv(rl) @ loc).tolist()); q = bm.to_quaternion()
            if b in av and q.dot(av[b]) < 0: q.negate()
            av[b] = q.copy(); pb[b].rotation_mode = "QUATERNION"; pb[b].rotation_quaternion = q; pb[b].keyframe_insert("rotation_quaternion", frame=d0 + i)
            if b in ("bassin", "racine") or b.startswith("sourcil"): pb[b].location = bm.to_translation(); pb[b].keyframe_insert("location", frame=d0 + i)
    ACTIONS.append((nom, d0, d0 + len(F) - 1, int(boucle))); DEB[0] += len(F) + 4; print("CLIP", nom, len(F))
    return F
PG, PD = TET["pied_g"], TET["pied_d"]; I3 = np.eye(3)
def pied(c, x=0, y=0, z=0, tang=0, lac=0):
    b = (PG if c == "g" else PD) + np.array([x, y, z]); s = 1 if c == "g" else -1; R = rot(0, 0, s * lac) @ rot(tang)
    return b, R
def sang(P, plis=.0): # posture de base : lourde, epaules tombees, tete en avant
    P.add("dos", 3); P.add("torse", 6); P.add("cou", 4); P.add("tete", -9); return P
def brasl(P, c, av=0, ec=0, pl=22, t=0): # bras libres : avance, ecart, pli du coude
    s = 1 if c == "g" else -1; P.add("clav_" + c, 0, 0, 0); base = -s * (43 - ec); P.r["bras_" + c] = rot(-av) @ rot(0, -base * -1 if False else 0) @ rot(0, s * (44 - ec), 0); P.r["avant_" + c] = None; P.plib = getattr(P, "plib", {}); P.plib[c] = (av, ec, pl); return P
def bras(P, c, av=0, ec=12, pl=25, tor=0):
    """Bras en rotation : av = vers l'avant (degres), ec = ecart du corps, pl = pli du coude."""
    s = 1 if c == "g" else -1; R = rot(-0) ; R = rot(x=-av) @ rot(y=s * (42 - ec)); P.r["bras_" + c] = R; P.r["avant_" + c] = rot(x=-av) @ rot(x=-pl) @ rot(x=av) if True else I3; P.r["main_" + c] = rot(y=s * 6); return P
# ---------------------------------------------------------------- repos : transfert de poids, respiration, regard
def repos(u, t):
    P = sang(Pose()); a = TAU * u; br = math.sin(a * 2); tr = math.sin(a - .4); P.bas = np.array([.030 * tr, .004, -.026 + .006 * br - .010 * abs(tr)]); P.add("bassin", 0, -3.2 * tr, 3 * tr); P.add("dos", 1.2 * br, 2.6 * tr, -2 * tr); P.add("torse", -2.2 * br, 1.8 * math.sin(a - .9), 0); rg = cle(u, [(0, 0), (.12, 0), (.18, 22), (.36, 20), (.42, -4), (.58, -4), (.64, -30), (.80, -26), (.88, 0), (1, 0)])
    P.add("tete", 1.5 * math.sin(a * 2 - .7) + (3 if abs(rg) > 10 else 0), -2 * tr, float(rg) * .7); P.add("cou", 0, 0, float(rg) * .3); P.pieds["g"] = pied("g", .025, -.015, 0, 0, 14); P.pieds["d"] = pied("d", -.030, .035, 0, 0, 22)
    for c, f in (("g", 0), ("d", .6)): bras(P, c, 4 + 2.5 * math.sin(a * 2 - .8 - f), 15 + 2 * br, 24 + 3 * math.sin(a * 2 - 1.2 - f))
    P.add("clav_g", 0, -2 * br, 0); P.add("clav_d", 0, 2 * br, 0); P.doigts = {"g": .34 + .05 * br, "d": .38 + .05 * math.sin(a * 2 + 1)}; P.paup = max([math.exp(-((u - c) / .010) ** 2) for c in (.15, .39, .41, .61, .84)]); P.sourc = cle(u, [(0, 0), (.15, 0), (.2, .8), (.34, .6), (.42, 0), (.6, 0), (.66, -.5), (.8, -.4), (.9, 0), (1, 0)]) * 1.; return P
# ---------------------------------------------------------------- marche et course : pieds poses sans glisser
def foulee(v, duree, pose, leve, lev_t, larg, bob, penche, roul, bal, plib, vol=0., poing=.45, croise=0.):
    long = v * duree
    def f(u, t):
        P = sang(Pose()); a = TAU * (u + .022 * math.sin(2 * TAU * u + .6))
        for c, ph in (("g", 0.), ("d", .5)):
            w = (u + ph) % 1.; s = 1 if c == "g" else -1
            if w < pose: k = w / pose; y = -long * pose / 2 + long * pose * k; z = 0; tg = -18 * (1 - st(0, .22, k)) * 1 + 34 * st(.62, 1, k); z = .055 * st(.62, 1, k)
            else:
                k = (w - pose) / (1 - pose); y = long * pose / 2 - long * pose * (k * k * (3 - 2 * k) * .55 + k * .45); z = leve * math.sin(math.pi * k ** .8) + .055 * (1 - k) ** 2; tg = 34 * (1 - st(0, .35, k)) + lev_t * math.sin(math.pi * min(1, k * 1.2)) - 18 * st(.6, 1, k)
            P.pieds[c] = (np.array([(PG if c == "g" else PD)[0] * (1 - larg) , (PG if c == "g" else PD)[1] + y - .01, PG[2] + z]), rot(0, 0, s * 9) @ rot(tg))
            P.r["orteil_" + c] = rot(-30 * max(0, min(1, (tg - 10) / 24)) * (1 if w < pose else 0)); P.genou[c] = 10
        P.bas = np.array([roul[0] * math.sin(a - .35), -.01 * math.sin(2 * a), -bob[0] + bob[1] * math.cos(2 * a + bob[2])]); P.add("bassin", penche * .35, roul[1] * math.sin(a + .2), roul[2] * math.cos(a)); P.add("dos", penche * .35 + 1.5 * math.cos(2 * a), -roul[1] * .55 * math.sin(a), -roul[2] * .7 * math.cos(a - .25)); P.add("torse", penche * .45 + 2.0 * math.cos(2 * a - .5), -roul[1] * .65 * math.sin(a - .3), -roul[2] * 1.1 * math.cos(a - .4)); P.add("cou", -penche * .35 - 1.5 * math.cos(2 * a - .9), 0, roul[2] * .3 * math.cos(a - .5)); P.add("tete", -penche * .55 - 2.4 * math.cos(2 * a - 1.2), roul[1] * .5 * math.sin(a - .6), roul[2] * .6 * math.cos(a - .6))
        for c, s in (("g", 1), ("d", -1)): k = -s * math.cos(a - .18); bras(P, c, bal[0] + bal[1] * k, 14 + croise * k, plib[0] + plib[1] * max(0, -s * math.cos(a - .55)) + plib[2] * -s * math.cos(a - .55)); P.add("clav_" + c, 0, -s * 4 * abs(math.cos(a)), -s * 8 * math.cos(a - .3) * s); P.r["main_" + c] = rot(x=bal[1] * .75 * s * math.sin(a - .45)) @ rot(y=s * 8); P.doigts[c] = poing + .12 * math.sin(a * 2 + (0 if s > 0 else 1.2))
        P.paup = math.exp(-((u - .7) / .05) ** 2) * .0; P.sourc = -.25; return P
    return f
# ---------------------------------------------------------------- saut : anticipation, envol, reception ecrasee
def accroupi(P, k, av=0):
    P.bas = np.array([0, .05 * k, -.26 * k]); P.add("bassin", 20 * k); P.add("dos", 14 * k); P.add("torse", 10 * k); P.add("cou", -12 * k); P.add("tete", -18 * k); return P
def saut(u, t): # boucle en l'air : jambes repliees, bras ouverts, manteau leve
    P = sang(Pose()); a = TAU * u; P.bas = np.array([0, 0, .02]); P.add("torse", -6); P.add("tete", 4 + 2 * math.sin(a)); P.pieds["g"] = pied("g", .02, -.16 + .02 * math.sin(a), .26, 20, 6); P.pieds["d"] = pied("d", -.02, .16, .15 + .02 * math.sin(a + 1), 48, 6)
    for c, s in (("g", 1), ("d", -1)): bras(P, c, 18 + 10 * math.sin(a * 2 + s), 72 + 8 * math.sin(a * 2 + s * .8), 38)
    P.doigts = {"g": .05, "d": .05}; P.sourc = 1.; P.paup = -.15; return P
def reception(u, t):
    P = sang(Pose()); k = float(cle(u, [(0, .25), (.16, 1.), (.34, .80), (.62, .18), (.80, -.10), (1, .06)])); accroupi(P, max(k, 0)); P.bas[2] -= .02 + min(k, 0) * .05; P.pieds["g"] = pied("g", .05, -.04, 0, 0, 18); P.pieds["d"] = pied("d", -.05, .05, 0, 0, 22)
    for c, s in (("g", 1), ("d", -1)): bras(P, c, 10 - 22 * k, 24 + 34 * float(cle(u, [(0, 1), (.2, 1.1), (.5, .4), (1, 0)])), 30 + 20 * k)
    P.doigts = {"g": .15, "d": .15}; P.paup = float(cle(u, [(0, 0), (.15, .9), (.35, .2), (1, 0)])); P.sourc = -k; return P
# ---------------------------------------------------------------- barre : mains sur la roue, le corps engage le virage (3 clips melanges)
def barre(inc):
    def f(u, t):
        P = sang(Pose()); a = TAU * u; br = math.sin(a); e = inc; P.bas = np.array([.05 * e, .0, -.055 - .03 * abs(e) + .005 * br]); P.add("bassin", 4, 5 * e, -6 * e); P.add("dos", 5, 5 * e, -5 * e); P.add("torse", 5 - 1.6 * br, 6 * e, -8 * e); P.add("cou", -4, -5 * e, 6 * e); P.add("tete", -5 + 1.2 * math.sin(a - .8), -8 * e, 10 * e + 3 * math.sin(a * .5 * 2)); P.pieds["g"] = pied("g", .07 + .02 * e, -.10, 0, 0, 20); P.pieds["d"] = pied("d", -.07 + .02 * e, .10, 0, 0, 26); P.genou = {"g": 20, "d": 24}
        ce = np.array([0, -.62, .98])
        for c, s in (("g", 1), ("d", -1)):
            th = math.radians(28 + e * s * 30); rad = np.array([s * math.cos(th), 0, math.sin(th)]); p = ce + rad * .61; tg = np.array([-s * math.sin(th), 0, math.cos(th)]); av_ = nz(np.array([0, -1, 0]) + rad * .10); P.mains[c] = (p - av_ * .085 + np.array([0, 0, -.012]) + rad * .03, (nz(av_ + np.array([0, 0, .12])), nz(rad * .8 + np.array([0, .25, .35])))); P.coude[c] = (s * .85, .25, -.65)
        P.doigts = {"g": .92, "d": .92}; P.paup = .12 + math.exp(-((u - .5) / .02) ** 2) * .9; P.sourc = -.5; return P
    return f
# ---------------------------------------------------------------- cordes : tirer a deux mains, une main apres l'autre
def cordes(u, t):
    P = sang(Pose()); a = TAU * u; tir = math.sin(a); P.bas = np.array([.02 * math.sin(a), .05 + .05 * math.cos(a), -.11 - .05 * abs(math.cos(a))]); P.add("bassin", -4 - 5 * math.cos(a), 0, 8 * math.sin(a)); P.add("dos", -6 - 6 * math.cos(a - .3), 0, 6 * math.sin(a - .3)); P.add("torse", -4 - 8 * math.cos(a - .5), 0, 10 * math.sin(a - .5)); P.add("cou", 6, 0, -6 * math.sin(a - .6)); P.add("tete", 2 + 6 * math.cos(a - .8), 0, -10 * math.sin(a - .7)); P.pieds["g"] = pied("g", .05, -.22, 0, 0, 10); P.pieds["d"] = pied("d", -.06, .20, 0, 0, 34); P.genou = {"g": 12, "d": 26}
    for c, s, ph in (("g", 1, 0.), ("d", -1, math.pi)):
        w = ((a + ph) % TAU) / TAU; k = (st(0, .42, w) if w < .55 else 1 - st(.55, 1, w)) + .05 * math.sin(math.pi * min(1, w / .55)) ** 3; haut = 0 if w < .55 else math.sin(math.pi * (w - .55) / .45); p = np.array([s * .035 + .0, -.60 + .40 * k, 1.42 - .34 * k + .10 * haut]); d = nz(np.array([-s * .25, -.75, .55])); P.mains[c] = (p, (d, nz(np.array([s * .8, -.1, .5])))); P.coude[c] = (s * .9, .5, -.35); P.doigts[c] = .95 if w < .60 else .95 - .6 * math.sin(math.pi * min(1, (w - .6) / .4))
    P.paup = .25; P.sourc = -.9; return P
# ---------------------------------------------------------------- cabestan : pousser de tout son poids
def cabestan(u, t):
    v = .62; f = foulee(v, 1.5, .64, .07, 10, .0, (.15, .014, .6), 34, (.02, 4, 7), (0, 0), (0, 0, 0)); P = f(u, t); P.mains = {}; a = TAU * u
    for c, s in (("g", 1), ("d", -1)): P.mains[c] = (np.array([s * .20, -.64 + .012 * math.sin(a * 2), 1.00]), (nz(np.array([0, -1, .25])), nz(np.array([0, -.3, 1]))) ); P.coude[c] = (s * .9, .1, -.55)
    P.add("tete", -8 + 5 * math.sin(a * 2)); P.doigts = {"g": .8, "d": .8}; P.paup = .35; P.sourc = -1.; return P
# ---------------------------------------------------------------- canon : se pencher, allumer, se proteger, sursaut
def canon(u, t): # attente derriere la piece
    P = sang(Pose()); a = TAU * u; br = math.sin(a); P.bas = np.array([.0, .02, -.20 + .006 * br]); P.add("bassin", 14, 0, -10); P.add("dos", 12, 0, -6); P.add("torse", 10 - br, 0, -6); P.add("cou", -14, 0, 10); P.add("tete", -20 + br, 4, 14); P.pieds["g"] = pied("g", .06, -.24, 0, 0, 10); P.pieds["d"] = pied("d", -.07, .18, 0, 0, 36); P.genou = {"g": 16, "d": 30}; P.mains["g"] = (np.array([.10, -.56, .88]), (nz(np.array([-.2, -1, -.05])), nz(np.array([.25, -.1, 1])))); P.doigts = {"g": .15, "d": .85}; P.mains["d"] = (np.array([-.30, -.30 + .01 * br, 1.02]), (nz(np.array([.2, -.8, .4])), nz(np.array([-.8, -.2, .4])))); P.paup = .3; P.sourc = -.7; return P
def feu(u, t):
    P = canon(0, 0); k = float(cleo(u, [(0, 0), (.09, -.22), (.16, 1.12), (.30, .92), (.62, .05), (.78, -.06), (1, 0)], .05)); P.bas += np.array([0, .10 * k, .07 * k]); P.add("bassin", -16 * k); P.add("dos", -18 * k, 0, 8 * k); P.add("torse", -16 * k, 0, 10 * k); P.add("tete", 16 * k, -10 * k, 24 * k); p = P.mains["d"][0] * (1 - k) + np.array([-.16, .02, 1.56]) * k; P.mains["d"] = (p, (nz(np.array([.25, -.1, 1.]) * k + P.mains["d"][1][0] * (1 - k)), nz(np.array([-1, -.1, .1])))); P.coude["d"] = (-1, .1, -.1 + .4 * k); P.mains["g"] = (P.mains["g"][0] + np.array([.10, .22, .18]) * k, P.mains["g"][1]); P.doigts = {"g": .05, "d": .85 - .8 * k}; P.paup = k * 1.; P.sourc = -k; return P
# ---------------------------------------------------------------- grimper aux echelons
def grimper(u, t):
    P = Pose(); a = TAU * u; P.bas = np.array([.035 * math.sin(a), .02, -.02 + .02 * math.cos(2 * a)]); P.add("bassin", 4, 7 * math.sin(a), 0); P.add("dos", 2, -7 * math.sin(a - .3), 0); P.add("torse", -2, -7 * math.sin(a - .5), 6 * math.sin(a)); P.add("cou", -12); P.add("tete", -22, 6 * math.sin(a), 8 * math.sin(a))
    for c, s, ph in (("g", 1, 0.), ("d", -1, .5)):
        w = (u + ph) % 1; z = .42 * (.5 - w) if w < .62 else .42 * (.5 - .62) + .42 * .62 * st(.62, 1, w) + 0; z = .42 * (.5 - w / .62) if w < .62 else -.21 + .42 * st(.62, 1, w); rec = .06 * math.sin(math.pi * max(0, (w - .62) / .38)); P.mains[c] = (np.array([s * .16, -.36 + rec, 1.60 + z]), (nz(np.array([0, -.75, .65])), nz(np.array([s * .2, .35, .9])))); P.coude[c] = (s * .9, .3, -.7); P.doigts[c] = .95 if w < .62 else .5
        w2 = (u + ph + .5) % 1; z2 = .42 * (.5 - w2 / .62) if w2 < .62 else -.21 + .42 * st(.62, 1, w2); r2 = .08 * math.sin(math.pi * max(0, (w2 - .62) / .38)); P.pieds[c] = (np.array([s * .11, -.16 + r2, .36 + z2]), rot(0, 0, s * 14) @ rot(-6)); P.genou[c] = 34
    P.sourc = -.4; return P
# ---------------------------------------------------------------- nage : brasse verticale
def nage(u, t):
    P = Pose(); a = TAU * u; P.bas = np.array([0, 0, -.02 + .04 * math.sin(a * 2)]); P.add("bassin", 34); P.add("dos", 4); P.add("torse", -4 + 4 * math.sin(a * 2)); P.add("cou", -18); P.add("tete", -30)
    for c, s, ph in (("g", 1, 0), ("d", -1, math.pi)): P.pieds[c] = (np.array([s * .10, .52 + .16 * math.sin(a * 2 + ph), .42 + .10 * math.cos(a * 2 + ph)]), rot(62 + 18 * math.sin(a * 2 + ph))); k = u; P.mains[c] = (np.array([s * (.16 + .36 * st(.25, .6, u) * (1 - st(.7, 1, u))), -.62 + .42 * st(.3, .7, u) * (1 - st(.75, 1, u)), 1.18 - .12 * math.sin(a)]), (nz(np.array([s * .2, -1, .0])), nz(np.array([s * .3, 0, 1])))); P.coude[c] = (s, .2, -.2)
    P.doigts = {"g": .05, "d": .05}; P.sourc = .4; return P
# ---------------------------------------------------------------- salut : geste pour l'equipage
def salut(u, t):
    P = repos(.0, 0); k = float(cle(u, [(0, 0), (.12, -.12), (.26, 1.08), (.34, 1), (.78, 1), (.92, -.05), (1, 0)])); w = math.sin(u * TAU * 3.2) * st(.28, .36, u) * (1 - st(.70, .80, u)); P.r["bras_d"] = None; del P.r["bras_d"]; del P.r["avant_d"]; P.add("bassin", 0, -4 * k, -6 * k); P.add("dos", -2 * k, -5 * k, 0); P.add("torse", -5 * k, -7 * k, -6 * k); P.add("tete", -4 * k, 7 * k, 8 * k); P.bas += np.array([.03 * k, 0, 0]); p0 = np.array([-.40, -.10, .90]); p1 = np.array([-.46 - .10 * w, -.16, 1.82]); kk = max(0, min(1.05, k)); P.mains["d"] = (p0 * (1 - kk) + p1 * kk, (nz(np.array([-.1 - .5 * w, -.05, 1 * kk - .6 * (1 - kk)])), nz(np.array([-.1, 1. * kk, .4 * (1 - kk)])))); P.coude["d"] = (-1, .2, -.4); P.doigts = {"g": .35, "d": .35 - .32 * kk}; P.sourc = k; P.paup = .25 * k; return P
# ---------------------------------------------------------------- elan, arret, gestes au repos : poses cles
def elan(u, t): # anticipation du saut : ecrasement puis detente
    P = sang(Pose()); k = float(cleo(u, [(0, 0), (.45, 1), (.60, .95), (1, -.35)])); accroupi(P, max(k, 0) * .85); P.bas[2] += max(-k, 0) * .10; P.pieds["g"] = pied("g", .03, -.06, max(-k, 0) * .10, max(-k, 0) * 70, 12); P.pieds["d"] = pied("d", -.03, .06, max(-k, 0) * .10, max(-k, 0) * 70, 14)
    for c, s in (("g", 1), ("d", -1)): bras(P, c, -38 * max(k, 0) + 120 * max(-k, 0), 16 + 20 * max(-k, 0), 22 + 18 * max(k, 0))
    P.doigts = {"g": .7, "d": .7}; P.sourc = -k; P.paup = .2 * max(k, 0); return P
def arret(u, t): # freinage : talons plantes, buste en arriere, puis retour
    P = sang(Pose()); k = float(cleo(u, [(0, .55), (.22, 1), (.45, .8), (.75, -.18), (1, 0)])); q = float(cle(u, [(0, 0), (.25, 1), (.7, .4), (1, 0)])); P.bas = np.array([0, .10 * k, -.05 - .10 * max(k, 0)]); P.add("bassin", -12 * k, 0, 10 * k); P.add("dos", -10 * k, 0, 6 * k); P.add("torse", -8 * k + 10 * q, 0, 8 * k); P.add("cou", 8 * k); P.add("tete", 12 * k - 6 * q, 0, -14 * k); P.pieds["g"] = pied("g", .05, -.30 * max(k, 0) - .02, 0, -16 * max(k, 0), 16); P.pieds["d"] = pied("d", -.05, .12 * max(k, 0) + .02, 0, 14 * max(k, 0), 34); P.genou = {"g": 10, "d": 26}
    for c, s in (("g", 1), ("d", -1)): bras(P, c, 34 * k + 6, 16 + 44 * max(k, 0), 26 + 20 * max(k, 0)); P.r["main_" + c] = rot(x=-30 * k)
    P.doigts = {"g": .10 + .2 * (1 - q), "d": .10 + .2 * (1 - q)}; P.sourc = .6 * k; return P
def repos_barbe(u, t): # se lisse la barbe en reflechissant
    P = repos(.0, 0); k = float(cleo(u, [(0, 0), (.14, 1), (.80, 1), (.94, 0), (1, 0)], .10)); v = st(.16, .22, u) * (1 - st(.72, .80, u)); l = (math.sin(TAU * (u * 5.2)) * .5 + .5) * v; P.add("bassin", 0, 3 * k, 5 * k); P.bas += np.array([-.028 * k, 0, -.008 * k]); P.add("dos", 2 * k, 3 * k, 0); P.add("torse", -2 * k, 3 * k, 4 * k); rg = float(cle(u, [(0, 0), (.25, 10), (.5, 14), (.62, -12), (.78, -10), (1, 0)])); P.add("tete", -6 * k + 3 * l, -5 * k, rg); p0 = np.array([-.40, -.10, .90]); p1 = np.array([-.085, -.205, 1.425 - .10 * l]); P.mains["d"] = (p0 * (1 - k) + p1 * k + np.array([-.06, -.16, 0]) * math.sin(math.pi * min(1, max(0, k))) * .8, (nz(np.array([.55 * k + .1, .30 * k - .1, .70 * k - .9 * (1 - k)])), nz(np.array([-.5, -.75 * k - .1, .3])))); P.coude["d"] = (-.7, -.1, -.8); P.mains["g"] = (np.array([.40, -.10, .90]) * (1 - k) + np.array([.235, -.01, 1.015]) * k, (nz(np.array([-.5 * k + .1, .6 * k - .1, -.5])), nz(np.array([.7, .1, .6])))); P.coude["g"] = (1, .25, .0); P.doigts = {"g": .35 + .25 * k, "d": .35 + .20 * k + .12 * l}; P.paup = .22 * k + max(math.exp(-((u - c) / .012) ** 2) for c in (.2, .56, .82)); P.sourc = float(cle(u, [(0, 0), (.3, -.5), (.58, .8), (.8, .5), (1, 0)])); return P
def repos_horizon(u, t): # main en visiere, scrute la mer
    P = repos(.0, 0); k = float(cleo(u, [(0, 0), (.10, -.10), (.22, 1.04), (.28, 1), (.82, 1), (.95, 0), (1, 0)], .10)); kk = max(0, k); rg = float(cle(u, [(0, 0), (.28, -30), (.45, -32), (.60, 26), (.76, 28), (.92, 0), (1, 0)])); P.bas += np.array([.02 * rg / 30, -.03 * kk, .012 * kk]); P.add("bassin", 4 * kk, -3 * rg / 30, rg * .18); P.add("dos", 4 * kk, 0, rg * .16); P.add("torse", 3 * kk, -2 * rg / 30, rg * .20); P.add("cou", 4 * kk, 0, rg * .18); P.add("tete", -4 * kk, 3 * rg / 30, rg * .28); a = math.radians(rg * .85); q = np.array([-.125, -.175, 1.672 + .006 * math.sin(u * 40)]); q = np.array([q[0] * math.cos(a) - q[1] * math.sin(a), q[0] * math.sin(a) + q[1] * math.cos(a), q[2]]) + np.array([0, -.05 * kk, 0]); P.mains["d"] = (np.array([-.40, -.10, .90]) * (1 - kk) + q * kk + np.array([-.10, -.10, 0]) * math.sin(math.pi * min(1, kk)) * .6, (nz(np.array([.85 * kk + .05, -.35, .15 * kk - .9 * (1 - kk)])), nz(np.array([-.25, -.15, .95 * kk + .1])))); P.coude["d"] = (-1, .05, -.25 + .3 * kk); P.mains["g"] = (np.array([.40, -.10, .90]) * (1 - kk) + np.array([.235, -.01, 1.015]) * kk, (nz(np.array([-.5 * kk + .1, .6 * kk - .1, -.5])), nz(np.array([.7, .1, .6])))); P.coude["g"] = (1, .25, 0); P.doigts = {"g": .35 + .25 * kk, "d": .35 - .28 * kk}; P.paup = .38 * kk + max(math.exp(-((u - c) / .012) ** 2) for c in (.5, .8)); P.sourc = -.7 * kk; return P
VIDE = lambda: None
F_MARCHE = clip("marche", .80, foulee(1.7, .80, .56, .085, 14, .12, (.078, .020, .5), 7, (.024, 5.0, 8), (2, 27), (24, 10, 10)), vit=1.7)
clip("course", .54, foulee(5.0, .54, .28, .20, 40, .35, (.105, .048, 1.9), 19, (.018, 6.0, 14), (6, 48), (78, 14, 12), poing=.75, croise=8), vit=5.0)
clip("elan", .30, elan, False); clip("arret", .62, arret, False); clip("repos_barbe", 5.2, repos_barbe, False, vent=(0, .25, 0)); clip("repos_horizon", 5.6, repos_horizon, False, vent=(0, .5, 0)); clip("repos", 8.0, repos, vent=(0, .25, 0)); clip("saut", .8, saut, vent=(0, .2, 7.)); clip("reception", .70, reception, False)
for n, e in (("barre", 0.), ("barre_g", 1.), ("barre_d", -1.)): clip(n, 3.0, barre(e), vent=(0, .5, 0))
clip("cordes", 1.5, cordes); clip("cabestan", 1.5, cabestan, vit=.6); clip("canon", 3.0, canon); clip("feu", 1.3, feu, False); clip("grimper", 1.1, grimper); clip("nage", 1.6, nage); clip("salut", 2.6, salut, False)
# recul lateral et marche arriere : memes foulees, sens change
clip("recule", .8, foulee(-1.4, .8, .56, .07, -6, .12, (.045, .016, .5), -2, (.024, 4.0, 5), (2, 18), (26, 8, 6)), vit=-1.4)
def cotes(sens):
    f0 = foulee(0.0, .9, .58, .08, 8, .0, (.05, .020, .5), 5, (.030 * 1, 5, 4), (4, 10), (28, 4, 4)); L_ = 1.5 * .9
    def f(u, t):
        P = f0(u, t)
        for c, ph in (("g", 0.), ("d", .5)):
            w = (u + ph) % 1; k = w / .58 if w < .58 else (w - .58) / .42; x = L_ * .58 * (.5 - k) if w < .58 else L_ * .58 * (-.5 + st(0, 1, k)); p, R = P.pieds[c]; P.pieds[c] = (p + np.array([sens * x * .62, 0, 0]), rot(0, 0, (1 if c == "g" else -1) * 8))
        P.add("dos", 0, 0, sens * -10); P.add("tete", 0, 0, sens * 10); return P
    return f
clip("cote_g", .9, cotes(1)); clip("cote_d", .9, cotes(-1))
# controle : le pied pose ne glisse pas, les pieds restent au sol
gl = []
for i in range(len(F_MARCHE) - 1):
    a, b = F_MARCHE[i]["pied_g"][:3, 3], F_MARCHE[i + 1]["pied_g"][:3, 3]
    if 1 < i < .42 * len(F_MARCHE): gl.append(abs((b - a)[1] - 1.7 / 30))
print("GLISSEMENT marche mm/image", round(max(gl) * 1000, 2)); bas = min(F_MARCHE[i]["pied_" + c][2, 3] for i in range(len(F_MARCHE)) for c in "gd"); print("PIED bas", round(bas, 4), "repos", round(PG[2], 4))
sc = bpy.context.scene; sc.frame_start = 0; sc.frame_end = DEB[0]
open(SORTIE.replace('Blender/perso_anime.fbx', 'Assets/Modeles/perso_clips.txt'), 'w').write(chr(10).join('%s %d %d %d' % a for a in ACTIONS))
bpy.ops.wm.save_as_mainfile(filepath=BLEND.replace(".blend", "_anime.blend"))
bpy.ops.export_scene.fbx(filepath=SORTIE, object_types={"MESH", "ARMATURE"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", add_leaf_bones=False, mesh_smooth_type="OFF", use_tspace=False, colors_type="LINEAR", bake_anim=True, bake_anim_use_all_bones=True, bake_anim_use_nla_strips=False, bake_anim_use_all_actions=False, bake_anim_simplify_factor=0.0, bake_anim_step=1.0)
print("ANIM OK", len(ACTIONS))
