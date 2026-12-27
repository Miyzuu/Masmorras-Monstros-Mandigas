extends SceneTree
# Godot 4.7 --fixed-fps 60 --disable-vsync --script benchmark_3d.gd -- <pasta absoluta de resultados> [--qualidade=ultra] [--partes]
# --partes: em vez das vistas, desliga uma parte por vez e mede quanto o quadro encurta.
func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var destino := args[0] if args.size() else "user://benchmark"
	DirAccess.make_dir_recursive_absolute(destino)
	var saves := root.get_node("SaveManager")
	saves.set_storage_root_for_tests("user://benchmark_saves")
	var cfg: Dictionary = saves.get_default_settings()
	cfg.vsync = false
	cfg.resolution = "1152x768"
	for a in args:
		if a.begins_with("--qualidade="):
			cfg.quality = a.get_slice("=", 1)
	saves.apply_settings_snapshot(cfg, false)
	seed(12345)
	var inicio := Time.get_ticks_usec()
	var mapa = load("res://mapa.tscn").instantiate()
	root.add_child(mapa)
	root.gui_disable_input = true # clique ou tecla na janela abriria menus e estragaria a medida
	var carga := (Time.get_ticks_usec() - inicio) / 1000.0
	mapa.camera_segue = false
	# Para comparar pixels, fixe poeira e bolas de graveto (usam tempo real).
	var comparar := args.has("--comparar")
	if comparar:
		mapa.set_process(false)
		for p in mapa.ceu.poeira:
			p.use_fixed_seed = true
			p.seed = 12345
			p.restart()
	mapa.set_physics_process(false)
	mapa.jogo.set_physics_process(false)
	mapa.jogo.capanga.position = mapa.mundo(Vector2i(8,6))
	mapa.anim.play("parado")
	var relogio := root.get_node("Relogio")
	relogio.set_process(false)
	relogio.hora = 9.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("CARGA ", carga, " ms ", root.size, " ", RenderingServer.get_video_adapter_name())
	if args.has("--partes"):
		await partes(mapa, relogio, destino, saves.quality)
		quit()
		return
	# por vista: FPS médio, quadro p95 em ms, primitivas, chamadas de desenho, quadro mediano e GPU mediana em ms
	var resultados := {}
	for vista in ["jogo", "perto", "porta", "mato", "poca", "sol", "noite", "iso", "geral"]:
		match vista:
			"jogo":
				mapa.enquadra(mapa.hero.position + mapa.OMBRO, -PI/4, -0.2)
			"perto":
				mapa.hero.position = mapa.mundo(Vector2i(5,8)) + Vector3(0,0,0.3)
				mapa.enquadra(mapa.hero.position + mapa.OMBRO, PI/2, -0.15, 2.9)
			"porta":
				mapa.hero.position = mapa.mundo(mapa.ENTRADA) + Vector3(0,0,1.6)
				mapa.hero.rotation.y = PI
				relogio.hora = 17.6
				mapa.enquadra(mapa.hero.position + mapa.OMBRO, 0.25, -0.05)
			"mato": # corre no capim, com a câmera atrás
				relogio.hora = 9.0
				mapa.enquadra(mapa.mundo(Vector2i(0,2)) + mapa.OMBRO, -PI/2, -0.35)
			"poca": # a água do barreiro ocupa o meio da tela
				mapa.hero.position = mapa.mundo(Vector2i(9,7))
				mapa.enquadra(Vector3(11.6, 1.0, 11.5), 0.0, -0.22)
			"sol": # contra o sol baixo
				relogio.hora = 17.0
				mapa.hero.position = mapa.mundo(Vector2i(8,6))
				mapa.enquadra(mapa.hero.position + mapa.OMBRO, PI/2 - 0.2, 0.05)
			"noite":
				relogio.hora = 20.0
				mapa.hero.position = mapa.mundo(Vector2i(14,6))
				mapa.enquadra(mapa.hero.position + mapa.OMBRO, -0.3, -0.05)
			"iso":
				relogio.hora = 9.0
				mapa.hero.position = mapa.mundo(Vector2i(6,7))
				mapa.muda_camera(true)
				mapa.camera.size = 11.25
			"geral":
				mapa.camera.size = 21.0
				mapa.pivo.position = mapa.mundo(Vector2i(7,5))
		if comparar:
			mapa.ceu.ilumina(relogio.hora)
		for i in 60:
			await process_frame
		var tempos := PackedFloat64Array()
		var ultimo := Time.get_ticks_usec()
		var soma := 0.0
		var amostras := 5 if comparar else 180
		var gpu := PackedFloat64Array()
		for i in amostras:
			if vista == "mato":
				mapa.hero.position = mapa.mundo(Vector2i(0,2)) + Vector3(i * 0.05, 0, 0)
				mapa.pivo.position = mapa.hero.position + mapa.OMBRO
			await process_frame
			var agora := Time.get_ticks_usec()
			var ms := (agora - ultimo) / 1000.0
			tempos.append(ms)
			soma += ms
			ultimo = agora
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		confere()
		tempos.sort()
		gpu.sort()
		var dados := [amostras * 1000.0 / soma, tempos[ceili(amostras * 0.95) - 1],RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), tempos[amostras / 2], gpu[amostras / 2]]
		resultados[vista] = dados
		print(vista, " ", dados)
		root.get_texture().get_image().save_png(destino.path_join(vista + ".png"))
	var arquivo := FileAccess.open(destino.path_join("dados.json"),FileAccess.WRITE)
	arquivo.store_string(JSON.stringify({"comparacao_visual":comparar,"qualidade":saves.quality,"carga_ms":carga,"vistas":resultados,"gpu":RenderingServer.get_video_adapter_name(),"janela":str(root.size)}))
	arquivo.close()
	quit()


## Quadro mediano e GPU mediana da tela principal, em ms, com o que estiver ligado agora.
func quadro(amostras: int) -> Array:
	for i in 10:
		await process_frame
	var tempos := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var ultimo := Time.get_ticks_usec()
	for i in amostras:
		await process_frame
		var agora := Time.get_ticks_usec()
		tempos.append((agora - ultimo) / 1000.0)
		ultimo = agora
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	tempos.sort()
	gpu.sort()
	return [tempos[amostras / 2], gpu[amostras / 2]]


## Janela mexida, jogo pausado ou quadro sem desenho: a medida não vale, e a saída 1 avisa.
func confere() -> void:
	if paused or root.size != Vector2i(1152, 768) or RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) <= 0.0:
		printerr("INVALIDA pausado=", paused, " janela=", root.size)
		quit(1)


## Esconde e devolve ao que era: o que a qualidade já escondia continua escondido.
func some(nos: Array) -> Callable:
	var antes := nos.map(func(no: Node) -> bool: return no.visible)
	return func(ligado: bool) -> void:
		for i in nos.size():
			nos[i].visible = ligado and antes[i]


func propriedade(onde: Object, nome: String, desligado: Variant) -> Callable:
	var antes: Variant = onde.get(nome)
	return func(ligado: bool) -> void: onde.set(nome, antes if ligado else desligado)


## Troca o material por uma cor lisa: sobra só o custo da forma.
func alisa(nos: Array) -> Callable:
	var liso := StandardMaterial3D.new()
	liso.albedo_color = Color("7d5b41")
	var antes := nos.map(func(no: GeometryInstance3D) -> Array:
		var por_face := []
		if no is MeshInstance3D:
			for s in no.get_surface_override_material_count():
				por_face.append(no.get_surface_override_material(s))
		return [no.material_override, por_face])
	return func(ligado: bool) -> void:
		for i in nos.size():
			nos[i].material_override = antes[i][0] if ligado else liso


## Parte: função que recebe verdadeiro para ligar e falso para desligar.
func lista(mapa: Node3D) -> Dictionary:
	var env: Environment = mapa.ceu.env
	var chao := []
	var pecas := []
	var solidos := []
	var plantas := []
	var extras := []
	var longe: Node = mapa.get("horizonte")
	for no: Node3D in mapa.tapam:
		pecas.append(no)
	for no: GeometryInstance3D in mapa.find_children("*", "GeometryInstance3D", true, false):
		if mapa.hero.is_ancestor_of(no) or (longe and longe.is_ancestor_of(no)):
			continue
		if no is MultiMeshInstance3D:
			(extras if no.get_parent().get_script() == load("res://ultra.gd") else plantas).append(no)
		elif no is MeshInstance3D and no.mesh is PlaneMesh and no.mesh.size.x > 200.0:
			chao.append(no)
		elif pecas.any(func(p: Node3D) -> bool: return p == no or p.is_ancestor_of(no)):
			solidos.append(no)
	assert(chao.size() == 1 and solidos.size() > 10 and plantas.size() > 10)
	var hud: Control = mapa.jogo.realtime_hud
	var tudo := {
		"sombras": func(ligado: bool) -> void:
			for luz: Light3D in [mapa.ceu.sol, mapa.ceu.lua]:
				luz.shadow_enabled = ligado and luz.visible and root.get_node("SaveManager").quality != "baixa",
		"material do chão": alisa(chao),
		"material das peças": alisa(solidos),
		"peças do cenário": some(pecas),
		"capim e miudezas": some(plantas),
		"Lampião e armas": some([mapa.hero]),
		"poeira": some([mapa.areia]),
		"retrato da HUD": func(ligado: bool) -> void:
			hud.retrato.set_process(ligado)
			hud.retrato.render_target_update_mode = SubViewport.UPDATE_ONCE if ligado else SubViewport.UPDATE_DISABLED,
		"HUD inteira": some([hud]),
		"suavização de bordas": propriedade(root, "msaa_3d", Viewport.MSAA_DISABLED),
		"metade dos pixels": propriedade(root, "scaling_3d_scale", root.scaling_3d_scale * 0.7071),
	}
	if extras:
		tudo["pedra e capim extras da Ultra"] = some(extras)
		var ultra: Node = extras[0].get_parent()
		tudo["relevo por pixel da Ultra"] = func(ligado: bool) -> void:
			ultra.ligado = ligado
			for no: GeometryInstance3D in mapa.find_children("*", "GeometryInstance3D", true, false):
				if not mapa.hero.is_ancestor_of(no):
					ultra.troca(no)
	for efeito: Array in [["ssao_enabled", "oclusão de tela (SSAO)"], ["glow_enabled", "brilho (glow)"], ["adjustment_enabled", "correção de cor"], ["fog_enabled", "névoa"]]:
		if env.get(efeito[0]):
			tudo[efeito[1]] = propriedade(env, efeito[0], false)
	if longe:
		tudo["horizonte"] = some([longe])
	if mapa.get("luzes"):
		tudo["raios de luz"] = some([mapa.luzes.raios])
		tudo["lampiões"] = some([mapa.luzes])
	if mapa.get("agua"):
		var espelho: SubViewport = mapa.agua.tela
		var modo := espelho.render_target_update_mode
		tudo["reflexo da água"] = func(ligado: bool) -> void:
			espelho.render_target_update_mode = modo if ligado else SubViewport.UPDATE_DISABLED
	tudo["scripts do mapa"] = mapa.set_process # por último: ao rodar, eles refazem luz e reflexo
	return tudo


## Cada parte é medida entre duas medidas do jogo completo, para a variação da máquina não entrar na conta.
func partes(mapa: Node3D, relogio: Node, destino: String, qualidade: String) -> void:
	const VOLTAS := 4 # a primeira só aquece os shaders e é jogada fora
	var saida := {}
	for vista: String in ["jogo", "poca", "noite", "iso"]:
		mapa.set_process(true)
		relogio.hora = 20.0 if vista == "noite" else 9.0
		match vista:
			"jogo":
				mapa.enquadra(mapa.hero.position + mapa.OMBRO, -PI / 4, -0.2)
			"poca":
				mapa.hero.position = mapa.mundo(Vector2i(9,7))
				mapa.enquadra(Vector3(11.6, 1.0, 11.5), 0.0, -0.22)
			"noite":
				mapa.hero.position = mapa.mundo(Vector2i(14,6))
				mapa.enquadra(mapa.hero.position + mapa.OMBRO, -0.3, -0.05)
			"iso":
				mapa.hero.position = mapa.mundo(Vector2i(6, 7))
				mapa.muda_camera(true)
				mapa.camera.size = 11.25
		mapa.hero.reset_physics_interpolation()
		for i in 40:
			await process_frame
		mapa.set_process(false) # senão ele religa sombra, raios e reflexo a cada quadro
		var tudo := lista(mapa)
		var ganhos := {}
		var bases := PackedFloat64Array()
		var bases_gpu := PackedFloat64Array()
		for volta in VOLTAS:
			var amostras := 4 if volta == 0 else 30
			var antes: Array = await quadro(amostras)
			for nome: String in tudo:
				var liga: Callable = tudo[nome]
				liga.call(nome == "scripts do mapa") # estes já estão desligados: ligar é que mostra o custo
				var sem: Array = await quadro(amostras)
				liga.call(nome != "scripts do mapa")
				if nome == "scripts do mapa":
					mapa.set_process(false)
				var depois: Array = await quadro(amostras)
				if volta:
					var sinal := -1.0 if nome == "scripts do mapa" else 1.0
					ganhos.get_or_add(nome, []).append([sinal * ((antes[0] + depois[0]) / 2.0 - sem[0]), sinal * ((antes[1] + depois[1]) / 2.0 - sem[1])])
					bases.append(depois[0])
					bases_gpu.append(depois[1])
				antes = depois
		confere()
		bases.sort()
		bases_gpu.sort()
		var base := bases[bases.size() / 2]
		saida[vista] = {"quadro_ms": base, "gpu_ms": bases_gpu[bases_gpu.size() / 2], "base_p10": bases[bases.size() / 10], "base_p90": bases[bases.size() * 9 / 10], "ganhos_ms": ganhos}
		print("PARTES ", qualidade, " ", vista, " quadro ", base)
		for nome: String in ganhos:
			var v: Array = ganhos[nome].map(func(g: Array) -> float: return g[0])
			v.sort()
			print("  %-32s %6.2f ms  (%.2f a %.2f)" % [nome, v[v.size() / 2], v[0], v[-1]])
		root.get_texture().get_image().save_png(destino.path_join("partes_" + vista + ".png"))
	var arquivo := FileAccess.open(destino.path_join("partes.json"), FileAccess.WRITE)
	arquivo.store_string(JSON.stringify({"qualidade": qualidade, "gpu": RenderingServer.get_video_adapter_name(), "vistas": saida}))
	arquivo.close()
