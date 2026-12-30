extends RefCounted

# --- LETRA DE PIXEL CHEIO, COM ÍNDICES ---
#
# Para os textos que ficam em cima de arte em pixel vista de perto (a tela do
# interruptor do laser). Faz duas coisas que a fonte do jogo não faz sozinha:
#
#   SEM BEIRADA CINZA   a ari-w9500 é importada em MSDF, que suaviza a beirada
#                       das letras. fonte() devolve a mesma letra sem isso.
#   ÍNDICES             nenhuma fonte do projeto tem ₂, ₃... escrever() põe no
#                       lugar um algarismo menor e mais baixo. Tanto faz "NH₃" ou
#                       "NH3": algarismo grudado numa letra é índice.
#
# Use tamanhos múltiplos de 11 (11, 22, 33, 55): neles cada ponto da letra tem
# um número inteiro de pixels.
#
# Este arquivo não tem class_name. Quem usa faz
#     const LetraDePixel := preload("res://scripts/ui/letra_de_pixel.gd")

const FONTE := preload("res://assets/fonts/ari-w9500-display.ttf")
const INDICES := "₀₁₂₃₄₅₆₇₈₉"
## Quantos pontos a letra tem de altura.
const PONTOS := 11

static var _fonte: FontFile = null
static var _do_indice: FontVariation = null


## A fonte do jogo sem suavização (uma cópia só, para todo mundo).
static func fonte() -> FontFile:
	if _fonte == null:
		_fonte = FontFile.new()
		_fonte.data = FONTE.data
		_fonte.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_fonte.hinting = TextServer.HINTING_NONE
		_fonte.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_do_indice = FontVariation.new()
		_do_indice.base_font = _fonte
		# O índice desce três pontos da letra dele.
		_do_indice.baseline_offset = 3.0 / PONTOS
	return _fonte


## Escreve o texto no RichTextLabel, no tamanho de letra que ele tem na cena. O
## índice sai no maior múltiplo de 11 que não passa de 60% desse tamanho.
static func escrever(no: RichTextLabel, texto: String) -> void:
	no.add_theme_font_override("normal_font", fonte())
	var tamanho := no.get_theme_font_size("normal_font_size")
	var do_indice := maxi(1, floori(tamanho * 0.6 / PONTOS)) * PONTOS
	no.clear()
	for pedaco: Array in pedacos(texto):
		if pedaco[1]:
			no.push_font(_do_indice, do_indice)
			no.add_text(pedaco[0])
			no.pop()
		else:
			no.add_text(pedaco[0])


## O texto em pedaços: [[texto, é índice], ...]. "NH₃ e H2O" vira [["NH", false],
## ["3", true], [" e H", false], ["2", true], ["O", false]].
static func pedacos(texto: String) -> Array:
	var lista: Array = []
	var anterior := ""
	var era_indice := false
	for letra in texto:
		var e_indice := letra in INDICES
		if e_indice:
			letra = str(INDICES.find(letra))
		elif letra >= "0" and letra <= "9":
			e_indice = era_indice or anterior == ")" or anterior.to_upper() != anterior.to_lower()
		if lista.is_empty() or lista[-1][1] != e_indice:
			lista.append(["", e_indice])
		lista[-1][0] += letra
		anterior = letra
		era_indice = e_indice
	return lista
