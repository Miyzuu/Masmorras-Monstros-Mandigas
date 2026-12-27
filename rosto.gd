extends Node
## Expressões do rosto do Lampião. As formas saem da própria malha, ao carregar, e seguem as
## unidades de ação do FACS; cada expressão combina algumas delas.
## Dano e ferimento vêm da vida; mirar, beber, atacar e atordoar são ligados por quem usa.

const FORMAS := [
	"fecha_D", "fecha_E", # AU43/46: pálpebra de cima, direita e esquerda dele
	"aperta", # AU6+7: pálpebra de baixo e bochecha
	"cenho", # AU4: testa franzida
	"aflito", # AU1: meio da sobrancelha sobe
	"nariz", # AU9+10: nariz e lábio de cima
	"abre", # AU26: queixo
	"estica", # AU20: cantos da boca para os lados
	"bico", # AU18: lábios à frente
	"cerra", # AU23+24: lábios apertados
]
# dor: 4, 6, 7, 9, 10 e 43 (Prkachin e Solomon). Raiva: 4, 7 e 23.
const EXPRESSOES := {
	"dano": {"fecha_D": 0.8, "fecha_E": 0.7, "aperta": 1.0, "cenho": 1.0, "nariz": 1.0, "estica": 1.0, "abre": 0.55},
	"ferido": {"fecha_D": 0.35, "fecha_E": 0.35, "aperta": 0.35, "cenho": 0.45, "aflito": 0.9, "nariz": 0.2, "estica": 0.45, "abre": 0.3},
	"bebendo": {"fecha_D": 0.9, "fecha_E": 0.9, "aflito": 0.25, "bico": 1.0},
	"mirando": {"fecha_E": 1.0, "fecha_D": 0.2, "aperta": 0.6, "cenho": 0.7, "cerra": 0.7},
	"atacando": {"aperta": 0.7, "cenho": 1.0, "nariz": 0.8, "estica": 0.7, "abre": 0.25},
	"atordoado": {"fecha_D": 0.6, "fecha_E": 0.45, "aflito": 0.7, "abre": 0.5},
}
const VIVA := 0.45 # abaixo desta parte da vida, aparece a dor
const DURA_DANO := 0.55
const OLHO := Vector3(0.0305, 1.5865, 0.06)
const BRANCO := Vector3(0.0369, 1.5826, 0.0747) # ponto mais claro do olho: dá a cor dos dentes
const LABIO := 1.5112 # altura da linha da boca
const CANTO := 0.0245 # meia largura da boca

static var prontas := {}

var pecas: Array[MeshInstance3D] = []
var valores := PackedFloat32Array()
var mirando := false
var bebendo := 0.0 # s que faltam
var atordoado := false
var dano := 0.0 # s que faltam
var atacando := 0.0 # s que faltam
var vida := -1
var tempo := 0.0
var pisca := 2.0


func _init() -> void:
	valores.resize(FORMAS.size())


## raiz: um modelo do Lampião. Troca a cabeça e a barba pelas versões com expressão.
func veste(raiz: Node3D) -> void:
	for nome: String in ["Cabeca", "Barba"]:
		var peca: MeshInstance3D = raiz.find_child(nome, true, false)
		if not prontas.has(nome):
			prontas[nome] = esculpe(peca.mesh, nome == "Cabeca")
		peca.mesh = prontas[nome]
		pecas.append(peca)


func _ready() -> void:
	GameState.equipment_changed.connect(esquece_vida)


## Tirar uma armadura baixa a vida máxima e corta a atual: isso não é dano.
func esquece_vida() -> void:
	vida = -1


func _process(delta: float) -> void:
	tempo += delta
	var agora := GameState.player_hp
	if vida >= 0 and agora < vida:
		dano = DURA_DANO
	vida = agora
	dano = maxf(0.0, dano - delta)
	atacando = maxf(0.0, atacando - delta)
	bebendo = maxf(0.0, bebendo - delta)
	var alvo := alvos()
	var passo := 1.0 - exp(-(28.0 if dano > DURA_DANO - 0.15 else 11.0) * delta)
	for i in FORMAS.size():
		valores[i] = lerpf(valores[i], alvo[i], passo)
	pisca -= delta
	if pisca < -0.16:
		pisca = randf_range(1.8, 5.0)
	mostra(valores, sin(clampf(-pisca / 0.16, 0.0, 1.0) * PI))


func alvos() -> PackedFloat32Array:
	var alvo := PackedFloat32Array()
	alvo.resize(FORMAS.size())
	var dor := clampf((VIVA - float(vida) / GameState.get_player_max_hp()) / (VIVA - 0.1), 0.0, 1.0)
	soma(alvo, "ferido", dor * (0.85 + 0.15 * sin(tempo * 3.4))) # ofega
	if dano > 0.0:
		troca(alvo, "dano")
	elif bebendo > 0.0:
		troca(alvo, "bebendo")
	elif atordoado:
		troca(alvo, "atordoado")
	elif atacando > 0.0:
		troca(alvo, "atacando")
	elif mirando:
		troca(alvo, "mirando")
	return alvo


func soma(alvo: PackedFloat32Array, nome: String, forca: float) -> void:
	for forma: String in EXPRESSOES[nome]:
		alvo[FORMAS.find(forma)] += EXPRESSOES[nome][forma] * forca


func troca(alvo: PackedFloat32Array, nome: String) -> void:
	alvo.fill(0.0)
	soma(alvo, nome, 1.0)


func mostra(forma: PackedFloat32Array, piscada := 0.0) -> void:
	# com soma exata 1, o peso da malha base zera e o Godot erra a luz no meio do rosto
	var total := 0.0
	for i in FORMAS.size():
		total += maxf(forma[i], piscada) if i < 2 else forma[i]
	var folga := 0.1 if absf(total - 1.0) < 0.05 else 0.0
	for peca in pecas:
		for i in FORMAS.size():
			peca.set_blend_shape_value(i, maxf(forma[i], piscada) if i < 2 else forma[i] + (folga if i == FORMAS.size() - 1 else 0.0))


static func esculpe(de: Mesh, pele: bool) -> ArrayMesh:
	var base := de.surface_get_arrays(0)
	var pontos: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = base[Mesh.ARRAY_NORMAL]
	var faces: PackedInt32Array = base[Mesh.ARRAY_INDEX]
	# vértices repetidos nas emendas da textura contam como um só
	var de_ponto := {}
	var solda := PackedInt32Array()
	solda.resize(pontos.size())
	for i in pontos.size():
		var chave := Vector3i((pontos[i] * 20000.0).round())
		solda[i] = de_ponto.get_or_add(chave, de_ponto.size())
	var globo := globos(pontos, faces, solda, de_ponto.size()) if pele else {}
	var lisas := calcula_normais(pontos, faces, solda, de_ponto.size())
	var nova := ArrayMesh.new()
	nova.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var antes := pontos.size()
	if pele:
		pontos = pontos.duplicate()
		normais = normais.duplicate()
		faces = faces.duplicate()
		boca(base, lisas, solda)
	var formas: Array[Array] = []
	for nome: String in FORMAS:
		nova.add_blend_shape(nome)
		var movidos := pontos.duplicate()
		for i in pontos.size():
			if pontos[i].z > 0.0 and pontos[i].y > 1.44 and not globo.has(solda[i]):
				movidos[i] += desloca(nome, pontos[i], lisas[solda[i]], pele)
		var novas := calcula_normais(movidos, faces, solda, de_ponto.size())
		var viradas := normais.duplicate()
		for i in pontos.size():
			if movidos[i] != pontos[i]:
				viradas[i] = (normais[i] + novas[solda[i]] - lisas[solda[i]]).normalized()
		var forma := []
		forma.resize(3)
		movidos.append_array(base[Mesh.ARRAY_VERTEX].slice(antes)) # os dentes não se mexem
		viradas.append_array(base[Mesh.ARRAY_NORMAL].slice(antes))
		forma[0] = movidos
		forma[1] = viradas
		forma[2] = base[Mesh.ARRAY_TANGENT]
		formas.append(forma)
	nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, formas)
	var tinta: Material = de.surface_get_material(0)
	if pele:
		tinta = tinta.duplicate()
		tinta.vertex_color_use_as_albedo = true
	nova.surface_set_material(0, tinta)
	return nova


## Escurece o céu da boca, que tinha cor de pele, e põe os dentes de cima.
static func boca(base: Array, lisas: PackedVector3Array, solda: PackedInt32Array) -> void:
	var pontos: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = base[Mesh.ARRAY_NORMAL]
	var tangentes: PackedFloat32Array = base[Mesh.ARRAY_TANGENT]
	var uvs: PackedVector2Array = base[Mesh.ARRAY_TEX_UV]
	var ossos: PackedInt32Array = base[Mesh.ARRAY_BONES]
	var pesos: PackedFloat32Array = base[Mesh.ARRAY_WEIGHTS]
	var faces: PackedInt32Array = base[Mesh.ARRAY_INDEX]
	var cores := PackedColorArray()
	cores.resize(pontos.size())
	cores.fill(Color.WHITE)
	var por_ponto := ossos.size() / pontos.size()
	var branco := 0 # vértice do branco do olho
	var labio := 0 # vértice preso só à cabeça
	for i in pontos.size():
		var p := pontos[i]
		var dentro := p.z < 0.06 and p.y > 1.472 and p.y < 1.565
		var atras_do_labio := p.z < 0.084 and absf(p.y - LABIO) < 0.03 and lisas[solda[i]].z < -0.2
		var bochecha := absf(p.x) < 0.045 and lisas[solda[i]].x * p.x < 0.0 # face de dentro
		if (absf(p.x) < 0.035 or bochecha) and p.z > -0.03 and (dentro or atras_do_labio):
			cores[i] = Color(0.16, 0.05, 0.04)
		if p.distance_to(BRANCO) < pontos[branco].distance_to(BRANCO):
			branco = i
		if p.distance_to(Vector3(0, 1.517, 0.092)) < pontos[labio].distance_to(Vector3(0, 1.517, 0.092)):
			labio = i
	var inicio := pontos.size()
	for i in 15:
		var lado := (i - 7) / 7.0
		for alto: float in [1.5195, 1.508]:
			pontos.append(Vector3(lado * 0.019, alto, 0.0795 - 0.0125 * lado * lado))
			normais.append(Vector3(lado * 0.8, 0, 1).normalized())
			tangentes.append_array([1.0, 0.0, 0.0, 1.0])
			uvs.append(uvs[branco])
			cores.append(Color(0.92, 0.86, 0.74) if alto < 1.515 else Color(0.5, 0.3, 0.25))
			for k in por_ponto:
				ossos.append(ossos[labio * por_ponto + k])
				pesos.append(pesos[labio * por_ponto + k])
		if i > 0:
			var v := inicio + i * 2
			faces.append_array([v - 2, v - 1, v, v, v - 1, v + 1])
	base[Mesh.ARRAY_VERTEX] = pontos
	base[Mesh.ARRAY_NORMAL] = normais
	base[Mesh.ARRAY_TANGENT] = tangentes
	base[Mesh.ARRAY_TEX_UV] = uvs
	base[Mesh.ARRAY_TEX_UV2] = null
	base[Mesh.ARRAY_COLOR] = cores
	base[Mesh.ARRAY_BONES] = ossos
	base[Mesh.ARRAY_WEIGHTS] = pesos
	base[Mesh.ARRAY_INDEX] = faces


static func calcula_normais(pontos: PackedVector3Array, faces: PackedInt32Array, solda: PackedInt32Array, n: int) -> PackedVector3Array:
	var soma_n := PackedVector3Array()
	soma_n.resize(n)
	for f in range(0, faces.size(), 3):
		var a := pontos[faces[f]]
		var normal := (pontos[faces[f + 2]] - a).cross(pontos[faces[f + 1]] - a)
		for k in 3:
			soma_n[solda[faces[f + k]]] += normal
	for i in n:
		soma_n[i] = soma_n[i].normalized()
	return soma_n


## Os globos são peças soltas da malha: ficam parados quando a pálpebra passa.
static func globos(pontos: PackedVector3Array, faces: PackedInt32Array, solda: PackedInt32Array, n: int) -> Dictionary:
	var grupo := range(n)
	var acha := func(x: int) -> int:
		while grupo[x] != x:
			grupo[x] = grupo[grupo[x]]
			x = grupo[x]
		return x
	for f in range(0, faces.size(), 3):
		var a: int = acha.call(solda[faces[f]])
		grupo[acha.call(solda[faces[f + 1]])] = a
		grupo[acha.call(solda[faces[f + 2]])] = acha.call(a)
	var perto := {}
	var fora := {}
	for i in pontos.size():
		var g: int = acha.call(solda[i])
		if Vector3(absf(pontos[i].x), pontos[i].y, pontos[i].z).distance_to(OLHO) < 0.019:
			perto[g] = true
		else:
			fora[g] = true
	var parte := {}
	for i in n:
		var g: int = acha.call(i)
		if perto.has(g) and not fora.has(g):
			parte[i] = true
	return parte


static func sino(x: float, meio: float, largura: float) -> float:
	return exp(-pow((x - meio) / largura, 2.0))


## Quanto o ponto p anda na forma cheia. Em metros, na pose de repouso; +x é a esquerda dele.
static func desloca(nome: String, p: Vector3, n: Vector3, pele: bool) -> Vector3:
	var s := signf(p.x)
	var a := absf(p.x)
	var y := p.y - LABIO
	var frente := smoothstep(0.02, 0.05, p.z)
	match nome:
		"fecha_D", "fecha_E":
			return palpebra(p, a, 1.0) if pele and s == (-1.0 if nome == "fecha_D" else 1.0) else Vector3.ZERO
		"aperta":
			var bochecha := sino(a, 0.036, 0.016) * sino(p.y, 1.564, 0.012) * frente
			return (palpebra(p, a, -0.38) if pele else Vector3.ZERO) + Vector3(0, 0.0035, 0.002) * bochecha
		"cenho":
			var w := smoothstep(1.591, 1.603, p.y) * smoothstep(1.64, 1.612, p.y) * frente
			return Vector3(-s * 0.003 * sino(a, 0.016, 0.012), -0.006 * sino(a, 0.010, 0.016) - 0.002 * sino(a, 0.036, 0.012), 0.0015 * sino(a, 0.009, 0.008)) * w
		"aflito":
			var w := smoothstep(1.591, 1.605, p.y) * smoothstep(1.645, 1.612, p.y) * frente
			return Vector3(-s * 0.0015 * sino(a, 0.014, 0.01), 0.0065 * sino(a, 0.006, 0.014) - 0.0025 * sino(a, 0.044, 0.012), 0) * w
		"nariz":
			var asa := sino(a, 0.016, 0.009) * sino(p.y, 1.549, 0.012)
			var labio := sino(a, 0.012, 0.012) * smoothstep(0.024, 0.008, y) * de_cima(p, n, pele)
			return Vector3(s * 0.001 * asa, 0.0035 * asa + 0.004 * labio, 0.001 * asa) * frente
		"abre":
			var braco := p - Vector3(0, 1.535, 0.0)
			var virado := braco.rotated(Vector3.RIGHT, 0.15)
			return (virado - braco) * queixo(p, n, pele) * smoothstep(0.0, 0.03, p.z) * smoothstep(1.445, 1.468, p.y)
		"estica":
			var w := sino(a, 0.026, 0.013) * sino(p.y, LABIO, 0.013) * frente
			return Vector3(s * 0.006, -0.0025, -0.0025) * w
		"bico":
			var boca := smoothstep(0.036, 0.018, a) * sino(p.y, LABIO, 0.011) * frente
			var abre := 0.0022 * smoothstep(0.016, 0.004, a) * boca
			return Vector3(-p.x * 0.36, 0, 0.0055 * sino(a, 0.0, 0.016)) * boca + Vector3(0, abre * (de_cima(p, n, pele) * 2.0 - 1.0), 0)
		"cerra":
			var w := smoothstep(0.034, 0.02, a) * sino(p.y, LABIO, 0.009) * frente
			return Vector3(0, -y * 0.3, -0.0018) * w
	return Vector3.ZERO


## 1 no lábio de cima, 0 no de baixo. Perto da linha, quem decide é o lado para onde a pele olha.
static func de_cima(p: Vector3, n: Vector3, pele: bool) -> float:
	var y := p.y - LABIO
	if pele and absf(y) < 0.004:
		return 1.0 if n.y < 0.0 else 0.0
	return smoothstep(-0.002, 0.002, y)


## Quanto o ponto acompanha o queixo: tudo embaixo, nada em cima, metade no canto da boca.
static func queixo(p: Vector3, n: Vector3, pele: bool) -> float:
	var lado := smoothstep(0.018, -0.018, p.y - LABIO)
	var a := absf(p.x)
	if a >= CANTO:
		return lado
	var meio := sqrt(1.0 - pow(a / CANTO, 2.0))
	return lerpf(maxf(lerpf(0.5, 1.0, meio), lado), minf(lerpf(0.5, 0.0, meio), lado), de_cima(p, n, pele))


## Gira a pálpebra em volta do globo. forca > 0 desce a de cima; < 0 sobe a de baixo.
static func palpebra(p: Vector3, a: float, forca: float) -> Vector3:
	var q := Vector3(a, p.y, p.z) - OLHO
	if q.length() > 0.03 or q.z < 0.0:
		return Vector3.ZERO
	var u := (a - 0.032) / 0.0125
	var vao := 0.0077 * maxf(0.0, 1.0 - u * u) # abertura do olho nesta coluna
	var meio := 1.5838 - OLHO.y
	var angulo := atan2(q.y, q.z)
	var peso: float
	if forca > 0.0:
		var borda := atan2(meio + vao * 0.5, 0.0155)
		if q.y < meio:
			return Vector3.ZERO
		peso = 1.0 - smoothstep(borda + 0.05, borda + 0.8, angulo)
	else:
		var borda := atan2(meio - vao * 0.5, 0.0155)
		if q.y > meio:
			return Vector3.ZERO
		peso = smoothstep(borda - 0.75, borda - 0.05, angulo)
	peso *= smoothstep(0.03, 0.022, q.length())
	var giro := q.rotated(Vector3.RIGHT, forca * peso * vao / 0.0136)
	return giro - q + q.normalized() * 0.0005 * peso * absf(forca)
