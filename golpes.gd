extends RefCounted
## Poses da peixeira, da carabina e do corpo, em quadros-chave.
## Lugares a partir do olho, sem inclinação: x para a direita, y para cima, z para trás. Ângulos em radianos.
## Cada golpe tem preparação, contato e continuação; o ponto mais rápido fica logo antes do contato.

const CONTATO := 0.17 # s entre o clique e a lâmina no alvo
# [tempo, cabo, ponta, fio, giro do tronco (+ para a esquerda), inclinação, mão esquerda, para onde vai o cotovelo]
# Os três golpes foram resolvidos para o pulso ficar na linha do antebraço, sem torção além de 80°, com a lâmina no alvo.
const TALHO := [
	[0.0, Vector3(0.22, -0.30, -0.34), Vector3(-0.26, 0.81, -0.52), Vector3(-0.12, -0.56, -0.82), -0.1, 0.05, Vector3(-0.15, -0.30, -0.30), Vector3(0.96, -0.08, 0.27)],
	[0.09, Vector3(0.31, -0.02, -0.14), Vector3(0.16, 0.98, 0.15), Vector3(-0.13, 0.17, -0.98), -0.45, -0.04, Vector3(-0.16, -0.24, -0.38), Vector3(0.44, -0.89, -0.15)],
	[0.17, Vector3(-0.01, -0.35, -0.48), Vector3(-0.05, 0.31, -0.95), Vector3(-0.58, -0.78, -0.23), 0.15, 0.14, Vector3(-0.20, -0.32, -0.24), Vector3(0.70, -0.71, -0.01)],
	[0.27, Vector3(-0.08, -0.63, -0.31), Vector3(-0.79, -0.20, -0.58), Vector3(0.08, -0.97, 0.21), 0.5, 0.2, Vector3(-0.24, -0.30, -0.16), Vector3(0.90, -0.05, -0.44)],
	[0.36, Vector3(-0.08, -0.62, -0.30), Vector3(-0.85, -0.22, -0.47), Vector3(0.18, -0.98, 0.13), 0.48, 0.17, Vector3(-0.24, -0.30, -0.16), Vector3(0.84, 0.08, -0.54)],
	[0.62, Vector3(0.22, -0.30, -0.34), Vector3(-0.28, 0.82, -0.49), Vector3(-0.12, -0.54, -0.83), -0.1, 0.05, Vector3(-0.15, -0.30, -0.30), Vector3(0.96, -0.07, 0.27)],
]
const REVES := [
	[0.0, Vector3(-0.10, -0.39, -0.38), Vector3(-0.87, 0.48, 0.06), Vector3(-0.35, -0.54, -0.77), 0.25, 0.12, Vector3(-0.20, -0.28, -0.22), Vector3(0.90, 0.06, -0.44)],
	[0.09, Vector3(-0.22, -0.41, -0.27), Vector3(-0.93, 0.26, 0.27), Vector3(-0.33, -0.23, -0.91), 0.55, 0.12, Vector3(-0.22, -0.26, -0.18), Vector3(0.66, -0.63, -0.41)],
	[0.17, Vector3(0.26, -0.19, -0.48), Vector3(-0.36, 0.10, -0.93), Vector3(0.88, 0.36, -0.31), 0.0, 0.12, Vector3(-0.18, -0.30, -0.26), Vector3(0.45, -0.89, -0.05)],
	[0.27, Vector3(0.54, -0.19, -0.16), Vector3(0.42, 0.68, -0.60), Vector3(0.91, -0.31, 0.28), -0.5, 0.02, Vector3(-0.15, -0.28, -0.32), Vector3(-0.23, -0.87, -0.44)],
	[0.36, Vector3(0.55, -0.21, -0.14), Vector3(0.48, 0.72, -0.50), Vector3(0.88, -0.37, 0.30), -0.48, 0.02, Vector3(-0.15, -0.28, -0.32), Vector3(-0.30, -0.81, -0.50)],
	[0.62, Vector3(0.23, -0.30, -0.34), Vector3(-0.25, 0.85, -0.47), Vector3(-0.12, -0.51, -0.85), -0.1, 0.05, Vector3(-0.15, -0.30, -0.30), Vector3(0.95, -0.10, 0.31)],
]
const ESTOCADA := [
	[0.0, Vector3(0.23, -0.32, -0.32), Vector3(-0.20, 0.88, -0.44), Vector3(-0.15, -0.47, -0.87), -0.1, 0.05, Vector3(-0.15, -0.30, -0.30), Vector3(0.89, -0.29, 0.35)],
	[0.10, Vector3(0.27, -0.45, -0.03), Vector3(-0.07, 0.14, -0.99), Vector3(-0.14, -0.98, -0.13), -0.5, 0.0, Vector3(-0.13, -0.25, -0.40), Vector3(0.64, 0.06, 0.76)],
	[0.17, Vector3(-0.05, -0.38, -0.52), Vector3(0.08, 0.15, -0.99), Vector3(-0.83, -0.53, -0.15), 0.3, 0.22, Vector3(-0.22, -0.34, -0.18), Vector3(0.39, -0.91, 0.14)],
	[0.27, Vector3(-0.06, -0.38, -0.53), Vector3(0.07, 0.15, -0.99), Vector3(-0.84, -0.53, -0.15), 0.32, 0.24, Vector3(-0.22, -0.34, -0.18), Vector3(0.38, -0.91, 0.14)],
	[0.62, Vector3(0.22, -0.30, -0.34), Vector3(-0.26, 0.85, -0.46), Vector3(-0.12, -0.50, -0.85), -0.1, 0.05, Vector3(-0.15, -0.30, -0.30), Vector3(0.95, -0.11, 0.31)],
]
# primeiro golpe com o facão na bainha: a lâmina sai para a frente, com a mão na altura da barriga, dá a volta
# pela esquerda e corta na horizontal até a direita. Antes do primeiro quadro a mão ainda está na bainha, em armas.gd.
const SACA := [
	[0.22, Vector3(-0.13, -0.40, -0.42), Vector3(-0.5, -0.25, 0.8), Vector3(-0.85, -0.2, -0.5), 0.45, 0.12, Vector3(-0.24, -0.50, -0.06)],
	[0.29, Vector3(-0.08, -0.36, -0.46), Vector3(-0.93, -0.1, -0.2), Vector3(-0.2, -0.2, -0.95), 0.35, 0.12, Vector3(-0.24, -0.46, -0.06)],
	[0.36, Vector3(0.08, -0.28, -0.50), Vector3(-0.3, 0.05, -0.95), Vector3(0.9, -0.25, -0.3), 0.0, 0.12, Vector3(-0.22, -0.38, -0.12)],
	[0.47, Vector3(0.36, -0.20, -0.36), Vector3(0.75, 0.4, -0.5), Vector3(0.5, -0.6, 0.3), -0.5, 0.05, Vector3(-0.17, -0.30, -0.26)],
	[0.56, Vector3(0.37, -0.20, -0.33), Vector3(0.78, 0.42, -0.42), Vector3(0.5, -0.6, 0.3), -0.5, 0.04, Vector3(-0.16, -0.29, -0.28)],
	[0.84, Vector3(0.22, -0.30, -0.34), Vector3(-0.25, 0.75, -0.6), Vector3(-0.1, -0.5, -0.85), -0.1, 0.05, Vector3(-0.15, -0.30, -0.30)],
]
const COTOVELO := Vector3(0.75, -1, 0.1) # para fora e para baixo
const CONTATO_SACA := 0.36
const DA_BAINHA := 3
const SEQUENCIA := [TALHO, REVES, ESTOCADA, SACA]
# defesa: lâmina atravessada na frente do peito, fio para fora, mão livre protegendo o pescoço
const DEFESA := [0.0, Vector3(0.13, -0.20, -0.40), Vector3(-0.72, 0.62, -0.3), Vector3(-0.1, -0.35, -0.93), -0.25, 0.1, Vector3(-0.13, -0.24, -0.27)]
# aparo: a lâmina varre o golpe para fora
const APARO := [0.0, Vector3(0.27, -0.10, -0.42), Vector3(0.1, 0.95, -0.3), Vector3(0.3, -0.2, -0.93), -0.5, 0.04, Vector3(-0.12, -0.24, -0.32)]


static func contato(qual: int) -> float:
	return CONTATO_SACA if qual == DA_BAINHA else CONTATO


static func duracao(qual: int) -> float:
	return SEQUENCIA[qual][-1][0]


## Pose do golpe `qual` em t: [cabo e lâmina, giro, inclinação, mão esquerda, cotovelo].
static func golpe(qual: int, t: float) -> Array:
	var chaves: Array = SEQUENCIA[qual]
	var i := 0
	while i < chaves.size() - 2 and t >= chaves[i + 1][0]:
		i += 1
	var a: Array = chaves[i]
	var b: Array = chaves[i + 1]
	var k := clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	# acelera até o contato, desacelera depois dele
	if b[0] == contato(qual):
		k = k * k * (2.0 - k) if k < 1.0 else 1.0
	elif a[0] == contato(qual):
		k = 1.0 - pow(1.0 - k, 2.2)
	else:
		k = smoothstep(0.0, 1.0, k)
	return entre(pose(a), pose(b), k)


static func pose(q: Array) -> Array:
	return [lamina(q[1], q[2], q[3]), q[4], q[5], q[6], q[7] if q.size() > 7 else COTOVELO]


static func entre(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Transform3D).interpolate_with(b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), (a[3] as Vector3).lerp(b[3], k), (a[4] as Vector3).lerp(b[4], k)]


## A ponta é -Z e o fio é -Y da peixeira.
static func lamina(onde: Vector3, ponta: Vector3, fio: Vector3) -> Transform3D:
	var z := -ponta.normalized()
	var y := -(fio - z * fio.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), onde)
