extends SceneTree

const SFX_DUNGEON_OPEN := "res://assets/art/audio/abrindo_masmorra.wav"
const SFX_EQUIP_RIFLE := "res://assets/art/audio/equipando_rifle.wav"
const SFX_RELOAD := "res://assets/art/audio/recarregar.wav"
const SFX_COIN := "res://assets/art/audio/moeda_popup.wav"
const SFX_DUNGEON_DEATH := "res://assets/art/audio/morte_jogador_masmorra.wav"

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game_state := root.get_node("GameState")
	game_state.call("reset_session")

	var exploration_scene := load("res://scenes/exploration.tscn") as PackedScene
	var dungeon_scene := load("res://scenes/dungeon.tscn") as PackedScene
	_expect(exploration_scene != null, "A exploração deve carregar.")
	_expect(dungeon_scene != null, "A masmorra deve carregar.")
	if exploration_scene == null or dungeon_scene == null:
		_finish(game_state)
		return

	var exploration := exploration_scene.instantiate()
	root.add_child(exploration)
	exploration.set_physics_process(false)
	await process_frame
	_expect(exploration.get_script() != null, "O script da exploração deve estar válido.")
	if exploration.get_script() == null:
		exploration.queue_free()
		_finish(game_state)
		return

	var exterior_player := exploration.get_node("PlayerAnchor") as Node2D
	var exterior_entry: Vector2 = exploration.call("_cell_to_world", Vector2i(14, 3))
	var exterior_door_top: Vector2 = exploration.call("_cell_to_world", Vector2i(15, 3)) + Vector2(0.0, -30.0)
	exploration.call("_set_destination", exterior_door_top)
	_expect(
		exploration.get("destination_marker") == exterior_entry,
		"Clicar na parte alta da porta externa deve levar o herói até a entrada."
	)
	exterior_player.position = exterior_entry
	exploration.set("door_contact_latched", false)
	_clear_sfx_players()
	_expect(
		not bool(exploration.call("_check_dungeon_door_contact")),
		"A porta deve permanecer bloqueada enquanto o Capanga estiver vivo."
	)
	_expect(
		not bool(exploration.get("dungeon_prompt_visible")),
		"A porta bloqueada não deve abrir o modal."
	)
	_expect(_count_sfx(SFX_DUNGEON_OPEN) == 0, "Porta bloqueada não deve tocar a abertura da masmorra.")

	exploration.call("_damage_capanga", 150, false)
	_expect(
		bool(exploration.call("_is_dungeon_door_unlocked")),
		"Derrotar o Capanga deve liberar a porta imediatamente."
	)
	exploration.set("door_contact_latched", false)
	_expect(
		bool(exploration.call("_check_dungeon_door_contact")),
		"O contato com a porta liberada deve abrir a confirmação."
	)
	_expect(bool(exploration.get("dungeon_prompt_visible")), "O modal de entrada deve ficar visível.")
	_expect(
		bool(exploration.call("_handle_dungeon_prompt_key", KEY_ESCAPE)),
		"Esc deve ser reconhecido pelo modal de entrada."
	)
	_expect(not bool(exploration.get("dungeon_prompt_visible")), "Esc deve cancelar a entrada.")
	_expect(_count_sfx(SFX_DUNGEON_OPEN) == 0, "Cancelar o modal deve permanecer silencioso.")

	exploration.set("door_contact_latched", false)
	exploration.set("player_hp", 73)
	exploration.set("rifle_ammo", 2)
	exploration.set("rifle_reserve_ammo", 8)
	exploration.set("current_weapon", 0)
	exploration.set("stun_remaining", 0.0)
	_expect(bool(exploration.call("_start_reload")), "A recarga deve poder começar antes da troca de mapa.")
	exploration.call("_advance_timers", 0.50)
	exploration.call("_check_dungeon_door_contact")
	_clear_sfx_players()
	_expect(
		bool(exploration.call("_handle_dungeon_prompt_key", KEY_SPACE)),
		"Espaço deve confirmar o modal de entrada."
	)
	_expect(is_zero_approx(float(exploration.get("stun_remaining"))), "Espaço no modal não deve causar aparo falho.")
	_expect(bool(game_state.get("dungeon_active")), "Confirmar a entrada deve iniciar a sessão da masmorra.")
	_expect(int(game_state.get("player_hp")) == 73, "A entrada deve preservar 73 HP.")
	_expect(int(game_state.get("rifle_ammo")) == 2, "A entrada deve preservar 2 balas.")
	_expect(int(game_state.get("rifle_reserve_ammo")) == 8, "A troca de mapa deve preservar as 8 balas da reserva.")
	_expect(game_state.get("return_position") == exterior_entry, "O retorno deve ser guardado diante da porta.")
	_expect(bool(exploration.get("scene_transitioning")), "Confirmar com Espaço deve iniciar o fade.")
	_expect(_count_sfx(SFX_DUNGEON_OPEN) == 1, "Entrada confirmada deve tocar a abertura da masmorra uma vez.")

	exploration.queue_free()
	await process_frame

	var enter_exploration := exploration_scene.instantiate()
	root.add_child(enter_exploration)
	enter_exploration.set_physics_process(false)
	await process_frame
	var enter_player := enter_exploration.get_node("PlayerAnchor") as Node2D
	enter_player.position = exterior_entry
	enter_exploration.set("door_contact_latched", false)
	enter_exploration.call("_check_dungeon_door_contact")
	enter_exploration.set("player_hp", 73)
	enter_exploration.set("rifle_ammo", 2)
	enter_exploration.set("current_weapon", 1)
	_expect(bool(enter_exploration.get("dungeon_prompt_visible")), "A confirmação deve reabrir para testar Enter.")
	_expect(
		bool(enter_exploration.call("_handle_dungeon_prompt_key", KEY_ENTER)),
		"Enter deve confirmar uma caixa realmente aberta."
	)
	_expect(bool(enter_exploration.get("scene_transitioning")), "Confirmar com Enter deve iniciar o fade.")
	enter_exploration.queue_free()
	await process_frame

	_clear_sfx_players()
	var dungeon := dungeon_scene.instantiate()
	root.add_child(dungeon)
	dungeon.set_physics_process(false)
	await process_frame
	_expect(dungeon.get_script() != null, "O script da masmorra deve estar válido.")
	if dungeon.get_script() == null:
		dungeon.queue_free()
		_finish(game_state)
		return
	_test_realtime_hud_contract(dungeon, "masmorra")
	_test_player_escapes_mob_overlap(dungeon)
	_test_mob_proximity(dungeon)
	_test_directional_rifle(dungeon)
	var dungeon_script_constants: Dictionary = dungeon.get_script().get_script_constant_map()
	_expect(
		int(dungeon_script_constants.get("CHARACTER_ATLAS_COLUMNS", 0)) == 10
		and int(dungeon_script_constants.get("CHARACTER_ATLAS_ROWS", 0)) == 4,
		"A masmorra deve respeitar o atlas de 10 colunas por 4 linhas."
	)
	_expect(
		int(dungeon_script_constants.get("PLAYER_RIFLE_ROW", -1)) == 0,
		"A masmorra deve usar a linha 0 do atlas para o Cangaceiro (Rifle)."
	)
	_expect(
		dungeon.call("_character_sprite_region", 0, 0, 3) == Rect2(192.0, 0.0, 64.0, 64.0),
		"A masmorra deve selecionar corretamente o quarto quadro idle."
	)
	_expect(
		dungeon.call("_character_sprite_region", 0, 1, 5) == Rect2(576.0, 0.0, 64.0, 64.0),
		"A masmorra deve selecionar corretamente o sexto quadro walk."
	)
	_expect(
		dungeon.call("_character_draw_rect", Vector2.ZERO) == Rect2(-32.0, -60.0, 64.0, 64.0),
		"O Cangaceiro deve manter o mesmo alinhamento visual dentro da masmorra."
	)
	var dungeon_walk_reset: Dictionary = dungeon.call("_next_character_animation", 0, 3, 0.20, true, 0.25)
	_expect(int(dungeon_walk_reset["state"]) == 1, "Mover na masmorra deve trocar imediatamente para walk.")
	_expect(int(dungeon_walk_reset["frame"]) == 0, "A troca para walk na masmorra deve reiniciar o ciclo.")
	var dungeon_idle_reset: Dictionary = dungeon.call("_next_character_animation", 1, 5, 0.09, false, 0.10)
	_expect(int(dungeon_idle_reset["state"]) == 0, "Parar na masmorra deve trocar imediatamente para idle.")
	_expect(int(dungeon_idle_reset["frame"]) == 0, "A troca para idle na masmorra deve reiniciar o ciclo.")
	_expect(bool(dungeon.get("scene_transitioning")), "O fade de entrada deve bloquear comandos.")
	await create_timer(0.55).timeout
	_expect(not bool(dungeon.get("scene_transitioning")), "O fade deve liberar comandos após 0,5 s.")
	_expect(bool(dungeon.call("_should_draw_enemy_indicator")), "O inimigo comum vivo e visível deve mostrar o indicador.")
	var indicator_player := dungeon.get_node("PlayerAnchor") as Node2D
	var indicator_enemy := dungeon.get_node("RoomMobAnchor") as Node2D
	var indicator_camera := dungeon.get_node("Camera2D") as Camera2D
	var indicator_player_position := indicator_player.position
	var indicator_camera_position := indicator_camera.position
	var indicator_window_size := root.size
	for window_size in [Vector2i(1536, 1024), Vector2i(1920, 1080)]:
		root.size = window_size
		for offset in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			indicator_player.position = indicator_enemy.position + offset * 80.0
			indicator_camera.position = indicator_player.position
			indicator_camera.force_update_scroll()
			_expect(bool(dungeon.call("_should_draw_enemy_indicator")), "O indicador da masmorra deve permanecer visível com janela ampliada e herói em cada um dos quatro lados.")
	root.size = indicator_window_size
	indicator_player.position = indicator_player_position
	indicator_camera.position = indicator_camera_position
	indicator_camera.force_update_scroll()
	dungeon.set("scene_transitioning", true)
	_expect(bool(dungeon.call("_should_draw_enemy_indicator")), "O indicador não deve depender do estado de transição.")
	dungeon.set("scene_transitioning", false)
	dungeon.set("exit_prompt_visible", true)
	_expect(bool(dungeon.call("_should_draw_enemy_indicator")), "O indicador não deve depender do modal de saída.")
	dungeon.set("exit_prompt_visible", false)
	dungeon.set("defeat_prompt_visible", true)
	_expect(bool(dungeon.call("_should_draw_enemy_indicator")), "O indicador não deve depender do modal de derrota.")
	dungeon.set("defeat_prompt_visible", false)
	var occupied_indicator_rects: Array[Rect2] = [Rect2(Vector2(20.0, 20.0), Vector2(160.0, 29.0))]
	var displaced_indicator: Rect2 = dungeon.call("_resolve_enemy_indicator_rect", Vector2(100.0, 100.0), -80.0, occupied_indicator_rects)
	_expect(not displaced_indicator.intersects(occupied_indicator_rects[0]), "Indicadores colididos devem permanecer legíveis.")
	_expect(int(displaced_indicator.position.y - 20.0) % 12 == 0, "Colisões devem deslocar em passos inteiros de 12 px.")
	dungeon.set("capanga_active", false)
	_expect(not bool(dungeon.call("_should_draw_enemy_indicator")), "O indicador deve sumir quando o inimigo morrer.")
	dungeon.set("capanga_active", true)
	var enemy_position: Vector2 = dungeon.get_node("RoomMobAnchor").position
	dungeon.get_node("RoomMobAnchor").position = Vector2(-10000.0, -10000.0)
	_expect(not bool(dungeon.call("_should_draw_enemy_indicator")), "O indicador deve sumir fora da viewport.")
	dungeon.get_node("RoomMobAnchor").position = enemy_position
	for enemy_spec in [
		[0, "CAPANGA", "CAPANGA"],
		[1, "LOBO-GUARÁ CORROMPIDO", "GUARÁ CORROMPIDO"],
		[2, "RASGA-MORTALHA", "RASGA-MORTALHA"],
	]:
		game_state.set("dungeon_room_index", enemy_spec[0])
		_expect(str(dungeon.call("_enemy_name")).to_upper() == enemy_spec[1], "O nome canônico do inimigo deve permanecer disponível.")
		_expect(str(dungeon.call("_enemy_indicator_name")).to_upper() == enemy_spec[2], "O indicador deve usar o nome visual aprovado.")
	game_state.set("dungeon_room_index", 3)
	_expect(not bool(dungeon.call("_should_draw_enemy_indicator")), "A sala do chefe não deve usar indicador comum.")
	game_state.set("dungeon_room_index", 0)
	game_state.set("dungeon_grade", 2)
	dungeon.call("_reset_room_enemy")
	_expect(int(dungeon.get("capanga_hp")) == 195, "O Capanga da masmorra deve receber a Vida de G2.")
	_expect(int(dungeon.call("_enemy_basic_damage")) == 18, "O Capanga da masmorra deve receber o dano de G2.")
	game_state.set("dungeon_grade", 0)
	dungeon.call("_reset_room_enemy")

	var dungeon_astar: AStarGrid2D = dungeon.get("astar")
	var dungeon_player := dungeon.get_node("PlayerAnchor") as Node2D
	_expect(dungeon_astar.region.size == Vector2i(16, 12), "A masmorra deve ter grade 16x12.")
	_expect(dungeon.find_child("CapangaAnchor", true, false) == null, "A sala inicial não deve conter inimigos.")
	_expect(int(dungeon.get("player_hp")) == 73, "A masmorra deve receber os 73 HP atuais.")
	_expect(int(dungeon.get("rifle_ammo")) == 2, "A masmorra deve receber as 2 balas atuais.")
	_expect(int(dungeon.get("rifle_reserve_ammo")) == 8, "A masmorra deve receber as 8 balas da reserva.")
	_expect(int(dungeon.get("current_weapon")) == 1, "A arma equipada também deve ser preservada.")
	_expect(not bool(dungeon.get("is_reloading")), "Trocar de mapa deve cancelar a recarga em andamento.")
	_expect(dungeon_astar.is_point_solid(Vector2i(14, 1)), "A escada ao fundo deve estar bloqueada.")
	_expect(_count_sfx(SFX_EQUIP_RIFLE) == 0, "Carregar a sala não deve tocar o equipamento do Rifle.")
	_clear_sfx_players()
	_expect(bool(dungeon.call("_toggle_weapon")), "Q deve trocar da Peixeira para o Rifle dentro da masmorra.")
	_expect(_count_sfx(SFX_EQUIP_RIFLE) == 1, "Troca válida na masmorra deve tocar o Rifle uma vez.")
	_clear_sfx_players()
	_expect(not bool(dungeon.call("_toggle_weapon")), "Cooldown deve bloquear uma segunda troca imediata.")
	_expect(_count_sfx(SFX_EQUIP_RIFLE) == 0, "Troca bloqueada na masmorra deve permanecer silenciosa.")
	_clear_sfx_players()
	var gold_before_dungeon_loot := int(game_state.get("gold_score"))
	dungeon.call("_grant_common_enemy_loot", "", Vector2.ZERO)
	_expect(int(game_state.get("gold_score")) == gold_before_dungeon_loot + 10, "Espólio da sala deve aplicar moedas positivas.")
	_expect(_count_sfx(SFX_COIN) == 1, "Notificação positiva da sala deve tocar a moeda uma vez.")

	dungeon.set("current_weapon", 0)
	dungeon.set("rifle_ammo", 2)
	_clear_sfx_players()
	_expect(bool(dungeon.call("_start_reload")), "R também deve recarregar durante o combate em tempo real da masmorra.")
	_expect(_count_sfx(SFX_RELOAD) == 1, "A recarga interna deve tocar o WAV uma vez ao iniciar a barra.")
	dungeon.call("_advance_timers", 1.49)
	_expect(int(dungeon.get("rifle_ammo")) == 2, "A recarga interna não deve transferir balas antes de 1,5 s.")
	_expect(_count_sfx(SFX_RELOAD) == 1, "A barra interna não deve repetir o WAV durante a recarga.")
	dungeon.call("_advance_timers", 0.02)
	_expect(int(dungeon.get("rifle_ammo")) == 5, "A recarga interna deve completar o pente.")
	_expect(int(dungeon.get("rifle_reserve_ammo")) == 5, "A recarga interna deve consumir somente 3 balas da reserva.")
	_expect(_count_sfx(SFX_RELOAD) == 1, "Concluir a recarga interna não deve repetir o WAV.")
	game_state.set("experience_total", 100)
	dungeon.set("capanga_hp", 1.0)
	dungeon.call("_damage_capanga", 1, false)
	_expect("NÍVEL 3" in str((dungeon.get("status_label") as Label).text), "O status interno da sala deve preservar o level-up fora do canal de espólio.")

	var exit_front: Vector2 = dungeon.call("_cell_to_world", Vector2i(1, 10))
	var exit_door_top: Vector2 = dungeon.call("_cell_to_world", Vector2i(0, 10)) + Vector2(0.0, -25.0)
	dungeon.call("_set_destination", exit_door_top)
	_expect(not (dungeon.get("movement_path") as PackedVector2Array).is_empty(), "A porta de saída deve ser alcançável.")
	_expect(dungeon.get("destination_marker") == exit_front, "A imagem inteira da porta deve responder ao clique.")
	dungeon_player.position = exit_front
	dungeon.set("exit_contact_latched", false)
	_expect(bool(dungeon.call("_check_exit_door_contact")), "Tocar a porta interna deve pedir confirmação.")
	_expect(str(dungeon.get("exit_request_source")) == "porta", "A saída deve registrar o contato com a porta.")
	_expect(
		bool(dungeon.call("_handle_exit_prompt_key", KEY_ESCAPE)),
		"Esc no aviso deve cancelar a saída."
	)
	_expect(not bool(dungeon.get("exit_prompt_visible")), "Cancelar deve manter o jogador na masmorra.")

	dungeon.call("_request_dungeon_exit", "Esc")
	_expect(bool(dungeon.get("exit_prompt_visible")), "Esc dentro da sala deve abrir o aviso de saída.")
	_expect(str(dungeon.get("exit_request_source")) == "Esc", "O aviso deve registrar a solicitação por Esc.")
	dungeon.call("_cancel_dungeon_exit")
	dungeon.set("exit_contact_latched", false)
	dungeon.call("_check_exit_door_contact")
	_expect(str(dungeon.get("exit_request_source")) == "porta", "A confirmação final deve vir da porta interna.")
	dungeon.set("player_hp", 41)
	dungeon.set("rifle_ammo", 1)
	dungeon.set("current_weapon", 0)
	var progress: Dictionary = game_state.get("dungeon_progress")
	progress["sala_visitada"] = true
	_expect(
		bool(dungeon.call("_handle_exit_prompt_key", KEY_ENTER)),
		"Enter deve confirmar a saída iniciada pela porta."
	)
	_expect(bool(dungeon.get("scene_transitioning")), "Confirmar a saída deve iniciar o fade.")
	_expect(not bool(game_state.get("dungeon_active")), "Sair deve encerrar a sessão da masmorra.")
	_expect((game_state.get("dungeon_progress") as Dictionary).is_empty(), "Sair deve apagar o progresso interno.")
	_expect(int(game_state.get("player_hp")) == 41, "A saída não deve curar os 41 HP atuais.")
	_expect(int(game_state.get("rifle_ammo")) == 1, "A saída não deve recarregar a munição.")
	_expect(int(game_state.get("rifle_reserve_ammo")) == 5, "A saída deve preservar a reserva restante.")
	_expect(
		bool(game_state.call("is_encounter_defeated", "capanga_01")),
		"Limpar a masmorra não deve ressuscitar o Capanga."
	)

	dungeon.queue_free()
	await process_frame

	var returned_exploration := exploration_scene.instantiate()
	root.add_child(returned_exploration)
	returned_exploration.set_physics_process(false)
	await process_frame
	_test_realtime_hud_contract(returned_exploration, "retorno à exploração")

	var returned_player := returned_exploration.get_node("PlayerAnchor") as Node2D
	_expect(bool(returned_exploration.get("scene_transitioning")), "O fade de retorno deve bloquear comandos.")
	await create_timer(0.55).timeout
	_expect(not bool(returned_exploration.get("scene_transitioning")), "O fade de retorno deve liberar comandos após 0,5 s.")
	_expect(returned_player.position == exterior_entry, "A saída deve devolver o herói diante da porta externa.")
	_expect(int(returned_exploration.get("player_hp")) == 41, "O mapa externo deve manter os 41 HP.")
	_expect(int(returned_exploration.get("rifle_ammo")) == 1, "O mapa externo deve manter 1 bala.")
	_expect(int(returned_exploration.get("rifle_reserve_ammo")) == 5, "O mapa externo deve manter 5 balas na reserva.")
	_expect(not bool(returned_exploration.get("capanga_active")), "O Capanga pago não deve renascer no mesmo Grau.")
	_expect(bool(game_state.call("is_encounter_defeated", "capanga_01")), "O retorno não deve apagar o progresso já registrado.")
	_expect(bool(returned_exploration.call("_is_dungeon_door_unlocked")), "O retorno não deve trancar novamente a porta já liberada.")
	_expect(bool(returned_exploration.get("door_contact_latched")), "O retorno deve bloquear a reabertura imediata da porta.")
	returned_exploration.call("_check_dungeon_door_contact")
	_expect(
		not bool(returned_exploration.get("dungeon_prompt_visible")),
		"O modal não deve reabrir automaticamente no retorno."
	)
	returned_exploration.call("_toggle_overview")
	_expect(not bool(returned_exploration.get("capanga_active")), "Alternar a visão com M não deve reabrir a fonte do Grau.")

	returned_exploration.queue_free()
	await process_frame
	game_state.set("dungeon_grade", 1)
	var next_grade_exploration := exploration_scene.instantiate()
	root.add_child(next_grade_exploration)
	next_grade_exploration.set_physics_process(false)
	await process_frame
	_expect(bool(next_grade_exploration.get("capanga_active")), "O Grau seguinte deve reabrir a fonte do Capanga externo.")
	_expect(int(next_grade_exploration.get("capanga_hp")) == 173, "O Capanga externo deve renascer com a Vida de G1.")
	next_grade_exploration.queue_free()
	await process_frame
	game_state.set("dungeon_grade", 0)

	game_state.call("begin_dungeon", exterior_entry, 41, 1, 0)
	var reentered_dungeon := dungeon_scene.instantiate()
	root.add_child(reentered_dungeon)
	reentered_dungeon.set_physics_process(false)
	await process_frame
	var reentered_player := reentered_dungeon.get_node("PlayerAnchor") as Node2D
	var dungeon_start: Vector2 = reentered_dungeon.call("_cell_to_world", Vector2i(2, 10))
	_expect(reentered_player.position == dungeon_start, "Reentrar deve começar no início da masmorra.")
	_expect(int(reentered_dungeon.get("player_hp")) == 41, "Reentrar deve preservar a vida atual.")
	_expect(int(reentered_dungeon.get("rifle_ammo")) == 1, "Reentrar deve preservar a munição atual.")
	_expect(int(reentered_dungeon.get("rifle_reserve_ammo")) == 5, "Reentrar deve preservar a reserva atual.")
	_expect((game_state.get("dungeon_progress") as Dictionary).is_empty(), "Reentrar deve começar sem progresso interno.")
	var repeated_enemy_gold := int(game_state.get("gold_score"))
	var repeated_enemy_xp := int(game_state.get("experience_total"))
	reentered_dungeon.set("capanga_hp", 1.0)
	reentered_dungeon.call("_damage_capanga", 1, false)
	_expect(int(game_state.get("gold_score")) == repeated_enemy_gold, "Repetir inimigo comum no mesmo Grau não deve duplicar ouro.")
	_expect(int(game_state.get("experience_total")) == repeated_enemy_xp, "Repetir inimigo comum no mesmo Grau não deve duplicar XP.")
	_test_fatal_projectile_clears_remaining(reentered_dungeon)
	reentered_dungeon.queue_free()
	_finish(game_state)


func _test_realtime_hud_contract(scene: Node, context: String) -> void:
	var hud := scene.get_node_or_null("Interface/RealtimeHUD") as Control
	_expect(hud != null, "O HUD deve existir na %s." % context)
	if hud == null:
		return
	hud.size = Vector2(768.0, 512.0)
	_expect(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE, "O HUD não deve capturar mouse na %s." % context)
	_expect(hud.focus_mode == Control.FOCUS_NONE, "O HUD não deve receber foco na %s." % context)
	_expect(hud.get_child_count() == 0, "O HUD v5 não deve criar filhos interativos na %s." % context)
	var constants: Dictionary = hud.get_script().get_script_constant_map()
	_expect(constants.get("MEDALLION_PLACEHOLDER", "") == "—", "O medalhão deve ficar estático na %s." % context)
	_expect(int(constants.get("PLACEHOLDER_SLOT_COUNT", 0)) == 6, "Os seis slots devem permanecer estáticos na %s." % context)
	_expect(constants.get("MINIMAP_SIZE", Vector2.ZERO) == Vector2(128.0, 142.0), "O painel de minimapa deve permanecer estático em 128x142 px na %s." % context)
	var chrome_atlas := constants.get("HUD_CHROME_ATLAS") as Texture2D
	var content_atlas := constants.get("HUD_CONTENT_ATLAS") as Texture2D
	_expect(chrome_atlas != null and chrome_atlas.get_size() == Vector2(768.0, 256.0), "O atlas chrome deve carregar em 768x256 px na %s." % context)
	_expect(content_atlas != null and content_atlas.get_size() == Vector2(768.0, 256.0), "O atlas de conteúdo deve carregar em 768x256 px na %s." % context)
	_expect(hud.call("_main_panel_rect") == Rect2(220.0, 346.0, 280.0, 142.0), "O painel de combate deve manter 280x142 px na %s." % context)
	_expect(hud.call("_next_weapon_name", "RIFLE") == "PEIXEIRA", "A próxima arma do Rifle deve ser Peixeira na %s." % context)
	_expect(hud.call("_next_weapon_name", "PEIXEIRA") == "RIFLE", "A próxima arma da Peixeira deve ser Rifle na %s." % context)
	hud.call("set_hud_state", 41, 100, 100, 100, "PEIXEIRA", 1, 5, 5, 2, false, false, false, 0.0, 1.5)
	_expect(int(hud.get("player_hp")) == 41 and str(hud.get("weapon_name")) == "PEIXEIRA", "O HUD deve manter os dados de combate na %s." % context)
	hud.call("_on_level_up", 2, 3)
	_expect(is_equal_approx(float(hud.get("level_highlight_remaining")), 0.6), "O nível deve realçar por 0,60 s na %s." % context)
	hud.call("_process", 0.61)
	_expect(is_zero_approx(float(hud.get("level_highlight_remaining"))), "O realce do nível deve terminar na %s." % context)


func _test_fatal_projectile_clears_remaining(dungeon: Node) -> void:
	var player := dungeon.get_node("PlayerAnchor") as Node2D
	dungeon.set("scene_transitioning", false)
	dungeon.set("player_hp", 1)
	var projectiles: Array[Dictionary] = [
		{"position": player.position, "velocity": Vector2.RIGHT, "damage": 100},
		{"position": player.position, "velocity": Vector2.RIGHT, "damage": 100},
	]
	dungeon.set("enemy_projectiles", projectiles)
	_clear_sfx_players()
	dungeon.call("_advance_enemy_projectiles", 0.01)
	_expect(int(dungeon.get("player_hp")) == 0, "O projétil fatal deve registrar a derrota.")
	_expect((dungeon.get("enemy_projectiles") as Array).is_empty(), "A derrota deve limpar todos os projéteis sem continuar a iterar índices antigos.")
	_expect(bool(dungeon.get("defeat_prompt_visible")), "O projétil fatal deve abrir a escolha de recuperação.")
	_expect(_count_sfx(SFX_DUNGEON_DEATH) == 1, "Entrar em derrota na masmorra deve tocar a morte uma vez.")
	dungeon.call("_handle_player_defeat")
	_expect(_count_sfx(SFX_DUNGEON_DEATH) == 1, "Repetir o estado de derrota não deve repetir o som.")


func _test_mob_proximity(dungeon: Node) -> void:
	var player := dungeon.get_node("PlayerAnchor") as Node2D
	var mob := dungeon.get("capanga_anchor") as Node2D
	var previous_hp := int(dungeon.get("player_hp"))
	player.position = dungeon.call("_cell_to_world", Vector2i(8, 6))
	mob.position = dungeon.call("_cell_to_world", Vector2i(6, 6))
	dungeon.set("player_hp", 100)
	dungeon.set("capanga_active", true)
	dungeon.set("capanga_hp", 150.0)
	dungeon.set("capanga_state", 1)
	dungeon.set("capanga_attack_cooldown", 1.5)
	dungeon.set("capanga_path", PackedVector2Array([player.position]))
	dungeon.set("capanga_path_index", 0)
	dungeon.set("capanga_repath_remaining", 0.2)
	dungeon.call("_advance_capanga_ai", 0.1)
	_expect((dungeon.get("capanga_path") as PackedVector2Array).is_empty(), "A mob da masmorra deve descartar o caminho ao entrar no alcance.")
	dungeon.call("_advance_capanga_attack", 1.5)
	_expect(int(dungeon.get("player_hp")) == 85, "A mob da masmorra deve continuar atacando após parar no alcance.")
	mob.position = dungeon.call("_cell_to_world", Vector2i(5, 6))
	_expect(not bool(dungeon.call("_capanga_can_attack_player")), "A mob da masmorra não deve atacar a 3 células.")
	var astar := dungeon.get("astar") as AStarGrid2D
	astar.set_point_solid(Vector2i(7, 6), true)
	mob.position = dungeon.call("_cell_to_world", Vector2i(6, 6))
	_expect(not bool(dungeon.call("_capanga_can_attack_player")), "A mob da masmorra não deve atacar através de um obstáculo.")
	astar.set_point_solid(Vector2i(7, 6), false)
	dungeon.set("player_hp", previous_hp)


func _test_player_escapes_mob_overlap(dungeon: Node) -> void:
	var player := dungeon.get_node("PlayerAnchor") as Node2D
	var mob := dungeon.get("capanga_anchor") as Node2D
	var previous_player_position := player.position
	var previous_mob_position := mob.position
	var previous_active := bool(dungeon.get("capanga_active"))
	var overlap_cell := Vector2i(8, 6)
	player.position = dungeon.call("_cell_to_world", overlap_cell)
	mob.position = player.position
	dungeon.set("capanga_active", true)
	var escape_target: Vector2 = dungeon.call("_cell_to_world", Vector2i(9, 6))
	var moved := bool(dungeon.call(
		"_move_player_with_input",
		0.35,
		player.position.direction_to(escape_target)
	))
	_expect(moved, "O herói deve conseguir sair quando ocupa a mesma célula da mob na masmorra.")
	_expect(
		dungeon.call("_world_to_cell", player.position) != overlap_cell,
		"A fuga deve retirar o herói da célula ocupada pela mob na masmorra."
	)
	player.position = previous_player_position
	mob.position = previous_mob_position
	dungeon.set("capanga_active", previous_active)


func _test_directional_rifle(dungeon: Node) -> void:
	var player := dungeon.get_node("PlayerAnchor") as Node2D
	var previous_position := player.position
	player.position += Vector2(-1.0, -1.0)
	dungeon.call("_update_player_animation", 0.01, previous_position)
	_expect(str(dungeon.get("player_facing_direction")) == "NW", "A masmorra deve selecionar NW pelo deslocamento real.")
	var texture := dungeon.call("_player_rifle_texture") as Texture2D
	_expect(texture != null and texture.resource_path.ends_with("heroi_rifle_NW_128.png"), "A masmorra deve usar o PNG NW aprovado.")
	dungeon.call("_update_player_animation", 0.01, player.position)
	_expect(str(dungeon.get("player_facing_direction")) == "NW", "Parado na masmorra, o herói deve manter a última direção.")
	player.position = previous_position
	dungeon.set("player_facing_direction", "SE")


func _clear_sfx_players() -> void:
	for child in root.get_node("AudioManager").get_children():
		if child is AudioStreamPlayer and child.name.begins_with("SFXPlayer_"):
			child.stop()
			child.stream = null


func _count_sfx(resource_path: String) -> int:
	var count := 0
	for child in root.get_node("AudioManager").get_children():
		if child is AudioStreamPlayer and child.stream != null and child.stream.resource_path == resource_path:
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish(game_state: Node) -> void:
	game_state.call("reset_session")
	if failures.is_empty():
		print("TESTE_MASMORRA_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)
