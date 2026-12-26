class_name ShopUI
extends Control

signal shop_changed(message: String)

const ItemVisualsScript = preload("res://scripts/item_visuals.gd")

const DESIGN_SIZE := Vector2(768.0, 512.0)
const PANEL_RECT := Rect2(160.0, 64.0, 448.0, 320.0)
const TAB_BUY := 0
const TAB_SELL := 1
const ACTION_BUY_POTION := 0
const ACTION_BUY_AMMO := 1
const ACTION_COUNT := 2
const SELL_COLUMNS := 4
const SELL_SLOT_SIZE := Vector2(96.0, 48.0)
const SELL_SLOT_GAP := 8.0
const SELL_ITEM_IDS := [
	"health_potion",
	"armor_head",
	"armor_chest",
	"armor_legs",
	"armor_feet",
]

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
var selected_tab := TAB_BUY
var selected_action := ACTION_BUY_POTION
var selected_sell_index := 0
var pending_sell_item_id := ""
var confirmation_accept_selected := false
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
	selected_tab = TAB_BUY
	selected_action = ACTION_BUY_POTION
	selected_sell_index = 0
	pending_sell_item_id = ""
	confirmation_accept_selected = false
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
	pending_sell_item_id = ""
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
			if pending_sell_item_id.is_empty():
				close_shop()
			else:
				_cancel_pending_sale()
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
		if pending_sell_item_id.is_empty():
			if selected_tab == TAB_BUY:
				var hovered_action := _action_at(event.position)
				if hovered_action >= 0:
					selected_action = hovered_action
			else:
				var hovered_sell := _sell_entry_at(event.position)
				if hovered_sell >= 0:
					selected_sell_index = hovered_sell
		queue_redraw()
		_mark_input_handled()
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if _close_rect().has_point(event.position):
				close_shop()
			elif not pending_sell_item_id.is_empty():
				var confirmation := _confirmation_rects()
				if (confirmation["confirm"] as Rect2).has_point(event.position):
					_confirm_pending_sale()
				elif (confirmation["cancel"] as Rect2).has_point(event.position):
					_cancel_pending_sale()
			else:
				var clicked_tab := _tab_at(event.position)
				if clicked_tab >= 0:
					_set_tab(clicked_tab)
				elif selected_tab == TAB_BUY:
					var clicked_action := _action_at(event.position)
					if clicked_action >= 0:
						selected_action = clicked_action
						_activate_action(selected_action)
				else:
					var clicked_sell := _sell_entry_at(event.position)
					if clicked_sell >= 0:
						selected_sell_index = clicked_sell
						_select_sell_entry()
		_mark_input_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if not pending_sell_item_id.is_empty():
			if event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT or event.keycode == KEY_TAB:
				confirmation_accept_selected = not confirmation_accept_selected
				_play_ui_hover()
				queue_redraw()
			elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
				if confirmation_accept_selected:
					_confirm_pending_sale()
				else:
					_cancel_pending_sale()
		elif event.keycode == KEY_TAB:
			_set_tab(TAB_SELL if selected_tab == TAB_BUY else TAB_BUY)
		elif selected_tab == TAB_BUY and event.keycode in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
			var direction := -1 if event.keycode == KEY_UP or event.keycode == KEY_LEFT else 1
			selected_action = posmod(selected_action + direction, ACTION_COUNT)
			_play_ui_hover()
			queue_redraw()
		elif selected_tab == TAB_BUY and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_activate_action(selected_action)
		elif selected_tab == TAB_SELL and event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			_move_sell_selection(event.keycode)
		elif selected_tab == TAB_SELL and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_select_sell_entry()
	_mark_input_handled()


func _set_tab(tab: int) -> void:
	selected_tab = clampi(tab, TAB_BUY, TAB_SELL)
	feedback = ""
	pending_sell_item_id = ""
	selected_sell_index = clampi(selected_sell_index, 0, maxi(0, _sell_entries().size() - 1))
	_play_ui_hover()
	queue_redraw()


func _move_sell_selection(keycode: int) -> void:
	var count := _sell_entries().size()
	if count <= 0:
		return
	var offset := -1 if keycode == KEY_LEFT else 1
	if keycode == KEY_UP:
		offset = -SELL_COLUMNS
	elif keycode == KEY_DOWN:
		offset = SELL_COLUMNS
	selected_sell_index = clampi(selected_sell_index + offset, 0, count - 1)
	_play_ui_hover()
	queue_redraw()


func _select_sell_entry() -> void:
	var entries := _sell_entries()
	if selected_sell_index < 0 or selected_sell_index >= entries.size():
		feedback_success = false
		feedback = "NENHUM ITEM ELEGÍVEL"
		queue_redraw()
		return
	var entry: Dictionary = entries[selected_sell_index]
	if int(entry["quantity"]) <= 0:
		feedback_success = false
		feedback = "DESEQUIPE PRIMEIRO"
		queue_redraw()
		return
	pending_sell_item_id = str(entry["item_id"])
	confirmation_accept_selected = false
	queue_redraw()


func _confirm_pending_sale() -> void:
	var item_id := pending_sell_item_id
	pending_sell_item_id = ""
	var result := GameState.shop_sell_one(item_id)
	feedback_success = bool(result.get("success", false))
	feedback = _sell_feedback(result, item_id)
	if feedback_success:
		selected_sell_index = clampi(selected_sell_index, 0, maxi(0, _sell_entries().size() - 1))
		_play_ui_click()
		shop_changed.emit(feedback)
	queue_redraw()


func _cancel_pending_sale() -> void:
	pending_sell_item_id = ""
	confirmation_accept_selected = false
	queue_redraw()


func _sell_feedback(result: Dictionary, item_id: String) -> String:
	if bool(result.get("success", false)):
		return "%s VENDIDO · +%d OURO" % [GameState.get_item_name(item_id).to_upper(), int(result.get("price", 0))]
	match str(result.get("reason", "")):
		"equipped": return "DESEQUIPE PRIMEIRO"
		"not_owned", "changed": return "ITEM NÃO DISPONÍVEL"
	return "ITEM NÃO PODE SER VENDIDO"


func _activate_action(action: int) -> void:
	var result := {}
	match action:
		ACTION_BUY_POTION:
			result = GameState.shop_buy_health_potion()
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
			ACTION_BUY_AMMO: return "COMPROU 5 BALAS"
	match reason:
		"insufficient_gold": return "OURO INSUFICIENTE"
		"inventory_full": return "INVENTÁRIO CHEIO"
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


func _tab_rect(tab: int) -> Rect2:
	var panel := _panel_rect()
	return Rect2(panel.position + Vector2(18.0 + float(tab) * 132.0, 54.0), Vector2(124.0, 28.0))


func _tab_at(point: Vector2) -> int:
	for tab in [TAB_BUY, TAB_SELL]:
		if _tab_rect(tab).has_point(point):
			return tab
	return -1


func _action_rect(action: int) -> Rect2:
	var panel := _panel_rect()
	match action:
		ACTION_BUY_POTION: return Rect2(panel.position + Vector2(278.0, 108.0), Vector2(132.0, 42.0))
		ACTION_BUY_AMMO: return Rect2(panel.position + Vector2(278.0, 184.0), Vector2(132.0, 42.0))
	return Rect2()


func _action_at(point: Vector2) -> int:
	for action in range(ACTION_COUNT):
		if _action_rect(action).has_point(point):
			return action
	return -1


func _sell_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for item_value in SELL_ITEM_IDS:
		var item_id := str(item_value)
		var quantity := GameState.get_item_count(item_id)
		var armor_slot := GameState.get_item_armor_slot(item_id)
		var equipped := not armor_slot.is_empty() and GameState.get_equipped_item(armor_slot) == item_id
		if quantity > 0 or equipped:
			entries.append({
				"item_id": item_id,
				"quantity": quantity,
				"price": GameState.get_shop_sell_price(item_id),
				"equipped": equipped and quantity <= 0,
			})
	return entries


func _sell_slot_rect(index: int) -> Rect2:
	var panel := _panel_rect()
	var column := index % SELL_COLUMNS
	var row := index / SELL_COLUMNS
	return Rect2(
		panel.position + Vector2(18.0, 94.0) + Vector2(column, row) * (SELL_SLOT_SIZE + Vector2.ONE * SELL_SLOT_GAP),
		SELL_SLOT_SIZE
	)


func _sell_entry_at(point: Vector2) -> int:
	for index in range(_sell_entries().size()):
		if _sell_slot_rect(index).has_point(point):
			return index
	return -1


func _confirmation_rects() -> Dictionary:
	var overlay := Rect2(_panel_rect().position + Vector2(24.0, 94.0), Vector2(400.0, 154.0))
	return {
		"overlay": overlay,
		"confirm": Rect2(overlay.position + Vector2(42.0, 94.0), Vector2(136.0, 40.0)),
		"cancel": Rect2(overlay.position + Vector2(222.0, 94.0), Vector2(136.0, 40.0)),
	}


func _draw() -> void:
	if not shop_open:
		return
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_OVERLAY, true)
	var panel := _panel_rect()
	draw_rect(panel, COLOR_PANEL, true)
	draw_rect(panel, COLOR_BORDER_BRIGHT, false, 3.0)
	draw_rect(Rect2(panel.position + Vector2(14.0, 86.0), Vector2(420.0, 184.0)), COLOR_PANEL_INNER, true)
	draw_rect(Rect2(panel.position + Vector2(14.0, 86.0), Vector2(420.0, 184.0)), COLOR_BORDER, false, 1.0)

	_draw_text(Rect2(panel.position + Vector2(20.0, 13.0), Vector2(180.0, 32.0)), "LOJA", 25, COLOR_TEXT)
	_draw_text(Rect2(panel.position + Vector2(202.0, 17.0), Vector2(178.0, 24.0)), "OURO %d" % GameState.gold_score, 15, COLOR_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_button(_close_rect(), "X", -1)
	_draw_tab(TAB_BUY, "COMPRAR")
	_draw_tab(TAB_SELL, "VENDER")
	if selected_tab == TAB_BUY:
		_draw_buy_tab(panel)
	else:
		_draw_sell_tab(panel)

	var feedback_color := COLOR_MAGIC if feedback_success else COLOR_ERROR
	_draw_text(Rect2(panel.position + Vector2(18.0, 282.0), Vector2(290.0, 24.0)), feedback, 10, feedback_color)
	_draw_text(Rect2(panel.position + Vector2(294.0, 282.0), Vector2(136.0, 24.0)), "P / ESC — FECHAR", 10, COLOR_TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	if not pending_sell_item_id.is_empty():
		_draw_sell_confirmation()


func _draw_buy_tab(panel: Rect2) -> void:
	_draw_text(Rect2(panel.position + Vector2(30.0, 105.0), Vector2(238.0, 22.0)), "POÇÃO DE VIDA", 15, COLOR_TEXT)
	_draw_text(Rect2(panel.position + Vector2(30.0, 132.0), Vector2(238.0, 20.0)), "Possui: %d" % GameState.get_item_count(GameState.ITEM_HEALTH_POTION), 12, COLOR_TEXT_DIM)
	_draw_text(Rect2(panel.position + Vector2(30.0, 181.0), Vector2(238.0, 22.0)), "MUNIÇÃO DO RIFLE", 15, COLOR_TEXT)
	_draw_text(Rect2(panel.position + Vector2(30.0, 208.0), Vector2(238.0, 20.0)), "RESERVA %d / %d  •  PACOTE 5" % [GameState.rifle_reserve_ammo, GameState.RIFLE_RESERVE_CAPACITY], 12, COLOR_TEXT_DIM)
	_draw_button(_action_rect(ACTION_BUY_POTION), "COMPRAR  20", ACTION_BUY_POTION)
	_draw_button(_action_rect(ACTION_BUY_AMMO), "COMPRAR  10", ACTION_BUY_AMMO)


func _draw_sell_tab(panel: Rect2) -> void:
	var entries := _sell_entries()
	if entries.is_empty():
		_draw_text(Rect2(panel.position + Vector2(30.0, 156.0), Vector2(388.0, 28.0)), "NENHUM ITEM ELEGÍVEL", 14, COLOR_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	selected_sell_index = clampi(selected_sell_index, 0, entries.size() - 1)
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var rect := _sell_slot_rect(index)
		var selected := selected_sell_index == index
		var blocked := bool(entry["equipped"])
		draw_rect(rect, COLOR_BUTTON_HOVER if selected else COLOR_BUTTON, true)
		draw_rect(rect, COLOR_BORDER_BRIGHT if selected else COLOR_BORDER, false, 2.0)
		ItemVisualsScript.draw_item(self, Rect2(rect.position + Vector2(5.0, 7.0), Vector2(32.0, 32.0)), str(entry["item_id"]))
		_draw_text(Rect2(rect.position + Vector2(40.0, 5.0), Vector2(51.0, 18.0)), "x%d" % int(entry["quantity"]), 10, COLOR_TEXT)
		_draw_text(Rect2(rect.position + Vector2(40.0, 24.0), Vector2(51.0, 18.0)), "OURO %d" % int(entry["price"]), 8, COLOR_GOLD)
		if blocked:
			draw_rect(rect, Color(0.08, 0.03, 0.02, 0.66), true)
			_draw_text(rect, "EQUIPADO", 9, COLOR_ERROR, HORIZONTAL_ALIGNMENT_CENTER)
	var selected_entry: Dictionary = entries[selected_sell_index]
	var detail := "%s · %d OURO" % [GameState.get_item_name(str(selected_entry["item_id"])).to_upper(), int(selected_entry["price"])]
	if bool(selected_entry["equipped"]):
		detail += " · DESEQUIPE PRIMEIRO"
	_draw_text(Rect2(panel.position + Vector2(20.0, 245.0), Vector2(408.0, 22.0)), detail, 10, COLOR_ERROR if bool(selected_entry["equipped"]) else COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_tab(tab: int, text: String) -> void:
	var rect := _tab_rect(tab)
	var selected := selected_tab == tab
	draw_rect(rect, COLOR_BUTTON_HOVER if selected else COLOR_BUTTON, true)
	draw_rect(rect, COLOR_BORDER_BRIGHT if selected else COLOR_BORDER, false, 2.0)
	_draw_text(rect, text, 11, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_sell_confirmation() -> void:
	var rects := _confirmation_rects()
	var overlay: Rect2 = rects["overlay"]
	draw_rect(overlay, COLOR_PANEL, true)
	draw_rect(overlay, COLOR_BORDER_BRIGHT, false, 3.0)
	var price := GameState.get_shop_sell_price(pending_sell_item_id)
	_draw_text(Rect2(overlay.position + Vector2(12.0, 24.0), Vector2(376.0, 48.0)), "VENDER 1 %s POR %d OUROS?" % [GameState.get_item_name(pending_sell_item_id).to_upper(), price], 13, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_confirmation_button(rects["confirm"], "CONFIRMAR", confirmation_accept_selected)
	_draw_confirmation_button(rects["cancel"], "CANCELAR", not confirmation_accept_selected)


func _draw_confirmation_button(rect: Rect2, text: String, selected: bool) -> void:
	draw_rect(rect, COLOR_BUTTON_HOVER if selected else COLOR_BUTTON, true)
	draw_rect(rect, COLOR_BORDER_BRIGHT if selected else COLOR_BORDER, false, 2.0)
	_draw_text(rect, text, 11, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)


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
