extends RefCounted

# --- A ARTE DA FASE DA NAVE (o simulador do foguete) ---
#
# Os tiros, as moléculas, o chefe, os respingos e os itens da fase da nave são
# desenhados aqui, por código, no lugar das imagens do Canva da primeira
# versão. O cenário (a Lua cinza, chapada, com estrelas de pixel e a Terra em
# pixel art) pede peças do mesmo material:
#
#   * ESFERAS DE PIXEL, sombreadas em faixas chapadas (luz, cor, sombra e
#     sombra funda), com um pontinho de brilho e o reflexo da borda. Nada de
#     degradê: é o jeito da nave e da Terra;
#   * CONTORNO ESCURO de 2 px, que segura a peça tanto no céu quanto no chão
#     cinza;
#   * CORES APAGADAS nos núcleos (as cores clássicas dos elementos, puxadas
#     para o cinza da Lua) e cor viva SÓ no que importa para jogar.
#
# A COR É QUÍMICA. Vem do indicador universal de pH, o papel que muda de cor:
#
#   ÁCIDO   vermelho       os H ácidos de HCl, H₂SO₄, H₃PO₄ e o tiro de H⁺
#   NEUTRO  verde (pH 7)   o clarão de cada neutralização
#   BASE    azul-violeta   os OH de NaOH, Ca(OH)₂, Al(OH)₃ e o tiro de OH⁻
#
# Quem joga aprende sem ler: bolinha vermelha (H) se apaga com tiro azul
# (OH⁻), bolinha azul (OH) se apaga com tiro vermelho (H⁺), e cada encontro dá
# verde e uma gotinha de água.
#
# As texturas saem uma vez e ficam guardadas (static) entre uma tentativa e
# outra: morrer e recomeçar não desenha nada de novo.

## A natureza de tudo o que voa na fase: cada molécula, cada respingo e cada
## tiro é ÁCIDO ou BASE, e só natureza contrária reage (neutraliza). O tiro de
## H⁺ é ácido; o de OH⁻, base.
enum Natureza { ACIDO, BASE }


static func cor_de(natureza: int) -> Color:
	return ACIDO if natureza == Natureza.ACIDO else BASE


## O íon que neutraliza quem tem esta natureza (o tiro certo contra ela).
static func ion_contra(natureza: int) -> String:
	return "OH⁻" if natureza == Natureza.ACIDO else "H⁺"


static func contraria(natureza: int) -> int:
	return Natureza.BASE if natureza == Natureza.ACIDO else Natureza.ACIDO


# ─────────────────────────────────────────────
#  PALETA
# ─────────────────────────────────────────────

## O contorno de toda peça: o escuro do céu da Lua, puxado para o roxo.
const CONTORNO := Color("1b1420")
## Ácido (indicador universal em pH 1-2).
const ACIDO := Color("f2495c")
## Base (indicador universal em pH 12-13).
const BASE := Color("4f80ff")
## Neutro (pH 7): o clarão da neutralização e o escudo tampão.
const NEUTRO := Color("5fe394")
## A gotinha de H₂O que nasce de cada neutralização.
const AGUA := Color("c6ecff")
## O fosfato: a mesma cor do P no painel CHONPS (AmostraChonps.CORES).
const FOSFATO := Color(1.0, 0.70, 0.30)
const BRANCO := Color("fff8f0")
## O desvio (tiro que bateu na molécula errada e não reagiu).
const INERTE := Color("9a96a8")

## A cor do núcleo de cada molécula: a cor clássica do elemento (Cl verde,
## S amarelo, P laranja, Na violeta...), apagada para conversar com a Lua.
const COR_NUCLEO := {
	"Cl": Color("a3cf72"),
	"SO₄": Color("e5cf5e"),
	"PO₄": Color("f0a04b"),
	"Na": Color("b49cef"),
	"Ca": Color("b3c9bc"),
	"Al": Color("cdb5b8"),
	"P": Color("f0a04b"),
	"O": Color("e6ded8"),
}
## O H do grupo OH (a pontinha clara da hidroxila).
const COR_H_DA_HIDROXILA := Color("eae6f0")

## Para onde a luz vem nas esferas: de cima, à esquerda, e da frente.
const LUZ := Vector3(-0.55, -0.66, 0.52)

const FONTE := preload("res://assets/fonts/ari-w9500-display.ttf")

static var _cache: Dictionary = {}


# ─────────────────────────────────────────────
#  ESFERAS
# ─────────────────────────────────────────────

## Esfera de pixel de [param raio] px na cor dada, com contorno escuro.
## O centro da textura é o centro da esfera.
static func esfera(raio: int, cor: Color, contorno: int = 2) -> ImageTexture:
	var chave := "esfera:%d:%s:%d" % [raio, cor.to_html(), contorno]
	if _cache.has(chave):
		return _cache[chave]

	var lado := (raio + contorno) * 2
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var centro := lado * 0.5
	var r := float(raio)
	var luz := LUZ.normalized()
	var cor_luz := cor.lightened(0.32)
	var cor_sombra := _sombra(cor, 0.30)
	var cor_funda := _sombra(cor, 0.56)
	var cor_reflexo := cor_sombra.lerp(cor, 0.55)
	var cor_brilho := cor.lightened(0.78)
	var raio_brilho := maxf(1.0, r * 0.17)
	var centro_brilho := Vector2(-0.36, -0.42) * r

	for y in lado:
		for x in lado:
			var d := Vector2(x + 0.5 - centro, y + 0.5 - centro)
			var dist := d.length()
			if dist > r + contorno:
				continue
			if dist > r:
				img.set_pixel(x, y, CONTORNO)
				continue
			var q := dist / r
			var n := Vector3(d.x / r, d.y / r, sqrt(maxf(0.0, 1.0 - q * q)))
			var lum := n.dot(luz)
			var px: Color
			if lum > 0.78:
				px = cor_luz
			elif lum > 0.30:
				px = cor
			elif lum > -0.12:
				px = cor_sombra
			else:
				px = cor_funda
			# O reflexo: a beirada de baixo, à direita, um tom acima da sombra.
			if raio >= 7 and dist > r - 1.7 and lum <= 0.30 \
					and d.normalized().dot(Vector2(0.62, 0.78)) > 0.40:
				px = cor_reflexo
			if (d - centro_brilho).length() < raio_brilho:
				px = cor_brilho
			img.set_pixel(x, y, px)

	var tex := ImageTexture.create_from_image(img)
	_cache[chave] = tex
	return tex


## Desenha a esfera centrada em [param pos] (arredondada para o pixel, para a
## textura não borrar).
static func desenhar_esfera(ci: CanvasItem, pos: Vector2, raio: int, cor: Color,
		modulacao: Color = Color.WHITE, contorno: int = 2) -> void:
	var tex := esfera(raio, cor, contorno)
	var meio := tex.get_size() * 0.5
	ci.draw_texture(tex, (pos - meio).round(), modulacao)


## Sombra "de pixel art": mais escura e puxada para o roxo frio, em vez de só
## mais escura (sombra só escurecida fica suja).
static func _sombra(cor: Color, quanto: float) -> Color:
	return cor.darkened(quanto).lerp(Color("2b2140"), quanto * 0.38)


# ─────────────────────────────────────────────
#  LIGAÇÕES (os "palitinhos" entre os átomos)
# ─────────────────────────────────────────────

static func desenhar_ligacao(ci: CanvasItem, a: Vector2, b: Vector2, largura: float = 6.0,
		alfa: float = 1.0, dupla: bool = false) -> void:
	var cor_fora := Color(CONTORNO, alfa)
	var cor_dentro := Color(Color("a49cb5"), alfa)
	if dupla:
		var lado := (b - a).orthogonal().normalized() * (largura * 0.55)
		for s: float in [-1.0, 1.0]:
			ci.draw_line(a + lado * s, b + lado * s, cor_fora, largura * 0.8)
			ci.draw_line(a + lado * s, b + lado * s, cor_dentro, maxf(1.0, largura * 0.8 - 4.0))
		return
	ci.draw_line(a, b, cor_fora, largura)
	ci.draw_line(a, b, cor_dentro, maxf(1.0, largura - 4.0))


# ─────────────────────────────────────────────
#  FÓRMULAS (índices e cargas desenhados à mão)
# ─────────────────────────────────────────────
#
# A fonte do HUD (ari-w9500) não tem ₂, ⁻ nem ⁺. Como na lista de objetivos,
# escreve-se a fórmula com os caracteres de verdade ("HSO₄⁻", "Ca²⁺") e aqui
# cada índice sai menor e mais baixo, e cada carga menor e mais alta.

const _SOBRESCRITOS := {
	0x2070: "0", 0x00B9: "1", 0x00B2: "2", 0x00B3: "3", 0x2074: "4", 0x2075: "5",
	0x2076: "6", 0x2077: "7", 0x2078: "8", 0x2079: "9", 0x207A: "+", 0x207B: "-",
}

## "HSO₄⁻" -> [["HSO", 0], ["4", 1], ["-", 2]] (0 normal, 1 índice, 2 carga).
static func trechos_da_formula(texto: String) -> Array:
	var saida: Array = []
	var atual := ""
	var tipo_atual := 0
	for i in texto.length():
		var codigo := texto.unicode_at(i)
		var tipo := 0
		var c := texto[i]
		if codigo >= 0x2080 and codigo <= 0x2089:
			tipo = 1
			c = char(codigo - 0x2080 + 48)
		elif _SOBRESCRITOS.has(codigo):
			tipo = 2
			c = _SOBRESCRITOS[codigo]
		if tipo != tipo_atual and not atual.is_empty():
			saida.append([atual, tipo_atual])
			atual = ""
		atual += c
		tipo_atual = tipo
	if not atual.is_empty():
		saida.append([atual, tipo_atual])
	return saida


static func _tamanho_do_trecho(tam: int, tipo: int) -> int:
	return tam if tipo == 0 else maxi(8, roundi(tam * 0.64))


static func largura_da_formula(texto: String, tam: int) -> float:
	var largura := 0.0
	for trecho in trechos_da_formula(texto):
		largura += FONTE.get_string_size(trecho[0], HORIZONTAL_ALIGNMENT_LEFT, -1,
			_tamanho_do_trecho(tam, trecho[1])).x
	return largura


## Escreve a fórmula com a base da linha em [param base] (o canto esquerdo).
## Com [param centralizar], [param base] é o meio da linha. Contorno primeiro,
## letra depois, para o contorno de uma letra não cobrir a vizinha.
static func desenhar_formula(ci: CanvasItem, base: Vector2, texto: String, tam: int,
		cor: Color, alfa: float = 1.0, contorno: int = -1, centralizar: bool = false) -> float:
	if texto.is_empty() or alfa <= 0.0:
		return 0.0
	var largura := largura_da_formula(texto, tam)
	var x0 := base.x - largura * 0.5 if centralizar else base.x
	var borda := contorno if contorno >= 0 else roundi(3.0 + tam * 0.16)
	var trechos := trechos_da_formula(texto)
	for passada in 2:
		var x := roundf(x0)
		for trecho in trechos:
			var tipo: int = trecho[1]
			var tam_trecho := _tamanho_do_trecho(tam, tipo)
			var y := base.y
			if tipo == 1:
				y += roundf(tam * 0.24)
			elif tipo == 2:
				y -= roundf(tam * 0.42)
			var pos := Vector2(x, roundf(y))
			if passada == 0:
				if borda > 0:
					ci.draw_string_outline(FONTE, pos, trecho[0], HORIZONTAL_ALIGNMENT_LEFT, -1,
						tam_trecho, maxi(2, roundi(borda * (1.0 if tipo == 0 else 0.7))),
						Color(CONTORNO, alfa))
			else:
				ci.draw_string(FONTE, pos, trecho[0], HORIZONTAL_ALIGNMENT_LEFT, -1, tam_trecho,
					Color(cor, cor.a * alfa))
			x += FONTE.get_string_size(trecho[0], HORIZONTAL_ALIGNMENT_LEFT, -1, tam_trecho).x
	return largura


## Texto comum (sem índices) centralizado, com contorno: placares que voam,
## avisos em cima das moléculas.
static func desenhar_texto(ci: CanvasItem, centro_base: Vector2, texto: String, tam: int,
		cor: Color, alfa: float = 1.0, contorno: int = -1) -> void:
	desenhar_formula(ci, centro_base, texto, tam, cor, alfa, contorno, true)


# ─────────────────────────────────────────────
#  PEÇAS PEQUENAS (desenhadas direto, sem textura)
# ─────────────────────────────────────────────

## O respingo que as moléculas cospem: bolinha com miolo branco, aro na cor
## da natureza dela e contorno escuro. Redonda e lenta, para nunca ser
## confundida com o tiro da nave (comprido e rápido).
static func desenhar_respingo(ci: CanvasItem, pos: Vector2, raio: float, cor: Color,
		pulso: float = 0.0) -> void:
	var p := pos.round()
	var r := raio + pulso
	ci.draw_circle(p, r + 2.0, CONTORNO)
	ci.draw_circle(p, r, cor.darkened(0.15))
	ci.draw_circle(p + Vector2(-0.5, -0.5), r * 0.66, cor.lightened(0.35))
	ci.draw_circle(p + Vector2(-0.5, -0.5), r * 0.36, BRANCO)


## O tiro da nave: um risco comprido, miolo branco e borda na cor do íon.
## O H⁺ (um próton sozinho) é fino; o OH⁻ é mais grosso.
static func desenhar_raio(ci: CanvasItem, cabeca: Vector2, direcao: Vector2, comprimento: float,
		grossura: float, cor: Color, alfa: float = 1.0) -> void:
	var cauda := cabeca - direcao * comprimento
	var meio := cabeca - direcao * (comprimento * 0.45)
	ci.draw_line(cauda, cabeca, Color(cor.darkened(0.35), 0.45 * alfa), grossura + 4.0)
	ci.draw_line(meio, cabeca, Color(cor, alfa), grossura + 2.0)
	ci.draw_line(meio.lerp(cabeca, 0.35), cabeca, Color(cor.lightened(0.55), alfa), grossura)
	ci.draw_circle(cabeca, grossura * 0.5 + 1.5, Color(cor.lightened(0.7), alfa))
	ci.draw_circle(cabeca, maxf(1.0, grossura * 0.5 - 0.5), Color(BRANCO, alfa))


## O íon fosfato que sobra do H₃PO₄: o P no meio e os quatro O em volta.
static func desenhar_fosfato(ci: CanvasItem, pos: Vector2, escala: float = 1.0,
		giro: float = 0.0, alfa: float = 1.0) -> void:
	var mod := Color(1, 1, 1, alfa)
	var raio_o := maxi(2, roundi(5.0 * escala))
	var raio_p := maxi(3, roundi(8.0 * escala))
	var dist := 11.0 * escala
	var atras: Array[Vector2] = []
	var frente: Array[Vector2] = []
	for i in 4:
		var ang := giro + TAU * float(i) / 4.0
		var ponto := pos + Vector2(cos(ang), sin(ang) * 0.62) * dist
		if sin(ang) < 0.0:
			atras.append(ponto)
		else:
			frente.append(ponto)
	for ponto in atras:
		desenhar_ligacao(ci, pos, ponto, 3.0 * escala + 1.0, alfa)
		desenhar_esfera(ci, ponto, raio_o, COR_NUCLEO["O"], mod)
	desenhar_esfera(ci, pos, raio_p, FOSFATO, mod)
	for ponto in frente:
		desenhar_ligacao(ci, pos, ponto, 3.0 * escala + 1.0, alfa)
		desenhar_esfera(ci, ponto, raio_o, COR_NUCLEO["O"], mod)


## A gotinha de água de cada neutralização: H₂O de verdade, o O com os dois H
## em "V" (104,5°, o ângulo da molécula).
static func desenhar_agua(ci: CanvasItem, pos: Vector2, escala: float = 1.0,
		giro: float = 0.0, alfa: float = 1.0) -> void:
	var mod := Color(1, 1, 1, alfa)
	var raio_o := maxi(2, roundi(6.0 * escala))
	var raio_h := maxi(2, roundi(3.5 * escala))
	var dist := 8.5 * escala
	var abertura := deg_to_rad(104.5) * 0.5
	for s: float in [-1.0, 1.0]:
		var ang := giro + PI * 0.5 + abertura * s
		desenhar_esfera(ci, pos + Vector2(cos(ang), sin(ang)) * dist, raio_h, BRANCO, mod, 1)
	desenhar_esfera(ci, pos, raio_o, AGUA, mod, 1)
