class_name SettingsPanel
extends Control

signal closed

enum Category { SHORTCUTS, VIDEO, SOUND, INTERFACE, GAME }

const PANEL_SIZE := Vector2(700.0, 460.0)
const CATEGORIES := ["ATALHOS", "VÍDEO", "SOM", "INTERFACE", "JOGO"]
const RESOLUTIONS := ["768x512", "1152x768", "1536x1024", "1920x1080"]
const SHORTCUTS := [
	["WASD + SHIFT", "andar / correr"], ["MOUSE / ALT", "câmera / cursor"], ["Q", "trocar arma"], ["E", "Lapada Seca"],
	["R", "recarregar"], ["F", "usar poção"], ["I / O", "inventário / atributos"], ["P", "Loja"], ["M", "mapa simplificado"],
	["ESPAÇO", "aparar / confirmar"], ["T", "pular tutorial"], ["ESC", "pausar / voltar"],
]

const COLOR_OVERLAY := Color(0.015, 0.01, 0.008, 0.9)
const COLOR_PANEL := Color("281d14")
const COLOR_INNER := Color("352419")
const COLOR_BORDER := Color("705033")
const COLOR_BRIGHT := Color("b07d47")
const COLOR_TEXT := Color("f2dfbd")
const COLOR_DIM := Color("c2a880")
const COLOR_BUTTON := Color("74482c")
const COLOR_HOVER := Color("99613b")
const COLOR_ACCENT := Color("45d6b3")

var panel_open := false
var category := Category.SHORTCUTS
var mouse_position := Vector2(-1000.0, -1000.0)
var dragging_audio := ""
var dragging_interface_scale := false
var original: Dictionary = {}
var draft: Dictionary = {}
var confirming_video := false
var confirmation_remaining := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	visible = false
	_sync_size()
	get_viewport().size_changed.connect(_sync_size)
	set_process_input(true)


func is_panel_open() -> bool:
	return panel_open


func open_panel() -> bool:
	if panel_open:
		return false
	original = SaveManager.get_settings_snapshot()
	draft = original.duplicate(true)
	category = Category.SHORTCUTS
	confirming_video = false
	panel_open = true
	visible = true
	grab_focus()
	queue_redraw()
	return true


func close_panel() -> void:
	if not panel_open:
		return
	if confirming_video:
		_revert_video()
	panel_open = false
	visible = false
	dragging_audio = ""
	dragging_interface_scale = false
	closed.emit()


func _process(delta: float) -> void:
	if not confirming_video:
		return
	confirmation_remaining = maxf(0.0, confirmation_remaining - maxf(0.0, delta))
	if confirmation_remaining <= 0.0:
		_revert_video()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not panel_open:
		return
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
	if event is InputEventMouseMotion:
		mouse_position = event.position
		if not dragging_audio.is_empty() and not confirming_video:
			_set_audio_from_position(dragging_audio, event.position.x)
		elif dragging_interface_scale and not confirming_video:
			_set_interface_scale_from_position(event.position.x)
		queue_redraw()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_click(event.position)
			else:
				dragging_audio = ""
				dragging_interface_scale = false
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if confirming_video:
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_keep_video()
			elif event.keycode == KEY_ESCAPE:
				_revert_video()
		elif event.keycode == KEY_ESCAPE:
			close_panel()
		elif category == Category.INTERFACE and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			_adjust_interface_scale(-1 if event.keycode == KEY_LEFT else 1)
			queue_redraw()


func _handle_click(point: Vector2) -> void:
	if confirming_video:
		var confirmation := _confirmation_buttons()
		if confirmation["keep"].has_point(point):
			_keep_video()
		elif confirmation["revert"].has_point(point):
			_revert_video()
		return
	for index in range(CATEGORIES.size()):
		if _category_rect(index).has_point(point):
			category = index
			queue_redraw()
			return
	match category:
		Category.VIDEO:
			if _option_rect(0).has_point(point):
				var current_index := RESOLUTIONS.find(str(draft.get("resolution", RESOLUTIONS[0])))
				draft["resolution"] = RESOLUTIONS[(maxi(0, current_index) + 1) % RESOLUTIONS.size()]
			elif _option_rect(2).has_point(point):
				draft["vsync"] = not bool(draft.get("vsync", true))
			elif _option_rect(3).has_point(point):
				draft["camera_mode"] = "terceira" if draft.get("camera_mode") == "isometrica" else "isometrica"
		Category.SOUND:
			for setting_name in ["master", "music", "effects"]:
				if _audio_slider_rect(setting_name).grow(8.0).has_point(point):
					dragging_audio = setting_name
					_set_audio_from_position(setting_name, point.x)
		Category.INTERFACE:
			if _interface_slider_rect().grow(14.0).has_point(point):
				dragging_interface_scale = true
				_set_interface_scale_from_position(point.x)
			elif _option_rect(1).has_point(point):
				draft["interface_icons_visible"] = not bool(draft.get("interface_icons_visible", true))
		Category.GAME:
			if _option_rect(0).has_point(point):
				draft["tutorial_step"] = 0
				draft["tutorial_completed"] = false
	var actions := _action_buttons()
	if actions["apply"].has_point(point):
		_apply_draft()
	elif actions["cancel"].has_point(point):
		close_panel()
	elif actions["defaults"].has_point(point):
		draft = SaveManager.get_default_settings()
	queue_redraw()


func _apply_draft() -> void:
	var video_changed := (
		str(draft.get("resolution", "")) != str(original.get("resolution", ""))
		or bool(draft.get("fullscreen", false)) != bool(original.get("fullscreen", false))
	)
	SaveManager.apply_settings_snapshot(draft, not video_changed)
	if video_changed and not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		confirming_video = true
		confirmation_remaining = 10.0
		return
	original = SaveManager.get_settings_snapshot()
	close_panel()


func _keep_video() -> void:
	confirming_video = false
	SaveManager.save_settings()
	original = SaveManager.get_settings_snapshot()
	close_panel()


func _revert_video() -> void:
	confirming_video = false
	SaveManager.apply_settings_snapshot(original, false)
	draft = original.duplicate(true)
	queue_redraw()


func _set_audio_from_position(setting_name: String, position_x: float) -> void:
	var rect := _audio_slider_rect(setting_name)
	draft[setting_name] = clampf((position_x - rect.position.x) / rect.size.x, 0.0, 1.0)


func _set_interface_scale_from_position(position_x: float) -> void:
	var rect := _interface_slider_rect()
	var ratio := clampf((position_x - rect.position.x) / rect.size.x, 0.0, 1.0)
	draft["interface_scale"] = SaveManager.sanitize_interface_scale(lerpf(SaveManager.INTERFACE_SCALE_MIN, SaveManager.INTERFACE_SCALE_MAX, ratio))


func _adjust_interface_scale(direction: int) -> void:
	var current := float(draft.get("interface_scale", SaveManager.DEFAULT_INTERFACE_SCALE))
	draft["interface_scale"] = SaveManager.sanitize_interface_scale(current + float(direction) * SaveManager.INTERFACE_SCALE_STEP)


func _sync_size() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _draw() -> void:
	if not panel_open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_OVERLAY, true)
	var panel := _panel_rect()
	draw_rect(panel, COLOR_PANEL, true)
	draw_rect(panel, COLOR_BORDER, false, 3.0)
	draw_string(ThemeDB.fallback_font, panel.position + Vector2(0.0, 42.0), "CONFIGURAÇÕES", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 24, COLOR_TEXT)
	for index in range(CATEGORIES.size()):
		_draw_button(_category_rect(index), CATEGORIES[index], index == category)
	match category:
		Category.SHORTCUTS: _draw_shortcuts()
		Category.VIDEO: _draw_video()
		Category.SOUND: _draw_sound()
		Category.INTERFACE: _draw_interface()
		Category.GAME: _draw_game()
	var actions := _action_buttons()
	_draw_button(actions["defaults"], "RESTAURAR PADRÃO")
	_draw_button(actions["cancel"], "CANCELAR")
	_draw_button(actions["apply"], "APLICAR", true)
	if confirming_video:
		_draw_video_confirmation()


func _draw_shortcuts() -> void:
	var origin := _content_rect().position + Vector2(18.0, 34.0)
	for index in range(SHORTCUTS.size()):
		var column := index / 6
		var row := index % 6
		var entry: Array = SHORTCUTS[index]
		draw_string(ThemeDB.fallback_font, origin + Vector2(float(column) * 220.0, float(row) * 43.0), "%s — %s" % [entry[0], entry[1]], HORIZONTAL_ALIGNMENT_LEFT, 210.0, 12, COLOR_TEXT if row % 2 == 0 else COLOR_DIM)


func _draw_video() -> void:
	var resolution := str(draft.get("resolution", RESOLUTIONS[0]))
	var fullscreen := bool(SaveManager.RESOLUTION_PRESETS[resolution]["fullscreen"])
	_draw_button(_option_rect(0), "RESOLUÇÃO: %s" % resolution)
	_draw_button(_option_rect(1), "MODO: %s" % ("TELA CHEIA" if fullscreen else "JANELA"), false, false)
	_draw_button(_option_rect(2), "VSYNC: %s" % ("LIGADO" if bool(draft.get("vsync", true)) else "DESLIGADO"))
	_draw_button(_option_rect(3), "CÂMERA: %s" % ("ISOMÉTRICA" if draft.get("camera_mode") == "isometrica" else "TERCEIRA PESSOA"))
	_draw_hint("Mudanças de resolução pedem confirmação em 10 s.")


func _draw_sound() -> void:
	var labels := {"master": "GERAL", "music": "MÚSICA", "effects": "EFEITOS"}
	for setting_name in ["master", "music", "effects"]:
		var rect := _audio_slider_rect(setting_name)
		var value := float(draft.get(setting_name, 1.0))
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(-100.0, 9.0), labels[setting_name], HORIZONTAL_ALIGNMENT_LEFT, 90.0, 13, COLOR_TEXT)
		draw_rect(rect, COLOR_INNER, true)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * value, rect.size.y)), COLOR_ACCENT, true)
		draw_rect(rect, COLOR_BORDER, false, 2.0)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(rect.size.x + 12.0, 9.0), "%d%%" % roundi(value * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 50.0, 12, COLOR_DIM)


func _draw_interface() -> void:
	var value := float(draft.get("interface_scale", SaveManager.DEFAULT_INTERFACE_SCALE))
	var slider := _interface_slider_rect()
	var ratio := inverse_lerp(SaveManager.INTERFACE_SCALE_MIN, SaveManager.INTERFACE_SCALE_MAX, value)
	draw_string(ThemeDB.fallback_font, slider.position + Vector2(0.0, -12.0), "ESCALA DA HUD: %d%%" % roundi(value * 100.0), HORIZONTAL_ALIGNMENT_CENTER, slider.size.x, 12, COLOR_TEXT)
	draw_rect(slider, COLOR_INNER, true)
	draw_rect(Rect2(slider.position, Vector2(slider.size.x * ratio, slider.size.y)), COLOR_ACCENT, true)
	draw_rect(slider, COLOR_BRIGHT if slider.grow(14.0).has_point(mouse_position) or has_focus() else COLOR_BORDER, false, 2.0)
	draw_circle(Vector2(slider.position.x + slider.size.x * ratio, slider.get_center().y), 7.0, COLOR_BRIGHT)
	_draw_button(_option_rect(1), "ÍCONES I / O: %s" % ("VISÍVEIS" if bool(draft.get("interface_icons_visible", true)) else "OCULTOS"))
	_draw_hint("Use o mouse ou ← →. Faixa de 50% a 100%, em passos de 5%.")


func _draw_game() -> void:
	_draw_button(_option_rect(0), "REPETIR TUTORIAL")
	_draw_hint("O tutorial é contextual, não pausa o jogo e pode ser pulado com T.")


func _draw_hint(text: String) -> void:
	var rect := _content_rect()
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(18.0, rect.size.y - 24.0), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 36.0, 11, COLOR_DIM)


func _draw_video_confirmation() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_OVERLAY, true)
	var dialog := Rect2((size - Vector2(480.0, 210.0)) * 0.5, Vector2(480.0, 210.0))
	draw_rect(dialog, COLOR_PANEL, true)
	draw_rect(dialog, COLOR_BRIGHT, false, 3.0)
	draw_string(ThemeDB.fallback_font, dialog.position + Vector2(0.0, 54.0), "MANTER ESTA CONFIGURAÇÃO?", HORIZONTAL_ALIGNMENT_CENTER, dialog.size.x, 20, COLOR_TEXT)
	draw_string(ThemeDB.fallback_font, dialog.position + Vector2(0.0, 91.0), "Revertendo em %d s" % ceili(confirmation_remaining), HORIZONTAL_ALIGNMENT_CENTER, dialog.size.x, 14, COLOR_DIM)
	var buttons := _confirmation_buttons()
	_draw_button(buttons["revert"], "REVERTER  [ESC]")
	_draw_button(buttons["keep"], "MANTER  [ENTER]", true)


func _draw_button(rect: Rect2, label: String, selected: bool = false, enabled: bool = true) -> void:
	var hovered := enabled and rect.has_point(mouse_position)
	var fill := COLOR_INNER if not enabled else (COLOR_HOVER if hovered else COLOR_BUTTON)
	if selected and enabled:
		fill = COLOR_BRIGHT
	draw_rect(rect, fill, true)
	draw_rect(rect, COLOR_BRIGHT if selected or hovered else COLOR_BORDER, false, 2.0)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0.0, rect.size.y * 0.5 + 5.0), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, COLOR_TEXT if enabled else COLOR_DIM)


func _panel_rect() -> Rect2:
	return Rect2((size - PANEL_SIZE) * 0.5, PANEL_SIZE)


func _content_rect() -> Rect2:
	var panel := _panel_rect()
	return Rect2(panel.position + Vector2(188.0, 72.0), Vector2(486.0, 310.0))


func _category_rect(index: int) -> Rect2:
	var panel := _panel_rect()
	return Rect2(panel.position + Vector2(20.0, 82.0 + float(index) * 50.0), Vector2(148.0, 40.0))


func _option_rect(index: int) -> Rect2:
	var content := _content_rect()
	return Rect2(content.position + Vector2(42.0, 38.0 + float(index) * 60.0), Vector2(400.0, 46.0))


func _audio_slider_rect(setting_name: String) -> Rect2:
	var index := ["master", "music", "effects"].find(setting_name)
	var content := _content_rect()
	return Rect2(content.position + Vector2(132.0, 58.0 + float(index) * 70.0), Vector2(250.0, 16.0))


func _interface_slider_rect() -> Rect2:
	var option := _option_rect(0)
	return Rect2(option.position + Vector2(24.0, 28.0), Vector2(option.size.x - 48.0, 10.0))


func _action_buttons() -> Dictionary:
	var panel := _panel_rect()
	return {
		"defaults": Rect2(panel.position + Vector2(20.0, 400.0), Vector2(190.0, 40.0)),
		"cancel": Rect2(panel.position + Vector2(374.0, 400.0), Vector2(140.0, 40.0)),
		"apply": Rect2(panel.position + Vector2(526.0, 400.0), Vector2(148.0, 40.0)),
	}


func _confirmation_buttons() -> Dictionary:
	var dialog := Rect2((size - Vector2(480.0, 210.0)) * 0.5, Vector2(480.0, 210.0))
	return {
		"revert": Rect2(dialog.position + Vector2(28.0, 132.0), Vector2(202.0, 46.0)),
		"keep": Rect2(dialog.position + Vector2(250.0, 132.0), Vector2(202.0, 46.0)),
	}
