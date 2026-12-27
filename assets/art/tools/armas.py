# Modela a carabina e a peixeira do 3M (desenho próprio) e exporta modelos/armas.glb.
# blender -b --python armas.py -- saida.glb
import bpy, sys, math
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = {}
for nome, cor, metal, rug in [("aco", (.055, .06, .07), 1, .32), ("madeira", (.17, .065, .025), 0, .5), ("latao", (.55, .33, .1), 1, .3), ("lamina", (.5, .5, .48), 1, .25), ("escuro", (.004, .004, .004), 0, .9)]:
    m = bpy.data.materials.new(nome); m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*cor, 1); p.inputs["Metallic"].default_value = metal; p.inputs["Roughness"].default_value = rug
    MAT[nome] = m
def malha(nome, v, f, mat, bisel=0.0, liso=True):
    me = bpy.data.meshes.new(nome); me.from_pydata(v, [], f); me.update()
    me.materials.append(MAT[mat])
    o = bpy.data.objects.new(nome, me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    if bisel:
        b = o.modifiers.new("b", "BEVEL"); b.width = bisel; b.segments = 2; b.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    if liso: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    o.select_set(False)
    return o
def loft(nome, sec, mat, n=20, x=0.0, bisel=0.0):
    """sec: (y, z do centro, meia largura, meia altura, expoente da superelipse)"""
    v, f = [], []
    for y, z, w, h, e in sec:
        for i in range(n):
            a = 2 * math.pi * (i + .5) / n; c, s = math.cos(a), math.sin(a)
            v.append((x + w * math.copysign(abs(c) ** (2 / e), c), y, z + h * math.copysign(abs(s) ** (2 / e), s)))
    for k in range(len(sec) - 1):
        for i in range(n):
            j = (i + 1) % n; f.append((k*n+i, k*n+j, (k+1)*n+j, (k+1)*n+i))
    f.append(tuple(range(n))); f.append(tuple(range((len(sec)-1)*n, len(sec)*n)))
    return malha(nome, v, f, mat, bisel)
def bloco(nome, a, b, mat, bisel=.001):
    v = [(x, y, z) for x in (a[0], b[0]) for y in (a[1], b[1]) for z in (a[2], b[2])]
    return malha(nome, v, [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)], mat, bisel)
def arame(nome, pts, r, mat, achata=1.0):
    n = 10; v, f = [], []
    P = [Vector((0, *p)) for p in pts]
    for k, p in enumerate(P):
        t = (P[min(k+1, len(P)-1)] - P[max(k-1, 0)]).normalized(); lado = Vector((1, 0, 0)); cima = lado.cross(t)
        for i in range(n):
            a = 2 * math.pi * i / n; v.append(tuple(p + lado * math.cos(a) * r * achata + cima * math.sin(a) * r))
    for k in range(len(P)-1):
        for i in range(n):
            j = (i+1) % n; f.append((k*n+i, k*n+j, (k+1)*n+j, (k+1)*n+i))
    f += [tuple(range(n)), tuple(range((len(P)-1)*n, len(P)*n))]
    return malha(nome, v, f, mat)
def curva(pts, passos=6):
    P = [Vector(p) for p in pts]; s = []
    for i in range(len(P)-1):
        a, b, c, d = P[max(i-1,0)], P[i], P[i+1], P[min(i+2,len(P)-1)]
        for k in range(passos):
            t = k / passos
            s.append(tuple(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)))
    return s + [tuple(P[-1])]
def junta(nome, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); objs[0].name = nome; objs[0].data.name = nome
# origem: onde a mão direita segura; +Y é a frente, +Z é para cima
c = [
 loft("coronha", [(-.265,-.060,.0185,.060,2.6),(-.259,-.060,.020,.062,2.6),(-.198,-.046,.0205,.054,2.5),(-.128,-.030,.0205,.043,2.4),(-.066,-.012,.0185,.030,2.3),(-.02,-.001,.0165,.0225,2.2),(.02,.008,.0165,.0225,2.4),(.052,.020,.0165,.028,3.2)], "madeira", 28),
 loft("chapa", [(-.272,-.060,.0165,.058,2.6),(-.269,-.060,.019,.061,2.6),(-.263,-.060,.0192,.0612,2.6)], "latao", 28),
 loft("caixa", [(.045,.026,.0150,.033,7),(.050,.028,.0170,.0355,7),(.205,.028,.0170,.0355,7),(.211,.028,.0150,.033,7)], "aco", 32),
 bloco("janela", (.0166,.095,.036), (.0176,.150,.054), "latao", .0004),
 loft("carga", [(.080,.016,.0002,.008,2),(.081,.016,.0006,.009,2.4),(.118,.016,.0006,.009,2.4),(.119,.016,.0002,.008,2)], "latao", 16, .0172),
 loft("guarda_mao", [(.208,.029,.0165,.022,3),(.225,.027,.0195,.0225,2.7),(.33,.028,.0198,.0215,2.6),(.44,.030,.0175,.0195,2.6),(.452,.031,.0165,.018,2.6)], "madeira", 28),
 loft("cano", [(.205,.049,.0112,.0112,2),(.40,.049,.0098,.0098,2),(.655,.049,.0086,.0086,2),(.660,.049,.0078,.0078,2)], "aco", 24),
 loft("alma", [(.6595,.049,.0046,.0046,2),(.6604,.049,.0046,.0046,2)], "escuro", 16),
 loft("tubo", [(.44,.028,.0084,.0084,2),(.628,.028,.0084,.0084,2),(.633,.028,.0068,.0068,2)], "aco", 20),
 loft("cinta1", [(.446,.036,.0190,.0265,2.8),(.448,.036,.0196,.0272,2.8),(.458,.036,.0196,.0272,2.8),(.460,.036,.0190,.0265,2.8)], "latao", 28),
 loft("cinta2", [(.603,.0385,.0106,.0205,2.8),(.604,.0385,.0112,.0211,2.8),(.613,.0385,.0112,.0211,2.8),(.614,.0385,.0106,.0205,2.8)], "latao", 24),
 ALAV := arame("alavanca", curva([(.120,-.006),(.085,-.010),(.066,-.032),(.050,-.060),(.014,-.082),(-.030,-.082),(-.058,-.064),(-.054,-.040),(-.030,-.027),(.030,-.018),(.060,-.012)]), .0034, "aco", 1.5),
 arame("gatilho", curva([(.050,-.004),(.046,-.016),(.050,-.028)]), .0022, "aco", 1.4),
 arame("cao", curva([(.052,.044),(.040,.054),(.030,.059),(.020,.056)]), .0042, "aco", 1.1),
 bloco("alca_base", (-.0075,.245,.057), (.0075,.285,.0625), "aco"),
 bloco("alca_e", (-.0075,.279,.062), (-.0018,.284,.0695), "aco", .0005), bloco("alca_d", (.0018,.279,.062), (.0075,.284,.0695), "aco", .0005),
 bloco("massa", (-.0011,.634,.056), (.0011,.648,.0675), "aco", .0004),
 loft("ponto", [(.6330,.0675,.0008,.0008,2),(.6335,.0675,.0017,.0017,2),(.637,.0675,.0017,.0017,2)], "latao", 12),
]
for y in (.066, .19):
    for lado in (-1, 1):
        o = loft("paraf", [(-.0004,0,.0036,.0036,2),(.0004,0,.0030,.0030,2)], "latao", 12)
        for q in o.data.vertices: x, yy, z = q.co; q.co = (lado * (.0171 + yy), y + x, .012 + z)
        c.append(o)
c.remove(ALAV)
junta("Carabina", c)
ALAV.name = ALAV.data.name = "Alavanca"
pino = Vector((0, .112, -.004))
for q in ALAV.data.vertices: q.co -= pino
ALAV.location = pino; ALAV.parent = bpy.data.objects["Carabina"]
# facão: desenho próprio. Lâmina de 44 cm que alarga até a barriga e corta em bico; cabo curvo enfaixado em pano
for nome in ("couro", "pano"):
    MAT[nome] = m = bpy.data.materials.new(nome); m.use_nodes = True
def curvo(y): return -.0045 * max(0, (.02 - y) / .09) ** 1.7 * 5 # o cabo cai na direção do mindinho
v, f, N = [], [], 40
for k in range(N + 1):
    t = k / N; y = .078 + .44 * t
    dorso = .0165 + .006 * t + .010 * max(0, (t - .55) / .45) ** 2
    fio = -.0215 - .0135 * math.sin(math.pi * .5 * min(t / .72, 1)) ** 1.4 + .0675 * max(0, (t - .72) / .28) ** 1.7
    if k == N: dorso = fio = .0325
    e = .0022 * (1 - .5 * t); alt = dorso - fio
    v += [(-e*.7, y, dorso), (e*.7, y, dorso), (e, y, dorso - alt*.10), (e, y, dorso - alt*.62), (.00012, y, fio), (-.00012, y, fio), (-e, y, dorso - alt*.62), (-e, y, dorso - alt*.10)]
for k in range(N):
    for i in range(8): j = (i+1) % 8; f.append((k*8+i, k*8+j, k*8+8+j, k*8+8+i))
f += [tuple(range(8))]
faixas = []
for k in range(33): # voltas do pano, com beirada sobreposta
    y = -.046 + .1 * k / 32; g = .0012 * (k % 4) / 3
    faixas.append((y, curvo(y) - .001, .0128 + g, .0168 + g, 2.3))
p = [malha("fio", v, f, "lamina"),
 loft("guarda", [(.0635,-.006,.0060,.0290,3),(.0645,-.006,.0082,.0315,3),(.0755,-.006,.0082,.0315,3),(.0765,-.006,.0060,.0290,3)], "aco", 28),
 loft("gola", [(.050,-.001,.0125,.0168,2.4),(.0515,-.001,.0142,.0186,2.4),(.0625,-.001,.0142,.0190,2.5),(.0640,-.001,.0125,.0175,2.5)], "latao", 28),
 loft("faixa", faixas, "pano", 28),
 loft("castao", [(-.084,curvo(-.084)-.005,.0060,.0090,2.3),(-.081,curvo(-.081)-.005,.0115,.0180,2.3),(-.072,curvo(-.072)-.004,.0140,.0225,2.3),(-.060,curvo(-.060)-.002,.0132,.0190,2.3),(-.050,curvo(-.050)-.001,.0122,.0160,2.3),(-.044,curvo(-.044)-.001,.0120,.0158,2.3)], "madeira", 28)]
for lado in (-1, 1):
    o = loft("cravo", [(-.0006,0,.0040,.0040,2),(.0008,0,.0026,.0026,2)], "latao", 14)
    for q in o.data.vertices: x, yy, z = q.co; q.co = (lado * (.0139 + yy), -.070 + x, curvo(-.070) - .004 + z)
    p.append(o)
junta("Peixeira", p)
# bainha: couro costurado, boca reforçada, duas presilhas para o cinto e ponteira de latão
def perfil(y): # meio e meia altura da lâmina naquele ponto, com folga
    t = min(max((y - .078) / .44, 0), 1)
    d = .0165 + .006*t + .010*max(0,(t-.55)/.45)**2; b = -.0215 - .0135*math.sin(math.pi*.5*min(t/.72,1))**1.4 + .0675*max(0,(t-.72)/.28)**1.7
    return (d + b) / 2, (d - b) / 2
sec = []
for k in range(30):
    y = .079 + .447 * k / 29; m, h = perfil(y); fim = max(0, (k - 26) / 3)
    sec.append((y, m, .0074 * (1 - .45 * fim), max(h + .0062, .0060), 2.8))
b = [loft("corpo", sec, "couro", 32)]
m, h = perfil(.095); b.append(loft("boca", [(.0775,m,.0076,h+.0062,2.8),(.0785,m,.0100,h+.0084,2.8),(.112,m,.0100,h+.0086,2.8),(.113,m,.0084,h+.0072,2.8)], "couro", 32))
m, h = perfil(.47); m2, h2 = perfil(.524)
b.append(loft("ponteira", [(.462,m,.0062,h+.0072,2.8),(.463,m,.0080,h+.0088,2.8),(.500,perfil(.5)[0],.0072,perfil(.5)[1]+.0088,2.7),(.532,m2,.0046,.0085,2.4),(.534,m2,.0028,.0050,2.2)], "latao", 32))
b.append(malha("tala", [(-.0085,.175,-.021),(-.0085,.175,.021),(-.0118,.175,.021),(-.0118,.175,-.021),(-.0105,.066,-.020),(-.0105,.066,.020),(-.0138,.066,.020),(-.0138,.066,-.020)], [(k*4+i, k*4+(i+1)%4, k*4+4+(i+1)%4, k*4+4+i) for k in range(1) for i in range(4)]+[(0,1,2,3),(4,5,6,7)], "couro", .001)) # tala das costas, presa no coldre; para antes do cabo, para a mão fechar nele
for y0 in (.092, .150): # presilhas: sobem pelas costas da bainha até o cinto
    b.append(bloco("presilha", (-.0118, y0, -.030), (-.0082, y0 + .020, .030), "couro", .0012))
    for z in (-.022, .022):
        o = loft("tacha", [(-.0004,0,.0040,.0040,2),(.0016,0,.0024,.0024,2)], "latao", 12)
        for q in o.data.vertices: x, yy, zz = q.co; q.co = (.0092 + yy, y0 + .010 + x, z + zz)
        b.append(o)
for k in range(33): # costura do lado do fio
    y = .118 + k * .0103; m, h = perfil(y)
    b.append(bloco("ponto", (.0052, y, m - h - .0038), (.0074, y + .0055, m - h - .0022), "latao", 0))
for k in range(8): # estrela de oito pontas em tachas, como nos chapéus do cangaço
    a = math.pi * k / 4; m, h = perfil(.30)
    o = loft("estrela", [(-.0004,0,.0030,.0030,2),(.0014,0,.0018,.0018,2)], "latao", 10)
    for q in o.data.vertices: x, yy, zz = q.co; q.co = (.0074 + yy, .30 + .012 * math.cos(a) + x, m + .012 * math.sin(a) + zz)
    b.append(o)
junta("Bainha", b)
# desgaste (R: quinas e fio da lâmina) e sujeira (G: cantos fechados) por vértice, para o material
from mathutils.bvhtree import BVHTree
import random
random.seed(7)
dirs = []
while len(dirs) < 40:
    d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1)))
    if .1 < d.length < 1: dirs.append(d.normalized())
bpy.context.view_layer.update()
for o in list(bpy.data.objects):
    me = o.data; bvh = BVHTree.FromPolygons([q.co for q in me.vertices], [p.vertices for p in me.polygons])
    viz = [[] for _ in me.vertices]
    for e in me.edges: a, b = e.vertices; viz[a].append(b); viz[b].append(a)
    cor = me.color_attributes.new("Gasto", "FLOAT_COLOR", "POINT")
    for i, q in enumerate(me.vertices):
        n = q.normal; dobra = [max(0, (q.co - me.vertices[j].co).normalized().dot(n)) for j in viz[i]]
        quina = min(1, 1.7 * max(dobra, default=0)) if dobra else 0
        livre = [d for d in dirs if d.dot(n) > .1]; tapa = sum(bvh.ray_cast(q.co + n * .0006, d, .03)[0] is not None for d in livre) / max(1, len(livre))
        if o.name == "Peixeira" and q.co.y > .08: quina = 1 if abs(q.co.x) < .0004 else .1
        cor.data[i].color = (quina, 1 - .75 * tapa, 0, 1)
    me.color_attributes.active_color = cor
print("TRI", {o.name: sum(len(q.vertices)-2 for q in o.data.polygons) for o in bpy.data.objects})
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
