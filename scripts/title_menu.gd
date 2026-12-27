extends Control

const SettingsPanelScript = preload("res://scripts/settings_panel.gd")
const FUNDO := preload("res://assets/art/ui/menu_fundo.jpg")

enum Screen {
	MAIN,
	SLOTS,
}

enum SlotMode {
	NEW_GAME,
	CONTINUE,
}

var current_screen := Screen.MAIN
var slot_mode := SlotMode.NEW_GAME
var mouse_position := Vector2(-1000.0, -1000.0)
var confirmation_action := ""
var confirmation_slot := 0
var status_message := ""
var settings_panel: SettingsPanel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	get_viewport().size_changed.connect(queue_redraw)
	set_process_input(true)
	settings_panel = SettingsPanelScript.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.z_index = 100
	add_child(settings_panel)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if settings_panel != null and settings_panel.is_panel_open():
		return
	if event is InputEventMouseMotion:
		mouse_position = event.position
		queue_redraw()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var input_viewport := get_viewport()
		if input_viewport != null:
			input_viewport.set_input_as_handled()
		if event.pressed:
			_handle_click(event.position)
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if not confirmation_action.is_empty():
			var confirmation_viewport := get_viewport()
			if confirmation_viewport != null:
				confirmation_viewport.set_input_as_handled()
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_execute_confirmation()
			elif event.keycode == KEY_ESCAPE:
				_cancel_confirmation()
			return
		if event.keycode == KEY_ESCAPE:
			var escape_viewport := get_viewport()
			if escape_viewport != null:
				escape_viewport.set_input_as_handled()
			_go_back()


func _handle_click(click_position: Vector2) -> void:
	if not confirmation_action.is_empty():
		if _confirmation_yes_rect().has_point(click_position):
			_execute_confirmation()
		elif _confirmation_no_rect().has_point(click_position):
			_cancel_confirmation()
		return

	match current_screen:
		Screen.MAIN:
			_handle_main_click(click_position)
		Screen.SLOTS:
			_handle_slots_click(click_position)
	queue_redraw()


func _handle_main_click(click_position: Vector2) -> void:
	var buttons := _main_button_rects()
	if buttons["new_game"].has_point(click_position):
		slot_mode = SlotMode.NEW_GAME
		current_screen = Screen.SLOTS
		status_message = "Escolha um slot para iniciar."
		_play_ui_click()
	elif buttons["continue"].has_point(click_position) and SaveManager.has_any_save():
		slot_mode = SlotMode.CONTINUE
		current_screen = Screen.SLOTS
		status_message = "Escolha um save existente."
		_play_ui_click()
	elif buttons["settings"].has_point(click_position):
		settings_panel.open_panel()
		status_message = ""
		_play_ui_click()
	elif buttons["exit"].has_point(click_position):
		_play_ui_click()
		if OS.has_feature("web"):
			status_message = "Você pode fechar esta aba."
		else:
			get_tree().quit()


func _handle_slots_click(click_position: Vector2) -> void:
	if _back_button_rect().has_point(click_position):
		current_screen = Screen.MAIN
		status_message = ""
		_play_ui_click()
		return

	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var summary := SaveManager.get_slot_summary(slot)
		if bool(summary.get("exists", false)) and _slot_delete_rect(slot).has_point(click_position):
			_request_confirmation("delete", slot)
			return
		if not _slot_rect(slot).has_point(click_position):
			continue
		if slot_mode == SlotMode.NEW_GAME:
			if bool(summary.get("exists", false)):
				_request_confirmation("overwrite", slot)
			else:
				_start_new_game(slot)
		elif bool(summary.get("exists", false)) and bool(summary.get("valid", false)):
			_continue_game(slot)
		return


func _go_back() -> void:
	if current_screen == Screen.MAIN:
		return
	current_screen = Screen.MAIN
	status_message = ""
	_play_ui_click()
	queue_redraw()


func _request_confirmation(action: String, slot: int) -> void:
	confirmation_action = action
	confirmation_slot = slot
	_play_ui_click()
	queue_redraw()


func _cancel_confirmation() -> void:
	confirmation_action = ""
	confirmation_slot = 0
	_play_ui_click()
	queue_redraw()


func _execute_confirmation() -> void:
	var action := confirmation_action
	var slot := confirmation_slot
	confirmation_action = ""
	confirmation_slot = 0
	if action == "overwrite":
		_start_new_game(slot)
	elif action == "delete":
		if SaveManager.delete_slot(slot):
			status_message = "Slot %d apagado." % slot
		else:
			status_message = "Não foi possível apagar o slot %d." % slot
		_play_ui_click()
		queue_redraw()


func _start_new_game(slot: int) -> void:
	if not SaveManager.create_new_game(slot):
		status_message = "Não foi possível criar o save no slot %d." % slot
		queue_redraw()
		return
	_play_ui_click()
	get_tree().change_scene_to_file(SaveManager.EXPLORATION_SCENE)


func _continue_game(slot: int) -> void:
	var scene_path := SaveManager.load_slot(slot)
	if scene_path.is_empty():
		status_message = "Não foi possível carregar o slot %d." % slot
		queue_redraw()
		return
	_play_ui_click()
	get_tree().change_scene_to_file(scene_path)


func _play_ui_click() -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		get_tree().root.get_node("AudioManager").call("play_ui_click")


func _draw() -> void:
	_draw_background()
	if current_screen == Screen.MAIN:
		_draw_main_screen()
	else:
		_draw_slots_screen()
	_draw_status()
	_draw_version_watermark()
	if not confirmation_action.is_empty():
		_draw_confirmation()


func _draw_background() -> void:
	var tela := get_viewport_rect().size
	var imagem := FUNDO.get_size()
	imagem *= maxf(tela.x / imagem.x, tela.y / imagem.y)
	draw_texture_rect(FUNDO, Rect2((tela - imagem) * 0.5, imagem), false)
	# escurece a esquerda, onde fica o texto
	var escuro := Color(0.05, 0.03, 0.02, 0.9)
	var meio := tela.x * 0.62
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(meio, 0), Vector2(meio, tela.y), Vector2(0, tela.y)]),
		PackedColorArray([escuro, Color(escuro, 0.0), Color(escuro, 0.0), escuro])
	)


func _draw_main_screen() -> void:
	var x := _main_button_rects()["new_game"].position.x as float
	var alto := get_viewport_rect().size.y * 0.5 - 200.0
	MenuVisual.texto(self, Rect2(x, alto, 260, 76), "3M", 76, MenuVisual.OURO, HORIZONTAL_ALIGNMENT_LEFT)
	MenuVisual.texto(self, Rect2(x, alto + 80, 340, 24), "MONSTROS MASMORRAS", 20, MenuVisual.TEXTO, HORIZONTAL_ALIGNMENT_LEFT)
	MenuVisual.texto(self, Rect2(x, alto + 104, 340, 24), "E MANDINGAS", 20, MenuVisual.TEXTO, HORIZONTAL_ALIGNMENT_LEFT)
	draw_line(Vector2(x, alto + 137), Vector2(x + 48, alto + 137), MenuVisual.OURO, 2.0)
	MenuVisual.texto(self, Rect2(x, alto + 144, 340, 18), "Desenvolvido por MyLabs", 12, MenuVisual.APAGADO, HORIZONTAL_ALIGNMENT_LEFT)
	var buttons := _main_button_rects()
	_draw_button(buttons["new_game"], "NOVO JOGO")
	_draw_button(buttons["continue"], "CONTINUAR", SaveManager.has_any_save())
	_draw_button(buttons["settings"], "CONFIGURAÇÕES")
	_draw_button(buttons["exit"], "SAIR")


func _draw_slots_screen() -> void:
	var panel := _panel_rect()
	MenuVisual.painel(self, panel)
	var heading := "NOVO JOGO" if slot_mode == SlotMode.NEW_GAME else "CONTINUAR"
	MenuVisual.texto(self, Rect2(panel.position + Vector2(0, 18), Vector2(panel.size.x, 34)), heading, 24, MenuVisual.OURO)
	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		_draw_slot(slot, SaveManager.get_slot_summary(slot))
	_draw_button(_back_button_rect(), "VOLTAR")


func _draw_slot(slot: int, summary: Dictionary) -> void:
	var rect := _slot_rect(slot)
	var exists := bool(summary.get("exists", false))
	var valid := bool(summary.get("valid", false))
	var selectable := slot_mode == SlotMode.NEW_GAME or (exists and valid)
	var hovered := rect.has_point(mouse_position) and selectable
	MenuVisual.painel(self, rect, MenuVisual.REALCE if hovered else Color(MenuVisual.CAMPO, 1.0 if selectable else 0.5), MenuVisual.OURO if hovered else MenuVisual.BORDA)
	MenuVisual.texto(self, Rect2(rect.position, Vector2(72, rect.size.y)), str(slot), 30, MenuVisual.OURO if selectable else MenuVisual.APAGADO)
	draw_line(rect.position + Vector2(72, 14), rect.position + Vector2(72, rect.size.y - 14), MenuVisual.BORDA)
	var linha := Rect2(rect.position + Vector2(92, 14), Vector2(320, 24))
	if not exists:
		MenuVisual.texto(self, Rect2(linha.position.x, rect.position.y, 320, rect.size.y), "Vazio", 15, MenuVisual.APAGADO, HORIZONTAL_ALIGNMENT_LEFT)
		return
	MenuVisual.texto(self, linha, str(summary.get("local", "")), 16, MenuVisual.TEXTO if valid else MenuVisual.PERIGO, HORIZONTAL_ALIGNMENT_LEFT)
	linha.position.y += 25
	MenuVisual.texto(self, linha, str(summary.get("saved_at", "")), 12, MenuVisual.APAGADO, HORIZONTAL_ALIGNMENT_LEFT)
	_draw_button(_slot_delete_rect(slot), "APAGAR", true, true)


func _draw_status() -> void:
	if status_message.is_empty():
		return
	var tela := get_viewport_rect().size
	MenuVisual.texto(self, Rect2(0, tela.y - 30, tela.x, 20), status_message, 13)


func _draw_version_watermark() -> void:
	var tela := get_viewport_rect().size
	MenuVisual.texto(self, Rect2(tela.x - 118, tela.y - 26, 104, 16), str(ProjectSettings.get_setting("application/config/version", "V.0.0.0")), 11, MenuVisual.APAGADO, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_confirmation() -> void:
	draw_rect(get_viewport_rect(), Color(0.02, 0.012, 0.008, 0.75))
	var dialog := _confirmation_rect()
	MenuVisual.painel(self, dialog, Color(MenuVisual.PAINEL, 1.0), MenuVisual.PERIGO)
	var title := "SOBRESCREVER SLOT %d?" % confirmation_slot if confirmation_action == "overwrite" else "APAGAR SLOT %d?" % confirmation_slot
	var message := "O progresso existente será substituído." if confirmation_action == "overwrite" else "Este save será apagado permanentemente."
	MenuVisual.texto(self, Rect2(dialog.position + Vector2(0, 28), Vector2(dialog.size.x, 30)), title, 21)
	MenuVisual.texto(self, Rect2(dialog.position + Vector2(0, 70), Vector2(dialog.size.x, 24)), message, 14, MenuVisual.APAGADO)
	_draw_button(_confirmation_yes_rect(), "SIM  [ENTER]", true, true)
	_draw_button(_confirmation_no_rect(), "NÃO  [ESC]")


func _draw_button(rect: Rect2, label: String, enabled: bool = true, danger: bool = false) -> void:
	MenuVisual.botao(self, rect, label, rect.has_point(mouse_position), enabled, danger)


func _panel_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	var panel_size := Vector2(minf(680.0, viewport_size.x - 32.0), minf(438.0, viewport_size.y - 48.0))
	return Rect2((viewport_size - panel_size) * 0.5, panel_size)


func _main_button_rects() -> Dictionary:
	var y := get_viewport_rect().size.y * 0.5 - 20.0
	return {
		"new_game": Rect2(48, y, 240, 42),
		"continue": Rect2(48, y + 50, 240, 42),
		"settings": Rect2(48, y + 100, 240, 42),
		"exit": Rect2(48, y + 150, 240, 42),
	}


func _slot_rect(slot: int) -> Rect2:
	var panel := _panel_rect()
	return Rect2(panel.position + Vector2(48.0, 72.0 + float(slot - 1) * 94.0), Vector2(panel.size.x - 96.0, 76.0))


func _slot_delete_rect(slot: int) -> Rect2:
	var slot_rect := _slot_rect(slot)
	return Rect2(slot_rect.end - Vector2(108.0, 55.0), Vector2(92.0, 36.0))


func _back_button_rect() -> Rect2:
	var panel := _panel_rect()
	return Rect2(Vector2(panel.get_center().x - 120.0, panel.end.y - 54.0), Vector2(240.0, 40.0))


func _confirmation_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2((viewport_size - Vector2(470.0, 220.0)) * 0.5, Vector2(470.0, 220.0))


func _confirmation_yes_rect() -> Rect2:
	var dialog := _confirmation_rect()
	return Rect2(dialog.position + Vector2(38.0, 132.0), Vector2(184.0, 50.0))


func _confirmation_no_rect() -> Rect2:
	var dialog := _confirmation_rect()
	return Rect2(dialog.position + Vector2(248.0, 132.0), Vector2(184.0, 50.0))
