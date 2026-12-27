extends SceneTree
## Fotografa os ícones da HUD: peças do próprio Lampião v18 e objetos montados aqui.
## godot --path . --script res://assets/art/tools/icones.gd -- <pasta de saída>
## Depois: python assets/art/tools/icones.py <pasta> monta assets/art/ui/icones_3d.png.

const LADO := 256
var palco: Node3D
var camera: Camera3D
var vista: SubViewport


func _initialize() -> void:
	await process_frame
	physics_interpolation = false # senão a câmera chega atrasada na foto
	vista = SubViewport.new()
	vista.own_world_3d = true
	vista.transparent_bg = true
	vista.msaa_3d = Viewport.MSAA_8X
	vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vista)
	var ar := WorldEnvironment.new()
	ar.environment = Environment.new()
	ar.environment.background_mode = Environment.BG_COLOR
	ar.environment.background_color = Color(0, 0, 0, 0)
	ar.environment.sky = Sky.new()
	ar.environment.sky.sky_material = ProceduralSkyMaterial.new()
	ar.environment.sky.sky_material.sky_top_color = Color("fff1d8")
	ar.environment.sky.sky_material.sky_horizon_color = Color("c89058")
	ar.environment.sky.sky_material.ground_bottom_color = Color("2a1a10")
	ar.environment.sky.sky_material.ground_horizon_color = Color("8a5a34")
	ar.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ar.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	ar.environment.ambient_light_energy = 0.9
	ar.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vista.add_child(ar)
	for l: Array in [[Vector3(-0.7, -0.6, 0), 1.9, "fff0dc"], [Vector3(-0.2, 2.4, 0), 1.0, "ffb070"]]:
		var luz := DirectionalLight3D.new()
		luz.rotation = l[0]
		luz.light_energy = l[1]
		luz.light_color = Color(l[2])
		vista.add_child(luz)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.01
	vista.add_child(camera)

	await foto("sol", sol, 2.5, Vector3(0, 0, 0))
	await foto("lua", lua, 2.3, Vector3(0, 0.0, 0))
	await foto("relogio", relogio, 2.3, Vector3.ZERO)
	await foto("moeda", moeda, 2.3, Vector3.ZERO, Vector3(-0.15, 0.45, 0))
	await foto("bala", bala, 2.5, Vector3.ZERO, Vector3(0, 0.3, 0))
	await foto("rifle", rifle, 1.95, Vector3(0.0, -0.02, 0), Vector3(-0.12, 0.25, 0), 2)
	await foto("peixeira", peixeira, 1.9, Vector3(0.0, 0, 0), Vector3(-0.2, 0.2, 0), 2)
	await foto("pocao", func() -> Node3D: return peca(["Pote_1"], Vector3(-0.153, 0.906, 0.09)), 0.0, Vector3.ZERO, Vector3(-0.1, 0.4, 0.3))
	await foto("cabeca", func() -> Node3D: return peca(["Chapeu_Cangaceiro"], Vector3.ZERO), 0.0, Vector3.ZERO, Vector3(-0.1, -0.35, 0))
	await foto("busto", func() -> Node3D: return peca(["Lampiao_Corpo"], Vector3.ZERO, 1.03, 1.42, 0.2), 0.0, Vector3.ZERO, Vector3(-0.05, -0.35, 0))
	await foto("pernas", func() -> Node3D: return peca(["Lampiao_Corpo", "Cinta_Coldres"], Vector3.ZERO, 0.4, 1.0), 0.0, Vector3.ZERO, Vector3(-0.05, -0.35, 0))
	await foto("pes", func() -> Node3D: return peca(["Botas"], Vector3.ZERO), 0.0, Vector3.ZERO, Vector3(-0.12, -0.6, 0))
	await foto("tapa", func() -> Node3D: return peca(["Maos"], Vector3.ZERO, 0.0, 9.0, 9.0, 0.6), 0.0, Vector3.ZERO, Vector3(0, 0, -1.4), 1, Vector3(-PI / 2, 0, 0))
	quit()


## tamanho 0 enquadra a peça inteira. giro_peca vira a peça; giro é o da câmera.
func foto(nome: String, monta: Callable, tamanho: float, alvo: Vector3, giro := Vector3.ZERO, largura := 1, giro_peca := Vector3.ZERO) -> void:
	palco = monta.call()
	vista.add_child(palco)
	palco.rotation = giro_peca
	vista.size = Vector2i(LADO * largura, LADO)
	await process_frame
	await process_frame
	camera.basis = Basis.from_euler(giro)
	if tamanho == 0.0:
		var minimo := Vector2(INF, INF)
		var maximo := -minimo
		var fundo := 0.0
		for m: MeshInstance3D in palco.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				var a := m.mesh.surface_get_arrays(i)
				for v in a[Mesh.ARRAY_INDEX]:
					var p: Vector3 = camera.basis.inverse() * (palco.basis * a[Mesh.ARRAY_VERTEX][v])
					minimo = minimo.min(Vector2(p.x, p.y))
					maximo = maximo.max(Vector2(p.x, p.y))
					fundo = p.z
		tamanho = maxf(maximo.x - minimo.x, maximo.y - minimo.y) * 1.12
		var meio := (minimo + maximo) * 0.5
		alvo = camera.basis * Vector3(meio.x, meio.y, fundo)
	camera.position = alvo + camera.basis.z * 5.0
	camera.size = tamanho if largura == 1 else tamanho / largura
	for i in 6:
		await RenderingServer.frame_post_draw
	vista.get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], nome])
	palco.queue_free()


## Recorte da malha do Lampião em repouso, entre duas alturas e até uma largura.
func peca(nomes: Array, meio: Vector3, de := -9.0, ate := 9.0, lado := 9.0, desde := -9.0) -> Node3D:
	var grupo := Node3D.new()
	var modelo: Node3D = load("res://modelos/lampiao-v18.glb").instantiate()
	for nome: String in nomes:
		var origem: MeshInstance3D = modelo.find_child(nome, true, false)
		var malha := ArrayMesh.new()
		for s in origem.mesh.get_surface_count():
			var a := origem.mesh.surface_get_arrays(s)
			a[Mesh.ARRAY_BONES] = null
			a[Mesh.ARRAY_WEIGHTS] = null
			var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
			var fica := PackedInt32Array()
			var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for f in range(0, faces.size(), 3):
				var c := (p[faces[f]] + p[faces[f + 1]] + p[faces[f + 2]]) / 3.0
				if c.y > de and c.y < ate and absf(c.x) < lado and c.x > desde:
					fica.append_array(faces.slice(f, f + 3))
			for i in p.size():
				p[i] -= meio
			a[Mesh.ARRAY_VERTEX] = p
			a[Mesh.ARRAY_INDEX] = fica
			malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var tinta: BaseMaterial3D = origem.mesh.surface_get_material(s).duplicate()
			tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
			malha.surface_set_material(s, tinta)
		var no := MeshInstance3D.new()
		no.mesh = malha
		grupo.add_child(no)
	modelo.free()
	return grupo


func tinta(cor: String, metal := 0.0, aspero := 0.5, luz := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(cor)
	m.metallic = metal
	m.roughness = aspero
	if luz > 0.0:
		m.emission_enabled = true
		m.emission = Color(cor)
		m.emission_energy_multiplier = luz
	return m


func solido(pai: Node3D, malha: PrimitiveMesh, mat: Material, pos := Vector3.ZERO, giro := Vector3.ZERO) -> void:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = mat
	no.position = pos
	no.rotation = giro
	pai.add_child(no)


func tubo(raio: float, alto: float, topo := -1.0) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = raio
	m.top_radius = raio if topo < 0.0 else topo
	m.height = alto
	m.radial_segments = 48
	return m


func bola(raio: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = raio
	m.height = raio * 2.0
	return m


func chapa(pai: Node3D, pontos: Array, fundo: float, mat: Material, z := 0.0) -> void:
	var no := CSGPolygon3D.new()
	no.polygon = PackedVector2Array(pontos)
	no.depth = fundo
	no.position.z = z + fundo * 0.5
	no.material = mat
	pai.add_child(no)


func sol() -> Node3D:
	var g := Node3D.new()
	solido(g, bola(0.62), tinta("ffb02e", 0.0, 0.6, 0.45))
	var raio := tinta("ff8a1f", 0.0, 0.6, 0.35)
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8)
		var l := d.orthogonal() * 0.17
		chapa(g, [d * 0.74 - l, d * 1.16, d * 0.74 + l], 0.16, raio)
	return g


func lua() -> Node3D:
	var g := Node3D.new()
	var pontos := []
	for i in 33:
		pontos.append(Vector2.from_angle(deg_to_rad(lerpf(55.0, 305.0, i / 32.0))))
	for i in range(31, 0, -1):
		var t := i / 32.0
		pontos.append(Vector2(0.57 - 0.75 * sin(t * PI), lerpf(0.82, -0.82, t)))
	chapa(g, pontos, 0.25, tinta("7d93c8", 0.0, 0.8))
	return g


func relogio() -> Node3D:
	var g := Node3D.new()
	var deitado := Vector3(PI / 2, 0, 0)
	solido(g, tubo(0.86, 0.1), tinta("cdb98e", 0.0, 0.9), Vector3.ZERO, deitado)
	var aro := TorusMesh.new()
	aro.inner_radius = 0.8
	aro.outer_radius = 1.06
	aro.rings = 64
	solido(g, aro, tinta("d09a45", 0.8, 0.3), Vector3.ZERO, deitado)
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12)
		solido(g, tubo(0.07 if i % 3 == 0 else 0.035, 0.04), tinta("3a2416"), Vector3(d.x * 0.68, d.y * 0.68, 0.06), deitado)
	return g


func moeda() -> Node3D:
	var g := Node3D.new()
	var ouro := tinta("f2b434", 0.65, 0.32, 0.12)
	var deitado := Vector3(PI / 2, 0, 0)
	solido(g, tubo(1.0, 0.18), ouro, Vector3.ZERO, deitado)
	solido(g, tubo(0.8, 0.2), tinta("b9771c", 0.5, 0.45, 0.08), Vector3.ZERO, deitado)
	var pontos := []
	for i in 16: # estrela de oito pontas, como as do chapéu
		pontos.append(Vector2.from_angle(i * TAU / 16 + PI / 2) * (0.66 if i % 2 == 0 else 0.3))
	chapa(g, pontos, 0.12, ouro, 0.12)
	return g


func bala() -> Node3D:
	var g := Node3D.new()
	var latao := tinta("e0a43a", 0.7, 0.28, 0.08)
	for x: float in [-0.62, 0.0, 0.62]:
		var y := -0.12 if x == 0.0 else 0.0
		solido(g, tubo(0.25, 1.2), latao, Vector3(x, -0.35 - y, 0))
		solido(g, tubo(0.28, 0.1), latao, Vector3(x, -0.98 - y, 0))
		solido(g, tubo(0.21, 0.36, 0.17), tinta("b5623a", 0.6, 0.35, 0.05), Vector3(x, 0.42 - y, 0))
		var ponta := bola(0.17)
		ponta.height = 0.6
		solido(g, ponta, tinta("b5623a", 0.6, 0.35, 0.05), Vector3(x, 0.6 - y, 0))
	return g


func rifle() -> Node3D:
	var g := Node3D.new()
	var aco := tinta("8b929c", 0.75, 0.32)
	var latao := tinta("d9a040", 0.7, 0.3)
	var madeira := tinta("9a4f22", 0.0, 0.45)
	var deitado := Vector3(0, 0, PI / 2)
	solido(g, tubo(0.028, 0.98), aco, Vector3(0.42, 0.075, 0), deitado)
	solido(g, tubo(0.024, 0.84), aco, Vector3(0.36, 0.015, 0), deitado)
	chapa(g, [Vector2(0.02, 0.055), Vector2(0.46, 0.05), Vector2(0.46, -0.02), Vector2(0.02, -0.05)], 0.09, madeira)
	chapa(g, [Vector2(-0.22, 0.09), Vector2(0.03, 0.09), Vector2(0.03, -0.06), Vector2(-0.22, -0.06)], 0.07, latao)
	chapa(g, [Vector2(-0.21, 0.085), Vector2(-0.31, 0.05), Vector2(-0.52, 0.05), Vector2(-0.9, 0.02), Vector2(-0.9, -0.22), Vector2(-0.5, -0.09), Vector2(-0.32, -0.07), Vector2(-0.21, -0.055)], 0.08, madeira)
	chapa(g, [Vector2(-0.9, 0.025), Vector2(-0.925, 0.02), Vector2(-0.925, -0.23), Vector2(-0.9, -0.225)], 0.09, latao)
	var alca := TorusMesh.new()
	alca.inner_radius = 0.05
	alca.outer_radius = 0.075
	solido(g, alca, aco, Vector3(-0.29, -0.12, 0), Vector3(PI / 2, 0, 0))
	solido(g, alca, aco, Vector3(-0.17, -0.09, 0), Vector3(PI / 2, 0, 0))
	chapa(g, [Vector2(-0.22, 0.09), Vector2(-0.25, 0.15), Vector2(-0.2, 0.14), Vector2(-0.18, 0.09)], 0.03, aco)
	chapa(g, [Vector2(0.86, 0.1), Vector2(0.89, 0.14), Vector2(0.9, 0.1)], 0.02, latao)
	return g


func peixeira() -> Node3D:
	var g := Node3D.new()
	g.rotation.z = 0.12
	var fio := [Vector2(-0.22, 0.1), Vector2(0.55, 0.13), Vector2(0.72, 0.1), Vector2(0.88, 0.02), Vector2(0.72, -0.07), Vector2(0.5, -0.12), Vector2(-0.22, -0.11)]
	chapa(g, fio, 0.02, tinta("dfe5ea", 0.75, 0.25, 0.05))
	chapa(g, [Vector2(-0.22, 0.1), Vector2(0.55, 0.13), Vector2(0.72, 0.1), Vector2(0.5, 0.07), Vector2(-0.22, 0.05)], 0.034, tinta("8d959e", 0.7, 0.35))
	chapa(g, [Vector2(-0.27, 0.13), Vector2(-0.21, 0.13), Vector2(-0.21, -0.15), Vector2(-0.27, -0.15)], 0.09, tinta("d9a040", 0.7, 0.3))
	chapa(g, [Vector2(-0.27, 0.075), Vector2(-0.55, 0.085), Vector2(-0.86, 0.1), Vector2(-0.9, 0.0), Vector2(-0.86, -0.12), Vector2(-0.7, -0.07), Vector2(-0.45, -0.1), Vector2(-0.27, -0.08)], 0.08, tinta("8a4420", 0.0, 0.45))
	for x: float in [-0.38, -0.56, -0.74]:
		solido(g, tubo(0.026, 0.1), tinta("e8b655", 0.7, 0.3), Vector3(x, 0, 0), Vector3(PI / 2, 0, 0))
	return g
