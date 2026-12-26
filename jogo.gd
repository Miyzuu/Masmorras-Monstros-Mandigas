extends "res://scripts/exploration.gd"
## Regras da exploração do jogo 2D (combate, Capanga, espólio, menus, HUD, saves) rodando sobre o mapa 3D.
## As posições continuam nas coordenadas do 2D; aqui elas só são convertidas para o chão 3D e de volta.

const METRO := 1.25 / 35.777 # metros por pixel do 2D: uma célula tem 1,25 m e 35,777 px
const RITMO := 0.63 # a corrida 3D (3,08 m/s) é mais lenta que o andar do 2D (4,89 m/s): o Capanga segue a proporção
const ALTURA := 1.95 # m do chão ao texto sobre a cabeça
var mapa: Node3D
var capanga: Sprite3D # sem modelo 3D ainda: usa o desenho do 2D
var corpo_capanga: StaticBody3D
var clarao: OmniLight3D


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
	mostra_capanga()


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
	super(delta)
	mostra_capanga()


func _process(_delta: float) -> void:
	queue_redraw()


func mostra_capanga() -> void:
	var lugar := para_3d(capanga_anchor.position)
	var olho: Vector3 = mapa.camera.global_basis.x
	var foi := (lugar - capanga.position).dot(olho)
	if absf(foi) > 0.002:
		capanga.flip_h = foi < 0.0
	capanga.position = lugar
	capanga.visible = capanga_active
	capanga.region_rect = _character_sprite_region(CAPANGA_ATLAS_ROW, capanga_animation_state, capanga_animation_frame)
	# o desenho não recebe luz: escurece junto com o ambiente
	var claro := Color.WHITE.lerp(Color(0.34, 0.38, 0.55), smoothstep(0.1, -0.3, mapa.ceu.rumo(Relogio.hora).y))
	capanga.modulate = Color(1.0, 0.45, 0.35) if capanga_hit_flash_remaining > 0.0 else claro
	corpo_capanga.position = lugar
	corpo_capanga.process_mode = Node.PROCESS_MODE_INHERIT if capanga_active else Node.PROCESS_MODE_DISABLED


func _move_capanga_toward(target_cell: Vector2i, speed: float, delta: float) -> void:
	super(target_cell, speed * RITMO, delta)


func _attempt_auto_attack(hit_roll: float = -1.0, critical_roll: float = -1.0) -> bool:
	var alvo := para_3d(capanga_anchor.position)
	var atacou := super(hit_roll, critical_roll)
	if atacou:
		mapa.ataca(alvo, current_weapon == Weapon.KNIFE)
	return atacou


func _emit_rifle_muzzle_flash() -> void:
	var frente := Vector3(sin(mapa.hero.rotation.y), 0, cos(mapa.hero.rotation.y))
	clarao.position = mapa.hero.position + Vector3(0, 1.3, 0) + frente * 0.7
	clarao.light_energy = 3.0
	create_tween().tween_property(clarao, "light_energy", 0.0, 0.12)


func _set_destination(_clicked_world_position: Vector2) -> void:
	mapa.clica(get_viewport().get_mouse_position())


func _handle_player_defeat() -> void:
	super()
	mapa.leva_para(para_3d(player_anchor.position))


func apply_camera_settings() -> void:
	super()
	mapa.isometrica = SaveManager.camera_mode == "isometrica"


func _should_draw_enemy_indicator() -> bool:
	return capanga_active and not mapa.camera.is_position_behind(para_3d(capanga_anchor.position))


## Desenha na tela, por cima do 3D, o que o 2D desenhava no mundo.
func _draw() -> void:
	if _should_draw_enemy_indicator():
		draw_set_transform(na_tela(capanga_anchor.position, ALTURA) - capanga_anchor.position.round() + Vector2(0, 48))
		_draw_enemy_indicator()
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
