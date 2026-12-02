# Le plan du navire à 2 ponts (validé par Jacob le 2 déc. 2026 : idée A, coque de 26 m) : les cotes partagées par le
# blocage, les formes finales et les rendus. Toute cote d'espace ici est vérifiée par tests/carte-dechiree-espace.test.ts.
import navire as N

K = N.Coque(26.0, 7.0, livet_milieu=3.95, livet_avant=4.7, livet_arriere=4.3, fond=-2.4, quille=-3.0)
PONT = 2.9            # pont principal (dessus)
ENTREPONT = -0.4      # plancher du pont inférieur (dessus)
PLAFOND_ENTREPONT = PONT - 0.3 - ENTREPONT     # 3,0 m sous les barrots
CABINE = (-12.6, -6.5)                         # la cabine (rouf arrière), pleine largeur
PLAFOND_CABINE = 3.0
DUNETTE = PONT + PLAFOND_CABINE + 0.3          # le pont sur la cabine
ESC = 2.2                                      # largeur des escaliers
TROU_ESC = (-ESC / 2, ESC / 2, 2.0, 6.7)       # escalier pont → entrepont, entre le grand mât et le mât de misaine
MATS = {"misaine": (8.5, 19.0), "grand": (1.0, 21.0), "tapecul": (-11.6, 12.0)}
BEAUPRE = 7.5
ROUE = (-1.4, CABINE[1] + 0.9)                 # la barre à roue, devant la cabine (bâbord)
CABESTAN = (-1.4, -2.6)
ESC_DUNETTE = (0.9, 0.9 + ESC)                 # escalier pont → dunette, tribord, contre la façade de la cabine


def largeur_cabine():
    ya, yb = CABINE
    return K.largeur_a(K.s_de(yb), PONT) - 0.2, K.largeur_a(K.s_de(ya), PONT) - 0.2
