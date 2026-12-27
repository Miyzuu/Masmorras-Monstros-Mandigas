extends "res://teste_jogo.gd"
## Esquiva, clique, mira, defesa e energia, com teclas e botões de verdade.
## godot --headless --path . --fixed-fps 60 --script res://teste_combate.gd


func _initialize() -> void:
	await process_frame
	saves = root.get_node("SaveManager")
	estado = root.get_node("GameState")
	saves.set_storage_root_for_tests("user://teste_combate")
	saves.apply_settings_snapshot(saves.get_default_settings(), false)
	saves.create_new_game(1)
	await abre("res://scenes/exploration.tscn")
	var c: RefCounted = mapa.combate
	coloca(2)

	# guardadas: carabina com o bico para baixo, do ombro ao quadril oposto; peixeira dentro da bainha
	var armas: SkeletonModifier3D = mapa.armas
	await quadros(3)
	var bico: Vector3 = armas.carabina.transform * Vector3(0, 0.049, -0.66)
	var coronha: Vector3 = armas.carabina.transform * Vector3(0, -0.06, 0.3)
	confere("carabina a tiracolo", bico.y < coronha.y - 0.6 and bico.x < -0.1 and coronha.x > 0.1 and bico.z < 0.0, [bico, coronha])
	confere("nada enterrado no pé das peças", mapa.find_children("*", "MultiMeshInstance3D", true, false).size() > 0 and mapa.no_pe(mapa.mundo(Vector2i(5, 9))) and not mapa.no_pe(mapa.mundo(Vector2i(13, 9))), "")
	confere("peixeira na bainha", armas.peixeira.transform.is_equal_approx(armas.bainha.transform), armas.peixeira.transform)

	# sem clique não há ataque
	await quadros(5)
	confere("não ataca sozinho", estado.rifle_ammo == 5 and jogo.capanga_hp == 150.0, [estado.rifle_ammo, jogo.capanga_hp])
	# tiro: gasta bala, acerta quem está na frente, erra quem está atrás
	jogo.golpeia(0.0, 0.99)
	confere("tiro fere", jogo.capanga_hp < 150.0 and estado.rifle_ammo == 4, [jogo.capanga_hp, estado.rifle_ammo])
	await pronto()
	mapa.giro.y += PI
	var vida: float = jogo.capanga_hp
	await clica(MOUSE_BUTTON_LEFT)
	confere("tiro de costas não acerta", jogo.capanga_hp == vida and estado.rifle_ammo == 3 and jogo.player_attack_cooldown > 0.0, [jogo.capanga_hp, estado.rifle_ammo])
	await clica(MOUSE_BUTTON_LEFT)
	confere("um tiro por vez", estado.rifle_ammo == 3, estado.rifle_ammo)

	# mira: primeira pessoa rápida, acerta pelo centro da tela, longe também, e a peça na frente segura
	coloca(9)
	await botao(MOUSE_BUTTON_RIGHT, true)
	await quadros(20)
	var cabeca: MeshInstance3D = mapa.modelo.find_child("Cabeca", true, false)
	confere("primeira pessoa", c.mirando and c.mira == 1.0 and mapa.camera.global_position.distance_to(mapa.hero.position + Vector3(0, 1.62, 0)) < 0.25 and cabeca.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, [c.mira, mapa.camera.global_position - mapa.hero.position])
	mapa.giro.x = -0.05
	await quadros(3)
	confere("mira acha o alvo longe", c.tem_alvo(true), "")
	mapa.giro.y += 0.2
	await quadros(3)
	confere("mira ao lado erra", not c.tem_alvo(true), "")
	mapa.giro.y -= 0.2
	mapa.tapam[mapa.folha] = AABB(mapa.hero.position + Vector3(2, 0, -1), Vector3(1, 3, 2))
	await quadros(3)
	confere("obstáculo segura a bala", not c.tem_alvo(true), "")
	mapa.tapam.erase(mapa.folha)
	await botao(MOUSE_BUTTON_RIGHT, false)
	await quadros(20)
	confere("volta à terceira pessoa", c.mira == 0.0 and cabeca.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, c.mira)

	# peixeira: golpe no clique e defesa
	jogo.current_weapon = jogo.Weapon.KNIFE
	coloca(1)
	await pronto()
	vida = jogo.capanga_hp
	c.golpe = INF # começa uma sequência nova
	await clica(MOUSE_BUTTON_LEFT)
	await quadros(28)
	confere("peixeira na mão", armas.peixeira.position.distance_to(armas.bainha.position) > 0.2, armas.peixeira.position)
	confere("saque já fere", jogo.capanga_hp < vida and c.golpe < 1.0 and c.qual == c.Golpes.DA_BAINHA, [jogo.capanga_hp, c.golpe, c.qual])
	await quadros(40)
	await pronto()
	await clica(MOUSE_BUTTON_LEFT)
	confere("do saque emenda o talho", c.qual == 0, c.qual)
	await quadros(40)
	await pronto()
	await clica(MOUSE_BUTTON_LEFT)
	confere("emenda o revés", c.qual == 1, c.qual)
	await quadros(100)
	estado.player_hp = 100
	jogo._damage_player(15)
	confere("sem defesa fere", estado.player_hp < 100, estado.player_hp)
	estado.player_hp = 100
	await quadros(50)
	await botao(MOUSE_BUTTON_RIGHT, true)
	await quadros(3)
	confere("no tempo certo apara flecha", c.defendendo and c.segura(true), c.guarda)
	await quadros(30)
	confere("tarde não apara flecha", not c.segura(true), c.guarda)
	jogo._damage_player(30)
	confere("segura corpo a corpo", estado.player_hp == 100, estado.player_hp)
	mapa.giro.y += PI
	await quadros(30)
	confere("de costas não defende", not c.segura(), mapa.hero.rotation.y)
	mapa.giro.y -= PI
	await botao(MOUSE_BUTTON_RIGHT, false)
	await botao(MOUSE_BUTTON_RIGHT, true)
	await quadros(2)
	confere("clicar sem parar não apara flecha", c.defendendo and not c.segura(true), c.baixa)
	await botao(MOUSE_BUTTON_RIGHT, false)

	# esquiva: 5 de energia, passa ileso, avança e não repete com a tecla presa
	coloca(9)
	jogo.capanga_active = false
	mapa.leva_para(mapa.mundo(Vector2i(8, 9)))
	await quadros(2)
	estado.energia = 50.0
	var de: Vector3 = mapa.hero.position
	segura(KEY_CTRL, true)
	await quadros(4)
	confere("Ctrl parado não esquiva", mapa.loco.esquiva == 0.0, mapa.loco.esquiva)
	segura(KEY_D, true)
	await quadros(3)
	confere("esquiva", mapa.loco.esquiva > 0.0 and absf(estado.energia - 45.0) < 0.3 and c.segura(), estado.energia)
	await quadros(40)
	segura(KEY_D, false)
	confere("avança uma vez", mapa.loco.esquiva == 0.0 and estado.energia > 44.0 and mapa.hero.position.distance_to(de) > 1.8 and mapa.hero.position.distance_to(de) < 4.0, [estado.energia, mapa.hero.position.distance_to(de)])
	estado.energia = 3.0
	segura(KEY_D, true)
	await quadros(2)
	confere("sem energia não esquiva", mapa.loco.esquiva == 0.0, estado.energia)
	segura(KEY_CTRL, false)
	segura(KEY_D, false)

	# corrida: dez segundos de graça, depois 0,5 por segundo; zerada, só anda até recuperar
	mapa.set_physics_process(false)
	estado.energia = 100.0
	c.correndo = 0.0
	mapa.loco.rapidez = 3.0
	for i in 600:
		c.energia(1.0 / 60.0)
	confere("10 s sem gasto", absf(estado.energia - 100.0) < 0.02, estado.energia)
	for i in 240:
		c.energia(1.0 / 60.0)
	confere("0,5 por segundo", absf(estado.energia - 98.0) < 0.02, estado.energia)
	estado.energia = 0.001
	c.energia(0.1)
	confere("cansa", mapa.loco.cansado and estado.energia == 0.0, estado.energia)
	mapa.loco.rapidez = 1.0
	c.energia(1.0)
	confere("ainda cansado", mapa.loco.cansado and c.correndo == 0.0, estado.energia)
	c.energia(2.0)
	confere("recupera", not mapa.loco.cansado, estado.energia)
	mapa.loco.cansado = true
	mapa.loco.rapidez = 0.0
	var sem_rota: Array[Vector3] = []
	for i in 60:
		mapa.loco.passo(1.0 / 60.0, Vector2.LEFT, true, sem_rota)
	confere("cansado só anda", mapa.loco.rapidez <= mapa.loco.ANDAR + 0.01, mapa.loco.rapidez)
	mapa.set_physics_process(true)

	# impacto: material no ponto certo, som mono no lugar do Capanga, jatos que se desfazem
	var i: Node3D = mapa.impacto
	var audio: Node = root.get_node("AudioManager")
	coloca(1)
	await quadros(2)
	confere("chão", i.acha(Vector3(5, 1.4, 12), Vector3(0, -1, 0), 5.0)[2] == "terra", "")
	confere("água", i.acha(Vector3(11.9, 1.4, 11.0), Vector3.DOWN, 5.0)[2] == "agua", "")
	for par: Array in [[Vector2i(6, 8), "planta"], [Vector2i(10, 11), "pedra"]]:
		var meio: Vector3 = mapa.mundo(par[0]) + Vector3(0, 0.25, 0)
		var achou: Array = i.acha(meio + Vector3(0, 0, 2), Vector3.FORWARD, 4.0)
		confere("material " + par[1], achou.size() == 3 and achou[2] == par[1] and achou[1].dot(Vector3.FORWARD) < 0.0, achou)
	confere("nada no ar", i.acha(Vector3(5, 1.4, 12), Vector3.UP, 5.0).is_empty(), "")
	for nome: String in ["golpe_no_ar", "impacto_terra", "impacto_pedra", "impacto_madeira", "defesa", "aparo"]:
		var som: AudioStreamWAV = audio._resolve_named_sfx(nome)
		confere("som mono " + nome, som != null and not som.stereo, som)
	jogo.current_weapon = jogo.Weapon.KNIFE
	jogo.capanga_hp = 150.0
	jogo.capanga_active = true
	jogo.mostra_capanga()
	jogo._damage_capanga(5, false)
	var ultimo: AudioStreamPlayer3D = audio._sfx_3d_players[(audio._sfx_3d_index - 1 + audio.SFX_3D_POOL_SIZE) % audio.SFX_3D_POOL_SIZE]
	confere("acerto soa no Capanga", ultimo.stream.resource_path.ends_with("peixeira_hit.wav") and ultimo.global_position.distance_to(jogo.capanga_lugar) < 1.3, ultimo.global_position)
	confere("ouvinte no Lampião", i.ouvinte.is_current() and i.ouvinte.global_position.distance_to(mapa.hero.position + Vector3(0, 1.6, 0)) < 0.1, i.ouvinte.global_position)
	confere("jato de sangue", i.get_child_count() > 1, i.get_child_count())
	jogo.mostra_capanga()
	confere("tranco só no desenho", jogo.capanga.position.distance_to(jogo.capanga_lugar) > 0.05 and jogo.corpo_capanga.position == jogo.capanga_lugar, jogo.capanga.position)
	var antes: int = i.get_child_count()
	jogo.capanga_active = false
	jogo._emit_rifle_muzzle_flash()
	await quadros(2)
	confere("bala perdida bate em algo", i.get_child_count() >= antes + 2, [antes, i.get_child_count()])
	# chão ao pé da porta é terra, não a sombra de contato; aparo com Espaço também solta faísca
	confere("chão da porta", i.acha(mapa.mundo(Vector2i(15, 3)) + Vector3(-0.9, 1.4, 0.5), Vector3.DOWN, 5.0)[2] == "terra", "")
	antes = i.get_child_count()
	jogo.heavy_warning_active = true
	confere("aparo com faísca", jogo._attempt_parry() and i.get_child_count() == antes + 2 and mapa.armas.choque == 1.0, i.get_child_count())
	# o golpe no ar é só do facão
	c.assobia = 0.01
	jogo.current_weapon = jogo.Weapon.RIFLE
	var tocava := func() -> bool: return audio._sfx_players.any(func(v: AudioStreamPlayer) -> bool: return v.playing and v.stream and v.stream.resource_path.ends_with("golpe_no_ar.wav"))
	await quadros(60)
	c.assobia = 0.01
	await quadros(3)
	confere("carabina não assobia", not tocava.call(), "")
	jogo.current_weapon = jogo.Weapon.KNIFE
	c.assobia = 0.01
	await quadros(3)
	confere("facão assobia", tocava.call(), "")
	# facão em peça ao alcance
	mapa.leva_para(mapa.mundo(Vector2i(6, 8)) + Vector3(0, 0, 0.9))
	c.virado = 0.0
	mapa.hero.rotation.y = PI
	confere("facão bate no cacto", i.lamina(), "")
	mapa.hero.rotation.y = 0.0
	confere("facão no vazio", not i.lamina(), "")
	await quadros(90)
	confere("jatos se desfazem", i.get_child_count() == 1, i.get_child_count())

	# na isométrica tudo segue como antes
	mapa.isometrica = true
	await quadros(3)
	jogo.capanga_active = true
	jogo.current_weapon = jogo.Weapon.RIFLE
	coloca(2)
	var balas: int = estado.rifle_ammo
	await pronto()
	confere("isométrica ataca sozinha", estado.rifle_ammo == balas - 1 and not c.ativo(), jogo.capanga_hp)

	for f in DirAccess.get_files_at("user://teste_combate"):
		DirAccess.remove_absolute("user://teste_combate/" + f)
	DirAccess.remove_absolute("user://teste_combate")
	print("TESTE combate falhas=", falhas)
	quit(falhas)


## Lampião em lugar aberto, olhando para +X, com o Capanga a tantas células, parado.
func coloca(longe: int) -> void:
	jogo.capanga_hp = 150.0
	jogo.capanga_state = jogo.EnemyState.PATROL
	jogo.capanga_patrol_pause_remaining = 999.0
	jogo.capanga_attack_cooldown = 999.0
	mapa.leva_para(mapa.mundo(Vector2i(7, 8)))
	mapa.giro = Vector3(-0.1, -PI / 2, 0)
	mapa.hero.rotation.y = PI / 2
	jogo.capanga_anchor.position = jogo.para_2d(mapa.hero.position + Vector3(longe * 1.25, 0, 0))
	jogo.player_anchor.position = jogo.para_2d(mapa.hero.position)


func pronto() -> void:
	jogo.player_attack_cooldown = 0.0
	await quadros(2)


func clica(b: int) -> void:
	await botao(b, true)
	await botao(b, false)


func botao(b: int, aperta: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = aperta
	e.position = root.get_visible_rect().size / 2.0
	Input.parse_input_event(e)
	await quadros(2)


func segura(k: Key, aperta: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = aperta
	Input.parse_input_event(e)
