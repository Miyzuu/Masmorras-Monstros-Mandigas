extends SkeletonModifier3D
## Carabina e peixeira do Lampião. Guardadas a tiracolo e na bainha do cinto; no ataque, na mira e na defesa vão para as mãos.
## Mexe nos braços por cima do clipe em curso, com o mesmo braço articulado de bebe.gd.

const SAQUE := 0.13 # s para a carabina chegar às mãos
const DESEMBAINHA := 0.46 # s: a mão vai à bainha, pega o cabo e volta
const SACA_CORTANDO := 0.42 # s: o mesmo caminho, mais rápido, quando o saque já é o golpe
const EMBAINHA := 0.6
const DEITA := 0.75 # rad que a bainha se deita no saque
const VIRA_FIO := 1.4
const ABRE_PONTA := -0.75
const COXA := 0.6 # quanto a bainha acompanha a perna; o resto é o quadril
# a tiracolo: do ombro esquerdo ao quadril direito, com o cano para baixo (no corpo parado, em metros)
const DESCE := Vector3(-0.537, -0.844, 0)
const NAS_COSTAS := Vector3(0.05, 1.28, -0.23)
const OMBRO_ESQ := Vector3(0.115, 1.42, 0)
const PRONTA := 3.0 # s com a arma na mão depois do ataque
const TIRO := 0.6 # s com a carabina apontada depois do tiro
# lugares das armas, com -Z para o cano ou a ponta e +Y para cima
const MIRA := Vector3(0, -0.0685, -0.19) # a massa de mira fica no centro da tela
# recarga: coronha junto às costelas, cano para cima e para a esquerda, janela virada para o rosto
static var RECARGA := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.65) * Basis(Vector3.BACK, 0.7), Vector3(0.08, -0.36, -0.22))
const SOLEIRA := Vector3(0, -0.06, 0.268) # fim da coronha, que encosta no ombro e serve de eixo
const ENCAIXE := Vector3(-0.105, 1.42, 0.091) # onde a soleira encosta: a cova do ombro, no corpo parado; segue o peito
const Golpes := preload("res://golpes.gd")
# Pegadas resolvidas com a malha da mão: cada dedo fecha até encostar na arma (assets/art/tools/pegadas/).
# x e y: eixos da mão no espaço da arma. O ponto `lugar` da arma encosta no ponto `palma` da mão.
# dedos: dobra em graus, da base para a ponta; no polegar, oposição e depois as três dobras.
const FACAO := {
	"x": Vector3(0, -0.5, 0.866), "y": Vector3(0, -0.866, -0.5), "lugar": Vector3(0, -0.001, 0.004), "palma": Vector3(0.006, 0.068, -0.0315),
	"dedos": {"indicador": [14, 70, 43], "medio": [48, 55, 52], "anelar": [56, 64, 39], "minimo": [45, 64, 39], "polegar": [50, 10, 15, 20]},
}
const CORONHA := {
	"x": Vector3(-0.08, -0.996, 0.035), "y": Vector3(-0.069, -0.029, -0.997), "lugar": Vector3(0, -0.034, 0.052), "palma": Vector3(0, 0.068, -0.0419),
	"dedos": {"indicador": [9, 4, 5], "medio": [61, 35, 60], "anelar": [80, 45, 55], "minimo": [79, 85, 58], "polegar": [-30, 10, 20, 5]},
}
const GUARDA_MAO := {
	"x": Vector3(-0.75, 0.204, -0.629), "y": Vector3(0.643, 0, -0.766), "lugar": Vector3(0, 0.030, -0.250), "palma": Vector3(0.004, 0.08, -0.0516),
	"dedos": {"indicador": [10, 14, 8], "medio": [29, 33, 45], "anelar": [43, 50, 30], "minimo": [50, 57, 35], "polegar": [50, 10, 0, 0]},
}
const APERTA := {"indicador": [22, 26, 16], "medio": [61, 35, 60], "anelar": [80, 45, 55], "minimo": [79, 85, 58], "polegar": [-30, 10, 20, 5]}
const SOLTA := {"indicador": [14, 20, 10], "medio": [18, 26, 14], "anelar": [22, 30, 16], "minimo": [26, 32, 18], "polegar": [10, 0, 10, 6]}
const SEGURA_BAINHA := {"indicador": [40, 50, 30], "medio": [44, 54, 32], "anelar": [48, 56, 34], "minimo": [50, 58, 36], "polegar": [40, 0, 15, 10]}
const PALMA := Vector3(0, 0.08, -0.036) # meio da mão livre
# seno do quanto o punho dobra: 26° para os lados e 58° para a frente e para trás
const DESVIO_MAX := 0.44
const DOBRA_MAX := 0.85
const DESLIZA := 0.44 # rad
const RETO := 0.14 # rad que o pulso ainda dobra ao puxar e guardar o facão; a lâmina acompanha o antebraço
# tiro: coice, alavanca para baixo e para cima (s depois do disparo)
const ALAVANCA := [0.26, 0.44, 0.52, 0.70]
const ABRE := 0.92 # rad
const EIXO := Vector3(0, -0.004, -0.112) # pino da alavanca

# escala em repetições por metro, no tamanho real da peça; `gasto` é a cor das quinas
const MATERIAIS := {
	"aco": {"textura": "aco", "escala": 4.0, "gasto": Vector3(0.50, 0.51, 0.52), "gasto_brilho": 0.28, "relevo": 0.6, "reflexo": 0.55},
	"latao": {"textura": "latao", "escala": 9.0, "gasto": Vector3(0.90, 0.72, 0.42), "gasto_brilho": 0.2, "relevo": 0.5, "reflexo": 0.6},
	"pano": {"textura": "pano", "escala": 8.0, "gasto": Vector3(0.60, 0.52, 0.40), "gasto_brilho": 0.9, "relevo": 1.0, "reflexo": 0.0},
	"lamina": {"textura": "lamina", "escala": 4.0, "gasto": Vector3(0.86, 0.86, 0.84), "gasto_brilho": 0.14, "relevo": 0.5, "reflexo": 0.7},
	"madeira": {"textura": "coronha", "escala": 6.0, "gasto": Vector3(0.52, 0.36, 0.22), "gasto_brilho": 0.6, "relevo": 0.8, "reflexo": 0.10},
	"couro": {"textura": "couro", "escala": 7.0, "gasto": Vector3(0.52, 0.36, 0.24), "gasto_brilho": 0.5, "relevo": 1.0, "reflexo": 0.05},
}

var mapa: Node3D
var feitos := {}
var osso: Skeleton3D
var carabina: Node3D
var peixeira: Node3D
var alavanca: Node3D
var capsula: MeshInstance3D
var voo := Vector3.ZERO # velocidade da cápsula
var voa := 0.0 # s que ela ainda aparece
var base := 0.0 # 0 em pé comum, 1 em postura de luta
var desvio := 0.0 # aparo no tempo certo
var bainha: Node3D
var fogo: MeshInstance3D
var po: CPUParticles3D
var saque := {"carabina": 0.0, "peixeira": 0.0} # 0 guardada, 1 na mão
var aponta := 0.0
var ergue := 0.0
var coice := 0.0
var choque := 0.0 # tranco ao segurar um golpe


func _ready() -> void:
	osso = get_skeleton()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # senão a arma chega atrasada na mão
	var pecas: Node3D = load("res://modelos/armas.glb").instantiate()
	add_child(pecas)
	carabina = pecas.get_node("Carabina")
	peixeira = pecas.get_node("Peixeira")
	alavanca = carabina.get_node("Alavanca")
	capsula = MeshInstance3D.new()
	capsula.mesh = CylinderMesh.new()
	capsula.mesh.top_radius = 0.0052
	capsula.mesh.bottom_radius = 0.0058
	capsula.mesh.height = 0.032
	capsula.mesh.radial_segments = 10
	capsula.mesh.material = StandardMaterial3D.new()
	capsula.mesh.material.albedo_color = Color("c9984a")
	capsula.mesh.material.metallic = 0.35
	capsula.mesh.material.roughness = 0.3
	capsula.top_level = true
	capsula.hide()
	add_child(capsula)
	bainha = pecas.get_node("Bainha")
	bandoleira(material("couro"))
	for no: MeshInstance3D in [carabina, alavanca, peixeira, bainha]:
		no.layers = 3
		for s in no.mesh.get_surface_count():
			var nome: String = no.mesh.surface_get_material(s).resource_name
			if MATERIAIS.has(nome):
				no.set_surface_override_material(s, material(nome))
	fogo = MeshInstance3D.new()
	fogo.mesh = QuadMesh.new()
	fogo.mesh.size = Vector2(0.2, 0.2)
	var luz := StandardMaterial3D.new()
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	luz.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	luz.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	luz.albedo_color = Color("ffbe5a")
	luz.albedo_texture = mapa.redondo()
	fogo.mesh.material = luz
	fogo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fogo.position = Vector3(0, 0.049, -0.72)
	fogo.hide()
	carabina.add_child(fogo)
	po = CPUParticles3D.new()
	po.emitting = false
	po.one_shot = true
	po.amount = 14
	po.lifetime = 0.7
	po.explosiveness = 0.8
	po.local_coords = false
	po.mesh = QuadMesh.new()
	po.mesh.size = Vector2(0.45, 0.45)
	var nevoa: StandardMaterial3D = mapa.poeira(Color(0.62, 0.48, 0.34, 0.4))
	nevoa.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	nevoa.albedo_texture = mapa.redondo()
	po.mesh.material = nevoa
	po.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	po.emission_sphere_radius = 0.2
	po.direction = Vector3.UP
	po.spread = 80.0
	po.gravity = Vector3(0.6, -0.3, 0)
	po.initial_velocity_min = 0.3
	po.initial_velocity_max = 0.9
	po.color_ramp = Gradient.new()
	po.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	po.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mapa.hero.add_child(po)
	po.position.y = 0.15


func material(nome: String) -> ShaderMaterial:
	if not feitos.has(nome):
		var m := ShaderMaterial.new()
		m.shader = preload("res://gasto.gdshader")
		var d: Dictionary = MATERIAIS[nome]
		for mapa_de: Array in [["cor_t", "_diff.jpg"], ["normal_t", "_nor_gl.jpg"], ["uso_t", "_uso.png"]]:
			m.set_shader_parameter(mapa_de[0], load("res://texturas/" + d["textura"] + mapa_de[1]))
		for p: String in d:
			if p != "textura":
				m.set_shader_parameter(p, d[p])
		feitos[nome] = m
	return feitos[nome]


## O metal reflete o céu da hora: sem isso só brilharia onde o sol bate em cheio.
func _process(_delta: float) -> void:
	var ceu: Node3D = mapa.ceu
	for m: ShaderMaterial in feitos.values():
		m.set_shader_parameter("ceu_alto", ceu.pintura.sky_top_color)
		m.set_shader_parameter("ceu_baixo", ceu.pintura.sky_horizon_color)


func poeira() -> void:
	po.restart()


func tiro() -> void:
	coice = 1.0
	fogo.rotation.z = randf() * TAU
	fogo.show()


## Boca do cano, no mundo.
func boca() -> Vector3:
	return fogo.global_position


func _process_modification_with_delta(delta: float) -> void:
	var c: RefCounted = mapa.combate
	var rifle: bool = mapa.jogo.current_weapon == mapa.jogo.Weapon.RIFLE
	var recarrega: bool = mapa.jogo.is_reloading and rifle
	var usa: bool = (c.mirando or c.defendendo or c.golpe < PRONTA or recarrega) and not mapa.bebe.active and mapa.loco.esquiva <= 0.0
	saque.carabina = move_toward(saque.carabina, float(usa and rifle), delta / SAQUE)
	# trocou de arma: guarda depressa; golpe pedido com ela na bainha: saca mais rápido
	saque.peixeira = move_toward(saque.peixeira, float(usa and not rifle), delta / (SACA_CORTANDO if c.golpe < 0.6 and c.qual == Golpes.DA_BAINHA else SAQUE if (usa and rifle) or c.golpe < 0.3 else DESEMBAINHA if usa else EMBAINHA))
	aponta = move_toward(aponta, float((c.golpe < TIRO or c.mirando) and not recarrega), delta / 0.14)
	ergue = move_toward(ergue, float(c.defendendo), delta / 0.12)
	coice = move_toward(coice, 0.0, delta / 0.24)
	choque = move_toward(choque, 0.0, delta / 0.22)
	desvio = move_toward(desvio, 0.0, delta / 0.32)
	base = move_toward(base, float(usa and mapa.loco.rapidez < 0.05), delta / 0.18)
	if coice < 0.75:
		fogo.hide()
	voa_capsula(delta)
	esquiva()
	postura()
	poe_peixeira(c) # vira o tronco: vem antes de pendurar a carabina nele
	poe_carabina(c)


## Lugar da bainha: no coldre esquerdo do cinto, por baixo do sobretudo, com o cabo na abertura da frente e a ponta para trás.
## Medido em 25 poses para não sair pelo pano nem entrar na perna; gira em volta da junta da coxa.
func no_coldre() -> Transform3D:
	var q := osso.find_bone("quadril")
	var p := osso.find_bone("coxa_L")
	var gira_q := osso.get_bone_global_pose(q).basis * osso.get_bone_global_rest(q).basis.inverse()
	var gira_p := osso.get_bone_global_pose(p).basis * osso.get_bone_global_rest(p).basis.inverse()
	var gira := Basis(gira_q.get_rotation_quaternion().slerp(gira_p.get_rotation_quaternion(), COXA))
	var junta := Transform3D(gira, osso.get_bone_global_pose(p).origin) * Transform3D(Basis.IDENTITY, -osso.get_bone_global_rest(p).origin)
	return junta * Transform3D(Basis(Vector3.BACK, 0.112) * Basis(Vector3.UP, 0.283) * Basis(Vector3.RIGHT, -PI / 2 + 0.414), Vector3(0.2, 0.846, 0.055))


## Encolhe o corpo no meio da esquiva.
func esquiva() -> void:
	var t: float = mapa.loco.esquiva / mapa.loco.ESQUIVA
	if t > 0.0:
		vira("coluna_1", Vector3.RIGHT, 0.75 * sin(PI * t))


## Parado com a arma na mão: pés afastados, esquerdo à frente, joelhos dobrados e peso um pouco adiante.
func postura() -> void:
	var f := smoothstep(0.0, 1.0, base)
	if f <= 0.0:
		return
	var pes := {}
	for l: String in ["L", "R"]:
		pes[l] = osso.get_bone_global_pose(osso.find_bone("tornozelo_" + l))
	var q := osso.find_bone("quadril")
	var quadril := osso.get_bone_global_pose(q)
	quadril.origin += Vector3(0, -0.055, 0.015) * f
	osso.set_bone_global_pose(q, quadril)
	for l: String in ["L", "R"]:
		var pe: Transform3D = pes[l]
		var frente := 0.13 if l == "L" else -0.13
		pe.origin += Vector3(0.035 if l == "L" else -0.035, 0.05 * sin(PI * base) * float(base < 1.0), frente) * f
		pe.basis = Basis(Vector3.UP, (0.05 if l == "L" else -0.4) * f) * pe.basis
		perna(l, pe)


## Leva o tornozelo ao lugar dobrando o joelho para a frente do pé.
func perna(l: String, pe: Transform3D) -> void:
	var coxa := osso.find_bone("coxa_" + l)
	var canela := osso.find_bone("canela_" + l)
	var tornozelo := osso.find_bone("tornozelo_" + l)
	var a := osso.get_bone_global_pose(coxa)
	var cima := osso.get_bone_rest(canela).origin.length()
	var baixo := osso.get_bone_rest(tornozelo).origin.length()
	var falta := pe.origin - a.origin
	var d := clampf(falta.length(), 0.2, (cima + baixo) * 0.998)
	var reta := falta.normalized()
	var adiante := (Vector3(-0.35 if l == "R" else 0.1, 0, 1) - reta * reta.z).normalized()
	adiante = (adiante - reta * adiante.dot(reta)).normalized()
	var x := (cima * cima - baixo * baixo + d * d) / (2.0 * d)
	var joelho := reta * x + adiante * sqrt(maxf(cima * cima - x * x, 0.0))
	a.basis = Basis(Quaternion(a.basis.y.normalized(), joelho.normalized())) * a.basis
	osso.set_bone_global_pose(coxa, a)
	var b := osso.get_bone_global_pose(canela)
	b.basis = Basis(Quaternion(b.basis.y.normalized(), (reta * d - joelho).normalized())) * b.basis
	osso.set_bone_global_pose(canela, b)
	var t := osso.get_bone_global_pose(tornozelo)
	t.basis = pe.basis
	osso.set_bone_global_pose(tornozelo, t)


func vira(nome: String, eixo: Vector3, quanto: float) -> void:
	var i := osso.find_bone(nome)
	osso.set_bone_pose_rotation(i, osso.get_bone_pose_rotation(i) * Quaternion(eixo, quanto))


## Torce e inclina o tronco; o pescoço desfaz a torção e o rosto continua no alvo.
func tronco(giro: float, inclina: float) -> void:
	for par: Array in [["coluna_1", 0.3], ["coluna_2", 0.35], ["peito", 0.35]]:
		vira(par[0], Vector3.UP, giro * par[1])
		vira(par[0], Vector3.RIGHT, inclina * par[1])
	vira("pescoco", Vector3.UP, -giro * 0.5)
	vira("cabeca", Vector3.UP, -giro * 0.45)
	vira("cabeca", Vector3.RIGHT, -inclina * 0.7)


## Altura do olhar da câmera. Os limites evitam a arma dentro do corpo; na isométrica ele olha reto.
func altura() -> float:
	return 0.0 if mapa.em_iso else clampf(mapa.giro.x, -0.4, 0.25)


## O olho, sem inclinação, no espaço do esqueleto: x para a direita dele, z para trás. Desce com os joelhos.
func rosto() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.58 - 0.055 * smoothstep(0.0, 1.0, base), 0.1))


func poe_carabina(c: RefCounted) -> void:
	var f := smoothstep(0.0, 1.0, saque.carabina)
	var tiro_ha: float = c.golpe if mapa.jogo.current_weapon == mapa.jogo.Weapon.RIFLE else INF
	var abre := smoothstep(ALAVANCA[0], ALAVANCA[1], tiro_ha) * (1.0 - smoothstep(ALAVANCA[2], ALAVANCA[3], tiro_ha))
	alavanca.rotation.x = ABRE * abre
	if f > 0.0:
		# ombro esquerdo à frente, mais ainda ao apontar; o tronco acompanha a altura do olhar e a coronha não sai do ombro
		var a := f * lerpf(0.55, 1.0, aponta)
		tronco(-0.62 * a - 0.10 * coice * coice, (0.10 - 0.09 * coice * coice - 0.5 * altura() * aponta * (1.0 - c.mira)) * f)
		if c.mira < 1.0:
			vira("cabeca", Vector3.BACK, 0.22 * aponta * f * (1.0 - c.mira)) # encosta o rosto na coronha
			vira("cabeca", Vector3.RIGHT, 0.12 * aponta * f)
	var peito := osso.get_bone_global_pose(osso.find_bone("peito"))
	var deitada := Transform3D(Basis(Vector3.FORWARD, DESCE.cross(Vector3.BACK), -DESCE), NAS_COSTAS)
	var no_peito := peito * osso.get_bone_global_rest(osso.find_bone("peito")).affine_inverse()
	var costas := no_peito * deitada
	if f <= 0.0:
		carabina.transform = costas
		return
	var o := rosto()
	# o cano sobe no coice e baixa um pouco com a alavanca
	var tranco := Basis(Vector3.RIGHT, 0.085 * coice * coice - 0.05 * abre) * Basis(Vector3.BACK, -0.07 * abre)
	var descanso := o * Transform3D(Basis(Vector3.UP, 0.62) * Basis(Vector3.RIGHT, -0.5), Vector3(0.10, -0.38, -0.235))
	var no_ombro := Transform3D(o.basis * Basis(Vector3.RIGHT, altura()), no_peito * ENCAIXE) * Transform3D(tranco, Vector3(0, 0, -0.004 * coice * coice - 0.011 * abre)) * Transform3D(Basis.IDENTITY, -SOLEIRA)
	var na_mao := descanso.interpolate_with(no_ombro, smoothstep(0.0, 1.0, aponta))
	var poe := 0.0 # recarga: 0 na cartucheira, 1 na janela
	var recarga := 0.0
	if mapa.jogo.is_reloading:
		var falta: float = mapa.jogo.reload_remaining
		var total: float = mapa.jogo.RIFLE_RELOAD_DURATION
		recarga = smoothstep(0.0, 0.2, total - falta) * smoothstep(0.0, 0.2, falta)
		poe = 0.5 - 0.5 * cos(TAU * (total - falta) / (total / 3.0)) # três cartuchos
		na_mao = na_mao.interpolate_with(o * RECARGA, recarga)
	if c.mira > 0.0:
		var camera: Transform3D = osso.get_global_transform_interpolated().affine_inverse() * mapa.camera.get_camera_transform()
		na_mao = na_mao.interpolate_with(camera * Transform3D(Basis.IDENTITY, MIRA) * Transform3D(tranco, Vector3(0, 0.004, 0.03) * coice * coice), smoothstep(0.0, 1.0, c.mira) * (1.0 - 0.6 * recarga))
	carabina.transform = costas.interpolate_with(na_mao, f)
	# direita: o V entre polegar e indicador atrás da caixa, três dedos na alça e o indicador no guarda-mato.
	# Com a alavanca aberta a mão desce com ela, em volta do pino.
	var g := pega_de(CORONHA)
	var desce := Transform3D(Basis(Vector3.RIGHT, ABRE * 0.8 * abre), EIXO) * Transform3D(Basis.IDENTITY, -EIXO)
	g = carabina.transform * desce * g
	if recarga > 0.0:
		var na_janela := carabina.transform * Transform3D(eixos(Vector3(0.13, -0.97, 0.03), Vector3(-0.5, -0.1, -0.85)), Vector3(0.08, 0.024, -0.047))
		var na_cinta := o * Transform3D(eixos(Vector3.BACK, Vector3(0, -1, -0.2)), Vector3(0.29, -0.50, -0.04))
		g = g.interpolate_with(na_cinta.interpolate_with(na_janela, poe), recarga)
	g.basis = g.basis.orthonormalized()
	var dedos_d := mescla(mescla(CORONHA.dedos, APERTA, smoothstep(0.35, 1.0, coice)), SOLTA, maxf(abre * 0.35, recarga * 0.55))
	segura("R", g, Vector3(-1, -0.65, -0.3).lerp(Vector3(-1, 0.1, -0.4), recarga), f, dedos_d, CORONHA.palma, false)
	# esquerda: palma por baixo do guarda-mão, cotovelo debaixo da arma
	segura("L", carabina.transform * pega_de(GUARDA_MAO), Vector3(0.25, -1, 0), f, GUARDA_MAO.dedos, GUARDA_MAO.palma, false)


func poe_peixeira(c: RefCounted) -> void:
	var f: float = saque.peixeira
	var golpeia: float = c.golpe if mapa.jogo.current_weapon == mapa.jogo.Weapon.KNIFE else INF
	var fim := Golpes.duracao(c.qual)
	var corta: bool = c.qual == Golpes.DA_BAINHA and golpeia < fim # sai da bainha cortando
	var forca := (smoothstep(0.52, 0.74, f) if corta else smoothstep(0.6, 0.9, f)) * (1.0 - smoothstep(fim - 0.02, fim + 0.3, golpeia))
	var g := smoothstep(0.0, 1.0, ergue) * smoothstep(0.6, 0.9, f)
	var pega := pega_de(FACAO) # cabo na diagonal da palma, como num aperto de mão
	if c.qual != Golpes.DA_BAINHA: # o cabo escorrega na palma e a ponta segue a linha do braço
		pega.basis = Basis(Vector3.RIGHT, DESLIZA * smoothstep(0.02, 0.1, golpeia) * (1.0 - smoothstep(0.36, 0.56, golpeia))) * pega.basis
	var o := rosto()
	var pose: Array = []
	if forca > 0.0:
		pose = Golpes.golpe(c.qual, minf(golpeia, fim))
	if g > 0.0:
		var guarda := Golpes.entre(Golpes.pose(Golpes.DEFESA), Golpes.pose(Golpes.APARO), smoothstep(0.0, 1.0, sin(PI * minf(desvio * 1.15, 1.0))))
		guarda[0].origin += Vector3(0.0, 0.015, 0.09) * choque * choque
		guarda[2] -= 0.16 * choque * choque
		pose = guarda if pose.is_empty() else Golpes.entre(pose, guarda, g)
		forca = maxf(forca, g)
	if not pose.is_empty():
		tronco(pose[1] * forca, pose[2] * forca)
	var cinto := no_coldre()
	# no saque a mão esquerda pega a bainha e a deita, com o cabo para a frente e a ponta para trás, sob a aba do sobretudo
	var puxa := smoothstep(0.04, 0.3, f) * (1.0 - smoothstep(0.58, 0.85, f)) * (1.0 - g)
	var quadril := osso.get_bone_global_pose(osso.find_bone("quadril"))
	# vira o fio para fora, senão a mão só alcança o cabo com o pulso dobrado; ao sair, a ponta abre para a esquerda
	var abre := puxa * smoothstep(0.38, 0.6, f)
	cinto.basis = quadril.basis * Basis(Vector3.UP, ABRE_PONTA * abre) * Basis(Vector3.RIGHT, DEITA * puxa + 0.15 * abre) * quadril.basis.inverse() * cinto.basis * Basis(Vector3.BACK, VIRA_FIO * puxa)
	cinto.origin += quadril.basis * Vector3(0.0, 0.07, 0.10) * puxa
	bainha.transform = cinto
	if f <= 0.0:
		peixeira.transform = cinto
		return
	if not pose.is_empty():
		var alto := Transform3D(o.basis * Basis(Vector3.RIGHT, altura() * 0.6), o.origin)
		var l: Transform3D = alto * pose[0]
		segura("R", l * pega, o.basis * pose[4], forca, FACAO.dedos, FACAO.palma, false)
		segura("L", Transform3D(o.basis * eixos(Vector3(0.35, -0.75, 0.55), Vector3(0.35, 0.85, -0.4)), o * pose[3]), Vector3(0.45, -1, 0), forca, SOLTA)
	# a mão pega o cabo, puxa para cima e para a frente e só então volta ao movimento
	var vai := smoothstep(0.0, 0.35, f) * (1.0 - (smoothstep(0.55, 0.74, f) if corta else smoothstep(0.78, 1.0, f)))
	if vai > 0.0:
		# vira e inclina o tronco para o braço alcançar a bainha; o rosto fica no alvo
		var alcanca := vai * (1.0 - smoothstep(0.46, 0.76, f))
		for par: Array in [["coluna_1", Vector3.RIGHT, 0.24], ["coluna_1", Vector3.UP, 0.15], ["coluna_2", Vector3.UP, 0.4], ["peito", Vector3.UP, 0.35], ["pescoco", Vector3.UP, -0.4], ["cabeca", Vector3.UP, -0.35], ["cabeca", Vector3.RIGHT, -0.15]]:
			vira(par[0], par[1], par[2] * alcanca)
		var levanta := minf(1.0, 1.6 * puxa) # a aba sai antes da bainha e volta depois
		for par: Array in [["casaco_1_1_L", 1.0], ["casaco_2_1_L", 1.0], ["casaco_3_1_L", 1.0], ["casaco_4_1_L", 0.8], ["casaco_5_1_L", 0.4]]:
			var i := osso.find_bone(par[0])
			var aba := osso.get_bone_global_pose(i)
			aba.basis = quadril.basis * Basis(Vector3.BACK, 0.27 * levanta * par[1]) * Basis(Vector3.RIGHT, 0.9 * levanta * par[1]) * quadril.basis.inverse() * aba.basis
			osso.set_bone_global_pose(i, aba)
		segura("L", cinto * Transform3D(Basis(Vector3.BACK, -VIRA_FIO * puxa), Vector3.ZERO) * Transform3D(eixos(Vector3.BACK, Vector3.DOWN), Vector3(0.046, 0.01, -0.15)), Vector3(0.6, -0.3, -1), puxa, SEGURA_BAINHA)
		# palma para baixo e fio para fora: a ponta dá a volta pela esquerda até a frente sem dobrar o pulso
		var deitado := Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)
		var lado := quadril * Transform3D(deitado, Vector3(0.02, 0.2, 0.46))
		var frente := quadril * Transform3D(Basis(Vector3.UP, -0.8) * deitado, Vector3(-0.12, 0.14, 0.42))
		var fora := cinto * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.43)) # a lâmina inteira para fora, ainda alinhada com a bainha
		fora.origin += quadril.basis * Vector3(-0.03, 0, 0.02)
		var alvo := cinto.interpolate_with(fora, smoothstep(0.38, 0.6, f)).interpolate_with(lado, 0.0 if corta else smoothstep(0.56, 0.7, f)).interpolate_with(frente, 0.0 if corta else smoothstep(0.66, 0.82, f))
		segura("R", alvo.orthonormalized() * pega, Vector3(-0.9, -0.35, 0.6), vai, FACAO.dedos, FACAO.palma, false)
	endireita(smoothstep(0.54, 0.62, f))
	fecha("R", FACAO.dedos, smoothstep(0.2, 0.38, f))
	var mao := osso.get_bone_global_pose(osso.find_bone("mao_R"))
	var preso := Transform3D(mao.basis, mao * FACAO.palma) * pega.affine_inverse()
	peixeira.transform = cinto.interpolate_with(preso.orthonormalized(), smoothstep(0.38, 0.44, f))


## A cápsula vazia sai por cima quando a alavanca chega embaixo.
func voa_capsula(delta: float) -> void:
	var c: RefCounted = mapa.combate
	if mapa.jogo.current_weapon == mapa.jogo.Weapon.RIFLE and c.golpe >= ALAVANCA[1] and c.golpe - delta < ALAVANCA[1] and saque.carabina > 0.9:
		var t := carabina.global_transform
		capsula.global_transform = Transform3D(t.basis * Basis(Vector3.RIGHT, PI / 2), t * Vector3(0, 0.07, -0.12))
		voo = t.basis.x * 1.1 + Vector3.UP * 2.1 + t.basis.z * 0.4
		voa = 1.6
		capsula.show()
	if voa <= 0.0:
		return
	voa -= delta
	voo.y -= 9.8 * delta
	var p := capsula.global_position + voo * delta
	if p.y < 0.008: # quica uma vez e para
		p.y = 0.008
		voo = Vector3(voo.x * 0.35, absf(voo.y) * 0.25, voo.z * 0.35) if absf(voo.y) > 0.5 else Vector3.ZERO
	capsula.global_position = p
	if voo.length() > 0.3:
		capsula.rotate(Vector3(0.8, 0, 0.6), 18.0 * delta)
	if voa <= 0.0:
		capsula.hide()


## Correia de couro do ombro esquerdo ao quadril direito. Contorna a roupa no corte do plano da carabina
## e copia os pesos do ponto mais perto, para se mexer com o casaco.
func bandoleira(couro: Material) -> void:
	var lado := Vector3.BACK.cross(DESCE) # normal do plano do corte
	var pontos := PackedVector2Array() # x ao longo de DESCE, y para a frente
	var donos := [] # [ossos, pesos] de cada ponto
	for nome: String in ["Sobretudo", "Lampiao_Corpo"]:
		var a: Array = (mapa.modelo.find_child(nome, true, false) as MeshInstance3D).mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: int = a[Mesh.ARRAY_BONES].size() / v.size()
		var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in faces.size():
			var i := faces[k]
			var j := faces[k - 2 if k % 3 == 2 else k + 1]
			var di := (v[i] - OMBRO_ESQ).dot(lado)
			var dj := (v[j] - OMBRO_ESQ).dot(lado)
			if di * dj > 0.0 or di == dj:
				continue
			var p := v[i].lerp(v[j], di / (di - dj))
			if p.y < 0.88 or absf(p.x) > 0.24: # abaixo é a saia do casaco; ao lado, a manga
				continue
			var perto := i if absf(di) < absf(dj) else j
			pontos.append(Vector2((p - OMBRO_ESQ).dot(DESCE), p.z))
			donos.append([a[Mesh.ARRAY_BONES].slice(perto * n, perto * n + n), a[Mesh.ARRAY_WEIGHTS].slice(perto * n, perto * n + n)])
	var volta := Geometry2D.convex_hull(pontos)
	var malha := []
	malha.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normais := PackedVector3Array()
	var cores := PackedColorArray() # beirada um pouco gasta
	var ossos := PackedInt32Array()
	var pesos := PackedFloat32Array()
	var indices := PackedInt32Array()
	var total := 0.0
	for k in volta.size() - 1:
		total += volta[k].distance_to(volta[k + 1])
	const PASSOS := 72
	const CORTE := [Vector2(-0.017, 0.007), Vector2(-0.015, 0.0145), Vector2(0.015, 0.0145), Vector2(0.017, 0.007)] # largura e altura sobre a roupa
	for k in PASSOS:
		var c := ao_longo(volta, total * k / PASSOS)
		var tangente := (ao_longo(volta, total * fposmod(k + 1.0, PASSOS) / PASSOS) - ao_longo(volta, total * fposmod(k - 1.0, PASSOS) / PASSOS)).normalized()
		var fora := Vector2(tangente.y, -tangente.x)
		if fora.dot(c - Vector2(0.25, -0.02)) < 0.0:
			fora = -fora
		var dono := 0
		for i in pontos.size():
			if pontos[i].distance_squared_to(c) < pontos[dono].distance_squared_to(c):
				dono = i
		for q: Vector2 in CORTE:
			var r := c + fora * q.y
			vertices.append(OMBRO_ESQ + DESCE * r.x + Vector3(0, 0, r.y) + lado * q.x)
			normais.append((DESCE * fora.x + Vector3(0, 0, fora.y) + lado * signf(q.x) * (0.4 if q.y > 0.005 else 2.0)).normalized())
			cores.append(Color(0.75 if q.y < 0.01 else 0.05, 1.0, 0.0))
			ossos.append_array(donos[dono][0])
			pesos.append_array(donos[dono][1])
	for k in PASSOS:
		for q in 3:
			var a := k * 4 + q
			var b := (k + 1) % PASSOS * 4 + q
			for i: int in [a, b, a + 1, a + 1, b, b + 1]:
				indices.append(i)
	for par: Array in [[Mesh.ARRAY_VERTEX, vertices], [Mesh.ARRAY_NORMAL, normais], [Mesh.ARRAY_COLOR, cores], [Mesh.ARRAY_BONES, ossos], [Mesh.ARRAY_WEIGHTS, pesos], [Mesh.ARRAY_INDEX, indices]]:
		malha[par[0]] = par[1]
	var no := MeshInstance3D.new()
	no.name = "Bandoleira"
	no.mesh = ArrayMesh.new()
	no.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, malha, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	no.material_override = couro
	no.layers = 3
	var casaco: MeshInstance3D = mapa.modelo.find_child("Sobretudo", true, false)
	no.skin = casaco.skin
	casaco.get_parent().add_child(no)
	no.skeleton = casaco.skeleton


func ao_longo(volta: PackedVector2Array, quanto: float) -> Vector2:
	for k in volta.size() - 1:
		var trecho := volta[k].distance_to(volta[k + 1])
		if quanto <= trecho:
			return volta[k].lerp(volta[k + 1], quanto / maxf(trecho, 0.00001))
		quanto -= trecho
	return volta[-1]


## Eixos do osso da mão: `x` e para onde os dedos apontam, no espaço da arma.
func eixos(x: Vector3, dedos: Vector3) -> Basis:
	x = x.normalized()
	var y := (dedos - x * dedos.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## `pega`: mão no espaço do esqueleto, com a origem no meio da palma. Com `limita`, o punho não passa do que
## uma mão de verdade dobra, e a arma presa nela acompanha.
func segura(l: String, pega: Transform3D, cotovelo: Vector3, forca: float, dedos: Dictionary, palma := PALMA, limita := true) -> void:
	var fora := -1.0 if l == "R" else 1.0
	var antes := []
	for nome: String in ["braco_", "antebraco_", "mao_", "cotovelo_"]:
		antes.append(osso.get_bone_pose_rotation(osso.find_bone(nome + l)))
	mapa.bebe.braco(l, fora, pega.origin - pega.basis * palma, pega.basis, cotovelo, forca)
	for volta in (3 if limita else 0):
		# de onde vem o antebraço, visto da mão: x é o desvio para os lados, z é a dobra
		var f := osso.get_bone_global_pose(osso.find_bone("antebraco_" + l)).basis.y.normalized()
		var v := pega.basis.inverse() * f
		var pode := Vector3(clampf(v.x, -DESVIO_MAX, DESVIO_MAX), 0, clampf(v.z, -DOBRA_MAX, DOBRA_MAX))
		if v.y > 0.0 and is_equal_approx(pode.x, v.x) and is_equal_approx(pode.z, v.z):
			break
		pode.y = sqrt(maxf(0.05, 1.0 - pode.x * pode.x - pode.z * pode.z))
		pega.basis = Basis(Quaternion(pega.basis * pode.normalized(), f)) * pega.basis
		for i in 4:
			osso.set_bone_pose_rotation(osso.find_bone(["braco_", "antebraco_", "mao_", "cotovelo_"][i] + l), antes[i])
		mapa.bebe.braco(l, fora, pega.origin - pega.basis * palma, pega.basis, cotovelo, forca)
	fecha(l, dedos, forca)


## Alinha a mão direita com o antebraço.
func endireita(quanto: float) -> void:
	var i := osso.find_bone("mao_R")
	var mao := osso.get_bone_global_pose(i)
	var y := mao.basis.y.normalized()
	var f := osso.get_bone_global_pose(osso.find_bone("antebraco_R")).basis.y.normalized()
	var sobra := y.angle_to(f) - RETO
	if sobra > 0.0 and quanto > 0.0:
		mao.basis = Basis(y.cross(f).normalized(), sobra * quanto) * mao.basis
		osso.set_bone_global_pose(i, mao)


func mescla(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var r := {}
	for dedo: String in a:
		r[dedo] = []
		for i: int in a[dedo].size():
			r[dedo].append(lerpf(a[dedo][i], b[dedo][i], k))
	return r


func fecha(l: String, dedos: Dictionary, forca: float) -> void:
	var fora := -1.0 if l == "R" else 1.0
	for dedo: String in ["indicador", "medio", "anelar", "minimo"]:
		for junta in 3:
			mapa.bebe.dobra("%s_%d_%s" % [dedo, junta + 1, l], Vector3.RIGHT, -dedos[dedo][junta], forca)
	var p: Array = dedos["polegar"]
	var raiz := osso.find_bone("polegar_1_" + l)
	var oposto := Basis(Vector3(-0.3, fora * 0.65, -fora * 0.7).normalized(), deg_to_rad(p[0])) * Basis(Vector3.RIGHT, -deg_to_rad(p[1]))
	mapa.bebe.mistura(raiz, osso.get_bone_rest(raiz).basis * oposto, forca)
	mapa.bebe.dobra("polegar_2_" + l, Vector3.RIGHT, -p[2], forca)
	mapa.bebe.dobra("polegar_3_" + l, Vector3.RIGHT, -p[3], forca)


## A mão no espaço da arma, com a origem no ponto que encosta na palma.
func pega_de(p: Dictionary) -> Transform3D:
	return Transform3D(eixos(p.x, p.y), p.lugar)
