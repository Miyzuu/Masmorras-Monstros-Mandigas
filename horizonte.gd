extends Node3D
## Além da área andável: serras de pedra no horizonte e caatinga rala semeada por ruído. Só aparência.

const PERTO := 5.0 # m além da borda andável onde a caatinga começa
const FAIXA := 42.0 # m de largura dela; depois a névoa já esconde
# [forma, semente, quantas, triângulos no máximo, escala menor, escala maior]
const CAATINGA := [["mandacaru", 11, 90, 900, 0.8, 1.7], ["mandacaru", 13, 70, 900, 0.7, 1.4], ["xique_xique", 22, 130, 600, 0.7, 1.3], ["arbusto", 28, 190, 700, 0.7, 1.4], ["pedra", 26, 170, 130, 0.4, 2.6]]
var mapa: Node3D
var serra := ShaderMaterial.new()


func _init(m: Node3D) -> void:
	mapa = m
	name = "Horizonte"
	serra.shader = preload("res://serra.gdshader")
	serra.set_shader_parameter("pedra", Color("5a4640"))
	# dentro dos 200 m que a câmera alcança, mesmo vistas da borda oposta do mapa
	# três cristas, da mais longe para a mais perto; a de trás some mais na névoa
	for i in 3:
		var no := MeshInstance3D.new()
		no.mesh = crista(158.0 - i * 18.0, 21.0 - i * 5.5, 40 + i, 0.55 + i * 0.2)
		no.mesh.surface_set_material(0, serra)
		no.position = mapa.mundo(Vector2i(8, 6))
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)
	caatinga()


## Anel de relevo: serrotes isolados de pedra, de topo redondo, como os do sertão.
func crista(raio: float, alto: float, semente: int, nitidez: float) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = 0.011
	ruido.fractal_octaves = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LADOS := 360
	const FILAS := 7
	for i in LADOS + 1:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i % LADOS) / LADOS)
		var p := d * raio
		var topo := alto * pow(smoothstep(-0.12, 0.5, ruido.get_noise_3dv(p)), 1.4)
		for f in FILAS:
			var k := float(f) / (FILAS - 1)
			# sobe depressa e arredonda no alto; a encosta avança com rugas próprias
			var fundo := raio + 14.0 * k * k + ruido.get_noise_3dv(p * 3.0 + Vector3.UP * k * 60.0) * 7.0 * sin(k * PI)
			st.set_color(Color(topo * sin(k * PI / 2) / 21.0 * 2.2, nitidez, 0))
			st.add_vertex(d * fundo + Vector3.UP * (topo * sin(k * PI / 2) - 0.3))
	for i in LADOS:
		for f in FILAS - 1:
			var a := i * FILAS + f
			for v: int in [a, a + FILAS, a + 1, a + 1, a + FILAS, a + FILAS + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()


func caatinga() -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 1897
	var manchas := FastNoiseLite.new()
	manchas.seed = 9
	manchas.frequency = 0.05
	var area := Rect2(mapa.grade.region)
	var dentro := Rect2(area.position * mapa.CELULA, area.size * mapa.CELULA).grow(PERTO)
	var formas := Formas.new()
	for c: Array in CAATINGA:
		var malha := leve(formas.call(c[0], c[1]), c[3])
		if c[0] == "pedra":
			malha.surface_set_material(0, mapa.material(Color("5a4636"), 0.9, 0.8, "pedra"))
		var locais: Array[Transform3D] = []
		while locais.size() < c[2]:
			var p := Vector2(sorte.randf(), sorte.randf()) * (dentro.size + Vector2.ONE * FAIXA * 2.0) + dentro.position - Vector2.ONE * FAIXA
			if dentro.has_point(p) or manchas.get_noise_2dv(p) < sorte.randf_range(-0.35, 0.2):
				continue
			var t: float = lerpf(c[4], c[5], pow(sorte.randf(), 1.8))
			locais.append(Transform3D(Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3(t, t * sorte.randf_range(0.85, 1.15), t)), Vector3(p.x, 0, p.y)))
		mapa.setores(malha, locais)
		var grupo: Node3D = mapa.get_child(-1)
		grupo.reparent(self)
		for lote: GeometryInstance3D in grupo.get_children():
			lote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lote.layers = mapa.Agua.SO_VISTA


## A mesma forma com menos triângulos: ninguém chega perto dela.
static func leve(malha: ArrayMesh, limite: int) -> ArrayMesh:
	var a := malha.surface_get_arrays(0)
	var reduz := ImporterMesh.new()
	reduz.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	reduz.generate_lods(60.0, 0.0, [])
	for i in reduz.get_surface_lod_count(0):
		a[Mesh.ARRAY_INDEX] = reduz.get_surface_lod_indices(0, i)
		if a[Mesh.ARRAY_INDEX].size() / 3 <= limite:
			break
	# de longe a luz soma por cima da névoa e desbota: a cor parte mais escura
	var cores: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in cores.size():
		cores[i] = Color(cores[i].r * 0.55, cores[i].g * 0.55, cores[i].b * 0.55, cores[i].a)
	a[Mesh.ARRAY_COLOR] = cores
	var solta := ArrayMesh.new()
	solta.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	# joga fora os pontos que sobraram sem triângulo
	var st := SurfaceTool.new()
	st.create_from(solta, 0)
	st.deindex()
	st.index()
	st.optimize_indices_for_cache()
	var pronta := st.commit()
	pronta.surface_set_material(0, malha.surface_get_material(0))
	return pronta


func pinta(hora: float) -> void:
	var luz: Vector3 = mapa.ceu.rumo(hora)
	var dia := smoothstep(-0.1, 0.35, luz.y)
	serra.set_shader_parameter("horizonte", mapa.ceu.pintura.sky_horizon_color)
	serra.set_shader_parameter("luz", luz if luz.y > 0.0 else mapa.ceu.rumo(hora + 12.0))
	serra.set_shader_parameter("claro", lerpf(0.12, 1.0, dia))
