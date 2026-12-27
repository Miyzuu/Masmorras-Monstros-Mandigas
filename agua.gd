extends MeshInstance3D
## Barreiro: poça rasa, sem colisão, com reflexo plano. Uma câmera espelhada no nível da água desenha a cena numa tela menor.
## Só desenha com a poça à vista, nas qualidades Alta e Ultra; nas outras a água reflete a cor do céu.

const CENTRO := Vector2(11.9, 11.0) # m
const RAIOS := Vector2(2.3, 1.35)
const NIVEL := 0.015
const LONGE := 26.0 # m: além disso o reflexo não se distingue
const SO_VISTA := 4 # camada de desenho que a câmera do espelho não vê
const SO_ESPELHO := 8 # e a que só ela vê
var mapa: Node3D
var tela := SubViewport.new()
var olho := Camera3D.new()
var luz := DirectionalLight3D.new() # sol ou lua sem sombra: refazer as sombras no reflexo dobraria o custo e não se nota
var tinta := ShaderMaterial.new()


## Dentro da poça ou da lama em volta.
static func dentro(p: Vector3) -> bool:
	return ((Vector2(p.x, p.z) - CENTRO) / RAIOS).length() < 1.1


func _init(m: Node3D) -> void:
	mapa = m
	var plano := PlaneMesh.new()
	plano.size = RAIOS * 3.0
	tinta.shader = preload("res://agua.gdshader")
	tinta.set_shader_parameter("forma", Vector4(CENTRO.x, CENTRO.y, RAIOS.x, RAIOS.y))
	plano.material = tinta
	mesh = plano
	position = Vector3(CENTRO.x, NIVEL, CENTRO.y)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	layers = SO_VISTA


func _ready() -> void:
	tela.render_target_update_mode = SubViewport.UPDATE_DISABLED
	tela.mesh_lod_threshold = 6.0
	add_child(tela)
	olho.cull_mask = 0xFFFFF & ~SO_VISTA
	# mesmo céu e mesma névoa, sem os efeitos de tela: eles já passam na imagem final
	olho.environment = mapa.ceu.env.duplicate()
	for efeito: String in ["ssao_enabled", "glow_enabled", "adjustment_enabled"]:
		olho.environment.set(efeito, false)
	for astro: Light3D in [mapa.ceu.sol, mapa.ceu.lua]:
		astro.layers = SO_VISTA
	mapa.camera.cull_mask &= ~SO_ESPELHO
	luz.layers = SO_ESPELHO
	luz.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(luz)
	olho.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	tela.add_child(olho)
	tinta.set_shader_parameter("espelho", tela.get_texture())


## Depois da câmera do jogo: chamado no fim de mapa._process.
func reflete() -> void:
	tinta.set_shader_parameter("ceu", mapa.ceu.pintura.sky_horizon_color.lerp(mapa.ceu.pintura.sky_top_color, 0.5))
	var camera: Camera3D = mapa.camera
	var de := camera.get_camera_transform()
	var vale: bool = SaveManager.quality in ["alta", "ultra"] and de.origin.y > NIVEL and camera.is_inside_tree()
	vale = vale and (mapa.em_iso or de.origin.distance_to(position) < LONGE) and a_vista(camera)
	tinta.set_shader_parameter("tem_espelho", float(vale))
	luz.visible = vale
	tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS if vale else SubViewport.UPDATE_DISABLED
	if not vale:
		return
	var quadro := Vector2i(get_viewport().get_visible_rect().size * get_viewport().get_screen_transform().get_scale() * 0.5)
	if tela.size != quadro:
		tela.size = quadro
	# espelhada em Y e virada em X: continua uma câmera comum, e a imagem sai invertida na horizontal
	de.origin.y = 2.0 * NIVEL - de.origin.y
	de.basis = Basis.from_scale(Vector3(1, -1, 1)) * de.basis * Basis.from_scale(Vector3(-1, 1, 1))
	olho.global_transform = de
	var astro: DirectionalLight3D = mapa.ceu.sol if mapa.ceu.sol.visible else mapa.ceu.lua
	luz.global_basis = astro.global_basis
	luz.light_color = astro.light_color
	luz.light_energy = astro.light_energy
	for nome: String in ["fog_enabled", "fog_light_color", "ambient_light_color", "ambient_light_energy"]:
		olho.environment.set(nome, mapa.ceu.env.get(nome))
	olho.projection = camera.projection
	olho.fov = camera.fov
	olho.size = camera.size
	olho.far = camera.far


func a_vista(camera: Camera3D) -> bool:
	var caixa := AABB(position - Vector3(RAIOS.x, 0, RAIOS.y) * 1.2, Vector3(RAIOS.x * 2.4, 0.01, RAIOS.y * 2.4))
	for plano in camera.get_frustum():
		if plano.is_point_over(caixa.get_support(-plano.normal)):
			return false
	return true
