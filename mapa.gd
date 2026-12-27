extends Node3D
## Mapa da exploração em 3D: mesma grade e mesmas células de exploration.gd.
## Teste: godot -- --teste (percurso e colisão) | godot -- --capturas (salva PNGs)

const BOARD := Vector2i(16, 12)
const CELULA := 1.25 # 1 célula 2D na proporção do Lampião de 1,76 m
const START := Vector2i(1, 10)
# a porta abre para +Z (no 2D a célula era 14,3)
const ENTRADA := Vector2i(15, 4)
const PORTA := Vector2i(15, 3)
const Locomocao := preload("res://locomocao.gd")
const Ceu := preload("res://ceu.gd")
const Jogo := preload("res://jogo.gd")
const Potes := preload("res://potes.gd")
const Bebe := preload("res://bebe.gd")
const Armas := preload("res://armas.gd")
const Combate := preload("res://combate.gd")
const Impacto := preload("res://impacto.gd")
const Mandinga := preload("res://mandinga.gd")
const Magia := preload("res://magia.gd")
const Vegetacao := preload("res://vegetacao.gd")
const Ultra := preload("res://ultra.gd")
const Agua := preload("res://agua.gd")
const Luzes := preload("res://luzes.gd")
const Horizonte := preload("res://horizonte.gd")
const OMBRO := Vector3(0, 1.55, 0) # ponto do corpo em volta do qual a câmera gira
const DISTANCIA := 4.0 # m da câmera ao Lampião, com zoom 1
const HUD := -0.5 # m: baixa o quadro para o HUD não cobrir o Lampião
const ISO := Vector3(-0.672, PI / 4, 0) # ângulos da câmera isométrica
const ISO_LONGE := 18.0
const MOUSE := 0.003 # rad por pixel
const MARGEM := 4 # células andáveis além da grade do 2D, em cada lado
const FAIXAS := [1, 10] # linhas da grade livres para as bolas de graveto
# composição do entorno: célula: [forma, semente, escala]
const ENTORNO := {
	Vector2i(2, 4): ["mandacaru", 11, 1.1],
	Vector2i(3, 5): ["pedra", 26, 0.55],
	Vector2i(10, 0): ["mandacaru", 12, 0.95],
	Vector2i(11, -1): ["xique_xique", 21, 0.8],
	Vector2i(10, 11): ["pedra", 27, 0.8],
	Vector2i(-3, 7): ["mandacaru", 13, 0.85],
	Vector2i(18, 8): ["xique_xique", 22, 0.85],
	Vector2i(16, 13): ["mandacaru", 14, 0.9],
	Vector2i(19, -2): ["arbusto", 28, 0.9],
}
# raio do corpo de cada forma na escala 1, em metros
const RAIO := {"mandacaru": 0.42, "pedra": 0.5, "xique_xique": 0.45, "xique-xique": 0.42, "arbusto": 0.35, "arbusto-seco": 0.35, "cacto-jovem": 0.42, "pilar-taipa": 0.42}
# quanto do raio o pé ocupa; nas outras, 0,6
const PE := {"pedra": 1.35, "xique_xique": 1.2, "xique-xique": 1.1, "cacto-jovem": 1.2, "pilar-taipa": 0.95}
# monte de pedra em volta da porta
const MONTE := [Vector2i(15, 3), Vector2i(16, 3), Vector2i(17, 3), Vector2i(15, 2), Vector2i(16, 2), Vector2i(17, 2)]
# tipo: [textura, cor média linear dela]
const TEXTURAS := {
	"barro": ["clay_plaster", Color(0.169, 0.102, 0.045)],
	"pedra": ["sandstone_cracks", Color(0.643, 0.361, 0.179)],
	"madeira": ["weathered_planks", Color(0.082, 0.058, 0.044)],
	"ferro": ["ferro", Color(0.061, 0.041, 0.033)],
}
const VENTO := 2.6 # m/s, em +X
# célula: [arquivo em modelos/, altura em metros]; sem o arquivo, usa a malha de formas.gd
const PECAS := {
	Vector2i(6, 8): ["mandacaru", 2.3],
	Vector2i(5, 9): ["xique-xique", 0.9],
	Vector2i(9, 5): ["arbusto-seco", 1.5],
	Vector2i(5, 11): ["cacto-jovem", 1.0],
	Vector2i(12, 3): ["pilar-taipa", 1.8],
	Vector2i(15, 3): ["portal", 2.4],
}
var hero: CharacterBody3D
var anim: AnimationPlayer
var loco: Locomocao
var camera: Camera3D
var pivo: SpringArm3D # gira com o mouse e encurta só no chão
var tapam := {} # peça: caixa dela no mundo; some da vista quando fica entre a câmera e o Lampião
var modelo: Node3D
var bebe: Bebe
var armas: Armas
var combate: Combate
var impacto: Impacto
var mandinga: Mandinga
var vegetacao: Vegetacao
var agua: Agua
var luzes: Luzes
var horizonte: Horizonte
var escondida := false # cabeça fora da vista em primeira pessoa
var grade := AStarGrid2D.new()
var route: Array[Vector3] = []
var travado := 0
var folha: Node3D
var areia: Node3D
var bolas: Array[Node3D] = []
var ruidos: Dictionary = {}
var camera_segue := true
var giro := Vector3(-0.2, -PI / 4, 0) # terceira pessoa: começa atrás dele, olhando para o lado da porta
var isometrica := false # opção em Configurações > Vídeo
var em_iso := false
var ceu: Ceu
var jogo: Jogo


func is_road(c: Vector2i) -> bool:
	return (c.x <= 6 and c.y >= 9) or (c.x >= 4 and c.x <= 7 and c.y >= 6 and c.y <= 10) or (c.x >= 6 and c.x <= 12 and c.y >= 4 and c.y <= 7) or (c.x >= 10 and c.y >= 1 and c.y <= 5)


func mundo(c: Vector2i) -> Vector3:
	return Vector3(c.x, 0, c.y) * CELULA


func celula(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELULA), roundi(p.z / CELULA))


## Ruído fino compartilhado: [tom, relevo], os dois sem emenda e com mipmaps.
func grao_fino() -> Array:
	if not ruidos.has("grao"):
		var ruido := FastNoiseLite.new()
		ruido.frequency = 0.11
		ruido.fractal_octaves = 5
		ruido.fractal_gain = 0.6
		var par: Array[NoiseTexture2D] = []
		for relevo in [false, true]:
			var tex := NoiseTexture2D.new()
			tex.seamless = true
			tex.generate_mipmaps = true
			tex.noise = ruido
			tex.as_normal_map = relevo
			tex.bump_strength = 6.0
			par.append(tex)
		ruidos["grao"] = par
	return ruidos["grao"]


## Material com textura CC0 tingida; tipo: "barro", "pedra" ou "madeira". grao = repetições por metro.
func material(cor: Color, grao: float, relevo: float, tipo := "barro", desvio := 0.0) -> StandardMaterial3D:
	var t: Array = TEXTURAS[tipo]
	var base: String = "res://texturas/" + t[0]
	var media: Color = t[1]
	var c := cor.srgb_to_linear()
	var mat := StandardMaterial3D.new()
	mat.set_meta("tipo", tipo) # ultra.gd acha a altura por aqui
	mat.albedo_color = Color(c.r / media.r, c.g / media.g, c.b / media.b).linear_to_srgb()
	mat.albedo_texture = load(base + ("_diff.jpg" if tipo == "ferro" else "_cor.jpg")) # com sujeira e desgaste: texturas/materiais.py
	mat.vertex_color_use_as_albedo = true # oclusão das formas
	mat.normal_enabled = true
	mat.normal_texture = load(base + "_nor_gl.jpg")
	mat.normal_scale = relevo * 2.4
	mat.ao_enabled = true
	mat.ao_texture = load(base + "_uso.png")
	mat.ao_light_affect = 0.8
	mat.roughness_texture = mat.ao_texture
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	# sujeira e grão por cima da textura, em escala própria
	if not ruidos.has("sujeira"):
		var suja: NoiseTexture2D = grao_fino()[0].duplicate()
		suja.color_ramp = Gradient.new()
		suja.color_ramp.offsets = PackedFloat32Array([0.25, 0.75])
		suja.color_ramp.colors = PackedColorArray([Color(0.4, 0.35, 0.3, 0.3), Color(1, 1, 1, 0.1)])
		ruidos["sujeira"] = suja
	mat.detail_enabled = true
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	mat.detail_albedo = ruidos["sujeira"]
	if tipo in ["barro", "pedra"]: # grão de terra; na madeira e no ferro ele apaga o veio e a martelada
		mat.detail_normal = grao_fino()[1]
	mat.uv2_triplanar = true
	mat.uv2_scale = Vector3.ONE * 0.4
	mat.uv2_offset = Vector3(0, desvio * 3.0, 0)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * grao
	mat.uv1_offset = Vector3(desvio, 0, 0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


## Sombra de contato: disco escuro e macio no chão, para nada parecer colado.
func contato(pai: Node3D, pos: Vector3, raio: float) -> void:
	if not ruidos.has("contato"):
		var disco := PlaneMesh.new()
		disco.size = Vector2(2, 2)
		var mat := poeira(Color("140a06", 0.9))
		mat.albedo_texture = redondo()
		disco.material = mat
		ruidos["contato"] = disco
	objeto(pai, ruidos["contato"], pos + Vector3(0, 0.012, 0), raio).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func redondo() -> GradientTexture2D:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = Gradient.new()
	tex.gradient.set_color(0, Color.WHITE)
	tex.gradient.set_color(1, Color(1, 1, 1, 0))
	return tex


func rocha() -> StandardMaterial3D:
	return material(Color("8c6d4f"), 0.9, 0.8, "pedra")


func bloco(pai: Node3D, pos: Vector3, tamanho: Vector3, mat: Material, giro := Vector3.ZERO) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	malha.material = mat
	return objeto(pai, malha, pos, 1.0, giro)


## Bloco talhado, com cantos gastos.
func talha(pai: Node3D, pos: Vector3, tamanho: Vector3, mat: Material, giro := Vector3.ZERO, chanfro := 0.03, rugas := 0.012) -> void:
	objeto(pai, Formas.talhado(tamanho, pai.get_child_count(), chanfro, rugas), pos, 1.0, giro).material_override = mat


func objeto(pai: Node3D, malha: Mesh, pos: Vector3, escala := 1.0, giro := Vector3.ZERO) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position = pos
	no.rotation = giro
	no.scale = Vector3.ONE * escala
	pai.add_child(no)
	return no


func colisor(corpo: StaticBody3D, pos: Vector3, desenho: Shape3D) -> void:
	var forma := CollisionShape3D.new()
	forma.shape = desenho
	forma.position = pos
	corpo.add_child(forma)


func caixa(tamanho: Vector3) -> BoxShape3D:
	var forma := BoxShape3D.new()
	forma.size = tamanho
	return forma


func colisoes() -> void:
	var corpo := StaticBody3D.new()
	add_child(corpo)
	grade.region = Rect2i(-Vector2i.ONE * MARGEM, BOARD + Vector2i.ONE * MARGEM * 2)
	grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grade.update()
	var tam := Vector3(grade.region.size.x, 0, grade.region.size.y) * CELULA
	var meio := Vector3(BOARD.x - 1, 0, BOARD.y - 1) * CELULA / 2
	colisor(corpo, meio - Vector3(0, 0.5, 0), caixa(tam + Vector3(2, 1, 2)))
	# bordas invisíveis e peças em camada própria: seguram o Lampião, mas não a câmera
	var borda := StaticBody3D.new()
	borda.collision_layer = 2
	add_child(borda)
	for lado in [-1.0, 1.0]:
		colisor(borda, meio + Vector3(lado * (tam.x / 2 + 0.5), 1, 0), caixa(Vector3(1, 2, tam.z + 2)))
		colisor(borda, meio + Vector3(0, 1, lado * (tam.z / 2 + 0.5)), caixa(Vector3(tam.x + 2, 2, 1)))
	for c: Vector2i in MONTE:
		grade.set_point_solid(c)
		colisor(borda, mundo(c) + Vector3(0, 1, 0), caixa(Vector3(CELULA, 2, CELULA)))
	for c: Vector2i in PECAS.keys() + ENTORNO.keys():
		if c == PORTA:
			continue
		grade.set_point_solid(c)
		var d: Array = PECAS.get(c, ENTORNO.get(c))
		var tronco := CylinderShape3D.new()
		tronco.radius = clampf(RAIO[d[0]] * (d[2] if d.size() > 2 else 1.0), 0.28, 0.42)
		tronco.height = 2.0
		colisor(borda, mundo(c) + Vector3(0, 1, 0), tronco)


func limites(no: Node, base := Transform3D.IDENTITY) -> AABB:
	var t := base * (no as Node3D).transform if no is Node3D else base
	var total := AABB()
	if no is MeshInstance3D and no.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: # sem a sombra de contato
		total = t * (no as MeshInstance3D).get_aabb()
	for filho in no.get_children():
		var parte := limites(filho, t)
		if parte.size != Vector3.ZERO:
			total = parte if total.size == Vector3.ZERO else total.merge(parte)
	return total


func peca(c: Vector2i, nome: String, altura: float) -> void:
	var caminho := "res://modelos/%s.glb" % nome
	if not ResourceLoader.exists(caminho):
		match nome:
			"mandacaru": objeto(self, Formas.mandacaru(3), mundo(c))
			"xique-xique": objeto(self, Formas.xique_xique(5), mundo(c))
			"arbusto-seco": objeto(self, Formas.arbusto(4), mundo(c))
			"cacto-jovem": objeto(self, Formas.cacto_flor(1), mundo(c), 1.2)
			"pilar-taipa": pilar(mundo(c))
			"portal": portal(mundo(c))
		return
	var no: Node3D = load(caminho).instantiate()
	var caixa := limites(no)
	var escala := altura / caixa.size.y
	var centro := caixa.get_center()
	no.scale *= escala
	no.position = mundo(c) + Vector3(-centro.x, -caixa.position.y, -centro.z) * escala
	add_child(no)


func pilar(pos: Vector3) -> void:
	var no := Node3D.new()
	no.position = pos
	add_child(no)
	var madeira := material(Color("6e4c37"), 0.55, 0.8, "madeira")
	var corda := material(Color("a5854f"), 3.0, 0.6)
	talha(no, Vector3(0, 0.79, 0), Vector3(0.52, 1.58, 0.52), material(Color("9a7452"), 0.5, 0.8), Vector3.ZERO, 0.05, 0.03)
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.27, 0.27]:
			objeto(no, Formas.tronco(1.62, 0.065, int(x * 10 + z * 100)), Vector3(x, 0.81, z), 1.0, Vector3(0.015 * signf(z), x * 9.0, -0.02 * signf(x))).material_override = madeira
			for y: float in [0.42, 1.18]:
				for volta in 3:
					var laco := TorusMesh.new()
					laco.inner_radius = 0.062
					laco.outer_radius = 0.084
					laco.rings = 16
					laco.ring_segments = 6
					laco.material = corda
					objeto(no, laco, Vector3(x, y - 0.022 + volta * 0.022, z), 1.0, Vector3(0.12 * (volta - 1), 0, 0.1))
	# pau a pique: a taipa caiu e mostra a trama de varas nas duas faces vistas
	for lado in 2:
		var face := Node3D.new()
		face.rotation.y = lado * PI / 2
		no.add_child(face)
		for i in 4:
			objeto(face, Formas.tronco(0.62, 0.014, 50 + i), Vector3(-0.15 + i * 0.1, 0.8, 0.262), 1.0, Vector3(0, 0, 0.03 * (i % 3 - 1))).material_override = madeira
		for i in 4:
			objeto(face, Formas.tronco(0.46, 0.012, 60 + i), Vector3(0, 0.58 + i * 0.14, 0.278), 1.0, Vector3(0, 0, PI / 2 + 0.03 * (i % 3 - 1))).material_override = madeira
	for y: float in [0.42, 1.18]:
		for z: float in [-0.29, 0.29]:
			objeto(no, Formas.tronco(0.72, 0.032, 70 + int(y * 10 + z * 10)), Vector3(0, y, z), 1.0, Vector3(0, 0, PI / 2 + 0.02)).material_override = madeira
			objeto(no, Formas.tronco(0.72, 0.032, 80 + int(y * 10 + z * 10)), Vector3(z, y + 0.03, 0), 1.0, Vector3(PI / 2, 0, 0)).material_override = madeira
	for i in 5:
		talha(no, Vector3(-0.32 + i * 0.16, 1.67 + 0.008 * (i % 2), 0.015 * (i % 3 - 1)), Vector3(0.15, 0.045, 0.82), madeira, Vector3(0.02, 0.02 * (i % 3 - 1), -0.015), 0.012, 0.008)
	bloco(no, Vector3(0, 1.32, 0.34), Vector3(0.012, 0.5, 0.012), madeira)
	for i in 4:
		var conta := SphereMesh.new()
		conta.radius = 0.07 if i == 0 else 0.028
		conta.height = conta.radius * 2
		conta.material = brilho() if i == 0 else madeira
		objeto(no, conta, Vector3(0, 1.05 + (0.0 if i == 0 else 0.055 + i * 0.05), 0.345))


func brilho() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("2c6658")
	mat.emission_enabled = true
	mat.emission = Color("3a8f78")
	mat.emission_energy_multiplier = 0.08
	return mat


## Porta da masmorra: arco de pedra num monte de rochas; a folha abre quando o Lampião chega.
func portal(pos: Vector3) -> void:
	var no := Node3D.new()
	no.position = pos + Vector3(0.14, 0, 0)
	add_child(no)
	var pedra := material(Color("92724f"), 0.7, 0.9, "pedra")
	pedra.uv1_offset = Vector3(0.45, 0.3, 0.55)
	pedra.uv1_world_triplanar = true # senão todos os blocos repetem a mesma rachadura
	pedra.uv2_world_triplanar = true
	var sombra := material(Color("4a3b2e"), 0.6, 0.6, "pedra")
	for lado: int in [-1, 1]:
		for i in 5:
			var larg: float = 0.27 + 0.04 * ((i + lado) % 2)
			talha(no, Vector3(lado * 0.63, 0.22 + i * 0.44, 0.3), Vector3(larg, 0.435, 0.5), pedra, Vector3(0, 0.03 * (i % 3 - 1), 0))
			# parede lateral em fiadas desencontradas
			var corte := -0.28 if i % 2 else -0.46
			talha(no, Vector3(lado * 0.67, 0.22 + i * 0.44, (0.06 + corte) / 2), Vector3(0.2, 0.435, 0.06 - corte), pedra, Vector3(0, 0.02 * (i % 2), 0))
			talha(no, Vector3(lado * 0.67, 0.22 + i * 0.44, (corte - 0.82) / 2), Vector3(0.18, 0.435, corte + 0.82), pedra)
		# forro contínuo: o sol não vaza pelas juntas
		bloco(no, Vector3(lado * 0.56, 1.1, -0.35), Vector3(0.08, 2.2, 0.9), sombra)
	# verga de três pedras, com a do meio saliente
	for i: int in [-1, 0, 1]:
		talha(no, Vector3(i * 0.59, 2.4 + (0.03 if i == 0 else 0.0), 0.3 + (0.04 if i == 0 else 0.0)), Vector3(0.5 if i == 0 else 0.68, 0.42 if i == 0 else 0.36, 0.58), pedra, Vector3(0, 0, i * -0.012), 0.04)
	talha(no, Vector3(-0.3, 2.68, 0.27), Vector3(0.62, 0.14, 0.46), pedra, Vector3(0, 0.02, 0.01))
	talha(no, Vector3(0.33, 2.67, 0.28), Vector3(0.6, 0.12, 0.44), pedra, Vector3(0, -0.03, -0.02))
	for i in 3:
		talha(no, Vector3(-0.5 + i * 0.5, 2.29, -0.36), Vector3(0.49, 0.17, 0.92), pedra, Vector3(0, 0, 0.01 * (i - 1)))
	talha(no, Vector3(0, 0.0, 0.4), Vector3(1.42, 0.08, 0.5), pedra)
	bloco(no, Vector3(0, 2.43, 0.64), Vector3(0.13, 0.13, 0.03), brilho(), Vector3(0, 0, PI / 4))
	var escuro := StandardMaterial3D.new()
	escuro.albedo_color = Color("0c0806")
	escuro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bloco(no, Vector3(0, 1.1, -0.78), Vector3(1.1, 2.2, 0.04), escuro)
	folha = Node3D.new()
	folha.position = Vector3(0.49, 0, 0.34) # dobradiça à direita: aberta, a folha não tapa o vão para a câmera
	no.add_child(folha)
	var ferro := material(Color("4a443a"), 2.2, 0.5, "ferro")
	ferro.metallic = 0.35
	ferro.metallic_specular = 0.8
	for i in 5:
		talha(folha, Vector3(-0.1 - i * 0.196, 1.1 - 0.012 * (i % 2), 0), Vector3(0.187, 2.13, 0.08), material(Color("6f4a34"), 0.55, 0.9, "madeira", 0.055 + i / 9.0), Vector3.ZERO, 0.014, 0.007) # uma tábua da textura para cada tábua
	for y: float in [0.45, 1.65]:
		talha(folha, Vector3(-0.47, y, 0.052), Vector3(0.94, 0.1, 0.03), ferro, Vector3.ZERO, 0.008, 0.003)
		for i in 5:
			var cravo := SphereMesh.new()
			cravo.radius = 0.02
			cravo.height = 0.032
			cravo.radial_segments = 10
			cravo.rings = 5
			cravo.material = ferro
			objeto(folha, cravo, Vector3(-0.1 - i * 0.196, y, 0.07))
	var chapa := CylinderMesh.new()
	chapa.top_radius = 0.045
	chapa.bottom_radius = 0.05
	chapa.height = 0.02
	chapa.material = ferro
	objeto(folha, chapa, Vector3(-0.82, 1.12, 0.05), 1.0, Vector3(PI / 2, 0, 0))
	var argola := TorusMesh.new()
	argola.inner_radius = 0.05
	argola.outer_radius = 0.075
	argola.material = ferro
	objeto(folha, argola, Vector3(-0.82, 1.06, 0.075), 1.0, Vector3(PI / 2 - 0.15, 0, 0))
	var pele := rocha()
	for r: Array in [[1.45, 0.65, -0.3, 1.7], [0.35, 1.05, -1.4, 1.9], [2.15, 0.25, -0.25, 1.0], [1.5, 0.8, -1.2, 1.5], [1.05, 0.1, 0.42, 0.42], [1.75, 0.08, 0.5, 0.34], [2.6, 0.08, 0.1, 0.4], [-0.75, 0.1, -0.95, 0.5]]:
		objeto(no, Formas.pedra(int(r[0] * 10) + 20, 64, 36) if r[3] > 0.9 else Formas.pedra(int(r[0] * 10) + 20), Vector3(r[0], r[1], r[2]), r[3]).material_override = pele
	contato(no, Vector3(0.9, 0, -0.3), 2.3)


func chao() -> ShaderMaterial:
	var img := Image.create(BOARD.x + 4, BOARD.y + 4, false, Image.FORMAT_L8)
	for y in BOARD.y:
		for x in BOARD.x:
			if is_road(Vector2i(x, y)):
				img.set_pixel(x + 2, y + 2, Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://chao.gdshader")
	mat.set_shader_parameter("caminho", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("terra_a", Color("5f432e"))
	mat.set_shader_parameter("terra_b", Color("6f513a"))
	mat.set_shader_parameter("areia_a", Color("8a6e50"))
	mat.set_shader_parameter("areia_b", Color("775d43"))
	mat.set_shader_parameter("area", Vector4(-MARGEM - 0.5, -MARGEM - 0.5, BOARD.x + MARGEM - 0.5, BOARD.y + MARGEM - 0.5) * CELULA)
	for t: Array in [["barro", "mud_cracked_dry_03"], ["areia", "Ground093C"]]:
		mat.set_shader_parameter(t[0] + "_cor", load("res://texturas/%s_diff.jpg" % t[1]))
		mat.set_shader_parameter(t[0] + "_normal", load("res://texturas/%s_nor_gl.jpg" % t[1]))
	mat.set_shader_parameter("grao", grao_fino()[0])
	mat.set_shader_parameter("sorteio", preload("res://texturas/sorteio.res"))
	mat.set_shader_parameter("grao_normal", grao_fino()[1])
	mat.set_shader_parameter("barro_arm", preload("res://texturas/mud_cracked_dry_03_arm.jpg"))
	mat.set_shader_parameter("barro_bri", preload("res://texturas/mud_cracked_dry_03_bri.png"))
	mat.set_shader_parameter("areia_bri", preload("res://texturas/Ground093C_bri.png"))
	mat.set_shader_parameter("barro_media", Vector3(0.634, 0.403, 0.226))
	mat.set_shader_parameter("areia_media", Vector3(0.6, 0.48, 0.293))
	var plano := PlaneMesh.new()
	plano.size = Vector2(300, 300) # até a névoa do horizonte
	plano.material = mat
	objeto(self, plano, mundo(Vector2i(8, 6)))
	return mat


func entorno() -> void:
	var formas := Formas.new()
	for c: Vector2i in ENTORNO:
		var d: Array = ENTORNO[c]
		var no := objeto(self, formas.call(d[0], d[1]), mundo(c), d[2], Vector3(0, d[1] * 1.7, 0))
		if d[0] == "pedra":
			no.material_override = rocha()
		tapam[no] = limites(no)
	# pedrisco só no pé das peças
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 7
	var pedrisco := Formas.pedrisco(31)
	pedrisco.surface_set_material(0, rocha())
	var pes: Array = PECAS.keys() + ENTORNO.keys()
	var locais: Array[Transform3D] = []
	for i in pes.size() * 7:
		var c: Vector2i = pes[i / 7]
		if i % 7 == 0:
			contato(self, mundo(c), 0.62 if PECAS.get(c, ENTORNO.get(c))[0] in ["pedra", "pilar-taipa"] else 0.42)
		var lugar := mundo(c) + Vector3.RIGHT.rotated(Vector3.UP, sorte.randf() * TAU) * sorte.randf_range(0.35, 0.95)
		var t := Transform3D(Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3.ONE * sorte.randf_range(0.04, 0.13)), lugar)
		if not no_pe(lugar):
			locais.append(t)
	setores(pedrisco, locais)
	# capim seco no pé de algumas peças
	locais.clear()
	for i in pes.size() * 2:
		var lugar := mundo(pes[i / 2]) + Vector3.RIGHT.rotated(Vector3.UP, sorte.randf() * TAU) * sorte.randf_range(0.3, 0.6)
		var t := Transform3D(Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3.ONE * sorte.randf_range(0.7, 1.2)), lugar)
		if not no_pe(lugar):
			locais.append(t)
	setores(Formas.capim(5), locais)


## Dentro do pé de alguma peça ou da poça: ali pedrinha e capim ficariam enterrados.
func no_pe(p: Vector3) -> bool:
	if Agua.dentro(p):
		return true
	for c: Vector2i in PECAS.keys() + ENTORNO.keys():
		var d: Array = PECAS.get(c, ENTORNO.get(c))
		if p.distance_to(mundo(c)) < RAIO.get(d[0], 0.0) * (d[2] if d.size() > 2 else 1.0) * PE.get(d[0], 0.6):
			return true
	return p.x > mundo(PORTA).x - 0.75 and p.x < mundo(PORTA).x + 3.1 and absf(p.z - mundo(PORTA).z + 0.4) < 1.15


# Mantém a ordem dos sorteios e um único filho da raiz por espécie.
func setores(malha: Mesh, locais: Array[Transform3D]) -> void:
	var grupo := Node3D.new()
	add_child(grupo)
	var lotes := {}
	for t in locais:
		var chave := Vector2i(int(t.origin.x >= BOARD.x * CELULA * 0.5), int(t.origin.z >= BOARD.y * CELULA * 0.5))
		if not lotes.has(chave):
			lotes[chave] = []
		lotes[chave].append(t)
	for lote: Array in lotes.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malha
		mm.instance_count = lote.size()
		for i in lote.size():
			mm.set_instance_transform(i, lote[i])
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		grupo.add_child(no)


func vento() -> void:
	for i in 2:
		var bola := objeto(self, Formas.bola_gravetos(40 + i), mundo(Vector2i(-2 + i * 9, FAIXAS[i])), 0.9)
		bolas.append(bola)
	areia = Node3D.new()
	add_child(areia)
	var risco := BoxMesh.new()
	risco.size = Vector3(0.24, 0.008, 0.008)
	risco.material = poeira(Color(0.55, 0.44, 0.32, 0.35))
	particulas(risco, 70, 2.2, 1.0, 5.0, 8.0)
	var nuvem := QuadMesh.new()
	nuvem.size = Vector2(3.4, 1.8)
	var mat := poeira(Color(0.45, 0.35, 0.25, 0.13))
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = redondo()
	nuvem.material = mat
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA # some perto da câmera
	mat.distance_fade_min_distance = 2.0
	mat.distance_fade_max_distance = 6.0
	particulas(nuvem, 16, 5.0, 0.4, 2.0, 3.2)


func poeira(cor: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	return mat


func particulas(malha: Mesh, quantas: int, vida: float, altura: float, v_min: float, v_max: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = malha
	p.amount = quantas
	p.lifetime = vida
	p.preprocess = vida
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(12, altura / 2, 12)
	p.position = Vector3(-v_min * vida * 0.5, altura / 2 + 0.05, 0)
	p.direction = Vector3.RIGHT
	p.spread = 4.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.color_ramp = Gradient.new()
	p.color_ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	p.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	areia.add_child(p)
	ceu.poeira.append(p)


func _process(delta: float) -> void:
	ceu.ilumina(Relogio.hora)
	if camera_segue:
		move_camera(delta)
	areia.position = Vector3(hero.position.x, 0, hero.position.z)
	vegetacao.passa()
	horizonte.pinta(Relogio.hora)
	luzes.acende(Relogio.hora)
	agua.reflete()
	var perto := celula(hero.position) == ENTRADA and jogo._is_dungeon_door_unlocked()
	folha.rotation.y = lerp_angle(folha.rotation.y, -1.4 if perto else 0.0, 1.0 - exp(-4.0 * delta))
	var agora := Time.get_ticks_msec() / 1000.0
	for i in bolas.size():
		var b := bolas[i]
		var falta := hero.position - b.position
		falta.y = 0
		if falta.length() < 0.6:
			b.position -= falta.normalized() * (0.6 - falta.length()) # empurrada pelas pernas dele
			if falta.x > 0:
				continue
		b.position.z = lerpf(b.position.z, FAIXAS[i] * CELULA, 1.0 - exp(-0.8 * delta))
		var passo := VENTO * (0.7 + 0.45 * sin(agora * 0.9 + i * 2.0)) * delta
		b.position.x += passo
		b.rotate(Vector3.BACK, -passo / 0.4)
		b.position.y = 0.38 + absf(sin(b.position.x * 1.3 + i)) * 0.16
		if b.position.x > (BOARD.x + MARGEM + 11) * CELULA:
			b.position.x = -(MARGEM + 11) * CELULA


func move_camera(delta: float) -> void:
	var geral := jogo.overview_enabled
	if em_iso != (isometrica or geral):
		muda_camera(not em_iso)
	var alvo := hero.get_global_transform_interpolated().origin
	if geral:
		alvo = mundo(Vector2i(7, 5))
	elif not em_iso:
		alvo += OMBRO
	pivo.position = pivo.position.lerp(alvo, 1.0 - exp(-(8.0 if em_iso else 16.0) * delta))
	pivo.rotation = ISO if em_iso else giro
	pivo.spring_length = ISO_LONGE if em_iso else DISTANCIA / jogo.user_zoom_level
	camera.size = 21.0 if geral else 9.0 * CELULA / jogo.user_zoom_level
	# tremor calculado pela câmera do 2D, em pixels
	camera.h_offset = jogo.camera.offset.x * 0.01
	camera.v_offset = jogo.camera.offset.y * 0.01 + (0.0 if em_iso else HUD)
	olho_na_mira(delta)
	destapa()
	# o cursor só fica preso para girar a câmera; Alt solta
	var solto := em_iso or jogo.tem_janela() or Input.is_key_pressed(KEY_ALT)
	var modo := Input.MOUSE_MODE_VISIBLE if solto else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != modo:
		Input.mouse_mode = modo


## Da terceira para a primeira pessoa e de volta: a câmera corre até o olho e a cabeça some, deixando a sombra.
func olho_na_mira(delta: float) -> void:
	combate.mira = 0.0 if em_iso else move_toward(combate.mira, float(combate.mirando), delta / Combate.TRANSICAO)
	var m := smoothstep(0.0, 1.0, combate.mira)
	camera.fov = lerpf(60.0, 46.0, m)
	if m > 0.0:
		var olho := hero.get_global_transform_interpolated().origin + Vector3(0, 1.62, 0) - Basis(Vector3.UP, giro.y).z * 0.12
		pivo.position = pivo.position.lerp(olho, m)
		pivo.spring_length *= 1.0 - m
		camera.v_offset *= 1.0 - m
	if escondida != (m > 0.4):
		escondida = not escondida
		for nome: String in ["Cabeca", "Barba", "Chapeu"]:
			modelo.find_child(nome, true, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if escondida else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Peça na frente do Lampião ou em volta da câmera some e deixa só a sombra.
func destapa() -> void:
	var olho := camera.get_camera_transform().origin # conta o deslocamento do HUD
	var peito := hero.get_global_transform_interpolated().origin + Vector3(0, 0.9, 0)
	for no: Node3D in tapam:
		var caixa: AABB = tapam[no]
		var some := not em_iso and not escondida and (caixa.grow(0.2).has_point(olho) or caixa.intersects_segment(olho, peito) != null)
		if no.get_meta("some", false) == some:
			continue
		no.set_meta("some", some)
		for m: GeometryInstance3D in no.find_children("*", "GeometryInstance3D", true, false) + ([no] if no is GeometryInstance3D else []):
			if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if some else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func muda_camera(iso: bool) -> void:
	em_iso = iso
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if iso else Camera3D.PROJECTION_PERSPECTIVE
	camera.far = 40.0 if iso else 200.0 # na ortográfica define o alcance e a nitidez da sombra
	pivo.collision_mask = 0 if iso else 1
	pivo.rotation = ISO if iso else giro
	pivo.spring_length = ISO_LONGE if iso else DISTANCIA
	pivo.position = hero.position + (Vector3.ZERO if iso else OMBRO)
	camera.v_offset = 0.0 if iso else HUD
	ceu.camera_isometrica(iso)


## Pausado, este nó não roda: solta o cursor para os menus.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	ceu = Ceu.new()
	add_child(ceu)
	colisoes()
	var solo := chao()
	entorno()
	for c: Vector2i in PECAS:
		peca(c, PECAS[c][0], PECAS[c][1])
		tapam[get_child(-1)] = limites(get_child(-1))
	Formas.sombrear(self, solo)
	vento()

	hero = CharacterBody3D.new()
	hero.collision_mask = 3
	var forma := CollisionShape3D.new()
	forma.shape = CapsuleShape3D.new()
	forma.shape.radius = 0.2
	forma.shape.height = 1.76
	forma.position.y = 0.88
	hero.add_child(forma)
	modelo = load("res://modelos/lampiao-v18.glb").instantiate()
	hero.add_child(modelo)
	var alternativo := modelo.find_child("Chapeu_Cangaceiro*", true, false)
	if alternativo:
		alternativo.hide()
	anim = modelo.find_child("AnimationPlayer", true, false)
	Potes.espelha(modelo, anim)
	loco = Locomocao.new(hero, anim)
	hero.position = mundo(START)
	hero.rotation.y = PI * 3 / 4
	contato(hero, Vector3.ZERO, 0.42)
	add_child(hero)
	armas = Armas.new()
	armas.mapa = self
	bebe = Bebe.new()
	modelo.find_children("*", "Skeleton3D", true, false)[0].add_child(bebe)

	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		m.layers = 3 # recebe também a luz fraca da câmera
	pivo = SpringArm3D.new()
	pivo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # segue o corpo já interpolado
	pivo.spring_length = DISTANCIA
	pivo.margin = 0.1
	pivo.add_excluded_object(hero.get_rid())
	add_child(pivo)
	camera = Camera3D.new()
	camera.fov = 60.0
	pivo.add_child(camera)
	camera.add_child(ceu.frente)
	muda_camera(false)

	var regras: Node = load("res://scenes/exploracao_2d.tscn").instantiate()
	regras.set_script(Jogo)
	jogo = regras
	jogo.mapa = self
	add_child(jogo)
	combate = Combate.new(self, jogo)
	impacto = Impacto.new()
	impacto.mapa = self
	add_child(impacto)
	vegetacao = Vegetacao.new(self)
	horizonte = Horizonte.new(self)
	add_child(horizonte)
	luzes = Luzes.new(self)
	add_child(luzes)
	agua = Agua.new(self)
	add_child(agua)
	var ultra := Ultra.new()
	ultra.mapa = self
	add_child(ultra)
	modelo.find_children("*", "Skeleton3D", true, false)[0].add_child(armas)
	mandinga = Mandinga.new(self, jogo)
	mandinga.gesto = Magia.new()
	armas.add_sibling(mandinga.gesto) # depois das armas: a mão da magia vale por cima
	add_child(mandinga)
	leva_para(Jogo.para_3d(jogo.player_anchor.position))

	if "--teste" in OS.get_cmdline_user_args():
		testar()
	elif "--capturas" in OS.get_cmdline_user_args():
		capturar()


func leva_para(ponto: Vector3) -> void:
	route.clear()
	bebe.cancela()
	hero.position = ponto
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()
	loco.rapidez = 0.0
	loco.esquiva = 0.0
	loco.toca("parado", 0.0, 0.0)
	pivo.position = ponto + (Vector3.ZERO if em_iso else OMBRO)


## Vira para o alvo; parado, golpeia. Andando, só vira o combate para os números.
func ataca(alvo: Vector3, corpo_a_corpo: bool) -> void:
	if loco.rapidez > 0.0:
		return
	var falta := alvo - hero.position
	var vira := angle_difference(hero.rotation.y, atan2(falta.x, falta.z))
	create_tween().tween_property(hero, "rotation:y", hero.rotation.y + vira, 0.12)
	combate.comeca_golpe()


## Mouse gira a câmera em terceira pessoa. H adianta uma hora, para conferir a luz.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		gira_camera(event.screen_relative)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		Relogio.avanca(1.0)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clica(event.position)


func clica(ponto: Vector2) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not jogo.pode_andar():
		return
	var origem := camera.project_ray_origin(ponto)
	var raio := camera.project_ray_normal(ponto)
	# clique na folha ou no arco da porta: testa o plano dela antes do chão
	var na_porta := origem + raio * (mundo(PORTA).z + 0.34 - origem.z) / raio.z
	if raio.z < 0.0 and origem.z > mundo(PORTA).z + 0.34 and absf(na_porta.x - mundo(PORTA).x - 0.14) < 0.85 and na_porta.y > 0.0 and na_porta.y < 2.7:
		ir_para(mundo(ENTRADA))
	elif raio.y < 0.0: # no céu não há chão
		ir_para(origem - raio * origem.y / raio.y)


func gira_camera(mexeu: Vector2) -> void:
	mexeu *= lerpf(MOUSE, MOUSE * 0.6, combate.mira) # mais fino na mira
	giro.y = wrapf(giro.y - mexeu.x, -PI, PI)
	giro.x = clampf(giro.x - mexeu.y, -1.1, 0.35)


func aberta(c: Vector2i) -> bool:
	return grade.region.has_point(c) and not grade.is_point_solid(c)


func reta_livre(de: Vector3, ate: Vector3) -> bool:
	var n := ceili(de.distance_to(ate) / 0.1)
	for i in n + 1:
		if not aberta(celula(de.lerp(ate, float(i) / maxi(n, 1)))):
			return false
	return true


## Célula aberta mais próxima: dá para encostar num cacto e ficar no canto da célula dele.
func celula_aberta(p: Vector3) -> Vector2i:
	var c := celula(p)
	if aberta(c):
		return c
	var melhor := c
	for y in range(-2, 3):
		for x in range(-2, 3):
			var n := c + Vector2i(x, y)
			if aberta(n) and (melhor == c or mundo(n).distance_squared_to(p) < mundo(melhor).distance_squared_to(p)):
				melhor = n
	return melhor


## Caminho pela grade, encurtado em linhas retas onde não há obstáculo.
func ir_para(ponto: Vector3) -> void:
	ponto.y = 0
	var lim := Rect2(grade.region.position, grade.region.size - Vector2i.ONE)
	ponto.x = clampf(ponto.x, lim.position.x * CELULA, lim.end.x * CELULA)
	ponto.z = clampf(ponto.z, lim.position.y * CELULA, lim.end.y * CELULA)
	if celula(ponto) == PORTA:
		ponto = mundo(ENTRADA)
	var fim := celula_aberta(ponto)
	if fim != celula(ponto):
		ponto = mundo(fim)
	if not aberta(fim):
		return
	# longe do vizinho bloqueado, senão o corpo não alcança o ponto
	var meio := mundo(fim)
	for d: Vector2i in GridRules.FOUR_DIRECTIONS:
		if not aberta(fim + d):
			if d.x != 0 and (ponto.x - meio.x) * d.x > 0.4:
				ponto.x = meio.x + d.x * 0.4
			if d.y != 0 and (ponto.z - meio.z) * d.y > 0.4:
				ponto.z = meio.z + d.y * 0.4
	var pontos: Array[Vector3] = []
	for c in grade.get_id_path(celula_aberta(hero.position), fim):
		pontos.append(mundo(c))
	if pontos.is_empty():
		return
	pontos[-1] = ponto
	route.clear()
	travado = 0
	var de := Vector3(hero.position.x, 0, hero.position.z)
	var i := 0
	while i < pontos.size():
		while i + 1 < pontos.size() and reta_livre(de, pontos[i + 1]):
			i += 1
		de = pontos[i]
		route.append(de)
		i += 1


func _physics_process(delta: float) -> void:
	var tecla := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if not jogo.pode_andar():
		tecla = Vector2.ZERO
		route.clear()
	tecla = tecla.rotated(-(ISO.y if em_iso else giro.y)) # W é para onde a câmera olha
	loco.fator = GameState.get_player_movement_speed(Jogo.PLAYER_SPEED) / Jogo.PLAYER_SPEED * mandinga.lampiao_ritmo()
	combate.passo(delta, tecla)
	loco.passo(delta, tecla, Input.is_physical_key_pressed(KEY_SHIFT), route, combate.rumo())
	jogo.andou(hero.position)
	var real := hero.get_real_velocity()
	travado = travado + 1 if not route.is_empty() and Vector2(real.x, real.z).length() < 0.3 else 0
	if travado > 20:
		route.clear()


func testar() -> void:
	var falhas := 0
	jogo.capanga_active = false # o combate tem teste próprio: teste_jogo.gd
	var cantos := [Vector2i(0, 0), Vector2i(15, 11), Vector2i(-4, -4), Vector2i(19, 15), PORTA, Vector2i(14, 1), START]
	for destino: Vector2i in cantos:
		var alvo := ENTRADA if destino == PORTA else destino
		ir_para(mundo(destino))
		for i in 1800:
			await get_tree().physics_frame
			if route.is_empty():
				break
		if Vector2(hero.position.x, hero.position.z).distance_to(Vector2(alvo.x, alvo.y) * CELULA) > 0.1 or absf(hero.position.y) > 0.05:
			falhas += 1
			printerr("FALHA percurso ", destino, " parou em ", hero.position)
	# encostado no canto da célula de um cacto, o clique ainda funciona
	hero.position = mundo(Vector2i(6, 8)) + Vector3(0.45, 0, 0.45)
	ir_para(mundo(START))
	if route.is_empty():
		falhas += 1
		printerr("FALHA preso no canto")
	route.clear()
	# clique na folha da porta e clique colado num obstáculo
	hero.position = mundo(START)
	enquadra(mundo(ENTRADA) + OMBRO, 0.0, -0.2)
	for i in 3:
		await get_tree().physics_frame
	var clique := camera.unproject_position(mundo(PORTA) + Vector3(0.14, 1.1, 0.34))
	clica(clique)
	if route.is_empty() or celula(route[-1]) != ENTRADA:
		falhas += 1
		printerr("FALHA clique na porta ", route)
	ir_para(mundo(Vector2i(14, 3)) + Vector3(0.6, 0, 0))
	if route.is_empty() or route[-1].x > 14 * CELULA + 0.41:
		falhas += 1
		printerr("FALHA ponto inalcançável ", route)
	ir_para(Vector3(500, 0, 500))
	if route.is_empty() or celula(route[-1]) != Vector2i(19, 15):
		falhas += 1
		printerr("FALHA clique fora do mapa ", route)
	route.clear()
	clique = Vector2(get_viewport().get_visible_rect().size.x / 2, 2)
	pivo.rotation.x = 0.3
	clica(clique)
	if not route.is_empty():
		falhas += 1
		printerr("FALHA clique no céu ", route)
	# a câmera gira sem virar de ponta-cabeça
	giro = Vector3.ZERO
	gira_camera(Vector2(100, 90000))
	if not is_equal_approx(giro.x, -1.1) or not is_equal_approx(giro.y, -100 * MOUSE):
		falhas += 1
		printerr("FALHA giro da câmera ", giro)
	# toda célula aberta tem caminho a partir do início
	var livres := 0
	for y in range(grade.region.position.y, grade.region.end.y):
		for x in range(grade.region.position.x, grade.region.end.x):
			var c := Vector2i(x, y)
			if aberta(c):
				livres += 1
				if grade.get_id_path(START, c).is_empty():
					falhas += 1
					printerr("FALHA sem caminho ", c)
	print("células livres: ", livres, " de ", grade.region.get_area())
	# empurra contra cada obstáculo e contra as quatro bordas
	for c: Vector2i in PECAS.keys() + ENTORNO.keys() + MONTE:
		for d: Vector2i in GridRules.FOUR_DIRECTIONS:
			if not aberta(c + d):
				continue
			empurra(c + d, -d)
			if hero.position.distance_to(mundo(c)) < 0.45:
				falhas += 1
				printerr("FALHA colisão ", c)
	for d: Vector2i in GridRules.FOUR_DIRECTIONS:
		empurra(Vector2i(8, 12) if d.x == 0 else Vector2i(8, 10), d, 400)
		if not grade.region.has_point(celula(hero.position)):
			falhas += 1
			printerr("FALHA borda ", d)
	print("TESTE falhas=", falhas)
	get_tree().quit(falhas)


func empurra(de: Vector2i, d: Vector2i, quadros := 60) -> void:
	hero.position = mundo(de)
	for i in quadros:
		hero.velocity = Vector3(d.x, 0, d.y) * Locomocao.CORRER
		hero.move_and_slide()


func foto(nome: String) -> void:
	jogo._update_hud()
	for i in 45:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://capturas/%s.png" % nome)


func enquadra(alvo: Vector3, giro: float, altura: float, longe := DISTANCIA) -> void:
	camera_segue = false
	pivo.position = alvo
	pivo.rotation = Vector3(altura, giro, 0)
	pivo.spring_length = longe


func capturar() -> void:
	set_physics_process(false)
	jogo.set_physics_process(false)
	jogo.capanga.position = mundo(Vector2i(8, 6))
	anim.play("parado")
	Relogio.hora = 9.0
	for i in 60:
		await get_tree().process_frame
	enquadra(hero.position + OMBRO, -PI / 4, -0.2)
	await foto("jogo")
	hero.position = mundo(Vector2i(5, 8)) + Vector3(0, 0, 0.3)
	enquadra(hero.position + OMBRO, PI / 2, -0.15, 2.9)
	await foto("perto")
	hero.position = mundo(ENTRADA) + Vector3(0, 0, 1.6)
	hero.rotation.y = PI
	for h: float in [6.4, 12.0, 17.6, 18.1, 23.0]:
		Relogio.hora = h
		enquadra(hero.position + OMBRO, 0.25 if h != 6.4 else -PI / 2, -0.05)
		await foto("hora-%02d" % int(h) if h != 18.1 else "hora-18")
	Relogio.hora = 9.0
	hero.position = mundo(Vector2i(6, 7))
	muda_camera(true)
	pivo.rotation = ISO
	await foto("isometrica")
	camera.size = 21.0
	pivo.position = mundo(Vector2i(7, 5))
	await foto("mapa-inteiro")
	print("triângulos na vista do mapa inteiro: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
