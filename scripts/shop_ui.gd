class_name ShopUI
extends Control

signal shop_changed(message: String)

const DESIGN_SIZE := Vector2(768.0, 512.0)
const PANEL_RECT := Rect2(160.0, 80.0, 448.0, 256.0)
const ACTION_BUY_POTION := 0
const ACTION_SELL_POTION := 1
const ACTION_BUY_AMMO := 2
const ACTION_COUNT := 3

const COLOR_OVERLAY := Color(0.015, 0.01, 0.008, 0.72)
const COLOR_PANEL := Color("281d14")
const COLOR_PANEL_INNER := Color("352419")
const COLOR_BUTTON := Color("74482c")
const COLOR_BUTTON_HOVER := Color("99613b")
const COLOR_BORDER := Color("705033")
const COLOR_BORDER_BRIGHT := Color("b07d47")
const COLOR_TEXT := Color("f2dfbd")
const COLOR_TEXT_DIM := Color("c2a880")
const COLOR_GOLD := Color("e6ad37")
const COLOR_MAGIC := Color("44d6b3")
const COLOR_ERROR := Color("ef6a52")

var shop_open := false
var selected_action := ACTION_BUY_POTION
var mouse_position := Vector2(-1000.0, -1000.0)
var feedback := ""
var feedback_success := false
var can_open_callback := Callable()
var gold_rect_callback := Callable()
var tree_was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_ALL
	position = Vector2.ZERO
	_sync_size()
	get_viewport().size_changed.connect(_sync_size)
	set_process_input(true)
	queue_redraw()


func configure(new_can_open_callback: Callable, new_gold_rect_callback: Callable) -> void:
	can_open_callback = new_can_open_callback
	gold_rect_callback = new_gold_rect_callback


func is_shop_open() -> bool:
	return shop_open


func open_shop() -> bool:
	if shop_open or not _can_open_shop():
		return false
	tree_was_paused = get_tree().paused
	shop_open = true
	selected_action = ACTION_BUY_POTION
	feedback = ""
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	_play_shop_open_sound()
	queue_redraw()
	return true


func close_shop() -> void:
	if not shop_open:
		return
	shop_open = false
	feedback = ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().paused = tree_was_paused
	_play_ui_click()
	queue_redraw()


func _can_open_shop() -> bool:
	return not can_open_callback.is_valid() or bool(can_open_callback.call())


func _sync_size() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P:
			if shop_open:
				close_shop()
			else:
				open_shop()
			_mark_input_handled()
			return
		if shop_open and event.keycode == KEY_ESCAPE:
			close_shop()
			_mark_input_handled()
			return

	if not shop_open:
		if (
			event is InputEventMouseButton
			and event.button_index == MOUSE_BUTTON_LEFT
			and event.pressed
		):
			if _try_open_from_point(event.position):
				_mark_input_handled()
		return

	if event is InputEventMouseMotion:
		mouse_position = event.position
		var hovered_action := _action_at(event.position)
		if hovered_action >= 0:
			selected_action = hovered_action
		queue_redraw()
		_mark_input_handled()
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if _close_rect().has_point(event.position):
				close_shop()
			else:
				var clicked_action := _action_at(event.position)
				if clicked_action >= 0:
					selected_action = clicked_action
					_activate_action(selected_action)
		_mark_input_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			var direction := -1 if event.shift_pressed else 1
			selected_action = posmod(selected_action + direction, ACTION_COUNT)
			_play_ui_hover()
			queue_redraw()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			_activate_action(selected_action)
	_mark_input_handled()


func _activate_action(action: int) -> void:
	var result := {}
	match action:
		ACTION_BUY_POTION:
			result = GameState.shop_buy_health_potion()
		ACTION_SELL_POTION:
			result = GameState.shop_sell_health_potion()
		ACTION_BUY_AMMO:
			result = GameState.shop_buy_rifle_ammo_pack()
		_:
			return

	var success := bool(result.get("success", false))
	feedback_success = success
	feedback = _feedback_for(action, success, str(result.get("reason", "")))
	if success:
		_play_ui_click()
		shop_changed.emit(feedback)
	queue_redraw()


func _feedback_for(action: int, success: bool, reason: String) -> String:
	if success:
		match action:
			ACTION_BUY_POTION: return "POÇÃO COMPRADA"
			ACTION_SELL_POTION: return "POÇÃO VENDIDA"
			ACTION_BUY_AMMO: return "COMPROU 5 BALAS"
	match reason:
		"insufficient_gold": return "OURO INSUFICIENTE"
		"inventory_full": return "INVENTÁRIO CHEIO"
		"no_potion": return "SEM POÇÃO PARA VENDER"
		"reserve_full": return "RESERVA CHEIA"
		"insufficient_space": return "ESPAÇO INSUFICIENTE PARA 5 BALAS"
	return "AÇÃO INDISPONÍVEL"


func _mark_input_handled() -> void:
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func _gold_rect() -> Rect2:
	if not gold_rect_callback.is_valid():
		return Rect2()
	return gold_rect_callback.call() as Rect2


func _try_open_from_point(point: Vector2) -> bool:
	return _gold_rect().has_point(point) and open_shop()


func _design_offset() -> Vector2:
	return Vector2(floor((size.x - DESIGN_SIZE.x) * 0.5), floor((size.y - DESIGN_SIZE.y) * 0.5))


func _panel_rect() -> Rect2:
	return Rect2(_design_offset() + PANEL_RECT.position, PANEL_RECT.size)


func _close_rect() -> Rect2:
	var panel := _panel_rect()
	return Rect2(panel.end - Vector2(42.0, panel.size.y - 10.0), Vector2(32.0, 28.0))


func _action_rect(action: int) -> Rect2:
	var panel := _panel_rect()
	match action:
		ACTION_BUY_POTION: return Rect2(panel.position + Vector2(278.0, 72.0), Vector2(132.0, 38.0))
		ACTION_SELL_POTION: return Rect2(panel.position + Vector2(278.0, 116.0), Vector2(132.0, 38.0))
		ACTION_BUY_AMMO: return Rect2(panel.position + Vector2(278.0, 168.0), Vector2(132.0, 38.0))
	return Rect2()


func _action_at(point: Vector2) -> int:
	for action in range(ACTION_COUNT):
		if _action_rect(action).has_point(point):
			return action
	return -1


func _draw() -> void:
	if not shop_open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_OVERLAY, true)
	var panel := _panel_rect()
	draw_rect(panel, COLOR_PANEL, true)
	draw_rect(panel, COLOR_BORDER_BRIGHT, false, 3.0)
	draw_rect(Rect2(panel.position + Vector2(14.0, 58.0), Vector2(420.0, 158.0)), COLOR_PANEL_INNER, true)
	draw_rect(Rect2(panel.position + Vector2(14.0, 58.0), Vector2(420.0, 158.0)), COLOR_BORDER, false, 1.0)

	_draw_text(Rect2(panel.position + Vector2(20.0, 13.0), Vector2(180.0, 32.0)), "LOJA", 25, COLOR_TEXT)
	_draw_text(Rect2(panel.position + Vector2(202.0, 17.0), Vector2(178.0, 24.0)), "OURO %d" % GameState.gold_score, 15, COLOR_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_button(_close_rect(), "X", -1)

	_draw_text(Rect2(panel.position + Vector2(30.0, 74.0), Vector2(238.0, 22.0)), "POÇÃO DE VIDA", 15, COLOR_TEXT)
	_draw_text(Rect2(panel.position + Vector2(30.0, 99.0), Vector2(238.0, 20.0)), "Possui: %d" % GameState.get_item_count(GameState.ITEM_HEALTH_POTION), 12, COLOR_TEXT_DIM)
	_draw_text(Rect2(panel.position + Vector2(30.0, 170.0), Vector2(238.0, 22.0)), "MUNIÇÃO DO RIFLE", 15, COLOR_TEXT)
	_draw_text(Rect2(panel.position + Vector2(30.0, 195.0), Vector2(238.0, 20.0)), "RESERVA %d / %d  •  PACOTE 5" % [GameState.rifle_reserve_ammo, GameState.RIFLE_RESERVE_CAPACITY], 12, COLOR_TEXT_DIM)

	_draw_button(_action_rect(ACTION_BUY_POTION), "COMPRAR  20", ACTION_BUY_POTION)
	_draw_button(_action_rect(ACTION_SELL_POTION), "VENDER  10", ACTION_SELL_POTION)
	_draw_button(_action_rect(ACTION_BUY_AMMO), "COMPRAR  10", ACTION_BUY_AMMO)
	var feedback_color := COLOR_MAGIC if feedback_success else COLOR_ERROR
	_draw_text(Rect2(panel.position + Vector2(18.0, 220.0), Vector2(270.0, 24.0)), feedback, 11, feedback_color)
	_draw_text(Rect2(panel.position + Vector2(284.0, 220.0), Vector2(146.0, 24.0)), "P / ESC — FECHAR", 11, COLOR_TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_button(rect: Rect2, text: String, action: int) -> void:
	var selected := action >= 0 and selected_action == action
	var hovered := rect.has_point(mouse_position)
	draw_rect(rect, COLOR_BUTTON_HOVER if selected or hovered else COLOR_BUTTON, true)
	draw_rect(rect, COLOR_BORDER_BRIGHT if selected or hovered else COLOR_BORDER, false, 2.0)
	_draw_text(rect, text, 12, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_text(rect: Rect2, text: String, font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var baseline := rect.position.y + (rect.size.y + float(font_size)) * 0.5 - 2.0
	draw_string(ThemeDB.fallback_font, Vector2(rect.position.x, baseline), text, alignment, rect.size.x, font_size, color)


func _play_shop_open_sound() -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		get_tree().root.get_node("AudioManager").call("play_shop_open")


func _play_ui_click() -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		get_tree().root.get_node("AudioManager").call("play_ui_click")


func _play_ui_hover() -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		get_tree().root.get_node("AudioManager").call("play_ui_hover")
