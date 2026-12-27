extends Node3D
## Qualidade Ultra: troca os materiais do mapa por versões com fundura de verdade e espalha mais pedra, barro e capim.
## Só monta tudo na primeira vez em que a opção é escolhida; nas outras qualidades não custa nada.

const FUNDO := {"barro": 0.022, "pedra": 0.045, "madeira": 0.014, "ferro": 0.006} # da textura inteira
const PEDRAS := 1500
const CAPINS := 550

var mapa: Node3D
var ligado := false
var pronto := false
var pares := {} # material normal: material Ultra
var feitos: Array[ShaderMaterial] = [] # os que precisam saber de onde vem a luz
var shaders := {} # shader normal: o mesmo com ULTRA


func _ready() -> void:
	hide()
	add_to_group("quality_settings")
	apply_quality.call_deferred()


func apply_quality() -> void:
	var quer := SaveManager.quality == "ultra"
	if quer == ligado:
		return
	ligado = quer
	visible = quer
	mapa.ceu.ultra(quer)
	if quer and not pronto:
		pronto = true
		espalha()
	for no: GeometryInstance3D in mapa.find_children("*", "GeometryInstance3D", true, false):
		if not mapa.hero.is_ancestor_of(no):
			troca(no)


func _process(_delta: float) -> void:
	if not ligado:
		return
	var luz: Vector3 = mapa.ceu.rumo(Relogio.hora)
	if luz.y < 0.0:
		luz = mapa.ceu.rumo(Relogio.hora + 12.0)
	for mat in feitos:
		mat.set_shader_parameter("luz", luz)


## O que já era material próprio do nó troca no lugar; o que vem na malha ganha um por cima.
func troca(no: GeometryInstance3D) -> void:
	if no.is_in_group("sempre"): # magias e chamas: só têm o material próprio
		return
	if no is MultiMeshInstance3D:
		no.material_override = versao(no.multimesh.mesh.surface_get_material(0)) if ligado else null
		return
	if no.has_meta("sem_ultra"):
		if not ligado:
			no.material_override = no.get_meta("sem_ultra")
			no.remove_meta("sem_ultra")
		return
	if no.material_override:
		if ligado and versao(no.material_override):
			no.set_meta("sem_ultra", no.material_override)
			no.material_override = versao(no.material_override)
	elif no is MeshInstance3D and no.mesh:
		for s in no.mesh.get_surface_count():
			no.set_surface_override_material(s, versao(no.mesh.surface_get_material(s)) if ligado else null)


## Nulo quando o material não tem versão Ultra.
func versao(mat: Material) -> Material:
	if not pares.has(mat):
		pares[mat] = cria(mat)
	return pares[mat]


func cria(mat: Material) -> Material:
	if mat is ShaderMaterial:
		if not "ULTRA" in mat.shader.code:
			return null # água, raios e serras: a cópia não receberia o que muda a cada quadro
		var novo: ShaderMaterial = mat.duplicate()
		if not shaders.has(mat.shader):
			var shader := Shader.new()
			shader.code = mat.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define ULTRA")
			shaders[mat.shader] = shader
		novo.shader = shaders[mat.shader]
		if mat.get_shader_parameter("barro_cor"):
			novo.set_shader_parameter("barro_alt", load("res://texturas/mud_cracked_dry_03_alt.png"))
			novo.set_shader_parameter("areia_alt", load("res://texturas/Ground093C_alt.png"))
			feitos.append(novo)
		return novo
	if not mat is StandardMaterial3D or not mat.has_meta("tipo"):
		return null
	var tipo: String = mat.get_meta("tipo")
	var fundo := ShaderMaterial.new()
	fundo.shader = preload("res://relevo.gdshader")
	var c: Color = mat.albedo_color # este renderizador soma luz sem converter para linear
	var valores := {
		"tinta": Vector4(c.r, c.g, c.b, 1), "cor_t": mat.albedo_texture, "normal_t": mat.normal_texture, "arm_t": mat.ao_texture,
		"altura_t": load("res://texturas/%s_alt.png" % mapa.TEXTURAS[tipo][0]), "sujeira_t": mat.detail_albedo,
		"escala": mat.uv1_scale.x, "desvio": mat.uv1_offset, "desvio_sujeira": mat.uv2_offset, "relevo": mat.normal_scale * 0.5,
		"metal": mat.metallic, "aspero": mat.roughness, "fundo": FUNDO[tipo], "no_mundo": mat.uv1_world_triplanar,
	}
	for nome: String in valores:
		fundo.set_shader_parameter(nome, valores[nome])
	feitos.append(fundo)
	return fundo


## Pedra solta por toda parte e capim fora da estrada, longe da grade de obstáculos.
func espalha() -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 11
	var area := Rect2(mapa.grade.region)
	var pedra: ArrayMesh = Formas.gerar(2, 33, [4.0])
	pedra.surface_set_material(0, mapa.rocha())
	var barro: ArrayMesh = Formas.gerar(2, 34, [4.0])
	barro.surface_set_material(0, mapa.material(Color("7d5b41"), 1.2, 0.8))
	for par: Array in [[pedra, PEDRAS, 0.012, 0.06], [barro, PEDRAS, 0.015, 0.05], [Formas.capim(6), CAPINS, 0.45, 1.1]]:
		var capim: bool = par[1] == CAPINS
		var locais: Array[Transform3D] = []
		for i: int in par[1]:
			# em tufos: o quadrado do sorteio junta uns perto dos outros
			var c := Vector2(sorte.randf(), sorte.randf()) * area.size + area.position - Vector2.ONE * 0.5
			if not locais.is_empty() and sorte.randf() < 0.6:
				var vizinho: Vector3 = locais[-1].origin / mapa.CELULA
				c = Vector2(vizinho.x, vizinho.z) + Vector2.from_angle(sorte.randf() * TAU) * sorte.randf_range(0.05, 0.45)
			var cel := Vector2i(c.round())
			if (capim and mapa.is_road(cel)) or mapa.no_pe(Vector3(c.x, 0, c.y) * mapa.CELULA):
				continue
			var t: float = lerpf(par[2], par[3], pow(sorte.randf(), 2.0))
			locais.append(Transform3D(Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3(t, t * sorte.randf_range(0.7, 1.0), t)), Vector3(c.x, 0, c.y) * mapa.CELULA))
		quadras(par[0], locais, capim)


## Um lote por quadra de 4 células: só desenha as que estão na vista e perto.
func quadras(malha: Mesh, locais: Array[Transform3D], sombra: bool) -> void:
	var lotes := {}
	for t in locais:
		var chave := Vector2i((Vector2(t.origin.x, t.origin.z) / mapa.CELULA / 4.0).floor())
		lotes.get_or_add(chave, []).append(t)
	for lote: Array in lotes.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malha
		mm.instance_count = lote.size()
		for i in lote.size():
			mm.set_instance_transform(i, lote[i])
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		no.visibility_range_end = 20.0
		if not sombra:
			no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)
