extends SubViewport
## Rosto do modelo para o retrato da HUD, com as mesmas expressões do corpo no mapa.

const Rosto := preload("res://rosto.gd")
const LADO := 160
const QUADRO := 0.05 # s entre fotos: 20 por segundo bastam para um rosto pequeno

var rosto := Rosto.new()
var espera := 0.0


func _ready() -> void:
	size = Vector2i(LADO, LADO)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var modelo: Node3D = load("res://modelos/lampiao-v18.glb").instantiate()
	for peca: String in ["Chapeu_Cangaceiro", "Maos", "Botas", "Pote_1", "Pote_2", "Cinta_Coldres", "Bracos"]:
		modelo.find_child(peca, true, false).free()
	modelo.find_child("AnimationPlayer", true, false).free()
	add_child(modelo)
	rosto.veste(modelo)
	add_child(rosto)
	var ar := WorldEnvironment.new()
	ar.environment = Environment.new()
	ar.environment.background_mode = Environment.BG_COLOR
	ar.environment.background_color = Color(0, 0, 0, 0)
	ar.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ar.environment.ambient_light_color = Color("ffe2c0")
	ar.environment.ambient_light_energy = 0.75
	add_child(ar)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.15, 0.7, 0)
	luz.light_energy = 1.3
	luz.light_color = Color("ffe6c4")
	add_child(luz)
	var camera := Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = 17.0
	camera.near = 0.05
	camera.position = Vector3(0.24, 1.51, 0.95)
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.56, 0.03))


func _process(delta: float) -> void:
	espera -= delta
	if espera <= 0.0:
		espera = QUADRO
		render_target_update_mode = SubViewport.UPDATE_ONCE
