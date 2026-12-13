# Recadre et redimensionne une image avec Blender (pas besoin d'autre logiciel).
# Utilisation :
# Blender --background --factory-startup --python recadrer.py -- entree.jpg sortie.png cx cy largeur hauteur sortieL sortieH
# cx, cy = centre du recadrage en fraction (0..1, cy mesuré depuis le HAUT), largeur/hauteur en fraction de l'image
import bpy, sys, numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, dst = args[0], args[1]
cx, cy, fw, fh = map(float, args[2:6])
ow, oh = int(args[6]), int(args[7])

img = bpy.data.images.load(src)
W, H = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)  # ligne 0 = bas
w, h = int(W * fw), int(H * fh)
x0 = int(W * cx - w / 2)
ytop = int(H * cy - h / 2)
x0 = max(0, min(W - w, x0))
ytop = max(0, min(H - h, ytop))
y0 = H - ytop - h  # en coordonnées "bas"
crop = px[y0:y0 + h, x0:x0 + w]

out = bpy.data.images.new("out", w, h, alpha=False)
out.pixels[:] = crop.ravel()
out.scale(ow, oh)
out.filepath_raw = dst
out.file_format = "PNG"
out.save()
print("OK", dst, w, h, "->", ow, oh)
