extends SkeletonModifier3D
## Tira o pote da cintura, leva à boca e devolve a mão. Mexe só no braço, na cabeça e no pote,
## por cima do clipe em curso: funciona parado, andando e correndo.
## Potes 1 e 2 usam a mão direita; 3 e 4, a esquerda.

signal mudou # a visibilidade dos potes pode ter mudado
signal gole # o pote chegou à boca

# segundos em que cada parte termina
const ALCANCA := 0.35
const PEGA := 0.47
const SOBE := 0.95
const BEBE := 1.95
const VOLTA := 2.3
const DEVOLVE := 2.42
const SOLTA := 2.78
const POTES := 4
const FILA := 2 # gestos seguidos: bebendo ele não ataca nem esquiva, e mais que isso prende o jogador
const MEIO := Vector3(0, 0.06, 0) # centro do pote, a partir do gancho
const PALMA := Vector3(0, 0.085, -0.042) # centro do pote na mão fechada
const BOCA := Vector3(0, 0.0, 0.115) # a partir do osso da cabeça
const DEDOS := {"indicador": 48.0, "medio": 50.0, "anelar": 52.0, "minimo": 54.0} # graus por junta

var pendentes := 0 # poções já usadas que ele ainda não acabou de beber
var pote := 0 # pote na mão, de 1 a 4; 0 quando não há
var usado := 1 # o mesmo pote, até a mão largar
var t := 0.0
var osso: Skeleton3D


func _ready() -> void:
	osso = get_skeleton()
	active = false
	set_process(false)


## sobraram: poções que ficaram no inventário.
func toma(sobraram: int) -> void:
	pendentes = mini(pendentes + 1, FILA)
	if not active:
		comeca(sobraram)
	mudou.emit()


func comeca(sobraram: int) -> void:
	pote = mini(sobraram + pendentes, POTES)
	usado = pote
	t = 0.0
	active = true
	set_process(true)


func cancela() -> void:
	pendentes = 0
	pote = 0
	active = false
	set_process(false)
	mudou.emit()


func aparece(i: int, no_inventario: int) -> bool:
	if pote == 0:
		return i <= no_inventario + pendentes
	# o da mão é um dos pendentes; os outros ocupam os lugares que sobram
	return i == pote or i - int(i > pote) <= no_inventario + pendentes - 1


func na_boca() -> bool:
	return active and t > SOBE - 0.15 and t < BEBE + 0.1


func _process(delta: float) -> void:
	var antes := t
	t += delta
	if antes < SOBE and t >= SOBE:
		gole.emit()
	if antes < DEVOLVE and t >= DEVOLVE:
		pendentes -= 1
		pote = 0
		mudou.emit()
	if t >= SOLTA:
		if pendentes > 0:
			comeca(GameState.get_item_count(GameState.ITEM_HEALTH_POTION))
			mudou.emit()
		else:
			active = false
			set_process(false)


func _process_modification_with_delta(_delta: float) -> void:
	if t >= SOLTA:
		return
	var direita := usado < 3
	var l := "R" if direita else "L"
	var fora := -1.0 if direita else 1.0 # sinal de x do lado da mão
	var forca := passo(0.0, ALCANCA) * (1.0 - passo(DEVOLVE, SOLTA)) # quanto o braço obedece
	var alto := passo(PEGA, SOBE) * (1.0 - passo(BEBE, VOLTA)) # 0 na cintura, 1 na boca
	var preso := passo(ALCANCA, PEGA) * (1.0 - passo(VOLTA, DEVOLVE)) # 1: o pote segue a mão
	var vira := passo(SOBE - 0.1, BEBE - 0.35) * (1.0 - passo(BEBE - 0.1, BEBE + 0.15)) # pote virado na boca

	var cabeca := osso.find_bone("cabeca")
	var nuca := osso.get_bone_global_pose(cabeca)
	nuca.basis = nuca.basis * Basis(Vector3.RIGHT, deg_to_rad(-16.0) * vira)
	osso.set_bone_global_pose(cabeca, nuca)

	# a mão em volta do pote: X aponta do gargalo para o fundo na direita, ao contrário na esquerda
	var i_pote := osso.find_bone("pote_%d" % usado)
	var no_cinto := osso.get_bone_global_pose(i_pote)
	var quadril := osso.get_bone_global_pose(osso.find_bone("quadril")).basis
	var pega := quadril * (mao(Vector3(0, -0.8, -0.45), Vector3(-fora * 0.25, -0.6, 0.75), fora) if usado % 2
			else mao(Vector3(fora * 0.5, -0.8, 0), Vector3(-fora * 0.8, -0.5, 0), fora)) # o de dentro, pela frente, sem bater no de fora
	var bebendo := nuca.basis * mao(Vector3(fora * 0.25, lerpf(-0.35, 0.55, vira), 0.85), Vector3(-fora * 0.75, 0.7, 0), fora)
	var na_cintura := no_cinto * MEIO - pega * PALMA
	# o gargalo encosta na boca
	var na_boca := nuca * BOCA + bebendo.x * -fora * MEIO.y - bebendo * PALMA
	var base := Basis(pega.get_rotation_quaternion().slerp(bebendo.get_rotation_quaternion(), alto))
	var pulso := na_cintura.lerp(na_boca, alto) + quadril * Vector3(fora * 0.05, 0, 0.09) * sin(PI * alto)
	pulso += quadril * Vector3(fora * 0.05, 0.05, 0.35) * (1.0 - forca) # chega pela frente, sem raspar na coxa que avança
	var cotovelo := quadril * Vector3(fora * 0.5, 0, -1).lerp(Vector3(fora * 0.55, -1.0, 0.1), alto)
	braco(l, fora, pulso, base, cotovelo, forca)

	for dedo: String in DEDOS:
		for junta: int in [1, 2, 3]:
			dobra("%s_%d_%s" % [dedo, junta, l], Vector3.RIGHT, -DEDOS[dedo] * lerpf(0.35, 1.0, preso), forca)
	dobra("polegar_1_" + l, Vector3(-0.3, fora * 0.65, -fora * 0.7), 32.0 * lerpf(0.3, 1.0, preso), forca)
	dobra("polegar_2_" + l, Vector3.RIGHT, -22.0 * preso, forca)

	if preso > 0.0:
		var m := osso.get_bone_global_pose(osso.find_bone("mao_" + l))
		var fundo := m.basis.x * -fora
		var na_mao := Transform3D(Basis(fundo.cross(m.basis.z), fundo, m.basis.z), Vector3.ZERO)
		na_mao.origin = m * PALMA - fundo * MEIO.y
		osso.set_bone_global_pose(i_pote, no_cinto.interpolate_with(na_mao, preso))


func passo(de: float, ate: float) -> float:
	return smoothstep(de, ate, t)


## Eixos da mão: `fundo` é para onde fica o fundo do pote; `dedos`, para onde os dedos apontam.
func mao(fundo: Vector3, dedos: Vector3, fora: float) -> Basis:
	var x := fundo.normalized() * -fora
	var y := (dedos - x * dedos.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## Leva o pulso ao alvo dobrando o cotovelo para o lado pedido.
func braco(l: String, fora: float, pulso: Vector3, base: Basis, para_fora: Vector3, forca: float) -> void:
	var b := osso.find_bone("braco_" + l)
	var a := osso.find_bone("antebraco_" + l)
	var m := osso.find_bone("mao_" + l)
	var c := osso.find_bone("cotovelo_" + l)
	var ombro := osso.get_bone_global_pose(b).origin
	var cima := osso.get_bone_rest(a).origin.length()
	var baixo := osso.get_bone_rest(m).origin.length()
	var falta := pulso - ombro
	var d := clampf(falta.length(), absf(cima - baixo) + 0.01, (cima + baixo) * 0.995)
	var reta := falta.normalized()
	var lado := (para_fora - reta * para_fora.dot(reta)).normalized()
	var ao_longo := (cima * cima - baixo * baixo + d * d) / (2.0 * d)
	var junta := reta * ao_longo + lado * sqrt(maxf(cima * cima - ao_longo * ao_longo, 0.0))
	var u := junta.normalized()
	var f := (reta * d - junta).normalized()
	# o cotovelo é uma dobradiça: o eixo dela é o Z do braço
	var x := (f - u * f.dot(u)).normalized() * fora
	var g_braco := Basis(x, u, x.cross(u))
	var g_ante := g_braco * osso.get_bone_rest(a).basis
	g_ante = Basis(Quaternion(g_ante.y.normalized(), f)) * g_ante
	var g_cotovelo := g_ante
	# metade da torção do pulso vai para o antebraço, senão a manga estrangula
	var sobra := (base * (g_ante * osso.get_bone_rest(m).basis).inverse()).get_rotation_quaternion()
	var torce := wrapf(2.0 * atan2(Vector3(sobra.x, sobra.y, sobra.z).dot(f), sobra.w), -PI, PI)
	g_ante = Basis(f, torce * 0.5) * g_ante
	var pai := osso.get_bone_global_pose(osso.get_bone_parent(b)).basis
	mistura(b, pai.inverse() * g_braco, forca)
	mistura(a, g_braco.inverse() * g_ante, forca)
	mistura(c, g_braco.inverse() * g_cotovelo, forca)
	mistura(m, g_ante.inverse() * base, forca)


func dobra(nome: String, eixo: Vector3, graus: float, forca: float) -> void:
	var i := osso.find_bone(nome)
	mistura(i, osso.get_bone_rest(i).basis * Basis(eixo.normalized(), deg_to_rad(graus)), forca)


func mistura(i: int, giro: Basis, forca: float) -> void:
	osso.set_bone_pose_rotation(i, osso.get_bone_pose_rotation(i).slerp(giro.get_rotation_quaternion(), forca))
