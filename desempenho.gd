extends CanvasLayer
## FPS e ping no canto superior direito, em todas as telas, inclusive com o jogo pausado.
## shortcut: sem rede no jogo não há ping a medir; ao criar o multiplayer, trocar o traço pelo tempo de resposta do servidor.

var texto := Label.new()


func _ready() -> void:
	layer = 101 # acima da transição de tela
	process_mode = Node.PROCESS_MODE_ALWAYS
	texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	texto.add_theme_font_size_override("font_size", 8)
	texto.add_theme_constant_override("outline_size", 3)
	texto.add_theme_color_override("font_outline_color", Color("100905"))
	texto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	texto.offset_right = -12.0
	add_child(texto)


func _process(_delta: float) -> void:
	texto.text = "FPS %d   PING —" % Engine.get_frames_per_second()
