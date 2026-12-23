extends SceneTree

const SFX_EQUIP_ARMOR := "res://assets/art/audio/equipando_armadura.wav"
const SFX_HEALTH_POTION := "res://assets/art/audio/bebendo_pocao.wav"

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game_state := root.get_node("GameState")
	_test_inventory_and_potion(game_state)
	_test_health_potion_audio(game_state)
	_test_equipment_and_attributes(game_state)
	_test_progression_attributes(game_state)
	_test_attribute_ui_flow(game_state)
	_test_explicit_equipment_audio(game_state)
	_test_loot(game_state)
	_test_save_compatibility(game_state)
	_finish(game_state)


func _test_inventory_and_potion(game_state: Node) -> void:
	game_state.call("reset_session")
	var added: Dictionary = game_state.call("add_inventory_item", "health_potion", 6)
	_expect(int(added.get("accepted", 0)) == 6, "Seis poções devem caber no inventário.")
	_expect(int(game_state.call("get_inventory_used_slots")) == 2, "Seis poções devem ocupar pilhas de 5 e 1.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 6, "A contagem deve somar todas as pilhas.")

	var refused: Dictionary = game_state.call("use_health_potion")
	_expect(not bool(refused.get("success", false)), "Vida cheia deve recusar a poção.")
	_expect(str(refused.get("reason", "")) == "full_health", "A recusa deve informar vida cheia.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 6, "Poção recusada não deve ser consumida.")

	game_state.call("set_player_hp", 40)
	var used: Dictionary = game_state.call("use_health_potion")
	_expect(bool(used.get("success", false)), "Poção deve ser usada com vida incompleta.")
	_expect(int(used.get("healed", 0)) == 30, "Poção deve curar 30% da vida máxima base.")
	_expect(int(game_state.get("player_hp")) == 70, "A cura deve atualizar a vida persistida.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 5, "Uma poção deve ser consumida.")

	game_state.call("reset_session")
	for _index in range(12):
		game_state.call("add_inventory_item", "armor_head", 1)
	var overflow: Dictionary = game_state.call("add_inventory_item", "armor_head", 1)
	_expect(int(game_state.call("get_inventory_used_slots")) == 12, "O inventário deve respeitar os 12 slots.")
	_expect(int(overflow.get("remaining", 0)) == 1, "Item excedente deve permanecer fora do inventário cheio.")


func _test_equipment_and_attributes(game_state: Node) -> void:
	game_state.call("reset_session")
	for item_id in ["armor_head", "armor_chest", "armor_legs", "armor_feet"]:
		var result: Dictionary = game_state.call("acquire_armor", item_id)
		_expect(bool(result.get("equipped", false)), "%s deve autoequipar em slot vazio." % item_id)

	_expect(int(game_state.call("get_defense_points")) == 8, "Quatro armaduras devem conceder 8 de Defesa.")
	_expect(int(game_state.call("get_player_max_hp")) == 110, "Vigor equipado deve conceder 10 de vida máxima.")
	_expect(int(game_state.call("get_rifle_damage", 25)) == 30, "Pontaria deve adicionar 5 ao Rifle.")
	_expect(int(game_state.call("get_knife_damage", 20)) == 25, "Força deve adicionar 5 à Peixeira.")
	_expect(is_equal_approx(float(game_state.call("get_player_critical_chance", 0.25)), 0.30), "Pontaria deve adicionar 5 pontos percentuais de crítico.")
	_expect(is_equal_approx(float(game_state.call("get_player_movement_speed", 140.0)), 145.0), "As botas devem conceder +5 px/s de Movimento.")
	_expect(is_equal_approx(float(game_state.call("get_dungeon_knife_interval", 0.8)), 0.8), "As botas não devem alterar Velocidade de ataque.")
	_expect(int(game_state.call("reduce_player_damage", 50)) == 42, "Oito de Defesa devem reduzir 16% de 50.")

	game_state.call("set_player_hp", 110)
	var unequipped: Dictionary = game_state.call("unequip_armor", "chest")
	_expect(bool(unequipped.get("success", false)), "A armadura de busto deve poder ser guardada.")
	_expect(int(game_state.call("get_player_max_hp")) == 100, "Remover Vigor deve restaurar a vida máxima base.")
	_expect(int(game_state.get("player_hp")) == 100, "Remover Vigor deve limitar a vida ao novo máximo.")
	var equipped_again: Dictionary = game_state.call("equip_inventory_item", 0)
	_expect(bool(equipped_again.get("success", false)), "A armadura guardada deve poder ser reequipada.")


func _test_progression_attributes(game_state: Node) -> void:
	game_state.call("import_save_data", {"experience_total": 880, "attribute_points_available": 6})
	game_state.call("set_player_hp", 40)
	for attribute_id in game_state.ATTRIBUTES:
		_expect(bool(game_state.call("apply_attribute_point", attribute_id).get("success", false)), "Cada um dos cinco atributos deve aceitar um ponto disponível.")
	_expect(int(game_state.get("attribute_points_available")) == 1, "Cinco atributos devem consumir cinco dos seis pontos máximos.")
	_expect(int(game_state.call("get_player_max_hp")) == 110 and int(game_state.get("player_hp")) == 50, "Vigor aplicado deve somar 10 à vida máxima e atual.")
	_expect(int(game_state.call("get_rifle_damage", 25)) == 30, "Pontaria aplicada deve somar 5 ao Rifle.")
	_expect(is_equal_approx(float(game_state.call("get_player_critical_chance", 0.25)), 0.30), "Pontaria aplicada deve somar 5 pontos percentuais ao crítico.")
	_expect(int(game_state.call("get_knife_damage", 20)) == 25, "Força aplicada deve somar 5 à Peixeira.")
	_expect(is_equal_approx(float(game_state.call("get_dungeon_knife_interval", 0.8)), 0.75), "Velocidade aplicada deve reduzir 0,05 s somente do intervalo da Peixeira na masmorra.")
	_expect(is_equal_approx(float(game_state.call("get_player_movement_speed", 140.0)), 145.0), "Movimento aplicado deve somar 5 px/s.")
	game_state.call("apply_attribute_point", game_state.ATTRIBUTE_SPEED)
	_expect(int(game_state.get("attribute_points_available")) == 0, "O sexto ponto deve encerrar o limite do nível 7.")
	_expect(not bool(game_state.call("apply_attribute_point", game_state.ATTRIBUTE_VIGOR).get("success", true)), "Sem pontos disponíveis, novos investimentos devem ser recusados.")
	game_state.call("import_save_data", {"experience_total": 880, "attribute_points_available": 6})
	for _point in range(6):
		game_state.call("apply_attribute_point", game_state.ATTRIBUTE_SPEED)
	_expect(is_equal_approx(float(game_state.call("get_dungeon_knife_interval", 0.8)), 0.5), "Seis pontos de Velocidade devem respeitar o piso de 0,50 s.")
	game_state.call("import_save_data", {"experience_total": 880, "attribute_points_available": 6})
	for _point in range(6):
		game_state.call("apply_attribute_point", game_state.ATTRIBUTE_AIM)
	_expect(is_equal_approx(float(game_state.call("get_player_critical_chance", 0.25)), 0.5), "Pontaria deve respeitar o teto de crítico de 50%.")


func _test_attribute_ui_flow(game_state: Node) -> void:
	game_state.call("import_save_data", {"experience_total": 50, "attribute_points_available": 1})
	var inventory_ui := load("res://scripts/inventory_ui.gd").new() as Control
	root.add_child(inventory_ui)
	inventory_ui.call("configure", Callable(self, "_allow_ui"), false, true, Callable(self, "_level_rect"))
	var toggle_attributes := InputEventKey.new()
	toggle_attributes.keycode = KEY_O
	toggle_attributes.pressed = true
	inventory_ui.call("_input", toggle_attributes)
	_expect(bool(inventory_ui.get("attributes_open")), "O deve abrir a página de atributos fora do chefe.")
	inventory_ui.call("_begin_attribute_confirmation", game_state.ATTRIBUTE_VIGOR)
	_expect(not bool(inventory_ui.get("confirmation_accept_selected")), "A confirmação deve iniciar em Cancelar.")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	inventory_ui.call("_handle_attributes_key", enter)
	_expect(int(game_state.get("attribute_points_available")) == 1, "Enter no padrão Cancelar não deve gastar ponto.")
	inventory_ui.call("_begin_attribute_confirmation", game_state.ATTRIBUTE_VIGOR)
	inventory_ui.set("confirmation_accept_selected", true)
	inventory_ui.call("_handle_attributes_key", enter)
	_expect(int(game_state.get("attribute_points_available")) == 0, "Confirmar deve gastar exatamente um ponto.")
	inventory_ui.call("_input", toggle_attributes)
	_expect(not bool(inventory_ui.call("is_inventory_open")), "Fechar uma abertura direta deve retornar ao jogo.")
	inventory_ui.call("open_inventory")
	inventory_ui.call("_input", toggle_attributes)
	inventory_ui.call("_input", toggle_attributes)
	_expect(bool(inventory_ui.call("is_inventory_open")) and not bool(inventory_ui.get("attributes_open")), "Fechar Atributos aberto pelo Inventário deve voltar ao Inventário.")
	inventory_ui.call("close_inventory")
	var level_click := InputEventMouseButton.new()
	level_click.button_index = MOUSE_BUTTON_LEFT
	level_click.pressed = true
	level_click.position = Vector2(12.0, 12.0)
	inventory_ui.call("_input", level_click)
	_expect(bool(inventory_ui.get("attributes_open")), "Clicar no módulo de nível deve abrir a mesma página de atributos.")
	inventory_ui.call("_input", toggle_attributes)
	inventory_ui.call("configure", Callable(self, "_allow_ui"), false, false)
	inventory_ui.call("_input", toggle_attributes)
	_expect(not bool(inventory_ui.get("attributes_open")), "A página deve permanecer indisponível no chefe.")
	inventory_ui.free()


func _allow_ui() -> bool:
	return true


func _level_rect() -> Rect2:
	return Rect2(0.0, 0.0, 24.0, 24.0)


func _test_health_potion_audio(game_state: Node) -> void:
	game_state.call("reset_session")
	game_state.call("add_inventory_item", "health_potion", 1)
	game_state.call("set_player_hp", 40)
	var inventory_ui_script := load("res://scripts/inventory_ui.gd") as GDScript
	_expect(inventory_ui_script != null, "A interface de inventário deve carregar para testar a poção.")
	if inventory_ui_script == null:
		return
	var inventory_ui := inventory_ui_script.new() as Control
	root.add_child(inventory_ui)

	_clear_sfx_players()
	inventory_ui.call("_use_health_potion")
	_expect(_count_sfx(SFX_HEALTH_POTION) == 1, "Consumir poção pela interface deve tocar o WAV uma vez.")

	game_state.call("add_inventory_item", "health_potion", 1)
	game_state.call("set_player_hp", game_state.call("get_player_max_hp"))
	_clear_sfx_players()
	inventory_ui.call("_use_health_potion")
	_expect(_count_sfx(SFX_HEALTH_POTION) == 0, "Poção não consumida não deve tocar o WAV.")
	inventory_ui.free()


func _test_explicit_equipment_audio(game_state: Node) -> void:
	game_state.call("reset_session")
	game_state.call("acquire_armor", "armor_head")
	game_state.call("unequip_armor", "head")
	var inventory_ui_script := load("res://scripts/inventory_ui.gd") as GDScript
	_expect(inventory_ui_script != null, "A interface de inventário deve carregar para testar equipamento explícito.")
	if inventory_ui_script == null:
		return
	var inventory_ui := inventory_ui_script.new() as Control
	_clear_sfx_players()
	root.add_child(inventory_ui)
	_expect(_count_sfx(SFX_EQUIP_ARMOR) == 0, "Abrir ou carregar o inventário não deve tocar armadura.")

	_clear_sfx_players()
	inventory_ui.call("_activate_inventory_slot", 0)
	_expect(_count_sfx(SFX_EQUIP_ARMOR) == 1, "Equipar armadura explicitamente deve tocar o WAV uma vez.")
	_clear_sfx_players()
	inventory_ui.call("_activate_inventory_slot", 0)
	_expect(_count_sfx(SFX_EQUIP_ARMOR) == 0, "Falha ao equipar não deve tocar o WAV.")
	inventory_ui.call("_unequip_slot", "head")
	_expect(_count_sfx(SFX_EQUIP_ARMOR) == 0, "Remover armadura não deve tocar o som de equipamento.")
	inventory_ui.free()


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


func _test_loot(game_state: Node) -> void:
	game_state.call("reset_session")
	var guaranteed: Dictionary = game_state.call("generate_common_enemy_loot", "armor_head", 0.0, 0.0)
	var guaranteed_items: Array = guaranteed.get("items", [])
	_expect(int(guaranteed.get("gold", 0)) == 10, "Inimigo comum deve conceder 10 moedas.")
	_expect(guaranteed_items == ["health_potion", "armor_head"], "Rolagens baixas devem conceder poção e armadura.")

	var empty: Dictionary = game_state.call("generate_common_enemy_loot", "armor_head", 1.0, 1.0)
	_expect(Array(empty.get("items", [])).is_empty(), "Rolagens altas não devem conceder itens.")
	_expect(int(game_state.get("gold_score")) == 20, "Cada geração de espólio deve somar as moedas garantidas.")


func _test_save_compatibility(game_state: Node) -> void:
	game_state.call("reset_session")
	game_state.call("add_inventory_item", "health_potion", 6)
	game_state.call("acquire_armor", "armor_head")
	game_state.call("set_player_hp", 73)
	var saved: Dictionary = game_state.call("export_save_data")

	game_state.call("reset_session")
	game_state.call("import_save_data", saved)
	_expect(int(game_state.get("player_hp")) == 73, "O save deve restaurar a vida.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 6, "O save deve restaurar o inventário.")
	_expect(str(game_state.call("get_equipped_item", "head")) == "armor_head", "O save deve restaurar o equipamento.")

	game_state.call("import_save_data", {"player_hp": 75, "gold_score": 5})
	_expect(int(game_state.get("player_hp")) == 75, "Save antigo deve restaurar os campos existentes.")
	_expect(int(game_state.call("get_inventory_used_slots")) == 0, "Save antigo deve iniciar com inventário vazio.")
	_expect(str(game_state.call("get_equipped_item", "head")).is_empty(), "Save antigo deve iniciar sem equipamento.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish(game_state: Node) -> void:
	game_state.call("reset_session")
	if failures.is_empty():
		print("TESTE_INVENTARIO_E_EQUIPAMENTO_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)
