import bpy, bmesh, math, random
from mathutils import Vector

# ---- skeleton for a sitting rabbit (meters, facing -Y, z up) ----
V = []      # (position, (rx, ry))
E = []
def v(p, r):
    V.append((Vector(p), r if isinstance(r, tuple) else (r, r)))
    return len(V) - 1
def chain(start, pts):
    prev = start
    for p, r in pts:
        i = v(p, r); E.append((prev, i)); prev = i
    return prev

tail_base = v((0, 0.150, 0.110), (0.080, 0.075))   # rump, root
back = chain(tail_base, [((0, 0.075, 0.135), (0.090, 0.085)),
                         ((0, -0.010, 0.140), (0.078, 0.080)),
                         ((0, -0.060, 0.150), (0.062, 0.066))])
neck = chain(back, [((0, -0.095, 0.185), (0.048, 0.050))])
head = chain(neck, [((0, -0.125, 0.215), (0.050, 0.052))])
snout = chain(head, [((0, -0.168, 0.205), (0.034, 0.032)), ((0, -0.190, 0.198), (0.018, 0.017))])
for sx in (-1, 1):
    chain(head, [((sx * 0.022, -0.118, 0.255), (0.020, 0.012)),
                 ((sx * 0.034, -0.100, 0.320), (0.024, 0.007)),
                 ((sx * 0.042, -0.088, 0.385), (0.020, 0.006)),
                 ((sx * 0.046, -0.082, 0.420), (0.008, 0.004))])
    chain(back, [((sx * 0.030, -0.085, 0.090), (0.022, 0.022)),
                 ((sx * 0.032, -0.095, 0.035), (0.016, 0.016)),
                 ((sx * 0.032, -0.118, 0.012), (0.017, 0.012))])
    chain(tail_base, [((sx * 0.065, 0.090, 0.085), (0.060, 0.065)),
                      ((sx * 0.068, 0.050, 0.020), (0.022, 0.020)),
                      ((sx * 0.062, -0.030, 0.012), (0.022, 0.012))])
chain(tail_base, [((0, 0.215, 0.120), (0.032, 0.032)), ((0, 0.235, 0.125), (0.020, 0.020))])

mesh = bpy.data.meshes.new("RabbitSkeleton")
mesh.from_pydata([p for p, _ in V], E, [])
skel = bpy.data.objects.new("RabbitSkeleton", mesh)
bpy.context.scene.collection.objects.link(skel)
skin = skel.modifiers.new("Skin", "SKIN")
skin.use_smooth_shade = True
if len(mesh.skin_vertices) == 0:
    mesh.skin_vertices.new()
data = mesh.skin_vertices[0].data
for i, (_, r) in enumerate(V):
    data[i].radius = r
data[0].use_root = True
sub = skel.modifiers.new("Subdivision", "SUBSURF"); sub.levels = 2; sub.render_levels = 2
sm = skel.modifiers.new("Smooth", "CORRECTIVE_SMOOTH"); sm.iterations = 8
tex = bpy.data.textures.new("Lumps", "CLOUDS"); tex.noise_scale = 0.04
disp = skel.modifiers.new("Detail", "DISPLACE"); disp.texture = tex; disp.strength = 0.004; disp.mid_level = 0.5

# bake into one real mesh so fur can grow on it
dg = bpy.context.evaluated_depsgraph_get()
body_mesh = bpy.data.meshes.new_from_object(skel.evaluated_get(dg))
body = bpy.data.objects.new("Rabbit", body_mesh)
bpy.context.scene.collection.objects.link(body)
bpy.data.objects.remove(skel)
for poly in body_mesh.polygons:
    poly.use_smooth = True
body.modifiers.new("Subdivision", "SUBSURF").levels = 1

def socket(node, *names):
    for n in names:
        if n in node.inputs:
            return node.inputs[n]
    return None

# ---- skin material under the fur: warm brown with variation ----
mat = bpy.data.materials.new("Rabbit skin"); mat.use_nodes = True
nt = mat.node_tree; bsdf = nt.nodes["Principled BSDF"]
noise = nt.nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = 18
ramp = nt.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.20, 0.13, 0.08, 1)
ramp.color_ramp.elements[1].color = (0.42, 0.30, 0.20, 1)
nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.75
s = socket(bsdf, "Subsurface Weight", "Subsurface")
if s: s.default_value = 0.15
body.data.materials.append(mat)

# ---- fur ----
fur_mat = bpy.data.materials.new("Rabbit fur"); fur_mat.use_nodes = True
fnt = fur_mat.node_tree
try:
    hair = fnt.nodes.new("ShaderNodeBsdfHairPrincipled")
    if hasattr(hair, "parametrization"):
        hair.parametrization = "COLOR"
    if "Color" in hair.inputs:
        hair.inputs["Color"].default_value = (0.36, 0.25, 0.16, 1)
    out = fnt.nodes["Material Output"]
    fnt.links.new(hair.outputs[0], out.inputs["Surface"])
    fnt.nodes.remove(fnt.nodes["Principled BSDF"])
except Exception as err:
    print("hair shader not available:", err)
    fnt.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.36, 0.25, 0.16, 1)
body.data.materials.append(fur_mat)
fur = body.modifiers.new("Fur", "PARTICLE_SYSTEM")
ps = body.particle_systems[0].settings
ps.type = "HAIR"
ps.count = 12000
ps.hair_length = 0.018
ps.material = 2
ps.child_type = "INTERPOLATED"
ps.child_percent = 6
ps.rendered_child_count = 25
ps.roughness_2 = 0.02
ps.display_step = 3
ps.render_step = 4
ps.root_radius = 0.6

# ---- eyes and nose ----
eye_mat = bpy.data.materials.new("Eye"); eye_mat.use_nodes = True
eb = eye_mat.node_tree.nodes["Principled BSDF"]
eb.inputs["Base Color"].default_value = (0.01, 0.008, 0.006, 1); eb.inputs["Roughness"].default_value = 0.05
for sx in (-1, 1):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.012, location=(sx * 0.036, -0.150, 0.228), segments=32, ring_count=16)
    e = bpy.context.object; e.name = "Eye"; e.data.materials.append(eye_mat)
    for p in e.data.polygons: p.use_smooth = True
nose_mat = bpy.data.materials.new("Nose"); nose_mat.use_nodes = True
nose_mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.18, 0.17, 1)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.008, location=(0, -0.205, 0.200))
bpy.context.object.data.materials.append(nose_mat)

# ---- ground, camera, light ----
bpy.ops.mesh.primitive_plane_add(size=4, location=(0, 0, 0))
g = bpy.context.object; g.name = "Ground"
gm = bpy.data.materials.new("Ground"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.30, 0.27, 1)
gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
g.data.materials.append(gm)

cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
bpy.context.scene.collection.objects.link(cam)
cam.location = (0.42, -0.62, 0.32)
target = Vector((0, -0.02, 0.15))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 60
bpy.context.scene.camera = cam
for name, loc, energy, size in (("Key", (0.6, -0.5, 0.8), 120, 0.6), ("Fill", (-0.7, -0.4, 0.4), 40, 0.8), ("Rim", (-0.2, 0.7, 0.6), 90, 0.4)):
    L = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
    L.data.energy = energy; L.data.size = size; L.location = loc
    L.rotation_euler = (target - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(L)
w = bpy.data.worlds.new("World"); w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.65, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
bpy.context.scene.world = w
