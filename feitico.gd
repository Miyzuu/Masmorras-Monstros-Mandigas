extends Node3D
## Magias em volume: uma para cada elemento e fusão, e os projéteis. Só aparência; as regras são de mandinga.gd.
## Referências de cada uma (jogos e vida real): RELATORIO.md, "Magias em volume". Origem da paleta: CREDITOS.md.

enum { NADA, FOGO, AGUA, RAIO, VENENO, VENTO, TERRA, NEVOA, LAVA, LABAREDA, EXPLOSAO, FUMACA, GELO, TEMPESTADE, LAMA, PECONHA, TROVAO, VIDRO, PARALISIA, MIASMA, PRAGA, POEIRA }
const Agua := preload("res://agua.gd")
const ACESAS := [FOGO, RAIO, LAVA, LABAREDA, EXPLOSAO, TEMPESTADE, TROVAO, VIDRO, PARALISIA] # já trazem luz
enum { FONTE, REDEMOINHO, ESTOURO } # os modos de massa.gdshader
# do nascimento ao fim de cada pedaço
const C_CHAMA := ["ffdc90", "ff9a2c", "ee5410", "ac280c", "2c1210"]
const C_LAVA := ["ffc458", "ff7c1c", "cc380c", "5c1a0a", "1e0c08"]
const C_AGUA := ["f4fdff", "c4e9f8", "86c8ea", "b8e2f5", "f4fcff"]
const C_ESPUMA := ["d4f0fb", "eaf8fd", "ffffff", "eef9fd", "ffffff"]
const C_VAPOR := ["f6f8f8", "e4e8ea", "ced5d8", "dde2e4", "f2f4f4"]
const C_POEIRA := ["a8804e", "bd9764", "cbab7c", "d8bd94", "e2cdaa"]
const C_FULIGEM := ["4a3a34", "2c2626", "2a2628", "3c3839", "565254"]
const C_VENENO := ["d0cc40", "b0ac30", "8e9028", "707424", "565a24"]
const C_TOXICA := ["8c8a2c", "6a6e22", "4c551c", "3a421a", "2e341a"]
const C_PECONHA := ["e0e09a", "b4bc48", "8a9c34", "6a7c2c", "a0a84c"]
const C_LAMA := ["8a6442", "765436", "62442a", "523822", "46301e"]
const C_TEMPORAL := ["3a4254", "2e3546", "262c3c", "303848", "465064"]
const C_SOMBRA := ["2c2434", "241c2e", "1c1624", "2a2234", "3c3248"]
const C_BRISA := ["e6dcc6", "d8c8a8", "ccb890", "d8c8a8", "e6dcc6"]
const C_VOLT := ["ffb020", "ffd860", "fffbe0"] # clarão, galho, miolo
const C_AZUL := ["40a8d8", "90e8f0", "f4ffff"]
const C_CHOQUE := ["90c020", "d0f050", "ffffe0"]

static var malhas := {}
static var bandos := {}
var mapa: Node3D
var acesa := false # já tem luz própria
var tinta := Vector3.ZERO # luz fraca do próprio elemento, só no escuro: a magia tem de se ver à noite
var sorte := RandomNumberGenerator.new()


func _init(m: Node3D) -> void:
	mapa = m
	sorte.randomize()


## O efeito do estado `id` no pé do alvo. Devolve quanto dura, em s.
func toca(id: int, pes: Vector3, tamanho := 1.0) -> float:
	global_position = pes + Vector3(0, 0.01, 0)
	scale = Vector3.ONE * tamanho
	var dura := 1.5
	var escuro := smoothstep(0.1, -0.2, mapa.ceu.rumo(Relogio.hora).y)
	var cor: Color = mapa.mandinga.CORES[id]
	tinta = reta(cor, 0.7 * escuro)
	if escuro > 0.0 and id not in ACESAS:
		brasa(cor.to_html(false), 1.0, 4.5, 0.9 * escuro, 1.6)
	match id:
		FOGO: # coluna de chama que afina no alto e vira fumaça; o pé abre rente ao chão
			brasa("ff8a30", 1.1, 6.0, 2.2, 1.6)
			massa({n = 70, cores = C_CHAMA, vel = 5.6, cone = Vector2(0, 0.1), peso = 1.0, raio = 0.42, fecha = 0.3, tam = Vector2(0.36, 0.1), estica = 2.2, vida = 0.68, emite = 0.95, aceso = 1.0, opaco = 0.75})
			massa({n = 46, cores = C_CHAMA, vel = 3.4, cone = Vector2(1.05, 1.5), peso = 1.5, raio = 0.3, tam = Vector2(0.24, 0.05), estica = 1.7, vida = 0.5, emite = 0.25, aceso = 1.0})
			massa({n = 16, cores = C_FULIGEM, vel = 2.6, cone = Vector2(0, 0.25), peso = 0.5, raio = 0.25, tam = Vector2(0.25, 0.6), vida = 0.9, emite = 0.8, opaco = 0.4, mole = 0.9, de = 1.9, atraso = 0.2, clarao = "ff7a24"})
			gotas("ffae35", 20, 4.6, 0.022, true)
		AGUA: # gêiser: a bolha azul incha, rompe e sobe em jatos brancos que desabam
			dura = 1.7
			bolha(["7fd0f0", "4aa8dc", "3a94cc", "a4dcf4", "f0fbff"], 0.35)
			massa({n = 110, cores = C_ESPUMA, vel = 8.4, cone = Vector2(0, 0.07), raio = 0.24, tam = Vector2(0.17, 0.27), estica = 3.0, vida = 1.25, emite = 0.75, opaco = 0.5, mole = 0.9, aceso = 0.12, atraso = 0.16})
			massa({n = 420, cores = C_AGUA, vel = 9.0, cone = Vector2(0, 0.16), raio = 0.24, tam = Vector2(0.05, 0.035), estica = 2.0, vida = 1.4, emite = 0.75, opaco = 0.85, aceso = 0.12, atraso = 0.16})
			massa({n = 26, cores = C_ESPUMA, vel = 7.0, cone = Vector2(0, 0.16), peso = -6.5, raio = 0.2, tam = Vector2(0.22, 0.62), estica = 1.4, vida = 1.2, emite = 0.5, opaco = 0.38, mole = 0.9, atraso = 0.2})
			massa({n = 260, cores = C_AGUA, vel = 4.8, cone = Vector2(0.5, 1.15), raio = 0.4, tam = Vector2(0.05, 0.028), estica = 1.9, vida = 0.8, emite = 0.3, opaco = 0.85, aceso = 0.12, atraso = 0.14})
			anel("d8f4ff", 1.8)
		RAIO: # descarga com galhos finos, repique no mesmo canal e arcos que correm pelo chão
			dura = 1.0
			brasa("ffd070", 1.6, 7.0, 3.2, 0.7)
			raio(C_VOLT, 10.0, 4)
			arcos_no_chao(C_VOLT, 2.0)
			massa({n = 14, cores = C_POEIRA, modo = ESTOURO, alcance = 1.0, sobe = 0.4, achata = 0.2, tam = Vector2(0.15, 0.4), vida = 0.9, emite = 0.1, opaco = 0.4, mole = 0.9})
			gotas("ffe890", 26, 5.0, 0.02, true)
		VENENO: # névoa amarelo-esverdeada que incha na altura do peito
			dura = 1.9
			massa({n = 34, cores = C_VENENO, modo = ESTOURO, alcance = 0.95, sobe = 0.7, achata = 0.9, tam = Vector2(0.24, 0.55), vida = 1.5, emite = 0.35, opaco = 0.42, mole = 1.0, de = 0.7})
			gotas("b8d040", 22, 2.6, 0.03)
		VENTO: # riscos de vento em volta do alvo e um funil quase transparente
			dura = 1.6
			fitas(["c2b896", "d8d0b8", "eeeadc"], 22, 1.2, 3.0)
			massa({n = 60, cores = C_BRISA, modo = REDEMOINHO, alto = 3.2, raio = 0.4, topo = 1.15, giro = 9.0, curva = 0.15, tam = Vector2(0.14, 0.3), estica = 3.2, vida = 0.9, emite = 0.8, opaco = 0.16, mole = 1.0})
			saia(0.8, 0.4)
			folhas(1.0, dura)
		TERRA: # lajes que rompem o chão tortas, com a poeira empurrada para fora
			pontas("rocha", mapa.rocha(), [[0, 0.0, 1.9, 0.12], [5, 0.45, 1.3, 0.4], [8, 0.85, 0.8, 0.65], [12, 1.25, 0.4, 0.8]], 0.36, dura)
			massa({n = 34, cores = C_POEIRA, modo = ESTOURO, alcance = 1.9, sobe = 0.7, achata = 0.3, tam = Vector2(0.22, 0.65), vida = 1.3, emite = 0.18, opaco = 0.55, mole = 0.9})
			lascas(mapa.rocha(), 16, 4.4)
		NEVOA: dura = vapor(C_VAPOR, 0.6) # vapor de água na brasa: rolos brancos que sobem e se juntam
		LAVA: # fonte de lava: leque de coágulos, amarelos na boca e com crosta escura ao cair
			dura = 1.9
			brasa("ff6420", 1.0, 6.0, 2.4, 1.9)
			massa({n = 150, cores = C_LAVA, vel = 7.2, cone = Vector2(0, 0.13), raio = 0.24, tam = Vector2(0.2, 0.13), estica = 1.7, vida = 1.05, emite = 1.0, aceso = 1.0, opaco = 0.9, mole = 0.75})
			massa({n = 900, cores = C_LAVA, vel = 7.9, cone = Vector2(0, 0.24), raio = 0.28, tam = Vector2(0.042, 0.024), estica = 2.0, vida = 1.25, emite = 1.0, aceso = 0.95, opaco = 1.0, mole = 0.25})
			massa({n = 12, cores = C_FULIGEM, vel = 2.4, cone = Vector2(0.1, 0.5), peso = 0.6, raio = 0.3, tam = Vector2(0.3, 0.75), vida = 1.1, emite = 0.8, opaco = 0.4, mole = 0.9, de = 1.6, atraso = 0.25, clarao = "ff5a18"})
			lascas(rocha_quente(), 14, 4.6)
		LABAREDA: # redemoinho de fogo: corda fina, alta e torta sobre a queimada
			dura = 1.9
			brasa("ff8428", 1.6, 7.0, 2.6, 1.9)
			massa({n = 170, cores = C_CHAMA, modo = REDEMOINHO, alto = 5.0, raio = 0.2, topo = 0.3, giro = 12.0, curva = 0.75, tam = Vector2(0.19, 0.11), estica = 2.4, vida = 0.8, emite = 1.2, aceso = 1.0, opaco = 0.75})
			massa({n = 60, cores = C_CHAMA, vel = 2.2, cone = Vector2(0.3, 1.2), peso = 2.5, raio = 0.8, fecha = 0.7, tam = Vector2(0.24, 0.05), estica = 2.0, vida = 0.55, emite = 1.2, aceso = 1.0})
			massa({n = 14, cores = C_FULIGEM, vel = 2.2, cone = Vector2(0, 0.4), raio = 0.4, peso = 0.4, tam = Vector2(0.35, 0.8), vida = 1.0, emite = 1.0, opaco = 0.38, mole = 0.9, de = 3.0, atraso = 0.3, clarao = "ff7a24"})
			fitas(["ff8c2a", "ffc85a"], 5, 0.75, 3.4)
			gotas("ffae35", 26, 5.0, 0.022, true)
		EXPLOSAO: # clarão amarelo com riscos para todo lado; o fogo embola e vira cogumelo de fumaça preta
			dura = 2.2
			brasa("ffb450", 1.2, 9.0, 4.5, 0.9)
			massa({n = 30, cores = C_FULIGEM, modo = ESTOURO, alcance = 1.15, sobe = 1.9, achata = 0.8, tam = Vector2(0.4, 0.85), vida = 1.8, emite = 0.12, opaco = 0.75, mole = 0.6, de = 0.6, atraso = 0.12, clarao = "ff8a30"})
			massa({n = 54, cores = ["ffe2a8", "ff9430", "dc5414", "74240f", "2a1c1c"], modo = ESTOURO, alcance = 1.45, sobe = 1.1, achata = 0.8, tam = Vector2(0.5, 0.62), vida = 0.85, emite = 0.08, aceso = 0.85, opaco = 0.9, mole = 0.4, de = 0.5})
			massa({n = 34, cores = ["fff4d8", "ffd080", "ff9c34", "f8701c", "c03c10"], vel = 13.0, cone = Vector2(0, 1.5), peso = -3.0, tam = Vector2(0.05, 0.02), estica = 9.0, vida = 0.34, emite = 0.06, aceso = 1.0, de = 0.5})
			massa({n = 26, cores = C_POEIRA, modo = ESTOURO, alcance = 2.9, sobe = 0.3, achata = 0.1, tam = Vector2(0.2, 0.6), vida = 1.1, emite = 0.1, opaco = 0.45, mole = 0.9})
			lascas(rocha_quente(), 18, 7.0)
			anel("fff3b0", 3.2)
		FUMACA: dura = vapor(C_TOXICA, 0.72)
		GELO: # cristais de seis faces em moitas, com geada no pé e ar gelado escorrendo
			pontas("cristal", materia("6fb6dc", "1f5682", "dff4ff", 0.0, 1.0, 0.1), [[3, 0.12, 1.5, 0.12], [6, 0.5, 1.15, 0.42], [9, 0.95, 0.7, 0.7], [13, 1.45, 0.4, 0.85]], 0.13, dura)
			massa({n = 30, cores = C_ESPUMA, modo = ESTOURO, alcance = 2.0, sobe = 0.25, achata = 0.08, tam = Vector2(0.2, 0.55), vida = 1.6, emite = 0.3, opaco = 0.3, mole = 1.0})
			gotas("e8faff", 26, 3.4, 0.022, true)
		TEMPESTADE: # nuvem escura que se fecha, chuva e um raio azul-esverdeado com galhos
			dura = 2.1
			brasa("8fe0f0", 1.8, 7.0, 3.0, 0.7, 0.35)
			massa({n = 44, cores = C_TEMPORAL, modo = ESTOURO, alcance = 1.7, sobe = 0.1, achata = 0.16, tam = Vector2(0.45, 0.62), vida = 1.9, emite = 0.25, opaco = 0.85, mole = 0.6, de = 3.7, fundura = 4.6})
			chuva(1.5)
			raio(C_AZUL, 3.7, 5, 0.35)
			arcos_no_chao(C_AZUL, 1.7, 0.35)
		LAMA: # bolha de lama que incha, estoura e espirra em fios grossos
			dura = 1.5
			bolha(["7a5638", "6a4a30", "5a3d27", "4a301d", "4a301d"], 0.4)
			massa({n = 40, cores = C_LAMA, vel = 4.4, cone = Vector2(0.1, 0.6), raio = 0.4, tam = Vector2(0.17, 0.06), estica = 2.6, vida = 0.9, emite = 0.2, opaco = 1.0, mole = 0.35, atraso = 0.2})
			massa({n = 300, cores = C_LAMA, vel = 5.2, cone = Vector2(0.15, 1.0), raio = 0.4, tam = Vector2(0.05, 0.034), estica = 1.5, vida = 0.95, emite = 0.25, opaco = 1.0, mole = 0.25, atraso = 0.2})
			massa({n = 34, cores = C_LAMA, vel = 2.6, cone = Vector2(0.7, 1.35), raio = 0.5, tam = Vector2(0.2, 0.1), estica = 1.4, vida = 0.6, emite = 0.2, opaco = 1.0, mole = 0.18, atraso = 0.2})
		PECONHA: # o gêiser, grosso e ácido
			dura = 1.8
			bolha(["c8c860", "a4ac40", "86903a", "74842c", "a4ac40"], 0.35)
			massa({n = 130, cores = C_PECONHA, vel = 7.0, cone = Vector2(0, 0.1), raio = 0.24, tam = Vector2(0.15, 0.13), estica = 1.8, vida = 1.1, emite = 0.7, opaco = 0.75, mole = 0.85, aceso = 0.15, atraso = 0.16})
			massa({n = 360, cores = C_PECONHA, vel = 7.6, cone = Vector2(0, 0.26), raio = 0.26, tam = Vector2(0.036, 0.022), estica = 1.6, vida = 1.2, emite = 0.7, opaco = 0.95, mole = 0.3, aceso = 0.15, atraso = 0.16})
			massa({n = 180, cores = C_PECONHA, vel = 4.2, cone = Vector2(0.55, 1.2), raio = 0.4, tam = Vector2(0.034, 0.02), estica = 1.6, vida = 0.75, emite = 0.3, opaco = 0.95, mole = 0.3, aceso = 0.15, atraso = 0.14})
			massa({n = 18, cores = C_VENENO, modo = ESTOURO, alcance = 1.3, sobe = 0.8, achata = 0.4, tam = Vector2(0.25, 0.6), vida = 1.3, emite = 0.4, opaco = 0.35, mole = 1.0, atraso = 0.25})
		TROVAO: # o raio e a onda de ar: anel de poeira que varre o chão e vento para fora
			dura = 1.4
			brasa("ffd890", 1.6, 8.0, 3.8, 0.8)
			raio(C_VOLT, 10.0, 5)
			arcos_no_chao(C_VOLT, 2.6)
			massa({n = 50, cores = C_POEIRA, modo = ESTOURO, alcance = 3.0, sobe = 0.5, achata = 0.12, tam = Vector2(0.2, 0.6), vida = 1.2, emite = 0.06, opaco = 0.5, mole = 0.9})
			fitas(["ffe8a0", "ffffff"], 7, 1.7, 1.2)
			anel("fff09a", 3.0)
			gotas("fff09a", 26, 6.0, 0.022, true)
		VIDRO: # fulgurito: o raio funde a areia em galhos ocos de vidro, que saem em brasa e esfriam
			dura = 1.9
			brasa("ffb050", 0.8, 5.5, 2.6, 1.0)
			raio(C_VOLT, 10.0, 2)
			fulgurito(dura)
			massa({n = 20, cores = C_POEIRA, modo = ESTOURO, alcance = 1.3, sobe = 0.6, achata = 0.3, tam = Vector2(0.18, 0.5), vida = 1.0, emite = 0.12, opaco = 0.45, mole = 0.9})
			gotas("ffc860", 24, 4.4, 0.022, true)
		PARALISIA: # arcos presos no corpo e o veneno em suspensão
			dura = 1.4
			brasa("c8e850", 1.0, 3.5, 1.2, 1.3)
			choque(C_CHOQUE, dura)
			massa({n = 14, cores = C_VENENO, modo = ESTOURO, alcance = 0.7, sobe = 0.4, achata = 0.8, tam = Vector2(0.2, 0.42), vida = 1.2, emite = 0.3, opaco = 0.3, mole = 1.0, de = 0.7})
			gotas("d0f050", 18, 3.0, 0.02, true, 1.0)
		MIASMA: # redemoinho de gás
			dura = 2.0
			massa({n = 110, cores = C_VENENO, modo = REDEMOINHO, alto = 3.3, raio = 0.45, topo = 1.05, giro = 6.5, curva = 0.3, tam = Vector2(0.2, 0.42), estica = 1.7, vida = 1.05, emite = 1.1, opaco = 0.42, mole = 0.9})
			fitas(["c8dc50", "e8f4a0"], 5, 1.1, 2.8)
			massa({n = 20, cores = C_TOXICA, modo = ESTOURO, alcance = 1.3, sobe = 0.3, achata = 0.1, tam = Vector2(0.2, 0.5), vida = 1.2, emite = 0.6, opaco = 0.45, mole = 0.9})
		PRAGA: # mãos secas de dedos longos que saem da terra e agarram
			dura = 1.9
			maos(dura)
			massa({n = 34, cores = C_SOMBRA, modo = ESTOURO, alcance = 1.5, sobe = 0.35, achata = 0.12, tam = Vector2(0.22, 0.5), vida = 1.4, emite = 0.6, opaco = 0.55, mole = 0.9})
			lascas(mapa.rocha(), 12, 2.8)
		POEIRA: # redemoinho de poeira do sertão: corda torta que abre no alto e saia de areia no pé
			dura = 2.1
			massa({n = 180, cores = C_POEIRA, modo = REDEMOINHO, alto = 4.8, raio = 0.14, topo = 0.85, giro = 9.0, curva = 0.75, tam = Vector2(0.13, 0.42), estica = 1.5, vida = 1.05, emite = 1.2, opaco = 0.5, mole = 0.9})
			saia(1.3, 1.2)
			folhas(0.8, dura)
	get_tree().create_timer(dura + 0.5, false).timeout.connect(queue_free)
	return dura


## Corpo do projétil. Quem chama move o nó; o rastro fica para trás.
func voa(id: int) -> void:
	match id:
		FOGO:
			massa({n = 40, cores = C_CHAMA, vel = 1.1, cone = Vector2(0, 1.2), peso = 1.0, raio = 0.09, tam = Vector2(0.2, 0.05), estica = 1.5, vida = 0.32, emite = 9.0, aceso = 1.0, de = 0.0, solto = true})
			rastro("ff8c2a", 0.07, 26)
		AGUA:
			massa({n = 34, cores = C_AGUA, vel = 0.5, cone = Vector2(0, 3.1), peso = 0.0, raio = 0.05, tam = Vector2(0.17, 0.08), estica = 1.3, vida = 0.3, emite = 9.0, opaco = 0.85, mole = 0.5, aceso = 0.5, de = 0.0, solto = true})
			rastro("a8e2fa", 0.05, 18)
		RAIO:
			gira(esfera(0.09, brilha("fffbe0")), 0.0)
			choque(C_VOLT, 1.2, true)
			rastro("ffd23c", 0.03, 18)
		VENENO:
			massa({n = 34, cores = C_PECONHA, vel = 0.5, cone = Vector2(0, 3.1), peso = 0.0, raio = 0.05, tam = Vector2(0.16, 0.09), estica = 1.3, vida = 0.35, emite = 9.0, opaco = 0.9, mole = 0.5, aceso = 0.35, de = 0.0, solto = true})
			rastro("a8e04a", 0.06, 20)
		VENTO:
			for i in 3:
				var aro := MeshInstance3D.new()
				aro.mesh = malha("aro", func() -> Mesh:
					var t := TorusMesh.new()
					t.inner_radius = 0.17
					t.outer_radius = 0.2
					t.rings = 24
					t.ring_segments = 4
					return t)
				aro.material_override = brilha(["ffffff", "a6d0c8", "d0ebe4"][i], 0.85)
				aro.rotation = Vector3(i * 1.05, i * 0.7, 0)
				aro.scale = Vector3.ONE * (1.0 + i * 0.25)
				gira(aro, 14.0 - i * 3.0)
			rastro("d0ebe4", 0.05, 16)
		TERRA:
			var pedra := MeshInstance3D.new()
			pedra.mesh = malha("pedra", func() -> Mesh: return Formas.pedra(5, 10))
			pedra.material_override = mapa.rocha()
			pedra.scale = Vector3.ONE * 0.42
			gira(pedra, 9.0)
			rastro("b89f78", 0.07, 16)


# ---------- peças ----------
func malha(nome: String, faz: Callable) -> Mesh:
	if not malhas.has(nome):
		malhas[nome] = faz.call()
	return malhas[nome]


func paleta(cores: Array) -> PackedColorArray:
	return PackedColorArray(cores.map(func(c: String) -> Color: return Color(c)))


func poe(no: GeometryInstance3D, sombra := false) -> void:
	if not sombra:
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)


func brilha(cor: String, alfa := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(cor, alfa)
	if alfa < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = 2
	return m


## Sólido com as texturas PBR do mapa: cor, fendas, contorno, quanto brilha sozinho e quanto é gelo.
func materia(cor: String, sombra: String, borda: String, aceso := 0.0, geada := 0.0, aspero := 0.85, tipo := "sandstone_cracks") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://materia.gdshader")
	var pintura: ProceduralSkyMaterial = mapa.ceu.pintura
	var base := "res://texturas/" + tipo
	for par: Array in [["cor", Color(cor)], ["sombra", Color(sombra)], ["borda", Color(borda)], ["aceso", aceso], ["geada", geada], ["aspero", aspero],
			["cor_t", load(base + ("_cor.jpg" if tipo == "sandstone_cracks" else "_diff.jpg"))], ["normal_t", load(base + "_nor_gl.jpg")], ["uso_t", load(base + "_uso.png")],
			["ceu", pintura.sky_top_color], ["horizonte", pintura.sky_horizon_color]]:
		m.set_shader_parameter(par[0], par[1])
	return m


## Gota ou folha: pequena demais para textura, mas com a luz e a sombra do mapa.
func liso(cor: String, aspero := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(cor)
	m.roughness = aspero
	return m


## Sol ou lua e o ambiente desta hora, para a matéria solta, que faz a própria conta de luz.
func ilumina(m: ShaderMaterial) -> void:
	var ceu: Node3D = mapa.ceu
	var astro: DirectionalLight3D = ceu.sol if ceu.sol.visible else ceu.lua
	m.set_shader_parameter("luz", astro.global_basis.z)
	m.set_shader_parameter("cor_luz", reta(astro.light_color, astro.light_energy))
	m.set_shader_parameter("cor_ambiente", reta(ceu.env.ambient_light_color.lerp(Color.from_hsv(0, 0, ceu.env.ambient_light_color.v), 0.45), maxf(ceu.env.ambient_light_energy * 1.9, 0.42))) # a poeira espalha luz por dentro


func reta(cor: Color, forca: float) -> Vector3:
	var c := cor.srgb_to_linear()
	return Vector3(c.r, c.g, c.b) * forca


## Luz da magia: ilumina o chão e quem está perto e acende a poeira do ar (volumétrica, na Alta e na Ultra).
func brasa(cor: String, alto: float, longe: float, energia: float, dura: float, espera := 0.0) -> void:
	acesa = true
	var foco := OmniLight3D.new()
	foco.light_color = Color(cor)
	foco.omni_range = longe
	foco.omni_attenuation = 1.3
	foco.light_energy = 0.0
	foco.position.y = alto
	foco.light_cull_mask = 0xFFFFF & ~Agua.SO_VISTA
	add_child(foco)
	var ar: ShaderMaterial
	if SaveManager.quality in ["alta", "ultra"]:
		var no := esfera(longe * 0.8, null)
		ar = ShaderMaterial.new()
		ar.shader = preload("res://clarao.gdshader")
		ar.render_priority = 4
		ar.set_shader_parameter("cor", Color(cor))
		ar.set_shader_parameter("forca", 0.0)
		no.material_override = ar
		no.layers = Agua.SO_VISTA # lê a profundidade da tela: fica fora do espelho da poça
		poe(no)
		no.position.y = alto
	var escuro := lerpf(0.35, 1.0, smoothstep(0.3, -0.05, mapa.ceu.rumo(Relogio.hora).y)) # de dia o sol apaga o clarão, como nos lampiões
	var brilho := func(v: float) -> void:
		var treme := v * sorte.randf_range(0.82, 1.0)
		foco.light_energy = energia * treme
		if ar:
			ar.set_shader_parameter("forca", energia * treme * escuro)
	var t := foco.create_tween()
	t.tween_interval(espera)
	t.tween_method(brilho, 0.0, 1.0, 0.07)
	t.tween_method(brilho, 1.0, 0.7, dura * 0.55)
	t.tween_method(brilho, 0.7, 0.0, dura * 0.45)
	t.tween_callback(foco.queue_free)


func rocha_quente() -> ShaderMaterial:
	return materia("ff6a20", "4a1408", "ffd25a", 0.8)


func esfera(raio_dela: float, mat: Material) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha("esfera", func() -> Mesh:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 16
		s.rings = 8
		return s)
	no.scale = Vector3.ONE * raio_dela
	no.material_override = mat
	return no


func gira(no: MeshInstance3D, voltas: float) -> void:
	poe(no)
	if voltas > 0.0:
		no.create_tween().set_loops().tween_property(no, "rotation", Vector3(voltas, voltas * 0.7, 0), 1.0).as_relative()


## Um corpo de pedaços soltos: as chaves são os parâmetros de massa.gdshader, mais n (quantos), de (altura), atraso (s) e solto (voa, longe do chão).
func massa(p: Dictionary) -> void:
	var n: int = p.n if SaveManager.quality != "baixa" else ceili(p.n * 0.6)
	if not bandos.has(n):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malha("bola", func() -> Mesh:
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 12
			s.rings = 7
			return s)
		mm.instance_count = n
		for i in n:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 8, 8))
		bandos[n] = mm # quem move os pedaços é o shader: o mesmo bando serve a todas as magias
	var no := MultiMeshInstance3D.new()
	no.multimesh = bandos[n]
	no.add_to_group("sempre")
	var m := ShaderMaterial.new()
	m.shader = preload("res://massa.gdshader")
	m.render_priority = 2 # o chão dos elementos usa 1
	for nome: String in p:
		if nome not in ["n", "de", "atraso", "solto"]:
			m.set_shader_parameter(nome, paleta(p[nome]) if nome == "cores" else reta(Color(p[nome] as String), 1.6) if nome == "clarao" else p[nome])
	ilumina(m)
	if not p.has("clarao"):
		m.set_shader_parameter("clarao", tinta)
	m.set_shader_parameter("t", -1.0)
	m.set_shader_parameter("semente", float(sorte.randi() % 500))
	no.material_override = m
	poe(no)
	no.position.y = p.get("de", 0.05)
	m.set_shader_parameter("base", 9.0 if p.has("solto") else no.position.y)
	# nuvem densa faz sombra: o mesmo bando, com o material que só a sombra vê
	var escura: ShaderMaterial
	if SaveManager.quality in ["alta", "ultra"] and p.get("aceso", 0.0) < 0.5 and p.opaco >= 0.4 and p.tam.y >= 0.12:
		escura = m.duplicate()
		escura.shader = preload("res://massa_sombra.gdshader")
		var chapa: MultiMeshInstance3D = no.duplicate()
		chapa.material_override = escura
		chapa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		chapa.position = Vector3.ZERO
		no.add_child(chapa)
	var total: float = p.emite + p.vida
	var tempo := no.create_tween()
	tempo.tween_interval(p.get("atraso", 0.0))
	tempo.tween_method(func(s: float) -> void:
		m.set_shader_parameter("t", s)
		if escura:
			escura.set_shader_parameter("t", s), 0.0, total, total)
	tempo.tween_callback(no.queue_free)


## Riscos de vento em hélice, cada um no seu tempo.
func fitas(cores: Array, quantas: int, largo: float, alto: float) -> void:
	var tom: Color = mapa.impacto.claro()
	var hora := Vector3(tom.r, tom.g, tom.b)
	for i in quantas:
		var no := MeshInstance3D.new()
		no.mesh = malha("fita%d" % (i % 4), func() -> Mesh: return helice(0.7 + (i % 4) * 0.3, 0.12 + (i % 4) * 0.09, 0.09 + (i % 3) * 0.05))
		var m := ShaderMaterial.new()
		m.shader = preload("res://fita.gdshader")
		m.render_priority = 2
		m.set_shader_parameter("cor", Color(cores[i % cores.size()] as String))
		m.set_shader_parameter("clareia", hora)
		m.set_shader_parameter("t", 0.0)
		no.material_override = m
		poe(no)
		var y := (i + sorte.randf()) / quantas
		var r := largo * lerpf(0.45, 1.0, y) * sorte.randf_range(0.8, 1.15)
		no.position.y = 0.1 + y * alto
		no.scale = Vector3(r, alto * 0.5, r)
		no.rotation = Vector3(sorte.randf_range(-0.22, 0.22), sorte.randf() * TAU, sorte.randf_range(-0.22, 0.22))
		var corre := no.create_tween()
		corre.tween_interval(sorte.randf() * 0.75 * i / quantas)
		corre.tween_method(func(s: float) -> void: m.set_shader_parameter("t", s), 0.0, 1.0, sorte.randf_range(0.55, 0.85))
		corre.tween_callback(no.queue_free)
		no.create_tween().tween_property(no, "rotation:y", 5.0, 1.4).as_relative()


## Faixa em hélice de raio 1: `voltas`, quanto sobe e a largura. UV.x corre ao longo dela.
func helice(voltas: float, sobe: float, largo: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 49:
		var u := i / 48.0
		var p := Vector3(cos(u * voltas * TAU), u * sobe, sin(u * voltas * TAU))
		var meia := Vector3(p.x * 0.6, 0.8, p.z * 0.6) * largo * sin(PI * clampf(u, 0.04, 0.96))
		for lado: float in [0.0, 1.0]:
			st.set_uv(Vector2(u, lado))
			st.add_vertex(p + meia * (lado * 2.0 - 1.0))
	return st.commit()


## Areia pesada demais para subir, que gira rente ao chão.
func saia(largo: float, emite: float) -> void:
	massa({n = 40, cores = C_POEIRA, modo = REDEMOINHO, alto = 0.5, raio = largo * 0.5, topo = largo, giro = 6.0, curva = 0.0, tam = Vector2(0.14, 0.36), estica = 1.4, vida = 0.75, emite = emite, opaco = 0.45, mole = 0.9})


func folhas(largo: float, dura: float) -> void:
	var roda := Node3D.new()
	add_child(roda)
	roda.create_tween().tween_property(roda, "rotation:y", -TAU * 3.0, dura)
	for i in 9:
		var folha := MeshInstance3D.new()
		folha.mesh = malha("folha", func() -> Mesh:
			var b := BoxMesh.new()
			b.size = Vector3(0.1, 0.012, 0.05)
			return b)
		folha.material_override = liso(["7d5a36", "5e4028", "8a7a3a"][i % 3], 0.9)
		folha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roda.add_child(folha)
		var y := sorte.randf_range(0.3, 2.6)
		folha.position = Vector3.RIGHT.rotated(Vector3.UP, sorte.randf() * TAU) * (0.25 + y * 0.42) * largo + Vector3(0, y, 0)
		folha.create_tween().tween_property(folha, "rotation", Vector3(9, 14, 5), dura)
		folha.scale = Vector3.ONE * 0.01
		var t := folha.create_tween()
		t.tween_property(folha, "scale", Vector3.ONE, 0.2)
		t.tween_interval(dura - 0.5)
		t.tween_property(folha, "scale", Vector3.ONE * 0.01, 0.25)


## Bolha que incha no chão e rompe: o começo do gêiser e da lama.
func bolha(cores: Array, largo: float) -> void:
	massa({n = 12, cores = cores, modo = ESTOURO, alcance = largo * 0.7, sobe = largo * 0.5, achata = 0.5, tam = Vector2(largo, largo * 2.0), vida = 0.3, emite = 0.02, opaco = 0.95, mole = 0.3, aceso = 0.2})


## Rolos que nascem rente ao alvo, sobem e se juntam.
func vapor(cores: Array, opaco: float) -> float:
	massa({n = 46, cores = cores, modo = ESTOURO, alcance = 1.35, sobe = 1.5, achata = 0.5, tam = Vector2(0.28, 0.8), vida = 1.7, emite = 0.7, opaco = opaco, mole = 0.8, de = 0.25})
	massa({n = 22, cores = cores, modo = ESTOURO, alcance = 2.0, sobe = 0.3, achata = 0.1, tam = Vector2(0.22, 0.6), vida = 1.6, emite = 0.5, opaco = opaco * 0.75, mole = 0.9})
	return 2.4


## Galhos de areia fundida, em 5 desenhos.
func malha_fulgurito(vez: int) -> Mesh:
	return malha("fulgurito%d" % (vez % 5), func() -> Mesh:
		var desenho := ImmediateMesh.new()
		desenho.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 5:
			var volta := TAU * i / 5 + sorte.randf_range(-0.3, 0.3)
			var fora := Vector3(cos(volta), 0, sin(volta))
			var ponta := fora * sorte.randf_range(0.5, 1.0) + Vector3.UP * sorte.randf_range(0.9, 1.9)
			var galho := caminho(fora * 0.12 - Vector3(0, 0.1, 0), ponta, 12, 0.05)
			tubo(desenho, galho, 0.15, Color.WHITE, 0.05, 0.45)
			for k in 9:
				var de: Vector3 = galho[2 + k]
				var rumo := (fora.rotated(Vector3.UP, sorte.randf_range(-2.4, 2.4)) + Vector3.UP * sorte.randf_range(-0.1, 0.9)).normalized()
				tubo(desenho, caminho(de, de + rumo * sorte.randf_range(0.16, 0.42), 5, 0.03), 0.06, Color.WHITE, 0.018, 0.5)
		desenho.surface_end()
		return desenho)


## Saem do chão em brasa e esfriam até a cor de vidro sujo.
func fulgurito(dura: float) -> void:
	var no := MeshInstance3D.new()
	no.mesh = malha_fulgurito(sorte.randi())
	no.rotation.y = sorte.randf() * TAU
	var m := materia("ffb040", "e04a14", "fff4c0", 1.0, 0.0, 0.4)
	no.material_override = m
	poe(no, true)
	no.scale = Vector3(0.7, 0.001, 0.7)
	var t := no.create_tween()
	t.tween_property(no, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(dura - 0.45)
	t.tween_property(no, "scale", Vector3(0.7, 0.001, 0.7), 0.28).set_ease(Tween.EASE_IN)
	var esfria := no.create_tween().set_parallel()
	for par: Array in [["cor", "96805a"], ["sombra", "33281a"], ["borda", "d8b070"]]:
		esfria.tween_property(m, "shader_parameter/" + par[0], Color(par[1]), 0.7).set_delay(0.25)
	esfria.tween_property(m, "shader_parameter/aceso", 0.1, 0.7).set_delay(0.25)


## Pontas que saem do chão do centro para fora. Anéis: [quantas, raio, altura, inclinação]; 0 = uma só no meio.
func pontas(forma: String, mat: Material, aneis: Array, grossura: float, dura: float) -> void:
	for a: Array in aneis:
		var n := maxi(a[0], 1)
		for i in n:
			var no := MeshInstance3D.new()
			no.mesh = malha(forma, func() -> Mesh: return prisma(5, 0.62, 0.8) if forma == "rocha" else prisma(6, 0.68, 1.08))
			no.material_override = mat
			var alto: float = a[2] * sorte.randf_range(0.8, 1.2)
			var largo: float = grossura * sorte.randf_range(0.7, 1.15) * sqrt(a[2])
			var volta := TAU * i / n + sorte.randf_range(-0.2, 0.2)
			var fora := Vector3(cos(volta), 0, sin(volta))
			var longe: float = a[1] * sorte.randf_range(0.85, 1.15)
			var eixo := Node3D.new()
			add_child(eixo)
			eixo.position = fora * longe
			eixo.basis = Basis(Vector3.UP.cross(fora).normalized(), a[3] * sorte.randf_range(0.7, 1.2)) * Basis(Vector3.UP, sorte.randf() * TAU)
			no.scale = Vector3(largo, alto, largo * (sorte.randf_range(0.4, 1.0) if forma == "rocha" else 1.0)) # laje, não estaca
			no.position.y = alto * 0.5 - 0.06
			eixo.add_child(no)
			eixo.scale = Vector3(0.6, 0.001, 0.6)
			var t := eixo.create_tween()
			t.tween_interval(longe * 0.11 + sorte.randf() * 0.03)
			t.tween_property(eixo, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_interval(maxf(dura - 0.6 - longe * 0.1, 0.1))
			t.tween_property(eixo, "scale", Vector3(0.7, 0.001, 0.7), 0.28).set_ease(Tween.EASE_IN)


## Coluna de `lados` faces, da base (raio 1) ao ombro, fechada numa ponta fora do centro. Faces secas, sem suavizar.
func prisma(lados: int, ombro: float, largo: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var bico := Vector3(0.22, 0.5, 0.1)
	for i in lados:
		var a := Vector3(cos(TAU * i / lados), 0, sin(TAU * i / lados))
		var b := Vector3(cos(TAU * (i + 1) / lados), 0, sin(TAU * (i + 1) / lados))
		var pe := Vector3(0, -0.5, 0)
		var alto_a := Vector3(0, ombro - 0.5 + a.x * 0.1, 0)
		var alto_b := Vector3(0, ombro - 0.5 + b.x * 0.1, 0)
		for v: Vector3 in [a + pe, b * largo + alto_b, a * largo + alto_a, a + pe, b + pe, b * largo + alto_b, a * largo + alto_a, b * largo + alto_b, bico]:
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Onda no chão que abre e some.
func anel(cor: String, ate: float) -> void:
	var no := MeshInstance3D.new()
	no.mesh = malha("onda", func() -> Mesh:
		var t := TorusMesh.new()
		t.inner_radius = 0.93
		t.outer_radius = 1.0
		t.rings = 40
		t.ring_segments = 4
		return t)
	var m := brilha(cor, 0.95)
	no.material_override = m
	poe(no)
	no.position.y = 0.04
	no.scale = Vector3(0.2, 0.3, 0.2)
	var t := no.create_tween().set_parallel()
	t.tween_property(no, "scale", Vector3(ate, 0.3, ate), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	t.tween_property(m, "albedo_color:a", 0.0, 0.45)
	t.chain().tween_callback(no.queue_free)


## Pingos ou fagulhas que voam e caem.
func gotas(cor: String, quantas: int, rapidez: float, tam: float, acesa := false, de := 0.2) -> void:
	var p := CPUParticles3D.new()
	p.mesh = malha("gota", func() -> Mesh:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 6
		s.rings = 3
		return s)
	p.material_override = brilha(cor) if acesa else liso(cor)
	p.amount = quantas if SaveManager.quality != "baixa" else ceili(quantas * 0.5)
	p.lifetime = 0.95
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 55.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = rapidez * 0.45
	p.initial_velocity_max = rapidez
	p.scale_amount_min = tam * 0.5
	p.scale_amount_max = tam * 1.2
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, 1))
	p.scale_amount_curve.add_point(Vector2(0.7, 0.8))
	p.scale_amount_curve.add_point(Vector2(1, 0))
	poe(p)
	p.position.y = de
	p.emitting = true


func lascas(mat: Material, quantas: int, rapidez: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = malha("lasca", func() -> Mesh:
		var c := CylinderMesh.new()
		c.top_radius = 0.25
		c.bottom_radius = 1.0
		c.height = 1.6
		c.radial_segments = 4
		c.rings = 0
		return c)
	p.material_override = mat
	p.amount = quantas
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 50.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = rapidez * 0.5
	p.initial_velocity_max = rapidez
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.09
	poe(p)
	p.position.y = 0.15
	p.emitting = true


func chuva(dura: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = malha("pingo", func() -> Mesh:
		var b := BoxMesh.new()
		b.size = Vector3(0.012, 0.22, 0.012)
		return b)
	p.material_override = brilha("a8ccff", 0.7)
	p.amount = 46
	p.lifetime = 0.42
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.2, 0.05, 1.2)
	p.direction = Vector3.DOWN
	p.spread = 2.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 8.0
	poe(p)
	p.position.y = 3.2
	p.create_tween().tween_callback(p.set.bind("emitting", false)).set_delay(dura)


func rastro(cor: String, tam: float, quantas: int) -> void:
	var p := CPUParticles3D.new()
	p.mesh = malha("gota", func() -> Mesh:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 6
		s.rings = 3
		return s)
	p.material_override = liso(cor)
	p.amount = quantas
	p.lifetime = 0.3
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1
	p.gravity = Vector3.ZERO
	p.initial_velocity_max = 0.5
	p.scale_amount_min = tam * 0.5
	p.scale_amount_max = tam * 1.2
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, 1))
	p.scale_amount_curve.add_point(Vector2(1, 0))
	poe(p)


## Descarga do alto ao chão, com galhos; muda de caminho `vezes`.
func raio(cores: Array, alto: float, vezes: int, espera := 0.0) -> void:
	for vez in vezes:
		get_tree().create_timer(espera + vez * 0.09 + 0.001, false).timeout.connect(func() -> void:
			if is_inside_tree():
				descarga(malha_raio(cores, alto, vez), 0.1 if vez < vezes - 1 else 0.38))


## A corrente se espalha do ponto do raio, rente ao chão.
func arcos_no_chao(cores: Array, longe: float, espera := 0.0) -> void:
	for vez in 4:
		get_tree().create_timer(espera + vez * 0.11 + 0.001, false).timeout.connect(func() -> void:
			if is_inside_tree():
				descarga(malha_arcos(cores, vez), 0.16, longe * (0.6 + vez * 0.15)))


## Arcos curtos em volta do corpo ou, com `solto`, de uma bola.
func choque(cores: Array, dura: float, solto := false) -> void:
	for vez in int(dura / 0.07):
		get_tree().create_timer(vez * 0.07 + 0.001, false).timeout.connect(func() -> void:
			if is_inside_tree():
				descarga(malha_choque(cores, solto, vez), 0.09))


## Montar um raio custa caro em GDScript: ficam 5 desenhos de cada, feitos ao abrir o mapa e girados ao acaso.
func malha_raio(cores: Array, alto: float, vez: int) -> Mesh:
	return malha("raio%s%d" % [cores[0], vez % 5], func() -> Mesh:
		var topo := Vector3(sorte.randf_range(-0.8, 0.8) * alto / 9.0, alto, sorte.randf_range(-0.8, 0.8) * alto / 9.0)
		var tronco := caminho(topo, Vector3.ZERO, maxi(int(alto * 3.0), 8), 0.26 if alto > 5.0 else 0.17)
		var fios := [[tronco, 0.035, cores[2], cores[0]]]
		for k in 11 if alto > 5.0 else 5:
			var de: Vector3 = tronco[1 + sorte.randi() % (tronco.size() - 3)]
			var galho := caminho(de, de + Vector3(sorte.randf_range(-1.7, 1.7), sorte.randf_range(-1.7, -0.4), sorte.randf_range(-1.7, 1.7)) * minf(alto / 6.0, 1.0), 7, 0.16)
			fios.append([galho, 0.014, cores[1], cores[0]])
			fios.append([caminho(galho[3], galho[3] + Vector3(sorte.randf_range(-0.7, 0.7), -0.5, sorte.randf_range(-0.7, 0.7)), 4, 0.1), 0.008, cores[1], cores[0]])
		return trama(fios))


func malha_arcos(cores: Array, vez: int) -> Mesh:
	return malha("arcos%s%d" % [cores[0], vez % 5], func() -> Mesh:
		var fios := []
		for k in 7:
			var volta := TAU * (k + sorte.randf()) / 7
			var fim := Vector3(cos(volta), 0, sin(volta)) * sorte.randf_range(0.5, 1.0)
			fios.append([caminho(Vector3(0, 0.03, 0), fim + Vector3(0, 0.03, 0), 8, 0.075), 0.008, cores[2], cores[0]])
		return trama(fios))


func malha_choque(cores: Array, solto: bool, vez: int) -> Mesh:
	return malha("choque%s%s%d" % [cores[0], solto, vez % 5], func() -> Mesh:
		var fios := []
		var meio := Vector3.ZERO if solto else Vector3(0, 1.0, 0)
		var raios := Vector3.ONE * 0.24 if solto else Vector3(0.6, 1.2, 0.6)
		for k in 4:
			var a := meio + Vector3(sorte.randfn(0, 1), sorte.randfn(0, 1), sorte.randfn(0, 1)).normalized() * raios
			var b := meio + Vector3(sorte.randfn(0, 1), sorte.randfn(0, 1), sorte.randfn(0, 1)).normalized() * raios
			fios.append([caminho(a, b, 6, raios.x * 0.28), 0.008 if solto else 0.016, cores[2], cores[k % 2]])
		return trama(fios))


## Tudo o que é caro montar, de uma vez, enquanto o mapa abre.
func prepara() -> void:
	for vez in 5:
		malha_raio(C_VOLT, 10.0, vez)
		malha_raio(C_AZUL, 3.7, vez)
		malha_arcos(C_VOLT, vez)
		malha_arcos(C_AZUL, vez)
		malha_choque(C_CHOQUE, false, vez)
		malha_choque(C_VOLT, true, vez)
		malha_fulgurito(vez)


## Cada fio tem o miolo claro e um halo em duas camadas.
func trama(fios: Array) -> Mesh:
	var desenho := ImmediateMesh.new()
	desenho.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in fios:
		tubo(desenho, f[0], f[1] * 11.0, Color(Color(f[3] as String).srgb_to_linear(), 0.7))
		tubo(desenho, f[0], f[1] * 3.0, Color(Color(f[3] as String).srgb_to_linear(), 0.95))
		tubo(desenho, f[0], f[1], Color(f[2] as String).srgb_to_linear())
	desenho.surface_end()
	return desenho


func descarga(desenho: Mesh, some: float, tamanho := 1.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://descarga.gdshader")
	m.render_priority = 3
	m.set_shader_parameter("forca", 1.0)
	var no := MeshInstance3D.new()
	no.mesh = desenho
	no.material_override = m
	poe(no)
	no.rotation.y = sorte.randf() * TAU
	no.scale = Vector3(tamanho, 1.0, tamanho)
	var t := no.create_tween()
	t.tween_property(m, "shader_parameter/forca", 0.0, some).set_ease(Tween.EASE_IN)
	t.tween_callback(no.queue_free)


func caminho(de: Vector3, ate: Vector3, partes: int, torto: float) -> Array[Vector3]:
	var p: Array[Vector3] = []
	for i in partes + 1:
		var solto := torto * float(i > 0 and i < partes)
		p.append(de.lerp(ate, float(i) / partes) + Vector3(sorte.randf_range(-solto, solto), sorte.randf_range(-solto, solto) * 0.4, sorte.randf_range(-solto, solto)))
	return p


## Tubo de cinco lados ao longo do caminho, de `grosso` até `fino` (igual, se não vier); `nos` engrossa e afina ao acaso. Os trechos dividem o anel da junta.
func tubo(desenho: ImmediateMesh, p: Array[Vector3], grosso: float, cor: Color, fino := -1.0, nos := 0.0) -> void:
	var aneis := []
	for i in p.size():
		var eixo := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var lado := (Vector3.RIGHT if absf(p[-1].direction_to(p[0]).x) < 0.8 else Vector3.UP).cross(eixo).normalized()
		var r := grosso if fino < 0.0 else lerpf(grosso, fino, float(i) / (p.size() - 1)) * sorte.randf_range(1.0 - nos, 1.0 + nos)
		aneis.append(range(6).map(func(k: int) -> Array: return [p[i], lado.rotated(eixo, k * TAU / 5), r]))
	for i in p.size() - 1:
		for k in 5:
			for v: Array in [aneis[i][k], aneis[i + 1][k], aneis[i + 1][k + 1], aneis[i][k], aneis[i + 1][k + 1], aneis[i][k + 1]]:
				desenho.surface_set_color(cor)
				desenho.surface_set_normal(v[1])
				desenho.surface_add_vertex(v[0] + v[1] * v[2])


## Mãos secas, maiores que as de gente, que rompem o chão abertas, se dobram sobre o alvo e fecham os dedos.
func maos(dura: float) -> void:
	var pele := materia("a88c6c", "3a2c20", "a89880", 0.0, 0.0, 0.8, "couro")
	var unha := materia("4a3c30", "120e0a", "6a5a48", 0.0, 0.0, 0.5, "couro")
	for i in 6:
		var volta := TAU * i / 6 + sorte.randf_range(-0.25, 0.25)
		var raiz := Node3D.new()
		add_child(raiz)
		raiz.position = Vector3(cos(volta), 0, sin(volta)) * sorte.randf_range(0.75, 0.95)
		raiz.rotation.y = -volta + PI / 2 # o Z do braço aponta para fora
		raiz.scale = Vector3(1, 0.001, 1)
		var braco := gomo(raiz, 0.085, sorte.randf_range(0.42, 0.62), pele, false)
		var pulso := gomo(braco, 0.07, 0.16, pele, true)
		var palma := gomo(pulso, 0.1, 0.24, pele, true)
		palma.get_child(0).scale.x *= 1.55
		var dobras: Array[Node3D] = []
		for d in 5:
			var polegar := d == 4
			var dedo := gomo(palma, 0.042, 0.13 if polegar else 0.19 - absf(d - 1.4) * 0.02, pele, true)
			dedo.position = Vector3(0.14, 0.05, -0.02) if polegar else Vector3((d - 1.5) * 0.075, 0.2, 0)
			dedo.rotation = Vector3(0.25, 0, -0.95 if polegar else (1.5 - d) * 0.2)
			var meio := gomo(dedo, 0.035, 0.15, pele, true)
			var ponta := gomo(meio, 0.026, 0.12, unha, true)
			dobras.append_array([dedo, meio, ponta])
		var t := raiz.create_tween()
		t.tween_interval(sorte.randf() * 0.15)
		t.tween_property(raiz, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(dura - 0.85)
		t.tween_property(raiz, "scale", Vector3(0.8, 0.001, 0.8), 0.35).set_ease(Tween.EASE_IN)
		for par: Array in [[braco, 0.3, -0.35], [pulso, 0.15, -0.55], [palma, 0.2, -0.5]]:
			par[0].rotation.x = par[1]
			var dobra: Tween = par[0].create_tween()
			dobra.tween_interval(0.42)
			dobra.tween_property(par[0], "rotation:x", par[2], 0.36).set_trans(Tween.TRANS_CUBIC)
		for junta in dobras:
			var fecha := junta.create_tween()
			fecha.tween_interval(0.62 + sorte.randf() * 0.1)
			fecha.tween_property(junta, "rotation:x", -0.6, 0.2)


## Um pedaço de braço preso na ponta do anterior.
func gomo(pai: Node3D, grosso: float, longo: float, mat: Material, na_ponta: bool) -> Node3D:
	var junta := Node3D.new()
	junta.set_meta("longo", longo)
	pai.add_child(junta)
	if na_ponta:
		junta.position.y = pai.get_meta("longo")
	var no := MeshInstance3D.new()
	no.mesh = malha("gomo", func() -> Mesh:
		var c := CapsuleMesh.new()
		c.radius = 0.5
		c.height = 2.0
		c.radial_segments = 8
		c.rings = 3
		return c)
	no.material_override = mat
	no.scale = Vector3(grosso * 2.0, longo * 0.62, grosso * 2.0)
	no.position.y = longo * 0.5
	junta.add_child(no)
	return junta
