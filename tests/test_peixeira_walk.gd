extends SceneTree

const ATLAS_PATH := "res://assets/art/characters/animations/heroi_peixeira_walk_8dir_8f_128.png"
const ATLAS_SHA256 := "8db79f09a291786cc9e592b293473dd14b5ab363cd6f4c122b0b5d3311a1dedb"
const DIRECTIONS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const DIRECTION_VECTORS := [Vector2.UP, Vector2(1, -1), Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector2(-1, 1), Vector2.LEFT, Vector2(-1, -1)]
const WEAPON_RIFLE := 0
const WEAPON_KNIFE := 1
const IDLE_FRAME := 2

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var atlas := load(ATLAS_PATH) as Texture2D
	_expect(atlas != null and atlas.get_size() == Vector2(1024.0, 1024.0), "O atlas v2 da Peixeira deve carregar em 1024x1024.")
	_expect(FileAccess.get_sha256(ATLAS_PATH) == ATLAS_SHA256, "O atlas v2 deve manter o SHA-256 aprovado.")
	_expect(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", -1)) == 0, "O projeto deve preservar filtro nearest.")
	if atlas != null:
		_test_atlas_bounds(atlas.get_image())

	for scene_case in [
		["res://scenes/exploration.tscn", "exploração", Vector2i(1, 10)],
		["res://scenes/dungeon.tscn", "masmorra", Vector2i(2, 10)],
	]:
		var packed := load(scene_case[0]) as PackedScene
		_expect(packed != null, "A cena de %s deve carregar." % scene_case[1])
		if packed == null:
			continue
		var controller := packed.instantiate()
		root.add_child(controller)
		controller.set_physics_process(false)
		await process_frame
		_test_controller(controller, scene_case[1], scene_case[2])
		controller.queue_free()
		await process_frame

	_finish()


func _test_atlas_bounds(image: Image) -> void:
	_expect(image != null and image.get_size() == Vector2i(1024, 1024), "A imagem importada deve manter 8x8 células-fonte de 128 px.")
	if image == null:
		return
	for row in range(8):
		for frame in range(8):
			var used := image.get_region(Rect2i(frame * 128, row * 128, 128, 128)).get_used_rect()
			_expect(used.has_area(), "Cada célula da Peixeira deve conter um frame visível.")
			_expect(used.position.x > 0 and used.position.y > 0 and used.end.x < 128 and used.end.y < 128, "Nenhum frame pode tocar os limites da célula-fonte.")
			_expect(used.end.y >= 121, "Cada frame deve alcançar o pivô-fonte de pés y=120.")


func _test_controller(controller: Node, context: String, start_cell: Vector2i) -> void:
	var constants: Dictionary = controller.get_script().get_script_constant_map()
	_expect(int(constants.get("PLAYER_KNIFE_FRAME_COUNT", 0)) == 8, "A Peixeira deve usar 8 frames na %s." % context)
	_expect(is_equal_approx(float(constants.get("PLAYER_KNIFE_WALK_FPS", 0.0)), 10.0), "A Peixeira deve caminhar a 10 FPS na %s." % context)
	_expect(constants.get("PLAYER_KNIFE_SOURCE_FRAME_SIZE", Vector2.ZERO) == Vector2(128.0, 128.0), "A célula-fonte deve permanecer 128x128 na %s." % context)
	_expect(constants.get("PLAYER_KNIFE_SOURCE_FOOT_ANCHOR", Vector2.ZERO) == Vector2(64.0, 120.0), "O pivô-fonte deve permanecer em (64,120) na %s." % context)
	_expect(controller.call("_character_draw_rect", Vector2.ZERO) == Rect2(-32.0, -60.0, 64.0, 64.0), "O pivô deve permanecer em (32,60) na %s." % context)
	for row in range(DIRECTIONS.size()):
		_expect(controller.call("_direction_from_vector", DIRECTION_VECTORS[row], "SE") == DIRECTIONS[row], "O deslocamento deve selecionar %s imediatamente na %s." % [DIRECTIONS[row], context])
		for frame in range(8):
			_expect(
				controller.call("_player_knife_region", DIRECTIONS[row], frame) == Rect2(frame * 128.0, row * 128.0, 128.0, 128.0),
				"A direção %s deve selecionar sua linha e os 8 frames na %s." % [DIRECTIONS[row], context]
			)

	controller.set("capanga_active", false)
	controller.set("current_weapon", WEAPON_KNIFE)
	var player := controller.get_node("PlayerAnchor") as Node2D
	player.position = controller.call("_cell_to_world", start_cell)
	var previous_position := player.position
	var target_position: Vector2 = controller.call("_cell_to_world", start_cell + Vector2i.RIGHT)
	var moved := bool(controller.call("_move_player_with_input", 0.35, player.position.direction_to(target_position)))
	_expect(moved, "O comando deve produzir movimento real na %s." % context)
	_expect(player.position != previous_position, "A posição do Herói deve mudar na %s." % context)
	_expect(controller.call("_world_to_cell", player.position) != start_cell, "O Herói deve trocar de célula na %s." % context)
	controller.call("_update_player_animation", 0.11, previous_position)
	_expect(int(controller.get("player_knife_frame")) == 3, "O deslocamento real deve avançar a Peixeira deterministicamente na %s." % context)

	controller.call("_update_player_animation", 0.50, player.position)
	var idle_region: Rect2 = controller.call("_player_knife_region")
	controller.call("_update_player_animation", 0.50, player.position)
	_expect(int(controller.get("player_knife_frame")) == IDLE_FRAME, "Parado, a Peixeira deve congelar no frame de repouso na %s." % context)
	_expect(controller.call("_player_knife_region") == idle_region, "O repouso não pode pulsar na %s." % context)
	var hit_flash := controller.get_node_or_null("PlayerAnchor/HitFlash") as Sprite2D
	if hit_flash != null:
		controller.set("player_hit_flash_remaining", 0.1)
		controller.call("_update_hit_flash_overlays")
		_expect(hit_flash.scale == Vector2(0.5, 0.5) and hit_flash.offset == Vector2(-64.0, -120.0), "O flash v2 deve preservar tamanho e pivô lógicos na %s." % context)

	controller.set("current_weapon", WEAPON_RIFLE)
	controller.set("weapon_switch_cooldown", 0.0)
	controller.call("_update_player_knife_animation", 0.10, true)
	var tracked_frame := int(controller.get("player_knife_frame"))
	_expect(bool(controller.call("_toggle_weapon")), "Q deve trocar do Rifle para a Peixeira na %s." % context)
	_expect(int(controller.get("current_weapon")) == WEAPON_KNIFE and int(controller.get("player_knife_frame")) == tracked_frame, "Voltar à Peixeira deve preservar ritmo e frame na %s." % context)
	controller.set("weapon_switch_cooldown", 0.0)
	_expect(bool(controller.call("_toggle_weapon")), "Q deve voltar ao Rifle na %s." % context)
	var rifle_texture := controller.call("_player_rifle_texture") as Texture2D
	_expect(rifle_texture != null and rifle_texture.resource_path.contains("/directional/rifle/heroi_rifle_"), "O Rifle deve manter o atlas direcional atual na %s." % context)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	if failures.is_empty():
		print("TESTE_PEIXEIRA_CAMINHADA_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)
