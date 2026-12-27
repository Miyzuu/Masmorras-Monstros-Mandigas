extends Node

const SLOT_COUNT := 3
const SAVE_SCHEMA_VERSION := 1
const CHECKPOINT_EXPLORATION := "exploration"
const CHECKPOINT_DUNGEON := "dungeon"
const CHECKPOINT_COMPLETED := "completed"
const EXPLORATION_SCENE := "res://scenes/exploration.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const BOSS_SCENE := "res://scenes/main.tscn"

const DEFAULT_MASTER_VOLUME := 1.0
const DEFAULT_MUSIC_VOLUME := 1.0
const DEFAULT_EFFECTS_VOLUME := 1.0
const DEFAULT_FULLSCREEN := false
const DEFAULT_VSYNC := true
const DEFAULT_RESOLUTION_PRESET := "1152x768"
const CAMERA_MODES := ["terceira", "isometrica"]
# escala: parte da resolução em que o 3D é desenhado; o HUD fica sempre nítido
const QUALITY := {
	"ultra": {"msaa": Viewport.MSAA_4X, "escala": 1.25, "sombra": 8192, "filtro": RenderingServer.SHADOW_QUALITY_SOFT_ULTRA},
	"alta": {"msaa": Viewport.MSAA_4X, "escala": 1.0, "sombra": 4096, "filtro": RenderingServer.SHADOW_QUALITY_SOFT_HIGH},
	"media": {"msaa": Viewport.MSAA_2X, "escala": 0.8, "sombra": 2048, "filtro": RenderingServer.SHADOW_QUALITY_SOFT_LOW},
	"baixa": {"msaa": Viewport.MSAA_DISABLED, "escala": 0.6, "sombra": 0, "filtro": RenderingServer.SHADOW_QUALITY_HARD},
}
const DEFAULT_INTERFACE_SCALE := 1.0
const DEFAULT_INTERFACE_ICONS_VISIBLE := true
const INTERFACE_SCALE_MIN := 0.5
const INTERFACE_SCALE_MAX := 1.0
const INTERFACE_SCALE_STEP := 0.05
const RESOLUTION_PRESETS := {
	"768x512": {"size": Vector2i(768, 512), "fullscreen": false},
	"1152x768": {"size": Vector2i(1152, 768), "fullscreen": false},
	"1536x1024": {"size": Vector2i(1536, 1024), "fullscreen": false},
	"1920x1080": {"size": Vector2i(1920, 1080), "fullscreen": true},
}

var active_slot := 0
var storage_root := "user://"
var master_volume := DEFAULT_MASTER_VOLUME
var music_volume := DEFAULT_MUSIC_VOLUME
var effects_volume := DEFAULT_EFFECTS_VOLUME
var fullscreen_enabled := DEFAULT_FULLSCREEN
var vsync_enabled := DEFAULT_VSYNC
var resolution_preset := DEFAULT_RESOLUTION_PRESET
var camera_mode: String = CAMERA_MODES[0]
var quality := "alta"
var interface_scale := DEFAULT_INTERFACE_SCALE
var interface_icons_visible := DEFAULT_INTERFACE_ICONS_VISIBLE
var exploration_zoom := 1.0
var dungeon_zoom := 1.0
var tutorial_step := 0
var tutorial_completed := false


func _ready() -> void:
	load_settings()
	call_deferred("apply_settings")


func is_valid_slot(slot: int) -> bool:
	return slot >= 1 and slot <= SLOT_COUNT


func has_any_save() -> bool:
	for slot in range(1, SLOT_COUNT + 1):
		var summary := get_slot_summary(slot)
		if bool(summary.get("exists", false)) and bool(summary.get("valid", false)):
			return true
	return false


func create_new_game(slot: int) -> bool:
	if not is_valid_slot(slot):
		return false
	active_slot = slot
	GameState.reset_session()
	Relogio.hora = Relogio.INICIO
	return save_active_slot(CHECKPOINT_EXPLORATION)


func load_slot(slot: int) -> String:
	if not is_valid_slot(slot):
		return ""
	var save_data := _read_slot_data(slot)
	if save_data.is_empty():
		return ""
	var game_state_data: Variant = save_data.get("game_state", {})
	if not game_state_data is Dictionary:
		return ""

	active_slot = slot
	GameState.import_save_data(game_state_data)
	var saved_hour: Variant = save_data.get("hora")
	Relogio.hora = fposmod(saved_hour, 24.0) if saved_hour is float and is_finite(saved_hour) else Relogio.INICIO
	var checkpoint := str(save_data.get("checkpoint", CHECKPOINT_EXPLORATION))
	match checkpoint:
		CHECKPOINT_DUNGEON:
			GameState.dungeon_active = true
			if GameState.get_current_dungeon_room_number() >= GameState.get_implemented_dungeon_room_count():
				return BOSS_SCENE
			return DUNGEON_SCENE
		CHECKPOINT_COMPLETED:
			GameState.dungeon_active = false
			GameState.reset_dungeon_progress()
			GameState.returning_from_dungeon = true
			return EXPLORATION_SCENE
		_:
			GameState.dungeon_active = false
			GameState.returning_from_dungeon = true
			return EXPLORATION_SCENE


func save_active_slot(checkpoint_override: String = "") -> bool:
	if not is_valid_slot(active_slot):
		return false
	var checkpoint := checkpoint_override
	if checkpoint.is_empty():
		checkpoint = _infer_checkpoint()
	var save_data := {
		"schema_version": SAVE_SCHEMA_VERSION,
		"saved_at": _format_local_datetime(),
		"checkpoint": checkpoint,
		"hora": Relogio.hora,
		"game_state": GameState.export_save_data(),
	}
	return _write_slot_data(active_slot, save_data)


func delete_slot(slot: int) -> bool:
	if not is_valid_slot(slot):
		return false
	var path := _slot_path(slot)
	if not FileAccess.file_exists(path):
		return true
	var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if error != OK:
		return false
	if active_slot == slot:
		active_slot = 0
	return true


func get_slot_summary(slot: int) -> Dictionary:
	if not is_valid_slot(slot):
		return {"exists": false, "valid": false}
	var path := _slot_path(slot)
	if not FileAccess.file_exists(path):
		return {
			"exists": false,
			"valid": true,
			"local": "Vazio",
			"saved_at": "",
		}

	var save_data := _read_slot_data(slot)
	if save_data.is_empty():
		return {
			"exists": true,
			"valid": false,
			"local": "Save inválido",
			"saved_at": "",
		}
	var game_state_data: Variant = save_data.get("game_state", {})
	if not game_state_data is Dictionary:
		return {
			"exists": true,
			"valid": false,
			"local": "Save inválido",
			"saved_at": "",
		}
	return {
		"exists": true,
		"valid": true,
		"local": _location_label(save_data, game_state_data),
		"saved_at": str(save_data.get("saved_at", "Data indisponível")),
	}


func set_audio_setting(setting_name: String, value: float) -> void:
	var safe_value := clampf(value, 0.0, 1.0)
	match setting_name:
		"master": master_volume = safe_value
		"music": music_volume = safe_value
		"effects": effects_volume = safe_value
		_: return
	apply_settings()
	save_settings()


func set_fullscreen_enabled(enabled: bool) -> void:
	resolution_preset = "1920x1080" if enabled else DEFAULT_RESOLUTION_PRESET
	fullscreen_enabled = enabled
	apply_settings()
	save_settings()


func set_vsync_enabled(enabled: bool) -> void:
	vsync_enabled = enabled
	apply_settings()
	save_settings()


func get_settings_snapshot() -> Dictionary:
	return {
		"master": master_volume,
		"music": music_volume,
		"effects": effects_volume,
		"resolution": resolution_preset,
		"fullscreen": fullscreen_enabled,
		"vsync": vsync_enabled,
		"camera_mode": camera_mode,
		"quality": quality,
		"interface_scale": interface_scale,
		"interface_icons_visible": interface_icons_visible,
		"exploration_zoom": exploration_zoom,
		"dungeon_zoom": dungeon_zoom,
		"tutorial_step": tutorial_step,
		"tutorial_completed": tutorial_completed,
	}


func get_default_settings() -> Dictionary:
	return {
		"master": DEFAULT_MASTER_VOLUME,
		"music": DEFAULT_MUSIC_VOLUME,
		"effects": DEFAULT_EFFECTS_VOLUME,
		"resolution": DEFAULT_RESOLUTION_PRESET,
		"fullscreen": DEFAULT_FULLSCREEN,
		"vsync": DEFAULT_VSYNC,
		"camera_mode": CAMERA_MODES[0],
		"quality": "alta",
		"interface_scale": DEFAULT_INTERFACE_SCALE,
		"interface_icons_visible": DEFAULT_INTERFACE_ICONS_VISIBLE,
		"exploration_zoom": 1.0,
		"dungeon_zoom": 1.0,
		"tutorial_step": 0,
		"tutorial_completed": false,
	}


func apply_settings_snapshot(settings: Dictionary, persist: bool = true) -> void:
	master_volume = clampf(float(settings.get("master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(settings.get("music", music_volume)), 0.0, 1.0)
	effects_volume = clampf(float(settings.get("effects", effects_volume)), 0.0, 1.0)
	resolution_preset = _sanitize_resolution(str(settings.get("resolution", resolution_preset)))
	fullscreen_enabled = bool(RESOLUTION_PRESETS[resolution_preset]["fullscreen"])
	vsync_enabled = bool(settings.get("vsync", vsync_enabled))
	camera_mode = _sanitize_camera(str(settings.get("camera_mode", camera_mode)))
	quality = _sanitize_quality(str(settings.get("quality", quality)))
	interface_scale = sanitize_interface_scale(float(settings.get("interface_scale", interface_scale)))
	interface_icons_visible = bool(settings.get("interface_icons_visible", interface_icons_visible))
	exploration_zoom = clampf(float(settings.get("exploration_zoom", exploration_zoom)), 0.85, 1.25)
	dungeon_zoom = clampf(float(settings.get("dungeon_zoom", dungeon_zoom)), 1.0, 1.25)
	tutorial_step = maxi(0, int(settings.get("tutorial_step", tutorial_step)))
	tutorial_completed = bool(settings.get("tutorial_completed", tutorial_completed))
	apply_settings()
	if persist:
		save_settings()


func set_tutorial_progress(step: int, completed: bool = false) -> void:
	tutorial_step = maxi(0, step)
	tutorial_completed = completed
	save_settings()


func reset_tutorial() -> void:
	set_tutorial_progress(0, false)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(_settings_path()) != OK:
		return
	master_volume = clampf(float(config.get_value("audio", "master", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
	music_volume = clampf(float(config.get_value("audio", "music", DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)
	effects_volume = clampf(float(config.get_value("audio", "effects", DEFAULT_EFFECTS_VOLUME)), 0.0, 1.0)
	fullscreen_enabled = bool(config.get_value("video", "fullscreen", DEFAULT_FULLSCREEN))
	vsync_enabled = bool(config.get_value("video", "vsync", DEFAULT_VSYNC))
	var legacy_resolution := "1920x1080" if fullscreen_enabled else DEFAULT_RESOLUTION_PRESET
	resolution_preset = _sanitize_resolution(str(config.get_value("video", "resolution", legacy_resolution)))
	fullscreen_enabled = bool(RESOLUTION_PRESETS[resolution_preset]["fullscreen"])
	camera_mode = _sanitize_camera(str(config.get_value("video", "camera_mode", CAMERA_MODES[0])))
	quality = _sanitize_quality(str(config.get_value("video", "quality", "alta")))
	interface_scale = sanitize_interface_scale(float(config.get_value("interface", "scale", DEFAULT_INTERFACE_SCALE)))
	interface_icons_visible = bool(config.get_value("interface", "icons_visible", DEFAULT_INTERFACE_ICONS_VISIBLE))
	exploration_zoom = clampf(float(config.get_value("game", "exploration_zoom", 1.0)), 0.85, 1.25)
	dungeon_zoom = clampf(float(config.get_value("game", "dungeon_zoom", 1.0)), 1.0, 1.25)
	tutorial_step = maxi(0, int(config.get_value("game", "tutorial_step", 0)))
	tutorial_completed = bool(config.get_value("game", "tutorial_completed", false))


func save_settings() -> bool:
	if not _ensure_storage_directory():
		return false
	var config := ConfigFile.new()
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "effects", effects_volume)
	config.set_value("video", "fullscreen", fullscreen_enabled)
	config.set_value("video", "vsync", vsync_enabled)
	config.set_value("video", "resolution", resolution_preset)
	config.set_value("video", "camera_mode", camera_mode)
	config.set_value("video", "quality", quality)
	config.set_value("interface", "scale", interface_scale)
	config.set_value("interface", "icons_visible", interface_icons_visible)
	config.set_value("game", "exploration_zoom", exploration_zoom)
	config.set_value("game", "dungeon_zoom", dungeon_zoom)
	config.set_value("game", "tutorial_step", tutorial_step)
	config.set_value("game", "tutorial_completed", tutorial_completed)
	return config.save(_settings_path()) == OK


func apply_settings() -> void:
	if is_inside_tree() and get_tree().root.has_node("AudioManager"):
		var audio_manager := get_tree().root.get_node("AudioManager")
		audio_manager.call("set_master_volume", master_volume)
		audio_manager.call("set_bgm_volume", music_volume)
		audio_manager.call("set_sfx_volume", effects_volume)

	_apply_quality()
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		_apply_interface_settings()
		return
	var video: Dictionary = RESOLUTION_PRESETS[resolution_preset]
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN
		if bool(video["fullscreen"])
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if not bool(video["fullscreen"]):
		DisplayServer.window_set_size(video["size"])
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED
		if vsync_enabled
		else DisplayServer.VSYNC_DISABLED
	)
	_apply_interface_settings()


func _apply_quality() -> void:
	if not is_inside_tree():
		return
	var nivel: Dictionary = QUALITY[quality]
	var tela := get_tree().root
	tela.msaa_3d = nivel["msaa"]
	tela.scaling_3d_scale = nivel["escala"]
	RenderingServer.directional_soft_shadow_filter_set_quality(nivel["filtro"])
	if nivel["sombra"] > 0:
		RenderingServer.directional_shadow_atlas_set_size(nivel["sombra"], false)
	get_tree().call_group("quality_settings", "apply_quality")


func _apply_interface_settings() -> void:
	if not is_inside_tree():
		return
	get_tree().call_group("interface_scalable", "apply_interface_settings", interface_scale, interface_icons_visible)
	get_tree().call_group("camera_settings", "apply_camera_settings")


func get_camera_zoom(context: String) -> float:
	match context:
		CHECKPOINT_EXPLORATION: return exploration_zoom
		CHECKPOINT_DUNGEON: return dungeon_zoom
		_: return 1.0


func set_camera_zoom(context: String, value: float) -> void:
	if not is_finite(value):
		return
	match context:
		CHECKPOINT_EXPLORATION: exploration_zoom = clampf(value, 0.85, 1.25)
		CHECKPOINT_DUNGEON: dungeon_zoom = clampf(value, 1.0, 1.25)
		_: return
	save_settings()


func _sanitize_resolution(value: String) -> String:
	return value if RESOLUTION_PRESETS.has(value) else DEFAULT_RESOLUTION_PRESET


func _sanitize_camera(value: String) -> String:
	return value if value in CAMERA_MODES else str(CAMERA_MODES[0])


func _sanitize_quality(value: String) -> String:
	return value if QUALITY.has(value) else "alta"


func sanitize_interface_scale(value: float) -> float:
	if not is_finite(value):
		return DEFAULT_INTERFACE_SCALE
	return clampf(snappedf(value, INTERFACE_SCALE_STEP), INTERFACE_SCALE_MIN, INTERFACE_SCALE_MAX)


func set_storage_root_for_tests(new_root: String) -> void:
	storage_root = new_root


func _infer_checkpoint() -> String:
	if GameState.dungeon_active:
		return CHECKPOINT_DUNGEON
	if GameState.dungeon_completed:
		return CHECKPOINT_COMPLETED
	return CHECKPOINT_EXPLORATION


func _location_label(save_data: Dictionary, game_state_data: Dictionary) -> String:
	var checkpoint := str(save_data.get("checkpoint", CHECKPOINT_EXPLORATION))
	if checkpoint == CHECKPOINT_COMPLETED:
		return "Concluída"
	if checkpoint == CHECKPOINT_DUNGEON:
		var saved_room: Variant = game_state_data.get("dungeon_room_index", 0)
		var room_index := clampi(
			int(saved_room) if saved_room is int or saved_room is float else 0,
			0,
			GameState.get_implemented_dungeon_room_count() - 1
		)
		return "Masmorra — Sala %d/%d" % [
			room_index + 1,
			GameState.get_implemented_dungeon_room_count(),
		]
	return "Exploração"


func _format_local_datetime() -> String:
	var datetime := Time.get_datetime_dict_from_system(false)
	return "%02d/%02d/%04d às %02d:%02d" % [
		int(datetime["day"]),
		int(datetime["month"]),
		int(datetime["year"]),
		int(datetime["hour"]),
		int(datetime["minute"]),
	]


func _slot_path(slot: int) -> String:
	return storage_root.path_join("save_slot_%d.json" % slot)


func _settings_path() -> String:
	return storage_root.path_join("settings.cfg")


func _write_slot_data(slot: int, save_data: Dictionary) -> bool:
	if not _ensure_storage_directory():
		return false
	# Só substitui o checkpoint anterior depois de gravar e fechar a cópia completa.
	var save_path := ProjectSettings.globalize_path(_slot_path(slot))
	var temporary_path := save_path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(save_data, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error == OK and DirAccess.rename_absolute(temporary_path, save_path) == OK:
		return true
	DirAccess.remove_absolute(temporary_path)
	return false


func _read_slot_data(slot: int) -> Dictionary:
	var file := FileAccess.open(_slot_path(slot), FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return {}
	var schema_version: Variant = parsed.get("schema_version", 0)
	if not (schema_version is int or schema_version is float) or schema_version != SAVE_SCHEMA_VERSION:
		return {}
	if not parsed.get("game_state") is Dictionary:
		return {}
	if str(parsed.get("checkpoint", CHECKPOINT_EXPLORATION)) not in [
		CHECKPOINT_EXPLORATION, CHECKPOINT_DUNGEON, CHECKPOINT_COMPLETED,
	]:
		return {}
	return parsed


func _ensure_storage_directory() -> bool:
	var absolute_root := ProjectSettings.globalize_path(storage_root)
	if DirAccess.dir_exists_absolute(absolute_root):
		return true
	return DirAccess.make_dir_recursive_absolute(absolute_root) == OK
