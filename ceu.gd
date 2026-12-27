extends Node3D
## Sol, lua, céu, luz ambiente e névoa conforme a hora. O sol nasce em +X às 6h e se põe em -X às 18h; a lua faz o oposto.

const TOMBO := 0.45 # rad: o arco pende para +Z, o lado da porta
# [noite, crepúsculo, dia, sol a pino]
const TOPO := [Color("060a16"), Color("3b3f58"), Color("5b7f98"), Color("4f9bd6")]
const HORIZONTE := [Color("10131f"), Color("b5673c"), Color("a9825c"), Color("e3cfae")]
const AMBIENTE := [Color("6f86c4"), Color("b09aa8"), Color("b3b9c9"), Color("d3d8e0")]
const FORCA := [0.17, 0.2, 0.15, 0.5]
var sol := DirectionalLight3D.new()
var lua := DirectionalLight3D.new()
# só o desenho de cada astro no céu: na força da luz, o disco sairia escuro
var disco_sol := DirectionalLight3D.new()
var disco_lua := DirectionalLight3D.new()
var frente := DirectionalLight3D.new() # luz fraca presa à câmera, só no Lampião (camada 2)
var env := Environment.new()
var pintura := ProceduralSkyMaterial.new()
var poeira: Array[CPUParticles3D] = []
var nuvens: ImageTexture


func _ready() -> void:
	for luz: DirectionalLight3D in [sol, lua]:
		add_child(luz)
		luz.directional_shadow_split_1 = 0.3
		luz.directional_shadow_max_distance = 34.0
		luz.directional_shadow_fade_start = 0.85
		luz.shadow_bias = 0.1
		luz.shadow_normal_bias = 1.4
	lua.light_color = Color("9db8ff")
	for par: Array in [[sol, disco_sol, Color("ffe2a8"), 1.6], [lua, disco_lua, Color("dfe6ff"), 0.9]]:
		par[0].sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		par[0].add_child(par[1])
		par[1].sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
		par[1].light_color = par[2]
		par[1].light_energy = par[3]
		par[1].light_angular_distance = 1.6
	frente.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	frente.light_specular = 0.0
	frente.light_cull_mask = 2
	frente.rotation.x = -0.5
	pintura.sky_curve = 0.12
	pintura.sun_angle_max = 6.0
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = pintura
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = 14.0
	env.fog_depth_end = 95.0
	env.fog_sky_affect = 0.0
	# oclusão ambiente: escurece onde duas superfícies se encostam
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.glow_intensity = 0.4
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 0.95
	# revelação: sombra puxa para o azul, luz alta para o ouro
	var revela := GradientTexture1D.new()
	revela.width = 256
	revela.gradient = Gradient.new()
	revela.gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 0.8, 1.0])
	revela.gradient.colors = PackedColorArray([Color(0.012, 0.014, 0.026), Color(0.168, 0.172, 0.196), Color(0.51, 0.499, 0.486), Color(0.825, 0.803, 0.77), Color(1.0, 0.988, 0.96)])
	env.adjustment_color_correction = revela
	var mundo := WorldEnvironment.new()
	mundo.environment = env
	add_child(mundo)
	add_to_group("quality_settings")
	apply_quality.call_deferred() # o mapa ainda vai criar o capim e a poeira


## Na qualidade baixa somem a poeira, o capim e o pedrisco; as sombras, em ilumina(). Cor revelada da Média para cima.
func apply_quality() -> void:
	env.adjustment_enabled = SaveManager.quality != "baixa"
	env.ssao_enabled = SaveManager.quality in ["alta", "ultra"]
	env.glow_enabled = env.ssao_enabled
	var completo := SaveManager.quality != "baixa"
	for miudo: Node3D in poeira + get_parent().find_children("*", "MultiMeshInstance3D", true, false):
		miudo.visible = completo or miudo.is_in_group("sempre") # o fogo das mandingas fere: tem de aparecer


## Ultra: sombra mais fina e mais longe, nuvens altas e oclusão mais larga.
func ultra(sim: bool) -> void:
	var longe := 55.0 if sim else 34.0
	for luz: DirectionalLight3D in [sol, lua]:
		luz.directional_shadow_max_distance = longe
		luz.directional_shadow_split_1 = 0.16 if sim else 0.3
		luz.shadow_bias = 0.05 if sim else 0.1
		luz.shadow_normal_bias = 0.9 if sim else 1.4
	if sim and not nuvens:
		var ruido := FastNoiseLite.new()
		ruido.frequency = 0.007
		ruido.fractal_octaves = 6
		ruido.domain_warp_enabled = true
		ruido.domain_warp_amplitude = 60.0
		var tom := ruido.get_seamless_image(1024, 256)
		var ceu := Image.create_empty(1024, 512, true, Image.FORMAT_RGBA8) # a metade de baixo é o chão: fica vazia
		for y in 250:
			var some := smoothstep(0.0, 60.0, y) * smoothstep(250.0, 150.0, y) # ralas no alto e no horizonte
			for x in 1024:
				ceu.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.42, 1.0, tom.get_pixel(x, y).r) * some * 0.55))
		ceu.generate_mipmaps()
		nuvens = ImageTexture.create_from_image(ceu)
	pintura.sky_cover = nuvens if sim else null
	env.ssao_radius = 2.0 if sim else 0.7 # com o 3D a 125%, raio curto risca linhas no chão distante


## Direção de onde vem a luz do sol na hora dada; a da lua é a de 12 horas depois.
static func rumo(hora: float) -> Vector3:
	var a := (hora - 6.0) / 12.0 * PI
	return Vector3(cos(a), sin(a) * cos(TOMBO), sin(a) * sin(TOMBO))


func ilumina(hora: float) -> void:
	sol.look_at_from_position(rumo(hora), Vector3.ZERO)
	lua.look_at_from_position(rumo(hora + 12.0), Vector3.ZERO)
	var alto := rumo(hora).y # 1 a pino, 0 no horizonte, negativo à noite
	var dia := smoothstep(0.0, 0.45, alto)
	var noite := smoothstep(0.0, 0.3, -alto)
	var pino := smoothstep(0.25, 1.0, alto / cos(TOMBO)) # 1 só ao meio-dia
	sol.light_energy = lerpf(0.62, 1.55, pino) * smoothstep(-0.02, 0.22, alto)
	sol.light_color = Color("ff9a55").lerp(Color("ffe6c8"), dia).lerp(Color("fff6e6"), pino)
	lua.light_energy = 0.3 * smoothstep(-0.02, 0.22, -alto)
	for luz: DirectionalLight3D in [sol, lua]:
		luz.visible = luz.light_energy > 0.0
		luz.shadow_enabled = luz.visible and SaveManager.quality != "baixa"
	frente.light_energy = lerpf(0.1, 0.22, dia) + 0.1 * pino
	var horizonte := mistura(HORIZONTE, dia, noite, pino)
	pintura.sky_top_color = mistura(TOPO, dia, noite, pino)
	pintura.sky_horizon_color = horizonte
	pintura.sky_cover_modulate = horizonte.lerp(Color.WHITE, 0.5 * dia) * lerpf(1.0, 0.25, noite)
	pintura.ground_horizon_color = horizonte
	pintura.ground_bottom_color = horizonte
	env.fog_light_color = horizonte
	env.ambient_light_color = mistura(AMBIENTE, dia, noite, pino)
	env.ambient_light_energy = lerpf(lerpf(lerpf(FORCA[1], FORCA[2], dia), FORCA[3], pino), FORCA[0], noite)
	env.adjustment_contrast = lerpf(1.05, 1.02, noite)
	env.adjustment_saturation = lerpf(lerpf(0.98, 1.06, dia), 0.92, noite)
	for p in poeira:
		p.color = Color.WHITE.lerp(Color(0.16, 0.18, 0.28), noite) # não recebe luz, então escurece à mão


static func mistura(cores: Array, dia: float, noite: float, pino: float) -> Color:
	return cores[1].lerp(cores[2], dia).lerp(cores[3], pino).lerp(cores[0], noite)


## Na isométrica a câmera fica longe: sem névoa, e com uma sombra só para o quadro todo.
func camera_isometrica(sim: bool) -> void:
	env.fog_enabled = not sim
	for luz: DirectionalLight3D in [sol, lua]:
		luz.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if sim else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
