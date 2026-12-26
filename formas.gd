class_name Formas
extends RefCounted
## Ponte para a base visual em C++ (native/base_visual.cpp): mesmas funções da versão em GDScript.


static func gerar(forma: int, semente: int, medidas: Array = [], balanco := -1.0) -> ArrayMesh:
	BaseVisual.malha(forma, semente, PackedFloat32Array(medidas))
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = BaseVisual.pontos()
	a[Mesh.ARRAY_NORMAL] = BaseVisual.normais()
	a[Mesh.ARRAY_COLOR] = BaseVisual.cores()
	a[Mesh.ARRAY_INDEX] = BaseVisual.indices()
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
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

static func mandacaru(semente: int) -> ArrayMesh:
	return gerar(3, semente, [], 0.006)

static func xique_xique(semente: int) -> ArrayMesh:
	return gerar(4, semente, [], 0.01)

static func cacto_flor(semente: int) -> ArrayMesh:
	return gerar(5, semente, [], 0.0)

static func arbusto(semente: int) -> ArrayMesh:
	return gerar(6, semente, [], 0.05)

static func bola_gravetos(semente: int) -> ArrayMesh:
	return gerar(7, semente, [], 0.0)

static func capim(semente: int) -> ArrayMesh:
	return gerar(8, semente, [], 0.4)


## Assa a oclusão entre todas as peças paradas: nos vértices delas e num mapa para o chão.
static func sombrear(raiz: Node3D, chao: ShaderMaterial) -> void:
	var pecas: Array[MeshInstance3D] = []
	BaseVisual.juntar(PackedVector3Array(), PackedInt32Array())
	for no: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		if no.mesh is PlaneMesh:
			if no.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				no.hide() # disco de contato: o mapa do chão faz o papel dele
			continue
		pecas.append(no)
		if (raiz.get("folha") as Node3D).is_ancestor_of(no):
			continue # a folha se move: recebe sombra, mas não marca o batente nem o chão
		for s in no.mesh.get_surface_count():
			var a := no.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			BaseVisual.juntar(no.global_transform * v, a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size())))
	for no in pecas:
		var gira := Transform3D(no.global_basis.orthonormalized(), Vector3.ZERO)
		var nova := ArrayMesh.new()
		for s in no.mesh.get_surface_count():
			var a := no.mesh.surface_get_arrays(s)
			var pontos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if a[Mesh.ARRAY_COLOR] == null:
				var branco := PackedColorArray()
				branco.resize(pontos.size())
				branco.fill(Color.WHITE)
				a[Mesh.ARRAY_COLOR] = branco
			var livre := BaseVisual.oclusao(no.global_transform * pontos, gira * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array), 0.6)
			a[Mesh.ARRAY_COLOR] = BaseVisual.escurecer(a[Mesh.ARRAY_COLOR], livre, 0.06)
			nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			nova.surface_set_material(s, no.mesh.surface_get_material(s))
		no.mesh = nova
	# chão: um ponto a cada 5 cm da área andável
	var area: Vector4 = chao.get_shader_parameter("area")
	var lado := Vector2i(ceili((area.z - area.x) / 0.05), ceili((area.w - area.y) / 0.05))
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
	chao.set_shader_parameter("oclusao", ImageTexture.create_from_image(Image.create_from_data(lado.x, lado.y, false, Image.FORMAT_RF, livre.to_byte_array())))
	BaseVisual.juntar(PackedVector3Array(), PackedInt32Array())
