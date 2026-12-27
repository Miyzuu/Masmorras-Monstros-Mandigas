class_name TutorialOverlay
extends Control

const STEPS := [
	"MOVIMENTO — use WASD ou clique direito",
	"ATAQUE/TROCA — aproxime-se e use Q",
	"LAPADA/RECARGA — use E ou R",
	"INVENTÁRIO — pressione I",
	"ATRIBUTOS — pressione O",
	"LOJA — pressione P no exterior",
	"MASMORRA — entre pela porta liberada",
	"ZOOM — use a roda do mouse",
]

# com o mouse girando a câmera, o clique ataca
const TERCEIRA_PESSOA := {
	0: "MOVIMENTO — use WASD; com Ctrl, esquiva",
	1: "ATAQUE — clique; botão direito mira; Q troca",
}

var context := "exploration"
var can_observe_callback := Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	position = Vector2.ZERO
	_sync_size()
	get_viewport().size_changed.connect(_sync_size)
	set_process_input(true)
	queue_redraw()


func set_context(value: String, new_can_observe_callback: Callable = Callable()) -> void:
	context = value
	can_observe_callback = new_can_observe_callback
	if context == "dungeon" and not SaveManager.tutorial_completed and SaveManager.tutorial_step == 6:
		_advance()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if SaveManager.tutorial_completed:
		return
	if can_observe_callback.is_valid() and not bool(can_observe_callback.call()):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			SaveManager.set_tutorial_progress(STEPS.size(), true)
			queue_redraw()
			var viewport := get_viewport()
			if viewport != null:
				viewport.set_input_as_handled()
			return
		if _key_matches_step(event.keycode):
			_advance()
	elif event is InputEventMouseButton and event.pressed:
		if SaveManager.tutorial_step == 0 and event.button_index == MOUSE_BUTTON_RIGHT and SaveManager.camera_mode == "isometrica":
			_advance()
		elif SaveManager.tutorial_step == 7 and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_advance()


func _key_matches_step(keycode: Key) -> bool:
	match SaveManager.tutorial_step:
		0: return keycode in [KEY_W, KEY_A, KEY_S, KEY_D]
		1: return keycode == KEY_Q
		2: return keycode in [KEY_E, KEY_R]
		3: return keycode == KEY_I
		4: return keycode == KEY_O
		5: return keycode == KEY_P and context == "exploration"
	return false


func _advance() -> void:
	var next_step := SaveManager.tutorial_step + 1
	SaveManager.set_tutorial_progress(next_step, next_step >= STEPS.size())
	queue_redraw()


func _texto_do_passo() -> String:
	var passo: String = STEPS[SaveManager.tutorial_step]
	return TERCEIRA_PESSOA.get(SaveManager.tutorial_step, passo) if context == "exploration" and SaveManager.camera_mode != "isometrica" else passo


func _sync_size() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _draw() -> void:
	if SaveManager.tutorial_completed or SaveManager.tutorial_step >= STEPS.size():
		return
	var rect := Rect2((size.x - 380.0) * 0.5, 12, 380, 30)
	MenuVisual.painel(self, rect, Color(MenuVisual.PAINEL, 0.8))
	MenuVisual.texto(self, Rect2(rect.position + Vector2(14, 0), Vector2(290, 30)), _texto_do_passo(), 12, MenuVisual.TEXTO, HORIZONTAL_ALIGNMENT_LEFT)
	MenuVisual.tecla(self, Rect2(rect.end.x - 68, rect.position.y + 7, 17, 16), "T")
	MenuVisual.texto(self, Rect2(rect.end.x - 46, rect.position.y, 40, 30), "Pular", 11, MenuVisual.APAGADO, HORIZONTAL_ALIGNMENT_LEFT)
