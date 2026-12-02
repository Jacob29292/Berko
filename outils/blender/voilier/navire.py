# Le nouveau navire à 2 ponts (remplace le petit voilier) : formes de coque paramétrées, partagées par les croquis et
# le blocage. Proportions tirées des références (jeux/carte-dechiree/references-echelle.md), design original.
# Repère Blender : X = tribord, Y = vers l'avant, Z = haut, Z = 0 = flottaison, origine au milieu de la coque.
import math

from mathutils import Vector

import coque as C   # pour le constructeur de maillages (Maillage)


class Coque:
    """Une coque paramétrée. L : longueur, B : largeur, livet_* : hauteur du bord (haut du pavois) au milieu, à
    l'étrave et à l'arrière, fond : bas de la coque au milieu, quille : bas de la quille."""

    def __init__(self, L=26.0, B=7.0, livet_milieu=3.95, livet_avant=4.7, livet_arriere=4.3, fond=-2.4, quille=-3.0,
                 tableau=0.62, elancement=1.6, inclinaison=0.9):
        self.L, self.B = L, B
        self.lm, self.la, self.lr = livet_milieu, livet_avant, livet_arriere
        self.fond_m, self.quille_z = fond, quille
        self.tableau, self.elan, self.incl = tableau, elancement, inclinaison
        self.y_arriere, self.y_avant = -L / 2, L / 2

    def s_de(self, y):
        return (y - self.y_arriere) / self.L

    def livet(self, s):
        if s >= 0.45:
            return self.lm + (self.la - self.lm) * ((s - 0.45) / 0.55) ** 2
        return self.lm + (self.lr - self.lm) * ((0.45 - s) / 0.45) ** 2

    def demi_largeur(self, s):
        b = self.B / 2
        if s >= 0.5:
            return b * max(0.0, 1.0 - ((s - 0.5) / 0.5) ** 2.3)
        return b * (1.0 - (1.0 - self.tableau) * ((0.5 - s) / 0.5) ** 2)

    def fond(self, s):
        if s > 0.62:
            return self.fond_m + (0.2 - self.fond_m) * ((s - 0.62) / 0.38) ** 1.7
        if s < 0.2:
            return self.fond_m + 0.5 * ((0.2 - s) / 0.2) ** 1.5
        return self.fond_m

    def section(self, s, t):
        zk, zs = self.fond(s), self.livet(s)
        z = zk + t * (zs - zk)
        e = 0.45 + 0.5 * max(0.0, (s - 0.55) / 0.45)
        return self.demi_largeur(s) * math.sin(math.pi / 2 * max(0.0, t)) ** e, z

    def y_coque(self, s, t):
        y = self.y_arriere + s * self.L
        if s > 0.75:
            y -= self.elan * ((s - 0.75) / 0.25) ** 2 * (1.0 - t ** 1.3)
        if s < 0.15:
            y += self.incl * (1.0 - s / 0.15) ** 2 * (1.0 - t)
        return y

    def point(self, s, t, cote=1):
        b, z = self.section(s, t)
        return Vector((cote * b, self.y_coque(s, t), z))

    def largeur_a(self, s, z):
        zk, zs = self.fond(s), self.livet(s)
        t = min(1.0, max(0.0, (z - zk) / (zs - zk)))
        return self.section(s, t)[0]

    def peau(self, m, n_s=40, n_t=14, materiau="bois", epaisseur=0.15):
        """Bordé (peau extérieure + intérieure, épaisseur réelle) de la quille au livet ; tableau arrière fermé."""
        P = []
        for i in range(n_s + 1):
            s = 0.995 * i / n_s
            P.append([self.point(s, abs(j) / n_t, 1 if j > 0 else -1) for j in range(-n_t, n_t + 1)])
        m.grille(P, materiau)
        Q = [[p + (Vector((0, 0, 0)) if abs(p.x) < 1e-6 else Vector((-math.copysign(epaisseur, p.x), 0, 0))) for p in ligne] for ligne in P]
        m.grille(Q, materiau, inverse=True)
        for i in range(n_s):   # le haut du pavois (dessus du plat-bord)
            for cote in (0, -1):
                a, b = P[i][cote], P[i + 1][cote]
                c, d = Q[i + 1][cote], Q[i][cote]
                m.poly([a, b, c, d], materiau)
        m.poly(list(reversed(P[0])), materiau)   # tableau arrière
        return P

    def quille(self, m, materiau="bois"):
        sec = []
        for k in range(15):
            s = 0.08 + 0.8 * k / 14
            y = self.y_coque(s, 0.0)
            zb = self.quille_z if 0.2 < s < 0.7 else self.fond(s) + (self.quille_z - self.fond(s)) * (
                math.sin(math.pi / 2 * (s - 0.08) / 0.12) if s <= 0.2 else math.cos(math.pi / 2 * (s - 0.7) / 0.18))
            zh = self.fond(s) + 0.1
            sec.append([Vector((-0.2, y, zh)), Vector((0.2, y, zh)), Vector((0.14, y, zb)), Vector((-0.14, y, zb))])
        m.loft(sec, materiau)


def plancher(m, coque, z, y0, y1, trous=(), materiau="usure", marge=0.18, pas=0.5, ep=0.3):
    """Un pont plat (avec bouge léger) à la hauteur z, de y0 à y1, en cases de pas m ; trous : rectangles
    (xa, xb, ya, yb) laissés ouverts (écoutilles, escaliers)."""
    ys = [y0 + k * pas for k in range(int((y1 - y0) / pas) + 1)]
    for ya, yb in zip(ys, ys[1:]):
        sa, sb = coque.s_de(ya), coque.s_de(yb)
        wa, wb = coque.largeur_a(sa, z) - marge, coque.largeur_a(sb, z) - marge
        if wa < 0.3 or wb < 0.3:
            continue
        n = max(2, int(2 * min(wa, wb) / pas))
        for k in range(n):
            fa, fb = -1 + 2 * k / n, -1 + 2 * (k + 1) / n
            xc, yc = (fa + fb) / 2 * min(wa, wb), (ya + yb) / 2
            if any(t[0] < xc < t[1] and t[2] < yc < t[3] for t in trous):
                continue
            hd = lambda f, w: z + 0.06 * (1 - f * f)
            q = [Vector((fa * wa, ya, hd(fa, wa))), Vector((fb * wa, ya, hd(fb, wa))),
                 Vector((fb * wb, yb, hd(fb, wb))), Vector((fa * wb, yb, hd(fa, wb)))]
            m.poly(q, materiau)
            m.poly([p - Vector((0, 0, ep)) for p in reversed(q)], "bois")


def voile_au_tiers(m, pied_mat, haut_mat, vergue_haut, vergue_long, bordure, hauteur_bas, cote_vent=1, materiau="toile"):
    """Voile au tiers (trapèze sur une vergue inclinée), plate pour le blocage, avec sa vergue."""
    d = (haut_mat - pied_mat).normalized()
    pied = pied_mat + d * hauteur_bas
    point_drisse = pied_mat + d * vergue_haut
    av = Vector((0, 1, 0))
    ar = Vector((0, -1, 0))
    amure = pied + av * 0.25 * bordure + Vector((0.15 * cote_vent, 0, 0))
    ecoute = pied + ar * 0.75 * bordure + Vector((0.15 * cote_vent, 0, 0))
    v_av = point_drisse + av * 0.3 * vergue_long + Vector((0.15 * cote_vent, 0, -0.4))
    v_ar = point_drisse + ar * 0.7 * vergue_long + Vector((0.15 * cote_vent, 0, 1.8))
    e = Vector((0.02, 0, 0))
    m.poly([amure + e, ecoute + e, v_ar + e, v_av + e], materiau)
    m.poly([amure - e, v_av - e, v_ar - e, ecoute - e], materiau)
    m.tube([v_av + Vector((0, 0.3, -0.1)), v_ar + Vector((0, -0.3, 0.1))], 0.09, 6, "bois")
    return amure, ecoute
