class_name RealtimeHUD
extends Control

const HUD_CONTENT_ATLAS: Texture2D = preload("res://assets/art/ui/hud_v5/hud_v5_content_768.png")
const Retrato := preload("res://retrato.gd")
const Mandinga := preload("res://mandinga.gd")
const DESIGN_CANVAS_SIZE := Vector2(768, 512)
# Conjunto à esquerda: retrato, habilidades sobre vida e mana, itens e ouro. Minimapa à direita.
const RETRATO := Vector2(54, 460)
const LEVEL_BUTTON_RECT := Rect2(14, 420, 80, 84)
const HABILIDADES := Rect2(86, 402, 236, 104)
const ITENS := Rect2(328, 402, 108, 104)
const SETA := Rect2(33, 402, 42, 15) # abre e fecha o menu da armadura
const ARMADURA := Rect2(14, 262, 136, 136)
const ELEMENTOS := Rect2(160, 374, 276, 24) # teclas 1 a 6 e G, sobre as habilidades
const ARQUIVO := "user://hud.cfg" # lembra se o menu ficou aberto
const GOLD_BUTTON_RECT := Rect2(334, 484, 96, 18)
const MAPA := Rect2(652, 396, 104, 104)
const MAPA_CELULAS := 6.0 # do centro à borda do minimapa
const LEVEL_HIGHLIGHT_DURATION := 0.6

const CONTENT_MAP := Rect2(506.0, 2.0, 112.0, 112.0)

const PECAS := {"head": "Cabeça", "chest": "Busto", "legs": "Pernas", "feet": "Pés"}

const COLOR_PANEL := Color("1b120eea")
const COLOR_BORDER := Color("af8050")
const COLOR_GOLD := Color("ffcd7e")
const COLOR_TEXT := Color("fff2d6")
const COLOR_MUTED_TEXT := Color("d6bc99")
const COLOR_HEALTH := Color("c3432e")
const COLOR_MANA := Color("2474b7")
const COLOR_ENERGIA := Color("e0ac1c")
const COLOR_MAGIC := Color("5de1c1")

var terrain: Texture2D
var player_uv := Vector2.ZERO
var facing := Vector2.UP
var entrance_uv := Vector2.ZERO
var player_hp := 100
var player_max_hp := 100
var mana := 100
var mana_max := 100
var elemento := -1 # o escolhido; -1 onde não há mandinga (masmorra)
var weapon_name := "RIFLE"
var rifle_ammo := 5
var rifle_ammo_max := 5
var rifle_reserve_ammo := 10
var lapada_charges := 0
var lapada_ready := false
var stunned := false
var reloading := false
var reload_remaining := 0.0
var reload_duration := 1.5
var level_highlight_remaining := 0.0
var interface_scale := 1.0
var drawn_time := ""
var retrato := Retrato.new()
var foto := CanvasTexture.new() # o retrato encolhe com suavidade; o minimapa continua em pixels
var armadura_aberta := false
var abertura := 0.0 # 0 recolhido, 1 aberto


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("interface_scalable")
	apply_interface_settings(SaveManager.interface_scale, SaveManager.interface_icons_visible)
	GameState.level_up.connect(_on_level_up)
	GameState.equipment_changed.connect(queue_redraw)
	add_child(retrato)
	foto.diffuse_texture = retrato.get_texture()
	foto.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var guardado := ConfigFile.new()
	if guardado.load(ARQUIVO) == OK:
		armadura_aberta = guardado.get_value("hud", "armadura_aberta", false)
	abertura = float(armadura_aberta)
	queue_redraw()


func _process(delta: float) -> void:
	var changed := drawn_time != Relogio.texto()
	if level_highlight_remaining > 0.0:
		level_highlight_remaining = maxf(0.0, level_highlight_remaining - maxf(0.0, delta))
		changed = true
	if abertura != float(armadura_aberta):
		abertura = move_toward(abertura, float(armadura_aberta), delta / 0.16)
		changed = true
	if changed:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_armor_button_rect().has_point(event.position):
			alterna_armadura()
			get_viewport().set_input_as_handled()
		elif armadura_aberta and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and (get_global_transform() * Rect2(_canvas_offset() + ARMADURA.position, ARMADURA.size)).has_point(event.position):
			get_viewport().set_input_as_handled() # senão o clique manda o Lampião andar


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_C:
		alterna_armadura()
		get_viewport().set_input_as_handled()


func alterna_armadura() -> void:
	armadura_aberta = not armadura_aberta
	var guarda := ConfigFile.new()
	guarda.set_value("hud", "armadura_aberta", armadura_aberta)
	guarda.save(ARQUIVO)


func _on_level_up(_levels_gained: int, _new_level: int) -> void:
	level_highlight_remaining = LEVEL_HIGHLIGHT_DURATION
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_apply_scale_position()
		queue_redraw()


func apply_interface_settings(new_scale: float, _icons_visible: bool) -> void:
	interface_scale = SaveManager.sanitize_interface_scale(new_scale)
	scale = Vector2.ONE * interface_scale
	_apply_scale_position()


func _apply_scale_position() -> void:
	pivot_offset = Vector2(0, size.y)
	queue_redraw()


func set_hud_state(
	new_player_hp: int,
	new_player_max_hp: int,
	new_mana: int,
	new_mana_max: int,
	new_weapon_name: String,
	new_rifle_ammo: int,
	new_rifle_ammo_max: int,
	new_rifle_reserve_ammo: int,
	new_lapada_charges: int,
	new_lapada_ready: bool,
	new_stunned: bool,
	new_reloading: bool,
	new_reload_remaining: float,
	new_reload_duration: float
) -> void:
	player_hp = maxi(0, new_player_hp)
	player_max_hp = maxi(1, new_player_max_hp)
	mana = maxi(0, new_mana)
	mana_max = maxi(1, new_mana_max)
	weapon_name = new_weapon_name
	rifle_ammo = maxi(0, new_rifle_ammo)
	rifle_ammo_max = maxi(1, new_rifle_ammo_max)
	rifle_reserve_ammo = maxi(0, new_rifle_reserve_ammo)
	lapada_charges = clampi(new_lapada_charges, 0, 3)
	lapada_ready = new_lapada_ready
	stunned = new_stunned
	retrato.rosto.atordoado = stunned
	reloading = new_reloading
	reload_remaining = maxf(0.0, new_reload_remaining)
	reload_duration = maxf(0.01, new_reload_duration)
	queue_redraw()


func place_version(label: Label) -> void:
	label.text = str(ProjectSettings.get_setting("application/config/version", "V.0.0.0"))
	label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_constant_override("outline_size", 3)
	label.offset_left = -92
	label.offset_right = -12
	label.offset_top = -12
	label.offset_bottom = 0


func set_map_marker(uv: Vector2, direction: Vector2) -> void:
	if player_uv != uv or facing != direction:
		player_uv = uv.clamp(Vector2.ZERO, Vector2.ONE)
		facing = direction
		queue_redraw()


func get_gold_button_rect() -> Rect2:
	return get_global_transform() * Rect2(_canvas_offset() + GOLD_BUTTON_RECT.position, GOLD_BUTTON_RECT.size)


func get_level_button_rect() -> Rect2:
	return get_global_transform() * Rect2(_canvas_offset() + LEVEL_BUTTON_RECT.position, LEVEL_BUTTON_RECT.size)


func get_armor_button_rect() -> Rect2:
	return get_global_transform() * Rect2(_canvas_offset() + SETA.position, SETA.size)


func _canvas_offset() -> Vector2:
	return Vector2(0, size.y - DESIGN_CANVAS_SIZE.y)


func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	_draw_sombreado()
	_draw_top_info()
	draw_set_transform(_canvas_offset())
	_draw_abilities()
	_draw_resources()
	_draw_energia()
	_draw_items()
	_draw_elementos()
	_draw_armor()
	# a escala parte do canto esquerdo: o minimapa compensa para seguir colado à direita
	draw_set_transform(Vector2(size.x / interface_scale - DESIGN_CANVAS_SIZE.x, _canvas_offset().y))
	_draw_minimap()
	draw_set_transform(Vector2.ZERO)


## Escurece de leve o alto e o pé da tela: a leitura não depende de caixas.
func _draw_sombreado() -> void:
	var tela := get_global_transform().affine_inverse() * get_viewport_rect()
	var claro := Color(0.05, 0.03, 0.02, 0.0)
	for faixa: Array in [[tela.position.y, tela.position.y + 76.0, 0.6], [tela.end.y, tela.end.y - 118.0, 0.5]]:
		var escuro := Color(claro, faixa[2])
		draw_polygon(
			PackedVector2Array([Vector2(tela.position.x, faixa[0]), Vector2(tela.end.x, faixa[0]), Vector2(tela.end.x, faixa[1]), Vector2(tela.position.x, faixa[1])]),
			PackedColorArray([escuro, escuro, claro, claro])
		)


func _draw_top_info() -> void:
	draw_set_transform(get_global_transform().affine_inverse() * Vector2(14, 12))
	drawn_time = Relogio.texto()
	var dia := Relogio.hora >= 6.0 and Relogio.hora < 18.0
	ItemVisuals.draw_icon(self, Rect2(-2, -2, 24, 24), ItemVisuals.SOL if dia else ItemVisuals.LUA)
	ItemVisuals.draw_icon(self, Rect2(24, -2, 24, 24), ItemVisuals.RELOGIO)
	_draw_clock_hands(Vector2(36, 10))
	MenuVisual.texto(self, Rect2(54, -1, 70, 22), drawn_time, 18, COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	MenuVisual.texto(self, Rect2(1, 24, 150, 14), "Sertão · Clima seco", 10, COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	draw_set_transform(Vector2.ZERO)


func _draw_clock_hands(center: Vector2) -> void:
	draw_line(center, center + Vector2.from_angle((Relogio.hora / 12.0 - 0.25) * TAU) * 4.5, COLOR_PANEL, 2.0, true)
	draw_line(center, center + Vector2.from_angle((fmod(Relogio.hora, 1.0) - 0.25) * TAU) * 7.0, COLOR_PANEL, 1.2, true)


func _draw_resources() -> void:
	var progress := GameState.get_level_progress()
	var points := GameState.attribute_points_available
	var highlight := level_highlight_remaining > 0 or points > 0
	# a experiência corre em volta do retrato
	draw_circle(RETRATO, 42, COLOR_PANEL)
	draw_arc(RETRATO, 39, 0, TAU, 64, Color("4a3524"), 4.0, true)
	if progress.ratio > 0.0:
		draw_arc(RETRATO, 39, PI / 2, PI / 2 + TAU * progress.ratio, 64, COLOR_MAGIC, 4.0, true)
	draw_circle(RETRATO, 36, Color("6b4a30"))
	MenuVisual.imagem(self, Rect2(RETRATO - Vector2(36, 36), Vector2(72, 72)), foto, Rect2(0, 0, 1, 1), 36.0)
	var nivel := RETRATO + Vector2(0, 34)
	draw_circle(nivel, 11, COLOR_MAGIC if highlight else COLOR_BORDER)
	draw_circle(nivel, 9.5, Color(COLOR_PANEL, 1.0))
	MenuVisual.texto(self, Rect2(nivel - Vector2(12, 10), Vector2(24, 19)), str(progress.level), 12, COLOR_MAGIC if highlight else COLOR_GOLD)
	if points > 0: # pontos para distribuir, como o "+" do LoL
		var mais := Rect2(RETRATO.x - 32, lerpf(SETA.position.y, ARMADURA.position.y, abertura) - 22, 64, 18)
		MenuVisual.painel(self, mais, COLOR_PANEL, COLOR_MAGIC, 9.0)
		MenuVisual.texto(self, mais, "O  +%d" % points, 11, COLOR_MAGIC)
	var vida := Rect2(HABILIDADES.position + Vector2(16, 53), Vector2(HABILIDADES.size.x - 26, 16))
	MenuVisual.medidor(self, vida, float(player_hp) / player_max_hp, COLOR_HEALTH)
	MenuVisual.texto(self, vida, "%d / %d" % [player_hp, player_max_hp], 12, Color.WHITE)
	var azul := Rect2(vida.position + Vector2(0, 19), Vector2(vida.size.x, 12))
	MenuVisual.medidor(self, azul, float(mana) / mana_max, COLOR_MANA)
	MenuVisual.texto(self, azul, "%d / %d" % [mana, mana_max], 10, Color.WHITE)


## Abaixo da mana. Gasta ao esquivar e em corrida longa: as regras estão em combate.gd.
func _draw_energia() -> void:
	var r := Rect2(HABILIDADES.position + Vector2(16, 87), Vector2(HABILIDADES.size.x - 26, 12))
	MenuVisual.medidor(self, r, GameState.energia / GameState.ENERGIA_MAX, COLOR_ENERGIA)
	MenuVisual.texto(self, r, "%d / %d" % [floori(GameState.energia), GameState.ENERGIA_MAX], 10, Color.WHITE)


## Espaço de habilidade. "falta" é a parte da espera que ainda resta: a sombra gira até sumir.
func _action(index: int, pronta := false, falta := 0.0) -> Rect2:
	var r := Rect2(HABILIDADES.position + Vector2(20 + index * 53, 6), Vector2(44, 42))
	MenuVisual.painel(self, r, Color("2a1c14"), COLOR_MAGIC if pronta else COLOR_BORDER, 9.0, 2)
	if falta > 0.0:
		var sombra := PackedVector2Array([r.get_center()])
		for i in 33:
			var d := Vector2.from_angle(-PI / 2 + TAU * lerpf(1.0 - falta, 1.0, i / 32.0))
			sombra.append(r.get_center() + (d * 40.0).clamp(-r.size * 0.5 + Vector2(2, 2), r.size * 0.5 - Vector2(2, 2)))
		draw_colored_polygon(sombra, Color(0, 0, 0, 0.75))
	return r


## Por cima do desenho: a tecla e, atordoado, o véu escuro.
func _tecla(r: Rect2, key: String) -> void:
	if stunned:
		MenuVisual.cheio(self, r, Color(0.03, 0.02, 0.015, 0.65), 9.0)
	MenuVisual.tecla(self, Rect2(r.position + Vector2(-3, -3), Vector2(15, 15)), key, COLOR_MUTED_TEXT if stunned else COLOR_GOLD)


func _draw_abilities() -> void:
	MenuVisual.painel(self, HABILIDADES, COLOR_PANEL, COLOR_BORDER, 14.0)
	var rifle := weapon_name == "RIFLE"
	var r := _action(0)
	ItemVisuals.draw_icon(self, Rect2(r.position + Vector2(3, 8 if rifle else 13), Vector2(38, 19)), ItemVisuals.RIFLE if rifle else ItemVisuals.PEIXEIRA)
	if rifle:
		for i in rifle_ammo_max: # uma cápsula por bala do pente
			MenuVisual.cheio(self, Rect2(r.position + Vector2(8 + i * 6, 30), Vector2(4, 8)), COLOR_GOLD if i < rifle_ammo else Color("5c4632"))
	_tecla(r, "Q")
	r = _action(1, lapada_ready)
	ItemVisuals.draw_icon(self, Rect2(r.position + Vector2(8, 3), Vector2(29, 29)), ItemVisuals.TAPA, Color.WHITE if lapada_ready else Color(0.5, 0.46, 0.43))
	for i in 3: # uma marca por carga
		MenuVisual.cheio(self, Rect2(r.position + Vector2(8 + i * 10, 33), Vector2(8, 4)), COLOR_MAGIC if i < lapada_charges else Color("5c4632"))
	_tecla(r, "E")
	r = _action(2, false, reload_remaining / reload_duration if reloading else 0.0)
	ItemVisuals.draw_icon(self, Rect2(r.position + Vector2(10, 3), Vector2(24, 24)), ItemVisuals.BALAS)
	MenuVisual.texto(self, Rect2(r.position + Vector2(0, 23), Vector2(44, 18)), "%.1f" % reload_remaining if reloading else str(rifle_reserve_ammo), 13, COLOR_MAGIC if reloading else COLOR_TEXT)
	_tecla(r, "R")
	r = _action(3)
	var count := GameState.get_item_count(GameState.ITEM_HEALTH_POTION)
	ItemVisuals.draw_item(self, Rect2(r.position + Vector2(5, 4), Vector2(33, 33)), GameState.ITEM_HEALTH_POTION)
	if count == 0:
		MenuVisual.cheio(self, r.grow(-2), Color(0.1, 0.07, 0.05, 0.6), 8.0)
	MenuVisual.texto(self, Rect2(r.position + Vector2(20, 24), Vector2(21, 16)), str(count), 13, COLOR_TEXT if count else COLOR_MUTED_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_tecla(r, "F")
	if stunned:
		var aviso := Rect2(HABILIDADES.get_center().x - 50, 374 if elemento < 0 else 348, 116, 22)
		MenuVisual.painel(self, aviso, COLOR_PANEL, MenuVisual.PERIGO, 11.0)
		MenuVisual.texto(self, aviso, "ATORDOADO", 12, MenuVisual.PERIGO.lightened(0.3))


## Um botão por elemento, com a tecla; o escolhido acende. À direita, a magia e o que ela custa.
func _draw_elementos() -> void:
	if elemento < 0:
		return
	MenuVisual.painel(self, ELEMENTOS, COLOR_PANEL, COLOR_BORDER, 12.0)
	for i in range(1, 7):
		var r := Rect2(ELEMENTOS.position + Vector2(6 + (i - 1) * 32, 2), Vector2(30, 20))
		var cor: Color = Mandinga.CORES[i]
		if i == elemento:
			MenuVisual.painel(self, r, Color(cor, 0.28), cor, 9.0, 2)
		_simbolo(i, r.position + Vector2(20, 10), cor if elemento in [0, i] else cor.darkened(0.35))
		MenuVisual.texto(self, Rect2(r.position + Vector2(2, 3), Vector2(10, 14)), str(i), 9, COLOR_GOLD if i == elemento else COLOR_MUTED_TEXT)
	var pode := elemento > 0 and mana >= Mandinga.CUSTO_MAGIA
	MenuVisual.tecla(self, Rect2(ELEMENTOS.position + Vector2(202, 5), Vector2(14, 14)), "G", COLOR_GOLD if pode else COLOR_MUTED_TEXT)
	MenuVisual.texto(self, Rect2(ELEMENTOS.position + Vector2(220, 2), Vector2(52, 20)), "magia %d" % Mandinga.CUSTO_MAGIA, 9, COLOR_TEXT if pode else COLOR_MUTED_TEXT, HORIZONTAL_ALIGNMENT_LEFT)


## Chama, gota, raio, veneno, vento e monte de terra, em linhas simples.
func _simbolo(i: int, c: Vector2, cor: Color) -> void:
	match i:
		1: draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(3, -3), c + Vector2(5.5, 1), c + Vector2(4, 5.5), c + Vector2(0, 7), c + Vector2(-4, 5.5), c + Vector2(-5, 1), c + Vector2(-2.5, -1)]), cor)
		2:
			draw_circle(c + Vector2(0, 2), 4.8, cor, true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(4.2, 0), c + Vector2(-4.2, 0)]), cor)
		3: draw_colored_polygon(PackedVector2Array([c + Vector2(2, -8), c + Vector2(-5, 1.5), c + Vector2(-0.5, 1.5), c + Vector2(-2, 8), c + Vector2(5, -2), c + Vector2(0.8, -2)]), cor)
		4:
			for p: Vector3 in [Vector3(-2, 2, 4.2), Vector3(4, -1, 2.6), Vector3(-1, -5, 1.8)]:
				draw_circle(c + Vector2(p.x, p.y), p.z, cor, true, -1.0, true)
		5:
			for k in 3:
				draw_arc(c + Vector2(1.5 - k, -5 + k * 5), 3.0, PI * 1.1, PI * 2.4, 10, cor, 1.6, true)
				draw_line(c + Vector2(-7, -2.6 + k * 5), c + Vector2(3 - k, -2.6 + k * 5), cor, 1.6, true)
		6: draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 6), c + Vector2(-3, -4), c + Vector2(-0.5, -0.5), c + Vector2(3, -6.5), c + Vector2(8, 6)]), cor)


## Seis espaços só para consumíveis; a Poção de Vida fica no F. Embaixo, o ouro abre a loja.
func _draw_items() -> void:
	MenuVisual.painel(self, ITENS, COLOR_PANEL, COLOR_BORDER, 14.0)
	var itens: Array = GameState.inventory.filter(func(e: Dictionary) -> bool:
		return GameState.get_item_kind(e["item_id"]) == "consumable" and e["item_id"] != GameState.ITEM_HEALTH_POTION)
	for i in 6:
		var r := Rect2(ITENS.position + Vector2(7 + i % 3 * 32, 7 + i / 3 * 36), Vector2(30, 33))
		var item: String = itens[i]["item_id"] if i < itens.size() else ""
		MenuVisual.painel(self, r, Color("2a1c14"), COLOR_BORDER if item else Color(COLOR_BORDER, 0.35), 7.0)
		if item:
			ItemVisuals.draw_item(self, r.grow(-3), item)
			MenuVisual.texto(self, Rect2(r.end - Vector2(20, 15), Vector2(18, 14)), str(itens[i].get("quantity", 1)), 11, COLOR_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	MenuVisual.painel(self, GOLD_BUTTON_RECT, Color("2a1c14"), COLOR_GOLD.darkened(0.3), 9.0)
	ItemVisuals.draw_item(self, Rect2(GOLD_BUTTON_RECT.position + Vector2(4, 1), Vector2(16, 16)), GameState.ITEM_COIN)
	MenuVisual.texto(self, GOLD_BUTTON_RECT.grow_individual(-24, 0, -20, 0), str(GameState.gold_score), 12, COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	if terrain != null:
		MenuVisual.tecla(self, Rect2(GOLD_BUTTON_RECT.end - Vector2(18, 16), Vector2(15, 14)), "P")


## Seta sobre o retrato e, aberta, as quatro peças vestidas. C ou clique abre e fecha.
func _draw_armor() -> void:
	MenuVisual.painel(self, SETA, COLOR_PANEL, COLOR_BORDER, 7.0)
	var meio := SETA.position + Vector2(13, 7.5)
	var ponta := lerpf(-3.0, 3.0, abertura) # para cima recolhido, para baixo aberto
	draw_polyline(PackedVector2Array([meio + Vector2(-5, -ponta), meio + Vector2(0, ponta), meio + Vector2(5, -ponta)]), COLOR_GOLD, 2.0, true)
	MenuVisual.tecla(self, Rect2(SETA.position + Vector2(24, 1), Vector2(14, 13)), "C")
	if abertura <= 0.0:
		return
	var altura := ARMADURA.size.y * abertura
	var caixa := Rect2(ARMADURA.position.x, ARMADURA.end.y - altura, ARMADURA.size.x, altura)
	MenuVisual.painel(self, caixa, COLOR_PANEL, COLOR_BORDER, 12.0)
	if abertura < 1.0:
		return
	MenuVisual.texto(self, Rect2(caixa.position + Vector2(10, 4), Vector2(80, 16)), "Armadura", 11, COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	MenuVisual.texto(self, Rect2(caixa.position + Vector2(56, 4), Vector2(70, 16)), "Defesa %d" % GameState.get_defense_points(), 10, COLOR_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in GameState.ARMOR_SLOTS.size():
		var slot: String = GameState.ARMOR_SLOTS[i]
		var item: String = GameState.get_equipped_item(slot)
		var r := Rect2(caixa.position + Vector2(8, 22 + i * 28), Vector2(26, 26))
		MenuVisual.painel(self, r, Color("2a1c14"), COLOR_BORDER if item else Color(COLOR_BORDER, 0.35), 6.0)
		if item:
			ItemVisuals.draw_item(self, r.grow(-1), item)
		MenuVisual.texto(self, Rect2(r.end.x + 8, r.position.y, 54, 26), PECAS[slot], 11, COLOR_TEXT if item else COLOR_MUTED_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
		MenuVisual.texto(self, Rect2(r.end.x + 50, r.position.y, 42, 26), "+%d" % GameState.get_item_definition(item)["defense"] if item else "vazio", 11, COLOR_MAGIC if item else Color(COLOR_MUTED_TEXT, 0.6), HORIZONTAL_ALIGNMENT_RIGHT)


## Na exploração, o mapa anda com o jogador no centro; a porta fica presa à borda quando está longe.
func _draw_minimap() -> void:
	MenuVisual.painel(self, MAPA.grow(4), COLOR_PANEL, COLOR_BORDER, 14.0, 2)
	if terrain == null:
		var atlas := HUD_CONTENT_ATLAS.get_size()
		MenuVisual.imagem(self, MAPA, HUD_CONTENT_ATLAS, Rect2(CONTENT_MAP.position / atlas, CONTENT_MAP.size / atlas))
		return
	var alcance := Vector2.ONE * MAPA_CELULAS / terrain.get_size()
	MenuVisual.imagem(self, MAPA, terrain, Rect2(player_uv - alcance, alcance * 2.0))
	var centro := MAPA.get_center()
	var porta := centro + ((entrance_uv - player_uv) / alcance).clamp(Vector2.ONE * -0.84, Vector2.ONE * 0.84) * MAPA.size * 0.5
	MenuVisual.painel(self, Rect2(porta - Vector2(6, 7), Vector2(12, 14)), COLOR_GOLD, Color("301a10"), 4.0, 2)
	var side := facing.orthogonal()
	draw_circle(centro, 8, Color("241712"))
	draw_colored_polygon(PackedVector2Array([centro + facing * 8, centro - facing * 5 + side * 5, centro - facing * 2, centro - facing * 5 - side * 5]), COLOR_MAGIC)
