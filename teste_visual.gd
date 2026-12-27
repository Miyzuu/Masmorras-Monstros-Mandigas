extends SceneTree
## Água, lampiões, raios e efeitos por qualidade. Roda em verificar.sh
var falhas := 0


func confere(nome: String, certo: bool, valor: Variant = "") -> void:
	if not certo:
		falhas += 1
		printerr("FALHA ", nome, " ", valor)


func _initialize() -> void:
	await process_frame
	var saves := root.get_node("SaveManager")
	var relogio := root.get_node("Relogio")
	saves.set_storage_root_for_tests("user://teste_visual")
	saves.apply_settings_snapshot({"quality": "alta"}, false)
	var mapa: Node3D = load("res://mapa.tscn").instantiate()
	root.add_child(mapa)
	mapa.set_physics_process(false)
	mapa.jogo.set_physics_process(false)
	mapa.camera_segue = false
	relogio.set_process(false)
	relogio.hora = 9.0
	var poca := Vector3(mapa.Agua.CENTRO.x, 0, mapa.Agua.CENTRO.y)

	# a poça não muda a regra: dá para pisar nela, e nada nasce dentro
	confere("poça livre para andar", mapa.aberta(mapa.celula(poca)))
	confere("poça sem capim", not mapa.vegetacao.cabe(poca, true))
	for c: Vector2i in mapa.PECAS.keys() + mapa.ENTORNO.keys():
		confere("peça fora da poça", not mapa.Agua.dentro(mapa.mundo(c)), c)

	# espelho: um ponto e o reflexo dele caem no mesmo lugar da tela, invertido na horizontal
	mapa.enquadra(poca + Vector3(0, 1, 0), 0.3, -0.25)
	for i in 3:
		await process_frame
	confere("espelho ligado", mapa.agua.tela.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	var ponto := poca + Vector3(0.8, 1.2, -3)
	var fundo := Vector3(ponto.x, 2.0 * mapa.agua.NIVEL - ponto.y, ponto.z)
	var visto: Vector2 = mapa.camera.unproject_position(fundo) / mapa.camera.get_viewport().get_visible_rect().size
	var refletido: Vector2 = mapa.agua.olho.unproject_position(ponto) / Vector2(mapa.agua.tela.size)
	confere("reflexo no lugar", Vector2(1.0 - refletido.x, refletido.y).distance_to(visto) < 0.01, [visto, refletido])
	mapa.enquadra(poca + Vector3(0, 1, 6), PI, -0.2)
	for i in 3:
		await process_frame
	confere("espelho desligado fora da vista", mapa.agua.tela.render_target_update_mode == SubViewport.UPDATE_DISABLED)

	# de dia os lampiões não iluminam; à noite, sim
	confere("lampião apagado de dia", not mapa.luzes.focos[0].visible)
	relogio.hora = 21.0
	await process_frame
	await process_frame
	confere("lampião aceso à noite", mapa.luzes.focos[0].visible and mapa.luzes.focos[0].light_energy > 0.5)

	confere("todo lampião preso a uma peça", mapa.luzes.presos.size() == mapa.luzes.LAMPIOES.size(), mapa.luzes.presos)
	var pilar: Node3D = mapa.luzes.presos.values()[2]
	pilar.set_meta("some", true)
	mapa.luzes.acende(21.0)
	confere("lampião some com o pilar, a luz fica", not mapa.luzes.presos.keys()[2].visible and mapa.luzes.focos[2].visible)
	pilar.set_meta("some", false)

	# raios só com o sol à frente
	relogio.hora = 17.0
	mapa.enquadra(mapa.mundo(Vector2i(8, 6)) + mapa.OMBRO, PI / 2, 0.0)
	await process_frame
	await process_frame
	confere("raios contra o sol", mapa.luzes.raios.visible)
	mapa.enquadra(mapa.mundo(Vector2i(8, 6)) + mapa.OMBRO, -PI / 2, 0.0)
	await process_frame
	await process_frame
	confere("sem raios de costas", not mapa.luzes.raios.visible)

	mapa.enquadra(poca + Vector3(0, 1, 0), 0.3, -0.25)
	for q: Array in [["ultra", true, true], ["alta", true, true], ["media", false, true], ["baixa", false, false]]:
		saves.apply_settings_snapshot({"quality": q[0]}, false)
		for i in 3:
			await process_frame
		var env: Environment = mapa.ceu.env
		confere("efeitos " + q[0], env.ssao_enabled == q[1] and env.glow_enabled == q[1] and env.adjustment_enabled == q[2])
		confere("espelho " + q[0], (mapa.agua.tela.render_target_update_mode == SubViewport.UPDATE_ALWAYS) == q[1])
		confere("água sem cópia de material " + q[0], mapa.agua.get_active_material(0) == mapa.agua.tinta)
	print("TESTE visual falhas=", falhas)
	quit(falhas)
