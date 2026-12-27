extends SceneTree
## Capim e miudezas: lugar, reação a quem passa e qualidade baixa. Roda em verificar.sh
var falhas := 0


func confere(nome: String, certo: bool, valor: Variant = "") -> void:
	if not certo:
		falhas += 1
		printerr("FALHA ", nome, " ", valor)


func _initialize() -> void:
	await process_frame
	var saves := root.get_node("SaveManager")
	saves.set_storage_root_for_tests("user://teste_vegetacao")
	saves.apply_settings_snapshot({"quality": "alta"}, false)
	var mapa: Node3D = load("res://mapa.tscn").instantiate()
	root.add_child(mapa)
	mapa.set_physics_process(false)
	mapa.jogo.set_physics_process(false)
	await process_frame
	await process_frame

	var lotes := mapa.find_children("*", "MultiMeshInstance3D", true, false).filter(func(no: Node) -> bool: return not no.is_in_group("sempre"))
	var total := 0
	for no: MultiMeshInstance3D in lotes:
		total += no.multimesh.instance_count
	confere("miudezas no mapa", total > 1500, total)
	# pela regra, não pelas instâncias: sem janela o Godot não guarda a posição delas
	for y in mapa.BOARD.y:
		for x in mapa.BOARD.x:
			var c := Vector2i(x, y)
			if mapa.is_road(c):
				confere("estrada sem capim", not mapa.vegetacao.cabe(mapa.mundo(c), false), c)
	for c: Vector2i in mapa.MONTE + [mapa.ENTRADA]:
		confere("porta limpa", not mapa.vegetacao.cabe(mapa.mundo(c), true), c)

	# só o capim deita; cacto é rígido, arbusto só treme na ponta. Folha e graveto não fazem sombra
	for par: Array in [["mandacaru", 0.0, 0.0], ["xique_xique", 0.0, 0.0], ["cacto_flor", 0.0, 0.0], ["arbusto", 0.01, 0.1], ["capim", 0.11, 1.0]]:
		var forca: float = Formas.new().call(par[0], 3).surface_get_material(0).get_shader_parameter("balanco")
		confere("vento em " + par[0], forca >= par[1] and forca <= par[2], forca)
	var com_sombra := 0
	for no: MultiMeshInstance3D in lotes:
		if no.get_parent().get_parent() == mapa and no.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			var mat: Material = no.multimesh.mesh.surface_get_material(0)
			com_sombra += no.multimesh.instance_count if mat is ShaderMaterial else 0
	confere("capim faz sombra", com_sombra >= 790, com_sombra)

	# quem passa: Lampião, Capanga e as duas bolas; quem some não empurra
	mapa.hero.position = Vector3(3, 0, 2)
	mapa.hero.reset_physics_interpolation()
	mapa.jogo.capanga.visible = false
	for i in 3:
		await process_frame
	var corpos: Projection = mapa.vegetacao.corpos()
	confere("segue o Lampião", corpos.x.distance_to(Vector4(3, mapa.vegetacao.CORPO, 2, 0)) < 0.01, corpos.x)
	confere("Capanga sumido não empurra", corpos.y.y == 0.0, corpos.y)
	confere("bola empurra", corpos.z.y > 0.0, corpos.z)

	saves.apply_settings_snapshot({"quality": "baixa"}, false)
	await process_frame
	confere("some na qualidade baixa", lotes.all(func(no: Node3D) -> bool: return not no.visible))
	print("TESTE vegetação falhas=", falhas, " miudezas=", total)
	quit(falhas)
