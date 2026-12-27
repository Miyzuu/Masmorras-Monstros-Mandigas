extends "res://teste_jogo.gd"
## Encostado em qualquer obstáculo, a câmera continua em terceira pessoa.
## godot --headless --path . --fixed-fps 60 --script res://teste_camera.gd


func _initialize() -> void:
	await process_frame
	saves = root.get_node("SaveManager")
	saves.set_storage_root_for_tests("user://teste_camera")
	saves.apply_settings_snapshot(saves.get_default_settings(), false)
	saves.create_new_game(1)
	await abre("res://scenes/exploration.tscn")
	jogo.capanga_active = false
	for c: Vector2i in mapa.PECAS.keys() + mapa.ENTORNO.keys() + mapa.MONTE:
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not mapa.aberta(c + d):
				continue
			mapa.empurra(c + d, -d)
			mapa.leva_para(mapa.hero.position)
			for altura: float in [0.35, -0.2, -1.1]:
				for lado: float in [-0.6, 0.0, 0.6]:
					mapa.giro = Vector3(altura, atan2(-d.x, -d.y) + lado, 0)
					await quadros(8)
					confere("terceira pessoa junto de %s" % c, mapa.modelo.visible and mapa.pivo.get_hit_length() > 2.5, [d, mapa.giro, mapa.pivo.get_hit_length()])
	# a peça na frente some, mantém a sombra e volta quando sai da frente
	var pedra: Node3D = mapa.tapam.keys().filter(func(no: Node3D) -> bool: return mapa.celula(no.position) == mapa.PORTA)[0]
	var bloco: MeshInstance3D = pedra.get_child(0)
	mapa.leva_para(mapa.mundo(mapa.ENTRADA))
	mapa.giro = Vector3(-0.2, PI, 0)
	await quadros(30)
	confere("paredão some", bloco.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, bloco.cast_shadow)
	mapa.giro.y = 0.0
	await quadros(30)
	confere("paredão volta", bloco.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, bloco.cast_shadow)
	for f in DirAccess.get_files_at("user://teste_camera"):
		DirAccess.remove_absolute("user://teste_camera/" + f)
	DirAccess.remove_absolute("user://teste_camera")
	print("TESTE câmera falhas=", falhas)
	quit(falhas)
