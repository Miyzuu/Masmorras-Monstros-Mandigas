extends SceneTree
## Teste da locomoção com teclas simuladas no mapa de verdade; também mede o deslize do pé.
## godot --headless --path . --fixed-fps 60 --script res://teste_locomocao.gd

var mapa: Node3D
var loco: RefCounted
var esqueleto: Skeleton3D
var falhas := 0
var vistos: Array[String] = []
var maior_salto := 0.0 # m/s de mudança do vetor em um quadro
var clipe_errado := 0
var antes := {}
var desde := 0 # quadros desde a última troca de clipe
var ultimo := ""
var deslize := {} # clipe, com os 16 quadros após a troca à parte: [metros deslizados, segundos de apoio, pior m/s]


func _initialize() -> void:
	mapa = load("res://mapa.tscn").instantiate()
	root.add_child(mapa)
	await process_frame
	loco = mapa.loco
	mapa.jogo.capanga_active = false
	esqueleto = mapa.hero.find_children("*", "Skeleton3D", true, false)[0]

	await comeca()
	await teclas([KEY_D], 90)
	confere("andar", vistos == ["caminhada"] and is_equal_approx(loco.rapidez, loco.ANDAR), vistos)
	var d: Vector3 = mapa.hero.velocity.normalized()
	confere("direção pela câmera", d.dot(Vector3(1, 0, -1).normalized()) > 0.99, d)
	mapa.gira_camera(Vector2(-PI / 2 / mapa.MOUSE, 0))
	await teclas([KEY_W], 60)
	d = mapa.hero.velocity.normalized()
	confere("W segue a câmera girada", d.dot(-mapa.camera.global_basis.z.slide(Vector3.UP).normalized()) > 0.99, d)
	await teclas([KEY_D], 60)
	var de: Vector3 = mapa.hero.position
	await teclas([], 60)
	confere("parada curta", vistos == ["caminhada", "parado"] and loco.rapidez == 0.0 and de.distance_to(mapa.hero.position) < 0.8, [vistos, de.distance_to(mapa.hero.position)])

	await comeca()
	await teclas([KEY_SHIFT], 20)
	confere("só Shift não anda", loco.rapidez == 0.0, loco.rapidez)
	await teclas([KEY_D, KEY_SHIFT], 90)
	confere("arranque e corrida", vistos == ["arranque", "corrida"] and is_equal_approx(loco.rapidez, loco.CORRER), vistos)
	de = mapa.hero.position
	await teclas([], 20)
	confere("freada aos poucos", loco.rapidez > 1.0 and loco.rapidez < loco.CORRER, loco.rapidez)
	await teclas([], 100)
	confere("freada", vistos == ["arranque", "corrida", "parada", "parado"] and loco.rapidez == 0.0, vistos)
	print("distância da freada: %.2f m" % de.distance_to(mapa.hero.position))

	await comeca()
	await teclas([KEY_D, KEY_SHIFT], 80)
	await teclas([KEY_D], 90)
	confere("soltar o Shift", vistos == ["arranque", "corrida", "caminhada"] and is_equal_approx(loco.rapidez, loco.ANDAR), vistos)
	await teclas([KEY_D, KEY_SHIFT], 60)
	confere("Shift andando", vistos.slice(3) == ["corrida"] and is_equal_approx(loco.rapidez, loco.CORRER), vistos)

	# solta em pontos diferentes da passada: a freada sempre entra e nunca acelera
	for extra in range(0, 46, 5):
		await comeca()
		await teclas([KEY_D, KEY_SHIFT], 60 + extra)
		await teclas([], 25)
		confere("freada na passada +%d" % extra, vistos.has("parada"), vistos)
		await teclas([], 75)
		confere("fim da freada +%d" % extra, vistos[-1] == "parado" and loco.rapidez == 0.0, vistos)

	for caso in [[30, [KEY_D, KEY_SHIFT], "corrida"], [40, [KEY_D, KEY_SHIFT], "corrida"], [45, [KEY_D], "caminhada"]]:
		await comeca()
		await teclas([KEY_D, KEY_SHIFT], 80)
		await teclas([], caso[0])
		var freando: bool = loco.clipe == "parada"
		await teclas(caso[1], 80)
		confere("interromper a freada", freando and loco.clipe == caso[2] and loco.rapidez > 1.0, vistos)

	# corre contra a borda leste: para, volta a "parado" e sai dali quando a direção muda
	await comeca(Vector2i(18, 6))
	await teclas([KEY_D, KEY_S, KEY_SHIFT], 120)
	confere("colisão", loco.clipe == "parado" and mapa.grade.region.has_point(mapa.celula(mapa.hero.position)), [vistos, mapa.hero.position])
	vistos.clear()
	await teclas([KEY_D, KEY_S, KEY_SHIFT], 60)
	confere("encostado sem piscar", vistos.is_empty(), vistos)
	await teclas([KEY_A, KEY_W], 60)
	confere("sair da parede", loco.clipe == "caminhada", vistos)

	await comeca()
	mapa.ir_para(mapa.hero.position + Vector3(2, 0, 0))
	await teclas([], 180)
	confere("clique perto anda", vistos == ["caminhada", "parado"], vistos)
	await comeca()
	var alvo: Vector3 = mapa.hero.position + Vector3(9, 0, 0)
	mapa.ir_para(alvo)
	await teclas([], 360)
	confere("clique longe corre e chega", vistos == ["arranque", "corrida", "caminhada", "parado"] and alvo.distance_to(mapa.hero.position) < 0.05, [vistos, mapa.hero.position - alvo])

	# clique para trás correndo: faz a curva, não corre de costas
	await comeca(Vector2i(2, 14))
	mapa.ir_para(mapa.hero.position + Vector3(9, 0, 0))
	await teclas([], 80)
	alvo = mapa.hero.position - Vector3(6, 0, 0)
	mapa.ir_para(alvo)
	await teclas([], 360)
	confere("clique para trás", alvo.distance_to(mapa.hero.position) < 0.05, mapa.hero.position - alvo)

	# bate na borda em várias fases da passada: para uma vez só
	for i in 8:
		await comeca(Vector2i(16, 6))
		mapa.hero.position.x += i * 0.13
		await teclas([KEY_D, KEY_S, KEY_SHIFT], 130)
		confere("bate uma vez %d" % i, vistos.count("arranque") == 1 and vistos[-1] == "parado", vistos)

	# solta tudo logo depois de apertar o Shift: nada de piscar corrida
	for i in range(4, 24, 3):
		await comeca()
		await teclas([KEY_D], 60)
		await teclas([KEY_D, KEY_SHIFT], i)
		await teclas([], 100)
		confere("Shift curto +%d" % i, vistos in [["caminhada", "parado"], ["caminhada", "corrida", "parada", "parado"]], vistos)

	confere("velocidade sem salto", maior_salto < 0.6, maior_salto)
	confere("clipe tocado é o pedido", clipe_errado == 0, clipe_errado)
	print("maior mudança de velocidade em um quadro: %.3f m/s" % maior_salto)
	for c: String in deslize:
		var x: Array = deslize[c]
		print("deslize %s: média %.3f m/s, pior quadro %.2f m/s, apoio medido %.1f s" % [c, x[0] / x[1], x[2], x[1]])
		confere("deslize " + c, c.ends_with("(troca)") or x[0] / x[1] < 0.2, x)
	print("TESTE locomoção falhas=", falhas)
	quit(falhas)


## Volta ao ponto de partida, parado, em área livre.
func comeca(c := Vector2i(-3, 14)) -> void:
	await teclas([], 100)
	mapa.route.clear()
	mapa.hero.position = mapa.mundo(c)
	mapa.hero.rotation.y = PI * 3 / 4
	mapa.giro.y = PI / 4 # as direções deste teste contam com esta vista
	antes.clear()
	await teclas([], 5)
	vistos.clear()


func teclas(quais: Array, quadros: int) -> void:
	for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = k in quais
		Input.parse_input_event(e)
	for i in quadros:
		var v: Vector3 = loco.rumo * loco.rapidez
		var livre: bool = loco.batida == 0
		await process_frame
		if livre and loco.batida == 0:
			maior_salto = maxf(maior_salto, (loco.rumo * loco.rapidez).distance_to(v))
		if loco.clipe != mapa.anim.assigned_animation:
			clipe_errado += 1
		if loco.clipe != "parado" or not vistos.is_empty():
			if vistos.is_empty() or vistos[-1] != loco.clipe:
				vistos.append(loco.clipe)
		mede()


## Pé apoiado = ponta do pé rente ao chão em dois quadros seguidos.
func mede() -> void:
	desde = desde + 1 if ultimo == loco.clipe else 0
	ultimo = loco.clipe
	for lado in ["pe_L", "pe_R"]:
		var p: Vector3 = mapa.hero.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(lado)).origin
		var a: Vector3 = antes.get(lado, Vector3.INF)
		antes[lado] = p
		if loco.batida > 0 or p.y > 0.036 or a.y > 0.036 or p.distance_to(a) > 0.2:
			continue
		var s := Vector2(p.x - a.x, p.z - a.z).length()
		var x: Array = deslize.get_or_add(loco.clipe + (" (troca)" if desde < 16 else ""), [0.0, 0.0, 0.0])
		x[0] += s
		x[1] += 1.0 / 60
		x[2] = maxf(x[2], s * 60)


func confere(nome: String, ok: bool, valor: Variant) -> void:
	if not ok:
		falhas += 1
		printerr("FALHA ", nome, " ", valor)
