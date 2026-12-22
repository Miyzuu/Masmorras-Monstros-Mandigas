extends Node2D

const PauseMenuScript = preload("res://scripts/pause_menu.gd")
const InventoryUIScript = preload("res://scripts/inventory_ui.gd")
const ItemVisualsScript = preload("res://scripts/item_visuals.gd")
const GodModePanelScript = preload("res://scripts/god_mode_panel.gd")
const TutorialOverlayScript = preload("res://scripts/tutorial_overlay.gd")

enum Weapon {
	RIFLE,
	KNIFE,
}

enum EnemyState {
	PATROL,
	CHASE,
	RETURN,
}

enum EnemyVisual {
	ATLAS,
	LOBO_PLACEHOLDER,
	RASGA_PLACEHOLDER,
}

const MAP_SIZE := Vector2i(16, 12)
const TILE_SIZE := Vector2(64.0, 32.0)
const HALF_TILE := TILE_SIZE * 0.5
const PLAYER_SPEED := 140.0
const PLAYER_COLLISION_STEP := 4.0
const PLAYER_MAX_HP := 100
const CLOSE_ZOOM := Vector2(1.25, 1.25)
const MIN_CAMERA_ZOOM := 1.0
const MAX_CAMERA_ZOOM := 1.25
const CAMERA_ZOOM_STEP := 0.05
const CAMERA_ZOOM_TIME := 0.12
const CAMERA_FOLLOW_SPEED := 8.0
const CAMERA_TRANSITION_TIME := 0.28
const FADE_DURATION := 0.5
const EXPLORATION_SCENE := "res://scenes/exploration.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const BOSS_SCENE := "res://scenes/main.tscn"
const TITLE_MENU_SCENE := "res://scenes/title_menu.tscn"
const CHARACTER_ATLAS: Texture2D = preload("res://assets/art/characters/animations/personagens_completo_se_animacoes_640x256_16c.png")
const PLAYER_KNIFE_ATLAS: Texture2D = preload("res://assets/art/characters/animations/heroi_peixeira_walk_8dir_8f_128.png")
const PLAYER_RIFLE_TEXTURES := {
	"N": preload("res://assets/art/characters/directional/rifle/heroi_rifle_N_128.png"),
	"NE": preload("res://assets/art/characters/directional/rifle/heroi_rifle_NE_128.png"),
	"E": preload("res://assets/art/characters/directional/rifle/heroi_rifle_E_128.png"),
	"SE": preload("res://assets/art/characters/directional/rifle/heroi_rifle_SE_128.png"),
	"S": preload("res://assets/art/characters/directional/rifle/heroi_rifle_S_128.png"),
	"SW": preload("res://assets/art/characters/directional/rifle/heroi_rifle_SW_128.png"),
	"W": preload("res://assets/art/characters/directional/rifle/heroi_rifle_W_128.png"),
	"NW": preload("res://assets/art/characters/directional/rifle/heroi_rifle_NW_128.png"),
}
const PLAYER_DIRECTION_KEYS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const PLAYER_KNIFE_DIRECTIONS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const DEFAULT_PLAYER_DIRECTION := "SE"
const CHARACTER_FRAME_SIZE := Vector2(64.0, 64.0)
const CHARACTER_FOOT_ANCHOR := Vector2(32.0, 60.0)
const PLAYER_KNIFE_SOURCE_FRAME_SIZE := Vector2(128.0, 128.0)
const PLAYER_KNIFE_SOURCE_FOOT_ANCHOR := Vector2(64.0, 120.0)
const CHARACTER_ATLAS_COLUMNS := 10
const CHARACTER_ATLAS_ROWS := 4
const PLAYER_RIFLE_ROW := 0
const CAPANGA_ATLAS_ROW := 1
const PLAYER_KNIFE_ROW := 2
const ANIMATION_IDLE := 0
const ANIMATION_WALK := 1
const IDLE_FIRST_COLUMN := 0
const IDLE_FRAME_COUNT := 4
const IDLE_FPS := 4.0
const WALK_FIRST_COLUMN := 4
const WALK_FRAME_COUNT := 6
const WALK_FPS := 10.0
const PLAYER_KNIFE_FRAME_COUNT := 8
const PLAYER_KNIFE_WALK_FPS := 10.0
const PLAYER_KNIFE_IDLE_FRAME := 2
const STEP_DISTANCE := 42.0

const RIFLE_STARTING_AMMO := 5
const RIFLE_RELOAD_DURATION := 1.5
const RIFLE_RANGE := 5
const RIFLE_INTERVAL := 1.2
const RIFLE_DAMAGE := 25
const RIFLE_CRITICAL_DAMAGE := 40
const RIFLE_HIT_CHANCE := 0.90
const KNIFE_RANGE := 1
const KNIFE_INTERVAL := 0.8
const KNIFE_DAMAGE := 20
const KNIFE_CRITICAL_DAMAGE := 30
const PLAYER_CRITICAL_CHANCE := 0.25
const WEAPON_SWITCH_COOLDOWN := 0.5

const FAILED_PARRY_STUN := 0.7
const DAMAGE_NUMBER_DURATION := 0.8
const PARRY_TEXT_DURATION := 0.5
const DAMAGE_BORDER_DURATION := 0.15
const HIT_FLASH_DURATION := 0.12
const ENEMY_PROJECTILE_HIT_RADIUS := 12.0
const ENEMY_PROJECTILE_SAMPLE_STEP := 8.0

const PLAYER_START := Vector2i(2, 10)
const EXIT_DOOR_CELL := Vector2i(0, 10)
const EXIT_INTERACTION_CELL := Vector2i(1, 10)
const BLOCKED_STAIRS_CELL := Vector2i(14, 1)

const ROOM_ID_ONE := "sala_01"
const ROOM_ID_TWO := "sala_02"
const ROOM_ID_THREE := "sala_03"
const ROOM_ID_FOUR := "sala_04"
const ENEMY_ID_CAPANGA := "capanga_encouracado"
const ENEMY_ID_LOBO := "lobo_guara_corrompido"
const ENEMY_ID_RASGA := "rasga_mortalha"

const ENEMY_PROFILES := {
	ENEMY_ID_CAPANGA: {
		"name": "Capanga",
		"max_hp": 150.0,
		"patrol_speed": 70.0,
		"chase_speed": 150.0,
		"detection_range": 6,
		"disengage_range": 10,
		"attack_range": 2,
		"attack_interval": 1.5,
		"basic_damage": 15,
		"has_heavy_attack": true,
		"heavy_damage": 30,
		"heavy_warning": 0.7,
		"regen_per_second": 5.0,
		"repath_interval": 0.2,
		"patrol_pause": 0.6,
		"minimum_combat_range": 0,
		"uses_projectile": false,
		"projectile_speed": 0.0,
		"visual": EnemyVisual.ATLAS,
		"atlas_row": CAPANGA_ATLAS_ROW,
	},
	ENEMY_ID_LOBO: {
		"name": "Lobo-guará corrompido",
		"max_hp": 70.0,
		"patrol_speed": 70.0,
		"chase_speed": 220.0,
		"detection_range": 6,
		"disengage_range": 10,
		"attack_range": 2,
		"attack_interval": 0.8,
		"basic_damage": 10,
		"has_heavy_attack": false,
		"heavy_damage": 0,
		"heavy_warning": 0.0,
		"regen_per_second": 0.0,
		"repath_interval": 0.2,
		"patrol_pause": 0.6,
		"minimum_combat_range": 0,
		"uses_projectile": false,
		"projectile_speed": 0.0,
		"visual": EnemyVisual.LOBO_PLACEHOLDER,
		"atlas_row": -1,
	},
	ENEMY_ID_RASGA: {
		"name": "Rasga-Mortalha",
		"max_hp": 60.0,
		"patrol_speed": 70.0,
		"chase_speed": 120.0,
		"detection_range": 6,
		"disengage_range": 10,
		"attack_range": 5,
		"attack_interval": 1.2,
		"basic_damage": 10,
		"has_heavy_attack": false,
		"heavy_damage": 0,
		"heavy_warning": 0.0,
		"regen_per_second": 0.0,
		"repath_interval": 0.2,
		"patrol_pause": 0.6,
		"minimum_combat_range": 3,
		"uses_projectile": true,
		"projectile_speed": 300.0,
		"visual": EnemyVisual.RASGA_PLACEHOLDER,
		"atlas_row": -1,
	},
}

const ROOM_PROFILES := {
	ROOM_ID_ONE: {
		"enemy_id": ENEMY_ID_CAPANGA,
		"patrol_cells": [
			Vector2i(7, 7),
			Vector2i(11, 4),
		],
		"obstacle_cells": [],
	},
	ROOM_ID_TWO: {
		"enemy_id": ENEMY_ID_LOBO,
		"patrol_cells": [
			Vector2i(7, 7),
			Vector2i(10, 4),
		],
		"obstacle_cells": [
			Vector2i(5, 8),
			Vector2i(5, 9),
			Vector2i(6, 9),
			Vector2i(8, 5),
			Vector2i(8, 6),
			Vector2i(9, 6),
			Vector2i(11, 2),
			Vector2i(11, 3),
			Vector2i(12, 3),
		],
	},
	ROOM_ID_THREE: {
		"enemy_id": ENEMY_ID_RASGA,
		"patrol_cells": [
			Vector2i(9, 5),
			Vector2i(12, 3),
		],
		"obstacle_cells": [
			Vector2i(5, 8),
			Vector2i(7, 6),
			Vector2i(9, 7),
			Vector2i(11, 4),
		],
	},
}

const COLOR_VOID := Color("0d0e12")
const COLOR_FLOOR_A := Color("6f675f")
const COLOR_FLOOR_B := Color("625b55")
const COLOR_WALL_A := Color("39383b")
const COLOR_WALL_B := Color("302f33")
const COLOR_TILE_LINE := Color("24252a")
const COLOR_WALL_EDGE := Color("8d8174")
const COLOR_DOOR_FRAME := Color("211d1b")
const COLOR_DOOR := Color("684a36")
const COLOR_STAIRS := Color("292b31")
const COLOR_STAIRS_EDGE := Color("a18f7b")
const COLOR_SEAL := Color("ab3c77")
const COLOR_ROUTE := Color(0.27, 0.84, 0.70, 0.45)
const COLOR_MAGIC := Color("44d6b3")
const COLOR_NORMAL_DAMAGE := Color("f2dfbd")
const COLOR_CRITICAL_DAMAGE := Color("df3328")
const COLOR_PLAYER_DAMAGE := Color("ef6a52")
const COLOR_HEALTH_BACKGROUND := Color("3b211b")
const COLOR_ENEMY_HEALTH := Color("d15a3f")
const COLOR_ALERT := Color("ed3128")
const COLOR_ROCK_TOP := Color("514d4b")
const COLOR_ROCK_SIDE := Color("302e30")
const COLOR_LOBO_BODY := Color("a75f38")
const COLOR_LOBO_DARK := Color("3c2924")
const COLOR_RASGA_BODY := Color("d8d1c5")
const COLOR_RASGA_DARK := Color("403846")
const COLOR_RASGA_PROJECTILE := Color("ba63ff")

@onready var player_anchor: Node2D = $PlayerAnchor
@onready var camera: Camera2D = $Camera2D
@onready var dust_particles: CPUParticles2D = $PlayerAnchor/DustParticles
@onready var title_label: Label = $Interface/TopPanel/Title
@onready var status_label: Label = $Interface/TopPanel/Status
@onready var hint_panel: ColorRect = $Interface/HintPanel
@onready var version_label: Label = $Interface/Version
@onready var health_fill: ColorRect = $Interface/StatusHUD/HealthBack/HealthFill
@onready var health_label: Label = $Interface/StatusHUD/HealthBack/HealthLabel
@onready var weapon_label: Label = $Interface/StatusHUD/WeaponLabel
@onready var realtime_hud: RealtimeHUD = $Interface/RealtimeHUD
@onready var exit_prompt: Control = $DialogLayer/ExitPrompt
@onready var exit_prompt_title: Label = $DialogLayer/ExitPrompt/Dialog/Title
@onready var exit_prompt_message: Label = $DialogLayer/ExitPrompt/Dialog/Message
@onready var exit_yes_button: Button = $DialogLayer/ExitPrompt/Dialog/YesButton
@onready var exit_no_button: Button = $DialogLayer/ExitPrompt/Dialog/NoButton
@onready var fade: ColorRect = $FadeLayer/Fade

var astar := AStarGrid2D.new()
var movement_path := PackedVector2Array()
var path_index := 0
var destination_marker := Vector2.ZERO
var has_destination := false
var step_distance_accumulator := 0.0
var player_animation_state := ANIMATION_IDLE
var player_animation_frame := 0
var player_animation_elapsed := 0.0
var player_facing_direction := DEFAULT_PLAYER_DIRECTION
var player_knife_frame := PLAYER_KNIFE_IDLE_FRAME
var player_knife_elapsed := float(PLAYER_KNIFE_IDLE_FRAME) / PLAYER_KNIFE_WALK_FPS
var capanga_anchor: Node2D
var capanga_animation_state := ANIMATION_IDLE
var capanga_animation_frame := 0
var capanga_animation_elapsed := 0.0
var overview_enabled := false
var camera_transitioning := false
var camera_tween: Tween
var zoom_tween: Tween
var fade_tween: Tween
var user_zoom_level := MAX_CAMERA_ZOOM

var player_hp: int:
	get:
		return GameState.player_hp
	set(value):
		GameState.set_player_hp(value)
var rifle_ammo: int:
	get:
		return GameState.rifle_ammo
	set(value):
		GameState.set_rifle_ammo(value)
var rifle_reserve_ammo: int:
	get:
		return GameState.rifle_reserve_ammo
	set(value):
		GameState.set_rifle_reserve_ammo(value)
var current_weapon: int:
	get:
		return GameState.current_weapon
	set(value):
		GameState.set_current_weapon(value)

var player_attack_cooldown := 0.0
var weapon_switch_cooldown := 0.0
var is_reloading := false
var reload_remaining := 0.0
var stun_remaining := 0.0
var skip_next_player_attack := false

var capanga_active := true
var capanga_hp := 0.0
var capanga_state := EnemyState.PATROL
var capanga_patrol_target_index := 1
var capanga_return_target_index := 0
var capanga_path := PackedVector2Array()
var capanga_path_index := 0
var capanga_repath_remaining := 0.0
var capanga_patrol_pause_remaining := 0.0
var capanga_attack_cooldown := 0.0
var capanga_basic_attack_count := 0
var heavy_warning_active := false
var heavy_warning_remaining := 0.0

var damage_border_remaining := 0.0
var player_hit_flash_remaining := 0.0
var capanga_hit_flash_remaining := 0.0
var last_player_damage_taken := 0
var combat_popups: Array[Dictionary] = []
var enemy_projectiles: Array[Dictionary] = []

var exit_prompt_visible := false
var defeat_prompt_visible := false
var exit_contact_latched := false
var stairs_contact_latched := false
var scene_transitioning := false
var exit_request_source := ""
var pause_menu
var inventory_ui: InventoryUI
var god_mode_panel
var tutorial_overlay: TutorialOverlay
var ground_drops: Array[Dictionary] = []
var dungeon_room_id: String:
	get:
		return GameState.get_current_dungeon_room_id()


func _ready() -> void:
	_setup_pause_menu()
	_setup_inventory_ui()
	_setup_tutorial()
	_setup_god_mode_panel()
	_refresh_room_title()
	capanga_anchor = Node2D.new()
	capanga_anchor.name = "RoomMobAnchor"
	add_child(capanga_anchor)
	_reset_room_enemy()
	_setup_pathfinding()
	player_anchor.position = _cell_to_world(PLAYER_START)
	camera.position = player_anchor.position
	add_to_group("camera_settings")
	apply_camera_settings()
	version_label.text = str(ProjectSettings.get_setting("application/config/version", "V.0.0.0"))
	version_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version_label.offset_left = -88.0
	version_label.offset_top = -28.0
	version_label.offset_right = -8.0
	version_label.offset_bottom = -8.0
	status_label.get_parent().visible = false
	hint_panel.visible = false
	exit_prompt.visible = false
	_restore_exit_prompt_text()
	exit_yes_button.pressed.connect(_confirm_dungeon_exit)
	exit_no_button.pressed.connect(_cancel_dungeon_exit)
	scene_transitioning = true
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	fade.modulate.a = 1.0
	fade_tween = create_tween()
	fade_tween.tween_property(fade, "modulate:a", 0.0, FADE_DURATION)
	fade_tween.finished.connect(_finish_entry_fade, CONNECT_ONE_SHOT)
	if capanga_active:
		_update_status("%s — derrote o %s." % [_room_label(), _enemy_name()])
	else:
		_update_status("%s concluída — a escada está liberada." % _room_label())
	_update_hud()
	queue_redraw()


func _setup_pause_menu() -> void:
	var pause_layer := CanvasLayer.new()
	pause_layer.name = "PauseLayer"
	pause_layer.layer = 200
	add_child(pause_layer)
	pause_menu = PauseMenuScript.new()
	pause_menu.name = "PauseMenu"
	pause_layer.add_child(pause_menu)
	pause_menu.configure(true, Callable(self, "_can_open_pause_menu"))
	pause_menu.dungeon_exit_requested.connect(_request_dungeon_exit.bind("Menu de pausa"))
	pause_menu.main_menu_requested.connect(_return_to_title_menu)


func _setup_inventory_ui() -> void:
	var inventory_layer := CanvasLayer.new()
	inventory_layer.name = "InventoryLayer"
	inventory_layer.layer = 210
	add_child(inventory_layer)
	inventory_ui = InventoryUIScript.new()
	inventory_ui.name = "InventoryUI"
	inventory_layer.add_child(inventory_ui)
	inventory_ui.configure(
		Callable(self, "_can_open_inventory"),
		false,
		true,
		Callable(realtime_hud, "get_level_button_rect")
	)
	inventory_ui.inventory_changed.connect(_on_inventory_action)
	inventory_ui.progression_changed.connect(_on_inventory_action)


func _setup_tutorial() -> void:
	var tutorial_layer := CanvasLayer.new()
	tutorial_layer.name = "TutorialLayer"
	tutorial_layer.layer = 180
	add_child(tutorial_layer)
	tutorial_overlay = TutorialOverlayScript.new()
	tutorial_overlay.name = "TutorialOverlay"
	tutorial_layer.add_child(tutorial_overlay)
	tutorial_overlay.set_context("dungeon", Callable(self, "_can_zoom_camera"))


func _setup_god_mode_panel() -> void:
	if god_mode_panel != null:
		return
	god_mode_panel = GodModePanelScript.new()
	add_child(god_mode_panel)


func _can_open_pause_menu() -> bool:
	return (
		not scene_transitioning
		and not exit_prompt_visible
		and (inventory_ui == null or not inventory_ui.is_inventory_open())
	)


func _can_open_inventory() -> bool:
	return (
		not scene_transitioning
		and not exit_prompt_visible
		and (pause_menu == null or not pause_menu.is_menu_open())
	)


func _on_inventory_action(_message: String) -> void:
	_retry_ground_drops()
	SaveManager.save_active_slot()
	_update_hud()
	queue_redraw()


func _return_to_title_menu() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(TITLE_MENU_SCENE)


func _physics_process(delta: float) -> void:
	if exit_prompt_visible or scene_transitioning or (god_mode_panel != null and god_mode_panel.is_panel_open()):
		return

	_advance_realtime(delta)

	if not overview_enabled and not camera_transitioning:
		var follow_weight := 1.0 - exp(-CAMERA_FOLLOW_SPEED * delta)
		camera.position = camera.position.lerp(player_anchor.position, follow_weight)
	queue_redraw()


func _advance_realtime(
	delta: float,
	hit_roll: float = -1.0,
	critical_roll: float = -1.0
) -> void:
	_advance_timers(delta)
	_advance_ground_drops(delta)
	var player_previous_position := player_anchor.position
	if stun_remaining <= 0.0:
		_move_player(delta)
	_update_player_animation(delta, player_previous_position)
	if _check_exit_door_contact():
		_update_hud()
		queue_redraw()
		return
	_check_stairs_contact()

	var capanga_previous_position := capanga_anchor.position
	_advance_capanga_ai(delta)
	_update_capanga_animation(delta, capanga_previous_position)
	_attempt_auto_attack(hit_roll, critical_roll)
	_advance_enemy_projectiles(delta)
	_advance_capanga_attack(delta)
	_update_hud()
	queue_redraw()


func _advance_timers(delta: float) -> void:
	player_attack_cooldown = maxf(0.0, player_attack_cooldown - delta)
	weapon_switch_cooldown = maxf(0.0, weapon_switch_cooldown - delta)
	stun_remaining = maxf(0.0, stun_remaining - delta)
	damage_border_remaining = maxf(0.0, damage_border_remaining - delta)
	player_hit_flash_remaining = maxf(0.0, player_hit_flash_remaining - delta)
	capanga_hit_flash_remaining = maxf(0.0, capanga_hit_flash_remaining - delta)

	if is_reloading:
		reload_remaining = maxf(0.0, reload_remaining - delta)
		if reload_remaining <= 0.0:
			_complete_reload()

	for index in range(combat_popups.size() - 1, -1, -1):
		var popup := combat_popups[index]
		popup["elapsed"] = float(popup["elapsed"]) + delta
		if float(popup["elapsed"]) >= float(popup["duration"]):
			combat_popups.remove_at(index)


func _update_player_animation(delta: float, previous_position: Vector2) -> void:
	var movement := player_anchor.position - previous_position
	player_facing_direction = _direction_from_vector(movement, player_facing_direction)
	_update_player_knife_animation(delta, not movement.is_zero_approx())
	var result := _next_character_animation(
		player_animation_state,
		player_animation_frame,
		player_animation_elapsed,
		not movement.is_zero_approx(),
		delta
	)
	player_animation_state = int(result["state"])
	player_animation_frame = int(result["frame"])
	player_animation_elapsed = float(result["elapsed"])


func _update_player_knife_animation(delta: float, moved: bool) -> void:
	if not moved:
		player_knife_frame = PLAYER_KNIFE_IDLE_FRAME
		player_knife_elapsed = float(PLAYER_KNIFE_IDLE_FRAME) / PLAYER_KNIFE_WALK_FPS
		return
	var cycle_duration := float(PLAYER_KNIFE_FRAME_COUNT) / PLAYER_KNIFE_WALK_FPS
	player_knife_elapsed = fmod(player_knife_elapsed + maxf(0.0, delta), cycle_duration)
	player_knife_frame = floori(player_knife_elapsed * PLAYER_KNIFE_WALK_FPS) % PLAYER_KNIFE_FRAME_COUNT


func _direction_from_vector(movement: Vector2, current_direction := DEFAULT_PLAYER_DIRECTION) -> String:
	if movement.is_zero_approx():
		return current_direction
	var octant := posmod(roundi(movement.angle() / (PI * 0.25)), PLAYER_DIRECTION_KEYS.size())
	return String(PLAYER_DIRECTION_KEYS[octant])


func _player_rifle_texture() -> Texture2D:
	return PLAYER_RIFLE_TEXTURES.get(
		player_facing_direction,
		PLAYER_RIFLE_TEXTURES[DEFAULT_PLAYER_DIRECTION]
	) as Texture2D


func _player_knife_region(direction := player_facing_direction, frame := player_knife_frame) -> Rect2:
	var row := PLAYER_KNIFE_DIRECTIONS.find(direction)
	if row < 0:
		row = PLAYER_KNIFE_DIRECTIONS.find(DEFAULT_PLAYER_DIRECTION)
	return Rect2(
		float(posmod(frame, PLAYER_KNIFE_FRAME_COUNT)) * PLAYER_KNIFE_SOURCE_FRAME_SIZE.x,
		float(row) * PLAYER_KNIFE_SOURCE_FRAME_SIZE.y,
		PLAYER_KNIFE_SOURCE_FRAME_SIZE.x,
		PLAYER_KNIFE_SOURCE_FRAME_SIZE.y
	)


func _update_capanga_animation(delta: float, previous_position: Vector2) -> void:
	var result := _next_character_animation(
		capanga_animation_state,
		capanga_animation_frame,
		capanga_animation_elapsed,
		capanga_active and not capanga_anchor.position.is_equal_approx(previous_position),
		delta
	)
	capanga_animation_state = int(result["state"])
	capanga_animation_frame = int(result["frame"])
	capanga_animation_elapsed = float(result["elapsed"])


func _next_character_animation(
	current_state: int,
	current_frame: int,
	current_elapsed: float,
	moved: bool,
	delta: float
) -> Dictionary:
	var target_state := ANIMATION_WALK if moved else ANIMATION_IDLE
	if current_state != target_state:
		return {
			"state": target_state,
			"frame": 0,
			"elapsed": 0.0,
		}

	var frame_count := WALK_FRAME_COUNT if target_state == ANIMATION_WALK else IDLE_FRAME_COUNT
	var frames_per_second := WALK_FPS if target_state == ANIMATION_WALK else IDLE_FPS
	var frame_duration := 1.0 / frames_per_second
	var next_elapsed := maxf(0.0, current_elapsed) + maxf(0.0, delta)
	var frames_advanced := floori(next_elapsed / frame_duration)
	if frames_advanced > 0:
		next_elapsed = fmod(next_elapsed, frame_duration)

	return {
		"state": target_state,
		"frame": (current_frame + frames_advanced) % frame_count,
		"elapsed": next_elapsed,
	}


func _reset_player_animation_to_idle() -> void:
	player_animation_state = ANIMATION_IDLE
	player_animation_frame = 0
	player_animation_elapsed = 0.0
	player_knife_frame = PLAYER_KNIFE_IDLE_FRAME
	player_knife_elapsed = float(PLAYER_KNIFE_IDLE_FRAME) / PLAYER_KNIFE_WALK_FPS
	capanga_animation_state = ANIMATION_IDLE
	capanga_animation_frame = 0
	capanga_animation_elapsed = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if god_mode_panel != null and god_mode_panel.is_panel_open():
		get_viewport().set_input_as_handled()
		return
	if scene_transitioning:
		get_viewport().set_input_as_handled()
		return

	if exit_prompt_visible:
		if event is InputEventKey and event.pressed and not event.echo:
			if _handle_exit_prompt_key(event.keycode):
				get_viewport().set_input_as_handled()
				return
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			_toggle_overview()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_Q:
			_toggle_weapon()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_E:
			_attempt_lapada_seca()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_R:
			_start_reload()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_SPACE:
			_attempt_parry()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_change_camera_zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if stun_remaining > 0.0:
				_update_combat_status("Atordoado — aguarde 0,7 s.")
			else:
				_set_destination(get_global_mouse_position())
			get_viewport().set_input_as_handled()


func _handle_exit_prompt_key(keycode: int) -> bool:
	if keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == KEY_SPACE:
		_confirm_dungeon_exit()
		return true
	if keycode == KEY_ESCAPE:
		_cancel_dungeon_exit()
		return true
	return false


func _check_exit_door_contact() -> bool:
	if not _is_initial_dungeon_room():
		exit_contact_latched = false
		return false
	var touching_exit := _world_to_cell(player_anchor.position) == EXIT_INTERACTION_CELL
	if not touching_exit:
		exit_contact_latched = false
		return false
	if exit_contact_latched:
		return false

	exit_contact_latched = true
	_request_dungeon_exit("porta")
	return true


func _check_stairs_contact() -> bool:
	var touching_stairs := _world_to_cell(player_anchor.position) == BLOCKED_STAIRS_CELL
	if not touching_stairs:
		stairs_contact_latched = false
		return false
	if stairs_contact_latched:
		return false

	stairs_contact_latched = true
	if capanga_active:
		_update_status("O selo da escada só quebra após derrotar o %s." % _enemy_name())
		return false
	if GameState.has_next_dungeon_room():
		return _advance_to_next_room()
	_update_status("%s concluída — próxima etapa ainda não implementada." % _room_label())
	return true


func _advance_to_next_room() -> bool:
	if scene_transitioning or capanga_active:
		return false
	if not GameState.advance_dungeon_room():
		_update_status("A próxima sala ainda não está disponível.")
		return false
	SaveManager.save_active_slot()

	scene_transitioning = true
	movement_path.clear()
	path_index = 0
	has_destination = false
	is_reloading = false
	reload_remaining = 0.0
	_reset_player_animation_to_idle()
	_play_audio("door")
	_update_status("Descendo para %s..." % _room_label())
	var next_scene := BOSS_SCENE if dungeon_room_id == ROOM_ID_FOUR else DUNGEON_SCENE
	_start_scene_transition(next_scene)
	return true


func _request_dungeon_exit(source: String) -> void:
	if exit_prompt_visible or scene_transitioning:
		return
	defeat_prompt_visible = false
	_restore_exit_prompt_text()
	exit_request_source = source
	exit_prompt_visible = true
	exit_prompt.visible = true
	movement_path.clear()
	path_index = 0
	has_destination = false
	_play_audio("ui_hover")
	_reset_player_animation_to_idle()
	_update_status("Sair apagará todo o progresso feito dentro da masmorra.")
	exit_yes_button.grab_focus()


func _cancel_dungeon_exit() -> void:
	if not exit_prompt_visible or scene_transitioning:
		return
	if defeat_prompt_visible:
		_leave_dungeon_after_defeat()
		return
	exit_prompt_visible = false
	exit_prompt.visible = false
	_play_audio("ui_click")
	_update_status("Saída cancelada — a exploração da sala continua.")


func _prepare_dungeon_exit() -> void:
	GameState.leave_dungeon(player_hp, rifle_ammo, current_weapon)
	SaveManager.save_active_slot()


func _confirm_dungeon_exit() -> void:
	if not exit_prompt_visible or scene_transitioning:
		return
	if defeat_prompt_visible:
		_restart_dungeon_after_defeat()
		return
	exit_prompt_visible = false
	exit_prompt.visible = false
	scene_transitioning = true
	_play_audio("door")
	_prepare_dungeon_exit()
	_start_scene_transition(EXPLORATION_SCENE)


func _show_defeat_prompt() -> void:
	exit_prompt_visible = true
	defeat_prompt_visible = true
	exit_prompt.visible = true
	exit_prompt_title.text = "DERROTA NA MASMORRA"
	exit_prompt_message.text = "Voltar reinicia a masmorra e restaura seus mobs.\nSair retorna ao mapa externo."
	exit_yes_button.text = "VOLTAR  [ENTER/ESPAÇO]"
	exit_no_button.text = "SAIR  [ESC]"
	movement_path.clear()
	path_index = 0
	has_destination = false
	_reset_player_animation_to_idle()
	exit_yes_button.grab_focus()


func _restore_exit_prompt_text() -> void:
	exit_prompt_title.text = "SAIR E PERDER O PROGRESSO?"
	exit_prompt_message.text = "Salas e inimigos serão reiniciados.\nVida e munição atuais serão preservadas."
	exit_yes_button.text = "SIM  [ENTER/ESPAÇO]"
	exit_no_button.text = "NÃO  [ESC]"


func _restart_dungeon_after_defeat() -> void:
	GameState.respawn_player()
	GameState.reset_dungeon_progress()
	ground_drops.clear()
	SaveManager.save_active_slot()
	exit_prompt_visible = false
	defeat_prompt_visible = false
	exit_prompt.visible = false
	_restore_exit_prompt_text()
	player_anchor.position = _cell_to_world(PLAYER_START)
	_refresh_room_title()
	_reset_room_enemy()
	_setup_pathfinding()
	stun_remaining = 0.0
	skip_next_player_attack = false
	player_attack_cooldown = 0.0
	is_reloading = false
	reload_remaining = 0.0
	combat_popups.clear()
	stairs_contact_latched = false
	_reset_player_animation_to_idle()
	_play_audio("ui_click")
	_update_status("Retorno à %s com 40%% de vida — derrote o %s novamente." % [_room_label(), _enemy_name()])
	_update_hud()
	queue_redraw()


func _leave_dungeon_after_defeat() -> void:
	GameState.respawn_player()
	exit_prompt_visible = false
	defeat_prompt_visible = false
	exit_prompt.visible = false
	scene_transitioning = true
	_play_audio("door")
	_prepare_dungeon_exit()
	_start_scene_transition(EXPLORATION_SCENE)


func _play_audio(sound_name: String) -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		var mgr := get_tree().root.get_node("AudioManager")
		match sound_name:
			"shoot": mgr.call("play_shoot")
			"equip_rifle": mgr.call("play_equip_rifle")
			"peixeira_draw": mgr.call("play_peixeira_draw")
			"peixeira_hit": mgr.call("play_peixeira_hit")
			"parry": mgr.call("play_parry")
			"hit": mgr.call("play_hit")
			"critical": mgr.call("play_critical")
			"lapada_seca": mgr.call("play_lapada_seca")
			"reload_complete": mgr.call("play_reload_complete")
			"enemy_death": mgr.call("play_enemy_death")
			"coin_popup": mgr.call("play_coin_popup")
			"dungeon_player_death": mgr.call("play_dungeon_player_death")
			"ui_click": mgr.call("play_ui_click")
			"ui_hover": mgr.call("play_ui_hover")
			"door": mgr.call("play_door_open")
			"step": mgr.call("play_step")
			_: mgr.call("play_sfx", sound_name)


func _trigger_screenshake(amount: float) -> void:
	if is_inside_tree():
		ScreenShake.shake_camera(get_tree(), amount)


func _start_scene_transition(scene_path: String) -> void:
	if fade_tween != null and fade_tween.is_valid():
		fade_tween.kill()
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	fade_tween = create_tween()
	fade_tween.tween_property(fade, "modulate:a", 1.0, FADE_DURATION)
	fade_tween.finished.connect(_change_scene.bind(scene_path), CONNECT_ONE_SHOT)


func _finish_entry_fade() -> void:
	scene_transitioning = false
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _change_scene(scene_path: String) -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(scene_path)


func _toggle_weapon() -> bool:
	if stun_remaining > 0.0:
		_update_combat_status("Atordoado — não é possível trocar de arma.")
		return false
	if is_reloading:
		_update_combat_status("Recarga ativa — Q bloqueado.")
		return false
	if weapon_switch_cooldown > 0.0:
		_update_combat_status("Q em recarga por %.1f s." % weapon_switch_cooldown)
		return false
	current_weapon = Weapon.KNIFE if current_weapon == Weapon.RIFLE else Weapon.RIFLE
	weapon_switch_cooldown = WEAPON_SWITCH_COOLDOWN
	if current_weapon == Weapon.RIFLE:
		_play_audio("equip_rifle")
		_update_combat_status("Rifle equipado — ataques automáticos em até 5 tiles.")
	else:
		_play_audio("peixeira_draw")
		_update_combat_status("Peixeira equipada — ataques automáticos em 1 tile.")
	_update_hud()
	return true


func _start_reload() -> bool:
	if scene_transitioning or exit_prompt_visible:
		return false
	if is_reloading:
		_update_combat_status("O Rifle já está sendo recarregado.")
		return false
	if stun_remaining > 0.0:
		_update_combat_status("Atordoado — não é possível recarregar.")
		return false
	if current_weapon != Weapon.RIFLE:
		_update_combat_status("Equipe o Rifle [Q] para recarregar.")
		return false
	if rifle_ammo >= RIFLE_STARTING_AMMO:
		_update_combat_status("O pente do Rifle já está cheio.")
		return false
	if rifle_reserve_ammo <= 0:
		_update_combat_status("Sem balas na reserva.")
		return false

	is_reloading = true
	reload_remaining = RIFLE_RELOAD_DURATION
	_play_audio("reload_complete")
	_update_combat_status("RECARREGANDO — mova; ataque/E/Q bloqueados.")
	_update_hud()
	return true


func _complete_reload() -> int:
	if not is_reloading:
		return 0
	is_reloading = false
	reload_remaining = 0.0
	var transferred_ammo: int = GameState.reload_rifle_magazine()
	if transferred_ammo > 0:
		_update_combat_status("Recarga concluída — pente %d/%d, reserva %d." % [
			rifle_ammo,
			RIFLE_STARTING_AMMO,
			rifle_reserve_ammo,
		])
	else:
		_update_combat_status("Recarga encerrada sem transferir munição.")
	_update_hud()
	return transferred_ammo


func _cancel_reload(reason: String) -> bool:
	if not is_reloading:
		return false
	is_reloading = false
	reload_remaining = 0.0
	_update_combat_status(reason)
	_update_hud()
	return true


func _attempt_parry() -> bool:
	if is_reloading:
		_cancel_reload("Recarga cancelada para tentar o aparo.")
	if stun_remaining > 0.0:
		return false
	if heavy_warning_active:
		heavy_warning_active = false
		heavy_warning_remaining = 0.0
		capanga_basic_attack_count = 0
		capanga_attack_cooldown = _enemy_attack_interval()
		_play_audio("parry")
		_trigger_screenshake(0.4)
		_spawn_popup("HÁ", player_anchor.position, Color.WHITE, 22, true, PARRY_TEXT_DURATION)
		_update_combat_status("HÁ — ataque pesado aparado.")
		queue_redraw()
		return true

	stun_remaining = FAILED_PARRY_STUN
	skip_next_player_attack = true
	_update_combat_status("Aparo falhou — stun de 0,7 s e próximo ataque perdido.")
	return false


func _attempt_auto_attack(hit_roll: float = -1.0, critical_roll: float = -1.0) -> bool:
	if (
		not capanga_active
		or stun_remaining > 0.0
		or player_attack_cooldown > 0.0
		or is_reloading
	):
		return false

	var attack_range := RIFLE_RANGE if current_weapon == Weapon.RIFLE else KNIFE_RANGE
	if _tile_distance_between_positions(player_anchor.position, capanga_anchor.position) > attack_range:
		return false
	if current_weapon == Weapon.RIFLE and not GameState.can_fire_rifle():
		var empty_message := (
			"PENTE VAZIO — pressione R para recarregar."
			if rifle_reserve_ammo > 0
			else "SEM MUNIÇÃO — pressione Q para usar a Peixeira."
		)
		if status_label.text != empty_message:
			_update_combat_status(empty_message)
		return false

	player_attack_cooldown = RIFLE_INTERVAL if current_weapon == Weapon.RIFLE else GameState.get_dungeon_knife_interval(KNIFE_INTERVAL)
	if current_weapon == Weapon.RIFLE:
		GameState.consume_rifle_round()
		_play_audio("shoot")

	if skip_next_player_attack:
		skip_next_player_attack = false
		_spawn_popup("ERROU", capanga_anchor.position, COLOR_NORMAL_DAMAGE, 14, false)
		_update_combat_status("Aparo mal executado — ataque perdido.")
		return true

	var resolved_hit_roll := randf() if hit_roll < 0.0 else hit_roll
	if current_weapon == Weapon.RIFLE and resolved_hit_roll >= RIFLE_HIT_CHANCE:
		_spawn_popup("ERROU", capanga_anchor.position, COLOR_NORMAL_DAMAGE, 14, false)
		_update_combat_status("Disparo errou — %d bala(s) restante(s)." % rifle_ammo)
		return true

	var resolved_critical_roll := randf() if critical_roll < 0.0 else critical_roll
	var critical := resolved_critical_roll < GameState.get_player_critical_chance(
		PLAYER_CRITICAL_CHANCE
	)
	var damage := 0
	if current_weapon == Weapon.RIFLE:
		damage = GameState.get_rifle_damage(
			RIFLE_CRITICAL_DAMAGE if critical else RIFLE_DAMAGE
		)
		if critical:
			GameState.add_lapada_charge()
	else:
		damage = GameState.get_knife_damage(
			KNIFE_CRITICAL_DAMAGE if critical else KNIFE_DAMAGE
		)

	_damage_capanga(damage, critical)
	return true


func _damage_capanga(
	amount: int,
	critical: bool,
	play_impact_audio: bool = true,
	instant_kill: bool = false
) -> void:
	if not capanga_active:
		return
	var applied_damage := ceili(capanga_hp) if instant_kill else GameState.reduce_enemy_damage(amount)
	capanga_hp = maxf(0.0, capanga_hp - float(applied_damage))
	capanga_hit_flash_remaining = HIT_FLASH_DURATION
	if play_impact_audio:
		_play_audio("peixeira_hit" if current_weapon == Weapon.KNIFE else "hit")
		if critical:
			_play_audio("critical")
	if critical:
		_trigger_screenshake(0.5)
	_spawn_popup(
		str(applied_damage),
		capanga_anchor.position,
		COLOR_CRITICAL_DAMAGE if critical else COLOR_NORMAL_DAMAGE,
		22 if critical else 15,
		critical
	)
	if capanga_hp <= 0.0:
		_defeat_capanga()
		return

	_set_capanga_state(EnemyState.CHASE)
	var result := "CRÍTICO: %d" % applied_damage if critical else "Dano causado: %d" % applied_damage
	if current_weapon == Weapon.RIFLE:
		result += " — %d bala(s)." % rifle_ammo
	_update_combat_status(result)


func _defeat_capanga() -> void:
	if not capanga_active:
		return
	capanga_active = false
	_play_audio("enemy_death")
	capanga_path.clear()
	enemy_projectiles.clear()
	heavy_warning_active = false
	heavy_warning_remaining = 0.0
	GameState.mark_dungeon_room_cleared(dungeon_room_id)
	astar.set_point_solid(BLOCKED_STAIRS_CELL, false)
	stairs_contact_latched = false
	_update_combat_status("%s derrotado — o selo que bloqueava a escada foi quebrado." % _enemy_name())
	var progression_result := GameState.grant_progression_xp(_room_xp_source())
	if bool(progression_result.get("success", false)):
		_grant_common_enemy_loot(_enemy_armor_drop(), capanga_anchor.position)
	_show_progression_result(progression_result)
	SaveManager.save_active_slot()
	_update_hud()
	queue_redraw()


func _enemy_armor_drop() -> String:
	match str(_room_profile().get("enemy_id", "")):
		ENEMY_ID_LOBO:
			return GameState.ITEM_ARMOR_FEET
		ENEMY_ID_RASGA:
			return GameState.ITEM_ARMOR_HEAD
		_:
			return GameState.ITEM_ARMOR_CHEST


func _room_xp_source() -> String:
	match dungeon_room_id:
		ROOM_ID_ONE:
			return GameState.XP_SOURCE_DUNGEON_CAPANGA
		ROOM_ID_TWO:
			return GameState.XP_SOURCE_DUNGEON_LOBO
		ROOM_ID_THREE:
			return GameState.XP_SOURCE_DUNGEON_RASGA
	return ""


func _grant_common_enemy_loot(armor_item_id: String, drop_position: Vector2) -> void:
	var loot := GameState.generate_common_enemy_loot(armor_item_id)
	var gold_reward := int(loot.get("gold", 0))
	if gold_reward > 0:
		inventory_ui.show_reward_notification("+%d moedas" % gold_reward, GameState.ITEM_COIN)
		_play_audio("coin_popup")
	var item_offset := 0
	for item_value in loot.get("items", []):
		var item_id := str(item_value)
		var item_position := drop_position + Vector2(float(item_offset) * 18.0, 0.0)
		_collect_or_drop_item(item_id, item_position, true)
		item_offset += 1


func _collect_or_drop_item(
	item_id: String,
	drop_position: Vector2,
	spawn_on_failure: bool
) -> bool:
	var accepted := false
	var equipped := false
	if GameState.get_item_kind(item_id) == "armor":
		var armor_result := GameState.acquire_armor(item_id)
		accepted = bool(armor_result.get("accepted", false))
		equipped = bool(armor_result.get("equipped", false))
	else:
		var inventory_result := GameState.add_inventory_item(item_id, 1)
		accepted = int(inventory_result.get("accepted", 0)) == 1

	if accepted:
		inventory_ui.show_reward_notification(
			"%s ×1" % GameState.get_item_name(item_id),
			item_id
		)
		return true
	if spawn_on_failure:
		ground_drops.append({
			"item_id": item_id,
			"position": drop_position,
			"remaining": GameState.GROUND_DROP_LIFETIME,
		})
	return false


func _retry_ground_drops() -> void:
	for index in range(ground_drops.size() - 1, -1, -1):
		var drop := ground_drops[index]
		var drop_position: Vector2 = drop.get("position", Vector2.ZERO)
		if _collect_or_drop_item(str(drop.get("item_id", "")), drop_position, false):
			ground_drops.remove_at(index)


func _advance_ground_drops(delta: float) -> void:
	for index in range(ground_drops.size() - 1, -1, -1):
		var drop := ground_drops[index]
		drop["remaining"] = float(drop.get("remaining", 0.0)) - maxf(0.0, delta)
		if float(drop["remaining"]) <= 0.0:
			ground_drops.remove_at(index)
		else:
			ground_drops[index] = drop


func _damage_player(amount: int) -> bool:
	var reduced_damage := GameState.reduce_player_damage(amount)
	last_player_damage_taken = reduced_damage
	player_hp = maxi(0, player_hp - reduced_damage)
	damage_border_remaining = DAMAGE_BORDER_DURATION
	player_hit_flash_remaining = HIT_FLASH_DURATION
	_play_audio("hit")
	_trigger_screenshake(0.35)
	_spawn_popup(str(reduced_damage), player_anchor.position, COLOR_PLAYER_DAMAGE, 16, true)
	if player_hp <= 0:
		_handle_player_defeat()
		return true
	return false


func _handle_player_defeat() -> void:
	if defeat_prompt_visible:
		return
	_play_audio("dungeon_player_death")
	movement_path.clear()
	path_index = 0
	has_destination = false
	enemy_projectiles.clear()
	is_reloading = false
	reload_remaining = 0.0
	heavy_warning_active = false
	heavy_warning_remaining = 0.0
	_update_combat_status("Derrota — escolha sair ou voltar do início.")
	_update_hud()
	_show_defeat_prompt()


func _advance_capanga_ai(delta: float) -> void:
	if not capanga_active or heavy_warning_active:
		return

	var distance := _tile_distance_between_positions(capanga_anchor.position, player_anchor.position)
	match capanga_state:
		EnemyState.PATROL:
			var regen_per_second := _enemy_regen_per_second()
			if regen_per_second > 0.0:
				capanga_hp = minf(_enemy_max_hp(), capanga_hp + regen_per_second * delta)
			if distance <= _enemy_detection_range():
				_set_capanga_state(EnemyState.CHASE)
				return
			_advance_capanga_patrol(delta)
		EnemyState.CHASE:
			if distance > _enemy_disengage_range():
				capanga_return_target_index = _nearest_capanga_patrol_index()
				_set_capanga_state(EnemyState.RETURN)
				return
			if _enemy_uses_projectile():
				_advance_ranged_enemy_movement(distance, delta)
			elif not _capanga_can_attack_player():
				_move_capanga_toward(_world_to_cell(player_anchor.position), _enemy_chase_speed(), delta)
			else:
				capanga_path.clear()
				capanga_path_index = 0
		EnemyState.RETURN:
			var return_cell := _enemy_patrol_cell(capanga_return_target_index)
			_move_capanga_toward(return_cell, _enemy_patrol_speed(), delta)
			if capanga_anchor.position.distance_to(_cell_to_world(return_cell)) <= 1.0:
				capanga_anchor.position = _cell_to_world(return_cell)
				capanga_patrol_target_index = 1 - capanga_return_target_index
				_set_capanga_state(EnemyState.PATROL)


func _advance_ranged_enemy_movement(distance: int, delta: float) -> void:
	if distance < _enemy_minimum_combat_range():
		_move_capanga_away_from_player(delta)
		return
	if not _capanga_can_attack_player():
		_move_capanga_toward(_world_to_cell(player_anchor.position), _enemy_chase_speed(), delta)
		return
	capanga_path.clear()
	capanga_path_index = 0


func _move_capanga_away_from_player(delta: float) -> bool:
	var current_cell := _nearest_walkable_cell(capanga_anchor.position)
	var player_cell := _world_to_cell(player_anchor.position)
	var best_cell := current_cell
	var best_distance := absi(current_cell.x - player_cell.x) + absi(current_cell.y - player_cell.y)
	for y_offset in range(-1, 2):
		for x_offset in range(-1, 2):
			if x_offset == 0 and y_offset == 0:
				continue
			var candidate := current_cell + Vector2i(x_offset, y_offset)
			if not astar.is_in_boundsv(candidate) or astar.is_point_solid(candidate):
				continue
			var candidate_distance := absi(candidate.x - player_cell.x) + absi(candidate.y - player_cell.y)
			if candidate_distance > best_distance:
				best_cell = candidate
				best_distance = candidate_distance

	if best_cell == current_cell:
		capanga_path.clear()
		capanga_path_index = 0
		return false

	_rebuild_capanga_path(best_cell)
	if capanga_path.is_empty():
		return false
	var waypoint := capanga_path[capanga_path_index]
	capanga_anchor.position = capanga_anchor.position.move_toward(waypoint, _enemy_chase_speed() * delta)
	if capanga_anchor.position.distance_to(waypoint) <= 0.5:
		capanga_anchor.position = waypoint
		capanga_path_index += 1
	return true


func _advance_capanga_patrol(delta: float) -> void:
	if capanga_patrol_pause_remaining > 0.0:
		capanga_patrol_pause_remaining = maxf(0.0, capanga_patrol_pause_remaining - delta)
		return

	var target_cell := _enemy_patrol_cell(capanga_patrol_target_index)
	_move_capanga_toward(target_cell, _enemy_patrol_speed(), delta)
	if capanga_anchor.position.distance_to(_cell_to_world(target_cell)) <= 1.0:
		capanga_anchor.position = _cell_to_world(target_cell)
		capanga_patrol_target_index = 1 - capanga_patrol_target_index
		capanga_patrol_pause_remaining = _enemy_patrol_pause()
		capanga_path.clear()


func _move_capanga_toward(target_cell: Vector2i, speed: float, delta: float) -> void:
	capanga_repath_remaining = maxf(0.0, capanga_repath_remaining - delta)
	if capanga_repath_remaining <= 0.0 or capanga_path_index >= capanga_path.size():
		_rebuild_capanga_path(target_cell)
		capanga_repath_remaining = _enemy_repath_interval()
	if capanga_path_index >= capanga_path.size():
		return

	var waypoint := capanga_path[capanga_path_index]
	capanga_anchor.position = capanga_anchor.position.move_toward(waypoint, speed * delta)
	if capanga_anchor.position.distance_to(waypoint) <= 0.5:
		capanga_anchor.position = waypoint
		capanga_path_index += 1


func _rebuild_capanga_path(target_cell: Vector2i) -> void:
	capanga_path.clear()
	capanga_path_index = 0
	var start_cell := _nearest_walkable_cell(capanga_anchor.position)
	if not astar.is_in_boundsv(target_cell) or astar.is_point_solid(target_cell):
		return
	if start_cell == target_cell:
		capanga_path.append(_cell_to_world(target_cell))
		return
	var id_path := astar.get_id_path(start_cell, target_cell)
	for index in range(1, id_path.size()):
		capanga_path.append(_cell_to_world(id_path[index]))


func _set_capanga_state(new_state: int) -> void:
	if capanga_state == new_state:
		return
	capanga_state = new_state
	capanga_path.clear()
	capanga_path_index = 0
	capanga_repath_remaining = 0.0
	if new_state != EnemyState.CHASE:
		capanga_attack_cooldown = _enemy_attack_interval()


func _advance_capanga_attack(delta: float) -> void:
	if not capanga_active or exit_prompt_visible:
		return
	var attack_interval := _enemy_attack_interval()

	if heavy_warning_active:
		heavy_warning_remaining = maxf(0.0, heavy_warning_remaining - delta)
		if heavy_warning_remaining <= 0.0:
			heavy_warning_active = false
			if _capanga_can_attack_player():
				var heavy_damage := _enemy_heavy_damage()
				var defeated := _damage_player(heavy_damage)
				if not defeated:
					_update_combat_status("Ataque pesado: %d de dano." % last_player_damage_taken)
			else:
				_update_combat_status("O ataque pesado não alcançou o Cangaceiro.")
			capanga_basic_attack_count = 0
			capanga_attack_cooldown = attack_interval
		return

	if capanga_state != EnemyState.CHASE or not _capanga_can_attack_player():
		capanga_attack_cooldown = attack_interval
		return

	capanga_attack_cooldown = maxf(0.0, capanga_attack_cooldown - delta)
	if capanga_attack_cooldown > 0.0:
		return

	if _enemy_uses_projectile():
		var projectile_spawned := _spawn_enemy_projectile()
		capanga_attack_cooldown = attack_interval
		if projectile_spawned:
			_update_combat_status("%s lançou um projétil." % _enemy_name())
		return

	if not _enemy_has_heavy_attack():
		var basic_damage := _enemy_basic_damage()
		var defeated := _damage_player(basic_damage)
		capanga_attack_cooldown = attack_interval
		if not defeated:
			_update_combat_status("%s atacou: %d de dano." % [_enemy_name(), last_player_damage_taken])
		return

	if capanga_basic_attack_count < 3:
		var basic_damage := _enemy_basic_damage()
		var defeated := _damage_player(basic_damage)
		if not defeated:
			capanga_basic_attack_count += 1
			capanga_attack_cooldown = attack_interval
			_update_combat_status("%s atacou: %d de dano." % [_enemy_name(), last_player_damage_taken])
	else:
		heavy_warning_active = true
		heavy_warning_remaining = _enemy_heavy_warning()
		_update_combat_status("Ataque pesado chegando — pressione Espaço!")


func _spawn_enemy_projectile() -> bool:
	var direction := player_anchor.position - capanga_anchor.position
	var projectile_speed := _enemy_projectile_speed()
	if direction.is_zero_approx() or projectile_speed <= 0.0:
		return false
	enemy_projectiles.append({
		"position": capanga_anchor.position,
		"velocity": direction.normalized() * projectile_speed,
		"damage": _enemy_basic_damage(),
	})
	return true


func _advance_enemy_projectiles(delta: float) -> void:
	for index in range(enemy_projectiles.size() - 1, -1, -1):
		var projectile := enemy_projectiles[index]
		var previous_position: Vector2 = projectile["position"]
		var velocity: Vector2 = projectile["velocity"]
		var next_position := previous_position + velocity * maxf(0.0, delta)
		var travel_distance := previous_position.distance_to(next_position)
		var sample_count := maxi(1, ceili(travel_distance / ENEMY_PROJECTILE_SAMPLE_STEP))
		var sample_start := previous_position
		var projectile_removed := false
		for sample_index in range(1, sample_count + 1):
			var sample_end := previous_position.lerp(next_position, float(sample_index) / float(sample_count))
			var sample_cell := _world_to_cell(sample_end)
			if not astar.is_in_boundsv(sample_cell) or _is_wall(sample_cell):
				enemy_projectiles.remove_at(index)
				projectile_removed = true
				break
			if _distance_point_to_segment(player_anchor.position, sample_start, sample_end) <= ENEMY_PROJECTILE_HIT_RADIUS:
				enemy_projectiles.remove_at(index)
				projectile_removed = true
				var damage := int(projectile["damage"])
				var defeated := _damage_player(damage)
				if defeated:
					return
				_update_combat_status("Projétil da %s: %d de dano." % [_enemy_name(), last_player_damage_taken])
				break
			sample_start = sample_end
		if projectile_removed:
			continue
		projectile["position"] = next_position
		enemy_projectiles[index] = projectile


func _distance_point_to_segment(point: Vector2, start: Vector2, finish: Vector2) -> float:
	var segment := finish - start
	var length_squared := segment.length_squared()
	if is_zero_approx(length_squared):
		return point.distance_to(start)
	var projection := clampf((point - start).dot(segment) / length_squared, 0.0, 1.0)
	return point.distance_to(start + segment * projection)


func _capanga_can_attack_player() -> bool:
	var attack_range := _enemy_attack_range()
	var capanga_cell := _world_to_cell(capanga_anchor.position)
	var player_cell := _world_to_cell(player_anchor.position)
	if _tile_distance_between_positions(capanga_anchor.position, player_anchor.position) > attack_range:
		return false
	var attack_path := astar.get_id_path(capanga_cell, player_cell)
	return not attack_path.is_empty() and attack_path.size() - 1 <= attack_range


func _nearest_capanga_patrol_index() -> int:
	var distance_a := capanga_anchor.position.distance_to(_cell_to_world(_enemy_patrol_cell(0)))
	var distance_b := capanga_anchor.position.distance_to(_cell_to_world(_enemy_patrol_cell(1)))
	return 0 if distance_a <= distance_b else 1


func _setup_pathfinding() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, MAP_SIZE)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()

	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell := Vector2i(x, y)
			if _is_wall(cell):
				astar.set_point_solid(cell)
	astar.set_point_solid(BLOCKED_STAIRS_CELL, capanga_active)


func _is_wall(cell: Vector2i) -> bool:
	var boundary_wall := (
		cell.x == 0
		or cell.y == 0
		or cell.x == MAP_SIZE.x - 1
		or cell.y == MAP_SIZE.y - 1
	)
	if boundary_wall:
		return true
	return cell in _room_obstacle_cells()


func _set_destination(clicked_world_position: Vector2) -> void:
	var target_cell := _world_to_cell(clicked_world_position)
	if _is_initial_dungeon_room() and (target_cell == EXIT_DOOR_CELL or _is_exit_door_click(clicked_world_position)):
		target_cell = EXIT_INTERACTION_CELL
	if not astar.is_in_boundsv(target_cell):
		_update_status("Destino fora da sala.")
		return
	if target_cell == BLOCKED_STAIRS_CELL and capanga_active:
		_update_status("A escada está selada — derrote o %s." % _enemy_name())
		return
	if astar.is_point_solid(target_cell):
		_update_status("A parede bloqueia esse caminho.")
		return

	var start_cell := _nearest_walkable_cell(player_anchor.position)
	var capanga_cell := _world_to_cell(capanga_anchor.position)
	var block_capanga := capanga_active and astar.is_in_boundsv(capanga_cell)
	if block_capanga:
		astar.set_point_solid(capanga_cell, true)
	var id_path := astar.get_id_path(start_cell, target_cell)
	if block_capanga:
		astar.set_point_solid(capanga_cell, false)
	if id_path.is_empty():
		_update_status("Não há caminho até esse ponto.")
		return

	var new_path := PackedVector2Array()
	for index in range(1, id_path.size()):
		new_path.append(_cell_to_world(id_path[index]))

	var final_position := _position_inside_cell(clicked_world_position, target_cell)
	if new_path.is_empty():
		new_path.append(final_position)
	else:
		new_path[new_path.size() - 1] = final_position

	movement_path = new_path
	path_index = 0
	destination_marker = final_position
	has_destination = true
	_update_status("Caminhando — ataques automáticos não interrompem o movimento.")


func _is_exit_door_click(world_position: Vector2) -> bool:
	if not _is_initial_dungeon_room():
		return false
	var door_position := _cell_to_world(EXIT_DOOR_CELL)
	return Rect2(door_position + Vector2(-24.0, -40.0), Vector2(48.0, 44.0)).has_point(world_position)


func _is_initial_dungeon_room() -> bool:
	return dungeon_room_id == ROOM_ID_ONE


func _room_profile() -> Dictionary:
	if ROOM_PROFILES.has(dungeon_room_id):
		return ROOM_PROFILES[dungeon_room_id]
	return ROOM_PROFILES[ROOM_ID_ONE]


func _room_obstacle_cells() -> Array:
	return _room_profile()["obstacle_cells"]


func _enemy_profile() -> Dictionary:
	var enemy_id := String(_room_profile()["enemy_id"])
	if ENEMY_PROFILES.has(enemy_id):
		return ENEMY_PROFILES[enemy_id]
	return ENEMY_PROFILES[ENEMY_ID_CAPANGA]


func _enemy_name() -> String:
	return String(_enemy_profile()["name"])


func _enemy_indicator_name() -> String:
	return "Guará Corrompido" if String(_room_profile()["enemy_id"]) == ENEMY_ID_LOBO else _enemy_name()


func _enemy_max_hp() -> float:
	return float(GameState.get_enemy_max_hp(float(_enemy_profile()["max_hp"])))


func _enemy_patrol_speed() -> float:
	return float(_enemy_profile()["patrol_speed"])


func _enemy_chase_speed() -> float:
	return float(_enemy_profile()["chase_speed"])


func _enemy_detection_range() -> int:
	return int(_enemy_profile()["detection_range"])


func _enemy_disengage_range() -> int:
	return int(_enemy_profile()["disengage_range"])


func _enemy_attack_range() -> int:
	return int(_enemy_profile()["attack_range"])


func _enemy_attack_interval() -> float:
	return float(_enemy_profile()["attack_interval"])


func _enemy_basic_damage() -> int:
	return GameState.get_enemy_damage(int(_enemy_profile()["basic_damage"]))


func _enemy_has_heavy_attack() -> bool:
	return bool(_enemy_profile()["has_heavy_attack"])


func _enemy_heavy_damage() -> int:
	return GameState.get_enemy_damage(int(_enemy_profile()["heavy_damage"]))


func _enemy_heavy_warning() -> float:
	return float(_enemy_profile()["heavy_warning"])


func _enemy_regen_per_second() -> float:
	return float(_enemy_profile()["regen_per_second"])


func _enemy_repath_interval() -> float:
	return float(_enemy_profile()["repath_interval"])


func _enemy_patrol_pause() -> float:
	return float(_enemy_profile()["patrol_pause"])


func _enemy_minimum_combat_range() -> int:
	return int(_enemy_profile()["minimum_combat_range"])


func _enemy_uses_projectile() -> bool:
	return bool(_enemy_profile()["uses_projectile"])


func _enemy_projectile_speed() -> float:
	return float(_enemy_profile()["projectile_speed"])


func _enemy_visual() -> int:
	return int(_enemy_profile()["visual"])


func _enemy_atlas_row() -> int:
	return int(_enemy_profile()["atlas_row"])


func _enemy_patrol_cell(index: int) -> Vector2i:
	var patrol_cells: Array = _room_profile()["patrol_cells"]
	var safe_index := clampi(index, 0, patrol_cells.size() - 1)
	return patrol_cells[safe_index]


func _reset_room_enemy() -> void:
	capanga_anchor.position = _cell_to_world(_enemy_patrol_cell(0))
	capanga_active = not GameState.is_dungeon_room_cleared(dungeon_room_id)
	capanga_hp = _enemy_max_hp()
	enemy_projectiles.clear()
	capanga_state = EnemyState.PATROL
	capanga_patrol_target_index = 1
	capanga_return_target_index = 0
	capanga_path.clear()
	capanga_path_index = 0
	capanga_repath_remaining = 0.0
	capanga_patrol_pause_remaining = 0.0
	capanga_attack_cooldown = _enemy_attack_interval()
	capanga_basic_attack_count = 0
	heavy_warning_active = false
	heavy_warning_remaining = 0.0
	capanga_animation_state = ANIMATION_IDLE
	capanga_animation_frame = 0
	capanga_animation_elapsed = 0.0


func _refresh_room_title() -> void:
	title_label.text = "MASMORRA — %s" % _room_label().to_upper()


func _room_label() -> String:
	return "Sala %d/%d" % [
		GameState.get_current_dungeon_room_number(),
		GameState.get_implemented_dungeon_room_count(),
	]


func _move_player(delta: float) -> void:
	var keyboard_input := _keyboard_movement_vector()
	if not keyboard_input.is_zero_approx():
		_move_player_with_input(delta, keyboard_input)
		return
	_move_player_along_path(delta)


func _keyboard_movement_vector() -> Vector2:
	var direction := Vector2.ZERO
	if Input.is_key_pressed(KEY_A):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_W):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		direction.y += 1.0
	return direction.normalized()


func _move_player_with_input(delta: float, raw_input: Vector2) -> bool:
	if raw_input.is_zero_approx() or delta <= 0.0:
		return false

	var had_click_destination := has_destination or not movement_path.is_empty()
	movement_path.clear()
	path_index = 0
	has_destination = false
	if had_click_destination:
		_update_status("Rota cancelada.")

	var direction := raw_input.normalized()
	var remaining_distance := GameState.get_player_movement_speed(PLAYER_SPEED) * delta
	var moved_distance := 0.0
	while remaining_distance > 0.0:
		var step_length := minf(PLAYER_COLLISION_STEP, remaining_distance)
		var accepted_motion := _resolve_player_motion(direction * step_length)
		if accepted_motion.is_zero_approx():
			break
		player_anchor.position += accepted_motion
		var accepted_distance := accepted_motion.length()
		moved_distance += accepted_distance
		remaining_distance -= step_length

	_emit_step_feedback(moved_distance)
	return moved_distance > 0.0


func _resolve_player_motion(motion: Vector2) -> Vector2:
	if _is_walkable_player_position(player_anchor.position + motion):
		return motion

	var horizontal_motion := Vector2(motion.x, 0.0)
	if not horizontal_motion.is_zero_approx() and _is_walkable_player_position(
		player_anchor.position + horizontal_motion
	):
		return horizontal_motion

	var vertical_motion := Vector2(0.0, motion.y)
	if not vertical_motion.is_zero_approx() and _is_walkable_player_position(
		player_anchor.position + vertical_motion
	):
		return vertical_motion
	return Vector2.ZERO


func _is_walkable_player_position(world_position: Vector2) -> bool:
	var origin_cell := _world_to_cell(player_anchor.position)
	var cell := _world_to_cell(world_position)
	var escaping_capanga := capanga_active and world_position.distance_squared_to(
		capanga_anchor.position
	) > player_anchor.position.distance_squared_to(capanga_anchor.position)
	if not _is_walkable_player_cell(cell, escaping_capanga):
		return false
	if cell.x != origin_cell.x and cell.y != origin_cell.y:
		if not _is_walkable_player_cell(Vector2i(cell.x, origin_cell.y), escaping_capanga):
			return false
		if not _is_walkable_player_cell(Vector2i(origin_cell.x, cell.y), escaping_capanga):
			return false
	return true


func _is_walkable_player_cell(cell: Vector2i, allow_capanga_overlap := false) -> bool:
	if not astar.is_in_boundsv(cell) or astar.is_point_solid(cell):
		return false
	return allow_capanga_overlap or not capanga_active or cell != _world_to_cell(capanga_anchor.position)


func _move_player_along_path(delta: float) -> void:
	if path_index >= movement_path.size():
		return

	var waypoint := movement_path[path_index]
	var previous_position := player_anchor.position
	player_anchor.position = player_anchor.position.move_toward(waypoint, GameState.get_player_movement_speed(PLAYER_SPEED) * delta)
	_emit_step_feedback(previous_position.distance_to(player_anchor.position))
	if player_anchor.position.distance_to(waypoint) <= 0.5:
		player_anchor.position = waypoint
		path_index += 1
		if path_index >= movement_path.size():
			movement_path.clear()
			path_index = 0
			has_destination = false
			_update_status("Destino alcançado.")


func _emit_step_feedback(distance: float) -> void:
	if distance <= 0.0:
		return
	step_distance_accumulator += distance
	while step_distance_accumulator >= STEP_DISTANCE:
		step_distance_accumulator -= STEP_DISTANCE
		_restart_one_shot_particles(dust_particles)
		_play_audio("step")


func _restart_one_shot_particles(particles: CPUParticles2D) -> void:
	if particles == null:
		return
	particles.emitting = false
	particles.restart()
	particles.emitting = true


func _toggle_overview() -> void:
	overview_enabled = not overview_enabled
	camera_transitioning = true
	if camera_tween != null and camera_tween.is_valid():
		camera_tween.kill()

	var target_position := player_anchor.position
	var target_zoom := Vector2.ONE * user_zoom_level
	if overview_enabled:
		target_position = _map_bounds().get_center()
		var viewport_size := get_viewport_rect().size
		var bounds_size := _map_bounds().size + TILE_SIZE * 2.0
		var fit_zoom: float = minf(viewport_size.x / bounds_size.x, viewport_size.y / bounds_size.y)
		target_zoom = Vector2.ONE * minf(fit_zoom, 0.9)

	camera_tween = create_tween().set_parallel(true)
	camera_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	camera_tween.tween_property(camera, "position", target_position, CAMERA_TRANSITION_TIME)
	camera_tween.tween_property(camera, "zoom", target_zoom, CAMERA_TRANSITION_TIME)
	camera_tween.finished.connect(_on_camera_transition_finished)
	_update_status("Visão geral ativada." if overview_enabled else "Câmera acompanhando o Cangaceiro.")


func _change_camera_zoom(direction: int) -> bool:
	if overview_enabled or camera_transitioning or direction == 0 or not _can_zoom_camera():
		return false
	user_zoom_level = clampf(user_zoom_level + float(direction) * CAMERA_ZOOM_STEP, MIN_CAMERA_ZOOM, MAX_CAMERA_ZOOM)
	SaveManager.set_camera_zoom(SaveManager.CHECKPOINT_DUNGEON, user_zoom_level)
	if zoom_tween != null and zoom_tween.is_valid():
		zoom_tween.kill()
	zoom_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	zoom_tween.tween_property(camera, "zoom", Vector2.ONE * user_zoom_level, CAMERA_ZOOM_TIME)
	return true


func _can_zoom_camera() -> bool:
	return (
		not scene_transitioning
		and not exit_prompt_visible
		and (pause_menu == null or not pause_menu.is_menu_open())
		and (inventory_ui == null or not inventory_ui.is_inventory_open())
		and (god_mode_panel == null or not god_mode_panel.is_panel_open())
	)


func _on_camera_transition_finished() -> void:
	camera_transitioning = false


func apply_camera_settings() -> void:
	user_zoom_level = clampf(SaveManager.get_camera_zoom(SaveManager.CHECKPOINT_DUNGEON), MIN_CAMERA_ZOOM, MAX_CAMERA_ZOOM)
	if overview_enabled:
		return
	if zoom_tween != null and zoom_tween.is_valid():
		zoom_tween.kill()
	camera.zoom = Vector2.ONE * user_zoom_level


func _nearest_walkable_cell(world_position: Vector2) -> Vector2i:
	var origin := _world_to_cell(world_position)
	if astar.is_in_boundsv(origin) and not astar.is_point_solid(origin):
		return origin

	for radius in range(1, maxi(MAP_SIZE.x, MAP_SIZE.y)):
		for y in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				var candidate := Vector2i(x, y)
				if astar.is_in_boundsv(candidate) and not astar.is_point_solid(candidate):
					return candidate
	return PLAYER_START


func _position_inside_cell(clicked_position: Vector2, cell: Vector2i) -> Vector2:
	var center := _cell_to_world(cell)
	var offset := clicked_position - center
	var diamond_distance: float = absf(offset.x) / HALF_TILE.x + absf(offset.y) / HALF_TILE.y
	if diamond_distance <= 0.78:
		return clicked_position
	return center


func _cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(
		(cell.x - cell.y) * HALF_TILE.x,
		(cell.x + cell.y) * HALF_TILE.y
	)


func _world_to_cell(world_position: Vector2) -> Vector2i:
	var grid_x := world_position.x / TILE_SIZE.x + world_position.y / TILE_SIZE.y
	var grid_y := world_position.y / TILE_SIZE.y - world_position.x / TILE_SIZE.x
	return Vector2i(roundi(grid_x), roundi(grid_y))


func _map_bounds() -> Rect2:
	var corners: Array[Vector2] = [
		_cell_to_world(Vector2i(0, 0)),
		_cell_to_world(Vector2i(MAP_SIZE.x - 1, 0)),
		_cell_to_world(Vector2i(0, MAP_SIZE.y - 1)),
		_cell_to_world(MAP_SIZE - Vector2i.ONE),
	]
	var minimum: Vector2 = corners[0]
	var maximum: Vector2 = corners[0]
	for corner in corners:
		minimum.x = minf(minimum.x, corner.x)
		minimum.y = minf(minimum.y, corner.y)
		maximum.x = maxf(maximum.x, corner.x)
		maximum.y = maxf(maximum.y, corner.y)
	minimum -= HALF_TILE
	maximum += HALF_TILE
	return Rect2(minimum, maximum - minimum)


func _tile_distance_between_positions(first: Vector2, second: Vector2) -> int:
	var first_cell := _world_to_cell(first)
	var second_cell := _world_to_cell(second)
	return absi(first_cell.x - second_cell.x) + absi(first_cell.y - second_cell.y)


func _spawn_popup(
	text: String,
	world_position: Vector2,
	color: Color,
	font_size: int,
	bold: bool,
	duration: float = DAMAGE_NUMBER_DURATION
) -> void:
	combat_popups.append({
		"text": text,
		"position": world_position,
		"color": color,
		"font_size": font_size,
		"bold": bold,
		"duration": duration,
		"elapsed": 0.0,
	})


func _show_progression_result(result: Dictionary) -> void:
	var granted_xp := int(result.get("granted_xp", 0))
	if granted_xp <= 0:
		return
	_spawn_or_merge_xp_popup(granted_xp)
	var levels_gained := int(result.get("levels_gained", 0))
	if levels_gained > 0:
		_update_combat_status("NÍVEL %d · +%d %s · VIDA RESTAURADA" % [
			int(result.get("new_level", GameState.get_level())),
			levels_gained,
			"PONTO" if levels_gained == 1 else "PONTOS",
		])


func _spawn_or_merge_xp_popup(amount: int) -> void:
	for index in range(combat_popups.size() - 1, -1, -1):
		var popup := combat_popups[index]
		if int(popup.get("xp_amount", 0)) <= 0 or float(popup.get("elapsed", 1.0)) > 0.35:
			continue
		popup["xp_amount"] = int(popup["xp_amount"]) + amount
		popup["text"] = "+%d XP" % int(popup["xp_amount"])
		combat_popups[index] = popup
		return
	_spawn_popup("+%d XP" % amount, player_anchor.position, COLOR_MAGIC, 16, true, 0.75)
	combat_popups[-1]["xp_amount"] = amount


func _attempt_lapada_seca() -> bool:
	if not capanga_active or stun_remaining > 0.0 or scene_transitioning:
		return false
	if is_reloading:
		_update_combat_status("Recarga ativa — Lapada bloqueada.")
		return false
	if current_weapon != Weapon.RIFLE:
		_update_combat_status("Equipe o Rifle [Q] para usar a Lapada Seca.")
		return false
	if not GameState.can_fire_rifle():
		_update_combat_status("Sem munição para a Lapada Seca.")
		return false
	if not GameState.has_lapada_ready():
		_update_combat_status("Lapada Seca exige 3 críticos acumulados (%d/3)." % GameState.lapada_charges)
		return false
	if _tile_distance_between_positions(player_anchor.position, capanga_anchor.position) > RIFLE_RANGE:
		_update_combat_status("%s fora do alcance da Lapada (máx. 5 tiles)." % _enemy_name())
		return false

	if not GameState.consume_lapada_charges():
		return false
	GameState.consume_rifle_round()
	_play_audio("lapada_seca")
	_trigger_screenshake(0.85)
	_spawn_popup("LAPADA SECA!", capanga_anchor.position, COLOR_MAGIC, 22, true, 1.2)
	_damage_capanga(ceili(capanga_hp), true, false, true)
	_update_combat_status("LAPADA SECA — %s eliminado." % _enemy_name())
	_update_hud()
	return true


func _update_status(message: String) -> void:
	status_label.text = message


func _update_combat_status(message: String) -> void:
	_update_status(message)


func _update_hud() -> void:
	var maximum_hp := GameState.get_player_max_hp()
	var ratio := float(player_hp) / float(maximum_hp)
	health_fill.size.x = 240.0 * clampf(ratio, 0.0, 1.0)
	health_label.text = "VIDA  %d / %d" % [player_hp, maximum_hp]
	if is_reloading:
		weapon_label.text = "RECARREGANDO... %.1f s  •  PENTE %d/%d  •  RESERVA %d" % [
			reload_remaining,
			rifle_ammo,
			RIFLE_STARTING_AMMO,
			rifle_reserve_ammo,
		]
	elif current_weapon == Weapon.RIFLE:
		weapon_label.text = "RIFLE  •  PENTE %d/%d  •  RESERVA %d  •  [R] RECARREGAR" % [
			rifle_ammo,
			RIFLE_STARTING_AMMO,
			rifle_reserve_ammo,
		]
		if GameState.has_lapada_ready():
			weapon_label.text += "  •  [E] LAPADA PRONTA"
	else:
		weapon_label.text = "PEIXEIRA  •  Q PARA TROCAR"
	if stun_remaining > 0.0:
		weapon_label.text += "  •  ATORDOADO"
	if capanga_active:
		weapon_label.text += "  •  ESCADA SELADA"
	else:
		weapon_label.text += "  •  SALA LIMPA"
	weapon_label.text += "  •  %s" % _room_label().to_upper()
	realtime_hud.set_hud_state(
		player_hp,
		maximum_hp,
		100,
		100,
		"RIFLE" if current_weapon == Weapon.RIFLE else "PEIXEIRA",
		rifle_ammo,
		RIFLE_STARTING_AMMO,
		rifle_reserve_ammo,
		GameState.lapada_charges,
		GameState.has_lapada_ready(),
		stun_remaining > 0.0,
		is_reloading,
		reload_remaining,
		RIFLE_RELOAD_DURATION
	)


func _draw() -> void:
	draw_rect(_map_bounds().grow(256.0), COLOR_VOID, true)
	_draw_tiles()
	_draw_room_rocks()
	if _is_initial_dungeon_room():
		_draw_exit_door()
	_draw_blocked_stairs()
	_draw_route_preview()
	_draw_destination()
	if capanga_active and capanga_anchor.position.y <= player_anchor.position.y:
		_draw_capanga()
	_draw_player()
	if capanga_active and capanga_anchor.position.y > player_anchor.position.y:
		_draw_capanga()
	_draw_enemy_indicator()
	_draw_ground_drops()
	_draw_enemy_projectiles()
	_draw_combat_popups()
	_draw_damage_border()


func _draw_ground_drops() -> void:
	for drop in ground_drops:
		var drop_position: Vector2 = drop.get("position", Vector2.ZERO)
		var icon_rect := Rect2(drop_position + Vector2(-12.0, -28.0), Vector2(24.0, 24.0))
		draw_circle(drop_position + Vector2(0.0, 4.0), 8.0, Color(0.08, 0.05, 0.03, 0.4))
		ItemVisualsScript.draw_item(self, icon_rect, str(drop.get("item_id", "")))


func _draw_tiles() -> void:
	for y in range(MAP_SIZE.y):
		for x in range(MAP_SIZE.x):
			var cell := Vector2i(x, y)
			var center := _cell_to_world(cell)
			var color: Color
			if _is_wall(cell):
				color = COLOR_WALL_A if (x + y) % 2 == 0 else COLOR_WALL_B
			else:
				color = COLOR_FLOOR_A if (x + y) % 2 == 0 else COLOR_FLOOR_B
			_draw_diamond(center, color)
			if _is_wall(cell):
				draw_line(center + Vector2(-18.0, 0.0), center + Vector2(0.0, 9.0), COLOR_WALL_EDGE, 2.0)


func _draw_diamond(center: Vector2, color: Color) -> void:
	var points := PackedVector2Array([
		center + Vector2(0.0, -HALF_TILE.y),
		center + Vector2(HALF_TILE.x, 0.0),
		center + Vector2(0.0, HALF_TILE.y),
		center + Vector2(-HALF_TILE.x, 0.0),
	])
	draw_colored_polygon(points, color)
	draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), COLOR_TILE_LINE, 1.0)


func _draw_room_rocks() -> void:
	for rock_cell in _room_obstacle_cells():
		var position := _cell_to_world(rock_cell)
		var top := PackedVector2Array([
			position + Vector2(-19.0, -7.0),
			position + Vector2(0.0, -17.0),
			position + Vector2(19.0, -7.0),
			position + Vector2(0.0, 3.0),
		])
		var left_side := PackedVector2Array([
			top[0],
			top[3],
			position + Vector2(0.0, 11.0),
			position + Vector2(-19.0, 1.0),
		])
		var right_side := PackedVector2Array([
			top[3],
			top[2],
			position + Vector2(19.0, 1.0),
			position + Vector2(0.0, 11.0),
		])
		draw_colored_polygon(left_side, COLOR_ROCK_SIDE.darkened(0.12))
		draw_colored_polygon(right_side, COLOR_ROCK_SIDE)
		draw_colored_polygon(top, COLOR_ROCK_TOP)
		draw_polyline(PackedVector2Array([top[0], top[1], top[2], top[3], top[0]]), COLOR_WALL_EDGE, 1.0)


func _draw_exit_door() -> void:
	var position := _cell_to_world(EXIT_DOOR_CELL)
	draw_rect(Rect2(position + Vector2(-18.0, -34.0), Vector2(36.0, 35.0)), COLOR_DOOR_FRAME, true)
	draw_rect(Rect2(position + Vector2(-13.0, -27.0), Vector2(26.0, 28.0)), COLOR_DOOR, true)
	draw_circle(position + Vector2(7.0, -13.0), 2.0, COLOR_STAIRS_EDGE)


func _draw_blocked_stairs() -> void:
	var position := _cell_to_world(BLOCKED_STAIRS_CELL)
	for step in range(4):
		var width := 30.0 - float(step) * 5.0
		var top := float(step) * 5.0 - 14.0
		draw_rect(Rect2(position + Vector2(-width * 0.5, top), Vector2(width, 4.0)), COLOR_STAIRS, true)
		draw_line(position + Vector2(-width * 0.5, top), position + Vector2(width * 0.5, top), COLOR_STAIRS_EDGE, 1.0)
	if capanga_active:
		draw_arc(position + Vector2(0.0, -3.0), 13.0, 0.0, TAU, 24, COLOR_SEAL, 2.0)
		draw_line(position + Vector2(-9.0, -12.0), position + Vector2(9.0, 6.0), COLOR_SEAL, 2.0)
	else:
		draw_arc(position + Vector2(0.0, -3.0), 13.0, 0.0, TAU, 24, COLOR_MAGIC, 2.0)


func _draw_route_preview() -> void:
	if path_index >= movement_path.size():
		return
	var route_points := PackedVector2Array([player_anchor.position])
	for index in range(path_index, movement_path.size()):
		route_points.append(movement_path[index])
	if route_points.size() >= 2:
		draw_polyline(route_points, COLOR_ROUTE, 2.0, true)


func _draw_destination() -> void:
	if not has_destination:
		return
	draw_circle(destination_marker, 9.0, Color(0.27, 0.84, 0.70, 0.16))
	draw_arc(destination_marker, 9.0, 0.0, TAU, 24, COLOR_MAGIC, 2.0, true)


func _character_draw_rect(position: Vector2) -> Rect2:
	return Rect2(position - CHARACTER_FOOT_ANCHOR, CHARACTER_FRAME_SIZE)


func _character_sprite_region(row: int, animation_state: int, animation_frame: int) -> Rect2:
	var first_column := WALK_FIRST_COLUMN if animation_state == ANIMATION_WALK else IDLE_FIRST_COLUMN
	var frame_count := WALK_FRAME_COUNT if animation_state == ANIMATION_WALK else IDLE_FRAME_COUNT
	var normalized_frame := posmod(animation_frame, frame_count)
	return Rect2(
		float(first_column + normalized_frame) * CHARACTER_FRAME_SIZE.x,
		float(row) * CHARACTER_FRAME_SIZE.y,
		CHARACTER_FRAME_SIZE.x,
		CHARACTER_FRAME_SIZE.y
	)


func _draw_player() -> void:
	var position := player_anchor.position
	draw_circle(position + Vector2(0.0, 7.0), 9.0, Color(0.08, 0.05, 0.03, 0.35))
	if current_weapon == Weapon.RIFLE:
		draw_texture_rect(
			_player_rifle_texture(),
			_character_draw_rect(position),
			false,
			Color("ffd8d0") if player_hit_flash_remaining > 0.0 else Color.WHITE
		)
	else:
		draw_texture_rect_region(
			PLAYER_KNIFE_ATLAS,
			_character_draw_rect(position),
			_player_knife_region(),
			Color("ffd8d0") if player_hit_flash_remaining > 0.0 else Color.WHITE
		)
	if heavy_warning_active:
		var font := ThemeDB.fallback_font
		draw_string(font, position + Vector2(-20.0, -58.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 28, COLOR_ALERT)


func _draw_capanga() -> void:
	if not capanga_active:
		return
	var position := capanga_anchor.position
	draw_circle(position + Vector2(0.0, 7.0), 10.0, Color(0.08, 0.05, 0.03, 0.35))
	match _enemy_visual():
		EnemyVisual.LOBO_PLACEHOLDER:
			_draw_lobo_placeholder(position)
		EnemyVisual.RASGA_PLACEHOLDER:
			_draw_rasga_placeholder(position)
		_:
			var enemy_atlas_row := _enemy_atlas_row()
			draw_texture_rect_region(
				CHARACTER_ATLAS,
				_character_draw_rect(position),
				_character_sprite_region(enemy_atlas_row, capanga_animation_state, capanga_animation_frame),
				Color("ffd0c8") if capanga_hit_flash_remaining > 0.0 else Color.WHITE
			)

func _draw_enemy_indicator() -> void:
	if not _should_draw_enemy_indicator():
		return
	var position := capanga_anchor.position.round()
	var visible_top := position.y - 60.0
	match _enemy_visual():
		EnemyVisual.LOBO_PLACEHOLDER:
			visible_top = position.y - 45.0
		EnemyVisual.RASGA_PLACEHOLDER:
			visible_top = position.y - 51.0
	var font := ThemeDB.fallback_font
	var indicator_rect := _resolve_enemy_indicator_rect(position, visible_top - position.y - 22.0, [])
	_draw_outlined_centered_text(font, indicator_rect.position + Vector2(0.0, 8.0), "NV. %d" % GameState.get_enemy_display_level(), 8)
	_draw_outlined_centered_text(font, indicator_rect.position + Vector2(0.0, 18.0), _enemy_indicator_name().to_upper(), 9)
	var health_rect := Rect2(indicator_rect.position + Vector2(62.0, 22.0), Vector2(36.0, 5.0))
	draw_rect(health_rect, COLOR_HEALTH_BACKGROUND, true)
	var health_width := health_rect.size.x * clampf(capanga_hp / _enemy_max_hp(), 0.0, 1.0)
	draw_rect(Rect2(health_rect.position, Vector2(health_width, health_rect.size.y)), COLOR_ENEMY_HEALTH, true)
	draw_rect(health_rect, COLOR_VOID, false, 1.0)


func _should_draw_enemy_indicator() -> bool:
	if not capanga_active or dungeon_room_id == ROOM_ID_FOUR:
		return false
	var screen_position := get_global_transform_with_canvas() * capanga_anchor.position
	return Rect2(Vector2.ZERO, get_viewport_rect().size).has_point(screen_position)


func _resolve_enemy_indicator_rect(position: Vector2, top_offset: float, occupied: Array[Rect2]) -> Rect2:
	var rect := Rect2(Vector2(position.x - 80.0, position.y + top_offset), Vector2(160.0, 29.0))
	while _indicator_overlaps(rect, occupied):
		rect.position.y -= 12.0
	return rect


func _indicator_overlaps(rect: Rect2, occupied: Array[Rect2]) -> bool:
	for other in occupied:
		if rect.intersects(other):
			return true
	return false


func _draw_outlined_centered_text(font: Font, baseline: Vector2, text: String, font_size: int) -> void:
	for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_string(font, baseline + offset, text, HORIZONTAL_ALIGNMENT_CENTER, 160.0, font_size, Color.BLACK)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, 160.0, font_size, Color("f2dfbd"))


func _draw_lobo_placeholder(position: Vector2) -> void:
	var body_color := Color("ffd0c8") if capanga_hit_flash_remaining > 0.0 else COLOR_LOBO_BODY
	var tail := PackedVector2Array([
		position + Vector2(-15.0, -24.0),
		position + Vector2(-29.0, -32.0),
		position + Vector2(-20.0, -17.0),
	])
	var body := PackedVector2Array([
		position + Vector2(-18.0, -27.0),
		position + Vector2(7.0, -30.0),
		position + Vector2(14.0, -17.0),
		position + Vector2(-13.0, -15.0),
	])
	draw_colored_polygon(tail, COLOR_LOBO_DARK)
	draw_colored_polygon(body, body_color)
	draw_circle(position + Vector2(15.0, -29.0), 9.0, body_color)
	draw_colored_polygon(PackedVector2Array([
		position + Vector2(10.0, -35.0),
		position + Vector2(11.0, -45.0),
		position + Vector2(17.0, -36.0),
	]), COLOR_LOBO_DARK)
	draw_colored_polygon(PackedVector2Array([
		position + Vector2(17.0, -36.0),
		position + Vector2(22.0, -44.0),
		position + Vector2(23.0, -33.0),
	]), COLOR_LOBO_DARK)
	draw_colored_polygon(PackedVector2Array([
		position + Vector2(20.0, -30.0),
		position + Vector2(30.0, -26.0),
		position + Vector2(21.0, -22.0),
	]), COLOR_LOBO_DARK)
	draw_line(position + Vector2(-10.0, -16.0), position + Vector2(-12.0, 0.0), COLOR_LOBO_DARK, 4.0)
	draw_line(position + Vector2(8.0, -17.0), position + Vector2(11.0, 0.0), COLOR_LOBO_DARK, 4.0)
	draw_circle(position + Vector2(19.0, -31.0), 2.0, COLOR_MAGIC)


func _draw_rasga_placeholder(position: Vector2) -> void:
	var body_color := Color("ffd0c8") if capanga_hit_flash_remaining > 0.0 else COLOR_RASGA_BODY
	var left_wing := PackedVector2Array([
		position + Vector2(-3.0, -30.0),
		position + Vector2(-28.0, -42.0),
		position + Vector2(-20.0, -20.0),
		position + Vector2(-5.0, -15.0),
	])
	var right_wing := PackedVector2Array([
		position + Vector2(3.0, -30.0),
		position + Vector2(28.0, -42.0),
		position + Vector2(20.0, -20.0),
		position + Vector2(5.0, -15.0),
	])
	draw_colored_polygon(left_wing, COLOR_RASGA_DARK)
	draw_colored_polygon(right_wing, COLOR_RASGA_DARK)
	draw_circle(position + Vector2(0.0, -25.0), 12.0, body_color)
	draw_circle(position + Vector2(0.0, -42.0), 9.0, body_color)
	draw_colored_polygon(PackedVector2Array([
		position + Vector2(7.0, -44.0),
		position + Vector2(20.0, -40.0),
		position + Vector2(7.0, -37.0),
	]), COLOR_RASGA_DARK)
	draw_circle(position + Vector2(3.0, -44.0), 2.0, COLOR_MAGIC)
	draw_line(position + Vector2(-5.0, -14.0), position + Vector2(-9.0, -3.0), COLOR_RASGA_DARK, 3.0)
	draw_line(position + Vector2(5.0, -14.0), position + Vector2(9.0, -3.0), COLOR_RASGA_DARK, 3.0)


func _draw_enemy_projectiles() -> void:
	for projectile in enemy_projectiles:
		var ground_position: Vector2 = projectile["position"]
		var velocity: Vector2 = projectile["velocity"]
		var direction := velocity.normalized()
		var perpendicular := Vector2(-direction.y, direction.x)
		var position := ground_position + Vector2(0.0, -28.0)
		var tip := position + direction * 10.0
		var tail := position - direction * 8.0
		draw_line(tail - direction * 6.0, tip, Color(0.73, 0.39, 1.0, 0.35), 6.0)
		draw_colored_polygon(PackedVector2Array([
			tip,
			tail + perpendicular * 4.0,
			tail - perpendicular * 4.0,
		]), COLOR_RASGA_PROJECTILE)
		draw_circle(position, 2.5, Color.WHITE)


func _draw_combat_popups() -> void:
	var font := ThemeDB.fallback_font
	for popup in combat_popups:
		var duration := float(popup["duration"])
		var progress := clampf(float(popup["elapsed"]) / duration, 0.0, 1.0)
		var popup_position: Vector2 = popup["position"] + Vector2(-40.0, -60.0 - progress * 24.0)
		var popup_color: Color = popup["color"]
		popup_color.a = 1.0 - progress
		var popup_text := str(popup["text"])
		var popup_size := int(popup["font_size"])
		if bool(popup["bold"]):
			for offset in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0)]:
				draw_string(font, popup_position + offset, popup_text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, popup_size, popup_color)
		draw_string(font, popup_position, popup_text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, popup_size, popup_color)


func _draw_damage_border() -> void:
	if damage_border_remaining <= 0.0:
		return
	var viewport_size := get_viewport_rect().size
	var world_size := Vector2(
		viewport_size.x / maxf(camera.zoom.x, 0.01),
		viewport_size.y / maxf(camera.zoom.y, 0.01)
	)
	var border_rect := Rect2(camera.position - world_size * 0.5, world_size)
	var alpha := 0.65 * clampf(damage_border_remaining / DAMAGE_BORDER_DURATION, 0.0, 1.0)
	draw_rect(border_rect, Color(0.85, 0.08, 0.05, alpha), false, 8.0)
