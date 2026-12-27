class_name Formas
extends RefCounted
## Ponte para a base visual em C++ (native/base_visual.cpp): mesmas funções da versão em GDScript.


static func gerar(forma: int, semente: int, medidas: Array = [], balanco := -1.0, sobre_solo := false) -> ArrayMesh:
	BaseVisual.malha(forma, semente, PackedFloat32Array(medidas))
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = BaseVisual.pontos()
	a[Mesh.ARRAY_NORMAL] = BaseVisual.normais()
	a[Mesh.ARRAY_COLOR] = BaseVisual.cores()
	a[Mesh.ARRAY_INDEX] = BaseVisual.indices()
	var malha := ArrayMesh.new()
	var lods := {}
	if sobre_solo:
		lods = lod_solo(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	if balanco >= 0.0:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://planta.gdshader")
		mat.set_shader_parameter("balanco", balanco)
		malha.surface_set_material(0, mat)
	return malha


static func talhado(t: Vector3, semente: int, chanfro := 0.03, rugas := 0.012) -> ArrayMesh:
	return gerar(0, semente, [t.x, t.y, t.z, chanfro, rugas])

static func tronco(alto: float, raio: float, semente: int) -> ArrayMesh:
	return gerar(1, semente, [alto, raio])

static func pedra(semente: int, lados := 24, _aneis := 14) -> ArrayMesh:
	return gerar(2, semente, [lados * (1.1 if lados > 30 else 1.5)])

static func pedrisco(semente: int) -> ArrayMesh:
	return gerar(2, semente, [18.0], -1.0, true)

static func mandacaru(semente: int) -> ArrayMesh:
	return gerar(3, semente, [], 0.0)

static func xique_xique(semente: int) -> ArrayMesh:
	return gerar(4, semente, [], 0.0)

static func cacto_flor(semente: int) -> ArrayMesh:
	return gerar(5, semente, [], 0.0)

static func arbusto(semente: int) -> ArrayMesh:
	return gerar(6, semente, [], 0.05)

static func bola_gravetos(semente: int) -> ArrayMesh:
	return gerar(7, semente, [], 0.0)

static func capim(semente: int) -> ArrayMesh:
	return gerar(8, semente, [], 0.4)


static func lod_solo(pontos: PackedVector3Array, indices: PackedInt32Array) -> Dictionary:
	var reduzido := BaseVisual.lod_solo(pontos, indices)
	return {} if reduzido.is_empty() else {0.01: reduzido}


## De longe, na sombra e no espelho d'água: mesmos pontos, menos triângulos. O Godot escolhe pelo tamanho na tela.
static func lod_longe(a: Array) -> Dictionary:
	var lods := {}
	if a[Mesh.ARRAY_INDEX] == null or a[Mesh.ARRAY_INDEX].size() < 6000:
		return lods
	var reduz := ImporterMesh.new()
	reduz.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	reduz.generate_lods(60.0, 0.0, [])
	for i in reduz.get_surface_lod_count(0):
		lods[reduz.get_surface_lod_size(0, i)] = reduz.get_surface_lod_indices(0, i)
	return lods


# Só armazena os fatores de oclusão float32. Incremente a versão ao mudar
# os raios, alcances ou a amostragem do chão.
const CACHE := "user://mapa_ao_v1.bin"


static func assinatura(chave: PackedByteArray, dados: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(chave)
	h.update(dados)
	return h.finish()


static func ler_cache(chave: PackedByteArray, tamanho: int) -> PackedByteArray:
	if not FileAccess.file_exists(CACHE):
		return PackedByteArray()
	var f := FileAccess.open(CACHE, FileAccess.READ)
	if not f or f.get_length() != tamanho + 32:
		return PackedByteArray()
	var esperado := f.get_buffer(32)
	var dados := f.get_buffer(tamanho)
	if dados.size() != tamanho or assinatura(chave, dados) != esperado:
		return PackedByteArray()
	return dados


static func sombrear(raiz: Node3D, chao: ShaderMaterial) -> void:
	var area: Vector4 = chao.get_shader_parameter("area")
	var lado := Vector2i(ceili((area.z - area.x) / 0.05), ceili((area.w - area.y) / 0.05))
	var total := lado.x * lado.y
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(var_to_bytes([area, lado]))
	var pecas: Array[MeshInstance3D] = []
	var folha: Node3D = raiz.get("folha")
	for no: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		if no.mesh is PlaneMesh:
			if no.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				no.hide()
			continue
		pecas.append(no)
		h.update(var_to_bytes([no.global_transform, folha.is_ancestor_of(no)]))
		for s in no.mesh.get_surface_count():
			var a := no.mesh.surface_get_arrays(s)
			total += a[Mesh.ARRAY_VERTEX].size()
			h.update(var_to_bytes([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]))
	var chave := h.finish()
	var dados := ler_cache(chave, total * 4)
	var calcular := dados.is_empty()
	if calcular:
		BaseVisual.juntar(PackedVector3Array(), PackedInt32Array())
		for no in pecas:
			if folha.is_ancestor_of(no):
				continue # porta móvel recebe oclusão, mas não marca o chão
			for s in no.mesh.get_surface_count():
				var a := no.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				BaseVisual.juntar(no.global_transform * v, a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size())))
	var pos := 0
	for no in pecas:
		var gira := Transform3D(no.global_basis.orthonormalized(), Vector3.ZERO)
		var nova := ArrayMesh.new()
		for s in no.mesh.get_surface_count():
			var a := no.mesh.surface_get_arrays(s)
			var pontos := no.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if a[Mesh.ARRAY_COLOR] == null:
				var branco := PackedColorArray()
				branco.resize(pontos.size())
				branco.fill(Color.WHITE)
				a[Mesh.ARRAY_COLOR] = branco
			var fim := pos + pontos.size() * 4
			var livre: PackedFloat32Array
			if calcular:
				livre = BaseVisual.oclusao(pontos, gira * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array), 0.6)
				dados.append_array(livre.to_byte_array())
			else:
				livre = dados.slice(pos, fim).to_float32_array()
			pos = fim
			a[Mesh.ARRAY_COLOR] = BaseVisual.escurecer(a[Mesh.ARRAY_COLOR], livre, 0.06)
			var lods := {}
			if a[Mesh.ARRAY_INDEX] != null and not folha.is_ancestor_of(no) and (no.global_transform * no.get_aabb()).position.y < -0.001:
				lods = lod_solo(pontos, a[Mesh.ARRAY_INDEX])
			lods.merge(lod_longe(a))
			nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
			nova.surface_set_material(s, no.mesh.surface_get_material(s))
		no.mesh = nova
	if calcular:
		dados.append_array(oclusao_chao(area, lado).to_byte_array())
		BaseVisual.juntar(PackedVector3Array(), PackedInt32Array())
		var temp := CACHE + ".%d.tmp" % OS.get_process_id()
		var f := FileAccess.open(temp, FileAccess.WRITE)
		if f:
			var ok := f.store_buffer(assinatura(chave, dados)) and f.store_buffer(dados)
			f.close()
			if not ok or DirAccess.rename_absolute(temp, CACHE) != OK:
				DirAccess.remove_absolute(temp)
	var img := Image.create_from_data(lado.x, lado.y, false, Image.FORMAT_RF, dados.slice(pos))
	chao.set_shader_parameter("oclusao", ImageTexture.create_from_image(img))


static func oclusao_chao(area: Vector4, lado: Vector2i) -> PackedFloat32Array:
	var pontos := PackedVector3Array()
	var normais := PackedVector3Array()
	pontos.resize(lado.x * lado.y)
	normais.resize(pontos.size())
	normais.fill(Vector3.UP)
	for y in lado.y:
		for x in lado.x:
			pontos[y * lado.x + x] = Vector3(area.x + (x + 0.5) * (area.z - area.x) / lado.x, 0, area.y + (y + 0.5) * (area.w - area.y) / lado.y)
	var livre := BaseVisual.oclusao(pontos, normais, 0.9)
	for i in livre.size():
		livre[i] = lerpf(0.1, 1.0, smoothstep(0.1, 0.95, livre[i]))
	return livre
