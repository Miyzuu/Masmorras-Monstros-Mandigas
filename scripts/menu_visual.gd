class_name MenuVisual
## Desenho comum ao menu inicial, à pausa e às configurações, no mesmo estilo do HUD.

const PAINEL := Color("1b120eee")
const CAMPO := Color("2a1c14")
const REALCE := Color("4a2f1d")
const BORDA := Color("80593a")
const OURO := Color("e8b978")
const TEXTO := Color("f2dfbd")
const APAGADO := Color("b89c78")
const PERIGO := Color("c25a48")
const VERDE := Color("45d6b3")
const TITULO := preload("res://fontes/titulo.tres") # Almendra: nomes e títulos
const NUMERO := preload("res://fontes/numero.tres") # Alegreya Sans: dano, valores em destaque e nomes miúdos
const CORPO := 1.1 # as duas são menores, no mesmo tamanho, que a fonte de antes


static func painel(tela: CanvasItem, r: Rect2, fundo := PAINEL, borda := BORDA, raio := 10.0, traco := 1) -> void:
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = fundo
	caixa.border_color = borda
	caixa.set_border_width_all(traco)
	caixa.set_corner_radius_all(roundi(minf(raio, minf(r.size.x, r.size.y) * 0.5)))
	caixa.corner_detail = 10
	tela.draw_style_box(caixa, r)


## Retângulo cheio de cantos redondos, sem borda.
static func cheio(tela: CanvasItem, r: Rect2, cor: Color, raio := 99.0) -> void:
	painel(tela, r, cor, cor, raio, 0)


## Barra de vida, mana, tempo: pontas redondas e uma luz no alto.
static func medidor(tela: CanvasItem, r: Rect2, parte: float, cor: Color, borda := Color("120b08")) -> void:
	painel(tela, r.grow(1.0), Color("120b08e6"), borda, 99.0)
	var largura := r.size.x * clampf(parte, 0.0, 1.0)
	if largura < 1.0:
		return
	cheio(tela, Rect2(r.position, Vector2(maxf(largura, minf(r.size.y, r.size.x)), r.size.y)), cor)
	if r.size.y > 7.0 and largura > r.size.y * 1.5:
		cheio(tela, Rect2(r.position + Vector2(r.size.y * 0.4, 2), Vector2(largura - r.size.y * 0.8, r.size.y * 0.25)), Color(1, 1, 1, 0.22))


## Pedaço de uma textura recortado com cantos redondos; uv vai de 0 a 1.
static func imagem(tela: CanvasItem, r: Rect2, textura: Texture2D, uv: Rect2, raio := 10.0) -> void:
	var pontos := PackedVector2Array()
	var uvs := PackedVector2Array()
	var miolo := r.grow(-raio)
	for canto in 4:
		var centro: Vector2 = [miolo.end, Vector2(miolo.position.x, miolo.end.y), miolo.position, Vector2(miolo.end.x, miolo.position.y)][canto]
		for i in 7:
			var ponto := centro + Vector2.from_angle((canto + i / 6.0) * PI / 2) * raio
			pontos.append(ponto)
			uvs.append(uv.position + (ponto - r.position) / r.size * uv.size)
	tela.draw_polygon(pontos, PackedColorArray([Color.WHITE]), uvs, textura)


## A fonte comum é a do projeto (gui/theme/custom_font). Título é o texto grande ou o que vier com `titulo`.
static func fonte(frase: String, titulo: bool) -> Font:
	if not titulo:
		return ThemeDB.fallback_font
	for letra in frase:
		if letra.is_valid_int() and frase != "3M":
			return NUMERO
	return TITULO


static func texto(tela: CanvasItem, r: Rect2, frase: String, tamanho: int, cor := TEXTO, lado := HORIZONTAL_ALIGNMENT_CENTER, titulo := false) -> void:
	var fonte := fonte(frase, titulo or tamanho >= 20)
	tamanho = roundi(tamanho * CORPO)
	var base := r.get_center().y + (fonte.get_ascent(tamanho) - fonte.get_descent(tamanho)) * 0.5
	tela.draw_string(fonte, Vector2(r.position.x, roundf(base) + 1.0), frase, lado, r.size.x, tamanho, Color(0.05, 0.03, 0.02, cor.a))
	tela.draw_string(fonte, Vector2(r.position.x, roundf(base)), frase, lado, r.size.x, tamanho, cor)


static func botao(tela: CanvasItem, r: Rect2, frase: String, sobre: bool, ativo := true, perigo := false, destaque := false) -> void:
	var cor := PERIGO if perigo else OURO
	if not ativo:
		painel(tela, r, Color(CAMPO, 0.55), Color(BORDA, 0.4))
		texto(tela, r, frase, 14, Color(APAGADO, 0.55), HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	painel(tela, r, REALCE if sobre or destaque else CAMPO, cor if sobre or destaque else BORDA)
	if sobre:
		cheio(tela, Rect2(r.position + Vector2(7, 11), Vector2(3, r.size.y - 22)), cor)
	texto(tela, r, frase, 14, cor.lightened(0.25) if sobre or destaque else TEXTO, HORIZONTAL_ALIGNMENT_CENTER, true)


## Linha de opção: nome à esquerda, valor à direita. Sem setas quando só informa.
static func opcao(tela: CanvasItem, r: Rect2, nome: String, valor: String, sobre: bool, ativo := true) -> void:
	painel(tela, r, REALCE if sobre and ativo else CAMPO, OURO if sobre and ativo else Color(BORDA, 1.0 if ativo else 0.4))
	texto(tela, r.grow_individual(-16, 0, 0, 0), nome, 13, TEXTO if ativo else APAGADO, HORIZONTAL_ALIGNMENT_LEFT)
	var campo := Rect2(r.end.x - 196, r.position.y, 184, r.size.y)
	if ativo:
		texto(tela, campo, "‹", 18, OURO, HORIZONTAL_ALIGNMENT_LEFT)
		texto(tela, campo, "›", 18, OURO, HORIZONTAL_ALIGNMENT_RIGHT)
	texto(tela, campo, valor, 13, OURO if ativo else APAGADO)


static func barra(tela: CanvasItem, r: Rect2, parte: float) -> void:
	medidor(tela, r, parte, OURO.darkened(0.15), BORDA)
	var botao_x := Vector2(r.position.x + r.size.x * parte, r.get_center().y)
	tela.draw_circle(botao_x, 8.0, TEXTO)
	tela.draw_circle(botao_x, 5.0, REALCE)


static func tecla(tela: CanvasItem, r: Rect2, letra: String, cor := OURO) -> void:
	painel(tela, r, cor, cor.darkened(0.4), 5.0)
	var fonte := ThemeDB.fallback_font
	tela.draw_string(fonte, Vector2(r.position.x, roundf(r.get_center().y + 4.0)), letra, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color("1a100b"))


static func moeda(tela: CanvasItem, r: Rect2, valor: int, tamanho := 14) -> void:
	ItemVisuals.draw_item(tela, Rect2(r.position, Vector2(r.size.y, r.size.y)), "coin")
	texto(tela, r.grow_individual(-r.size.y - 4.0, 0, 0, 0), str(valor), tamanho, OURO, HORIZONTAL_ALIGNMENT_LEFT)
