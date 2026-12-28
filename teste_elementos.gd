extends SceneTree
## Regras elementais em C++ (native/elementos.h). Roda em verificar.sh
enum { NADA, FOGO, AGUA, RAIO, VENENO, VENTO, TERRA, NEVOA, LAVA, LABAREDA, EXPLOSAO, FUMACA, GELO, TEMPESTADE, LAMA, PECONHA, TROVAO, VIDRO, PARALISIA, MIASMA, PRAGA, POEIRA, TOTAL }
const L := 20
var falhas := 0


func confere(nome: String, certo: bool, valor: Variant = "") -> void:
	if not certo:
		falhas += 1
		printerr("FALHA ", nome, " ", valor)


func campo(mato: float, poca := Rect2i()) -> void:
	var m := PackedFloat32Array()
	for y in L:
		for x in L:
			m.append(-1.0 if poca.has_point(Vector2i(x, y)) else mato)
	confere("inicia", Elementos.inicia(L, L, m) == L * L)


func estado(x: int, y: int) -> int:
	return int(Elementos.chao()[(y * L + x) * 3])


func quantos(id: int) -> int:
	var n := 0
	var c := Elementos.chao()
	for k in L * L:
		n += int(int(c[k * 3]) == id)
	return n


func anda(s: float, onde := PackedFloat32Array()) -> PackedFloat32Array:
	var soma := PackedFloat32Array()
	for i in roundi(s * 60):
		var r := Elementos.passo(1.0 / 60.0, onde)
		if soma.is_empty():
			soma = r
		else:
			for k in r.size():
				soma[k] = soma[k] + r[k] if k % 7 in [0, 6] else r[k]
	return soma


func _initialize() -> void:
	# toda dupla de básicos dá uma fusão própria, igual nas duas ordens
	var vistas := {}
	for a in range(FOGO, TERRA + 1):
		confere("mesmo elemento", Elementos.funde(a, a) == a, a)
		confere("vazio", Elementos.funde(NADA, a) == a, a)
		for b in range(a + 1, TERRA + 1):
			var f: int = Elementos.funde(a, b)
			confere("fusão simétrica", f == Elementos.funde(b, a) and f > TERRA and f < TOTAL, [a, b, f])
			confere("renova a fusão", Elementos.funde(f, a) in [f, NEVOA, VENTO, AGUA, TEMPESTADE], [f, a])
			vistas[f] = true
	confere("15 fusões", vistas.size() == 15, vistas.size())
	confere("pedidas pelo Caio", Elementos.funde(FOGO, AGUA) == NEVOA and Elementos.funde(AGUA, VENTO) == GELO and Elementos.funde(FOGO, TERRA) == LAVA)
	confere("água apaga lava", Elementos.funde(LAVA, AGUA) == NEVOA)
	confere("entrada inválida", Elementos.funde(FOGO, 99) == FOGO and Elementos.funde(-5, FOGO) == FOGO and Elementos.regra(99).is_empty() and Elementos.atinge(99, FOGO, 1.0) == NADA and Elementos.lanca(FOGO, PackedFloat32Array([NAN, 1, 1])) == NADA and Elementos.lanca(FOGO, PackedFloat32Array([1])) == NADA)
	confere("campo inválido", Elementos.inicia(3, 3, PackedFloat32Array([1])) == 0)

	# o raio que veio antes não gasta a trava da fusão; e nem assim dá para prender sem fim
	for par: Array in [[RAIO, AGUA, 0.8], [RAIO, VENENO, 1.5], [RAIO, FOGO, 0.4], [RAIO, VENTO, 0.5], [AGUA, RAIO, 0.8], [VENENO, RAIO, 1.5]]:
		Elementos.limpa(0)
		Elementos.atinge(0, par[0], 1.0)
		anda(0.8, PackedFloat32Array([-5, -5]))
		Elementos.atinge(0, par[1], 1.0)
		confere("a fusão trava o tempo dela", absf(anda_e_mede_trava(5.0) - par[2]) < 0.05, par)
	Elementos.limpa(0)
	var total := 0.0
	for k in 10: # 16 s de raio e veneno, um atrás do outro
		Elementos.atinge(0, RAIO if k % 2 == 0 else VENENO, 1.0)
		total += anda_e_mede_trava(1.6)
	confere("não prende sem fim", total < 7.0, total)

	# raio na célula que já é tempestade ainda corre para a água encostada nela
	campo(0.0)
	var ponto := PackedFloat32Array([10.5, 10.5, 0.0])
	Elementos.lanca(AGUA, ponto)
	Elementos.lanca(RAIO, ponto)
	confere("a célula já é tempestade", estado(10, 10) == TEMPESTADE, estado(10, 10))
	Elementos.lanca(AGUA, PackedFloat32Array([11.5, 10.5, 0.0]))
	Elementos.lanca(RAIO, ponto)
	confere("tempestade conduz para a água ao lado", quantos(TEMPESTADE) == 2 and quantos(AGUA) == 0, [quantos(TEMPESTADE), quantos(AGUA)])

	# corpo: dano por segundo exato, lentidão, trava e fim
	campo(0.0)
	var longe := PackedFloat32Array([-5, -5])
	Elementos.atinge(0, FOGO, 1.0)
	var r := anda(6.0, longe)
	confere("fogo: 4 na hora e 16 em 4 s", absf(r[0] - 20.0) <= 1.0 and r[4] == NADA, r)
	Elementos.atinge(0, AGUA, 1.0)
	r = anda(0.1, longe)
	confere("água deixa lento", is_equal_approx(r[1], 0.25) and r[4] == AGUA and r[0] == 0.0, r)
	confere("molhado e raio", Elementos.atinge(0, RAIO, 1.0) == TEMPESTADE)
	r = anda(0.1, longe)
	confere("tempestade trava e fere", r[2] > 0.6 and r[0] == 20.0, r)
	# uma magia só sai 0,8 s depois da outra: o primeiro elemento precisa esperar no corpo
	for par: Array in [[RAIO, VENTO, TROVAO], [VENTO, RAIO, TROVAO], [RAIO, AGUA, TEMPESTADE], [VENTO, TERRA, POEIRA]]:
		Elementos.limpa(0)
		Elementos.atinge(0, par[0], 1.0)
		anda(1.5, longe)
		confere("funde com a magia seguinte", Elementos.atinge(0, par[1], 1.0) == par[2], par)
	Elementos.limpa(0)
	Elementos.atinge(0, VENTO, 1.0)
	r = anda(0.1, longe)
	confere("vento empurra uma vez", is_equal_approx(r[6], 1.2), r)
	Elementos.atinge(0, FOGO, 1.0)
	anda(0.1, PackedFloat32Array([NAN, NAN]))
	r = anda(1.0, longe)
	confere("fora da conta, limpa", r[0] == 0.0 and r[4] == NADA, r)

	# chão: fogo se espalha pouco no mato, não no chão nu, e rebrota
	campo(0.0)
	Elementos.lanca(FOGO, PackedFloat32Array([10.5, 10.5, 0.0]))
	confere("fogo no chão nu", quantos(FOGO) == 1, quantos(FOGO))
	anda(2.0)
	confere("apaga sem mato", quantos(FOGO) == 0, quantos(FOGO))
	campo(1.0)
	Elementos.lanca(FOGO, PackedFloat32Array([10.5, 10.5, 0.0]))
	var pico := 0
	var tocou := {}
	for i in 40:
		anda(1.0)
		var c := Elementos.chao()
		var n := 0
		for k in L * L:
			if int(c[k * 3]) == FOGO:
				n += 1
				tocou[k] = true
		pico = maxi(pico, n)
	confere("espalha, mas pouco", pico > 2 and tocou.size() > 4 and tocou.size() <= 41 and quantos(FOGO) == 0, [pico, tocou.size()])
	confere("queimou", Elementos.chao()[(10 * L + 10) * 3 + 2] > 0.3, Elementos.chao()[(10 * L + 10) * 3 + 2])
	anda(100.0)
	confere("rebrota", Elementos.chao()[(10 * L + 10) * 3 + 2] < 0.05)

	# poça: apaga o fogo com névoa e conduz o raio inteira, sem sair dela
	campo(0.0, Rect2i(4, 4, 6, 3))
	confere("fogo na poça vira névoa", Elementos.lanca(FOGO, PackedFloat32Array([5.5, 5.5, 0.0])) == NEVOA and estado(5, 5) == NEVOA, estado(5, 5))
	campo(0.0, Rect2i(4, 4, 6, 3))
	confere("raio na poça", Elementos.lanca(RAIO, PackedFloat32Array([4.5, 4.5, 0.0])) == TEMPESTADE and quantos(TEMPESTADE) == 18, quantos(TEMPESTADE))
	r = anda(0.1, PackedFloat32Array([9.5, 6.5]))
	confere("choque em quem está na poça", r[4] == TEMPESTADE and r[2] > 0.0, r)
	anda(2.0)
	confere("a poça volta", quantos(NADA) == L * L, quantos(NADA))
	r = anda(0.2, PackedFloat32Array([5.5, 5.5]))
	Elementos.limpa(0)
	r = anda(0.2, PackedFloat32Array([5.5, 5.5]))
	confere("pisar na poça molha", r[4] == AGUA, r)

	# parado na poça, um raio só não mata nem prende; por baixo da névoa ela ainda conduz
	campo(0.0, Rect2i(4, 4, 6, 3))
	var na_poca := PackedFloat32Array([5.5, 5.5])
	anda(0.6, na_poca)
	Elementos.atinge(0, RAIO, 1.0)
	r = anda(10.0, na_poca)
	confere("choque na poça tem fim", r[0] <= 30.0 and r[2] == 0.0 and r[4] == AGUA, r)
	Elementos.atinge(0, VENTO, 1.0)
	r = anda(4.0, na_poca)
	confere("gelo na poça tem fim", r[2] == 0.0, r)
	Elementos.lanca(FOGO, PackedFloat32Array([5.5, 5.5, 1.0]))
	confere("raio sob a névoa", Elementos.lanca(RAIO, PackedFloat32Array([5.5, 5.5, 0.0])) == TEMPESTADE and quantos(TEMPESTADE) == 18, quantos(TEMPESTADE))

	# golpes seguidos: a trava tem folga e a fusão não repete o golpe
	campo(0.0)
	Elementos.limpa(0)
	Elementos.atinge(0, AGUA, 1.0)
	var preso := 0.0
	var ferido := 0.0
	for i in 16:
		Elementos.atinge(0, VENTO, 1.0)
		for k in 72:
			r = Elementos.passo(1.0 / 60.0, longe)
			preso += float(r[2] > 0.0) / 60.0
			ferido += r[0]
	confere("não prende para sempre", preso < 10.0, preso)
	confere("fusão fere ao nascer", ferido <= 8.0, ferido)

	# fusão no chão e custo
	campo(0.3)
	for par: Array in [[FOGO, TERRA], [TERRA, FOGO]]:
		Elementos.lanca(par[0], PackedFloat32Array([5, 5, 1]))
		confere("lava nas duas ordens", Elementos.lanca(par[1], PackedFloat32Array([5, 5, 1])) == LAVA, par)
		campo(0.3)
	Elementos.lanca(TERRA, PackedFloat32Array([5, 5, 1]))
	Elementos.limpa(0)
	r = anda(1.0, PackedFloat32Array([5, 5]))
	confere("terra solta não fere", r[0] == 0.0 and r[4] == NADA, r)
	campo(0.3)
	Elementos.lanca(AGUA, PackedFloat32Array([10, 10, 2]))
	confere("gelo no chão", Elementos.lanca(VENTO, PackedFloat32Array([10, 10, 2])) == GELO and quantos(GELO) > 8, quantos(GELO))
	anda(7.5)
	confere("derrete em água", quantos(GELO) == 0 and quantos(AGUA) > 8, quantos(AGUA))
	var grande := PackedFloat32Array()
	grande.resize(48 * 40)
	grande.fill(0.5)
	Elementos.inicia(48, 40, grande)
	Elementos.lanca(LABAREDA, PackedFloat32Array([24, 20, 6]))
	var t := Time.get_ticks_usec()
	for i in 600:
		Elementos.passo(1.0 / 60.0, longe)
	var us := (Time.get_ticks_usec() - t) / 600.0
	confere("custo por quadro abaixo de 0,1 ms", us < 100.0, us)
	print("TESTE elementos falhas=", falhas, " custo=%.1f us" % us)
	quit(falhas)


## Anda s segundos de jogo e diz em quantos deles o corpo ficou travado.
func anda_e_mede_trava(s: float) -> float:
	var soma := 0.0
	for k in roundi(s * 60.0):
		if Elementos.passo(1.0 / 60.0, PackedFloat32Array([-5, -5]))[2] > 0.0:
			soma += 1.0 / 60.0
	return soma
