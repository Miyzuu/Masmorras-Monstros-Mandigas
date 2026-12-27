extends Node3D
## Impacto dos ataques: lascas, pó e som no ponto atingido, conforme o material. Só aparência: o dano é de scripts/exploration.gd.
## Teste: teste_combate.gd

# cor das lascas, quantas, tamanho em m, velocidade em m/s, cor do pó, som
const TIPOS := {
	"sangue": [Color("4a0f0b"), 18, 0.024, 2.4, Color(0.2, 0.035, 0.025, 0.2), ""],
	"terra": [Color("4d3220"), 16, 0.03, 3.4, Color(0.86, 0.7, 0.52, 0.62), "impacto_terra"],
	"barro": [Color("5a3420"), 16, 0.032, 2.8, Color(0.86, 0.66, 0.48, 0.62), "impacto_terra"],
	"pedra": [Color("4f4238"), 14, 0.028, 3.6, Color(0.9, 0.82, 0.72, 0.6), "impacto_pedra"],
	"madeira": [Color("d0ac7c"), 14, 0.03, 2.8, Color(0.8, 0.7, 0.56, 0.45), "impacto_madeira"],
	"planta": [Color("66743c"), 18, 0.026, 2.6, Color(0.6, 0.58, 0.42, 0.28), "impacto_madeira"],
	"agua": [Color("dfe8e4"), 24, 0.018, 3.4, Color(0.85, 0.9, 0.88, 0.35), "impacto_terra"],
	"metal": [Color("ffd98a"), 18, 0.011, 4.6, Color(1, 0.8, 0.5, 0.15), ""],
	"fumaca": [Color.WHITE, 0, 0.0, 0.0, Color(0.82, 0.78, 0.72, 0.35), ""],
}
const OUVIDO := 1.6 # m do chão
const LONGE := 60.0 # m que a bala alcança
const BRACO := 1.35 # m do peito à ponta do facão esticado
const PERTO := 0.25 # m à frente do Capanga: ele é um desenho plano e taparia as lascas

var mapa: Node3D
var ouvinte := AudioListener3D.new()
var moldes := {} # tipo: malha das lascas; "nuvem": a do pó
var some := Gradient.new()
var pega := {} # malha: a mesma, pronta para achar o ponto exato
# shortcut: preparada no primeiro golpe em cada peça, até 30 ms uma vez; se incomodar, preparar na carga do mapa


func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	add_child(ouvinte)
	ouvinte.make_current()
	some.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	some.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	for tipo: String in TIPOS:
		var lasca := BoxMesh.new()
		lasca.size = Vector3(1.0, 6.0 if tipo == "metal" else 0.6, 1.0 if tipo == "metal" else 1.6) * TIPOS[tipo][2]
		lasca.material = mapa.poeira(Color.WHITE)
		lasca.material.render_priority = 2 # por cima da água e do que os elementos deixam no chão
		moldes[tipo] = lasca
	var nuvem := QuadMesh.new()
	nuvem.size = Vector2.ONE * 0.5
	nuvem.material = mapa.poeira(Color.WHITE)
	nuvem.material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	nuvem.material.albedo_texture = mapa.redondo()
	nuvem.material.render_priority = 2
	moldes["nuvem"] = nuvem
	# jato contínuo: sem respeitar o tamanho, as partículas que ainda não saíram apareceriam pretas e grandes
	var brilho: QuadMesh = nuvem.duplicate()
	brilho.material = nuvem.material.duplicate()
	brilho.material.billboard_keep_scale = true
	moldes["brilho"] = brilho


## A distância é a do Lampião; esquerda e direita são as da tela.
func _process(_delta: float) -> void:
	ouvinte.global_transform = Transform3D(mapa.camera.global_basis.orthonormalized(), mapa.hero.get_global_transform_interpolated().origin + Vector3(0, OUVIDO, 0))


func estoura(tipo: String, onde: Vector3, normal := Vector3.UP, forca := 1.0) -> void:
	var t: Array = TIPOS[tipo]
	var luz := Color.WHITE if tipo == "metal" else claro() # a faísca brilha sempre
	var parte := 0.5 if SaveManager.quality == "baixa" else 1.0
	if t[1] > 0:
		var p := particulas(moldes[tipo], ceili(t[1] * parte * forca), 0.55, t[0] * luz, onde, normal)
		p.initial_velocity_min = t[3] * 0.35 * forca
		p.initial_velocity_max = t[3] * forca
		p.gravity = Vector3(0, -9.8, 0)
		p.angular_velocity_max = 500.0
		p.angle_max = 180.0
		p.particle_flag_rotate_y = tipo != "metal"
		p.particle_flag_align_y = tipo == "metal" # o risco aponta para onde voa
	var po := particulas(moldes["nuvem"], ceili(9 * parte * forca), 0.7, t[4] * luz, onde, normal)
	po.initial_velocity_min = 0.2
	po.initial_velocity_max = 0.9 * forca
	po.gravity = Vector3(0.6, 0.1, 0) # o vento leva
	po.scale_amount_min = 0.6
	po.scale_amount_max = 1.3 * forca
	if t[5]:
		AudioManager.play_sfx_3d(t[5], onde, randf_range(0.9, 1.1))


## O que não recebe luz escurece com o céu, como o desenho do Capanga.
func claro() -> Color:
	return Color.WHITE.lerp(Color(0.3, 0.34, 0.48), smoothstep(0.1, -0.3, mapa.ceu.rumo(Relogio.hora).y))


## Um jato só, que se apaga e se desfaz.
func particulas(malha: Mesh, quantas: int, vida: float, cor: Color, onde: Vector3, normal: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = malha
	p.amount = maxi(quantas, 1)
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.direction = normal
	p.spread = 50.0
	p.color = cor
	p.color_ramp = some
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = onde
	p.emitting = true
	return p


## Golpe ou tiro que feriu o Capanga.
func fere(forte: bool) -> void:
	var pes: Vector3 = mapa.jogo.para_3d(mapa.jogo.capanga_anchor.position)
	var vem: Vector3 = (mapa.hero.position - pes).normalized()
	var olho: Vector3 = mapa.camera.global_position
	var alto := 1.05
	if mapa.combate.mirando: # onde a mira está
		var dir: Vector3 = -mapa.camera.global_basis.z
		alto = clampf(olho.y + dir.y * Vector2(pes.x - olho.x, pes.z - olho.z).length() / maxf(Vector2(dir.x, dir.z).length(), 0.1), 0.3, 1.8)
	var onde := pes + Vector3(0, alto, 0)
	olho.y = onde.y
	estoura("sangue", onde + onde.direction_to(olho) * PERTO, (vem * 0.5 + Vector3.UP * 0.6).normalized(), 1.5 if forte else 1.0)


## De onde e para onde vai o que ele atira: [ponto, direção]. Com erra, passa ao lado do Capanga.
func mira(erra: bool) -> Array:
	var de: Vector3 = mapa.hero.position + Vector3(0, 1.4, 0)
	var dir: Vector3 = -mapa.camera.global_basis.z
	if mapa.combate.mirando:
		de = mapa.camera.global_position
	else:
		if mapa.em_iso:
			dir = frente() + Vector3.DOWN * 0.12
		# baixo, para bater no chão logo atrás dele e não longe da vista
		var alvo: Vector3 = mapa.jogo.para_3d(mapa.jogo.capanga_anchor.position) + Vector3(0, 0.3 if erra else 1.0, 0) - de
		if mapa.jogo.capanga_active and (mapa.em_iso or absf(angle_difference(atan2(dir.x, dir.z), atan2(alvo.x, alvo.z))) < mapa.combate.ALCANCE_ANGULO):
			dir = alvo
			if erra:
				dir += Vector3.UP.cross(alvo).normalized() * 0.55 * [-1, 1].pick_random()
	return [de, dir.normalized()]


## Bala que não feriu ninguém: levanta pó ou lasca o que estiver no caminho.
func bala() -> void:
	var reta := mira(true)
	var toque := acha(reta[0], reta[1], LONGE)
	if toque:
		bate(toque)


## Para onde o ataque vai: o corpo só acaba de virar alguns quadros depois.
func frente() -> Vector3:
	if mapa.em_iso and mapa.jogo.capanga_active:
		var falta: Vector3 = mapa.jogo.para_3d(mapa.jogo.capanga_anchor.position) - mapa.hero.position
		if falta.length() > 0.1:
			return falta.normalized()
	var rumo: float = mapa.combate.rumo()
	if is_nan(rumo):
		rumo = mapa.hero.rotation.y
	return Vector3(sin(rumo), 0, cos(rumo))


func bate(toque: Array) -> void:
	estoura(toque[2], toque[0], toque[1])
	mapa.mandinga.no_cenario(toque[0])
	if toque[2] == "metal": # ferro da porta: a faísca sozinha é muda, porque o aparo já tem o som dele
		AudioManager.play_sfx_3d("impacto_pedra", toque[0], 1.6)


## Facão que não pegou o Capanga, mas alcançou uma peça. Verdadeiro se bateu.
func lamina() -> bool:
	var toque := acha(mapa.hero.position + Vector3(0, 1.1, 0), frente(), BRACO)
	if toque.is_empty():
		return false
	bate(toque)
	if toque[2] == "pedra":
		estoura("metal", toque[0], toque[1])
	return true


## Lâmina contra lâmina, no meio do facão; com ele guardado, na frente do peito.
func apara() -> void:
	var facao: Node3D = mapa.armas.peixeira
	var onde: Vector3 = facao.global_transform * Vector3(0, 0, -0.3) if mapa.armas.saque.peixeira > 0.5 else mapa.hero.position + Vector3(0, 1.25, 0) + frente() * 0.45
	estoura("metal", onde, (frente() + Vector3.UP * 0.6).normalized())


## O que a reta encontra primeiro: [ponto, normal, tipo]; vazio se nada.
func acha(de: Vector3, dir: Vector3, alcance: float) -> Array:
	var ate := de + dir * alcance
	var achou := []
	if ate.y < 0.0:
		ate = de.lerp(ate, de.y / (de.y - ate.y))
		achou = [ate, Vector3.UP, "agua" if mapa.Agua.dentro(ate) else "terra"]
	for peca: Node3D in mapa.tapam:
		if (mapa.tapam[peca] as AABB).intersects_segment(de, ate) == null:
			continue
		for no: MeshInstance3D in peca.find_children("*", "MeshInstance3D", true, false) + ([peca] if peca is MeshInstance3D else []):
			var volta := no.global_transform.affine_inverse()
			# sem sombra: é o disco escuro de contato no chão, não a peça
			if no.mesh == null or no.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or no.get_aabb().intersects_segment(volta * de, volta * ate) == null:
				continue
			if not pega.has(no.mesh):
				pega[no.mesh] = no.mesh.generate_triangle_mesh()
			var toque: Dictionary = pega[no.mesh].intersect_segment(volta * de, volta * ate)
			if toque:
				ate = no.global_transform * toque["position"]
				var normal: Vector3 = (no.global_basis.inverse().transposed() * toque["normal"]).normalized()
				achou = [ate, normal if normal.dot(dir) < 0.0 else -normal, tipo_de(no)]
	return achou


## Pelo material: as peças de mapa.material() dizem o próprio tipo; o resto é planta.
func tipo_de(no: MeshInstance3D) -> String:
	var mat: Material = no.get_meta("sem_ultra", no.material_override)
	if mat == null:
		mat = no.mesh.surface_get_material(0)
	if mat == null:
		return "pedra"
	if mat is ShaderMaterial:
		return "madeira" if mat.get_shader_parameter("balanco") else "planta" # arbusto seco ou cacto
	var tipo: String = mat.get_meta("tipo", "pedra")
	return tipo if TIPOS.has(tipo) else "metal"
