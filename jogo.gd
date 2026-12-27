extends "res://scripts/exploration.gd"
## Regras da exploração do jogo 2D (combate, Capanga, espólio, menus, HUD, saves) rodando sobre o mapa 3D.
## As posições continuam nas coordenadas do 2D; aqui elas só são convertidas para o chão 3D e de volta.

const METRO := 1.25 / 35.777 # metros por pixel do 2D: uma célula tem 1,25 m e 35,777 px
const RITMO := 0.63 # a corrida 3D (3,08 m/s) é mais lenta que o andar do 2D (4,89 m/s): o Capanga segue a proporção
const Audio := preload("res://scripts/audio_manager.gd")
# sons que saem do Capanga. Os do Lampião e o do tiro que acerta ficam no centro: este é curto e sumiria de longe
const DO_CAPANGA := {"peixeira_hit": Audio.PEIXEIRA_HIT_VOLUME_DB, "critical_hit": Audio.CRITICAL_HIT_VOLUME_DB, "corpo_caindo_morte": Audio.ENEMY_DEATH_VOLUME_DB}
const ALTURA := 1.95 # m do chão ao texto sobre a cabeça
var mapa: Node3D
var capanga: Sprite3D # sem modelo 3D ainda: usa o desenho do 2D
var corpo_capanga: StaticBody3D
var clarao: OmniLight3D
var capanga_lugar := Vector3.ZERO
var elemental := false # dano de mandinga: sem sangue nem nova mandinga
var sem_defesa := false # fogo e veneno passam pela guarda e pela esquiva


static func para_3d(p: Vector2) -> Vector3:
	return Vector3(p.x / TILE_SIZE.x + p.y / TILE_SIZE.y, 0, p.y / TILE_SIZE.y - p.x / TILE_SIZE.x) * 1.25


static func para_2d(p: Vector3) -> Vector2:
	return Vector2(p.x - p.z, p.x + p.z) / 1.25 * HALF_TILE


func _ready() -> void:
	capanga = Sprite3D.new()
	capanga.texture = CHARACTER_ATLAS
	capanga.region_enabled = true
	capanga.pixel_size = 0.0315
	capanga.offset = Vector2(0, 28) # os pés ficam 4 px acima da borda do quadro
	capanga.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	capanga.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	capanga.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mapa.add_child(capanga)
	corpo_capanga = StaticBody3D.new()
	corpo_capanga.collision_layer = 2
	var forma := CollisionShape3D.new()
	forma.shape = CylinderShape3D.new()
	forma.shape.radius = 0.3
	forma.shape.height = 2.0
	forma.position.y = 1.0
	corpo_capanga.add_child(forma)
	mapa.add_child(corpo_capanga)
	clarao = OmniLight3D.new()
	clarao.light_color = Color("ffc070")
	clarao.omni_range = 5.0
	clarao.light_energy = 0.0
	mapa.add_child(clarao)
	super()
	camera.enabled = false
	player_anchor.visible = false
	capanga_anchor.visible = false
	realtime_hud.place_version(version_label)
	prepara_minimapa()
	mostra_capanga()
	GameState.inventory_changed.connect(mostra_potes)
	mostra_potes()
	inventory_ui.delegate_health_potion_use = true
	inventory_ui.health_potion_requested.connect(bebe_pocao)
	mapa.bebe.mudou.connect(mostra_potes)
	realtime_hud.retrato.rosto.veste(mapa.modelo) # o retrato e o corpo fazem a mesma cara
	mapa.bebe.gole.connect(AudioManager.play_health_potion)


## Um pote na cintura por Poção de Vida no inventário: 1 e 2 de um lado, 3 e 4 do outro.
func mostra_potes() -> void:
	var pocoes := GameState.get_item_count(GameState.ITEM_HEALTH_POTION)
	for i: int in [1, 2, 3, 4]:
		mapa.modelo.find_child("Pote_%d" % i, true, false).visible = mapa.bebe.aparece(i, pocoes)


## A cura é na hora; o gesto e o som vêm em seguida.
func bebe_pocao() -> void:
	var resultado := GameState.use_health_potion()
	if resultado["success"]:
		mapa.bebe.toma(GameState.get_item_count(GameState.ITEM_HEALTH_POTION))
		inventory_ui.inventory_changed.emit("Poção usada: +%d Vida" % resultado["healed"])


func prepara_minimapa() -> void:
	# A grade é fixa. Só o marcador e a direção da câmera mudam durante o jogo.
	var area: Rect2i = mapa.grade.region
	var imagem := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGB8)
	for y in area.size.y:
		for x in area.size.x:
			var cel := area.position + Vector2i(x, y)
			var cor := Color("bb8350") if (x + y * 3) % 5 else Color("b57b46")
			if mapa.grade.is_point_solid(cel):
				cor = Color("70482c")
			elif mapa.is_road(cel):
				cor = Color("efc184")
			imagem.set_pixel(x, y, cor)
	realtime_hud.terrain = ImageTexture.create_from_image(imagem)
	realtime_hud.entrance_uv = (Vector2(mapa.PORTA - area.position) + Vector2.ONE * 0.5) / Vector2(area.size)


func _setup_pathfinding() -> void:
	astar = mapa.grade # o terreno 3D inteiro é andável, não só a estrada


## Quem anda é o mapa 3D; ele chama isto depois de mover o corpo.
func _move_player(_delta: float) -> void:
	pass


func andou(ate: Vector3) -> void:
	var antes := player_anchor.position
	player_anchor.position = para_2d(ate)
	_emit_step_feedback(antes.distance_to(player_anchor.position))


func pode_andar() -> bool:
	return stun_remaining <= 0.0 and not tem_janela()


func tem_janela() -> bool:
	return get_tree().paused or _is_prompt_blocking() or scene_transitioning or god_mode_panel.is_panel_open()


func _physics_process(delta: float) -> void:
	if not get_tree().paused and not _is_prompt_blocking() and not scene_transitioning and not tem_janela():
		mapa.mandinga.passo(delta)
	super(delta)
	mostra_capanga()


func dano_elemental(quanto: int, cor: Color) -> void:
	elemental = true
	var quantos := combat_popups.size()
	_damage_capanga(quanto, false, false)
	elemental = false
	if combat_popups.size() > quantos:
		combat_popups[quantos]["color"] = cor.lightened(0.2)


func queima_lampiao(quanto: int) -> void:
	sem_defesa = true
	_damage_player(quanto)
	sem_defesa = false


## Travado não faz nada; cego, anda a esmo na ronda e não ataca.
func _advance_capanga_ai(delta: float) -> void:
	if mapa.mandinga.capanga_travado():
		return
	if mapa.mandinga.capanga_cego() and capanga_active:
		_advance_capanga_patrol(delta)
		return
	super(delta)


func _advance_capanga_attack(delta: float) -> void:
	if mapa.mandinga.capanga_travado() or mapa.mandinga.capanga_cego():
		heavy_warning_active = false
		heavy_warning_remaining = 0.0
		capanga_attack_cooldown = maxf(capanga_attack_cooldown, CAPANGA_ATTACK_INTERVAL * 0.5)
		return
	super(delta)


func _update_hud() -> void:
	super()
	if realtime_hud != null:
		realtime_hud.mana = floori(GameState.mana)
		realtime_hud.mana_max = int(GameState.MANA_MAX)
		realtime_hud.elemento = mapa.mandinga.escolhido if mapa.mandinga else 0


func _process(_delta: float) -> void:
	var rosto = realtime_hud.retrato.rosto
	if mapa.bebe.na_boca():
		rosto.bebendo = 0.1
	rosto.mirando = mapa.combate.mirando
	rosto.atacando = maxf(rosto.atacando, 0.1 if mapa.combate.defendendo else 0.4 - mapa.combate.golpe)
	var area := Rect2(mapa.grade.region)
	var p: Vector3 = mapa.hero.position
	var rumo: Vector3 = -mapa.camera.global_basis.z
	var uv: Vector2 = (Vector2(p.x, p.z) / mapa.CELULA - area.position + Vector2.ONE * 0.5) / area.size
	realtime_hud.set_map_marker(uv, Vector2(rumo.x, rumo.z).normalized())
	queue_redraw()


func mostra_capanga() -> void:
	var lugar := para_3d(capanga_anchor.position)
	var olho: Vector3 = mapa.camera.global_basis.x
	var foi := (lugar - capanga_lugar).dot(olho)
	if absf(foi) > 0.002:
		capanga.flip_h = foi < 0.0
	capanga_lugar = lugar
	# o golpe empurra o desenho dele para trás; o corpo e as regras não saem do lugar
	var tranco := maxf(capanga_hit_flash_remaining, 0.0) / HIT_FLASH_DURATION
	capanga.position = lugar + (lugar - mapa.hero.position).normalized() * 0.14 * tranco
	capanga.visible = capanga_active
	capanga.region_rect = _character_sprite_region(CAPANGA_ATLAS_ROW, capanga_animation_state, capanga_animation_frame)
	# o desenho não recebe luz: escurece junto com o ambiente
	var claro := Color.WHITE.lerp(Color(0.34, 0.38, 0.55), smoothstep(0.1, -0.3, mapa.ceu.rumo(Relogio.hora).y))
	var estado: int = mapa.mandinga.capanga_estado() if mapa.mandinga else 0
	if estado:
		claro *= Color.WHITE.lerp(mapa.mandinga.CORES[estado], 0.55)
	capanga.modulate = Color(1.0, 0.45, 0.35) if capanga_hit_flash_remaining > 0.0 else claro
	corpo_capanga.position = lugar
	corpo_capanga.process_mode = Node.PROCESS_MODE_INHERIT if capanga_active else Node.PROCESS_MODE_DISABLED


func _move_capanga_toward(target_cell: Vector2i, speed: float, delta: float) -> void:
	super(target_cell, speed * RITMO * mapa.mandinga.capanga_ritmo(), delta)


func _attempt_auto_attack(hit_roll: float = -1.0, critical_roll: float = -1.0) -> bool:
	if not mapa.em_iso:
		return false # em terceira pessoa quem ataca é o clique: combate.gd
	var alvo := para_3d(capanga_anchor.position)
	var atacou := super(hit_roll, critical_roll)
	if atacou:
		realtime_hud.retrato.rosto.atacando = 0.45
		mapa.ataca(alvo, current_weapon == Weapon.KNIFE)
	return atacou


## O golpe ou tiro do clique, com as regras do 2D.
func golpeia(hit_roll := -1.0, critical_roll := -1.0) -> bool:
	return super._attempt_auto_attack(hit_roll, critical_roll)


func _attack_range() -> int:
	return 99 if mapa.combate.mirando else super()


func _damage_player(amount: int) -> bool:
	if not sem_defesa and mapa.combate.segura():
		last_player_damage_taken = 0
		return false
	var peito: Vector3 = mapa.hero.position + Vector3(0, 1.25, 0) # antes: se ele cair, volta para o começo
	var caiu := super(amount)
	if last_player_damage_taken > 0 and not sem_defesa:
		mapa.impacto.estoura("sangue", peito + peito.direction_to(capanga_lugar + Vector3(0, 1.25, 0)) * 0.25, Vector3.UP)
	return caiu


func _damage_capanga(amount: int, critical: bool, play_impact_audio := true, instant_kill := false) -> void:
	if capanga_active and not elemental:
		mapa.impacto.fere(critical or instant_kill)
	super(amount, critical, play_impact_audio, instant_kill)
	if not elemental:
		mapa.mandinga.na_arma()


func _defeat_capanga() -> void:
	if capanga_active:
		mapa.impacto.estoura("terra", capanga_lugar, Vector3.UP, 1.4)
	super()


func _play_audio(sound_name: String) -> void:
	var arquivo: String = {"critical": "critical_hit", "enemy_death": "corpo_caindo_morte"}.get(sound_name, sound_name)
	if arquivo == "parry": # aparo do ataque pesado com Espaço
		AudioManager.play_sfx("aparo", 1.0, -2.0)
		mapa.armas.choque = 1.0
		mapa.impacto.apara()
	elif DO_CAPANGA.has(arquivo):
		AudioManager.play_sfx_3d(arquivo, capanga_lugar + Vector3(0, 1.2, 0), randf_range(0.95, 1.05), DO_CAPANGA[arquivo])
	else:
		super(sound_name)


## Em terceira pessoa o botão esquerdo ataca; o direito é lido em combate.gd.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and pode_andar():
		if event.keycode >= KEY_1 and event.keycode <= KEY_6:
			mapa.mandinga.escolhe(event.keycode - KEY_0)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_G:
			mapa.mandinga.lanca()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and mapa.combate.ativo():
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			mapa.combate.ataca()
		get_viewport().set_input_as_handled()
		return
	super(event)


func _emit_rifle_muzzle_flash() -> void:
	var frente: Vector3 = mapa.impacto.frente()
	mapa.armas.tiro()
	clarao.position = mapa.hero.position + Vector3(0, 1.3, 0) + frente * 0.9
	clarao.light_energy = 3.0
	create_tween().tween_property(clarao, "light_energy", 0.0, 0.12)
	mapa.impacto.estoura("fumaca", mapa.armas.boca() if mapa.combate.mira > 0.9 else clarao.position, frente)
	bala_perdida.call_deferred(capanga_hp) # só depois das regras se sabe se feriu


func bala_perdida(vida_antes: float) -> void:
	if capanga_hp == vida_antes:
		mapa.impacto.bala()


func _set_destination(_clicked_world_position: Vector2) -> void:
	mapa.clica(get_viewport().get_mouse_position())


func _handle_player_defeat() -> void:
	super()
	Elementos.limpa(mapa.mandinga.LAMPIAO) # senão renasce queimando
	mapa.leva_para(para_3d(player_anchor.position))


func apply_camera_settings() -> void:
	super()
	mapa.isometrica = SaveManager.camera_mode == "isometrica"


func _should_draw_enemy_indicator() -> bool:
	return capanga_active and not mapa.camera.is_position_behind(para_3d(capanga_anchor.position))


## Desenha na tela, por cima do 3D, o que o 2D desenhava no mundo.
func _draw() -> void:
	if _should_draw_enemy_indicator():
		var cabeca := na_tela(capanga_anchor.position, ALTURA)
		var topo := cabeca - Vector2(0, 32)
		# Perto da borda superior, coloca o nome sob os pés, fora dos painéis.
		if topo.y < 58 and cabeca.y >= 0:
			topo.y = maxf(58, na_tela(capanga_anchor.position, 0).y + 4)
		draw_set_transform(topo - capanga_anchor.position.round() + Vector2(0, 80))
		_draw_enemy_indicator()
		var estado: int = mapa.mandinga.capanga_estado()
		if estado:
			_draw_outlined_centered_text(MenuVisual.NUMERO, capanga_anchor.position.round() + Vector2(-80, -86), mapa.mandinga.NOMES[estado].to_upper(), 9)
	var drops := ground_drops
	for d in drops:
		if solta(d["position"], 0.0, Vector2.ZERO):
			ground_drops = [d]
			_draw_ground_drops()
	ground_drops = drops
	var textos := combat_popups
	for t in textos:
		if solta(t["position"], ALTURA, Vector2(0, 18)):
			combat_popups = [t]
			_draw_combat_popups()
	combat_popups = textos
	if heavy_warning_active and solta(player_anchor.position, ALTURA, Vector2(0, 50)):
		draw_string(ThemeDB.fallback_font, player_anchor.position + Vector2(-20.0, -58.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 28, COLOR_ALERT)
	draw_set_transform(Vector2.ZERO)
	if mapa.combate.mira > 0.9:
		var meio := get_viewport_rect().size / 2.0
		for lado: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			draw_line(meio + lado * 7.0, meio + lado * 13.0, Color(0, 0, 0, 0.6), 3.0)
			draw_line(meio + lado * 7.0, meio + lado * 13.0, Color("fff2d6"), 1.0)
	if not mapa.route.is_empty() and not mapa.camera.is_position_behind(mapa.route[-1]):
		draw_arc(mapa.camera.unproject_position(mapa.route[-1]), 9.0, 0.0, TAU, 24, COLOR_MAGIC, 2.0, true)


func na_tela(p: Vector2, altura: float) -> Vector2:
	return mapa.camera.unproject_position(para_3d(p) + Vector3(0, altura, 0))


## Leva o ponto p do 2D para o lugar dele na tela; falso se estiver atrás da câmera.
func solta(p: Vector2, altura: float, folga: Vector2) -> bool:
	if mapa.camera.is_position_behind(para_3d(p)):
		return false
	draw_set_transform(na_tela(p, altura) - p + folga)
	return true
