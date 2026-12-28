extends "res://teste_combate.gd"
## Mandingas no jogo: teclas, mana, arma, magia, fusão, fogo no mato e efeitos no Capanga. Regras: teste_elementos.gd


func _initialize() -> void:
	await process_frame
	saves = root.get_node("SaveManager")
	estado = root.get_node("GameState")
	saves.set_storage_root_for_tests("user://teste_mandinga")
	saves.apply_settings_snapshot(saves.get_default_settings(), false)
	saves.create_new_game(1)
	await abre("res://scenes/exploration.tscn")
	var m: Node3D = mapa.mandinga
	var hud = jogo.realtime_hud

	# teclas e HUD
	coloca(3)
	confere("começa sem elemento", m.escolhido == m.NADA and hud.elemento == 0, m.escolhido)
	await bate_tecla(KEY_1)
	confere("tecla 1 escolhe fogo", m.escolhido == m.FOGO and hud.elemento == m.FOGO, m.escolhido)
	await bate_tecla(KEY_1)
	confere("a mesma tecla guarda", m.escolhido == m.NADA, m.escolhido)
	await bate_tecla(KEY_G)
	confere("sem elemento não há magia", estado.mana == estado.MANA_MAX, estado.mana)

	# arma: gasta 4, queima com o tempo e não repete a mandinga no dano do fogo
	coloca(2)
	m.escolhe(m.FOGO)
	var vida: float = jogo.capanga_hp
	jogo.current_weapon = jogo.Weapon.RIFLE
	jogo.golpeia(0.0, 0.99)
	var tiro: float = vida - jogo.capanga_hp
	confere("tiro com fogo gasta 4", is_equal_approx(estado.mana, estado.MANA_MAX - 4.0) and m.capanga_estado() == m.NADA, estado.mana)
	await quadros(300)
	confere("queimou 20 além do tiro", absf(vida - jogo.capanga_hp - tiro - 20.0) <= 2.0, [vida, tiro, jogo.capanga_hp])
	confere("apagou", m.capanga_estado() == m.NADA, m.capanga_estado())
	estado.mana = 1.0
	vida = jogo.capanga_hp
	jogo.player_attack_cooldown = 0.0
	jogo.golpeia(0.0, 0.99)
	await quadros(2)
	confere("sem mana a arma só fere", estado.mana < 2.0 and m.capanga_estado() == m.NADA and jogo.capanga_hp < vida, estado.mana)
	estado.mana = 0.0
	await quadros(60)
	confere("mana volta 4 por segundo", absf(estado.mana - 4.0) < 0.3, estado.mana)

	# magia de água e tiro de vento: gelo que trava
	estado.mana = 100.0
	coloca(3)
	m.escolhe(m.AGUA)
	await bate_tecla(KEY_G)
	confere("magia gasta 20", absf(estado.mana - 80.0) < 1.0 and m.gesto.active, estado.mana)
	confere("uma por vez", not m.lanca(), "")
	await quadros(40)
	confere("molhou", m.capanga_estado() == m.AGUA and is_equal_approx(m.capanga_ritmo(), 0.75), m.capanga_estado())
	confere("gesto acaba", not m.gesto.active, "")
	m.pega_nele(m.VENTO)
	await quadros(2)
	confere("água e vento: gelo", m.capanga_estado() == m.GELO and m.capanga_travado(), m.capanga_estado())
	jogo.capanga_state = jogo.EnemyState.CHASE
	jogo.heavy_warning_active = true
	var parado: Vector2 = jogo.capanga_anchor.position
	await quadros(30)
	confere("congelado não anda nem ataca", jogo.capanga_anchor.position == parado and not jogo.heavy_warning_active, jogo.capanga_anchor.position - parado)

	# névoa cega: perto dele e sem ataque
	Elementos.limpa(0)
	coloca(1)
	jogo.capanga_state = jogo.EnemyState.CHASE
	jogo.capanga_attack_cooldown = 0.0
	estado.player_hp = 100
	Elementos.atinge(0, m.NEVOA, 1.0)
	await quadros(60)
	confere("cego não ataca", m.capanga_cego() and estado.player_hp == 100, estado.player_hp)

	# empurrão do vento, em chão seco
	Elementos.inicia(m.tamanho.x, m.tamanho.y, m.mato())
	coloca(2)
	await quadros(2)
	var antes: Vector3 = m.lugar_capanga()
	m.pega_nele(m.VENTO)
	await quadros(14) # ele já volta a perseguir, o que desconta um pouco
	var andou: float = m.lugar_capanga().x - antes.x
	confere("vento empurra 1,2 m", andou > 0.6 and andou < 1.3, andou)

	# fogo no mato: desenha, fere o Lampião pela guarda, queima e não passa para quem morre
	jogo.capanga_active = false
	var alvo: Vector3 = mapa.vegetacao.tufos[40]
	m.pega_no_chao(m.FOGO, alvo, 1.0)
	await quadros(12)
	confere("chamas no mato", m.chamas.visible_instance_count > 0 and m.solo.visible and m.luz.light_energy > 0.0, m.chamas.visible_instance_count)
	mapa.leva_para(Vector3(alvo.x, 0, alvo.z))
	estado.player_hp = 100
	await quadros(90)
	confere("pisar no fogo fere", estado.player_hp < 100 and estado.player_hp > 80, estado.player_hp)
	coloca(3)
	Elementos.limpa(1)
	await quadros(60 * 25)
	confere("o fogo acaba", m.chamas.visible_instance_count == 0 and m.luz.light_energy == 0.0, m.chamas.visible_instance_count)

	# na qualidade baixa o fogo ainda aparece
	saves.apply_settings_snapshot({"quality": "baixa"}, false)
	await quadros(2)
	var folhas: Node3D = m.get_children().filter(func(no: Node) -> bool: return no is MultiMeshInstance3D)[0]
	confere("chamas na qualidade baixa", folhas.is_visible_in_tree(), "")
	saves.apply_settings_snapshot({"quality": "alta"}, false)
	# quem cai renasce limpo
	Elementos.atinge(1, m.LAVA, 1.0)
	estado.player_hp = 1
	jogo.queima_lampiao(50)
	await quadros(30)
	confere("renasce sem queimar", int(m.corpos[11]) == m.NADA and estado.player_hp > 30, [m.corpos[11], estado.player_hp])
	# as 21 magias montam em volume, sem folha 2D, e somem sozinhas
	await quadros(240)
	var antes_dos_feiticos: int = m.get_child_count()
	for id in range(m.FOGO, m.TOTAL):
		var f: Node3D = m.Feitico.new(mapa)
		m.add_child(f)
		f.toca(id, m.lugar_capanga())
		confere("magia em volume", f.get_child_count() > 0 and f.find_children("*", "SpriteBase3D", true, false).is_empty(), id)
	# trocar a qualidade com a magia no ar não tira o material dela
	var no_ar: Node3D = m.Feitico.new(mapa)
	m.add_child(no_ar)
	no_ar.toca(m.FOGO, m.lugar_capanga())
	for q: String in ["ultra", "alta"]:
		saves.apply_settings_snapshot({"quality": q}, false)
		await quadros(2)
		var pedacos := no_ar.find_children("*", "MultiMeshInstance3D", true, false)
		confere("material na troca para " + q, not pedacos.is_empty() and pedacos.all(func(n: Node) -> bool: return n.material_override is ShaderMaterial), pedacos.size())
	var poeira: Node3D = m.Feitico.new(mapa)
	m.add_child(poeira)
	poeira.toca(m.POEIRA, m.lugar_capanga())
	await quadros(30)
	var sombras := poeira.find_children("*", "MultiMeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	confere("a sombra da nuvem anda com ela", not sombras.is_empty() and sombras.all(func(n: Node3D) -> bool:
		var nuvem: MultiMeshInstance3D = n.get_parent()
		var igual: bool = n.global_transform.is_equal_approx(nuvem.global_transform) and n.multimesh == nuvem.multimesh
		for nome: String in ["t", "semente", "vida", "giro", "alto"]: # o que decide onde cada pedaço está
			igual = igual and n.material_override.get_shader_parameter(nome) == nuvem.material_override.get_shader_parameter(nome)
		return igual and n.material_override.get_shader_parameter("t") > 0.2), sombras.size())
	await quadros(240)
	confere("magias somem", m.get_child_count() == antes_dos_feiticos, [m.get_child_count(), antes_dos_feiticos])
	# isométrica: a magia vai para o cursor
	mapa.isometrica = true
	await quadros(4)
	estado.mana = 100.0
	m.espera = 0.0
	m.escolhido = m.TERRA
	confere("magia na isométrica", m.lanca() and mapa.combate.virado == 0.0, mapa.combate.virado)
	mapa.isometrica = false
	await quadros(60)

	# atravessar a poça não deixa o Lampião lento
	mapa.leva_para(Vector3(m.Agua.CENTRO.x, 0, m.Agua.CENTRO.y))
	await quadros(40)
	confere("molhado", int(m.corpos[11]) == m.AGUA and m.lampiao_ritmo() == 1.0, m.corpos)
	# pausado, nada anda
	estado.mana = 10.0
	paused = true
	await quadros(30)
	confere("pausa segura a mana", estado.mana == 10.0, estado.mana)
	paused = false
	# o Capanga que cai leva o estado junto
	jogo.capanga_active = true
	Elementos.atinge(0, m.VENENO, 1.0)
	jogo.capanga_active = false
	await quadros(2)
	confere("caiu, limpou", m.capanga_estado() == m.NADA, m.capanga_estado())

	for f in DirAccess.get_files_at("user://teste_mandinga"):
		DirAccess.remove_absolute("user://teste_mandinga/" + f)
	DirAccess.remove_absolute("user://teste_mandinga")
	print("TESTE mandinga falhas=", falhas)
	quit(falhas)


func bate_tecla(k: Key) -> void:
	await segura(k, true)
	await quadros(2)
	await segura(k, false)
	await quadros(2)


## Longe da poça, que apagaria o fogo e molharia o Capanga.
func coloca(longe: int) -> void:
	super(longe)
	mapa.leva_para(mapa.mundo(Vector2i(-2, 12)))
	jogo.player_anchor.position = jogo.para_2d(mapa.hero.position)
	jogo.capanga_anchor.position = jogo.para_2d(mapa.hero.position + Vector3(longe * 1.25, 0, 0))
