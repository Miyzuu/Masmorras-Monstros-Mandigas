extends SceneTree
## Regras do 2D no mapa 3D: combate, porta, menus, câmera, relógio, sol e lua.
## godot --headless --path . --fixed-fps 60 --script res://teste_jogo.gd

var falhas := 0
var mapa: Node3D
var jogo: Node2D
var estado: Node
var saves: Node
var relogio: Node


func _initialize() -> void:
	await process_frame
	estado = root.get_node("GameState")
	saves = root.get_node("SaveManager")
	relogio = root.get_node("Relogio")
	saves.set_storage_root_for_tests("user://teste_jogo")
	saves.apply_settings_snapshot(saves.get_default_settings(), false)
	saves.create_new_game(1)
	await abre("res://scenes/exploration.tscn")

	for c in [Vector2i(0, 0), Vector2i(15, 4), Vector2i(-4, 15)]:
		var p: Vector2 = jogo._cell_to_world(c)
		confere("conversão %s" % c, jogo.para_3d(p).is_equal_approx(mapa.mundo(c)) and jogo.para_2d(mapa.mundo(c)).is_equal_approx(p), p)
	confere("início", mapa.celula(mapa.hero.position) == Vector2i(1, 10), mapa.hero.position)

	var hud = jogo.realtime_hud
	var inicio: Vector2 = hud.player_uv
	confere("minimapa da grade 3D", hud.terrain != null and hud.terrain.get_size() == Vector2(mapa.grade.region.size), inicio)
	for porcentagem in range(50, 101, 5):
		var escala := porcentagem / 100.0
		hud.apply_interface_settings(escala, true)
		jogo.inventory_ui.apply_interface_settings(escala, true)
		var nivel: Rect2 = hud.get_level_button_rect()
		var ouro: Rect2 = hud.get_gold_button_rect()
		var tela: Rect2 = hud.get_viewport_rect()
		confere("cliques do HUD a %d%%" % porcentagem, tela.encloses(nivel) and tela.encloses(ouro) and not nivel.intersects(ouro), [nivel, ouro])
		confere("escala do HUD a %d%%" % porcentagem, is_equal_approx(ouro.size.x, hud.GOLD_BUTTON_RECT.size.x * escala) and is_equal_approx(jogo.inventory_ui.quick_inventory_button.scale.x, escala), ouro)

	# relógio: 2,4 h reais por dia; sol e lua sempre opostos e andando
	relogio.hora = 0.0
	relogio._process(2.4 * 3600.0 / 4.0)
	confere("um quarto do dia", is_equal_approx(relogio.hora, 6.0), relogio.hora)
	for caso in [[12.0, true, false], [0.0, false, true], [8.0, true, false], [20.0, false, true]]:
		mapa.ceu.ilumina(caso[0])
		confere("sol e lua às %d h" % caso[0], mapa.ceu.sol.visible == caso[1] and mapa.ceu.lua.visible == caso[2], [mapa.ceu.sol.visible, mapa.ceu.lua.visible])
	var claridade: Array = [7.0, 9.0, 12.0, 15.0, 17.0].map(func(h: float) -> float:
		mapa.ceu.ilumina(h)
		return mapa.ceu.sol.light_energy + mapa.ceu.env.ambient_light_energy)
	confere("mais claro ao meio-dia", claridade[0] < claridade[1] and claridade[1] < claridade[2] and claridade[2] > claridade[3] and claridade[3] > claridade[4], claridade)
	mapa.ceu.ilumina(9.0)
	var s9: Vector3 = mapa.ceu.sol.global_basis.z
	mapa.ceu.ilumina(9.1)
	confere("sol anda", s9.angle_to(mapa.ceu.sol.global_basis.z) > 0.02, s9)
	confere("nasce em +X", mapa.ceu.rumo(7.0).x > 0.9 and mapa.ceu.rumo(17.0).x < -0.9, "")

	# a porta trancada não pergunta nada
	mapa.leva_para(mapa.mundo(mapa.ENTRADA))
	await quadros(5)
	confere("porta trancada", not jogo.dungeon_prompt_visible, "")
	confere("marcador acompanha Lampião", hud.player_uv.x > inicio.x and hud.player_uv.y < inicio.y and hud.facing.is_normalized(), hud.player_uv)

	# o Capanga persegue, bate e o aparo funciona
	mapa.leva_para(jogo.para_3d(jogo.capanga_anchor.position) + Vector3(3.8, 0, 0))
	jogo.current_weapon = jogo.Weapon.KNIFE
	var vida: int = estado.player_hp
	await quadros(240)
	confere("Capanga ataca", estado.player_hp < vida, [vida, estado.player_hp, jogo.capanga_state])
	confere("Capanga na tela", jogo.capanga.visible and jogo.capanga.position.is_equal_approx(jogo.para_3d(jogo.capanga_anchor.position)), jogo.capanga.position)
	jogo.heavy_warning_active = true
	jogo.heavy_warning_remaining = 0.7
	tecla(KEY_SPACE)
	await quadros(2)
	confere("aparo", not jogo.heavy_warning_active and jogo.stun_remaining == 0.0, jogo.stun_remaining)

	# peixeira: o clique saca e golpeia
	mapa.leva_para(jogo.para_3d(jogo.capanga_anchor.position) + Vector3(1.0, 0, 0))
	mapa.giro.y = PI / 2 # olha para o Capanga
	jogo.player_attack_cooldown = 0.0
	mapa.combate.ataca()
	await quadros(6)
	confere("golpe animado", mapa.combate.golpe < 0.2 and mapa.armas.saque.peixeira > 0.0, mapa.combate.golpe)

	# potes da cintura seguem as Poções de Vida do inventário
	var potes: Array = mapa.modelo.find_children("Pote_*", "MeshInstance3D", true, false)
	var visiveis := func() -> int: return potes.filter(func(p: Node3D) -> bool: return p.visible).size()
	confere("sem poção, sem potes", potes.size() == 4 and visiveis.call() == 0, visiveis.call())
	estado.add_inventory_item(estado.ITEM_HEALTH_POTION, 1)
	confere("1 poção, 1 pote", visiveis.call() == 1, visiveis.call())
	for n: int in [2, 3, 4, 5]:
		estado.add_inventory_item(estado.ITEM_HEALTH_POTION, 1)
		confere("%d poções" % n, visiveis.call() == mini(n, 4), visiveis.call())
	for i in 5:
		estado.player_hp = 50
		estado.use_health_potion()
	confere("usou a última, potes somem", visiveis.call() == 0, visiveis.call())

	# rifle: gasta bala; matar dá XP e destranca a porta
	jogo.weapon_switch_cooldown = 0.0
	tecla(KEY_Q)
	await quadros(2)
	confere("Q troca de arma", jogo.current_weapon == jogo.Weapon.RIFLE, jogo.current_weapon)
	var balas: int = estado.rifle_ammo
	jogo.player_attack_cooldown = 0.0
	jogo.golpeia(0.0, 0.99)
	confere("tiro gasta bala", estado.rifle_ammo == balas - 1, estado.rifle_ammo)
	tecla(KEY_R)
	await quadros(100)
	confere("R recarrega", estado.rifle_ammo >= balas - 1 and not jogo.is_reloading, estado.rifle_ammo)
	estado.lapada_charges = 3
	tecla(KEY_E)
	await quadros(2)
	confere("Lapada Seca mata", not jogo.capanga_active and not jogo.capanga.visible, jogo.capanga_hp)
	confere("XP", estado.has_xp_rewarded(estado.XP_SOURCE_EXTERIOR_CAPANGA), "")

	# F bebe: cura na hora, o gesto leva o pote à boca e só depois ele some da cintura
	while estado.get_item_count(estado.ITEM_HEALTH_POTION) > 0: # o espólio do Capanga pode trazer uma
		estado.player_hp = 1
		estado.use_health_potion()
	estado.add_inventory_item(estado.ITEM_HEALTH_POTION, 2)
	estado.player_hp = 20
	var cura := roundi(estado.get_player_max_hp() * 0.3)
	var gesto: SkeletonModifier3D = mapa.bebe
	var esqueleto: Skeleton3D = gesto.get_skeleton()
	var goles := [0]
	gesto.gole.connect(func() -> void: goles[0] += 1)
	tecla(KEY_F)
	await quadros(3)
	confere("F bebe", estado.player_hp == 20 + cura and gesto.active and gesto.pote == 2, [estado.player_hp, gesto.pote])
	confere("pote fica até acabar", visiveis.call() == 2, visiveis.call())
	tecla(KEY_F)
	await quadros(3)
	confere("segunda poção espera a vez", estado.player_hp == 20 + cura * 2 and gesto.pendentes == 2 and visiveis.call() == 2, [gesto.pendentes, visiveis.call()])
	var perto := [INF]
	var mede := func() -> void:
		var boca: Vector3 = esqueleto.get_bone_global_pose(esqueleto.find_bone("cabeca")) * gesto.BOCA
		perto[0] = minf(perto[0], boca.distance_to(esqueleto.get_bone_global_pose(esqueleto.find_bone("pote_2")).origin))
	gesto.modification_processed.connect(mede)
	await quadros(175)
	gesto.modification_processed.disconnect(mede)
	confere("pote chega à boca", perto[0] < 0.02 and goles[0] == 1, [perto[0], goles[0]])
	confere("bebe a segunda", gesto.pote == 1 and visiveis.call() == 1, [gesto.pote, visiveis.call()])
	await quadros(180)
	confere("terminou de beber", not gesto.active and gesto.pendentes == 0 and visiveis.call() == 0 and goles[0] == 2, [gesto.pendentes, visiveis.call(), goles[0]])

	for i in 4:
		gesto.toma(0)
	confere("fila de goles tem limite", gesto.pendentes == 2, gesto.pendentes)
	gesto.pote = 4
	gesto.pendentes = 1
	confere("vendeu o resto bebendo: só o da mão", [1, 2, 3, 4].map(func(i: int) -> bool: return gesto.aparece(i, 0)) == [false, false, false, true], "")
	gesto.cancela()

	# rosto: dano fecha os olhos, ferido entristece, mirando fecha só o esquerdo
	var rosto: Node = hud.retrato.rosto
	var forma := func(nome: String) -> float: return mapa.modelo.find_child("Cabeca", true, false).get_blend_shape_value(rosto.FORMAS.find(nome))
	estado.player_hp = estado.get_player_max_hp()
	await quadros(60)
	confere("rosto calmo", rosto.pecas.size() == 4 and forma.call("cenho") < 0.05, forma.call("cenho"))
	estado.player_hp -= 5
	await quadros(12)
	confere("cara de dano", forma.call("cenho") > 0.7 and forma.call("fecha_D") > 0.5, forma.call("cenho"))
	estado.player_hp = 5
	await quadros(90)
	confere("cara de ferido", forma.call("aflito") > 0.5 and forma.call("cenho") < 0.6, forma.call("aflito"))
	estado.player_hp = estado.get_player_max_hp()

	var maxima: int = estado.get_player_max_hp()
	estado.player_hp = maxima - 1
	estado.equipment_changed.emit()
	await quadros(3)
	confere("trocar armadura não é dano", rosto.dano == 0.0, rosto.dano)
	estado.player_hp = maxima

	# C abre e fecha a armadura; a escolha fica guardada
	var aberta: bool = hud.armadura_aberta
	tecla(KEY_C)
	await quadros(20)
	confere("C alterna a armadura", hud.armadura_aberta != aberta and hud.abertura == float(not aberta), hud.abertura)
	tecla(KEY_C)
	await quadros(20)
	confere("C volta", hud.armadura_aberta == aberta, hud.armadura_aberta)

	# menus pausam e fecham
	for caso in [[KEY_I, "inventory_ui", "is_inventory_open"], [KEY_P, "shop_ui", "is_shop_open"], [KEY_ESCAPE, "pause_menu", "is_menu_open"]]:
		tecla(caso[0])
		await quadros(2)
		confere("abre " + caso[1], jogo.get(caso[1]).call(caso[2]) and paused, "")
		tecla(KEY_ESCAPE)
		await quadros(2)
		confere("fecha " + caso[1], not jogo.get(caso[1]).call(caso[2]) and not paused, "")

	# Esc > Configurações > Vídeo > Câmera, clicando
	tecla(KEY_ESCAPE)
	await quadros(2)
	var painel: Control = jogo.pause_menu.settings_panel
	jogo.pause_menu._handle_click(jogo.pause_menu._main_button_rects()["settings"].get_center())
	painel._handle_click(painel._category_rect(1).get_center())
	painel._handle_click(painel._option_rect(3).get_center())
	painel._handle_click(painel._action_buttons()["apply"].get_center())
	tecla(KEY_ESCAPE)
	await quadros(3)
	confere("câmera isométrica", not paused and mapa.em_iso and mapa.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, [paused, mapa.em_iso])
	saves.camera_mode = "terceira"
	saves.load_settings()
	confere("câmera salva", saves.camera_mode == "isometrica", saves.camera_mode)
	saves.apply_settings_snapshot({"camera_mode": "terceira"})
	await quadros(3)
	confere("volta à terceira pessoa", not mapa.em_iso and mapa.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, mapa.em_iso)

	# qualidade baixa: sem sombras nem miúdos, 3D em resolução menor; fica salva
	saves.apply_settings_snapshot({"quality": "baixa"})
	mapa.ceu.ilumina(12.0)
	var capim: Array = mapa.find_children("*", "MultiMeshInstance3D", true, false)
	confere("qualidade baixa", not mapa.ceu.sol.shadow_enabled and root.scaling_3d_scale < 0.7 and not capim[0].visible, [root.scaling_3d_scale, capim.size()])
	saves.quality = "alta"
	saves.load_settings()
	confere("qualidade salva", saves.quality == "baixa", saves.quality)
	saves.apply_settings_snapshot({"quality": "alta"})
	mapa.ceu.ilumina(12.0)
	confere("volta à qualidade alta", mapa.ceu.sol.shadow_enabled and root.scaling_3d_scale == 1.0 and capim[0].visible, root.scaling_3d_scale)

	# Ultra: troca os materiais, espalha miúdos e desfaz tudo ao sair
	var chao: MeshInstance3D = mapa.get_children().filter(func(no: Node) -> bool: return no is MeshInstance3D and no.mesh is PlaneMesh and no.mesh.size.x > 100.0)[0]
	var ultra: Node3D = mapa.get_children().filter(func(no: Node) -> bool: return no.get_script() == load("res://ultra.gd"))[0]
	for volta in 2:
		saves.apply_settings_snapshot({"quality": "ultra"})
		await quadros(2)
		confere("Ultra ligado", ultra.visible and ultra.get_child_count() > 20 and chao.get_active_material(0).shader.code.count("#define ULTRA") == 1 and ultra.feitos.size() > 8, [ultra.get_child_count(), ultra.feitos.size()])
		saves.apply_settings_snapshot({"quality": "alta"})
		await quadros(2)
		confere("Ultra desfeito", not ultra.visible and chao.get_active_material(0) == chao.mesh.material and mapa.find_children("*", "GeometryInstance3D", true, false).all(func(no: GeometryInstance3D) -> bool: return not no.has_meta("sem_ultra") and (no.material_override == null or not ultra.pares.values().has(no.material_override))), "")

	# hora vai no save; porta liberada pergunta e leva à masmorra
	relogio.hora = 20.5
	saves.save_active_slot()
	relogio.hora = 1.0
	confere("carrega o save", saves.load_slot(1) == "res://scenes/exploration.tscn" and absf(relogio.hora - 20.5) < 0.01, relogio.hora)
	mapa.leva_para(mapa.mundo(Vector2i(15, 6)))
	await quadros(5)
	mapa.ir_para(mapa.mundo(mapa.PORTA))
	await quadros(240)
	confere("porta pergunta", jogo.dungeon_prompt_visible, mapa.hero.position)
	relogio.hora = 21.51
	await quadros(3)
	confere("relógio do HUD anda com a pergunta aberta", jogo.realtime_hud.drawn_time == "21:30", jogo.realtime_hud.drawn_time)
	tecla(KEY_ENTER)
	await quadros(60)
	confere("entra na masmorra", current_scene != null and current_scene.scene_file_path == "res://scenes/dungeon.tscn", current_scene)
	current_scene._prepare_dungeon_exit()
	await abre("res://scenes/exploration.tscn")
	confere("volta na porta", mapa.celula(mapa.hero.position) == mapa.ENTRADA, mapa.hero.position)

	# derrota devolve ao início
	jogo.scene_transitioning = false
	jogo._handle_player_defeat()
	confere("derrota volta ao início", mapa.celula(mapa.hero.position) == Vector2i(1, 10), mapa.hero.position)

	for f in DirAccess.get_files_at("user://teste_jogo"):
		DirAccess.remove_absolute("user://teste_jogo/" + f)
	DirAccess.remove_absolute("user://teste_jogo")
	print("TESTE jogo falhas=", falhas)
	quit(falhas)


func abre(cena: String) -> void:
	change_scene_to_file(cena)
	await quadros(4)
	mapa = current_scene
	jogo = mapa.jogo


func quadros(n: int) -> void:
	for i in n:
		await physics_frame


func tecla(k: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = p
		Input.parse_input_event(e)


func confere(nome: String, ok: bool, valor: Variant) -> void:
	if not ok:
		falhas += 1
		printerr("FALHA ", nome, " ", valor)
