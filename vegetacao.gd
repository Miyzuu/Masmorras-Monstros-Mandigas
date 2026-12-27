extends RefCounted
## Capim que abre caminho e miudezas do chão: folhas secas, gravetos e pedrinhas. Só aparência, sem colisão.
## Tudo em MultiMesh, pelos setores de mapa.gd; some na qualidade baixa (ceu.gd).
## Teste: teste_vegetacao.gd

const PALHA := [Color("7a5a34"), Color("b08a52")]
const VERDE := [Color("6f6b3e"), Color("a39a5c")] # o pouco de verde que a seca deixa
const FOLHAS := [Color("5e4028"), Color("7d5a36"), Color("47311f"), Color("653c29")]
const GRAVETO := Color("4f3d2e")
const CORPO := 0.62 # m em volta do Lampião e do Capanga em que o capim se afasta
const BORDA := 3.0 # m além da área andável, para o capim não acabar em linha reta
var mapa: Node3D
var sorte := RandomNumberGenerator.new()
var touceiras := FastNoiseLite.new()
var tufos: Array[Vector3] = [] # lugar de cada touceira: é o que pega fogo (mandinga.gd)


func _init(m: Node3D) -> void:
	mapa = m
	sorte.seed = 1938
	touceiras.seed = 5
	touceiras.frequency = 0.16
	var ramo := Formas.capim(5).surface_get_material(0)
	var seco := StandardMaterial3D.new()
	seco.vertex_color_use_as_albedo = true
	seco.vertex_color_is_srgb = true
	seco.roughness = 1.0
	seco.metallic_specular = 0.1
	seco.cull_mode = BaseMaterial3D.CULL_DISABLED
	espalha(capim(PALHA, 61), 620, 0.12, false, 0.75, 1.35, ramo)
	espalha(capim(VERDE, 62), 170, 0.3, false, 0.6, 1.1, ramo)
	# folha e graveto ficam rentes ao chão: a sombra não apareceria e só custaria
	for grupo: Node3D in [
		espalha(folhas(), 330, -0.1, true, 0.7, 1.3, seco),
		espalha(gravetos(), 220, -0.15, true, 0.8, 1.5, seco),
	]:
		for lote: GeometryInstance3D in grupo.get_children():
			lote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	espalha(Formas.gerar(2, 33, [4.0], -1.0, true), 340, -0.2, true, 0.03, 0.13, mapa.rocha())


## Conta às plantas onde estão o Lampião, o Capanga e as duas bolas de graveto.
## Parâmetro global: vale também para as cópias de material da qualidade Ultra.
func passa() -> void:
	RenderingServer.global_shader_parameter_set("corpos", corpos())


## Uma coluna por corpo: x, raio e z. Quem está escondido não empurra.
func corpos() -> Projection:
	var c: Array[Vector4] = []
	for no: Node3D in [mapa.hero, mapa.jogo.capanga] + mapa.bolas:
		var p := no.get_global_transform_interpolated().origin
		c.append(Vector4(p.x, CORPO if no.visible else 0.0, p.z, 0))
	return Projection(c[0], c[1], c[2], c[3])


## Sorteia lugares em manchas: denso é o corte do ruído (maior = manchas menores).
func espalha(malha: Mesh, quantas: int, denso: float, na_estrada: bool, menor: float, maior: float, mat: Material) -> Node3D:
	malha.surface_set_material(0, mat)
	var area: Rect2 = Rect2(mapa.grade.region)
	var ini: Vector2 = (area.position - Vector2.ONE * 0.5) * mapa.CELULA - Vector2.ONE * BORDA
	var fim: Vector2 = (area.end - Vector2.ONE * 0.5) * mapa.CELULA + Vector2.ONE * BORDA
	var locais: Array[Transform3D] = []
	while locais.size() < quantas:
		var p := Vector3(sorte.randf_range(ini.x, fim.x), 0, sorte.randf_range(ini.y, fim.y))
		if touceiras.get_noise_2d(p.x, p.z) < denso - sorte.randf() * 0.15 or not cabe(p, na_estrada):
			continue
		var t := sorte.randf_range(menor, maior)
		locais.append(Transform3D(Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3(t, t * sorte.randf_range(0.65, 1.2), t)), p))
	if mat is ShaderMaterial:
		for t in locais:
			tufos.append(t.origin)
	mapa.setores(malha, locais)
	return mapa.get_child(-1)


## Estrada, entrada da masmorra e o pé das peças ficam limpos; na estrada só cabe miudeza rala.
func cabe(p: Vector3, na_estrada: bool) -> bool:
	var c: Vector2i = mapa.celula(p)
	if c in mapa.MONTE or c == mapa.ENTRADA or mapa.no_pe(p):
		return false
	return not mapa.is_road(c) or (na_estrada and sorte.randf() < 0.2)


func malha_de(pontos: PackedVector3Array, normais: PackedVector3Array, cores: PackedColorArray) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pontos
	a[Mesh.ARRAY_NORMAL] = normais
	a[Mesh.ARRAY_COLOR] = cores
	var solta := ArrayMesh.new()
	solta.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var st := SurfaceTool.new()
	st.create_from(solta, 0)
	st.index() # junta os pontos repetidos: quase metade do custo do capim
	return st.commit()


## Touceira leve: 22 lâminas de 3 triângulos (a do pé das peças, em C++, tem 480 no total).
func capim(tons: Array, semente: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for i in 22:
		var d := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU)
		var pe := d.rotated(Vector3.UP, r.randf() * 2.0) * r.randf() * 0.045 + Vector3.DOWN * 0.02
		var alto := r.randf_range(0.14, 0.36)
		var l := d.cross(Vector3.UP) * 0.005
		var meio := pe + d * alto * 0.24 + Vector3.UP * alto * 0.6
		var ponta := pe + d * alto * r.randf_range(0.4, 0.62) + Vector3.UP * alto
		var cor: Color = tons[0].lerp(tons[1], r.randf())
		var escuro := cor.darkened(0.75)
		escuro.a = 1.0
		v.append_array([pe - l, meio - l * 0.8, meio + l * 0.8, pe - l, meio + l * 0.8, pe + l, meio - l * 0.8, ponta, meio + l * 0.8])
		c.append_array([escuro, cor, cor, escuro, cor, escuro, cor, cor, cor])
		for k in 9:
			n.append((Vector3.UP + d * 0.4).normalized())
	return malha_de(v, n, c)


## Punhado de folhas secas, dobradas no meio.
func folhas() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for i in 7:
		var d := Vector3.RIGHT.rotated(Vector3.UP, sorte.randf() * TAU) * sorte.randf_range(0.022, 0.042)
		var l := d.cross(Vector3.UP) * sorte.randf_range(0.35, 0.55) + Vector3.UP * 0.008
		var o := Vector3(sorte.randfn(0, 0.13), 0.006, sorte.randfn(0, 0.13))
		var cor: Color = FOLHAS[sorte.randi() % FOLHAS.size()]
		var fim := o + d + Vector3.UP * sorte.randf_range(0.002, 0.014)
		var largo := o - d * 0.25
		v.append_array([o - d, fim, largo + l, o - d, largo - l + Vector3.UP * 0.014, fim])
		c.append_array([cor.darkened(0.3), cor, cor, cor.darkened(0.3), cor.darkened(0.2), cor.darkened(0.2)])
		for k in 6:
			n.append(Vector3.UP)
	return malha_de(v, n, c)


## Graveto deitado, com duas forquilhas.
func gravetos() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for g: Array in [[Vector3(-0.16, 0.009, 0), Vector3(0.0, 0.014, 0.015), 0.009], [Vector3(0.0, 0.014, 0.015), Vector3(0.17, 0.01, -0.01), 0.007],
			[Vector3(-0.03, 0.012, 0.01), Vector3(0.07, 0.024, 0.09), 0.0055], [Vector3(0.06, 0.012, 0.005), Vector3(0.12, 0.016, -0.07), 0.005]]:
		var eixo: Vector3 = (g[1] - g[0]).normalized()
		var lado := eixo.cross(Vector3.UP).normalized()
		for k in 3:
			var a := lado.rotated(eixo, k * TAU / 3)
			var b := lado.rotated(eixo, (k + 1) * TAU / 3)
			v.append_array([g[0] + a * g[2], g[1] + a * g[2] * 0.7, g[1] + b * g[2] * 0.7, g[0] + a * g[2], g[1] + b * g[2] * 0.7, g[0] + b * g[2]])
			n.append_array([a, a, b, a, b, b])
			for j in 6:
				c.append(GRAVETO)
	return malha_de(v, n, c)
