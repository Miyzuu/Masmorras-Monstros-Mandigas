class_name InventoryUI
extends Control

signal inventory_changed(message: String)
signal progression_changed(message: String)
signal health_potion_requested
signal resumed(paused_duration_usec: int)

const ItemVisualsScript = preload("res://scripts/item_visuals.gd")

const PANEL_SIZE := Vector2(620.0, 460.0)
const EQUIPMENT_SLOT_SIZE := Vector2(52.0, 52.0)
const INVENTORY_SLOT_SIZE := Vector2(52.0, 52.0)
const INVENTORY_COLUMNS := 4
const INVENTORY_ROWS := 3
const SLOT_GAP := 8.0
const TOAST_DURATION := 2.5
const DESIGN_CANVAS_SIZE := Vector2(768.0, 512.0)
const TOAST_BASE_RECT := Rect2(632.0, 64.0, 120.0, 22.0)
const TOAST_STACK_STEP := 26.0
const TOAST_ICON_RECT := Rect2(3.0, 3.0, 16.0, 16.0)
const TOAST_TEXT_RECT := Rect2(22.0, 3.0, 95.0, 16.0)
const TOAST_FONT_SIZE := 6
const QUICK_ICON_SIZE := 32.0
const QUICK_ICON_TOP := 16.0
const ATTRIBUTES_PANEL_SIZE := Vector2(480.0, 320.0)
const ATTRIBUTE_ROW_HEIGHT := 42.0
const ATTRIBUTE_NAMES := {
	"vigor": "VIGOR",
	"pontaria": "PONTARIA",
	"forca": "FORÇA",
	"velocidade": "VELOCIDADE",
	"movimento": "MOVIMENTO",
}
const ATTRIBUTE_EFFECTS := {
	"vigor": "+10 VIDA",
	"pontaria": "+5 RIFLE · +5% CRÍT.",
	"forca": "+5 PEIXEIRA",
	"velocidade": "-0,05 s PEIXEIRA (MASMORRA)",
	"movimento": "+5 px/s",
}

const COLOR_OVERLAY := Color(0.015, 0.01, 0.008, 0.82)
const COLOR_PANEL := Color("281d14")
const COLOR_PANEL_INNER := Color("352419")
const COLOR_SLOT := Color("201710")
const COLOR_SLOT_HOVER := Color("5b3a26")
const COLOR_BUTTON := Color("74482c")
const COLOR_BORDER := Color("705033")
const COLOR_BORDER_BRIGHT := Color("b07d47")
const COLOR_TEXT := Color("f2dfbd")
const COLOR_TEXT_DIM := Color("c2a880")
const COLOR_MAGIC := Color("44d6b3")
const COLOR_HEALTH := Color("d44838")
const COLOR_GOLD := Color("e6ad37")

const SLOT_LABELS := {
	"head": "CABEÇA",
	"chest": "BUSTO",
	"legs": "PERNAS",
	"feet": "PÉS",
}

var inventory_open := false
var mouse_position := Vector2(-1000.0, -1000.0)
var can_open_callback := Callable()
var level_rect_callback := Callable()
var delegate_health_potion_use := false
var attributes_allowed := true
var attributes_open := false
var attributes_return_to_inventory := false
var selected_attribute_index := 0
var pending_attribute := ""
var confirmation_accept_selected := false
var attributes_feedback := ""
var tree_was_paused := false
var paused_at_usec := 0
var toasts: Array[Dictionary] = []
var quick_inventory_button: Button
var quick_attributes_button: Button
var interface_scale := 1.0
var interface_icons_visible := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_ALL
	position = Vector2.ZERO
	_sync_size()
	get_viewport().size_changed.connect(_sync_size)
	GameState.inventory_changed.connect(_on_state_changed)
	GameState.equipment_changed.connect(_on_state_changed)
	add_to_group("interface_scalable")
	_setup_quick_access_buttons()
	apply_interface_settings(SaveManager.interface_scale, SaveManager.interface_icons_visible)
	set_process(true)
	set_process_input(true)
	queue_redraw()


func configure(
	new_can_open_callback: Callable,
	new_delegate_health_potion_use: bool = false,
	new_attributes_allowed: bool = true,
	new_level_rect_callback: Callable = Callable()
) -> void:
	can_open_callback = new_can_open_callback
	delegate_health_potion_use = new_delegate_health_potion_use
	attributes_allowed = new_attributes_allowed
	level_rect_callback = new_level_rect_callback
	_update_quick_access_buttons()


func apply_interface_settings(new_scale: float, icons_visible: bool) -> void:
	interface_scale = SaveManager.sanitize_interface_scale(new_scale)
	interface_icons_visible = icons_visible
	_layout_quick_access_buttons()
	_update_quick_access_buttons()


func _setup_quick_access_buttons() -> void:
	quick_inventory_button = _create_quick_button("I", "Inventário [I]")
	quick_attributes_button = _create_quick_button("O", "Atributos [O]")
	quick_inventory_button.pressed.connect(open_inventory)
	quick_attributes_button.pressed.connect(open_attributes)
	add_child(quick_inventory_button)
	add_child(quick_attributes_button)


func _create_quick_button(label: String, tooltip: String) -> Button:
	var button := Button.new()
	button.text = label
	button.tooltip_text = tooltip
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_PANEL
	normal.border_color = COLOR_BORDER
	normal.set_border_width_all(2)
	var hover := normal.duplicate()
	hover.bg_color = COLOR_SLOT_HOVER
	hover.border_color = COLOR_BORDER_BRIGHT
	var pressed := hover.duplicate()
	pressed.bg_color = COLOR_BUTTON
	var disabled := normal.duplicate()
	disabled.bg_color = COLOR_SLOT
	disabled.border_color = COLOR_PANEL_INNER
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_disabled_color", COLOR_TEXT_DIM.darkened(0.35))
	return button


func _layout_quick_access_buttons() -> void:
	if quick_inventory_button == null or quick_attributes_button == null:
		return
	var right := size.x - 16.0
	quick_attributes_button.position = Vector2(right - QUICK_ICON_SIZE, QUICK_ICON_TOP)
	quick_inventory_button.position = Vector2(right - QUICK_ICON_SIZE * 2.0 - 8.0, QUICK_ICON_TOP)
	quick_inventory_button.scale = Vector2.ONE
	quick_attributes_button.scale = Vector2.ONE
	quick_inventory_button.size = Vector2.ONE * QUICK_ICON_SIZE
	quick_attributes_button.size = Vector2.ONE * QUICK_ICON_SIZE


func _update_quick_access_buttons() -> void:
	if quick_inventory_button == null or quick_attributes_button == null:
		return
	var can_open := _can_open_inventory()
	var show_buttons := interface_icons_visible and not inventory_open
	quick_inventory_button.visible = show_buttons
	quick_attributes_button.visible = show_buttons
	quick_inventory_button.disabled = not can_open
	quick_attributes_button.disabled = not can_open or not attributes_allowed


func is_inventory_open() -> bool:
	return inventory_open


func open_inventory() -> bool:
	if inventory_open or not _can_open_inventory():
		return false
	tree_was_paused = get_tree().paused
	paused_at_usec = Time.get_ticks_usec()
	inventory_open = true
	attributes_open = false
	attributes_return_to_inventory = false
	pending_attribute = ""
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	_play_ui_sound("hover")
	queue_redraw()
	return true


func close_inventory() -> void:
	if not inventory_open:
		return
	var paused_duration_usec := maxi(0, Time.get_ticks_usec() - paused_at_usec)
	inventory_open = false
	attributes_open = false
	attributes_return_to_inventory = false
	pending_attribute = ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().paused = tree_was_paused
	_play_ui_sound("click")
	queue_redraw()
	resumed.emit(paused_duration_usec)


func open_attributes(from_inventory: bool = false) -> bool:
	if not attributes_allowed:
		return false
	if inventory_open:
		if attributes_open:
			return false
		attributes_return_to_inventory = from_inventory
	else:
		if not _can_open_inventory():
			return false
		tree_was_paused = get_tree().paused
		paused_at_usec = Time.get_ticks_usec()
		inventory_open = true
		attributes_return_to_inventory = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		get_tree().paused = true
	attributes_open = true
	selected_attribute_index = 0
	pending_attribute = ""
	attributes_feedback = ""
	_play_ui_sound("hover")
	queue_redraw()
	return true


func _close_attributes() -> void:
	if not attributes_open:
		return
	if not pending_attribute.is_empty():
		pending_attribute = ""
		confirmation_accept_selected = false
		queue_redraw()
		return
	if attributes_return_to_inventory:
		attributes_open = false
		attributes_return_to_inventory = false
		_play_ui_sound("click")
		queue_redraw()
		return
	close_inventory()


func show_reward_notification(message: String, item_id: String) -> void:
	if message.is_empty() or item_id.is_empty():
		return
	toasts.append({
		"message": message,
		"item_id": item_id,
		"elapsed": 0.0,
		"duration": TOAST_DURATION,
		"reward": true,
	})
	while toasts.size() > 4:
		toasts.remove_at(0)
	queue_redraw()


func _can_open_inventory() -> bool:
	if not can_open_callback.is_valid():
		return true
	return bool(can_open_callback.call())


func _sync_size() -> void:
	size = get_viewport_rect().size
	_layout_quick_access_buttons()
	queue_redraw()


func _on_state_changed() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	_update_quick_access_buttons()
	var changed := false
	for index in range(toasts.size() - 1, -1, -1):
		var toast := toasts[index]
		toast["elapsed"] = float(toast.get("elapsed", 0.0)) + maxf(0.0, delta)
		if float(toast["elapsed"]) >= float(toast.get("duration", TOAST_DURATION)):
			toasts.remove_at(index)
		else:
			toasts[index] = toast
		changed = true
	if changed:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_O:
			if attributes_open:
				_close_attributes()
			elif inventory_open:
				open_attributes(true)
			else:
				open_attributes(false)
			_mark_input_handled()
			return
		if event.keycode == KEY_I:
			if attributes_open:
				_mark_input_handled()
				return
			if inventory_open:
				close_inventory()
			else:
				open_inventory()
			_mark_input_handled()
			return
		if inventory_open and event.keycode == KEY_ESCAPE:
			if attributes_open:
				_close_attributes()
			else:
				close_inventory()
			_mark_input_handled()
			return
		if event.keycode == KEY_F and not attributes_open and (inventory_open or _can_open_inventory()):
			_use_health_potion()
			_mark_input_handled()
			return
		if attributes_open:
			_handle_attributes_key(event)
			_mark_input_handled()
			return

	if not inventory_open:
		if event is InputEventMouseMotion:
			mouse_position = event.position
			queue_redraw()
			return
		if (
			event is InputEventMouseButton
			and event.button_index == MOUSE_BUTTON_LEFT
			and event.pressed
			and _level_rect().has_point(event.position)
		):
			open_attributes(false)
			_mark_input_handled()
		return

	if event is InputEventMouseMotion:
		mouse_position = event.position
		if attributes_open and pending_attribute.is_empty():
			var hovered_attribute := _attribute_at(event.position)
			if hovered_attribute >= 0:
				selected_attribute_index = hovered_attribute
		queue_redraw()
		_mark_input_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			mouse_position = event.position
			if attributes_open:
				_handle_attributes_click(event.position)
			else:
				_handle_click(event.position)
		_mark_input_handled()
		return
	_mark_input_handled()


func _handle_attributes_key(event: InputEventKey) -> void:
	if not pending_attribute.is_empty():
		if event.keycode == KEY_TAB or event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
			confirmation_accept_selected = not confirmation_accept_selected
			_play_ui_sound("hover")
			queue_redraw()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			if confirmation_accept_selected:
				_confirm_attribute_point()
			else:
				pending_attribute = ""
				queue_redraw()
		return
	if event.keycode == KEY_UP:
		selected_attribute_index = posmod(selected_attribute_index - 1, GameState.ATTRIBUTES.size())
	elif event.keycode == KEY_DOWN or event.keycode == KEY_TAB:
		selected_attribute_index = posmod(selected_attribute_index + 1, GameState.ATTRIBUTES.size())
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
		_begin_attribute_confirmation(str(GameState.ATTRIBUTES[selected_attribute_index]))
	else:
		return
	_play_ui_sound("hover")
	queue_redraw()


func _mark_input_handled() -> void:
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func _handle_click(click_position: Vector2) -> void:
	for index in range(GameState.INVENTORY_CAPACITY):
		if _inventory_slot_rect(index).has_point(click_position):
			_activate_inventory_slot(index)
			return
	for slot in GameState.ARMOR_SLOTS:
		if _equipment_slot_rect(str(slot)).has_point(click_position):
			_unequip_slot(str(slot))
			return


func _handle_attributes_click(click_position: Vector2) -> void:
	if not pending_attribute.is_empty():
		var buttons := _attribute_confirmation_rects()
		if buttons["confirm"].has_point(click_position):
			_confirm_attribute_point()
		elif buttons["cancel"].has_point(click_position):
			pending_attribute = ""
			confirmation_accept_selected = false
			queue_redraw()
		return
	var attribute_index := _attribute_at(click_position)
	if attribute_index >= 0 and _attribute_plus_rect(attribute_index).has_point(click_position):
		selected_attribute_index = attribute_index
		_begin_attribute_confirmation(str(GameState.ATTRIBUTES[attribute_index]))


func _begin_attribute_confirmation(attribute_id: String) -> void:
	if GameState.attribute_points_available <= 0 or not GameState.ATTRIBUTES.has(attribute_id):
		attributes_feedback = "SEM PONTOS DISPONÍVEIS"
		queue_redraw()
		return
	pending_attribute = attribute_id
	confirmation_accept_selected = false
	queue_redraw()


func _confirm_attribute_point() -> void:
	var result := GameState.apply_attribute_point(pending_attribute)
	if bool(result.get("success", false)):
		attributes_feedback = "%s AUMENTOU" % str(ATTRIBUTE_NAMES.get(pending_attribute, pending_attribute))
		progression_changed.emit(attributes_feedback)
	else:
		attributes_feedback = "NÃO FOI POSSÍVEL APLICAR"
	pending_attribute = ""
	confirmation_accept_selected = false
	queue_redraw()


func _activate_inventory_slot(index: int) -> void:
	var entry := GameState.get_inventory_entry(index)
	if entry.is_empty():
		return
	var item_id := str(entry.get("item_id", ""))
	match GameState.get_item_kind(item_id):
		"consumable":
			_use_health_potion()
		"armor":
			var result := GameState.equip_inventory_item(index)
			if bool(result.get("success", false)):
				var message := "Equipado: %s" % GameState.get_item_name(item_id)
				inventory_changed.emit(message)
				_play_armor_equip_sound()


func _unequip_slot(slot: String) -> void:
	var item_id := GameState.get_equipped_item(slot)
	if item_id.is_empty():
		return
	var result := GameState.unequip_armor(slot)
	if bool(result.get("success", false)):
		var message := "Guardado: %s" % GameState.get_item_name(item_id)
		inventory_changed.emit(message)


func _use_health_potion() -> void:
	if delegate_health_potion_use:
		health_potion_requested.emit()
		return
	var result := GameState.use_health_potion()
	if bool(result.get("success", false)):
		var healed := int(result.get("healed", 0))
		var message := "Poção usada: +%d Vida" % healed
		inventory_changed.emit(message)
		_play_health_potion_sound()


func _draw() -> void:
	if inventory_open:
		if attributes_open:
			_draw_attributes()
		else:
			_draw_inventory()
	elif attributes_allowed and _level_rect().has_point(mouse_position):
		_draw_level_tooltip()
	_draw_toasts()


func _draw_attributes() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_OVERLAY, true)
	var panel := _attributes_panel_rect()
	draw_rect(panel, COLOR_PANEL, true)
	draw_rect(panel, COLOR_BORDER_BRIGHT, false, 3.0)
	var font := ThemeDB.fallback_font
	draw_string(font, panel.position + Vector2(0.0, 38.0), "ATRIBUTOS", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 24, COLOR_TEXT)
	draw_string(font, panel.position + Vector2(20.0, 62.0), "PONTOS DISPONÍVEIS: %d" % GameState.attribute_points_available, HORIZONTAL_ALIGNMENT_LEFT, 440.0, 13, COLOR_GOLD)
	for index in range(GameState.ATTRIBUTES.size()):
		var attribute_id := str(GameState.ATTRIBUTES[index])
		var row := _attribute_row_rect(index)
		var selected := index == selected_attribute_index
		draw_rect(row, COLOR_SLOT_HOVER if selected else COLOR_PANEL_INNER, true)
		draw_rect(row, COLOR_BORDER_BRIGHT if selected else COLOR_BORDER, false, 1.0)
		var breakdown := GameState.get_attribute_breakdown(attribute_id)
		var value_text := "%d = %d + %d + %d" % [
			GameState.get_attribute_value(attribute_id),
			breakdown["base"],
			breakdown["points"],
			breakdown["equipment"],
		]
		draw_string(font, row.position + Vector2(10.0, 17.0), str(ATTRIBUTE_NAMES[attribute_id]), HORIZONTAL_ALIGNMENT_LEFT, 116.0, 12, COLOR_TEXT)
		draw_string(font, row.position + Vector2(124.0, 17.0), value_text, HORIZONTAL_ALIGNMENT_LEFT, 140.0, 11, COLOR_TEXT_DIM)
		draw_string(font, row.position + Vector2(264.0, 17.0), str(ATTRIBUTE_EFFECTS[attribute_id]), HORIZONTAL_ALIGNMENT_LEFT, 132.0, 9, COLOR_MAGIC)
		var plus_rect := _attribute_plus_rect(index)
		draw_rect(plus_rect, COLOR_BUTTON if GameState.attribute_points_available > 0 else COLOR_SLOT, true)
		draw_rect(plus_rect, COLOR_BORDER_BRIGHT if selected else COLOR_BORDER, false, 2.0)
		draw_string(font, plus_rect.position + Vector2(0.0, 22.0), "+", HORIZONTAL_ALIGNMENT_CENTER, plus_rect.size.x, 17, COLOR_TEXT_DIM if GameState.attribute_points_available <= 0 else COLOR_TEXT)
	draw_string(font, panel.position + Vector2(18.0, 302.0), attributes_feedback, HORIZONTAL_ALIGNMENT_LEFT, 260.0, 11, COLOR_MAGIC)
	draw_string(font, panel.position + Vector2(278.0, 302.0), "O / ESC — VOLTAR", HORIZONTAL_ALIGNMENT_RIGHT, 184.0, 11, COLOR_TEXT_DIM)
	if not pending_attribute.is_empty():
		_draw_attribute_confirmation(panel)


func _draw_attribute_confirmation(panel: Rect2) -> void:
	var overlay := Rect2(panel.position + Vector2(28.0, 84.0), Vector2(424.0, 166.0))
	draw_rect(overlay, COLOR_PANEL, true)
	draw_rect(overlay, COLOR_BORDER_BRIGHT, false, 3.0)
	var font := ThemeDB.fallback_font
	draw_string(font, overlay.position + Vector2(12.0, 48.0), "APLICAR 1 PONTO EM %s?" % str(ATTRIBUTE_NAMES.get(pending_attribute, pending_attribute)), HORIZONTAL_ALIGNMENT_CENTER, overlay.size.x - 24.0, 15, COLOR_TEXT)
	var buttons := _attribute_confirmation_rects()
	_draw_confirmation_button(buttons["confirm"], "CONFIRMAR", confirmation_accept_selected)
	_draw_confirmation_button(buttons["cancel"], "CANCELAR", not confirmation_accept_selected)


func _draw_confirmation_button(rect: Rect2, text: String, selected: bool) -> void:
	draw_rect(rect, COLOR_SLOT_HOVER if selected else COLOR_BUTTON, true)
	draw_rect(rect, COLOR_BORDER_BRIGHT if selected else COLOR_BORDER, false, 2.0)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0.0, 27.0), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, COLOR_TEXT)


func _draw_level_tooltip() -> void:
	var level_rect := _level_rect()
	var tooltip := Rect2(level_rect.position + Vector2(level_rect.size.x + 6.0, 6.0), Vector2(190.0, 30.0))
	draw_rect(tooltip, COLOR_PANEL, true)
	draw_rect(tooltip, COLOR_BORDER_BRIGHT, false, 2.0)
	draw_string(ThemeDB.fallback_font, tooltip.position + Vector2(8.0, 20.0), "ATRIBUTOS [O] · PONTOS %d" % GameState.attribute_points_available, HORIZONTAL_ALIGNMENT_LEFT, 174.0, 11, COLOR_TEXT)


func _draw_inventory() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_OVERLAY, true)
	var panel_rect := _panel_rect()
	draw_rect(panel_rect, COLOR_PANEL, true)
	draw_rect(panel_rect, COLOR_BORDER, false, 3.0)
	draw_rect(Rect2(panel_rect.position + Vector2(12.0, 62.0), panel_rect.size - Vector2(24.0, 88.0)), COLOR_PANEL_INNER, true)
	draw_rect(Rect2(panel_rect.position + Vector2(12.0, 62.0), panel_rect.size - Vector2(24.0, 88.0)), COLOR_BORDER, false, 1.0)

	var font := ThemeDB.fallback_font
	draw_string(
		font,
		Vector2(panel_rect.position.x, panel_rect.position.y + 42.0),
		"INVENTÁRIO",
		HORIZONTAL_ALIGNMENT_CENTER,
		panel_rect.size.x,
		26,
		COLOR_TEXT
	)
	_draw_character_silhouette(panel_rect)
	_draw_equipment_slots()
	_draw_stats(panel_rect)
	_draw_inventory_grid(panel_rect)
	draw_string(
		font,
		Vector2(panel_rect.position.x, panel_rect.end.y - 12.0),
		"I ou Esc — fechar   •   F — usar poção   •   Clique — equipar/usar",
		HORIZONTAL_ALIGNMENT_CENTER,
		panel_rect.size.x,
		12,
		COLOR_TEXT_DIM
	)


func _draw_character_silhouette(panel_rect: Rect2) -> void:
	var center := panel_rect.position + Vector2(185.0, 210.0)
	var silhouette := Color("17120d")
	draw_circle(center + Vector2(0.0, -88.0), 18.0, silhouette)
	draw_rect(Rect2(center + Vector2(-20.0, -66.0), Vector2(40.0, 92.0)), silhouette, true)
	draw_line(center + Vector2(-16.0, -50.0), center + Vector2(-46.0, 26.0), silhouette, 14.0)
	draw_line(center + Vector2(16.0, -50.0), center + Vector2(46.0, 26.0), silhouette, 14.0)
	draw_line(center + Vector2(-10.0, 18.0), center + Vector2(-22.0, 104.0), silhouette, 16.0)
	draw_line(center + Vector2(10.0, 18.0), center + Vector2(22.0, 104.0), silhouette, 16.0)


func _draw_equipment_slots() -> void:
	var font := ThemeDB.fallback_font
	for slot in GameState.ARMOR_SLOTS:
		var slot_name := str(slot)
		var rect := _equipment_slot_rect(slot_name)
		var hovered := rect.has_point(mouse_position)
		draw_rect(rect, COLOR_SLOT_HOVER if hovered else COLOR_SLOT, true)
		draw_rect(rect, COLOR_BORDER_BRIGHT if hovered else COLOR_BORDER, false, 2.0)
		var item_id := GameState.get_equipped_item(slot_name)
		if not item_id.is_empty():
			ItemVisualsScript.draw_item(self, rect.grow(-7.0), item_id)
		draw_string(
			font,
			Vector2(rect.end.x + 8.0, rect.position.y + 31.0),
			str(SLOT_LABELS.get(slot_name, slot_name)).capitalize(),
			HORIZONTAL_ALIGNMENT_LEFT,
			72.0,
			11,
			COLOR_TEXT_DIM
		)


func _draw_stats(panel_rect: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var origin := panel_rect.position + Vector2(304.0, 88.0)
	var critical_percent := roundi(GameState.get_player_critical_chance() * 100.0)
	var stat_lines := [
		"OURO  %d" % GameState.gold_score,
		"VIDA MÁX.  %d" % GameState.get_player_max_hp(),
		"DEFESA  %d  (%d%%)" % [
			GameState.get_defense_points(),
			roundi(float(GameState.get_defense_points()) * GameState.DEFENSE_REDUCTION_PER_POINT * 100.0),
		],
		"PONTARIA  %d  •  CRÍT. %d%%" % [
			GameState.get_attribute_value(GameState.ATTRIBUTE_AIM),
			critical_percent,
		],
		"VIGOR  %d  •  FORÇA  %d" % [
			GameState.get_attribute_value(GameState.ATTRIBUTE_VIGOR),
			GameState.get_attribute_value(GameState.ATTRIBUTE_STRENGTH),
		],
		"VELOCIDADE  %d  •  POÇÕES  %d" % [
			GameState.get_attribute_value(GameState.ATTRIBUTE_SPEED),
			GameState.get_item_count(GameState.ITEM_HEALTH_POTION),
		],
	]
	for index in range(stat_lines.size()):
		draw_string(
			font,
			origin + Vector2(0.0, float(index) * 21.0),
			str(stat_lines[index]),
			HORIZONTAL_ALIGNMENT_LEFT,
			280.0,
			12,
			COLOR_GOLD if index == 0 else COLOR_TEXT
		)


func _draw_inventory_grid(panel_rect: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var title_position := panel_rect.position + Vector2(304.0, 225.0)
	draw_string(
		font,
		title_position,
		"ITENS  %d / %d" % [GameState.get_inventory_used_slots(), GameState.INVENTORY_CAPACITY],
		HORIZONTAL_ALIGNMENT_LEFT,
		270.0,
		13,
		COLOR_TEXT
	)
	for index in range(GameState.INVENTORY_CAPACITY):
		var rect := _inventory_slot_rect(index)
		var hovered := rect.has_point(mouse_position)
		draw_rect(rect, COLOR_SLOT_HOVER if hovered else COLOR_SLOT, true)
		draw_rect(rect, COLOR_BORDER_BRIGHT if hovered else COLOR_BORDER, false, 2.0)
		var entry := GameState.get_inventory_entry(index)
		if entry.is_empty():
			continue
		var item_id := str(entry.get("item_id", ""))
		ItemVisualsScript.draw_item(self, rect.grow(-7.0), item_id)
		var quantity := maxi(1, int(entry.get("quantity", 1)))
		if quantity > 1:
			draw_string(
				font,
				Vector2(rect.position.x + 4.0, rect.end.y - 4.0),
				str(quantity),
				HORIZONTAL_ALIGNMENT_RIGHT,
				rect.size.x - 8.0,
				12,
				COLOR_TEXT
			)

	var hovered_item := _hovered_item_id()
	if not hovered_item.is_empty():
		draw_string(
			font,
			panel_rect.position + Vector2(304.0, 423.0),
			GameState.get_item_name(hovered_item),
			HORIZONTAL_ALIGNMENT_LEFT,
			280.0,
			12,
			COLOR_MAGIC if hovered_item == GameState.ITEM_HEALTH_POTION else COLOR_TEXT_DIM
		)


func _draw_toasts() -> void:
	if toasts.is_empty():
		return
	var font := ThemeDB.fallback_font
	var pixel_scale := _notification_pixel_scale()
	for index in range(toasts.size()):
		var toast := toasts[index]
		var elapsed := float(toast.get("elapsed", 0.0))
		var duration := maxf(0.01, float(toast.get("duration", TOAST_DURATION)))
		var alpha := clampf((duration - elapsed) / 0.35, 0.0, 1.0)
		var rect := _toast_rect(index)
		draw_rect(rect, Color(COLOR_PANEL, alpha * 0.96), true)
		draw_rect(rect, Color(COLOR_BORDER_BRIGHT, alpha), false, pixel_scale)
		var item_id := str(toast.get("item_id", ""))
		ItemVisualsScript.draw_item(self, Rect2(rect.position + TOAST_ICON_RECT.position * pixel_scale, TOAST_ICON_RECT.size * pixel_scale), item_id)
		var lines := _wrap_reward_message(str(toast.get("message", "")))
		var first_baseline := rect.position.y + (8.0 if lines.size() > 1 else 12.0) * pixel_scale
		for line_index in range(lines.size()):
			draw_string(
				font,
				Vector2(rect.position.x + TOAST_TEXT_RECT.position.x * pixel_scale, first_baseline + float(line_index) * 8.0 * pixel_scale),
				lines[line_index],
				HORIZONTAL_ALIGNMENT_LEFT,
				TOAST_TEXT_RECT.size.x * pixel_scale,
				roundi(float(TOAST_FONT_SIZE) * pixel_scale),
				Color(COLOR_TEXT, alpha)
			)


func _notification_pixel_scale() -> float:
	return maxf(1.0, floor(minf(size.x / DESIGN_CANVAS_SIZE.x, size.y / DESIGN_CANVAS_SIZE.y)))


func _toast_rect(index: int) -> Rect2:
	var pixel_scale := _notification_pixel_scale()
	var canvas_offset := (size - DESIGN_CANVAS_SIZE * pixel_scale) * 0.5
	return Rect2(
		canvas_offset + (TOAST_BASE_RECT.position + Vector2(0.0, TOAST_STACK_STEP * float(index))) * pixel_scale,
		TOAST_BASE_RECT.size * pixel_scale
	)


func _wrap_reward_message(message: String) -> PackedStringArray:
	var cleaned := message.strip_edges()
	var lines := PackedStringArray()
	var current := ""
	var font := ThemeDB.fallback_font
	for word in cleaned.split(" ", false):
		var candidate := str(word) if current.is_empty() else "%s %s" % [current, word]
		if current.is_empty() or font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, TOAST_FONT_SIZE).x <= TOAST_TEXT_RECT.size.x:
			current = candidate
		else:
			lines.append(current)
			current = str(word)
	if not current.is_empty():
		lines.append(current)
	return lines


func _panel_rect() -> Rect2:
	return Rect2((size - PANEL_SIZE) * 0.5, PANEL_SIZE)


func _attributes_panel_rect() -> Rect2:
	return Rect2((size - ATTRIBUTES_PANEL_SIZE) * 0.5, ATTRIBUTES_PANEL_SIZE)


func _attribute_row_rect(index: int) -> Rect2:
	var panel := _attributes_panel_rect()
	return Rect2(panel.position + Vector2(18.0, 72.0 + float(index) * ATTRIBUTE_ROW_HEIGHT), Vector2(444.0, 38.0))


func _attribute_plus_rect(index: int) -> Rect2:
	var row := _attribute_row_rect(index)
	return Rect2(row.end - Vector2(38.0, row.size.y - 3.0), Vector2(32.0, 32.0))


func _attribute_at(point: Vector2) -> int:
	for index in range(GameState.ATTRIBUTES.size()):
		if _attribute_row_rect(index).has_point(point):
			return index
	return -1


func _attribute_confirmation_rects() -> Dictionary:
	var panel := _attributes_panel_rect()
	return {
		"confirm": Rect2(panel.position + Vector2(54.0, 190.0), Vector2(176.0, 42.0)),
		"cancel": Rect2(panel.position + Vector2(250.0, 190.0), Vector2(176.0, 42.0)),
	}


func _level_rect() -> Rect2:
	if not level_rect_callback.is_valid():
		return Rect2()
	var value: Variant = level_rect_callback.call()
	return value if value is Rect2 else Rect2()


func _equipment_slot_rect(slot: String) -> Rect2:
	var index := GameState.ARMOR_SLOTS.find(slot)
	if index < 0:
		return Rect2()
	var panel_rect := _panel_rect()
	return Rect2(
		panel_rect.position + Vector2(28.0, 82.0 + float(index) * 68.0),
		EQUIPMENT_SLOT_SIZE
	)


func _inventory_slot_rect(index: int) -> Rect2:
	var safe_index := clampi(index, 0, GameState.INVENTORY_CAPACITY - 1)
	var column := safe_index % INVENTORY_COLUMNS
	var row := safe_index / INVENTORY_COLUMNS
	var panel_rect := _panel_rect()
	return Rect2(
		panel_rect.position + Vector2(
			304.0 + float(column) * (INVENTORY_SLOT_SIZE.x + SLOT_GAP),
			240.0 + float(row) * (INVENTORY_SLOT_SIZE.y + SLOT_GAP)
		),
		INVENTORY_SLOT_SIZE
	)


func _hovered_item_id() -> String:
	for index in range(GameState.INVENTORY_CAPACITY):
		if not _inventory_slot_rect(index).has_point(mouse_position):
			continue
		return str(GameState.get_inventory_entry(index).get("item_id", ""))
	for slot in GameState.ARMOR_SLOTS:
		if _equipment_slot_rect(str(slot)).has_point(mouse_position):
			return GameState.get_equipped_item(str(slot))
	return ""


func _play_ui_sound(sound_name: String) -> void:
	if not is_inside_tree() or not get_tree().root.has_node("AudioManager"):
		return
	var audio_manager := get_tree().root.get_node("AudioManager")
	if sound_name == "hover":
		audio_manager.call("play_ui_hover")
	else:
		audio_manager.call("play_ui_click")


func _play_health_potion_sound() -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		get_tree().root.get_node("AudioManager").call("play_health_potion")


func _play_armor_equip_sound() -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		get_tree().root.get_node("AudioManager").call("play_equip_armor")
