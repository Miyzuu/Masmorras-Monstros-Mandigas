extends Node3D
## Lampiões a querosene (chama que brilha e ilumina ao escurecer) e a luz volumétrica do sol e da lua.

const Agua := preload("res://agua.gd")
# lugar em metros a partir da célula: dois na porta e um no pilar de taipa
const LAMPIOES := [[Vector2i(15, 3), Vector3(-0.49, 1.5, 0.68)], [Vector2i(15, 3), Vector3(0.77, 1.5, 0.68)], [Vector2i(12, 3), Vector3(-0.27, 1.1, 0.46)]]
var mapa: Node3D
var chama := StandardMaterial3D.new()
var halo := StandardMaterial3D.new()
var focos: Array[OmniLight3D] = []
var presos := {} # lampião: peça em que está pendurado
var raios := MeshInstance3D.new()
var ar := ShaderMaterial.new()


func _init(m: Node3D) -> void:
	mapa = m
	chama.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.disable_fog = true
	halo.albedo_texture = mapa.redondo()
	for l: Array in LAMPIOES:
		lampiao(mapa.mundo(l[0]) + l[1])
		for peca: Node3D in mapa.tapam:
			if mapa.celula(peca.position) == l[0]:
				presos[get_child(-1)] = peca
	var quadro := QuadMesh.new()
	quadro.size = Vector2(2, 2) # a tela inteira
	ar.shader = preload("res://raios.gdshader")
	ar.render_priority = 100
	quadro.material = ar
	raios.mesh = quadro
	raios.layers = Agua.SO_VISTA
	raios.extra_cull_margin = 16384.0
	raios.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	mapa.camera.add_child(raios)


## Base, vidro com chama, tampa e alça, preso à parede por um gancho.
func lampiao(onde: Vector3) -> void:
	var no := Node3D.new()
	no.position = onde
	add_child(no)
	var ferro: StandardMaterial3D = mapa.material(Color("4a3f34"), 3.0, 0.4, "ferro")
	ferro.metallic = 0.4
	# tudo numa malha só: três lampiões, três desenhos
	var st := SurfaceTool.new()
	for p: Array in [[0.07, 0.08, 0.07, 0.0], [0.045, 0.06, 0.02, 0.045], [0.02, 0.065, 0.045, 0.235], [0.03, 0.03, 0.03, 0.27]]:
		var peca := CylinderMesh.new()
		peca.top_radius = p[0]
		peca.bottom_radius = p[1]
		peca.height = p[2]
		peca.radial_segments = 14
		peca.rings = 1
		st.append_from(peca, 0, Transform3D(Basis.IDENTITY, Vector3(0, p[3], 0)))
	var varas := [[Vector3(0, 0.33, 0), Vector3(0.008, 0.1, 0.008)], [Vector3(0, 0.38, -0.07), Vector3(0.014, 0.014, 0.17)]]
	for i in 4: # grade em volta do vidro
		var a := i * PI / 2 + PI / 4
		varas.append([Vector3(cos(a) * 0.058, 0.13, sin(a) * 0.058), Vector3(0.007, 0.19, 0.007)])
	for v: Array in varas:
		var vara := BoxMesh.new()
		vara.size = v[1]
		st.append_from(vara, 0, Transform3D(Basis.IDENTITY, v[0]))
	mapa.objeto(no, st.commit(), Vector3.ZERO).material_override = ferro
	var fogo := SphereMesh.new()
	fogo.radius = 0.024
	fogo.height = 0.095
	fogo.radial_segments = 10
	fogo.rings = 6
	fogo.material = chama
	mapa.objeto(no, fogo, Vector3(0, 0.115, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var clarao := QuadMesh.new()
	clarao.size = Vector2.ONE * 0.95
	clarao.material = halo
	var brilho: MeshInstance3D = mapa.objeto(no, clarao, Vector3(0, 0.12, 0.03))
	brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brilho.layers = Agua.SO_VISTA
	var foco := OmniLight3D.new()
	foco.position = onde + Vector3(0, 0.12, 0.16)
	foco.light_color = Color("ff9a3c")
	foco.light_cull_mask = 0xFFFFF & ~Agua.SO_VISTA
	foco.omni_range = 5.5 # sem sombra: cada foco com sombra redesenha o chão inteiro (7 ms no Ultra)
	foco.omni_attenuation = 1.3
	add_child(foco)
	move_child(no, -1)
	focos.append(foco)


## Chamado no fim de mapa._process, com a câmera já no lugar.
func acende(hora: float) -> void:
	var completo := SaveManager.quality in ["alta", "ultra"]
	var alto: float = mapa.ceu.rumo(hora).y
	var escuro := smoothstep(0.3, -0.05, alto)
	var agora := Time.get_ticks_msec() / 1000.0
	var tremor := 0.9 + 0.07 * sin(agora * 9.0) + 0.05 * sin(agora * 23.0 + 1.0)
	chama.albedo_color = Color(1.0, 0.62, 0.22) * lerpf(0.55, 2.2, escuro)
	halo.albedo_color = Color(1.0, 0.5, 0.16, 0.34 * escuro * tremor)
	for no: Node3D in presos: # a peça que some da frente da câmera leva o lampião; a luz fica
		no.visible = not presos[no].get_meta("some", false)
	for foco in focos:
		foco.visible = escuro > 0.01
		foco.light_energy = 1.15 * escuro * tremor
	# sol de dia, lua à noite; atrás da câmera ou na isométrica não há raio para ver
	var camera: Camera3D = mapa.camera
	var rumo: Vector3 = mapa.ceu.rumo(hora if alto > 0.0 else hora + 12.0)
	var de := camera.get_camera_transform()
	var frente := rumo.dot(-de.basis.z)
	var forca := smoothstep(0.05, 0.45, frente) * smoothstep(0.0, 0.08, rumo.y)
	raios.visible = completo and not mapa.em_iso and forca > 0.01
	if raios.visible:
		var tela := camera.unproject_position(de.origin + rumo * 100.0) / camera.get_viewport().get_visible_rect().size
		ar.set_shader_parameter("astro", tela)
		# baixo no céu a luz atravessa mais poeira
		ar.set_shader_parameter("forca", forca * (lerpf(0.5, 0.24, smoothstep(0.2, 0.9, rumo.y)) if alto > 0.0 else 0.22))
		ar.set_shader_parameter("cor", mapa.ceu.sol.light_color if alto > 0.0 else mapa.ceu.lua.light_color)
