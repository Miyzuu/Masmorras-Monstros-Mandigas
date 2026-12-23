extends SceneTree

var failures: Array[String] = []
var test_root := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var saves := root.get_node("SaveManager")
	var state := root.get_node("GameState")
	test_root = "res://.godot/qa_save_%d" % OS.get_process_id()
	saves.call("set_storage_root_for_tests", test_root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	_test_invalid_saves(saves, state)
	_test_safe_replacement(saves, state)
	_test_import_types(state)
	_test_progression_save_contract(state)
	_test_dungeon_grade_contract(state)
	_test_checkpoint_roundtrip(saves, state)
	_test_pause_layout()
	_test_controls_consistency()
	_cleanup()
	state.call("reset_session")
	saves.set("active_slot", 0)
	if failures.is_empty():
		print("TESTE_SAVES_E_MENUS_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _test_invalid_saves(saves: Node, state: Node) -> void:
	state.call("reset_session")
	state.call("set_player_hp", 73)
	saves.set("active_slot", 2)
	for payload in [
		{"schema_version": 1},
		{"schema_version": 1, "game_state": null},
		{"schema_version": [], "game_state": {}},
		{"schema_version": 1.5, "game_state": {}},
		{"schema_version": 1, "game_state": {}, "checkpoint": "unknown"},
	]:
		state.call("set_player_hp", 73)
		saves.set("active_slot", 2)
		_write_slot(payload)
		var summary: Dictionary = saves.call("get_slot_summary", 1)
		_expect(not bool(summary.get("valid", true)), "Save estruturalmente inválido deve ser recusado: %s" % payload)
		_expect(str(saves.call("load_slot", 1)).is_empty(), "Save inválido não deve iniciar uma cena.")
		_expect(int(saves.get("active_slot")) == 2, "Save inválido não deve trocar o slot ativo.")
		_expect(int(state.get("player_hp")) == 73, "Save inválido não deve alterar a sessão.")


func _test_safe_replacement(saves: Node, state: Node) -> void:
	_expect(bool(saves.call("create_new_game", 1)), "Novo jogo deve criar um save válido.")
	var path := test_root.path_join("save_slot_1.json")
	var original := FileAccess.get_file_as_string(path)
	# Impede apenas a gravação temporária para reproduzir uma falha de escrita.
	var blocked_temporary := ProjectSettings.globalize_path(path + ".tmp")
	DirAccess.make_dir_absolute(blocked_temporary)
	state.call("set_player_hp", 44)
	_expect(not bool(saves.call("save_active_slot")), "Falha ao gravar temporário deve ser informada.")
	_expect(FileAccess.get_file_as_string(path) == original, "Falha de gravação deve preservar o save anterior byte a byte.")
	DirAccess.remove_absolute(blocked_temporary)
	_expect(bool(saves.call("save_active_slot")), "Gravação seguinte deve substituir o save após recuperar a escrita.")
	state.call("reset_session")
	_expect(str(saves.call("load_slot", 1)).ends_with("exploration.tscn"), "Save substituído deve continuar carregável.")
	_expect(int(state.get("player_hp")) == 44, "Save substituído deve conter o estado novo.")


func _test_import_types(state: Node) -> void:
	state.call("reset_session")
	state.call("import_save_data", {
		"player_hp": [], "rifle_ammo": {}, "rifle_reserve_ammo": null,
		"current_weapon": [], "gold_score": {}, "lapada_charges": [],
		"dungeon_room_index": {}, "dungeon_active": "false", "dungeon_completed": "false",
		"defeated_encounters": {"invalid": "false", "valid": true},
		"inventory": [{"item_id": "health_potion", "quantity": []}],
	})
	_expect(int(state.get("player_hp")) == 100, "HP com tipo inválido deve usar o padrão.")
	_expect(int(state.get("rifle_ammo")) == 5, "Munição com tipo inválido deve usar o padrão.")
	_expect(int(state.get("rifle_reserve_ammo")) == 10, "Reserva com tipo inválido deve usar o padrão.")
	_expect(not bool(state.get("dungeon_active")), "Texto false não deve ativar masmorra.")
	_expect(not bool(state.get("dungeon_completed")), "Texto false não deve completar masmorra.")
	_expect(not bool(state.call("is_encounter_defeated", "invalid")), "Flag inválida não deve derrotar encontro.")
	_expect(bool(state.call("is_encounter_defeated", "valid")), "Flag booleana válida deve ser preservada.")
	_expect(int(state.call("get_inventory_used_slots")) == 0, "Item com quantidade inválida deve ser descartado.")
	state.call("import_save_data", {"player_hp": 75, "gold_score": 5})
	_expect(int(state.get("player_hp")) == 75, "Save antigo sem inventário deve continuar compatível.")


func _test_checkpoint_roundtrip(saves: Node, state: Node) -> void:
	_expect(bool(saves.call("create_new_game", 1)), "Roundtrip deve criar slot.")
	state.call("acquire_armor", "armor_chest")
	state.call("set_player_hp", 108)
	state.call("add_inventory_item", "health_potion", 6)
	state.set("dungeon_active", true)
	state.set("dungeon_room_index", 3)
	_expect(bool(saves.call("save_active_slot")), "Checkpoint do chefe deve ser gravado.")
	state.call("reset_session")
	_expect(str(saves.call("load_slot", 1)).ends_with("main.tscn"), "Quarta sala deve carregar o chefe.")
	_expect(int(state.get("player_hp")) == 108, "HP do equipamento deve sobreviver ao JSON.")
	_expect(int(state.call("get_item_count", "health_potion")) == 6, "Pilhas devem sobreviver ao JSON.")
	state.set("dungeon_completed", true)
	_expect(bool(saves.call("save_active_slot", "completed")), "Checkpoint completo deve ser gravado.")
	_expect(str(saves.call("load_slot", 1)).ends_with("exploration.tscn"), "Conclusão deve retornar à exploração.")
	_expect(not bool(state.get("dungeon_active")), "Conclusão deve desativar a masmorra.")


func _test_progression_save_contract(state: Node) -> void:
	var thresholds := [0, 50, 120, 220, 440, 660, 880]
	for index in range(thresholds.size()):
		state.call("import_save_data", {"experience_total": thresholds[index]})
		_expect(int(state.call("get_level")) == index + 1, "O nível deve ser derivado do limiar cumulativo %d." % thresholds[index])
	state.call("import_save_data", {"experience_total": 40})
	var multiple_levels: Dictionary = state.call("grant_progression_xp", state.XP_SOURCE_DUNGEON_BOSS)
	_expect(int(multiple_levels.get("levels_gained", 0)) == 2, "Cruzar dois limiares em um ganho deve subir dois níveis.")
	_expect(int(state.get("attribute_points_available")) == 2, "Subir dois níveis em um ganho deve conceder exatamente dois pontos.")
	state.call("reset_session")
	var reward_total := 0
	for spec in [
		[state.XP_SOURCE_EXTERIOR_CAPANGA, 20],
		[state.XP_SOURCE_DUNGEON_CAPANGA, 30],
		[state.XP_SOURCE_DUNGEON_LOBO, 30],
		[state.XP_SOURCE_DUNGEON_RASGA, 40],
		[state.XP_SOURCE_DUNGEON_BOSS, 100],
	]:
		var reward: Dictionary = state.call("grant_progression_xp", spec[0])
		_expect(int(reward.get("granted_xp", 0)) == int(spec[1]), "Cada fonte deve conceder sua recompensa exata.")
		reward_total += int(reward.get("granted_xp", 0))
	_expect(reward_total == 220, "Um conjunto completo do grau deve somar 220 XP.")

	state.call("reset_session")
	state.call("set_player_hp", 17)
	var first: Dictionary = state.call("grant_progression_xp", state.XP_SOURCE_EXTERIOR_CAPANGA)
	_expect(int(first.get("granted_xp", 0)) == 20 and int(state.call("get_level")) == 1, "20 XP não devem antecipar o nível 2.")
	var level_up: Dictionary = state.call("grant_progression_xp", state.XP_SOURCE_DUNGEON_CAPANGA)
	_expect(int(level_up.get("levels_gained", 0)) == 1, "50 XP cumulativos devem subir exatamente um nível.")
	_expect(int(state.get("player_hp")) == int(state.call("get_player_max_hp")), "Subir nível deve restaurar a vida ao máximo atual.")
	_expect(int(state.get("attribute_points_available")) == 1, "Cada nível obtido deve conceder um ponto.")
	var duplicate: Dictionary = state.call("grant_progression_xp", state.XP_SOURCE_DUNGEON_CAPANGA)
	_expect(not bool(duplicate.get("success", true)) and int(state.get("experience_total")) == 50, "A mesma fonte e grau não devem conceder XP novamente.")
	_expect(int(state.get("attribute_points_available")) == 1, "Recompensa duplicada não deve conceder outro ponto.")

	var saved: Dictionary = state.call("export_save_data")
	_expect(not saved.has("level"), "O nível derivado não deve ser persistido.")
	state.call("reset_session")
	state.call("import_save_data", saved)
	_expect(int(state.call("get_level")) == 2 and int(state.get("attribute_points_available")) == 1, "XP e pontos devem sobreviver ao roundtrip.")
	_expect(not bool(state.call("grant_progression_xp", state.XP_SOURCE_EXTERIOR_CAPANGA).get("success", true)), "As chaves de recompensa devem sobreviver ao save.")
	state.set("dungeon_grade", 1)
	_expect(bool(state.call("grant_progression_xp", state.XP_SOURCE_EXTERIOR_CAPANGA).get("success", false)), "Um novo grau deve liberar a mesma fonte uma vez.")

	state.call("import_save_data", {"player_hp": 75, "gold_score": 5})
	_expect(int(state.get("experience_total")) == 0 and int(state.call("get_level")) == 1, "Save antigo deve migrar para nível 1 sem XP.")
	_expect(int(state.get("attribute_points_available")) == 0, "Save antigo deve migrar sem pontos.")
	state.call("import_save_data", {"experience_total": 9999, "dungeon_grade": 999, "attribute_points_available": 999})
	_expect(int(state.get("experience_total")) == 880 and int(state.call("get_level")) == 7, "XP importado deve respeitar o limite do nível 7.")
	_expect(int(state.get("dungeon_grade")) == 3 and int(state.get("attribute_points_available")) == 6, "Grau e pontos importados devem ser saneados.")


func _test_dungeon_grade_contract(state: Node) -> void:
	var expected := [
		[150, 15, 100, 10, 0.30, 0.20, 250],
		[173, 17, 95, 15, 0.35, 0.25, 300],
		[195, 18, 90, 20, 0.40, 0.30, 350],
		[218, 20, 85, 25, 0.45, 0.35, 400],
	]
	for grade in range(expected.size()):
		state.call("reset_session")
		state.set("dungeon_grade", grade)
		var row: Array = expected[grade]
		_expect(int(state.call("get_enemy_max_hp", 150.0)) == row[0], "Grau %d deve escalar a Vida com teto." % grade)
		_expect(int(state.call("get_enemy_damage", 15)) == row[1], "Grau %d deve escalar o dano com teto." % grade)
		_expect(int(state.call("reduce_enemy_damage", 100)) == row[2], "Grau %d deve aplicar a Defesa inimiga." % grade)
		_expect(int(state.call("get_common_enemy_gold")) == row[3], "Grau %d deve usar o ouro comum exato." % grade)
		_expect(is_equal_approx(float(state.call("get_common_potion_drop_chance")), row[4]), "Grau %d deve usar a chance de Poção exata." % grade)
		_expect(is_equal_approx(float(state.call("get_common_armor_drop_chance")), row[5]), "Grau %d deve usar a chance de Armadura exata." % grade)
		_expect(int(state.call("get_boss_gold_reward")) == row[6], "Grau %d deve usar o ouro do chefe exato." % grade)
		_expect(int(state.call("get_enemy_display_level")) == grade + 1, "Grau %d deve exibir o nível correspondente." % grade)

	state.call("reset_session")
	for completed_grade in range(4):
		state.call("begin_dungeon", Vector2.ZERO, 100, 5, 0)
		var gold_before := int(state.get("gold_score"))
		var completion: Dictionary = state.call("complete_dungeon")
		_expect(bool(completion.get("success", false)), "Cada nova execução deve aceitar uma conclusão.")
		_expect(int(completion.get("completed_grade", -1)) == completed_grade, "O chefe deve registrar XP no Grau concluído.")
		_expect(int(completion.get("gold", 0)) == expected[completed_grade][6], "O chefe deve pagar antes de avançar o Grau.")
		_expect(int(state.get("gold_score")) == gold_before + expected[completed_grade][6], "O ouro do chefe deve ser creditado uma vez.")
		_expect(bool(state.call("has_xp_rewarded", state.XP_SOURCE_DUNGEON_BOSS, completed_grade)), "O XP do chefe deve pertencer ao Grau encerrado.")
		_expect(int(state.get("dungeon_grade")) == mini(3, completed_grade + 1), "Vitória deve avançar exatamente um Grau até G3.")
		var duplicate: Dictionary = state.call("complete_dungeon")
		_expect(not bool(duplicate.get("success", true)), "A mesma execução não pode concluir duas vezes.")
	state.call("begin_dungeon", Vector2.ZERO, 100, 5, 0)
	var gold_before_repeated_g3 := int(state.get("gold_score"))
	var repeated_g3: Dictionary = state.call("complete_dungeon")
	_expect(int(state.get("dungeon_grade")) == 3, "Nova vitória em G3 deve manter o Grau máximo.")
	_expect(not bool(repeated_g3.get("success", true)), "Repetir o chefe no G3 deve recusar a recompensa completa.")
	_expect(int(state.get("gold_score")) == gold_before_repeated_g3, "Repetir o chefe no G3 não deve duplicar ouro.")


func _test_pause_layout() -> void:
	var menu := load("res://scripts/pause_menu.gd").new() as Control
	for viewport_size in [Vector2(768, 512), Vector2(768, 900)]:
		menu.size = viewport_size
		var panel: Rect2 = menu.call("_panel_rect")
		for dungeon_available in [false, true]:
			menu.set("dungeon_exit_available", dungeon_available)
			var buttons: Dictionary = menu.call("_main_button_rects")
			for key in buttons:
				var button: Rect2 = buttons[key]
				if button.has_area():
					_expect(panel.encloses(button), "Botão %s deve acompanhar o painel ao redimensionar." % key)
		var confirmations: Dictionary = menu.call("_confirmation_button_rects")
		for button in confirmations.values():
			_expect(panel.encloses(button), "Confirmação deve acompanhar o painel ao redimensionar.")
		_expect(panel.encloses(menu.call("_back_button_rect")), "Voltar deve acompanhar o painel ao redimensionar.")
	menu.free()


func _test_controls_consistency() -> void:
	var title_constants: Dictionary = load("res://scripts/title_menu.gd").get_script_constant_map()
	var pause_constants: Dictionary = load("res://scripts/pause_menu.gd").get_script_constant_map()
	_expect(title_constants["CONTROLS_LEFT"] == pause_constants["LEFT_CONTROLS"], "Menu inicial e pausa devem listar os mesmos controles da coluna esquerda.")
	_expect(title_constants["CONTROLS_RIGHT"] == pause_constants["RIGHT_CONTROLS"], "Menu inicial e pausa devem listar os mesmos controles da coluna direita.")


func _write_slot(data: Dictionary) -> void:
	var file := FileAccess.open(test_root.path_join("save_slot_1.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _cleanup() -> void:
	for file_name in ["save_slot_1.json", "save_slot_1.json.tmp"]:
		var path := ProjectSettings.globalize_path(test_root.path_join(file_name))
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_root))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
