class_name Formas
extends RefCounted
## Malhas do cenário feitas em código, na paleta Sertão 16.

const ESPINHO := Color("b9ad8c")
const VERDE := Color("8b9468")
const VERDE_ESCURO := Color("4a5238")
const GRAVETO := Color("9b693d")
const GRAVETO_ESCURO := Color("604027")

static var rng := RandomNumberGenerator.new()


static func novo() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func pronto(st: SurfaceTool, balanco := 0.0) -> ArrayMesh:
	st.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planta.gdshader")
	mat.set_shader_parameter("balanco", balanco)
	st.set_material(mat)
	return st.commit()


static func vert(st: SurfaceTool, p: Vector3, cor: Color) -> void:
	st.set_color(cor)
	st.add_vertex(p)


## Tubo ao longo da curva. gomos > 0 cria nervuras com espinhos; ponta arredondada ou afinada.
static func tubo(st: SurfaceTool, pontos: Array, raio: float, raio_fim: float, lados: int, passos: int, gomos := 0, claro := VERDE, escuro := VERDE_ESCURO, pe := 0.0) -> void:
	var curva := Curve3D.new()
	for i in pontos.size():
		var tang: Vector3 = (pontos[mini(i + 1, pontos.size() - 1)] - pontos[maxi(i - 1, 0)]) / 6.0
		curva.add_point(pontos[i], -tang, tang)
	var total := curva.get_baked_length()
	var ponta := raio_fim if gomos > 0 else 0.0
	var dist: Array[float] = []
	for i in passos + 1:
		dist.append((total - ponta) * i / passos)
	if gomos > 0:
		for i in range(1, 5):
			dist.append(total - ponta + ponta * sin(i * PI / 8))
	var u := Vector3.ZERO
	var aneis: Array = []
	var cores: Array = []
	var ultima := -1.0
	for k in dist.size():
		var s := dist[k]
		var t := (curva.sample_baked(minf(s + 0.02, total)) - curva.sample_baked(maxf(s - 0.02, 0.0))).normalized()
		if u == Vector3.ZERO:
			u = t.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		u = (u - t * u.dot(t)).normalized()
		var v := t.cross(u)
		var r := lerpf(raio, raio_fim, s / total)
		if gomos > 0:
			r *= 1.0 + 0.055 * sin(s * 19.0) # estrangulamento entre os gomos
		if s > total - ponta and ponta > 0.0:
			r *= sqrt(maxf(0.0, 1.0 - pow((s - total + ponta) / ponta, 2)))
		var centro := curva.sample_baked(s)
		var areola := gomos > 0 and s - ultima > 0.05
		if areola:
			ultima = s
		var anel: Array[Vector3] = []
		var cor_anel: Array[Color] = []
		for j in lados:
			var a := TAU * j / lados
			var crista := 1.0 if gomos == 0 else cos(a * gomos) * 0.5 + 0.5
			var dir := u * cos(a) + v * sin(a)
			anel.append(centro + dir * r * (1.0 if gomos == 0 else 0.76 + 0.24 * crista))
			var cor := escuro.lerp(claro, crista if gomos > 0 else rng.randf())
			if gomos > 0:
				cor = cor.lerp(Color("8a745c").darkened(0.35 - 0.35 * crista), 1.0 - smoothstep(pe * 0.75, pe + 0.01, centro.y)) # pé lenhoso
				if areola and crista > 0.95 and k > 0 and centro.y > pe:
					espinho(st, anel[j], dir, t, r)
			cor.a = lerpf(0.3, 1.0, smoothstep(0.0, 0.75, crista)) * lerpf(0.45, 1.0, smoothstep(0.0, 0.22, centro.y)) # sulco e pé escuros
			cor_anel.append(cor)
		aneis.append(anel)
		cores.append(cor_anel)
	for i in aneis.size() - 1:
		for j in lados:
			var n := (j + 1) % lados
			for q in [[i, j], [i + 1, j], [i + 1, n], [i, j], [i + 1, n], [i, n]]:
				vert(st, aneis[q[0]][q[1]], cores[q[0]][q[1]])


static func espinho(st: SurfaceTool, p: Vector3, fora: Vector3, eixo: Vector3, r: float) -> void:
	var lado := eixo.cross(fora) * 0.004
	var comp := clampf(r * 0.25, 0.018, 0.032)
	for d: Vector3 in [fora + eixo * 0.7, fora + eixo.cross(fora) * 0.8, fora - eixo.cross(fora) * 0.8, fora * 1.5 - eixo * 0.5, fora * 1.3 + eixo * 0.2]:
		vert(st, p - lado, ESPINHO)
		vert(st, p + d.normalized() * comp, ESPINHO)
		vert(st, p + lado + eixo * 0.006, ESPINHO)


static func mandacaru(semente: int) -> ArrayMesh:
	rng.seed = semente
	var st := novo()
	tubo(st, [Vector3(0, -0.1, 0), Vector3(0.03, 1.1, 0), Vector3(-0.02, 2.3, 0.03)], 0.15, 0.125, 32, 34, 8, VERDE, VERDE_ESCURO, 0.85)
	# braços em V íngreme, saindo só da metade de cima; alguns ramificam de novo
	var n := rng.randi_range(4, 5)
	for i in n:
		var y := rng.randf_range(0.95, 1.4)
		var a := TAU * i / n + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var alto := rng.randf_range(0.65, 0.95)
		var fora := rng.randf_range(0.34, 0.46)
		var meio := d * fora * 0.72 + Vector3(0, y + alto * 0.42, 0)
		tubo(st, [d * 0.05 + Vector3(0, y, 0), d * fora * 0.45 + Vector3(0, y + 0.13, 0), meio, d * fora + Vector3(0, y + alto, 0)], 0.07, 0.08, 24, 16, 6)
		if i % 2 == 0:
			var d2 := d.rotated(Vector3.UP, 0.9)
			tubo(st, [meio, meio + d2 * 0.12 + Vector3(0, 0.1, 0), meio + d2 * 0.17 + Vector3(0, 0.42, 0)], 0.055, 0.06, 24, 9, 6)
		if i % 3 == 1:
			fruto(st, d * (fora + 0.07) + Vector3(0, y + alto * 0.82, 0), d, 0.04)
	return pronto(st, 0.006)


static func xique_xique(semente: int) -> ArrayMesh:
	rng.seed = semente
	var st := novo()
	# touceira baixa, mais larga que alta, como candelabro
	for i in 11:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 11 + rng.randf_range(-0.25, 0.25))
		var alcance := rng.randf_range(0.3, 0.6) if i % 3 else rng.randf_range(0.06, 0.2)
		var alto := rng.randf_range(0.34, 0.62)
		tubo(st, [d * 0.05 - Vector3(0, 0.08, 0), d * alcance * 0.75 + Vector3(0, 0.07, 0), d * alcance + Vector3(0, alto * 0.5, 0), d * alcance * 1.06 + Vector3(0, alto, 0)], 0.052, 0.058, 24, 12, 6, Color("969a72"), VERDE_ESCURO, 0.05)
	return pronto(st, 0.01)


static func cacto_flor(semente: int) -> ArrayMesh:
	rng.seed = semente
	var st := novo()
	for b: Array in [[Vector3.ZERO, 0.62, 0.19], [Vector3(0.27, 0, 0.12), 0.36, 0.13], [Vector3(-0.2, 0, 0.2), 0.28, 0.11]]:
		var topo: Vector3 = b[0] + Vector3(0.02, b[1], 0)
		tubo(st, [b[0] - Vector3(0, 0.08, 0), topo], b[2], b[2], 40, 12, 10)
		for i in 18:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 18 + 0.17 * (i % 2))
			var lado: Vector3 = d.cross(Vector3.UP) * b[2] * 0.22
			var base: Vector3 = topo - Vector3(0, 0.02, 0)
			var fim: Vector3 = base + d * b[2] * (0.6 if i % 2 else 0.35) + Vector3(0, b[2] * (0.6 if i % 2 else 0.8), 0)
			vert(st, base, Color("c98f4a"))
			vert(st, base.lerp(fim, 0.6) - lado, Color("a2452f"))
			vert(st, fim, Color("b85a3e"))
			vert(st, base, Color("c98f4a"))
			vert(st, fim, Color("b85a3e"))
			vert(st, base.lerp(fim, 0.6) + lado, Color("a2452f"))
	return pronto(st, 0.0)


static func arbusto(semente: int) -> ArrayMesh:
	rng.seed = semente
	var st := novo()
	for i in 5:
		var d := Vector3(cos(i * 1.26), 1.3, sin(i * 1.26)).normalized()
		galho(st, Vector3.ZERO, d, 0.55, 0.035, 5)
	return pronto(st, 0.05)


static func galho(st: SurfaceTool, p: Vector3, d: Vector3, comp: float, raio: float, nivel: int) -> void:
	var torto := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.6), rng.randf_range(-1, 1)) * comp * 0.18
	var fim := p + d * comp
	tubo(st, [p, p + d * comp * 0.5 + torto, fim], raio, raio * 0.6, 5, 3, 0, Color("998e7c"), Color("625042"))
	if nivel == 0:
		return
	for i in 2:
		var nd := (d + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.7), rng.randf_range(-1, 1)) * 0.75).normalized()
		galho(st, fim, nd, comp * 0.68, raio * 0.6, nivel - 1)


## Bola de gravetos, centrada na origem, raio ~0,4 m.
static func bola_gravetos(semente: int) -> ArrayMesh:
	rng.seed = semente
	var st := novo()
	for i in 110:
		var eixo := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var p := eixo.cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized()
		var r := rng.randf_range(0.24, 0.4)
		var pts: Array = []
		var giro := rng.randf_range(1.2, 2.8)
		for k in 5:
			pts.append(p.rotated(eixo, giro * k / 4.0) * (r + rng.randf_range(-0.05, 0.05)) + eixo * rng.randf_range(-0.06, 0.06))
		tubo(st, pts, 0.007, 0.003, 4, 9, 0, GRAVETO, GRAVETO_ESCURO)
	return pronto(st)


static func fruto(st: SurfaceTool, p: Vector3, d: Vector3, r: float) -> void:
	tubo(st, [p, p + d * r * 1.2 + Vector3(0, r * 0.5, 0), p + d * r * 2.2 + Vector3(0, r * 1.2, 0)], r, r * 0.8, 10, 4, 5, Color("b5483c"), Color("7c2a2c"))


## Tufo de capim seco.
static func capim(semente: int) -> ArrayMesh:
	rng.seed = semente
	var st := novo()
	for i in 26:
		var d := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var lado := d.cross(Vector3.UP) * 0.006
		var alto := rng.randf_range(0.1, 0.24)
		var base := d * rng.randf_range(0.0, 0.05)
		var meio := base + d * alto * 0.25 + Vector3(0, alto * 0.65, 0)
		var fim := base + d * alto * rng.randf_range(0.5, 0.9) + Vector3(0, alto, 0)
		var cor := Color("8f7340").lerp(Color("c9a865"), rng.randf())
		var pe := Color(cor.darkened(0.3), 0.4)
		for v: Array in [[base - lado, pe], [meio - lado, cor], [meio + lado, cor], [base - lado, pe], [meio + lado, cor], [base + lado, pe], [meio - lado, cor], [fim, cor], [meio + lado, cor]]:
			vert(st, v[0], v[1])
	return pronto(st, 0.4)


## As três formas abaixo levam material de textura: a cor do vértice é só oclusão.
static func cinza(o: float) -> Color:
	return Color(o, o, o)


## Pedra ou tábua talhada: caixa de cantos gastos e faces irregulares, escura nas juntas.
static func talhado(t: Vector3, semente: int, chanfro := 0.03, rugas := 0.012) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = 2.2
	ruido.fractal_octaves = 3
	var caixa := BoxMesh.new()
	caixa.size = t
	caixa.subdivide_width = clampi(int(t.x / 0.045), 1, 12)
	caixa.subdivide_height = clampi(int(t.y / 0.045), 1, 14)
	caixa.subdivide_depth = clampi(int(t.z / 0.045), 1, 12)
	var r := minf(chanfro, minf(t.x, minf(t.y, t.z)) * 0.4)
	var dentro := t / 2 - Vector3.ONE * r
	var st := novo()
	for v in caixa.get_faces():
		var q := v.clamp(-dentro, dentro)
		var fora := (v - q).normalized()
		var n := ruido.get_noise_3dv(v)
		var falta := (t / 2 - v.abs())
		var borda := falta.x + falta.y + falta.z - maxf(falta.x, maxf(falta.y, falta.z)) # distância à quina mais próxima
		vert(st, q + fora * (r + n * rugas * 2.0), cinza(lerpf(0.42, 1.0, smoothstep(0.0, 0.07, borda)) * (1.0 + minf(n, 0.0) * 0.8)))
	return pronto(st)


## Pau roliço com nós, em pé e centrado.
static func tronco(alto: float, raio: float, semente: int) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = 1.4
	var cil := CylinderMesh.new()
	cil.height = alto
	cil.top_radius = raio * 0.86
	cil.bottom_radius = raio
	cil.radial_segments = 14
	cil.rings = clampi(int(alto / 0.07), 2, 26)
	var st := novo()
	for v in cil.get_faces():
		var n := ruido.get_noise_3d(v.x / raio * 1.2, v.y * 1.6, v.z / raio * 1.2)
		var torto := ruido.get_noise_2d(v.y * 0.9, 9.0) * raio * 0.7
		vert(st, Vector3(v.x * (1.0 + n * 0.45) + torto, v.y, v.z * (1.0 + n * 0.45)), cinza(clampf(0.85 + n, 0.35, 1.0)))
	return pronto(st)


## Rocha com camadas de arenito e fendas.
static func pedra(semente: int, lados := 24, aneis := 14) -> ArrayMesh:
	var ruido := FastNoiseLite.new()
	ruido.seed = semente
	ruido.frequency = 0.9
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	esfera.radial_segments = lados
	esfera.rings = aneis
	var st := novo()
	for v in esfera.get_faces():
		var fenda := 1.0 - smoothstep(0.0, 0.1, absf(ruido.get_noise_3dv(v * 2.6 + Vector3.ONE * 5.0))) # linhas onde o ruído troca de sinal
		var camada := sin((v.y + ruido.get_noise_3dv(v * 1.5) * 0.12) * 34.0)
		var p := v * (1.0 + ruido.get_noise_3dv(v * 2.0) * 0.4 + ruido.get_noise_3dv(v * 7.0) * 0.16 + camada * 0.018 - fenda * 0.07)
		var o := lerpf(0.4, 1.0, smoothstep(-0.42, 0.0, p.y)) * (1.0 - fenda * 0.5) * (0.9 + camada * 0.1)
		vert(st, p * Vector3(1, 0.75, 1), cinza(o))
	return pronto(st)


## Oclusão de verdade entre as peças só existe na versão em C++; aqui ela é estimada em cada forma.
static func sombrear(_raiz: Node3D, _chao: ShaderMaterial) -> void:
	pass
