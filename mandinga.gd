extends Node3D
## Mandingas: o elemento escolhido entra nos golpes e tiros (4 de mana) ou sai da mão como magia (20 de mana).
## Quando dois elementos se encontram, no Capanga ou no chão, eles se fundem. Regras e números: native/elementos.h.
## Testes: teste_elementos.gd (regras) e teste_mandinga.gd (jogo)

const Agua := preload("res://agua.gd")
const Feitico := preload("res://feitico.gd")
enum { NADA, FOGO, AGUA, RAIO, VENENO, VENTO, TERRA, NEVOA, LAVA, LABAREDA, EXPLOSAO, FUMACA, GELO, TEMPESTADE, LAMA, PECONHA, TROVAO, VIDRO, PARALISIA, MIASMA, PRAGA, POEIRA, TOTAL }
const NOMES := ["", "Fogo", "Água", "Raio", "Veneno", "Vento", "Terra", "Névoa", "Lava", "Labareda", "Explosão", "Fumaça tóxica", "Gelo", "Tempestade", "Lama", "Peçonha", "Trovão", "Vidro", "Paralisia", "Miasma", "Praga", "Poeira"]
const CORES := [Color.WHITE, Color("ff7a24"), Color("4aa3df"), Color("ffe45c"), Color("8fce3a"), Color("cfe8e0"), Color("b07a45"),
	Color("d5dde0"), Color("ff4a12"), Color("ffa030"), Color("ffcf6a"), Color("7d8a4a"), Color("a8e4ff"), Color("8fb4ff"), Color("6b4a2e"),
	Color("6fae4e"), Color("f4f0a0"), Color("bfe8d8"), Color("d6e85a"), Color("9cc455"), Color("7a7a34"), Color("d8b987")]
const SONS := ["", "el_fogo", "el_agua", "el_raio", "el_veneno", "el_vento", "el_terra"]
const CELULA := 0.625 # m; metade da célula do mapa
const CUSTO_GOLPE := 4.0
const CUSTO_MAGIA := 20.0
const RECUPERA := 4.0 # mana por segundo
const ESPERA := 0.8 # s entre magias
const PREPARO := 0.16 # s da mão subindo até a magia sair
const ALCANCE := 14.0 # m
const RAPIDEZ := 17.0 # m/s
const RAIO_MAGIA := 1.3 # m
const RAIO_GOLPE := 0.5 # m, no chão, quando a arma não acerta ninguém
const NA_ARMA := 0.6 # tamanho do efeito num golpe ou tiro, perto do da magia
const EMPURRA := 6.0 # m/s do empurrão
const CAPANGA := 0 # número de cada corpo nas contas
const LAMPIAO := 1
const QUADRO := 0.1 # s entre desenhos do chão
const MAXIMO := 400 # chamas e nuvens ao mesmo tempo

var quente := false
var quente_completa := false
var mapa: Node3D
var jogo: Node2D
var gesto: SkeletonModifier3D
var escolhido := NADA
var espera := 0.0
var corpos := PackedFloat32Array() # última conta: ver e_passo em native/base_visual.cpp
var empurrao := Vector3.ZERO
var tamanho: Vector2i # do campo, em células
var origem: Vector2 # canto do campo no mundo
var campo: ImageTexture
var solo := MeshInstance3D.new()
var chamas := MultiMesh.new()
var luz := OmniLight3D.new()
var brilho: CPUParticles3D # na arma
var ativo := false # há algo no chão para desenhar
var quadro := 0.0


func _init(m: Node3D, j: Node2D) -> void:
	mapa = m
	jogo = j
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	corpos.resize(14)
	var area: Rect2i = mapa.grade.region
	tamanho = Vector2i(Vector2(area.size) * mapa.CELULA / CELULA)
	origem = (Vector2(area.position) - Vector2.ONE * 0.5) * mapa.CELULA
	Elementos.inicia(tamanho.x, tamanho.y, mato())
	campo = ImageTexture.create_from_image(Image.create_empty(tamanho.x, tamanho.y, false, Image.FORMAT_RGBF))
	var lado := Vector2(tamanho) * CELULA
	RenderingServer.global_shader_parameter_set("queimado", campo)
	RenderingServer.global_shader_parameter_set("queimado_area", Vector4(origem.x, origem.y, lado.x, lado.y))

	var plano := PlaneMesh.new()
	plano.size = lado
	var tinta := ShaderMaterial.new()
	tinta.shader = preload("res://elementos.gdshader")
	tinta.set_shader_parameter("campo", campo)
	tinta.set_shader_parameter("celulas", Vector2(tamanho))
	tinta.set_shader_parameter("cores", PackedColorArray(CORES))
	tinta.render_priority = 1 # por cima da água, de qualquer lado da câmera
	plano.material = tinta
	solo.mesh = plano
	solo.position = Vector3(origem.x + lado.x * 0.5, 0.022, origem.y + lado.y * 0.5)
	solo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	solo.hide()
	add_child(solo)

	var folha := QuadMesh.new()
	folha.center_offset = Vector3(0, 0.5, 0)
	folha.material = ShaderMaterial.new()
	folha.material.shader = preload("res://chama.gdshader")
	folha.material.render_priority = 2
	chamas.transform_format = MultiMesh.TRANSFORM_3D
	chamas.use_colors = true
	chamas.use_custom_data = true
	chamas.mesh = folha
	chamas.instance_count = MAXIMO
	chamas.visible_instance_count = 0
	chamas.custom_aabb = AABB(Vector3(origem.x, 0, origem.y), Vector3(lado.x, 3, lado.y))
	var no := MultiMeshInstance3D.new()
	no.multimesh = chamas
	no.add_to_group("sempre") # ceu.gd esconde os outros MultiMesh na qualidade baixa
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	solo.add_sibling(no)
	luz.omni_range = 7.0
	luz.light_energy = 0.0
	luz.hide() # apagada, ainda ocuparia uma das 8 luzes do chão
	add_child(luz)

	brilho = mapa.impacto.particulas(mapa.impacto.moldes["brilho"], 10, 0.45, Color.WHITE, Vector3.ZERO, Vector3.UP)
	brilho.finished.disconnect(brilho.queue_free)
	brilho.reparent(self)
	brilho.one_shot = false
	brilho.explosiveness = 0.0
	brilho.emitting = false
	brilho.scale_amount_min = 0.25
	brilho.scale_amount_max = 0.6
	brilho.gravity = Vector3(0, 0.6, 0)
	brilho.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	brilho.emission_sphere_radius = 0.12

	add_to_group("quality_settings")
	apply_quality.call_deferred()


## Alta e Ultra têm shaders a mais: aquece de novo na primeira vez em que entram.
func apply_quality() -> void:
	var completa: bool = SaveManager.quality in ["alta", "ultra"]
	if not quente or (completa and not quente_completa):
		quente = true
		quente_completa = completa
		aquece()


## Desenha cada magia uma vez numa tela à parte, ao abrir o mapa: a placa prepara os shaders aqui, e não no meio do combate.
func aquece() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var tela := SubViewport.new()
	tela.size = Vector2i(64, 64)
	tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(tela)
	var fundo: Vector3 = mapa.hero.position + Vector3(0, -150, 0) # debaixo do chão: a mesma luz e névoa do mapa, sem aparecer
	var olho := Camera3D.new()
	olho.position = fundo + Vector3(0, 2, 9)
	tela.add_child(olho)
	for id in range(FOGO, TOTAL):
		var f := Feitico.new(mapa)
		tela.add_child(f)
		if id == FOGO:
			f.prepara()
		f.toca(id, fundo)
		if id <= TERRA:
			f.voa(id)
	await get_tree().create_timer(1.0, true).timeout
	tela.queue_free()


## O que há para queimar em cada célula, de 0 a 1; -1 é a poça.
func mato() -> PackedFloat32Array:
	var m := PackedFloat32Array()
	m.resize(tamanho.x * tamanho.y)
	var soma := func(p: Vector3, meio: float, volta: float) -> void:
		var c := Vector2i(na_grade(p).floor())
		for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if Rect2i(Vector2i.ZERO, tamanho).has_point(n):
				m[n.y * tamanho.x + n.x] = minf(1.0, m[n.y * tamanho.x + n.x] + (volta if d else meio))
	for p: Vector3 in mapa.vegetacao.tufos:
		soma.call(p, 0.6, 0.2)
	for lugares: Dictionary in [mapa.PECAS, mapa.ENTORNO]:
		for c: Vector2i in lugares:
			if lugares[c][0] in ["arbusto", "arbusto-seco"]:
				soma.call(mapa.mundo(c), 1.0, 1.0)
	for y in tamanho.y:
		for x in tamanho.x:
			var p := no_mundo(Vector2i(x, y))
			if ((Vector2(p.x, p.z) - Agua.CENTRO) / Agua.RAIOS).length() < 0.95:
				m[y * tamanho.x + x] = -1.0
	return m


func na_grade(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - origem) / CELULA


func no_mundo(c: Vector2i) -> Vector3:
	var p := origem + (Vector2(c) + Vector2.ONE * 0.5) * CELULA
	return Vector3(p.x, 0, p.y)


func lugar_capanga() -> Vector3:
	return jogo.para_3d(jogo.capanga_anchor.position)


## Escolhe o elemento; a mesma tecla de novo guarda.
func escolhe(id: int) -> void:
	escolhido = NADA if id == escolhido else id
	AudioManager.play_ui_click()


func gasta(quanto: float) -> bool:
	if GameState.mana < quanto:
		mapa.combate.avisa("SEM MANA", Color("7fb8ea"))
		return false
	GameState.mana -= quanto
	return true


## A cada passo da física, com o jogo andando.
func passo(delta: float) -> void:
	GameState.mana = minf(GameState.MANA_MAX, GameState.mana + RECUPERA * delta)
	espera = maxf(0.0, espera - delta)
	var c := na_grade(lugar_capanga()) if jogo.capanga_active else Vector2(NAN, NAN)
	var l := na_grade(mapa.hero.position)
	corpos = Elementos.passo(delta, PackedFloat32Array([c.x, c.y, l.x, l.y]))
	if corpos[6] > 0.0:
		empurrao = mapa.hero.position.direction_to(lugar_capanga()) * corpos[6]
	if empurrao != Vector3.ZERO:
		var anda := empurrao.limit_length(EMPURRA * delta)
		empurrao -= anda
		if jogo.capanga_active and mapa.reta_livre(lugar_capanga(), lugar_capanga() + anda):
			jogo.capanga_anchor.position = jogo.para_2d(lugar_capanga() + anda)
		else:
			empurrao = Vector3.ZERO
	if corpos[0] > 0.0:
		jogo.dano_elemental(int(corpos[0]), CORES[int(corpos[4])])
	if corpos[7] > 0.0:
		jogo.queima_lampiao(int(corpos[7]))


func capanga_estado() -> int:
	return int(corpos[4])


func capanga_travado() -> bool:
	return corpos[2] > 0.0


func capanga_cego() -> bool:
	return corpos[3] > 0.0


func capanga_ritmo() -> float:
	return 1.0 - corpos[1]


## Só molhado, o Lampião anda normal: senão atravessar a poça o deixaria lento por segundos.
func lampiao_ritmo() -> float:
	return 1.0 if int(corpos[11]) == AGUA else 1.0 - corpos[8]


## Golpe ou tiro que feriu o Capanga.
func na_arma() -> void:
	if escolhido != NADA and jogo.capanga_active and gasta(CUSTO_GOLPE):
		pega_nele(escolhido, NA_ARMA)


## Bala ou facão que bateu no cenário.
func no_cenario(onde: Vector3) -> void:
	if escolhido != NADA and gasta(CUSTO_GOLPE):
		pega_no_chao(escolhido, onde, RAIO_GOLPE)


func pega_nele(id: int, tamanho := 1.0) -> void:
	var ficou: int = Elementos.atinge(CAPANGA, id, 1.0)
	mostra(ficou, id, lugar_capanga() + Vector3(0, 1.1, 0), tamanho)


func pega_no_chao(id: int, onde: Vector3, raio: float, anuncia := true) -> int:
	var c := na_grade(onde)
	var ficou: int = Elementos.lanca(id, PackedFloat32Array([c.x, c.y, raio / CELULA]))
	ativo = true
	if anuncia:
		mostra(ficou if ficou != NADA else id, id, onde, 1.0 if raio > RAIO_GOLPE else NA_ARMA)
	return ficou


## Clarão, som e, na fusão, o nome.
func mostra(ficou: int, chegou: int, onde: Vector3, tamanho: float) -> void:
	var f := Feitico.new(mapa)
	add_child(f)
	f.toca(ficou, Vector3(onde.x, 0, onde.z), tamanho)
	AudioManager.play_sfx_3d(SONS[chegou], onde, randf_range(0.94, 1.06), -2.0)
	if not f.acesa:
		clareia(CORES[ficou], onde)
	if ficou > TERRA:
		for a in range(FOGO, TERRA + 1): # a fusão soa como os dois elementos juntos
			if a != chegou and Elementos.funde(a, chegou) == ficou:
				AudioManager.play_sfx_3d(SONS[a], onde, 0.85, -3.0)
		jogo._spawn_popup(NOMES[ficou].to_upper(), jogo.para_2d(onde - mapa.camera.global_basis.x * 1.1), CORES[ficou].lightened(0.25), 17, true, 0.9)


func clareia(cor: Color, onde: Vector3) -> void:
	var clarao := OmniLight3D.new()
	clarao.light_color = cor
	clarao.omni_range = 4.5
	clarao.light_energy = 2.2
	add_child(clarao)
	clarao.global_position = onde + Vector3(0, 0.4, 0)
	var some := clarao.create_tween()
	some.tween_property(clarao, "light_energy", 0.0, 0.25)
	some.tween_callback(clarao.queue_free)


## Magia: verdadeiro se saiu.
func lanca() -> bool:
	if escolhido == NADA:
		mapa.combate.avisa("ESCOLHA DE 1 A 6")
		return false
	if espera > 0.0 or not jogo.pode_andar() or jogo.is_reloading or mapa.bebe.active or mapa.loco.esquiva > 0.0 or mapa.combate.defendendo:
		return false
	if not gasta(CUSTO_MAGIA):
		return false
	espera = ESPERA
	if mapa.em_iso:
		var vai: Vector3 = no_cursor() - mapa.hero.position
		create_tween().tween_property(mapa.hero, "rotation:y", mapa.hero.rotation.y + angle_difference(mapa.hero.rotation.y, atan2(vai.x, vai.z)), 0.12)
	else:
		mapa.combate.virado = 0.55 # o corpo olha para onde a câmera olha
	gesto.comeca_magia()
	var id := escolhido
	get_tree().create_timer(PREPARO, false, true).timeout.connect(func() -> void: solta(id))
	return true


## Na isométrica o alvo é o ponto do chão sob o cursor.
func no_cursor() -> Vector3:
	var tela := get_viewport().get_mouse_position()
	var de: Vector3 = mapa.camera.project_ray_origin(tela)
	var dir: Vector3 = mapa.camera.project_ray_normal(tela)
	return de - dir * de.y / minf(dir.y, -0.01)


func solta(id: int) -> void:
	var mira: Array = mapa.impacto.mira(false)
	var de: Vector3 = mira[0]
	var dir: Vector3 = mira[1]
	if mapa.em_iso:
		de = mapa.hero.position + Vector3(0, 1.4, 0)
		dir = de.direction_to(no_cursor())
	var toque: Array = mapa.impacto.acha(de, dir, ALCANCE)
	var ate: Vector3 = toque[0] if toque else de + dir * ALCANCE
	if jogo.capanga_active: # para nele, se estiver no caminho
		var peito := lugar_capanga() + Vector3(0, 1.0, 0)
		var perto := Geometry3D.get_closest_point_to_segment(peito, de, ate)
		if Vector2(perto.x - peito.x, perto.z - peito.z).length() < 0.5 and absf(perto.y - peito.y) < 1.0:
			ate = perto
	var mao: Vector3 = gesto.mao_no_mundo()
	var bola := Node3D.new()
	add_child(bola)
	bola.global_position = mao
	var f := Feitico.new(mapa)
	bola.add_child(f)
	f.voa(id)
	var facho := OmniLight3D.new()
	facho.light_color = CORES[id]
	facho.light_energy = 0.9
	facho.omni_range = 4.0
	bola.add_child(facho)
	AudioManager.play_sfx(SONS[id], 1.25, -9.0)
	var voo := bola.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	voo.tween_property(bola, "global_position", ate, maxf(mao.distance_to(ate) / RAPIDEZ, 0.05))
	voo.tween_callback(func() -> void:
		bola.queue_free()
		chega(id, ate))


func chega(id: int, onde: Vector3) -> void:
	var falta := lugar_capanga() - onde
	var acertou: bool = jogo.capanga_active and Vector2(falta.x, falta.z).length() < RAIO_MAGIA
	pega_no_chao(id, onde, RAIO_MAGIA, not acertou) # nele e no chão: um clarão e um nome só
	if acertou:
		pega_nele(id)


func _process(delta: float) -> void:
	acende_arma()
	quadro -= delta
	if ativo and quadro <= 0.0:
		quadro = QUADRO
		desenha()


## Só com a arma na mão.
func acende_arma() -> void:
	var a: SkeletonModifier3D = mapa.armas
	var rifle: bool = jogo.current_weapon == jogo.Weapon.RIFLE
	var na_mao: bool = escolhido != NADA and (a.saque.carabina if rifle else a.saque.peixeira) > 0.6
	brilho.emitting = na_mao and mapa.combate.mira < 0.5
	if na_mao:
		brilho.color = Color(CORES[escolhido], 0.4)
		brilho.global_position = a.boca() if rifle else a.peixeira.global_transform * Vector3(0, 0, -0.3)


## Passa o campo para a textura e põe chamas e nuvens nas células vivas.
func desenha() -> void:
	var c: PackedFloat32Array = Elementos.chao()
	campo.update(Image.create_from_data(tamanho.x, tamanho.y, false, Image.FORMAT_RGBF, c.to_byte_array()))
	var n := 0
	var vivo := false
	var fogos: Array[Vector3] = []
	var claro: Color = mapa.impacto.claro()
	var forca := 0.5 if SaveManager.quality == "baixa" else 1.0
	for k in tamanho.x * tamanho.y:
		var id := int(c[k * 3])
		if id == NADA:
			vivo = vivo or c[k * 3 + 2] > 0.01
			continue
		vivo = true
		var nuvem := id in [NEVOA, FUMACA, MIASMA, POEIRA]
		if not nuvem and id not in [FOGO, LABAREDA, LAVA]:
			continue
		var p := no_mundo(Vector2i(k % tamanho.x, k / tamanho.x))
		if not nuvem:
			fogos.append(p)
		var quantas := 1 if nuvem or id == LAVA or forca < 1.0 else 2
		for i in quantas:
			if n >= MAXIMO:
				break
			var a := fposmod(sin(k * 12.9898 + i * 78.233) * 43758.5453, 1.0) # sempre o mesmo lugar na célula
			var b := fposmod(a * 91.7, 1.0)
			var resta := smoothstep(0.0, 0.3, c[k * 3 + 1])
			var lado := Vector2(1.7, 1.3) if nuvem else Vector2(0.5, 0.35 if id == LAVA else 0.75 + 0.4 * b) * (1.35 if id == LABAREDA else 1.0)
			chamas.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(lado.x, lado.y * lerpf(0.4, 1.0, resta), lado.x)), p + Vector3(a - 0.5, 0.0, b - 0.5) * CELULA * 0.8))
			chamas.set_instance_color(n, CORES[id] * claro if nuvem else CORES[id])
			chamas.set_instance_custom_data(n, Color(a, float(nuvem), resta, 0))
			n += 1
	chamas.visible_instance_count = n
	ilumina(fogos)
	solo.visible = vivo
	ativo = vivo


## Uma luz só, no fogo mais perto do Lampião e nos que estão em volta desse.
func ilumina(fogos: Array[Vector3]) -> void:
	if fogos.is_empty():
		luz.light_energy = 0.0
		luz.hide()
		return
	var perto := fogos[0]
	for p in fogos:
		if p.distance_squared_to(mapa.hero.position) < perto.distance_squared_to(mapa.hero.position):
			perto = p
	var soma := Vector3.ZERO
	var quantos := 0
	for p in fogos:
		if p.distance_to(perto) < 3.0:
			soma += p
			quantos += 1
	var alvo := soma / quantos + Vector3(0, 0.9, 0)
	luz.position = alvo if luz.light_energy == 0.0 else luz.position.lerp(alvo, 0.4)
	luz.show()
	luz.light_energy = minf(2.4, 0.7 + quantos * 0.12)
	luz.light_color = Color("ff8a3a")
