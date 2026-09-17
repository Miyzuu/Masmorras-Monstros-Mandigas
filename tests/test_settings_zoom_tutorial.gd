extends SceneTree

var failures: Array[String] = []
var test_root := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var saves := root.get_node("SaveManager")
	var state := root.get_node("GameState")
	var original: Dictionary = saves.call("get_settings_snapshot")
	test_root = "res://.godot/qa_settings_%d" % OS.get_process_id()
	saves.call("set_storage_root_for_tests", test_root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_root))
	_test_settings_persistence(saves)
	await _test_exploration_zoom_and_interface(saves)
	await _test_dungeon_zoom(state)
	await _test_settings_transitions(saves, state)
	_test_tutorial(saves)
	saves.call("apply_settings_snapshot", original, false)
	saves.call("set_storage_root_for_tests", "user://")
	_cleanup()
	state.call("reset_session")
	if failures.is_empty():
		print("TESTE_CONFIGURACOES_ZOOM_TUTORIAL_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _test_settings_persistence(saves: Node) -> void:
	var configured: Dictionary = saves.call("get_default_settings")
	configured["resolution"] = "1536x1024"
	configured["interface_scale"] = 0.5
	configured["interface_icons_visible"] = false
	configured["tutorial_step"] = 4
	configured["exploration_zoom"] = 0.9
	configured["dungeon_zoom"] = 1.1
	saves.call("apply_settings_snapshot", configured, true)
	saves.set("resolution_preset", "invalid")
	saves.set("interface_scale", 1.0)
	saves.set("interface_icons_visible", true)
	saves.set("tutorial_step", 0)
	saves.set("exploration_zoom", 1.0)
	saves.set("dungeon_zoom", 1.0)
	saves.call("load_settings")
	_expect(str(saves.get("resolution_preset")) == "1536x1024", "Resolução deve persistir no settings.cfg.")
	_expect(is_equal_approx(float(saves.get("interface_scale")), 0.5), "Escala 50% deve persistir.")
	_expect(not bool(saves.get("interface_icons_visible")), "Visibilidade dos ícones deve persistir.")
	_expect(int(saves.get("tutorial_step")) == 4, "Etapa do tutorial deve persistir.")
	_expect(is_equal_approx(float(saves.call("get_camera_zoom", "exploration")), 0.9), "Zoom exterior deve persistir no settings.cfg.")
	_expect(is_equal_approx(float(saves.call("get_camera_zoom", "dungeon")), 1.1), "Zoom da masmorra deve persistir separadamente.")
	configured["interface_scale"] = 0.8
	saves.call("apply_settings_snapshot", configured, false)
	_expect(is_equal_approx(float(saves.get("interface_scale")), 0.75), "Escalas intermediárias devem usar uma das quatro opções permitidas.")
	configured["resolution"] = "inexistente"
	saves.call("apply_settings_snapshot", configured, false)
	_expect(str(saves.get("resolution_preset")) == "768x512", "Preset desconhecido deve voltar ao padrão seguro.")


func _test_exploration_zoom_and_interface(saves: Node) -> void:
	saves.call("apply_settings_snapshot", saves.call("get_default_settings"), false)
	var packed := load("res://scenes/exploration.tscn") as PackedScene
	var exploration := packed.instantiate()
	root.add_child(exploration)
	await process_frame
	exploration.set("scene_transitioning", false)
	for _index in range(20):
		exploration.call("_change_camera_zoom", -1)
	_expect(is_equal_approx(float(exploration.get("user_zoom_level")), 0.85), "Zoom exterior deve parar em 85%.")
	for _index in range(20):
		exploration.call("_change_camera_zoom", 1)
	_expect(is_equal_approx(float(exploration.get("user_zoom_level")), 1.25), "Zoom exterior deve parar em 125%.")
	var inventory := exploration.get_node("InventoryLayer/InventoryUI")
	var inventory_button := inventory.get("quick_inventory_button") as Button
	var attributes_button := inventory.get("quick_attributes_button") as Button
	_expect(inventory_button.size == Vector2(32.0, 32.0) and attributes_button.size == Vector2(32.0, 32.0), "Atalhos visuais devem medir 32×32 no padrão.")
	_expect(inventory_button.focus_mode == Control.FOCUS_ALL and attributes_button.focus_mode == Control.FOCUS_ALL, "Ícones devem participar do foco por Tab.")
	inventory_button.pressed.emit()
	_expect(bool(inventory.call("is_inventory_open")), "Clique/Enter no ícone I deve reutilizar o inventário.")
	inventory.call("close_inventory")
	attributes_button.pressed.emit()
	_expect(bool(inventory.get("attributes_open")), "Clique/Enter no ícone O deve reutilizar Atributos.")
	inventory.call("close_inventory")
	var before_blocked := float(exploration.get("user_zoom_level"))
	inventory.call("open_inventory")
	_expect(not bool(exploration.call("_change_camera_zoom", -1)), "Inventário aberto deve capturar o scroll.")
	_expect(is_equal_approx(float(exploration.get("user_zoom_level")), before_blocked), "UI aberta não pode alterar o zoom.")
	inventory.call("close_inventory")
	var ui_settings: Dictionary = saves.call("get_settings_snapshot")
	ui_settings["interface_scale"] = 0.5
	ui_settings["interface_icons_visible"] = false
	saves.call("apply_settings_snapshot", ui_settings, false)
	var hud := exploration.get_node("Interface/RealtimeHUD") as Control
	_expect(is_equal_approx(hud.scale.x, 0.5), "HUD deve aceitar escala de 50%.")
	_expect(inventory_button.scale == Vector2.ONE * 0.5 and attributes_button.scale == Vector2.ONE * 0.5, "Atalhos I/O devem acompanhar a escala de 50%.")
	_expect(not bool(inventory.get("quick_inventory_button").visible), "Ícones devem obedecer à visibilidade configurada.")
	exploration.queue_free()
	await process_frame


func _test_dungeon_zoom(state: Node) -> void:
	state.set("dungeon_active", true)
	state.call("reset_dungeon_progress")
	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	var dungeon := packed.instantiate()
	root.add_child(dungeon)
	await process_frame
	dungeon.set("scene_transitioning", false)
	for _index in range(20):
		dungeon.call("_change_camera_zoom", -1)
	_expect(is_equal_approx(float(dungeon.get("user_zoom_level")), 1.0), "Zoom da masmorra deve parar em 100%.")
	for _index in range(20):
		dungeon.call("_change_camera_zoom", 1)
	_expect(is_equal_approx(float(dungeon.get("user_zoom_level")), 1.25), "Zoom da masmorra deve parar em 125%.")
	dungeon.queue_free()
	await process_frame


func _test_tutorial(saves: Node) -> void:
	saves.call("set_tutorial_progress", 0, false)
	var tutorial := load("res://scripts/tutorial_overlay.gd").new() as Control
	root.add_child(tutorial)
	var skip := InputEventKey.new()
	skip.keycode = KEY_T
	skip.pressed = true
	tutorial.call("_input", skip)
	_expect(bool(saves.get("tutorial_completed")), "T deve pular o tutorial sem bloquear o jogo.")
	saves.call("set_tutorial_progress", 7, false)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	tutorial.call("_input", wheel)
	_expect(bool(saves.get("tutorial_completed")), "A dica de zoom deve concluir sem modal.")
	saves.call("reset_tutorial")
	_expect(int(saves.get("tutorial_step")) == 0 and not bool(saves.get("tutorial_completed")), "Repetir tutorial deve restaurar a primeira etapa.")
	tutorial.queue_free()


func _test_settings_transitions(saves: Node, state: Node) -> void:
	var window_size := root.size
	root.size = Vector2i(768, 512)
	var configured: Dictionary = saves.call("get_default_settings")
	configured["interface_scale"] = 0.75
	configured["interface_icons_visible"] = false
	configured["exploration_zoom"] = 0.9
	configured["dungeon_zoom"] = 1.1
	configured["tutorial_completed"] = true
	saves.call("apply_settings_snapshot", configured, true)
	state.call("reset_session")
	_expect(change_scene_to_file("res://scenes/exploration.tscn") == OK, "A exploração deve carregar para testar transições reais.")
	await scene_changed
	var scene := current_scene
	scene.set_physics_process(false)
	_expect_context_settings(scene, 0.9, 0.75)
	var hud := scene.get_node("Interface/RealtimeHUD") as Control
	_expect_hud_anchor_scales(hud)
	hud.call("apply_interface_settings", 0.75, false)
	var gold_rect: Rect2 = hud.get_script().get_script_constant_map()["GOLD_BUTTON_RECT"]
	_expect(hud.call("get_gold_button_rect") == hud.get_global_transform() * gold_rect, "A hitbox de ouro deve acompanhar o pivô e a escala da HUD.")
	scene.call("_prepare_dungeon_entry")
	scene.call("_start_scene_transition", "res://scenes/dungeon.tscn")
	await scene_changed
	scene = current_scene
	scene.set_physics_process(false)
	scene.set("scene_transitioning", false)
	_expect_context_settings(scene, 1.1, 0.75)
	for room in range(3):
		state.call("mark_dungeon_room_cleared", state.call("get_current_dungeon_room_id"))
		scene.set("capanga_active", false)
		scene.set("scene_transitioning", false)
		_expect(bool(scene.call("_advance_to_next_room")), "A transição real de piso deve ser iniciada.")
		await scene_changed
		scene = current_scene
		scene.set_physics_process(false)
		if room < 2:
			_expect_context_settings(scene, 1.1, 0.75)
	_expect(bool(scene.get("boss_mode")), "O terceiro avanço deve carregar o chefe.")
	_expect((scene as Node2D).get_global_transform().get_scale().is_equal_approx(Vector2.ONE), "O chefe deve permanecer em 100%, sem zoom de mundo herdado.")
	_expect(is_equal_approx(float(saves.call("get_camera_zoom", "boss")), 1.0), "O contexto do chefe deve manter zoom fixo 100%.")
	_expect(is_equal_approx(float(saves.call("get_camera_zoom", "dungeon")), 1.1), "Entrar no chefe não pode sobrescrever o último zoom válido da masmorra.")
	scene.call("_exit_boss_without_victory")
	await scene_changed
	scene = current_scene
	scene.set_physics_process(false)
	_expect_context_settings(scene, 0.9, 0.75)
	scene.queue_free()
	await process_frame
	_expect(bool(saves.call("create_new_game", 1)), "Nova sessão isolada deve ser criada.")
	change_scene_to_file("res://scenes/exploration.tscn")
	await scene_changed
	scene = current_scene
	scene.set_physics_process(false)
	_expect_context_settings(scene, 0.9, 0.75)
	scene.queue_free()
	await process_frame
	saves.call("delete_slot", 1)
	root.size = window_size


func _expect_hud_anchor_scales(hud: Control) -> void:
	var panel: Rect2 = hud.call("_main_panel_rect")
	var expected_bottom := 488
	var expected_tops := {0.5: 417, 0.75: 382, 0.9: 360, 1.0: 346}
	for interface_scale in [0.5, 0.75, 0.9, 1.0]:
		hud.call("apply_interface_settings", interface_scale, false)
		var transformed_panel: Rect2 = hud.get_global_transform() * panel
		_expect(roundi(transformed_panel.end.y) == expected_bottom, "A escala %d%% deve manter a borda inferior em y=488." % roundi(interface_scale * 100.0))
		_expect(roundi(transformed_panel.position.y) == int(expected_tops[interface_scale]), "A escala %d%% deve posicionar o topo em y=%d." % [roundi(interface_scale * 100.0), expected_tops[interface_scale]])
		_expect(is_equal_approx(transformed_panel.size.y, panel.size.y * interface_scale), "A escala %d%% deve reduzir a HUD inteira." % roundi(interface_scale * 100.0))


func _expect_context_settings(scene: Node, zoom: float, expected_interface_scale: float) -> void:
	_expect(is_equal_approx(float(scene.get("user_zoom_level")), zoom), "O zoom escolhido deve sobreviver à transição.")
	_expect((scene.get_node("Camera2D") as Camera2D).zoom.is_equal_approx(Vector2.ONE * zoom), "A nova câmera deve reaplicar o zoom salvo.")
	var hud := scene.get_node("Interface/RealtimeHUD") as Control
	_expect(hud.scale.is_equal_approx(Vector2.ONE * expected_interface_scale), "A nova HUD deve reaplicar a escala salva.")
	var panel: Rect2 = hud.get_global_transform() * (hud.call("_main_panel_rect") as Rect2)
	_expect(is_equal_approx(panel.end.y, get_root().get_visible_rect().size.y - 24.0), "A borda inferior deve manter o offset seguro após cada transição.")
	var inventory := scene.get_node("InventoryLayer/InventoryUI")
	_expect(not bool(inventory.get("quick_inventory_button").visible), "A nova cena deve preservar ícones ocultos.")


func _cleanup() -> void:
	var absolute := ProjectSettings.globalize_path(test_root)
	for name in ["settings.cfg"]:
		DirAccess.remove_absolute(absolute.path_join(name))
	DirAccess.remove_absolute(absolute)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
