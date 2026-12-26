extends CanvasLayer

const DESIGN_CANVAS_SIZE := Vector2(768.0, 512.0)
const INDICATOR_RECT := Rect2(360.0, 80.0, 264.0, 24.0)

var panel: PanelContainer
var no_damage_toggle: CheckButton
var infinite_ammo_toggle: CheckButton
var active_indicator: Label


func _ready() -> void:
	layer = 220
	_build_interface()
	_sync_from_state()


func _input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.ctrl_pressed
		and event.shift_pressed
		and event.keycode == KEY_C
	):
		panel.visible = not panel.visible
		_sync_from_state()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func is_panel_open() -> bool:
	return panel != null and panel.visible


func _build_interface() -> void:
	panel = PanelContainer.new()
	panel.name = "GodModePanel"
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -156.0
	panel.offset_top = 18.0
	panel.offset_right = 156.0
	panel.offset_bottom = 144.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)

	var content := VBoxContainer.new()
	content.name = "Options"
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	var title := Label.new()
	title.text = "GOD MODE  •  Ctrl+Shift+C fecha"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	no_damage_toggle = CheckButton.new()
	no_damage_toggle.name = "NoDamageToggle"
	no_damage_toggle.text = "Não receber dano"
	no_damage_toggle.toggled.connect(_on_no_damage_toggled)
	content.add_child(no_damage_toggle)

	infinite_ammo_toggle = CheckButton.new()
	infinite_ammo_toggle.name = "InfiniteAmmoToggle"
	infinite_ammo_toggle.text = "Munição infinita"
	infinite_ammo_toggle.toggled.connect(_on_infinite_ammo_toggled)
	content.add_child(infinite_ammo_toggle)

	active_indicator = Label.new()
	active_indicator.name = "GodModeIndicator"
	active_indicator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	active_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	active_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_indicator.add_theme_color_override("font_color", Color("ffd166"))
	add_child(active_indicator)
	get_viewport().size_changed.connect(_layout_indicator)
	_layout_indicator()

	panel.visible = false


func _sync_from_state() -> void:
	if no_damage_toggle == null or infinite_ammo_toggle == null:
		return
	no_damage_toggle.button_pressed = GameState.god_mode_no_damage
	infinite_ammo_toggle.button_pressed = GameState.god_mode_infinite_ammo
	_refresh_indicator()


func _layout_indicator() -> void:
	if active_indicator == null or get_viewport() == null:
		return
	var rect := _indicator_rect_for_viewport(get_viewport().get_visible_rect().size)
	active_indicator.position = rect.position
	active_indicator.size = rect.size
	var pixel_scale := rect.size.x / INDICATOR_RECT.size.x
	active_indicator.add_theme_font_size_override("font_size", roundi(12.0 * pixel_scale))


func _indicator_rect_for_viewport(viewport_size: Vector2) -> Rect2:
	var pixel_scale := maxf(1.0, floor(minf(viewport_size.x / DESIGN_CANVAS_SIZE.x, viewport_size.y / DESIGN_CANVAS_SIZE.y)))
	var canvas_offset := (viewport_size - DESIGN_CANVAS_SIZE * pixel_scale) * 0.5
	return Rect2(canvas_offset + INDICATOR_RECT.position * pixel_scale, INDICATOR_RECT.size * pixel_scale)


func _refresh_indicator() -> void:
	if active_indicator == null:
		return
	var active_options: Array[String] = []
	if GameState.god_mode_no_damage:
		active_options.append("SEM DANO")
	if GameState.god_mode_infinite_ammo:
		active_options.append("MUNIÇÃO ∞")
	active_indicator.visible = not active_options.is_empty()
	active_indicator.text = "GOD MODE: %s" % " • ".join(active_options)


func _on_no_damage_toggled(enabled: bool) -> void:
	GameState.set_god_mode_no_damage(enabled)
	_refresh_indicator()


func _on_infinite_ammo_toggled(enabled: bool) -> void:
	GameState.set_god_mode_infinite_ammo(enabled)
	_refresh_indicator()
