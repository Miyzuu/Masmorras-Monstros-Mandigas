extends RefCounted
## Locomoção do jogador: WASD anda, Shift + WASD corre, soltar correndo freia.
## A velocidade do corpo sai dos próprios clipes, para o pé não deslizar.
## Teste: teste_locomocao.gd (roda em verificar.sh)

const ANDAR := 1.17 # m/s do clipe caminhada: 1,40 m em 1,2 s
const CORRER := 3.08 # m/s do clipe corrida: 2,34 m em 0,76 s
const TROCA := 2.0 # m/s em que caminhada e corrida se trocam
const FREIA := 1.6 # acima disto, soltar as teclas usa o clipe parada
const ACELERA := 5.0 # m/s²
const DESACELERA := 4.0
const SOLTA := 2.5 # o quanto o clipe parada perde no começo
const PARA := 6.0 # parada curta de quem anda
const GIRO := 10.0 # rad/s
const ESQUIVA := 0.45 # s; o corpo avança uns 2,4 m
const APOIO_D := 0.36 # s do clipe parada em que o pé direito apoia; o esquerdo apoia em 0
const APOIO_E := 0.62 # segundo apoio do pé esquerdo, já a 1,4 m/s
# m/s medidos nos clipes do Lampião a cada 0,02 s, na escala 1
const QUADRO := 0.02
const V_ARRANQUE := [0, 0.029, 0.097, 0.18, 0.25, 0.303, 0.351, 0.396, 0.442, 0.49, 0.541, 0.6, 0.667, 0.742, 0.824, 0.912, 1.004, 1.1, 1.205, 1.321, 1.444, 1.568, 1.688, 1.8, 1.905, 2.007, 2.106, 2.202, 2.294, 2.38, 2.465, 2.549, 2.631, 2.707, 2.776, 2.835, 2.883, 2.931, 2.976, 3.017, 3.049, 3.071, 3.079]
const V_PARADA := [3.079, 3.068, 3.039, 2.998, 2.949, 2.898, 2.85, 2.803, 2.752, 2.698, 2.642, 2.585, 2.528, 2.473, 2.421, 2.372, 2.329, 2.291, 2.256, 2.224, 2.192, 2.16, 2.126, 2.089, 2.048, 2, 1.941, 1.867, 1.783, 1.692, 1.596, 1.5, 1.391, 1.265, 1.142, 1.039, 0.968, 0.913, 0.865, 0.823, 0.782, 0.74, 0.699, 0.66, 0.622, 0.583, 0.542, 0.497, 0.445, 0.391, 0.336, 0.284, 0.236, 0.188, 0.141, 0.101, 0.07, 0.045, 0.023, 0.006, 0]

var corpo: CharacterBody3D
var anim: AnimationPlayer
var clipe := ""
var rapidez := 0.0 # m/s pedidos ao corpo
var rende := 1.0 # quanto do pedido virou movimento: cai ao raspar na parede
var tempo := 0.0 # s dentro de arranque ou parada
var rumo := Vector3.BACK
var fator := 1.0 # bônus de velocidade do personagem: acelera corpo e clipe juntos
var batida := 0 # quadros seguidos sem sair do lugar
var esquiva := 0.0 # s que faltam da esquiva
var cansado := false # sem energia: só anda


func _init(c: CharacterBody3D, a: AnimationPlayer) -> void:
	corpo = c
	anim = a
	toca("parado", 0.0, 0.0)


func esquivar(para_onde: Vector3) -> void:
	esquiva = ESQUIVA
	rumo = para_onde
	batida = 0
	toca("corrida", 0.25, 0.08)


## tecla: direção no chão do mundo (x, z), já girada pela câmera.
## frente: para onde o corpo olha, andando para qualquer lado; NAN segue o passo.
func passo(delta: float, tecla: Vector2, correr: bool, rota: Array[Vector3], frente := NAN) -> void:
	if esquiva > 0.0:
		gira(rumo, delta * 2.0)
		rapidez = lerpf(3.2, 7.4, esquiva / ESQUIVA)
		esquiva = maxf(0.0, esquiva - delta)
		corpo.velocity = Vector3(rumo.x * rapidez, corpo.velocity.y - 9.8 * delta, rumo.z * rapidez)
		corpo.move_and_slide()
		anim.speed_scale = 1.5
		rapidez = minf(rapidez, CORRER)
		rende = 1.0
		return
	var solto := is_nan(frente)
	correr = correr and solto and not cansado
	delta *= fator
	var quer := 0.0
	var teto := INF
	var falta := Vector3.ZERO
	if tecla != Vector2.ZERO:
		rota.clear()
		quer = CORRER if correr else ANDAR
		if solto:
			gira(Vector3(tecla.x, 0, tecla.y), delta)
			rumo = Vector3(sin(corpo.rotation.y), 0, cos(corpo.rotation.y))
		else:
			rumo = Vector3(tecla.x, 0, tecla.y).normalized()
	elif not rota.is_empty():
		# clique: corre se estiver longe, chega andando e para no ponto
		falta = plano(rota[0] - corpo.position)
		var resta := falta.length()
		for i in range(1, rota.size()):
			resta += rota[i - 1].distance_to(rota[i])
		quer = CORRER if resta > (2.0 if clipe in ["arranque", "corrida"] else 3.5) and not cansado else ANDAR
		teto = maxf(sqrt(2.0 * PARA * resta), 0.15)
		if falta.length() > 0.001:
			gira(falta, delta)
			# correndo segue o corpo, em curva; andando vai reto, senão não acerta o ponto
			rumo = Vector3(sin(corpo.rotation.y), 0, cos(corpo.rotation.y)) if rapidez > ANDAR else falta.normalized()

	if not solto:
		corpo.rotation.y = rotate_toward(corpo.rotation.y, frente, GIRO * 1.6 * delta)
	if batida >= 3:
		rapidez = 0.5 if quer > 0.0 else 0.0 # empurra de leve, parado, até a passagem abrir
		toca("parado", 0.0)
	elif quer > 0.0:
		anda(quer, delta)
	else:
		para(delta)
	rapidez = minf(rapidez, teto)

	var v := rumo * rapidez
	if not rota.is_empty() and falta.length() <= rapidez * delta:
		v = falta / delta
		rota.pop_front()
	v *= fator
	corpo.velocity = Vector3(v.x, corpo.velocity.y - 9.8 * delta, v.z)
	corpo.move_and_slide()
	if v.length() > 0.05:
		rende = clampf(plano(corpo.get_real_velocity()).length() / v.length(), 0.0, 1.0)
		batida = mini(batida + 1, 8) if rende < 0.25 else maxi(batida - 1, 0)
	elif quer == 0.0:
		rende = 1.0
		batida = 0
	anim.speed_scale = fator
	if clipe in ["caminhada", "corrida"]:
		anim.speed_scale = fator * clampf(rapidez * rende / (ANDAR if clipe == "caminhada" else CORRER), 0.4, 2.3)
		if not solto and rumo.dot(Vector3(sin(corpo.rotation.y), 0, cos(corpo.rotation.y))) < -0.3:
			anim.speed_scale *= -1.0 # de costas, o passo toca ao contrário


func anda(quer: float, delta: float) -> void:
	if batida > 0:
		return # acabou de bater: espera firmar para não arrancar e parar de novo
	if quer == CORRER and clipe in ["parado", "parada"] and rapidez <= ANDAR:
		var i := 0
		while V_ARRANQUE[i] < rapidez:
			i += 1
		toca("arranque", i * QUADRO)
	if clipe == "arranque" and quer == CORRER:
		tempo += delta
		rapidez = move_toward(rapidez, curva(V_ARRANQUE, tempo), 12.0 * delta)
		if tempo >= (V_ARRANQUE.size() - 1) * QUADRO:
			toca("corrida", 0.0, 0.05)
		return
	rapidez = move_toward(rapidez, quer, (ACELERA if quer > rapidez else DESACELERA) * delta)
	var v := rapidez * rende
	if clipe == "corrida":
		# só troca quando um pé vai apoiar: fora daí a mistura arrasta o pé
		if v < (TROCA + 0.6 if quer == ANDAR else TROCA - 0.1) and fposmod(fase(), 0.5) > 0.42:
			toca("caminhada", fase())
	elif v > TROCA + 0.1 and (quer == CORRER or clipe != "caminhada"):
		toca("corrida", fase())
	else:
		toca("caminhada", fase())


func para(delta: float) -> void:
	if clipe == "parada":
		tempo += delta
		rapidez = move_toward(rapidez, minf(rapidez, curva(V_PARADA, tempo)), 12.0 * delta)
		if tempo >= (V_PARADA.size() - 1) * QUADRO:
			rapidez = 0.0
			toca("parado", 0.0)
	elif rapidez > FREIA and clipe in ["arranque", "corrida"]:
		# a freada só encaixa com um pé no chão: até lá perde velocidade correndo
		rapidez = move_toward(rapidez, FREIA + 0.01, SOLTA * delta)
		var f := fase()
		toca("corrida", f)
		if f < 0.2:
			toca("parada", (0.0 if rapidez > 2.2 else APOIO_E) + f * 0.76)
		elif f >= 0.55 and f < 0.65:
			toca("parada", APOIO_D + (f - 0.55) * 0.76)
	elif clipe == "caminhada" and rapidez > 0.6 and absf(fposmod(fase(), 0.5) - 0.2) > 0.05:
		# completa o passo (até 0,5 s): parar com os pés abertos arrasta o pé
		rapidez = move_toward(rapidez, ANDAR, DESACELERA * delta)
	elif clipe == "soco" and anim.is_playing():
		pass # o golpe termina sozinho; andar interrompe
	else:
		rapidez = move_toward(rapidez, 0.0, PARA * delta)
		toca("parado", 0.0, 0.2)


## Ponto da passada, de 0 a 1: em 0 o pé esquerdo apoia, em 0,5 o direito. Vale para os dois laços.
func fase() -> float:
	match clipe:
		"caminhada", "corrida":
			return fposmod(anim.current_animation_position / anim.current_animation_length, 1.0)
		"arranque":
			return clampf(1.0 - (0.84 - tempo) / 0.76, 0.2, 0.999)
		"parada":
			return fposmod(tempo / 0.72 if tempo < APOIO_D else 0.5 + (tempo - APOIO_D) / 0.54, 1.0)
	return 0.2 # parado: o pé esquerdo já está à frente


## Entra no clipe; em arranque e parada, `em` é em segundos, nos laços é a fase.
func toca(nome: String, em: float, mistura := 0.15) -> void:
	if clipe == nome:
		return
	clipe = nome
	tempo = em
	anim.play(nome, mistura)
	anim.seek(em * anim.current_animation_length if nome in ["caminhada", "corrida"] else em)


func curva(tabela: Array, t: float) -> float:
	var q := clampf(t / QUADRO, 0.0, tabela.size() - 1.0)
	return lerpf(tabela[int(q)], tabela[mini(int(q) + 1, tabela.size() - 1)], fmod(q, 1.0))


func gira(para_onde: Vector3, delta: float) -> void:
	corpo.rotation.y = rotate_toward(corpo.rotation.y, atan2(para_onde.x, para_onde.z), GIRO * delta)


func plano(p: Vector3) -> Vector3:
	return Vector3(p.x, 0, p.z)
