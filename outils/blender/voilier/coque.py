# Le Penn-Ar-Bed : formes de la coque (fonctions) et petit constructeur de maillages, partagés par le blocage et les
# formes finales. Repère Blender : X = tribord, Y = vers l'avant (l'étrave), Z = haut ; Z = 0 = ligne de flottaison ;
# origine au milieu de la coque (export glTF : +Y vers le haut, l'avant devient -Z dans Godot).
import math

import bpy
from mathutils import Vector

# Règle de Jacob : « vaut mieux faire plus grand que plus petit ». Le 1er voilier (6,6 × 2,3 m) était trop serré à côté
# du mannequin de 1,77 m ; celui-ci est agrandi (+42 % de long, +48 % de large) sans mise à l'échelle uniforme : les
# épaisseurs (planches, cordages, membrures) restent réelles, les virures et les lattes sont recalculées.
LONGUEUR = 9.4
Y_ARRIERE = -LONGUEUR / 2      # le tableau arrière
Y_AVANT = LONGUEUR / 2         # l'étrave
DEMI_BAU = 1.7                 # largeur 3,4 m
MAT_Y = Y_AVANT - 3.7          # le mât à 3,7 m de l'étrave
HAUT_PAVOIS = 0.85             # le pont est 0,85 m sous le livet : pavois + plat-bord à hauteur de hanche (≈ 0,9 m)
COCKPIT = (-4.1, -1.6, 0.85)   # cockpit : 2,5 × 1,7 m (trois personnages y tiennent)
SOLE_Z = 0.2                   # plancher du cockpit (au-dessus de l'eau : il se vide tout seul)

# Gréement (corrigé après le 1er blocage : la voile haute et étroite se lisait comme une voile au tiers ; une corne
# plus longue et plus basse et une bôme plus longue donnent la silhouette d'un cotre à corne).
MAT_HAUT = 10.5       # au-dessus du pont
BOME_Z = 2.5          # bôme au-dessus du pont : on ne pense jamais à se pencher
BOME_L = 5.0
GUINDANT = 6.2        # de la bôme aux mâchoires de la corne
CORNE_L = 4.3
CORNE_ANGLE = 40.0    # degrés au-dessus de l'horizontale


def s_de(y):
    return (y - Y_ARRIERE) / LONGUEUR


def livet(s):
    """Hauteur du bord (franc-bord) : 1,5 m à l'arrière, 1,3 m au milieu, 1,85 m à l'étrave (tonture marquée,
    la ligne de pont qui remonte vers l'avant est ce qui fait lire « bateau de travail » de loin)."""
    if s >= 0.42:
        return 1.30 + 0.55 * ((s - 0.42) / 0.58) ** 2
    return 1.30 + 0.20 * ((0.42 - s) / 0.42) ** 2


def demi_largeur(s):
    """Demi-largeur au livet : 1,7 m au plus large, 0 à l'étrave, 1,1 m au tableau."""
    if s >= 0.45:
        return DEMI_BAU * max(0.0, 1.0 - ((s - 0.45) / 0.55) ** 2.1)
    return DEMI_BAU * (1.0 - 0.35 * ((0.45 - s) / 0.45) ** 2)


def fond(s):
    """Le bas de la coque (avant la quille) : -0,45 m au milieu, remonte vers l'étrave et un peu vers l'arrière."""
    if s > 0.6:
        return -0.75 + 0.63 * ((s - 0.6) / 0.4) ** 1.6
    if s < 0.25:
        return -0.75 + 0.3 * ((0.25 - s) / 0.25) ** 1.5
    return -0.75


def exposant(s):
    """Forme des couples : bouchains ronds au milieu, en V vers l'avant."""
    return 0.55 + 0.55 * max(0.0, (s - 0.5) / 0.5)


def section(s, t):
    """Point de la coque (côté tribord) : t = 0 à la quille, t = 1 au livet. Retourne (x, z)."""
    zk, zs = fond(s), livet(s)
    z = zk + t * (zs - zk)
    b = demi_largeur(s) * math.sin(math.pi / 2 * max(0.0, t)) ** exposant(s)
    return b, z


def y_coque(s, t):
    """Position en long d'un point de la coque : l'étrave est élancée (le bas recule sous l'eau) et le tableau arrière
    incliné (le bas avance). Au livet (t = 1), la coque fait exactement LONGUEUR."""
    y = Y_ARRIERE + s * LONGUEUR
    if s > 0.72:
        y -= 0.8 * ((s - 0.72) / 0.28) ** 2 * (1.0 - t ** 1.4)
    if s < 0.2:
        y += 0.45 * (1.0 - s / 0.2) ** 2 * (1.0 - t)
    return y


def point(s, t, cote=1):
    b, z = section(s, t)
    return Vector((cote * b, y_coque(s, t), z))


def quille_bas(s):
    """Le bas de la quille : 1,25 m sous l'eau au milieu, remonte en courbe vers l'avant et l'arrière."""
    if s < 0.1 or s > 0.86:
        return None
    if s < 0.22:
        return fond(s) + (TIRANT - fond(s)) * math.sin(math.pi / 2 * (s - 0.1) / 0.12)
    if s > 0.6:
        return fond(s) + (TIRANT - fond(s)) * math.cos(math.pi / 2 * (s - 0.6) / 0.26)
    return TIRANT


TIRANT = -1.25


def normale_section(s, t):
    """Normale extérieure dans le plan du couple (côté tribord), (nx, nz)."""
    e = 1e-3
    b0, z0 = section(s, max(0.0, t - e))
    b1, z1 = section(s, min(1.0, t + e))
    db, dz = b1 - b0, z1 - z0
    n = math.hypot(db, dz) or 1.0
    return dz / n, -db / n


def t_a_hauteur(s, z):
    zk, zs = fond(s), livet(s)
    return min(1.0, max(0.0, (z - zk) / (zs - zk)))


def pont_z(s):
    return livet(s) - HAUT_PAVOIS


def largeur_pont(s):
    """Demi-largeur du pont (à l'intérieur du bordé)."""
    b, _ = section(s, t_a_hauteur(s, pont_z(s)))
    return max(0.0, b - 0.03)


class Maillage:
    """Accumule des groupes de faces ; chaque groupe a ses propres sommets (arêtes nettes entre groupes)."""

    def __init__(self, nom):
        self.nom = nom
        self.v = []
        self.f = []
        self.lisse = []
        self.mat = []
        self.materiaux = []

    def _m(self, materiau):
        if materiau not in self.materiaux:
            self.materiaux.append(materiau)
        return self.materiaux.index(materiau)

    def grille(self, P, materiau="bois", lisse=True, inverse=False, boucle_j=False):
        """P[i][j] : points (Vector). Faces quad entre lignes i et colonnes j."""
        m = self._m(materiau)
        base = len(self.v)
        n_i, n_j = len(P), len(P[0])
        for ligne in P:
            for p in ligne:
                self.v.append(tuple(p))
        jmax = n_j if boucle_j else n_j - 1
        for i in range(n_i - 1):
            for j in range(jmax):
                j2 = (j + 1) % n_j
                a, b = base + i * n_j + j, base + i * n_j + j2
                c, d = base + (i + 1) * n_j + j2, base + (i + 1) * n_j + j
                self.f.append((a, d, c, b) if inverse else (a, b, c, d))
                self.lisse.append(lisse)
                self.mat.append(m)

    def loft(self, sections, materiau="bois", fermer=True):
        """Volume fermé : une boucle de points par station (même nombre de points), bouchée aux deux bouts."""
        self.grille(sections, materiau, boucle_j=True)
        if fermer:
            self.poly(list(reversed(sections[0])), materiau)
            self.poly(sections[-1], materiau)

    def poly(self, pts, materiau="bois", lisse=False):
        m = self._m(materiau)
        base = len(self.v)
        for p in pts:
            self.v.append(tuple(p))
        self.f.append(tuple(range(base, base + len(pts))))
        self.lisse.append(lisse)
        self.mat.append(m)

    def boite_orientee(self, centre, ax, ay, az, materiau="bois"):
        """Boîte : centre + demi-axes (Vector)."""
        c = Vector(centre)
        coins = [c + sx * ax + sy * ay + sz * az for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
        faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
        for fa in faces:
            self.poly([coins[k] for k in fa], materiau)

    def boite(self, mini, maxi, materiau="bois"):
        mi, ma = Vector(mini), Vector(maxi)
        c = (mi + ma) / 2
        h = (ma - mi) / 2
        self.boite_orientee(c, Vector((h.x, 0, 0)), Vector((0, h.y, 0)), Vector((0, 0, h.z)), materiau)

    def tube(self, points, rayons, cotes=8, materiau="bois", fermer=True, lisse=True, haut=None):
        """Tube le long d'une polyligne (rayon par point)."""
        P = []
        n = len(points)
        for k in range(n):
            p = Vector(points[k])
            d = (Vector(points[min(k + 1, n - 1)]) - Vector(points[max(k - 1, 0)])).normalized()
            ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            if haut is not None:
                ref = Vector(haut)
            u = d.cross(ref).normalized()
            w = u.cross(d).normalized()
            r = rayons[k] if isinstance(rayons, (list, tuple)) else rayons
            P.append([p + r * (math.cos(TAU * a / cotes) * u + math.sin(TAU * a / cotes) * w) for a in range(cotes)])
        self.grille(P, materiau, lisse=lisse, boucle_j=True)
        if fermer:
            self.poly(list(reversed(P[0])), materiau)
            self.poly(P[-1], materiau)

    def objet(self, collection=None, materiaux=None):
        me = bpy.data.meshes.new(self.nom)
        me.from_pydata(self.v, [], self.f)
        me.update()
        for k, p in enumerate(me.polygons):
            p.use_smooth = self.lisse[k]
            p.material_index = self.mat[k]
        ob = bpy.data.objects.new(self.nom, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        for nom in self.materiaux:
            me.materials.append(materiaux[nom] if materiaux and nom in materiaux else None)
        # Normales cohérentes, sommets confondus soudés (volumes fermés), arêtes vives au-delà de 35° (le reste lissé).
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(35):
                e.smooth = False
        for f in bm.faces:
            f.smooth = True
        bm.to_mesh(me)
        bm.free()
        return ob


TAU = math.tau


def triangles(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)
