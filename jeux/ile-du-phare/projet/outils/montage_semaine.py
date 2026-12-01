import subprocess, os, sys
from PIL import Image, ImageDraw, ImageFont
S = r"C:\Users\berge\AppData\Local\Temp\claude\eec400d51c17fc4f\c6b48300-0e2d-4eea-9b14-3fb100a0ed5c\scratchpad"
FF = r"C:\Users\berge\AppData\Local\Programs\Python\Python313\Lib\site-packages\imageio_ffmpeg\binaries\ffmpeg-win-x86_64-v9.0.2.exe"
AV = r"C:\Users\berge\berko\jeux\ile-du-phare\captures\passe2\fin-de-passe-2.mp4"
TOUR = S + r"\tour_apres.avi"; TEST = S + r"\n_testeur.avi"; VIE = S + r"\n_vie.avi"; FAIS = S + r"\n_faisceau.avi"
D = S + r"\m1"; os.makedirs(D, exist_ok=True)
def police(t):
    for f in [r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\arialbd.ttf"]:
        if os.path.exists(f): return ImageFont.truetype(f, t)
    return ImageFont.load_default()
def calque(nom, textes, fond=None):
    im = Image.new("RGBA", (1920, 1080), (0, 0, 0, 255) if fond else (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for (x, y, t, taille, ancre) in textes:
        f = police(taille)
        d.text((x + 2, y + 2), t, font=f, fill=(0, 0, 0, 200), anchor=ancre)
        d.text((x, y), t, font=f, fill=(255, 244, 220, 255), anchor=ancre)
    im.save(D + "\\" + nom)
def run(args):
    r = subprocess.run([FF, "-loglevel", "error", "-y"] + args, capture_output=True, text=True)
    if r.returncode: print(r.stderr); sys.exit(1)
ENC = ["-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-r", "30", "-an"]
segs = []
def carte(nom, lignes, duree):
    calque(nom + ".png", lignes, fond=True)
    run(["-loop", "1", "-t", str(duree), "-i", D + "\\" + nom + ".png", "-vf", "format=yuv420p,fade=t=in:st=0:d=0.4,fade=t=out:st=%.2f:d=0.4" % (duree - 0.4)] + ENC + [D + "\\" + nom + ".mp4"])
    segs.append(D + "\\" + nom + ".mp4")
def cote(nom, a, ta, b, tb, duree, titre):
    calque(nom + ".png", [(480, 250, "Fin de passe 2", 34, "mm"), (1440, 250, "Maintenant", 34, "mm"), (960, 860, titre, 40, "mm")])
    run(["-ss", str(ta), "-t", str(duree), "-i", a, "-ss", str(tb), "-t", str(duree), "-i", b, "-i", D + "\\" + nom + ".png",
         "-filter_complex", "[0:v]scale=960:540,setsar=1,fps=30[a];[1:v]scale=960:540,setsar=1,fps=30[b];color=c=0x0b0e1a:s=1920x1080:r=30:d=%s[f];[f][a]overlay=0:270:shortest=1[f1];[f1][b]overlay=960:270[f2];[f2][2:v]overlay=0:0,fade=t=in:st=0:d=0.3,fade=t=out:st=%.2f:d=0.3[v]" % (duree, duree - 0.3),
         "-map", "[v]", "-t", str(duree)] + ENC + [D + "\\" + nom + ".mp4"])
    segs.append(D + "\\" + nom + ".mp4")
def plein(nom, src, t, duree, titre):
    calque(nom + ".png", [(960, 1010, titre, 40, "mm")])
    run(["-ss", str(t), "-t", str(duree), "-i", src, "-i", D + "\\" + nom + ".png",
         "-filter_complex", "[0:v]scale=1920:1080,setsar=1,fps=30[a];[a][1:v]overlay=0:0,fade=t=in:st=0:d=0.3,fade=t=out:st=%.2f:d=0.3[v]" % (duree - 0.3),
         "-map", "[v]", "-t", str(duree)] + ENC + [D + "\\" + nom + ".mp4"])
    segs.append(D + "\\" + nom + ".mp4")
carte("00-titre", [(960, 480, "L'île du phare", 84, "mm"), (960, 590, "Semaine 1 de décembre : ce qui a changé", 40, "mm")], 2.5)
cote("01-combat", AV, 12.0, TEST, 79.0, 6.0, "Combat : caméra qui recule, crabes espacés, liseré de lune")
cote("02-large", AV, 77.0, TOUR, 0.5, 4.5, "Lumière de nuit : ombres bleu-violet, rivage plus sombre")
cote("03-ruines", AV, 44.0, TOUR, 10.5, 4.5, "Ruines : dalles usées, mousse dans les joints, gravats")
cote("04-phare", AV, 50.5, TOUR, 15.5, 4.5, "Phare : pierres de taille, peinture usée là où le vent frappe")
cote("05-cabane", AV, 27.0, TOUR, 20.5, 4.5, "Cabane : tapis tressé, pots, livres de bord, bois variés")
cote("06-salle", AV, 68.0, TOUR, 25.5, 4.5, "Salle du gardien : moins vide, marmite en fonte")
plein("07-lucioles", VIE, 3.0, 4.5, "Nouveau : lucioles et papillons de nuit autour des lanternes")
plein("08-oiseaux", VIE, 11.0, 6.0, "Nouveau : les oiseaux de mer s'envolent quand on approche")
plein("09-crabes", VIE, 20.5, 5.0, "Nouveau : petits crabes du sable qui fuient vers l'eau")
plein("10-faisceau", FAIS, 3.0, 6.0, "Nouveau : le faisceau éclaire les nuages et pailette la mer")
carte("11-fin", [(960, 520, "L'île du phare", 64, "mm"), (960, 610, "Graphismes, 1re semaine de décembre 2026", 34, "mm")], 2.5)
with open(D + r"\liste.txt", "w") as f:
    for s in segs: f.write("file '%s'\n" % s.replace("\\", "/"))
sortie = r"C:\Users\berge\berko\jeux\ile-du-phare\captures\semaine1-dec\semaine1-decembre.mp4"
os.makedirs(os.path.dirname(sortie), exist_ok=True)
run(["-f", "concat", "-safe", "0", "-i", D + r"\liste.txt", "-c:v", "libx264", "-preset", "slow", "-crf", "21", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-an", sortie])
print("ok", sortie)
