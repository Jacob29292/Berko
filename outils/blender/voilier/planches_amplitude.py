# Compose les planches « amplitude de mouvement » du navire à partir des rendus de navire_asset.py (Pillow, hors Blender).
#   python outils/blender/voilier/planches_amplitude.py jeux/carte-dechiree/rendus/navire
import os
import sys

from PIL import Image, ImageDraw, ImageFont

dossier = sys.argv[1]
amp = os.path.join(dossier, "amplitude")
try:
    police = ImageFont.truetype("arial.ttf", 28)
except OSError:
    police = ImageFont.load_default()

PLANCHES = {
    "amplitude_1_vergues_dessus": [("1a_voiles_babord_butee", "bâbord, butée"), ("1b_voiles_centre", "dans l'axe"),
                                   ("1c_voiles_autre_butee", "autre butée"), ("1d_voiles_changees_de_bord", "changées de bord")],
    "amplitude_1_vergues_34": [("1a_voiles_babord_butee_34", "bâbord, butée"), ("1b_voiles_centre_34", "dans l'axe"),
                               ("1c_voiles_autre_butee_34", "autre butée"), ("1d_voiles_changees_de_bord_34", "changées de bord")],
    "amplitude_2_hisser_affaler_ris": [("2a_voiles_hissees", "hissées"), ("2b_voiles_a_mi_hauteur", "à mi-hauteur"),
                                       ("2c_voiles_affalees", "affalées"), ("2d_deux_ris", "deux ris pris")],
    "amplitude_3_roue_safran": [("3a_roue_babord_roue", "roue -540°"), ("3b_roue_droite_roue", "roue 0°"), ("3c_roue_tribord_roue", "roue +540°"),
                                ("3a_roue_babord_safran", "safran -35°"), ("3b_roue_droite_safran", "safran 0°"), ("3c_roue_tribord_safran", "safran +35°")],
    "amplitude_4_cabestan_ancre": [("4a_ancre_a_poste_cabestan", "cabestan 0°"), ("4b_ancre_mi_course_cabestan", "cabestan 360°"),
                                   ("4c_ancre_mouillee_cabestan", "cabestan 720°"), ("4a_ancre_a_poste", "ancre à poste"),
                                   ("4b_ancre_mi_course", "ancre à mi-course"), ("4c_ancre_mouillee", "ancre mouillée")],
    "amplitude_5_6_degats_canot": [("5a_grand_mat_casse", "grand mât cassé (bâbord)"), ("5a_grand_mat_casse_34", "grand mât cassé (3/4)"),
                                   ("5b_coque_trouee", "bordé troué"), ("5c_coque_reparee", "bordé réparé"), ("6a_canot_a_leau_porte_mantelets_ouverts", "canot à l'eau, mantelets ouverts")],
}
L, H = 800, 500
for nom, cases in PLANCHES.items():
    col = 3 if len(cases) == 6 else 2
    lig = (len(cases) + col - 1) // col
    pl = Image.new("RGB", (L * col, H * lig), "white")
    d = ImageDraw.Draw(pl)
    for i, (f, legende) in enumerate(cases):
        im = Image.open(os.path.join(amp, f + ".png")).convert("RGB").resize((L, H))
        x, y = (i % col) * L, (i // col) * H
        pl.paste(im, (x, y))
        d.rectangle((x, y, x + L - 1, y + H - 1), outline="white", width=3)
        d.rectangle((x + 10, y + 10, x + 20 + d.textlength(legende, font=police), y + 50), fill="white")
        d.text((x + 15, y + 14), legende, fill="black", font=police)
    pl.save(os.path.join(dossier, nom + ".png"))
    print("PLANCHE", nom)
