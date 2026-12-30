class_name PaginasCaderno
extends RefCounted

# --- O QUE ESTÁ ESCRITO NO CADERNO DA CACAU ---
#
# Só o conteúdo. Quem desenha e vira as folhas é o CadernoLivro
# (scripts/ui/caderno_livro.gd); quem abre e fecha é o autoload Caderno
# (scripts/caderno.gd); quem põe cada coisa no lugar é a FaceCaderno
# (scripts/ui/face_caderno.gd).
#
# O caderno abre em PÁGINA DUPLA: cada página é uma abertura do caderno, com
# uma face à esquerda e outra à direita, e cada virada de folha troca as duas.
#
# UMA FACE é um dicionário com "tipo" (e um "titulo" opcional no alto); vazio
# = folha em branco. Os tipos:
#
#   "rosto"         a folha de rosto: "linhas" do título e o "nome" da dona
#                   escrito na linha, depois do "rotulo_nome"
#   "epigrafe"      uma citação ("texto", já com as aspas) e, embaixo e
#                   alinhadas à direita, as linhas da "autoria"
#   "desenho"       um desenho com um traço de cada parte até o nome dela,
#                   feito mapa mental:
#                   "arte"         o desenho
#                   "escala"       quanto ele é ampliado (sem dizer, 2×)
#                   "tinta"        onde o desenho tem tinta (px da arte; sem
#                                  dizer, a arte toda): os traços passam dela
#                   "nome"         texto escrito dentro do desenho (o nome do
#                                  elemento na caixa — em texto, para traduzir)
#                   "vao_do_nome"  onde esse nome vai (px da arte)
#                   "marcas"       [{"de", "rumo", "texto"}]: "de" é a beira da
#                                  parte (px da arte) de onde o traço sai, e
#                                  "rumo" para onde ele vai (cima, baixo,
#                                  esquerda, direita). Subindo ou descendo,
#                                  "lado" (esquerda, direita) põe o texto ao
#                                  lado da ponta, em vez de na ponta. "ate"
#                                  (px da arte) para o traço antes, para o
#                                  texto caber num vão do desenho
#                   "desenho_no_meio"  o desenho vai no meio da face, com os
#                                  nomes em volta (sem isto, o que vai no meio
#                                  é o conjunto: o desenho e os nomes dele)
#   "propriedades"  "itens": [{"formula", "texto"}] — a fórmula e uma
#                   explicação curta embaixo. Com "icones" (uma arte) na face,
#                   cada item pode ter um "icone": o pedaço dela (px da arte)
#                   que vai antes da fórmula; e, com "pedacos" ({nome: o
#                   pedaço}), o texto pode ter {nome} no meio, que vira o
#                   ícone. O que vai *entre asteriscos* fica na cor da
#                   fórmula. Com "formulas_no_meio", cada fórmula vai
#                   centrada na face, e com "formula_embaixo", embaixo do
#                   texto dela
#   "blocos"        "blocos": textos, fórmulas e desenhos, um embaixo do outro,
#                   cada um centrado na face — {"texto"} (com *destaque* e
#                   {nome}; "cor": "fraca", "alinhar"), {"formula"},
#                   {"desenho": nome, ...} e {"espaco": px}. Os desenhos são
#                   feitos na própria face, com as tintas do caderno (o átomo,
#                   as moléculas, o êmbolo, o termômetro...): a lista e o que
#                   cada um pede estão na FaceCaderno (_desenho())
#   "passos"        "passos": uma lista numerada, o número grande à esquerda e
#                   o texto quebrado ao lado dele
#
# ÍNDICES: escreva H₂O com o ₂ de verdade (os algarismos de índice, ₀ a ₉). A
# fonte não tem esses algarismos; a face escreve cada um menor e mais baixo.
#
# O texto é quebrado e medido na face; o teste_caderno confere que tudo cabe
# no papel.
#
# O CADERNO NÃO VEM INTEIRO. A Cacau começa com ele só até a página 3 (a folha
# de rosto e a epígrafe); as outras páginas são NOTAS que ela ANOTA quando o
# Dr. Chico explica alguma coisa. Quem anota é a conversa dele: a timeline
# chama do Caderno.anotar("nome da nota") no fim da explicação e também no
# caminho de quem escolhe pular ("Já sei..."). Cada nota das NOTAS devolve as
# páginas duplas dela ao caderno, no lugar delas: o número de cada face não
# muda, então, com uma nota faltando no meio, a numeração pula. Página que
# nenhuma nota traz já vem no caderno.
#
#   "atomo"          O Átomo (4 a 9): o puzzle do hidrogênio, no world1
#   "eletrosfera"    Eletrosfera (10 e 11): o puzzle do oxigênio, no world1
#   "balanceamento"  Balanceamento (12 a 17): o puzzle do foguete, no world1
#   "gases"          Os Gases (18 e 19): o compressor da fase do nitrogênio
#   "destilacao"     Destilação (20 a 23): a coluna de destilação (a
#                    explicação dela e a abertura do puzzle da amostra)
#
# Uma nota também pode ser uma folha solta no mapa, para pegar com o E
# (scenes/fases/componentes/nota_caderno.tscn, com o nome dela) — hoje
# nenhuma está.
#
# PARA UMA NOTA NOVA: escreva as páginas duplas nas PAGINAS, dê um nome a ela
# nas NOTAS e ponha o do Caderno.anotar("nome") na conversa que a ensina.

const ARTE_HIDROGENIO := preload("res://assets/caderno de anotaçõess/Hidrogênio tabela periódica.png")
const ARTE_LITIO := preload("res://assets/caderno de anotaçõess/litio atomo3.png")
## Elétron, próton e nêutron lado a lado, do mesmo tamanho que no átomo.
const ARTE_PARTICULAS := preload("res://assets/caderno de anotaçõess/eletron, proton e neutron.png")
## Cada partícula na ARTE_PARTICULAS (px da arte), para o {nome} no texto.
const PARTICULAS := {
	"elétron": Rect2(2, 3, 12, 12),
	"próton": Rect2(15, 0, 16, 16),
	"nêutron": Rect2(32, 0, 16, 16),
}

const PAGINAS := [
	# A esquerda é o verso da capa, em branco; virando a folha de rosto, a
	# epígrafe está atrás dela.
	[
		{},
		{
			"tipo": "rosto",
			"linhas": ["Caderno de", "Anotações"],
			"rotulo_nome": "nome",
			"nome": "Cacau",
		},
	],
	[
		# A direita fica em branco: o átomo ocupa as duas faces da folha
		# seguinte.
		{
			"tipo": "epigrafe",
			"texto": "“Equipado com seus cinco sentidos, o ser humano explora o universo ao seu redor e chama essa aventura de ciência.”",
			"autoria": ["Edwin Hubble"],
		},
		{},
	],
	[
		# O átomo não cabe do lado dos nomes: eles vão numa fileira em cima e
		# noutra embaixo. Em 2× não sobra lugar para o título; em 1,5× o traço
		# de 2 px da arte vira 3 px certinhos.
		{
			"tipo": "desenho",
			"titulo": "O Átomo",
			"arte": ARTE_LITIO,
			"escala": 1.5,
			# Os anéis vão de (47, 18) a (221, 193); o resto é transparente.
			"tinta": Rect2(47, 18, 175, 176),
			"marcas": [
				# Em cima: o elétron de cima.
				{"de": Vector2(187, 76), "rumo": "cima", "texto": "elétron (e)"},
				# O núcleo, no vão entre ele e o anel de dentro: o traço sai do
				# próton de cima, entre os dois nêutrons.
				{"de": Vector2(135, 96), "rumo": "cima", "ate": 82, "texto": "núcleo"},
				# Embaixo, cada nome ao lado da ponta do traço: o próton da
				# esquerda e o nêutron de baixo.
				{"de": Vector2(120, 120), "rumo": "baixo", "lado": "esquerda", "texto": "próton (p)"},
				{"de": Vector2(135, 129), "rumo": "baixo", "lado": "direita", "texto": "nêutron (n)"},
			],
		},
		{
			"tipo": "propriedades",
			"icones": ARTE_PARTICULAS,
			"itens": [
				{"icone": Rect2(15, 0, 16, 16), "formula": "próton (p)",
					"texto": "Carga positiva. Fica no núcleo."},
				{"icone": Rect2(32, 0, 16, 16), "formula": "nêutron (n)",
					"texto": "Sem carga. Fica no núcleo, junto dos prótons."},
				{"icone": Rect2(2, 3, 12, 12), "formula": "elétron (e)",
					"texto": "Carga negativa. Gira na eletrosfera e é bem mais leve que o próton."},
			],
		},
	],
	[
		# Continua a nota do átomo: sem título, com a caixa do elemento bem no
		# meio da face.
		{
			"tipo": "desenho",
			"desenho_no_meio": true,
			"arte": ARTE_HIDROGENIO,
			"nome": "Hidrogênio",
			# Entre o pé do H e o topo do 1,008, por dentro da borda.
			"vao_do_nome": Rect2(5, 49, 66, 25),
			"marcas": [
				{"de": Vector2(15, 10), "rumo": "cima", "texto": "número atômico (Z)"},
				{"de": Vector2(38, 83), "rumo": "baixo", "texto": "número de massa (A)"},
			],
		},
		{
			"tipo": "propriedades",
			"formulas_no_meio": true,
			"formula_embaixo": true,
			"icones": ARTE_PARTICULAS,
			"pedacos": PARTICULAS,
			"itens": [
				{"formula": "Z = p", "texto": "*Número atômico (Z)* é a quantidade de *prótons* {próton} existentes no núcleo do átomo."},
				{"formula": "A = Z + n", "texto": "*Número de massa (A)* é a soma da quantidade de *prótons* {próton} e *nêutrons* {nêutron}."},
				{"formula": "p = e", "texto": "Um átomo neutro terá a mesma quantidade de *elétrons* {elétron} e *prótons* {próton}."},
			],
		},
	],
	[
		# O fim da nota do átomo: as contas feitas com a caixa do hidrogênio,
		# do jeito que o Dr. Chico explica no puzzle dele.
		{
			"tipo": "blocos",
			"titulo": "Hidrogênio",
			"icones": ARTE_PARTICULAS,
			"pedacos": PARTICULAS,
			"blocos": [
				{"desenho": "atomo", "protons": 1, "neutrons": 0, "camadas": [1], "raios": [72.0],
					"angulos": [-45.0],
					"marcas": [
						{"parte": "eletron", "rumo": "cima", "texto": "1 elétron"},
						{"parte": "nucleo", "rumo": "baixo", "texto": "1 próton"},
					]},
				{"texto": "e nenhum nêutron", "cor": "fraca"},
			],
		},
		{
			"tipo": "propriedades",
			"icones": ARTE_PARTICULAS,
			"pedacos": PARTICULAS,
			"itens": [
				{"formula": "Z = 1", "texto": "*1 próton* {próton}, como diz a caixa."},
				{"formula": "A = 1,008 ≈ 1", "texto": "A massa, arredondada para o inteiro mais perto."},
				{"formula": "n = A - Z = 0", "texto": "Não sobra nenhum *nêutron* {nêutron}."},
				{"formula": "e = p = 1", "texto": "*1 elétron* {elétron}, porque é neutro."},
			],
		},
	],
	[
		# A eletrosfera (o puzzle do oxigênio): as camadas e quantos elétrons
		# cabem em cada uma.
		{
			"tipo": "blocos",
			"titulo": "Eletrosfera",
			"icones": ARTE_PARTICULAS,
			"pedacos": PARTICULAS,
			"blocos": [
				# O oxigênio. Os elétrons da L começam em 15°, para nenhum ficar
				# no caminho dos traços (em cima, embaixo e à direita).
				{"desenho": "atomo", "protons": 8, "neutrons": 8, "camadas": [2, 6], "raios": [63.0, 108.0],
					"angulos": [45.0, 15.0],
					"marcas": [
						{"parte": "camada0", "rumo": "cima", "texto": "camada K"},
						{"parte": "camada1", "rumo": "direita", "texto": "camada L"},
						{"parte": "nucleo", "rumo": "baixo", "texto": "núcleo"},
					]},
			],
		},
		{
			"tipo": "propriedades",
			"icones": ARTE_PARTICULAS,
			"pedacos": PARTICULAS,
			"itens": [
				{"formula": "K ≤ 2", "texto": "Na *camada K*, a de dentro, só cabem *2 elétrons* {elétron}. Ela enche primeiro."},
				{"formula": "L ≤ 8", "texto": "O que sobra vai para a *camada L*, que tem lugar para *8*."},
				{"formula": "8 = 2 + 6", "texto": "O oxigênio tem Z = 8, então são *8 elétrons* {elétron}, 2 na K e 6 na L."},
			],
		},
	],
	[
		# O balanceamento (o puzzle do foguete): o que é balancear e as duas
		# partes de um termo da equação (a que a pessoa muda e a que não muda).
		{
			"tipo": "blocos",
			"titulo": "Balanceamento",
			"blocos": [
				{"texto": "Numa reação, nenhum átomo some e nenhum aparece do nada. Eles só *trocam de lugar*."},
				{"espaco": 10},
				{"desenho": "equacao", "termos": [["2", "H₂"], "+", ["", "O₂"], "→", ["2", "H₂O"]],
					"lados": ["reagentes", "produtos"]},
				{"espaco": 4},
				{"texto": "Antes e depois há os mesmos átomos, *4 H* e *2 O*. Acertar isso é *balancear*."},
			],
		},
		{
			"tipo": "blocos",
			"blocos": [
				{"desenho": "formula_anotada", "formula": "2 H₂O",
					"marcas": [
						{"parte": "coeficiente", "rumo": "cima", "texto": "coeficiente"},
						{"parte": "indice", "rumo": "baixo", "texto": "índice"},
					]},
				{"desenho": "moleculas", "formula": "H₂O", "quantas": 2},
				{"espaco": 4},
				{"texto": "O *coeficiente* conta as moléculas. É ele que você muda."},
				{"texto": "O *índice* conta os átomos da molécula e *nunca muda*."},
			],
		},
	],
	[
		# O passo a passo do Dr. Chico, cada passo com a tela do computador do
		# jeito que ela fica nele: a queima do hidrogênio, balanceada ali mesmo.
		{
			"tipo": "blocos",
			"titulo": "Passo a Passo",
			"blocos": [
				{"passo": 1, "texto": "Ponha *uma molécula de cada* substância."},
				{"espaco": 8},
				{"desenho": "balanceamento", "coeficientes": [1, 1, 1], "apertadas": [0, 1, 2]},
				{"espaco": 4},
				{"texto": "A seta de cima põe uma molécula, e a de baixo tira.", "cor": "fraca"},
			],
		},
		{
			"tipo": "blocos",
			"blocos": [
				{"passo": 2, "texto": "Conte os átomos de cada elemento nos *dois lados*."},
				{"espaco": 8},
				{"desenho": "balanceamento", "coeficientes": [1, 1, 1], "contagem": true},
				{"espaco": 4},
				{"texto": "O oxigênio não bate, são *2* nos reagentes e *1* nos produtos."},
			],
		},
	],
	[
		{
			"tipo": "blocos",
			"blocos": [
				{"passo": 3, "texto": "Onde um elemento estiver em *menor quantidade*, ponha mais uma molécula que tenha ele."},
				{"espaco": 8},
				{"desenho": "balanceamento", "coeficientes": [1, 1, 2], "apertadas": [2], "contagem": true},
				{"espaco": 4},
				{"texto": "Faltava oxigênio nos produtos, então entra *mais uma H₂O*."},
			],
		},
		{
			"tipo": "blocos",
			"blocos": [
				{"passo": 4, "texto": "Repita até *todos* os elementos ficarem iguais."},
				{"espaco": 8},
				{"desenho": "balanceamento", "coeficientes": [2, 1, 2], "apertadas": [0], "contagem": true},
				{"espaco": 4},
				{"texto": "Faltava hidrogênio nos reagentes, então entra *mais uma H₂*. Tudo igual, *balanceada!*"},
			],
		},
	],
	[
		# Os gases (o compressor da fase do nitrogênio): à esquerda, o êmbolo
		# descendo; à direita, o que o calor e o frio fazem, na ordem em que
		# acontecem no compressor, cada coisa com o cilindro desenhado ao lado.
		{
			"tipo": "blocos",
			"titulo": "Os Gases",
			"blocos": [
				# Embaixo de cada cilindro, as linhas dele.
				{"desenho": "embolos", "legendas": [["volume *maior*", "pressão *menor*"],
					["volume *menor*", "pressão *maior*"]]},
				{"espaco": 6},
				{"texto": "Com menos espaço, as mesmas moléculas batem mais nas paredes."},
			],
		},
		{
			"tipo": "blocos",
			"blocos": [
				{"desenho": "cilindro", "gas": 0.5, "calor": true,
					"ao_lado": "Apertar o gás *esquenta* ele, e as moléculas correm mais."},
				{"desenho": "cilindro", "gas": 0.5, "neve": true,
					"ao_lado": "No *frio*, elas ficam lentas e a pressão *cai*."},
				{"desenho": "cilindro", "gas": 0.5, "neve": true, "liquido": 0.22,
					"ao_lado": "Bem frio e apertado, o ar vira *líquido*."},
			],
		},
	],
	[
		# A destilação: a coluna da fase do nitrogênio, a mesma do jogo, com o
		# número de cada etapa no desenho e, ao lado, o que acontece em cada
		# uma, na ordem da explicação do Dr. Chico (timelines/cientista_destilador.dtl).
		{
			"tipo": "blocos",
			"titulo": "Destilação",
			"blocos": [
				{"desenho": "coluna"},
			],
		},
		{
			"tipo": "passos",
			"passos": [
				"O calor entra pelo *fundo* e faz o ar líquido ferver.",
				"O *vapor* sobe rico em *nitrogênio*, que ferve mais fácil.",
				"Em cada *bandeja*, ele vira líquido e ferve de novo, com mais nitrogênio.",
				"O *resfriador* faz o vapor do topo virar líquido, quase só nitrogênio.",
			],
		},
	],
	[
		# Continua a destilação: os pontos de ebulição dos gases do ar, nos
		# números da própria coluna, e como fazer a coluna separar o
		# nitrogênio no puzzle da amostra (timelines/cientista_destilacao.dtl).
		{
			"tipo": "blocos",
			"blocos": [
				{"desenho": "termometro", "de": -201.0, "ate": -181.0, "nivel": -194.0,
					"marcas": [
						{"t": -183.0, "texto": "oxigênio O₂"},
						{"t": -186.0, "texto": "argônio Ar"},
						{"t": -194.0, "texto": "a mistura", "fraca": true},
						{"t": -196.0, "texto": "nitrogênio N₂"},
						{"t": -200.0, "texto": "ar líquido", "fraca": true},
					]},
			],
		},
		{
			"tipo": "passos",
			"passos": [
				"Esquente o *fundo* até a mistura ferver, a uns -194 °C.",
				"Espere o *nitrogênio* subir até o topo.",
				"Não passe de *-183 °C*, senão o *oxigênio* ferve e sobe junto.",
			],
		},
	],
]

## As notas: o nome de cada uma (é o que a conversa passa para o
## Caderno.anotar(), ou o que a nota_caderno.tscn escolhe no editor), o
## "titulo" que aparece no aviso de nota adicionada e as "paginas" que ela
## devolve ao caderno (a posição de cada uma nas PAGINAS, contando do 0, na
## ordem).
const NOTAS := {
	"atomo": {"titulo": "O Átomo", "paginas": [2, 3, 4]},
	"eletrosfera": {"titulo": "Eletrosfera", "paginas": [5]},
	"balanceamento": {"titulo": "Balanceamento", "paginas": [6, 7, 8]},
	"gases": {"titulo": "Os Gases", "paginas": [9]},
	"destilacao": {"titulo": "Destilação", "paginas": [10, 11]},
}

## O caderno inteiro: as PAGINAS. O teste_caderno põe folhas a mais aqui para
## ter várias para folhear.
static var paginas: Array = PAGINAS

## As notas que a Cacau já achou (nome -> true). Como o EstadoMundo, vale
## enquanto o jogo estiver aberto: não existe sistema de save ainda.
static var _achadas: Dictionary = {}


# ─────────────────────────────────────────────────────────────
# AS NOTAS
# ─────────────────────────────────────────────────────────────

static func tem_nota(nota: String) -> bool:
	return _achadas.has(nota)


## Põe a nota no caderno. Devolve false se ela não existe ou já estava lá.
## Quem acha uma nota no jogo chama o Caderno.guardar_nota(), que faz isto e
## avisa na tela.
static func guardar_nota(nota: String) -> bool:
	if not NOTAS.has(nota) or tem_nota(nota):
		return false
	_achadas[nota] = true
	return true


## O caderno volta a ser o do começo do jogo, só até a página 3.
static func esquecer_notas() -> void:
	_achadas.clear()


static func notas_achadas() -> int:
	return _achadas.size()


static func titulo_da_nota(nota: String) -> String:
	return String(NOTAS.get(nota, {}).get("titulo", ""))


## As páginas duplas que a nota traz (a posição de cada uma em "paginas").
static func paginas_da_nota(nota: String) -> Array:
	return NOTAS.get(nota, {}).get("paginas", [])


## Os números da primeira e da última face que a nota traz (x e y): a esquerda
## da primeira página dupla dela e a direita da última.
static func numeros_da_nota(nota: String) -> Vector2i:
	var dela := paginas_da_nota(nota)
	if dela.is_empty():
		return Vector2i.ZERO
	return Vector2i(int(dela[0]) * 2, int(dela[-1]) * 2 + 1)


## Em que página do caderno a nota começa agora, contando só as que ele tem
## (-1 = ainda não foi achada).
static func lugar_da_nota(nota: String) -> int:
	var dela := paginas_da_nota(nota)
	if not tem_nota(nota) or dela.is_empty():
		return -1
	return no_caderno().find(int(dela[0]))


# ─────────────────────────────────────────────────────────────
# O QUE O CADERNO TEM AGORA
# ─────────────────────────────────────────────────────────────

## As páginas que estão no caderno agora: a posição de cada uma em "paginas",
## na ordem. Ficam de fora as das notas que a Cacau ainda não achou.
static func no_caderno() -> Array[int]:
	var faltando := {}
	for nota in NOTAS:
		if not tem_nota(nota):
			for pagina in paginas_da_nota(nota):
				faltando[int(pagina)] = true
	var lista: Array[int] = []
	for i in paginas.size():
		if not faltando.has(i):
			lista.append(i)
	return lista


## Quantas páginas o caderno tem agora. Daqui para baixo, "pagina" conta só
## essas: 0 é a primeira que ele tem, 1 a seguinte, e assim por diante.
static func quantas() -> int:
	return no_caderno().size()


## O número de uma face (lado 0 = esquerda, 1 = direita), contando as duas de
## cada página do caderno inteiro: a folha de rosto é a 1 e, dali em diante, as
## da esquerda são pares e as da direita, ímpares. O verso da capa é o 0: sem
## número.
static func numero(pagina: int, lado: int) -> int:
	var tem := no_caderno()
	if pagina < 0 or pagina >= tem.size():
		return pagina * 2 + lado
	return tem[pagina] * 2 + lado


## As duas faces da página ([esquerda, direita]); fora do caderno, duas vazias.
static func faces(pagina: int) -> Array:
	var tem := no_caderno()
	if pagina < 0 or pagina >= tem.size():
		return [{}, {}]
	return paginas[tem[pagina]]
