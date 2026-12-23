extends SceneTree

const SHOP_OPEN_SFX := "res://assets/art/audio/abrir_loja.wav"

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game_state := root.get_node("GameState")
	_test_transactions(game_state)
	_test_resale_contract(game_state)
	_test_atomic_failures(game_state)
	_test_persistence(game_state)
	await _test_exploration_modal(game_state)
	await _test_blocked_scenes()
	_finish(game_state)


func _test_transactions(game_state: Node) -> void:
	game_state.call("reset_session")
	game_state.call("add_gold", 40)
	var bought_potion: Dictionary = game_state.call("shop_buy_health_potion")
	_expect(bool(bought_potion.get("success", false)), "A loja deve comprar uma poção por 20 de ouro.")
	_expect(int(game_state.get("gold_score")) == 20, "Comprar poção deve descontar exatamente 20 de ouro.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 1, "A poção comprada deve entrar no inventário.")

	var sold_potion: Dictionary = game_state.call("shop_sell_health_potion")
	_expect(bool(sold_potion.get("success", false)), "A loja deve vender uma poção possuída.")
	_expect(int(game_state.get("gold_score")) == 30, "Vender poção deve adicionar exatamente 10 de ouro.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 0, "Vender deve remover somente uma poção.")

	var bought_ammo: Dictionary = game_state.call("shop_buy_rifle_ammo_pack")
	_expect(bool(bought_ammo.get("success", false)), "A loja deve comprar um pacote de munição por 10 de ouro.")
	_expect(int(game_state.get("gold_score")) == 20, "Comprar munição deve descontar exatamente 10 de ouro.")
	_expect(int(game_state.get("rifle_reserve_ammo")) == 15, "O pacote deve adicionar exatamente 5 balas à reserva.")


func _test_resale_contract(game_state: Node) -> void:
	game_state.call("reset_session")
	game_state.call("add_inventory_item", "health_potion", 2)
	var potion_sale: Dictionary = game_state.call("shop_sell_one", "health_potion")
	_expect(bool(potion_sale.get("success", false)) and int(potion_sale.get("price", 0)) == 10, "A revenda deve aceitar uma Poção por 10 de ouro.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 1 and int(game_state.get("gold_score")) == 10, "Cada confirmação deve remover uma única Poção.")

	game_state.call("add_inventory_item", "armor_head", 1)
	var armor_sale: Dictionary = game_state.call("shop_sell_one", "armor_head")
	_expect(bool(armor_sale.get("success", false)) and int(armor_sale.get("price", 0)) == 15, "A revenda deve aceitar uma armadura solta por 15 de ouro.")
	_expect(int(game_state.call("get_item_count", "armor_head")) == 0 and int(game_state.get("gold_score")) == 25, "Vender armadura deve remover uma unidade e creditar 15.")

	game_state.call("acquire_armor", "armor_chest")
	var before_equipped := game_state.call("export_save_data") as Dictionary
	var equipped_sale: Dictionary = game_state.call("shop_sell_one", "armor_chest")
	_expect(str(equipped_sale.get("reason", "")) == "equipped", "Armadura equipada deve exigir desequipar primeiro.")
	_expect(game_state.call("export_save_data") == before_equipped, "Recusar armadura equipada não pode alterar inventário nem ouro.")

	game_state.call("add_inventory_item", "coin", 1)
	var before_blocked := game_state.call("export_save_data") as Dictionary
	for blocked_item in ["coin", "rifle", "ammo", "mission_item", "unique_item", "unknown"]:
		var blocked_sale: Dictionary = game_state.call("shop_sell_one", blocked_item)
		_expect(str(blocked_sale.get("reason", "")) == "blocked", "%s deve permanecer bloqueado para venda." % blocked_item)
	_expect(game_state.call("export_save_data") == before_blocked, "Itens bloqueados não podem conceder ouro nem desaparecer.")


func _test_atomic_failures(game_state: Node) -> void:
	game_state.call("reset_session")
	var no_gold_potion: Dictionary = game_state.call("shop_buy_health_potion")
	_expect(str(no_gold_potion.get("reason", "")) == "insufficient_gold", "Comprar poção sem ouro deve explicar a recusa.")
	_expect(int(game_state.get("gold_score")) == 0 and int(game_state.call("get_item_count", "health_potion")) == 0, "Falha por ouro não pode alterar inventário ou saldo.")

	game_state.call("add_gold", 100)
	for _index in range(12):
		game_state.call("add_inventory_item", "armor_head", 1)
	var full_inventory: Dictionary = game_state.call("shop_buy_health_potion")
	_expect(str(full_inventory.get("reason", "")) == "inventory_full", "Inventário cheio deve bloquear a compra.")
	_expect(int(game_state.get("gold_score")) == 100 and int(game_state.call("get_item_count", "health_potion")) == 0, "Compra bloqueada pelo inventário deve ser atômica.")

	game_state.call("reset_session")
	var no_potion: Dictionary = game_state.call("shop_sell_health_potion")
	_expect(str(no_potion.get("reason", "")) == "no_potion", "Venda sem poção deve explicar a recusa.")
	_expect(int(game_state.get("gold_score")) == 0, "Venda recusada não pode conceder ouro.")

	game_state.call("add_gold", 20)
	game_state.call("set_rifle_reserve_ammo", 20)
	var full_reserve: Dictionary = game_state.call("shop_buy_rifle_ammo_pack")
	_expect(str(full_reserve.get("reason", "")) == "reserve_full", "Reserva cheia deve bloquear o pacote.")
	_expect(int(game_state.get("gold_score")) == 20 and int(game_state.get("rifle_reserve_ammo")) == 20, "Reserva cheia não pode alterar saldo ou munição.")

	game_state.call("set_rifle_reserve_ammo", 18)
	var partial_space: Dictionary = game_state.call("shop_buy_rifle_ammo_pack")
	_expect(str(partial_space.get("reason", "")) == "insufficient_space", "A loja deve recusar pacote que não caiba inteiro.")
	_expect(int(game_state.get("gold_score")) == 20 and int(game_state.get("rifle_reserve_ammo")) == 18, "Pacote sem espaço integral deve ser atômico.")

	game_state.call("set_rifle_reserve_ammo", 10)
	game_state.set("gold_score", 0)
	var no_gold_ammo: Dictionary = game_state.call("shop_buy_rifle_ammo_pack")
	_expect(str(no_gold_ammo.get("reason", "")) == "insufficient_gold", "Comprar munição sem ouro deve explicar a recusa.")
	_expect(int(game_state.get("rifle_reserve_ammo")) == 10, "Falha por ouro não pode conceder munição.")


func _test_persistence(game_state: Node) -> void:
	game_state.call("reset_session")
	game_state.call("add_gold", 40)
	game_state.call("shop_buy_health_potion")
	game_state.call("shop_buy_rifle_ammo_pack")
	game_state.call("add_inventory_item", "armor_feet", 1)
	game_state.call("shop_sell_one", "armor_feet")
	var saved: Dictionary = game_state.call("export_save_data")
	game_state.call("reset_session")
	game_state.call("import_save_data", saved)
	_expect(int(game_state.get("gold_score")) == 25, "O save deve restaurar o saldo após compra e revenda.")
	_expect(int(game_state.get("rifle_reserve_ammo")) == 15, "O save deve restaurar a reserva comprada.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 1, "O save deve restaurar a poção comprada.")
	_expect(int(game_state.call("get_item_count", "armor_feet")) == 0, "O save não deve restaurar a unidade já vendida.")


func _test_exploration_modal(game_state: Node) -> void:
	var saves := root.get_node("SaveManager")
	var test_root := "res://.godot/qa_shop_%d" % OS.get_process_id()
	saves.call("set_storage_root_for_tests", test_root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	_expect(bool(saves.call("create_new_game", 1)), "O teste da Loja deve criar um save isolado.")
	game_state.call("reset_session")
	game_state.call("add_inventory_item", "health_potion", 2)
	var packed := load("res://scenes/exploration.tscn") as PackedScene
	_expect(packed != null, "A exploração deve carregar para validar a loja.")
	if packed == null:
		_cleanup_shop_test_saves(saves, test_root)
		return
	var exploration := packed.instantiate()
	root.add_child(exploration)
	await process_frame
	var shop := exploration.get_node_or_null("ShopLayer/ShopUI") as Control
	var hud := exploration.get_node_or_null("Interface/RealtimeHUD") as Control
	_expect(shop != null and hud != null, "A exploração deve criar a loja sobre o HUD passivo.")
	if shop == null or hud == null:
		exploration.queue_free()
		await process_frame
		_cleanup_shop_test_saves(saves, test_root)
		return

	_clear_sfx_players()
	_send_key(KEY_P)
	await process_frame
	_expect(bool(shop.call("is_shop_open")), "P deve abrir a loja na exploração.")
	_expect(paused, "A loja aberta deve pausar a exploração.")
	_expect(_count_sfx(SHOP_OPEN_SFX) == 1, "Abrir a loja deve tocar abrir_loja.wav uma vez.")
	_expect(not bool(shop.call("open_shop")), "A loja já aberta não deve abrir novamente.")
	_expect(_count_sfx(SHOP_OPEN_SFX) == 1, "Tentativa redundante não deve repetir o som de abertura.")

	shop.call("_set_tab", 1)
	_expect(int(shop.get("selected_tab")) == 1, "A aba VENDER deve usar a Loja existente.")
	_expect((shop.call("_sell_entries") as Array).size() == 1, "A grade de venda deve listar somente tipos presentes ou equipados.")
	shop.call("_select_sell_entry")
	_expect(not bool(shop.get("confirmation_accept_selected")), "A confirmação deve iniciar em CANCELAR.")
	_send_key(KEY_ENTER)
	await process_frame
	_expect(int(game_state.call("get_item_count", "health_potion")) == 2 and int(game_state.get("gold_score")) == 0, "Cancelar não deve vender nem conceder ouro.")
	shop.call("_select_sell_entry")
	_send_key(KEY_RIGHT)
	_send_key(KEY_ENTER)
	await process_frame
	_expect(int(game_state.call("get_item_count", "health_potion")) == 1 and int(game_state.get("gold_score")) == 10, "Confirmar por teclado deve vender exatamente uma unidade.")
	shop.call("_confirm_pending_sale")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 1 and int(game_state.get("gold_score")) == 10, "Repetir a confirmação não pode duplicar a venda.")
	game_state.call("add_inventory_item", "armor_legs", 1)
	shop.set("selected_sell_index", 1)
	shop.call("_select_sell_entry")
	var confirmation := shop.call("_confirmation_rects") as Dictionary
	_send_shop_click(shop, (confirmation["cancel"] as Rect2).get_center())
	_expect(int(game_state.call("get_item_count", "armor_legs")) == 1 and int(game_state.get("gold_score")) == 10, "Cancelar com o mouse não pode vender a armadura.")
	shop.call("_select_sell_entry")
	confirmation = shop.call("_confirmation_rects") as Dictionary
	_send_shop_click(shop, (confirmation["confirm"] as Rect2).get_center())
	_expect(int(game_state.call("get_item_count", "armor_legs")) == 0 and int(game_state.get("gold_score")) == 25, "Confirmar com o mouse deve vender uma armadura por 15.")
	game_state.call("reset_session")
	_expect(str(saves.call("load_slot", 1)).ends_with("exploration.tscn"), "A revenda deve salvar pelo fluxo existente da exploração.")
	_expect(int(game_state.call("get_item_count", "health_potion")) == 1 and int(game_state.call("get_item_count", "armor_legs")) == 0 and int(game_state.get("gold_score")) == 25, "O reload deve preservar quantidades e ouro das revendas.")

	_send_key(KEY_P)
	await process_frame
	_expect(not bool(shop.call("is_shop_open")), "P deve fechar a loja aberta.")
	var gold_rect: Rect2 = hud.call("get_gold_button_rect")
	shop.call("_try_open_from_point", gold_rect.get_center())
	_expect(bool(shop.call("is_shop_open")), "Clique esquerdo no painel de ouro deve abrir a loja.")
	_send_key(KEY_ESCAPE)
	await process_frame
	_expect(not bool(shop.call("is_shop_open")), "Esc deve fechar a loja sem abrir o pause.")

	exploration.set("overview_enabled", true)
	_expect(not bool(shop.call("open_shop")), "A visão geral deve bloquear a loja.")
	exploration.set("overview_enabled", false)
	exploration.set("dungeon_prompt_visible", true)
	_expect(not bool(shop.call("open_shop")), "Um diálogo ativo deve bloquear a loja.")
	exploration.set("dungeon_prompt_visible", false)
	exploration.set("scene_transitioning", true)
	_expect(not bool(shop.call("open_shop")), "Uma transição deve bloquear a loja.")
	exploration.set("scene_transitioning", false)

	exploration.queue_free()
	await process_frame
	paused = false
	_cleanup_shop_test_saves(saves, test_root)


func _cleanup_shop_test_saves(saves: Node, test_root: String) -> void:
	for file_name in ["save_slot_1.json", "save_slot_1.json.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_root.path_join(file_name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_root))
	saves.call("set_storage_root_for_tests", "user://")
	saves.set("active_slot", 0)


func _test_blocked_scenes() -> void:
	for scene_path in ["res://scenes/dungeon.tscn", "res://scenes/main.tscn"]:
		var packed := load(scene_path) as PackedScene
		_expect(packed != null, "%s deve carregar para validar o bloqueio da loja." % scene_path)
		if packed == null:
			continue
		var scene := packed.instantiate()
		root.add_child(scene)
		await process_frame
		_expect(scene.get_node_or_null("ShopLayer/ShopUI") == null, "A loja não deve existir em %s." % scene_path)
		scene.queue_free()
		await process_frame


func _send_key(keycode: int) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	Input.parse_input_event(event)


func _send_shop_click(shop: Control, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	shop.call("_input", event)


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
	paused = false
	game_state.call("reset_session")
	if failures.is_empty():
		print("TESTE_LOJA_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)
