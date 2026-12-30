extends Node

# --- GERA A ARTE DO INTERRUPTOR DO LASER VISTO DE PERTO ---
#
# É a caixinha das quatro luzes da torre (o tile 11,6 do Buildings.png) em
# close, para a tela do puzzle. Não é o tile ampliado: é um desenho novo, com a
# mesma cara (caixa azul-escura em pé, faixa mais clara no alto e quatro luzes
# quadradas em coluna à direita).
#
# O TAMANHO: cada pixel daqui vira 3 na tela, o mesmo de todo o resto da fase (o
# tile é desenhado em escala 2 e a câmera tem zoom 1,5). A caixa tem 136 x 210,
# então na tela ela tem 408 x 630, 70% dos 900 de altura do jogo. Mostre SEMPRE
# em escala inteira (3).
#
# AS PEÇAS (uma PNG para cada, em PASTA): dá para redesenhar qualquer uma à mão
# sem tocar nas outras, desde que ela continue do mesmo tamanho.
#   caixa.png          a caixa inteira, com o visor, os parafusos e os berços onde
#                      as outras peças encaixam
#   plaquinha.png      onde a fórmula é escrita (o texto é um nó, não está aqui)
#   luz_apagada.png    a luz vermelha
#   luz_acendendo.png  3 quadros lado a lado, do vermelho até o verde
#   luz_acesa.png      a luz verde
#   halo.png           o clarão em volta da luz acesa (vai por baixo dela)
#   trilha_apagada.png o fio de cada luz até a lateral
#   trilha_acesa.png   o mesmo fio, verde
#   pulso.png          3 quadros lado a lado, a onda verde que sai da caixa ao
#                      resolver (cada quadro tem FOLGA_DO_PULSO a mais de cada lado)
#
# COMO RODAR: abra esta cena e aperte F6 (ou: godot --headless --path .
# res://tools/gerar_arte_do_interruptor.tscn). Depois o editor reimporta as PNG
# sozinho. Com uma pasta depois do "--", grava lá, para experimentar.

const PASTA := "res://assets/fase nitrogenio/interruptor/"

const CAIXA := Vector2i(136, 210)
## O alto da primeira fileira e a distância de uma para a outra.
const PRIMEIRA_FILEIRA := 40
const PASSO := 38
const FILEIRAS := 4
## O canto de cada peça na primeira fileira (as outras descem de PASSO em PASSO).
const CANTO_DA_PLAQUINHA := Vector2i(10, PRIMEIRA_FILEIRA)
const CANTO_DA_LUZ := Vector2i(94, PRIMEIRA_FILEIRA)
const CANTO_DA_TRILHA := Vector2i(123, PRIMEIRA_FILEIRA + 10)
const TAMANHO_DA_PLAQUINHA := Vector2i(76, 30)
const TAMANHO_DA_LUZ := Vector2i(30, 30)
const VISOR := Rect2i(19, 6, 98, 24)
## A emenda que fecha a chapa das fileiras. Embaixo dela só há os parafusos.
const EMENDA_DE_BAIXO := 190
const FOLGA_DO_PULSO := 12

## Uma letra por cor. As marcadas com (tile) foram lidas do próprio sprite
## pequeno, e as outras são os degraus de luz e de sombra delas.
const COR := {
	# O aço da caixa, do contorno ao brilho.
	"0": Color("10121c"), "1": Color("1a1e2e"), "2": Color("20253a"),
	"3": Color("252a37"),  # (tile) a borda
	"4": Color("2a3143"),
	"5": Color("30384c"),  # (tile) a caixa
	"6": Color("394359"), "7": Color("47536d"), "z": Color("505d7a"), "8": Color("5c6b89"), "9": Color("8292b0"),
	"A": Color("b4c1d8"),
	# A faixa do alto.
	"f": Color("2f4a68"), "g": Color("37546b"),
	"h": Color("3e5e72"),  # (tile) a faixa
	"i": Color("4b7088"), "j": Color("6593ac"), "k": Color("93bccf"),
	# O vidro do visor.
	"v": Color("0b0f18"), "w": Color("0f1522"), "x": Color("141c2d"), "y": Color("1c2740"),
	# O vermelho apagado.
	"p": Color("2b0407"), "q": Color("4d0609"), "r": Color("6d080a"), "s": Color("8b0a0a"),
	"t": Color("a81512"), "u": Color("cf4436"), "U": Color("f0a08c"),
	# O verde aceso.
	"B": Color("0a3319"), "C": Color("12602c"), "D": Color("1f9a3f"), "E": Color("3fd15a"),
	"I": Color("5bdd70"), "F": Color("7bea8b"), "G": Color("b6f9bd"), "H": Color("ebffec"),
	# O fio (as cores do cabo da mesma folha).
	"l": Color("1d161a"), "m": Color("2e1313"), "n": Color("431212"), "o": Color("600909"),
}


func _ready() -> void:
	var pasta := ProjectSettings.globalize_path(PASTA)
	var pedida := OS.get_cmdline_user_args()
	if not pedida.is_empty():
		pasta = pedida[0].path_join("")
	DirAccess.make_dir_recursive_absolute(pasta)
	var pecas := {
		"caixa": _caixa(), "plaquinha": _plaquinha(), "pulso": _pulso(),
		"luz_apagada": _luz_apagada(), "luz_acendendo": _luz_acendendo(), "luz_acesa": _luz_acesa(),
		"halo": _halo(), "trilha_apagada": _trilha(false), "trilha_acesa": _trilha(true),
	}
	for nome: String in pecas:
		var erro := (pecas[nome] as Image).save_png(pasta + nome + ".png")
		print(pasta + nome, ".png -> ", "ok" if erro == OK else "ERRO %d" % erro)
	print(">>> ARTE DO INTERRUPTOR GERADA <<<")
	get_tree().quit()


# ─────────────────────────────────────────────────────────────
# O PINCEL
# ─────────────────────────────────────────────────────────────

func _nova(tamanho: Vector2i) -> Image:
	return Image.create_empty(tamanho.x, tamanho.y, false, Image.FORMAT_RGBA8)


func _px(im: Image, x: int, y: int, letra: String) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
		im.set_pixel(x, y, COR[letra])


func _ret(im: Image, r: Rect2i, letra: String) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_px(im, x, y, letra)


## Uma linha deitada e uma em pé, com as duas pontas incluídas.
func _deitada(im: Image, x0: int, x1: int, y: int, letra: String) -> void:
	for x in range(x0, x1 + 1):
		_px(im, x, y, letra)


func _em_pe(im: Image, x: int, y0: int, y1: int, letra: String) -> void:
	for y in range(y0, y1 + 1):
		_px(im, x, y, letra)


## Um retângulo sem os pixels dos quatro cantos.
func _sem_cantos(im: Image, r: Rect2i, letra: String, corte: int = 1) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if _beirada(r, x, y, corte) >= 0:
				_px(im, x, y, letra)


## Quantos pixels faltam até a beirada do retângulo com os cantos cortados em
## 45 graus. Zero é a própria beirada, e negativo é fora.
func _beirada(r: Rect2i, x: int, y: int, corte: int) -> int:
	var e := x - r.position.x
	var d := r.end.x - 1 - x
	var c := y - r.position.y
	var b := r.end.y - 1 - y
	return mini(mini(mini(e, d), mini(c, b)),
		mini(mini(e + c, d + c), mini(e + b, d + b)) - corte)


## Um desenho escrito em letras (o ponto não pinta).
func _carimbo(im: Image, x: int, y: int, linhas: Array) -> void:
	for j in linhas.size():
		var linha: String = linhas[j]
		for i in linha.length():
			if linha[i] != ".":
				_px(im, x + i, y + j, linha[i])


# ─────────────────────────────────────────────────────────────
# A CAIXA
# ─────────────────────────────────────────────────────────────

func _caixa() -> Image:
	var im := _nova(CAIXA)
	var toda := Rect2i(Vector2i.ZERO, CAIXA)
	# O corpo com o chanfro. A luz vem de cima e da esquerda.
	for y in CAIXA.y:
		for x in CAIXA.x:
			var fundo := _beirada(toda, x, y, 4)
			if fundo < 0:
				continue
			_px(im, x, y, "0" if fundo == 0 else ("5" if fundo > 4 else _chanfro(toda, x, y, fundo)))
	_textura(im)
	_faixa(im)
	_visor(im)
	_emendas(im)
	_bercos(im)
	var direita := CAIXA.x - 15
	var embaixo := EMENDA_DE_BAIXO + 5
	for lugar: Array in [[8, 14, 0], [direita, 14, 1], [8, embaixo, 2], [direita, embaixo, 3]]:
		_parafuso(im, lugar[0], lugar[1], lugar[2])
	_desgaste(im)
	return im


## A cor do chanfro, pelo lado em que o pixel está e pela distância da beirada.
func _chanfro(r: Rect2i, x: int, y: int, fundo: int) -> String:
	var e := x - r.position.x
	var d := r.end.x - 1 - x
	var c := y - r.position.y
	var b := r.end.y - 1 - y
	var menor := mini(mini(e, d), mini(c, b))
	if c == menor and c <= mini(e, d):
		return ["8", "7", "6", "6"][fundo - 1]
	if b == menor and b <= mini(e, d):
		return ["1", "2", "3", "4"][fundo - 1]
	if e == menor:
		return ["7", "6", "6", "5"][fundo - 1]
	return ["2", "3", "4", "4"][fundo - 1]


## Manchinhas de um tom só acima ou abaixo da chapa. Discretas: de longe a caixa
## é lisa.
func _textura(im: Image) -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 67
	for i in 40:
		var x := sorte.randi_range(6, CAIXA.x - 14)
		var y := sorte.randi_range(PRIMEIRA_FILEIRA - 4, CAIXA.y - 8)
		var letra := "4" if i % 3 else "6"
		var comprida := sorte.randi_range(2, 6)
		_deitada(im, x, x + comprida, y, letra)
		if sorte.randf() < 0.4:
			_deitada(im, x + 1, x + comprida - 1, y + 1, letra)
	# A sujeira que escorre da faixa: riscos em pé, um tom abaixo.
	for risco: Array in [[6, 9], [7, 4], [9, 3], [125, 3], [127, 11], [129, 6]]:
		_em_pe(im, risco[0], 35, 35 + risco[1], "4")


## A faixa mais clara, de aço escovado, e a sombra dela na chapa.
func _faixa(im: Image) -> void:
	var fim := CAIXA.x - 5
	_ret(im, Rect2i(4, 4, CAIXA.x - 8, 28), "h")
	for risco: Array in [[6, 25, 9, "g"], [fim - 12, 10, 8, "g"], [fim - 9, 26, 6, "i"]]:
		_deitada(im, risco[0], risco[0] + risco[2], risco[1], risco[3])
	_deitada(im, 4, fim, 4, "k")
	_deitada(im, 4, fim, 5, "j")
	_em_pe(im, 4, 5, 30, "j")
	_em_pe(im, fim, 5, 30, "g")
	_deitada(im, 5, fim, 29, "g")
	_deitada(im, 4, fim, 30, "f")
	_deitada(im, 4, fim, 31, "f")
	_deitada(im, 3, fim + 1, 32, "1")
	_deitada(im, 4, fim, 33, "3")
	_deitada(im, 4, fim, 34, "4")


## O visor do título: moldura de metal, vidro escuro com linhas de tela e dois
## reflexos inclinados.
func _visor(im: Image) -> void:
	_sem_cantos(im, VISOR, "f", 1)
	_deitada(im, VISOR.position.x + 1, VISOR.end.x - 2, VISOR.end.y - 1, "j")
	_sem_cantos(im, VISOR.grow(-1), "0", 1)
	_vidro(im, VISOR.grow(-2), 60)


## O vidro escuro. O "reflexo" é onde as duas faixas inclinadas cruzam o alto.
func _vidro(im: Image, r: Rect2i, reflexo: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var alto := y - r.position.y
			var letra := "w" if y % 2 else "x"
			if alto < 2:
				letra = "v"
			elif _na_faixa_inclinada(x - r.position.x + alto - reflexo, 9):
				letra = "x" if y % 2 else "y"
			_px(im, x, y, letra)


## Um reflexo são duas faixas inclinadas: uma larga e, 3 pixels depois, uma fina.
func _na_faixa_inclinada(inclinado: int, larga: int) -> bool:
	return (inclinado >= 0 and inclinado < larga) or (inclinado >= larga + 3 and inclinado < larga + 6)


## As emendas da chapa: um sulco escuro com a beirada de baixo na luz.
func _emendas(im: Image) -> void:
	# Em pé, entre as plaquinhas e as luzes.
	var meio := (CANTO_DA_PLAQUINHA.x + TAMANHO_DA_PLAQUINHA.x + CANTO_DA_LUZ.x) / 2
	_em_pe(im, meio - 1, 33, EMENDA_DE_BAIXO - 1, "3")
	_em_pe(im, meio, 35, EMENDA_DE_BAIXO - 1, "6")
	# Deitada, embaixo da última fileira.
	_deitada(im, 4, CAIXA.x - 5, EMENDA_DE_BAIXO, "3")
	_deitada(im, 4, CAIXA.x - 5, EMENDA_DE_BAIXO + 1, "6")


## O lugar de cada peça das quatro fileiras: um rebaixo escuro, com a luz
## batendo na beirada de baixo.
func _bercos(im: Image) -> void:
	for i in FILEIRAS:
		var desce := Vector2i(0, i * PASSO)
		_berco(im, Rect2i(CANTO_DA_PLAQUINHA + desce, TAMANHO_DA_PLAQUINHA))
		_berco(im, Rect2i(CANTO_DA_LUZ + desce, TAMANHO_DA_LUZ))
		# O sulco por onde o fio passa até a lateral.
		var sulco := Rect2i(CANTO_DA_TRILHA + desce + Vector2i(0, 1), Vector2i(12, 8))
		_ret(im, sulco, "2")
		_deitada(im, sulco.position.x, sulco.end.x - 1, sulco.position.y, "1")
		_deitada(im, sulco.position.x, sulco.end.x - 2, sulco.end.y, "6")


func _berco(im: Image, r: Rect2i) -> void:
	_sem_cantos(im, r, "2", 2)
	_deitada(im, r.position.x + 2, r.end.x - 3, r.end.y - 1, "6")


const PARAFUSO := [
	"..000..",
	".09980.",
	"0998870",
	"0988770",
	"0887760",
	".07760.",
	"..000..",
]
## As quatro posições da fenda, uma para cada parafuso.
const FENDAS := [
	[Vector2i(2, 4), Vector2i(3, 3), Vector2i(4, 2)],
	[Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)],
	[Vector2i(2, 2), Vector2i(3, 3), Vector2i(4, 4)],
	[Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5)],
]


func _parafuso(im: Image, x: int, y: int, giro: int) -> void:
	# A sombra dele na chapa.
	_deitada(im, x + 2, x + 5, y + 7, "3" if y > 40 else "f")
	_px(im, x + 6, y + 6, "3" if y > 40 else "f")
	_carimbo(im, x, y, PARAFUSO)
	for p: Vector2i in FENDAS[giro]:
		_px(im, x + p.x, y + p.y, "1")


## Poucos arranhões e a tinta gasta nas quinas.
func _desgaste(im: Image) -> void:
	# As quinas, onde a tinta saiu e o aço aparece. Na sombra o aço é escuro.
	_carimbo(im, 33, 1, ["99899", ".998.", "..8.."])
	_carimbo(im, 104, 1, ["989", ".8."])
	_carimbo(im, 1, 57, ["9.", "99", "98", "9.", "8."])
	_carimbo(im, 1, 128, ["8.", "98", "8."])
	_carimbo(im, CAIXA.x - 3, 91, [".7", "77", ".7"])
	_carimbo(im, 24, 207, [".77.", "7777"])
	_carimbo(im, 97, 208, ["777"])
	_carimbo(im, 5, 204, ["7..", "77."])
	# Arranhões: um risco claro com a sombra embaixo.
	for risco: Array in [
			[[26, 75], [27, 74], [28, 73], [29, 73], [30, 72], [31, 71]],
			[[30, 76], [31, 75], [32, 74]],
			[[126, 111], [127, 110], [128, 109], [129, 109], [130, 108]],
			[[50, 196], [51, 196], [52, 197], [53, 197], [54, 198]],
			[[117, 8], [118, 9], [119, 10]],
			[[128, 24], [129, 25], [130, 26]]]:
		for p: Array in risco:
			var na_faixa: bool = p[1] < 32
			_px(im, p[0], p[1] + 1, "g" if na_faixa else "3")
			_px(im, p[0], p[1], "j" if na_faixa else "8")


# ─────────────────────────────────────────────────────────────
# AS PEÇAS DAS FILEIRAS
# ─────────────────────────────────────────────────────────────

## A plaquinha de aço encaixada no berço, com um rebite em cada ponta.
func _plaquinha() -> Image:
	var im := _nova(TAMANHO_DA_PLAQUINHA)
	var r := Rect2i(Vector2i.ZERO, TAMANHO_DA_PLAQUINHA).grow(-1)
	_sem_cantos(im, r, "0", 1)
	var chapa := r.grow(-1)
	_ret(im, chapa, "7")
	# O aço polido: duas faixas inclinadas, um tom acima.
	for y in range(chapa.position.y, chapa.end.y):
		for x in range(chapa.position.x, chapa.end.x):
			if _na_faixa_inclinada(x + y - chapa.position.y - 22, 11):
				_px(im, x, y, "z")
	_deitada(im, chapa.position.x, chapa.end.x - 1, chapa.position.y, "9")
	_em_pe(im, chapa.position.x, chapa.position.y, chapa.end.y - 2, "8")
	_em_pe(im, chapa.end.x - 1, chapa.position.y + 1, chapa.end.y - 1, "5")
	_deitada(im, chapa.position.x + 1, chapa.end.x - 1, chapa.end.y - 2, "6")
	_deitada(im, chapa.position.x, chapa.end.x - 1, chapa.end.y - 1, "4")
	# Um rebite em cada ponta.
	for x: int in [chapa.position.x + 2, chapa.end.x - 5]:
		_carimbo(im, x, chapa.position.y + 11, ["A95", "974", "544"])
	return im


## A moldura de metal das luzes e, dentro dela, o vidro (18 x 18).
func _moldura_da_luz(im: Image, x0: int = 0) -> void:
	var r := Rect2i(Vector2i(x0, 0), TAMANHO_DA_LUZ).grow(-1)
	_sem_cantos(im, r, "0", 2)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var fundo := _beirada(r, x, y, 2)
			if fundo < 1 or fundo > 3:
				continue
			var c := y - r.position.y
			var b := r.end.y - 1 - y
			var e := x - r.position.x
			var d := r.end.x - 1 - x
			var letra := "8"
			if mini(c, e) < mini(b, d):
				letra = ["A", "9", "8"][fundo - 1] if c <= e else ["9", "8", "7"][fundo - 1]
			else:
				letra = ["3", "4", "5"][fundo - 1] if b <= d else ["4", "5", "6"][fundo - 1]
			_px(im, x, y, letra)
	_sem_cantos(im, r.grow(-4), "0", 1)



func _luz_apagada() -> Image:
	var im := _nova(TAMANHO_DA_LUZ)
	_moldura_da_luz(im)
	_vidro_vermelho(im, 0)
	return im


## O vidro apagado: a moldura faz sombra em cima e à esquerda, a luz da sala
## bate no canto e volta fraca embaixo.
func _vidro_vermelho(im: Image, x0: int) -> void:
	var v := Rect2i(x0 + 6, 6, 18, 18)
	for y in range(v.position.y, v.end.y):
		for x in range(v.position.x, v.end.x):
			var e := x - v.position.x
			var c := y - v.position.y
			var letra := "s"
			if c == 0 or e == 0:
				letra = "p"
			elif c == 1 or e == 1:
				letra = "q"
			elif c == 2 or e == 2:
				letra = "r"
			elif c == 17 or e == 17:
				letra = "r"
			elif c == 16 and e > 5 or e == 16 and c > 5:
				letra = "t"
			_px(im, x, y, letra)
	_reflexo(im, v, "t")
	_carimbo(im, v.position.x + 3, v.position.y + 3, ["uUu", "Uu.", "u.."])


## O reflexo do vidro das luzes: uma faixa inclinada, um tom acima dele.
func _reflexo(im: Image, v: Rect2i, letra: String) -> void:
	for i in 13:
		for grossura in 3:
			var x := 3 + i + grossura
			var y := 15 - i
			if x <= 15 and y >= 3:
				_px(im, v.position.x + x, v.position.y + y, letra)


## O mesmo vidro, verde: não leva símbolo nenhum, nem na luz certa nem na errada.
func _luz_acesa() -> Image:
	var im := _nova(TAMANHO_DA_LUZ)
	_moldura_da_luz(im)
	_banho_verde(im, 0)
	var v := Rect2i(6, 6, 18, 18)
	_ret(im, v, "D")
	_ret(im, v.grow(-1), "E")
	_reflexo(im, v, "I")
	_deitada(im, v.position.x + 6, v.position.x + 15, v.position.y + 16, "I")
	_em_pe(im, v.position.x + 16, v.position.y + 6, v.position.y + 15, "I")
	# O brilho, no mesmo canto do vidro apagado.
	_carimbo(im, v.position.x + 1, v.position.y + 1, ["HHHG", "HG..", "H...", "G..."])
	return im


## Acesa, a luz pinta de verde o lado de dentro da moldura.
func _banho_verde(im: Image, x0: int) -> void:
	var r := Rect2i(Vector2i(x0, 0), TAMANHO_DA_LUZ).grow(-1)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var fundo := _beirada(r, x, y, 2)
			if fundo == 3:
				_px(im, x, y, "D")
			elif fundo == 4:
				_px(im, x, y, "C")


## Três quadros: a faísca no meio do vidro vermelho, o verde tomando conta, e o
## estouro claro antes de assentar.
func _luz_acendendo() -> Image:
	var im := _nova(Vector2i(TAMANHO_DA_LUZ.x * 3, TAMANHO_DA_LUZ.y))
	for q in 3:
		var x0 := q * TAMANHO_DA_LUZ.x
		_moldura_da_luz(im, x0)
		var v := Rect2i(x0 + 6, 6, 18, 18)
		match q:
			0:
				_vidro_vermelho(im, x0)
				_sem_cantos(im, v.grow(-5), "C", 2)
				_sem_cantos(im, v.grow(-6), "E", 2)
				_ret(im, v.grow(-8), "H")
			1:
				_ret(im, v, "C")
				_sem_cantos(im, v.grow(-1), "D", 1)
				_sem_cantos(im, v.grow(-3), "E", 3)
				_sem_cantos(im, v.grow(-5), "G", 2)
				_sem_cantos(im, v.grow(-7), "H", 1)
			2:
				_banho_verde(im, x0)
				_ret(im, v, "F")
				_sem_cantos(im, v.grow(-1), "G", 2)
				_sem_cantos(im, v.grow(-2), "H", 3)
	return im


## O clarão em degraus, sem borrar: três faixas chapadas de verde.
func _halo() -> Image:
	var im := _nova(Vector2i(46, 46))
	for y in 46:
		for x in 46:
			# A distância até o quadrado da luz, que tem 28 e fica no meio.
			var para_o_lado := maxf(0.0, absf(x - 22.5) - 13.5)
			var para_cima := maxf(0.0, absf(y - 22.5) - 13.5)
			var longe := Vector2(para_o_lado, para_cima).length()
			var forca := 0.0
			if longe <= 3.3:
				forca = 0.5
			elif longe <= 5.7:
				forca = 0.28
			elif longe <= 8.3:
				# A última faixa é um xadrez: o clarão acaba em pontinhos.
				forca = 0.2 if (x + y) % 2 == 0 else 0.0
			if forca > 0.0:
				im.set_pixel(x, y, Color(COR["E"], forca))
	return im


## O fio: sai da luz, passa pela presilha de metal na lateral e aponta para fora.
func _trilha(acesa: bool) -> Image:
	var im := _nova(Vector2i(23, 10))
	var fora := "l" if not acesa else "B"
	var escuro := "n" if not acesa else "D"
	var cheio := "o" if not acesa else "E"
	var brilho := "o" if not acesa else "G"
	_ret(im, Rect2i(0, 2, 23, 6), fora)
	_ret(im, Rect2i(0, 3, 22, 4), cheio)
	_deitada(im, 0, 21, 6, escuro)
	_deitada(im, 0, 21, 3, brilho)
	# A ponta some no escuro em degraus, como a do cabo no cenário.
	_ret(im, Rect2i(18, 3, 2, 4), "n" if not acesa else "D")
	_ret(im, Rect2i(20, 3, 2, 4), "m" if not acesa else "C")
	_ret(im, Rect2i(22, 2, 1, 6), "l" if not acesa else "B")
	# A presilha.
	_ret(im, Rect2i(8, 0, 6, 10), "0")
	_ret(im, Rect2i(9, 1, 4, 8), "8")
	_em_pe(im, 9, 1, 8, "9")
	_em_pe(im, 10, 1, 8, "A")
	_em_pe(im, 12, 1, 8, "6")
	_deitada(im, 9, 12, 8, "5")
	return im


## A onda verde: a quina da caixa acende e o contorno se afasta dela em três
## degraus, cada vez mais fraco. O último já é um xadrez, que some em pontinhos.
func _pulso() -> Image:
	var folga := FOLGA_DO_PULSO
	var quadro := CAIXA + Vector2i(folga, folga) * 2
	var im := _nova(Vector2i(quadro.x * 3, quadro.y))
	for q in 3:
		var caixa := Rect2i(Vector2i(q * quadro.x + folga, folga), CAIXA)
		var longe: int = [1, 5, 10][q]
		var onda := caixa.grow(longe)
		for y in range(onda.position.y, onda.end.y):
			for x in range(onda.position.x, onda.end.x):
				# A quina: os dois primeiros degraus do chanfro.
				var na_quina := _beirada(caixa, x, y, 4)
				if na_quina == 1 or na_quina == 2:
					im.set_pixel(x, y, Color(COR["F" if na_quina == 1 else "E"], [0.9, 0.55, 0.25][q]))
				var na_onda := _beirada(onda, x, y, 4 + longe / 2)
				if na_onda == 0 and (q < 2 or (x + y) % 2 == 0):
					im.set_pixel(x, y, Color(COR["G" if q == 0 else "E"], [1.0, 0.7, 0.6][q]))
	return im
