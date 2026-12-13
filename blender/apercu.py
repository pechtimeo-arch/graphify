# Rend une image d'aperçu des avions (grille 4 x 2, vue de 3/4 avant).
import bpy, math, os
from mathutils import Vector

OUT = os.path.dirname(bpy.data.filepath)
scene = bpy.context.scene
order = ["Classique", "Fleche", "Grue", "Planeur", "Helice", "Fusee", "Ovni", "Comete"]
for ob in list(scene.objects):
    if ob.type != "MESH":
        bpy.data.objects.remove(ob)
for ob in scene.objects:
    plane = ob.name.split("__")[0]
    i = order.index(plane)
    col, row = i % 4, i // 4
    ob.location = (col * 13.0, row * 15.0, 0)
    # le Ovni est un peu grand
# sol
bpy.ops.mesh.primitive_plane_add(size=400, location=(20, 10, -2.2))
sol = bpy.context.active_object
m = bpy.data.materials.new("sol")
m.diffuse_color = (0.80, 0.90, 1.0, 1)
sol.data.materials.append(m)

cam_data = bpy.data.cameras.new("cam")
cam_data.lens = 50
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
target = Vector((19.5, 7.5, 0))
cam.location = target + Vector((26, 52, 40))
d = target - cam.location
cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
scene.render.engine = "BLENDER_WORKBENCH"
sh = scene.display.shading
sh.light = "STUDIO"
sh.color_type = "MATERIAL"
sh.show_shadows = True
sh.show_cavity = True
sh.cavity_type = "BOTH"
sh.show_object_outline = True
scene.display.shadow_focus = 0.5
scene.render.resolution_x = 1600
scene.render.resolution_y = 1000
scene.render.filepath = os.path.join(OUT, "apercu_avions.png")
bpy.ops.render.render(write_still=True)
