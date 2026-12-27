extends RefCounted
## Combate em terceira pessoa: esquiva, ataque no clique, mira em primeira pessoa e defesa.
## Também cuida da energia, que vale nas duas câmeras. Teste: teste_combate.gd

const FOLEGO := 10.0 # s de corrida seguida antes de gastar energia
const GASTO_CORRIDA := 0.5 # por segundo
const GASTO_ESQUIVA := 5.0
const RECUPERA := 2.0 # por segundo, sem correr
const DESCANSA := 5.0 # zerou: só volta a correr a partir daqui
const GUARDA_CERTA := 0.3 # s depois de erguer a peixeira em que ela apara até flecha
const ENTRE_GUARDAS := 0.6 # s com a guarda baixa para valer de novo o tempo certo
const FRENTE := 1.25 # rad para cada lado que a defesa cobre
const ALCANCE_ANGULO := 0.45 # rad: sem mirar, o tiro procura o Capanga neste ângulo
const TRANSICAO := 0.15 # s entre a terceira e a primeira pessoa
const ALTURA_ALVO := 1.9
const RAIO_ALVO := 0.38

const ASSOBIO := 0.14 # s do começo do som ao ponto mais forte, que cai no contato
const EMENDA := 1.3 # s para o próximo golpe continuar a sequência
const Golpes := preload("res://golpes.gd")

var mapa: Node3D
var jogo: Node2D
var mirando := false
var mira := 0.0 # 0 em terceira pessoa, 1 com o olho na mira
var defendendo := false
var guarda := 0.0 # s com a peixeira erguida
var baixa := INF # s com ela baixa
var vale := false # esta guarda pode aparar no tempo certo
var virado := 0.0 # s em que o corpo ainda olha para onde atacou
var golpe := INF # s desde o último ataque
var qual := 0 # golpe da sequência: talho, revés e estocada; ou o saque cortando
var chega := 0.0 # s para a lâmina chegar ao alvo
var assobia := 0.0 # s para o som do golpe no ar
var segura_golpe := 0.0 # s parado no contato, para o golpe ter peso
var correndo := 0.0
var cansado := false
var apertou := false


func _init(m: Node3D, j: Node2D) -> void:
	mapa = m
	jogo = j


## Mouse e esquiva só mudam em terceira pessoa. Com Alt, o cursor volta a apontar o chão.
func ativo() -> bool:
	return not mapa.em_iso and not jogo.overview_enabled and jogo.pode_andar() and not Input.is_key_pressed(KEY_ALT)


## Direção do corpo enquanto mira, defende ou ataca; NAN deixa o corpo seguir o passo.
func rumo() -> float:
	return mapa.giro.y + PI if mirando or defendendo or virado > 0.0 else NAN


func passo(delta: float, tecla: Vector2) -> void:
	var livre: bool = ativo() and mapa.loco.esquiva <= 0.0 and not mapa.bebe.active
	var direito := livre and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	mirando = direito and jogo.current_weapon == jogo.Weapon.RIFLE
	var ergue: bool = direito and not mirando
	if ergue and not defendendo:
		vale = baixa >= ENTRE_GUARDAS
		guarda = 0.0
		baixa = 0.0
	defendendo = ergue
	if defendendo:
		guarda += delta
	else:
		baixa += delta
	virado = maxf(0.0, virado - delta)
	if segura_golpe > 0.0:
		segura_golpe -= delta
	else:
		golpe += delta
	if assobia > 0.0:
		assobia -= delta
		if assobia <= 0.0 and jogo.current_weapon == jogo.Weapon.KNIFE:
			AudioManager.play_sfx("golpe_no_ar", randf_range(0.92, 1.08), -7.0)
	if chega > 0.0:
		chega -= delta
		if chega <= 0.0 and jogo.current_weapon == jogo.Weapon.KNIFE and tem_alvo(false):
			jogo.player_attack_cooldown = 0.0
			if jogo.golpeia():
				segura_golpe = 0.05
				jogo.player_attack_cooldown = jogo.KNIFE_INTERVAL - Golpes.CONTATO
		elif chega <= 0.0 and jogo.current_weapon == jogo.Weapon.KNIFE and mapa.impacto.lamina():
			segura_golpe = 0.05

	var pede := ativo() and tecla != Vector2.ZERO and Input.is_physical_key_pressed(KEY_CTRL)
	if pede and not apertou:
		esquiva(tecla)
	apertou = pede
	energia(delta)


func energia(delta: float) -> void:
	if mapa.loco.rapidez > mapa.loco.TROCA and mapa.loco.esquiva <= 0.0:
		var antes := correndo
		correndo += delta
		GameState.energia -= GASTO_CORRIDA * maxf(0.0, correndo - maxf(antes, FOLEGO))
	else:
		if mapa.loco.esquiva <= 0.0:
			correndo = 0.0
		GameState.energia += RECUPERA * delta
	GameState.energia = clampf(GameState.energia, 0.0, GameState.ENERGIA_MAX)
	if GameState.energia <= 0.0:
		cansado = true
	elif GameState.energia >= DESCANSA:
		cansado = false
	mapa.loco.cansado = cansado


func esquiva(tecla: Vector2) -> bool:
	if mapa.loco.esquiva > 0.0 or mapa.bebe.active:
		return false
	if GameState.energia < GASTO_ESQUIVA:
		avisa("SEM ENERGIA")
		return false
	GameState.energia -= GASTO_ESQUIVA
	virado = 0.0
	mapa.route.clear()
	mapa.loco.esquivar(Vector3(tecla.x, 0, tecla.y).normalized())
	mapa.armas.poeira()
	return true


func avisa(frase: String, cor := Color("fff2d6")) -> void:
	for p: Dictionary in jogo.combat_popups:
		if p["text"] == frase:
			return
	jogo._spawn_popup(frase, jogo.player_anchor.position, cor, 14, true, 0.6)


## Clique esquerdo. Verdadeiro se o golpe ou o tiro saiu, mesmo sem acertar.
func ataca() -> bool:
	if not ativo() or defendendo or mapa.loco.esquiva > 0.0 or mapa.bebe.active or jogo.is_reloading or jogo.player_attack_cooldown > 0.0:
		return false
	var carabina: bool = jogo.current_weapon == jogo.Weapon.RIFLE
	if carabina and not GameState.can_fire_rifle():
		avisa("PENTE VAZIO [R]" if jogo.rifle_reserve_ammo > 0 else "SEM BALAS")
		return false
	virado = 0.55
	if not carabina:
		comeca_golpe()
		chega = Golpes.contato(qual)
		assobia = maxf(chega - ASSOBIO, 0.01)
		jogo.player_attack_cooldown = jogo.KNIFE_INTERVAL
		return true
	golpe = 0.0
	if tem_alvo(true):
		return jogo.golpeia(0.0 if mirando else -1.0)
	jogo.player_attack_cooldown = jogo.RIFLE_INTERVAL
	jogo.skip_next_player_attack = false
	GameState.consume_rifle_round()
	jogo._play_audio("shoot")
	jogo._emit_rifle_muzzle_flash()
	return true


## Cliques seguidos emendam talho, revés e estocada. Com o facão na bainha, o primeiro golpe é o próprio saque.
func comeca_golpe() -> void:
	if mapa.armas.saque.peixeira < 0.3:
		qual = Golpes.DA_BAINHA
	else:
		qual = (qual + 1) % Golpes.SEQUENCIA.size() % Golpes.DA_BAINHA if golpe < EMENDA else 0
	golpe = 0.0


## Mirando, vale o centro da tela; sem mirar, o Capanga perto e na direção da câmera.
func tem_alvo(carabina: bool) -> bool:
	if not jogo.capanga_active:
		return false
	var pes: Vector3 = jogo.para_3d(jogo.capanga_anchor.position)
	if mirando:
		var meio: Vector2 = mapa.get_viewport().get_visible_rect().size / 2.0
		var de: Vector3 = mapa.camera.project_ray_origin(meio)
		var ate: Vector3 = de + mapa.camera.project_ray_normal(meio) * 60.0
		var centro := pes + Vector3(0, ALTURA_ALVO / 2.0, 0)
		var toque := Geometry3D.segment_intersects_cylinder(de - centro, ate - centro, ALTURA_ALVO, RAIO_ALVO)
		return not toque.is_empty() and caminho_livre(de, toque[0] + centro)
	if jogo._tile_distance_between_positions(jogo.player_anchor.position, jogo.capanga_anchor.position) > (jogo.RIFLE_RANGE if carabina else jogo.KNIFE_RANGE):
		return false
	var falta: Vector3 = pes - mapa.hero.position
	var desvio := absf(angle_difference(mapa.giro.y + PI, atan2(falta.x, falta.z)))
	return desvio < (ALCANCE_ANGULO if carabina else FRENTE) and caminho_livre(mapa.hero.position + Vector3(0, 1.4, 0), pes + Vector3(0, 1.2, 0))


## As caixas das peças incluem braços e galhos: no plano, só o miolo segura a bala.
func caminho_livre(de: Vector3, ate: Vector3) -> bool:
	for peca: Node3D in mapa.tapam:
		var caixa: AABB = mapa.tapam[peca]
		var sobra := Vector3(caixa.size.x, 0, caixa.size.z) * 0.2
		if AABB(caixa.position + sobra, caixa.size - sobra * 2.0).intersects_segment(de, ate) != null:
			return false
	return true


## Verdadeiro se o golpe não fere. Segurar a defesa para corpo a corpo; flecha, só no tempo certo.
func segura(flecha := false) -> bool:
	if mapa.loco.esquiva > 0.0:
		avisa("ESQUIVOU")
		AudioManager.play_sfx_3d("golpe_no_ar", jogo.para_3d(jogo.capanga_anchor.position) + Vector3(0, 1.2, 0), 0.85, -4.0)
		return true
	var falta: Vector3 = jogo.para_3d(jogo.capanga_anchor.position) - mapa.hero.position
	if not defendendo or absf(angle_difference(mapa.hero.rotation.y, atan2(falta.x, falta.z))) > FRENTE:
		return false
	var certo := vale and guarda <= GUARDA_CERTA
	if flecha and not certo:
		return false
	AudioManager.play_sfx("aparo" if certo else "defesa", randf_range(0.95, 1.05), -2.0 if certo else -5.0)
	mapa.impacto.apara()
	jogo._trigger_screenshake(0.4 if certo else 0.15)
	mapa.armas.choque = 1.0
	if certo:
		mapa.armas.desvio = 1.0
	avisa("HÁ" if certo else "DEFENDEU", Color.WHITE if certo else Color("fff2d6"))
	return true
