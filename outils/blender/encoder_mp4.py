# Assemble une suite d'images PNG en vidéo MP4 (H.264) avec le séquenceur de Blender (pas besoin de ffmpeg installé).
#   blender.exe --background --factory-startup --python outils/blender/encoder_mp4.py -- <dossier_images> <sortie.mp4> [i/s]
import os
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
dossier, sortie = args[0], args[1]
fps = int(args[2]) if len(args) > 2 else 24
images = sorted(f for f in os.listdir(dossier) if f.lower().endswith(".png"))
assert images, "aucune image dans " + dossier
sc = bpy.context.scene
sc.sequence_editor_create()
seqs = sc.sequence_editor.strips if hasattr(sc.sequence_editor, "strips") else sc.sequence_editor.sequences
strip = seqs.new_image("images", os.path.join(dossier, images[0]), 1, 1)
for f in images[1:]:
    strip.elements.append(f)
sc.frame_start, sc.frame_end = 1, len(images)
sc.render.fps = fps
img = bpy.data.images.load(os.path.join(dossier, images[0]))
sc.render.resolution_x, sc.render.resolution_y = img.size[0] - img.size[0] % 2, img.size[1] - img.size[1] % 2
sc.render.resolution_percentage = 100
if hasattr(sc.render.image_settings, "media_type"):   # Blender 5 : choisir « vidéo » avant le format
    sc.render.image_settings.media_type = "VIDEO"
sc.render.image_settings.file_format = "FFMPEG"
sc.render.ffmpeg.format = "MPEG4"
sc.render.ffmpeg.codec = "H264"
sc.render.ffmpeg.constant_rate_factor = "MEDIUM"
sc.render.ffmpeg.audio_codec = "NONE"
sc.render.filepath = os.path.abspath(sortie)
bpy.ops.render.render(animation=True)
print("MP4", sortie, len(images), "images", fps, "i/s")
