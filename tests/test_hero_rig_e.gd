extends SceneTree

const RIG_SCENE := "res://scenes/characters/hero_rig_e.tscn"
const PREVIEW_SCENE := "res://scenes/debug/hero_rig_e_preview.tscn"
const REFERENCE_TEXTURE := "res://assets/art/characters/rig/e/reference_e_128.png"

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed_rig := load(RIG_SCENE) as PackedScene
	_expect(packed_rig != null, "A cena do rig E deve carregar.")
	_expect(load(PREVIEW_SCENE) is PackedScene, "A cena isolada de preview deve carregar.")
	if packed_rig == null:
		_finish()
		return

	var rig := packed_rig.instantiate() as SubViewport
	root.add_child(rig)
	await process_frame
	rig.call("show_rest_pose")
	await process_frame
	await process_frame

	_expect(rig.size == Vector2i(64, 64), "O SubViewport deve medir 64x64.")
	_expect(rig.transparent_bg, "O SubViewport deve preservar transparência.")
	var art := rig.get_node("Art128") as Node2D
	_expect(art.scale == Vector2(0.5, 0.5), "Art128 deve reduzir o pacote 128px para 64px.")
	_expect(art.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Art128 deve usar nearest.")

	var animation_player := rig.get_node("AnimationPlayer") as AnimationPlayer
	var animation := animation_player.get_animation("walk_e")
	_expect(animation != null, "AnimationPlayer deve conter walk_e.")
	if animation != null:
		_expect(is_equal_approx(animation.length, 0.6), "O loop deve durar 0,6 s.")
		_expect(animation.loop_mode == Animation.LOOP_LINEAR, "walk_e deve repetir em loop.")
		for track in animation.get_track_count():
			_expect(animation.track_get_key_count(track) == 7, "Cada track deve conter seis poses e a chave de fechamento.")
			_expect(_values_equal(animation.track_get_key_value(track, 0), animation.track_get_key_value(track, 6)), "A última chave deve fechar exatamente na primeira.")

	var reference := Image.load_from_file(ProjectSettings.globalize_path(REFERENCE_TEXTURE))
	var composed: Image = rig.call("compose_rest_image")
	var rest_diff := _pixel_diff(composed, reference)
	_expect(rest_diff == 0, "A composição cutout parada deve ser idêntica à fonte E em 128px; diff=%d." % rest_diff)
	var reference_64 := reference.duplicate()
	reference_64.resize(64, 64, Image.INTERPOLATE_NEAREST)
	var composed_64 := composed.duplicate()
	composed_64.resize(64, 64, Image.INTERPOLATE_NEAREST)
	var reduced_diff := _pixel_diff(composed_64, reference_64)
	_expect(reduced_diff == 0, "O repouso reduzido por nearest deve manter pixel-diff zero; diff=%d." % reduced_diff)
	var source_baseline: int = int(reference.get_used_rect().end.y) - 1
	_expect(source_baseline == 120, "A fonte deve preservar o baseline aprovado em y=120; medido=%d." % source_baseline)

	var sprites := rig.find_children("*", "Sprite2D", true, false)
	_expect(sprites.size() == 17, "O rig deve conter as 17 peças aprovadas.")
	for sprite_value in sprites:
		var sprite := sprite_value as Sprite2D
		_expect(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "%s deve usar nearest." % sprite.name)
		_expect(_binary_alpha(sprite.texture.get_image()), "%s deve manter alpha binário." % sprite.name)

	_test_motion_limits(rig, animation_player)

	if DisplayServer.get_name() != "headless":
		rig.call("show_rest_pose")
		var reference_viewport := SubViewport.new()
		reference_viewport.transparent_bg = true
		reference_viewport.size = Vector2i(64, 64)
		reference_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var reference_sprite := Sprite2D.new()
		reference_sprite.texture = load(REFERENCE_TEXTURE) as Texture2D
		reference_sprite.centered = false
		reference_sprite.position = Vector2(0.0, 1.0)
		reference_sprite.scale = Vector2(0.5, 0.5)
		reference_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		reference_viewport.add_child(reference_sprite)
		root.add_child(reference_viewport)
		await process_frame
		await process_frame
		var rendered := rig.get_texture().get_image()
		var rendered_reference := reference_viewport.get_texture().get_image()
		var rendered_diff := _pixel_diff(rendered, rendered_reference)
		if rendered_diff != 0:
			rendered.save_png(OS.get_environment("TEMP").path_join("hero_rig_e_rendered.png"))
			rendered_reference.save_png(OS.get_environment("TEMP").path_join("hero_rig_e_reference.png"))
			var rendered_large := rendered.duplicate()
			rendered_large.resize(512, 512, Image.INTERPOLATE_NEAREST)
			rendered_large.save_png(OS.get_environment("TEMP").path_join("hero_rig_e_rendered_8x.png"))
			var reference_large := rendered_reference.duplicate()
			reference_large.resize(512, 512, Image.INTERPOLATE_NEAREST)
			reference_large.save_png(OS.get_environment("TEMP").path_join("hero_rig_e_reference_8x.png"))
		_expect(rendered_diff == 0, "O repouso renderizado no SubViewport deve ter pixel-diff zero; diff=%d." % rendered_diff)
		var rendered_baseline: int = int(rendered.get_used_rect().end.y) - 1
		_expect(rendered_baseline == 60, "O baseline renderizado deve permanecer em y=60; medido=%d." % rendered_baseline)
		reference_viewport.queue_free()

	rig.queue_free()
	await process_frame
	_finish()


func _test_motion_limits(rig: SubViewport, animation_player: AnimationPlayer) -> void:
	var pelvis := rig.get_node("Art128/Pelvis") as Node2D
	var torso := rig.get_node("Art128/Pelvis/Torso") as Node2D
	var rifle := rig.get_node("Art128/Pelvis/Torso/Rifle") as Node2D
	var back_boot := rig.get_node("Art128/Pelvis/BackThigh/BackShin/BackBoot") as Node2D
	var front_boot := rig.get_node("Art128/Pelvis/FrontThigh/FrontShin/FrontBoot") as Node2D
	var grip_far := rig.get_node("Art128/Pelvis/Torso/Rifle/GripFar") as Node2D
	var grip_near := rig.get_node("Art128/Pelvis/Torso/Rifle/GripNear") as Node2D
	_expect(grip_far.get_node("HandFar") is Sprite2D, "A mão distante deve ser filha do grip distante.")
	_expect(grip_near.get_node("HandNear") is Sprite2D, "A mão próxima deve ser filha do grip próximo.")

	animation_player.seek(0.0, true)
	var rest_back_boot := back_boot.global_position
	var rest_front_boot := front_boot.global_position
	var rest_grip_far := grip_far.global_position
	var rest_grip_near := grip_near.global_position
	var rest_rifle := rifle.global_position
	var rest_rifle_rotation := rifle.global_rotation

	for time in [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6]:
		animation_player.seek(time, true)
		_expect(absf(pelvis.position.y - 80.0) <= 2.0, "A pelve deve deslocar no máximo 2 px.")
		_expect(absf(rad_to_deg(pelvis.rotation)) <= 2.0, "A pelve deve girar no máximo 2°.")
		_expect(absf(rad_to_deg(torso.rotation)) <= 3.0, "O torso deve girar no máximo 3°.")
		_expect(back_boot.global_position.distance_to(rest_back_boot) <= 1.0, "O pé distante deve permanecer até 1 px da origem.")
		_expect(front_boot.global_position.distance_to(rest_front_boot) <= 1.0, "O pé próximo deve permanecer até 1 px da origem.")
		_expect(grip_far.global_position.distance_to(rest_grip_far) <= 1.0, "O grip distante deve permanecer até 1 px da origem.")
		_expect(grip_near.global_position.distance_to(rest_grip_near) <= 1.0, "O grip próximo deve permanecer até 1 px da origem.")
		_expect(rifle.global_position.distance_to(rest_rifle) <= 1.0, "O rifle deve deslocar no máximo 1 px.")
		_expect(absf(rad_to_deg(rifle.global_rotation - rest_rifle_rotation)) <= 1.0, "O rifle deve girar no máximo 1°.")


func _pixel_diff(first: Image, second: Image) -> int:
	if first.get_size() != second.get_size():
		return -1
	var differences := 0
	for y in first.get_height():
		for x in first.get_width():
			var first_pixel := first.get_pixel(x, y)
			var second_pixel := second.get_pixel(x, y)
			if is_zero_approx(first_pixel.a) and is_zero_approx(second_pixel.a):
				continue
			if first_pixel != second_pixel:
				differences += 1
	return differences


func _binary_alpha(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var alpha := image.get_pixel(x, y).a
			if not is_zero_approx(alpha) and not is_equal_approx(alpha, 1.0):
				return false
	return true


func _values_equal(first: Variant, second: Variant) -> bool:
	if first is Vector2 and second is Vector2:
		return (first as Vector2).is_equal_approx(second as Vector2)
	if first is float and second is float:
		return is_equal_approx(first, second)
	return first == second


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	if failures.is_empty():
		print("TESTE_HERO_RIG_E_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)
