class_name PauseMenu
extends Control

const SettingsPanelScript = preload("res://scripts/settings_panel.gd")

signal dungeon_exit_requested
signal main_menu_requested
signal resumed(paused_duration_usec: int)

enum MenuScreen {
	MAIN,
	CONFIRM_MAIN_MENU,
}

const PANEL_SIZE := Vector2(360.0, 330.0)
const BUTTON_SIZE := Vector2(296.0, 44.0)

var dungeon_exit_available := false
var menu_open := false
var current_screen := MenuScreen.MAIN
var mouse_position := Vector2(-1000.0, -1000.0)
var can_open_callback := Callable()
var tree_was_paused := false
var paused_at_usec := 0
var settings_panel: SettingsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	position = Vector2.ZERO
	_sync_size()
	get_viewport().size_changed.connect(_sync_size)
	visible = false
	set_process_input(true)
	settings_panel = SettingsPanelScript.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.z_index = 100
	add_child(settings_panel)


func configure(new_dungeon_exit_available: bool, new_can_open_callback: Callable) -> void:
	dungeon_exit_available = new_dungeon_exit_available
	can_open_callback = new_can_open_callback
	queue_redraw()


func is_menu_open() -> bool:
	return menu_open


func open_menu() -> bool:
	if menu_open or not _can_open_menu():
		return false
	tree_was_paused = get_tree().paused
	paused_at_usec = Time.get_ticks_usec()
	current_screen = MenuScreen.MAIN
	menu_open = true
	visible = true
	get_tree().paused = true
	_play_ui_sound("hover")
	queue_redraw()
	return true


func close_menu() -> void:
	if not menu_open:
		return
	var paused_duration_usec := maxi(0, Time.get_ticks_usec() - paused_at_usec)
	menu_open = false
	current_screen = MenuScreen.MAIN
	visible = false
	get_tree().paused = tree_was_paused
	_play_ui_sound("click")
	resumed.emit(paused_duration_usec)


func _can_open_menu() -> bool:
	if not can_open_callback.is_valid():
		return true
	return bool(can_open_callback.call())


func _sync_size() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _input(event: InputEvent) -> void:
	if settings_panel != null and settings_panel.is_panel_open():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if not menu_open and not _can_open_menu():
			return
		var escape_viewport := get_viewport()
		if escape_viewport != null:
			escape_viewport.set_input_as_handled()
		if not menu_open:
			if not open_menu():
				return
		elif current_screen == MenuScreen.CONFIRM_MAIN_MENU:
			current_screen = MenuScreen.MAIN
			_play_ui_sound("click")
			queue_redraw()
		else:
			close_menu()
		return

	if not menu_open:
		return

	if event is InputEventMouseMotion:
		mouse_position = event.position
		queue_redraw()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var click_viewport := get_viewport()
		if click_viewport != null:
			click_viewport.set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_click(event.position)
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var confirms_main_menu: bool = (
			current_screen == MenuScreen.CONFIRM_MAIN_MENU
			and event.keycode == KEY_SPACE
		)
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or confirms_main_menu:
			var key_viewport := get_viewport()
			if key_viewport != null:
				key_viewport.set_input_as_handled()
			if current_screen == MenuScreen.CONFIRM_MAIN_MENU:
				_confirm_main_menu()
			else:
				close_menu()


func _handle_click(click_position: Vector2) -> void:
	if current_screen == MenuScreen.CONFIRM_MAIN_MENU:
		var confirmation_rects := _confirmation_button_rects()
		if confirmation_rects["yes"].has_point(click_position):
			_confirm_main_menu()
		elif confirmation_rects["no"].has_point(click_position):
			_cancel_main_menu_confirmation()
		return

	var button_rects := _main_button_rects()
	if button_rects["continue"].has_point(click_position):
		close_menu()
	elif button_rects["settings"].has_point(click_position):
		settings_panel.open_panel()
		_play_ui_sound("click")
		queue_redraw()
	elif dungeon_exit_available and button_rects["exit"].has_point(click_position):
		close_menu()
		dungeon_exit_requested.emit()
	elif button_rects["main_menu"].has_point(click_position):
		current_screen = MenuScreen.CONFIRM_MAIN_MENU
		_play_ui_sound("click")
		queue_redraw()


func _confirm_main_menu() -> void:
	if not menu_open:
		return
	menu_open = false
	current_screen = MenuScreen.MAIN
	visible = false
	get_tree().paused = tree_was_paused
	_play_ui_sound("click")
	main_menu_requested.emit()


func _cancel_main_menu_confirmation() -> void:
	current_screen = MenuScreen.MAIN
	_play_ui_sound("click")
	queue_redraw()


func _draw() -> void:
	if not menu_open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.018, 0.012, 0.6))
	var panel_rect := _panel_rect()
	MenuVisual.painel(self, panel_rect)
	if current_screen == MenuScreen.CONFIRM_MAIN_MENU:
		_draw_main_menu_confirmation(panel_rect)
	else:
		_draw_main_screen(panel_rect)


func _draw_main_screen(panel_rect: Rect2) -> void:
	MenuVisual.texto(self, Rect2(panel_rect.position + Vector2(0, 22), Vector2(panel_rect.size.x, 34)), "JOGO PAUSADO", 24, MenuVisual.OURO)
	draw_line(Vector2(size.x * 0.5 - 24, panel_rect.position.y + 64), Vector2(size.x * 0.5 + 24, panel_rect.position.y + 64), MenuVisual.OURO, 2.0)
	var button_rects := _main_button_rects()
	_draw_button(button_rects["continue"], "CONTINUAR")
	_draw_button(button_rects["settings"], "CONFIGURAÇÕES")
	if dungeon_exit_available:
		_draw_button(button_rects["exit"], "SAIR DA MASMORRA", true)
	_draw_button(button_rects["main_menu"], "SAIR PARA O MENU INICIAL", true)
	MenuVisual.texto(self, Rect2(panel_rect.position.x, panel_rect.end.y - 34, panel_rect.size.x, 18), "Esc ou Enter para continuar", 12, MenuVisual.APAGADO)


func _draw_main_menu_confirmation(panel_rect: Rect2) -> void:
	var linha := Rect2(panel_rect.position + Vector2(0, 50), Vector2(panel_rect.size.x, 30))
	MenuVisual.texto(self, linha, "VOLTAR AO MENU INICIAL?", 20)
	linha.position.y += 48
	MenuVisual.texto(self, linha, "O jogo volta do último ponto salvo.", 14, MenuVisual.APAGADO)
	linha.position.y += 24
	MenuVisual.texto(self, linha, "O que fez depois dele se perde.", 14, MenuVisual.APAGADO)
	var confirmation_rects := _confirmation_button_rects()
	_draw_button(confirmation_rects["yes"], "SIM  [ENTER]", true)
	_draw_button(confirmation_rects["no"], "NÃO  [ESC]")


func _draw_button(rect: Rect2, label: String, danger: bool = false) -> void:
	MenuVisual.botao(self, rect, label, rect.has_point(mouse_position), true, danger)


func _panel_rect() -> Rect2:
	return Rect2((size - PANEL_SIZE) * 0.5, PANEL_SIZE)


func _main_button_rects() -> Dictionary:
	var x := (size.x - BUTTON_SIZE.x) * 0.5
	var y := _panel_rect().position.y + (80.0 if dungeon_exit_available else 90.0)
	var passo := 52.0 if dungeon_exit_available else 60.0
	return {
		"continue": Rect2(Vector2(x, y), BUTTON_SIZE),
		"settings": Rect2(Vector2(x, y + passo), BUTTON_SIZE),
		"exit": Rect2(Vector2(x, y + passo * 2.0), BUTTON_SIZE) if dungeon_exit_available else Rect2(),
		"main_menu": Rect2(Vector2(x, y + passo * (3.0 if dungeon_exit_available else 2.0)), BUTTON_SIZE),
	}


func _confirmation_button_rects() -> Dictionary:
	var y := _panel_rect().position.y + 212.0
	return {
		"yes": Rect2(Vector2(size.x * 0.5 - 154.0, y), Vector2(148.0, 46.0)),
		"no": Rect2(Vector2(size.x * 0.5 + 6.0, y), Vector2(148.0, 46.0)),
	}


func _play_ui_sound(sound_name: String) -> void:
	if not is_inside_tree() or not get_tree().root.has_node("AudioManager"):
		return
	var audio_manager := get_tree().root.get_node("AudioManager")
	if sound_name == "hover":
		audio_manager.call("play_ui_hover")
	else:
		audio_manager.call("play_ui_click")
