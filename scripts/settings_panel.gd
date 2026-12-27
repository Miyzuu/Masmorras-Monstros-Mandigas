class_name SettingsPanel
extends Control

signal closed

enum Category { SHORTCUTS, VIDEO, SOUND, INTERFACE, GAME }

const PANEL_SIZE := Vector2(700.0, 460.0)
const CATEGORIES := ["ATALHOS", "VÍDEO", "SOM", "INTERFACE", "JOGO"]
const RESOLUTIONS := ["768x512", "1152x768", "1536x1024", "1920x1080"]
const QUALIDADES := {"ultra": "Ultra", "alta": "Alta", "media": "Média", "baixa": "Baixa"}
const DICAS_QUALIDADE := {
	"ultra": "Tudo no máximo, com relevo real no chão, na pedra e na madeira. Pesa mais.",
	"alta": "Imagem completa. Para PCs com placa de vídeo dedicada.",
	"media": "Imagem um pouco menos nítida e sombras mais simples.",
	"baixa": "Para PCs fracos: imagem menos nítida, sem sombras, capim e poeira.",
}
const SHORTCUTS := [
	["WASD + SHIFT", "andar / correr"], ["WASD + CTRL", "esquivar"], ["BOTÃO ESQ.", "atacar"], ["BOTÃO DIR.", "mirar / defender"],
	["MOUSE / ALT", "câmera / cursor"], ["Q", "trocar arma"], ["E", "Lapada Seca"],
	["R", "recarregar"], ["F", "usar poção"], ["I / O", "inventário / atributos"], ["P", "Loja"], ["M", "mapa simplificado"],
	["ESPAÇO", "aparar / confirmar"], ["T", "pular tutorial"], ["ESC", "pausar / voltar"],
]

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
			elif _option_rect(4).has_point(point):
				var niveis := QUALIDADES.keys()
				draft["quality"] = niveis[(niveis.find(draft.get("quality", "alta")) + 1) % niveis.size()]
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.018, 0.012, 0.6))
	var panel := _panel_rect()
	MenuVisual.painel(self, panel, Color(MenuVisual.PAINEL, 1.0))
	MenuVisual.texto(self, Rect2(panel.position + Vector2(24, 18), Vector2(400, 34)), "CONFIGURAÇÕES", 22, MenuVisual.OURO, HORIZONTAL_ALIGNMENT_LEFT)
	for y: float in [62.0, 392.0]:
		draw_line(panel.position + Vector2(20, y), panel.position + Vector2(panel.size.x - 20, y), Color(MenuVisual.BORDA, 0.6))
	for index in range(CATEGORIES.size()):
		_draw_category(index)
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


func _draw_category(index: int) -> void:
	var rect := _category_rect(index)
	var atual := index == category
	if atual or rect.has_point(mouse_position):
		MenuVisual.painel(self, rect, MenuVisual.REALCE if atual else MenuVisual.CAMPO, MenuVisual.OURO if atual else MenuVisual.BORDA)
	if atual:
		MenuVisual.cheio(self, Rect2(rect.position + Vector2(7, 11), Vector2(3, rect.size.y - 22)), MenuVisual.OURO)
	MenuVisual.texto(self, rect.grow_individual(-18, 0, 0, 0), CATEGORIES[index], 13, MenuVisual.OURO if atual else MenuVisual.TEXTO, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_shortcuts() -> void:
	var origin := _content_rect().position + Vector2(10, 14)
	for index in range(SHORTCUTS.size()):
		var entry: Array = SHORTCUTS[index]
		var lugar := origin + Vector2(index / 8 * 242, index % 8 * 36)
		var tecla := Rect2(lugar, Vector2(92, 28))
		MenuVisual.painel(self, tecla, MenuVisual.CAMPO)
		MenuVisual.texto(self, tecla, entry[0], 10, MenuVisual.OURO)
		MenuVisual.texto(self, Rect2(lugar + Vector2(100, 0), Vector2(136, 28)), entry[1], 12, MenuVisual.TEXTO, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_video() -> void:
	var resolution := str(draft.get("resolution", RESOLUTIONS[0]))
	var fullscreen := bool(SaveManager.RESOLUTION_PRESETS[resolution]["fullscreen"])
	var quality := str(draft.get("quality", "alta"))
	_draw_option(0, "Resolução", resolution.replace("x", " × "))
	_draw_option(1, "Modo", "Tela cheia" if fullscreen else "Janela", false)
	_draw_option(2, "VSync", "Ligado" if bool(draft.get("vsync", true)) else "Desligado")
	_draw_option(3, "Câmera", "Isométrica" if draft.get("camera_mode") == "isometrica" else "Terceira pessoa")
	_draw_option(4, "Qualidade gráfica", QUALIDADES[quality])
	_draw_hint(DICAS_QUALIDADE[quality])


func _draw_sound() -> void:
	var labels := {"master": "Geral", "music": "Música", "effects": "Efeitos"}
	for setting_name in ["master", "music", "effects"]:
		var rect := _audio_slider_rect(setting_name)
		var value := float(draft.get(setting_name, 1.0))
		MenuVisual.texto(self, Rect2(rect.position + Vector2(-104, -8), Vector2(90, 32)), labels[setting_name], 14, MenuVisual.TEXTO, HORIZONTAL_ALIGNMENT_LEFT)
		MenuVisual.barra(self, rect.grow_individual(0, -4, 0, -4), value)
		MenuVisual.texto(self, Rect2(rect.end.x + 14, rect.position.y - 8, 52, 32), "%d%%" % roundi(value * 100.0), 13, MenuVisual.OURO, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_interface() -> void:
	var value := float(draft.get("interface_scale", SaveManager.DEFAULT_INTERFACE_SCALE))
	var slider := _interface_slider_rect()
	MenuVisual.texto(self, Rect2(slider.position + Vector2(0, -30), Vector2(slider.size.x, 20)), "Tamanho da HUD", 13, MenuVisual.TEXTO, HORIZONTAL_ALIGNMENT_LEFT)
	MenuVisual.texto(self, Rect2(slider.position + Vector2(0, -30), Vector2(slider.size.x, 20)), "%d%%" % roundi(value * 100.0), 13, MenuVisual.OURO, HORIZONTAL_ALIGNMENT_RIGHT)
	MenuVisual.barra(self, slider, inverse_lerp(SaveManager.INTERFACE_SCALE_MIN, SaveManager.INTERFACE_SCALE_MAX, value))
	_draw_option(1, "Botões I / O", "Visíveis" if bool(draft.get("interface_icons_visible", true)) else "Ocultos")
	_draw_hint("Arraste para diminuir a HUD (de 100% até 50%) e clique em APLICAR.")


func _draw_game() -> void:
	_draw_button(_option_rect(0), "REPETIR TUTORIAL")
	_draw_hint("O tutorial não pausa o jogo e pode ser pulado com T.")


func _draw_hint(text: String) -> void:
	var rect := _content_rect()
	MenuVisual.texto(self, Rect2(rect.position + Vector2(20, rect.size.y - 32), Vector2(rect.size.x - 40, 20)), text, 11, MenuVisual.APAGADO)


func _draw_video_confirmation() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.012, 0.008, 0.75))
	var dialog := Rect2((size - Vector2(480.0, 210.0)) * 0.5, Vector2(480.0, 210.0))
	MenuVisual.painel(self, dialog, Color(MenuVisual.PAINEL, 1.0), MenuVisual.OURO)
	MenuVisual.texto(self, Rect2(dialog.position + Vector2(0, 32), Vector2(dialog.size.x, 30)), "MANTER ESTA CONFIGURAÇÃO?", 20)
	MenuVisual.texto(self, Rect2(dialog.position + Vector2(0, 74), Vector2(dialog.size.x, 24)), "Volta à anterior em %d s" % ceili(confirmation_remaining), 14, MenuVisual.APAGADO)
	var buttons := _confirmation_buttons()
	_draw_button(buttons["revert"], "REVERTER  [ESC]")
	_draw_button(buttons["keep"], "MANTER  [ENTER]", true)


func _draw_button(rect: Rect2, label: String, destaque := false) -> void:
	MenuVisual.botao(self, rect, label, rect.has_point(mouse_position), true, false, destaque)


func _draw_option(index: int, nome: String, valor: String, ativo := true) -> void:
	var rect := _option_rect(index)
	MenuVisual.opcao(self, rect, nome, valor, rect.has_point(mouse_position), ativo)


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
	return Rect2(content.position + Vector2(20.0, 12.0 + float(index) * 51.0), Vector2(446.0, 42.0))


func _audio_slider_rect(setting_name: String) -> Rect2:
	var index := ["master", "music", "effects"].find(setting_name)
	var content := _content_rect()
	return Rect2(content.position + Vector2(132.0, 58.0 + float(index) * 70.0), Vector2(250.0, 16.0))


func _interface_slider_rect() -> Rect2:
	var option := _option_rect(0)
	return Rect2(option.position + Vector2(16.0, 28.0), Vector2(option.size.x - 32.0, 8.0))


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
