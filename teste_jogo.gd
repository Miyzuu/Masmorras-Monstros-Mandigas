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

	# peixeira parado: toca o soco e volta
	mapa.leva_para(jogo.para_3d(jogo.capanga_anchor.position) + Vector3(1.0, 0, 0))
	jogo.player_attack_cooldown = 0.0
	await quadros(6)
	confere("golpe animado", mapa.loco.clipe == "soco", mapa.loco.clipe)

	# rifle: gasta bala; matar dá XP e destranca a porta
	jogo.weapon_switch_cooldown = 0.0
	tecla(KEY_Q)
	await quadros(2)
	confere("Q troca de arma", jogo.current_weapon == jogo.Weapon.RIFLE, jogo.current_weapon)
	var balas: int = estado.rifle_ammo
	jogo.player_attack_cooldown = 0.0
	jogo._attempt_auto_attack(0.0, 0.99)
	confere("tiro gasta bala", estado.rifle_ammo == balas - 1, estado.rifle_ammo)
	tecla(KEY_R)
	await quadros(100)
	confere("R recarrega", estado.rifle_ammo >= balas - 1 and not jogo.is_reloading, estado.rifle_ammo)
	estado.lapada_charges = 3
	tecla(KEY_E)
	await quadros(2)
	confere("Lapada Seca mata", not jogo.capanga_active and not jogo.capanga.visible, jogo.capanga_hp)
	confere("XP", estado.has_xp_rewarded(estado.XP_SOURCE_EXTERIOR_CAPANGA), "")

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
