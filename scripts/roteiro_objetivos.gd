class_name RoteiroObjetivos
extends RefCounted

# --- O ROTEIRO DOS OBJETIVOS (o que aparece no canto superior esquerdo) ---
#
# Todo objetivo do jogo mora AQUI: o texto e a pergunta que diz se ele já foi
# cumprido. O autoload Objetivos (scripts/objetivos.gd) pergunta a este roteiro
# o que mostrar, e o ObjetivosHUD (scripts/ui/objetivos_hud.gd) desenha. Para
# reescrever um texto, mudar a ordem ou acrescentar um passo, é só mexer na
# lista de _init() — nenhum objeto do cenário precisa saber que objetivo existe.
#
# TRILHAS
#
# O jogo é um metroidvania: nada impede a Cacau de entrar na Torre de Gases
# antes de terminar a Oficina do Carbono. Por isso o roteiro não é uma fila
# única — são TRILHAS, uma por ala, cada uma com a sua fila de etapas:
#
#   prologo    world1 até a revelação do Dr. Chico
#   carbono    Ala de Pirólise + o corredor do pátio + Pátio (fase 1 e 1.2)
#                                                         -> entregar o C
#   nitrogenio o corredor da torre + a rua da fase 2 e os seus prédios
#                                                         -> entregar o N
#   fosforo    o foguete pousado e o simulador de voo    -> entregar o P
#   subsolo    Subsolo em blecaute                       -> entregar o S
#   lancamento Torre de Lançamento                       -> embarque
#              (sem entrada desde 2026-11-18: só aparece com a Cacau lá dentro)
#
# Dentro de uma cena da trilha (a fase 2, digamos), aparece a etapa atual DELA.
# Fora de qualquer trilha (laboratório, world1 depois do prólogo, simulador),
# aparece a etapa atual da primeira trilha ainda não terminada — é o "próximo
# passo" do jogo.
#
# ETAPAS
#
# Cada etapa tem um ou mais objetivos que aparecem JUNTOS (pegar o H₂ e o O₂,
# por exemplo, cada um com a sua caixinha). A etapa acaba quando todos acabam.
# Etapa sem objetivo visível é um PORTÃO: segura a trilha sem mostrar nada (é
# assim que nada aparece antes da primeira conversa com o cientista).
#
# Objetivo com "aparece" só entra na lista quando essa pergunta diz que sim, e
# NÃO segura a etapa: é uma dica que chega na hora certa (a caixa arrastável,
# quando a Cacau encosta nela) ou um objetivo adiantado (o maçarico, quando ela
# já tentou abrir a porta de metal). Objetivo com "pai" é SUBITEM: aparece
# recuado logo abaixo do objetivo pai.
#
# O mesmo id pode estar em mais de uma etapa (o maçarico adiantado e o
# maçarico da vez): na tela é uma linha só, que continua quando a etapa muda.
#
# A etapa atual de uma trilha é a seguinte à ÚLTIMA etapa cumprida — e não a
# primeira que falta. É isso que deixa a fila andar sozinha com os atalhos de
# teste (K, Ç, M) ou abrindo a fase direto no editor: pegar o maçarico prova
# que o bumerangue e os espinhos ficaram para trás, mesmo que nenhum deles
# tenha sido visto sendo cumprido.
#
# AS PERGUNTAS
#
# Nada aqui guarda estado: cada pergunta lê o que o jogo já guarda — Progresso
# (ferramentas e células), Inventario, e o EstadoMundo pelo CAMINHO do nó
# ("/root/Fase1Oficina/Patio/PortaMetal"). Renomear ou mover um desses nós na
# cena quebra a pergunta dele: o teste tools/teste_objetivos.tscn confere todos
# os caminhos usados aqui.

const WORLD1 := "res://scenes/world1.tscn"
const LAB := "res://scenes/laboratório_(world_2).tscn"
const FASE1 := "res://scenes/fases/fase1_oficina.tscn"
const FASE1_2 := "res://scenes/fases/fase1_2_exterior.tscn"
## O corredor entre o elevador da oficina e o pátio: é o caminho do carbono.
const CORREDOR_PATIO := "res://scenes/fases/corredor_patio.tscn"
## O corredor entre o laboratório e a fase 2: já é o caminho do nitrogênio.
const CORREDOR_TORRE := "res://scenes/fases/corredor_torre.tscn"
const FASE2 := "res://scenes/fases/fase2_torre.tscn"
const FASE3 := "res://scenes/fases/fase3_subsolo.tscn"
const FASE_FINAL := "res://scenes/fases/fase_final.tscn"
const FINAL_ORBITA := "res://scenes/fases/final_orbita.tscn"

# Nós do cenário que o roteiro consulta no EstadoMundo.
const CIENTISTA_WORLD1 := "/root/World/Cientista"
const ITEM_H2 := "/root/World/ItemColetavel"
const ITEM_O2 := "/root/World/ItemColetavel2"
## A caixa arrastável do telhado: é ela que leva a Cacau ao alto do mirante.
const CAIXA_WORLD1 := "/root/World/Caixa"
## Os espinhos de laser da escola do arremesso, alimentados pela AlvoFixo1.
const ESPINHOS_TREINO := "/root/Fase1Oficina/Treino/EspinhosCaixa"
const PORTA_METAL := "/root/Fase1Oficina/Patio/PortaMetal"
const PORTA_METAL_ELEVADOR := "/root/Fase1Oficina/Patio/PortaMetal2"
## A porta de metal da ponta direita do laboratório, a caminho da Torre de Gases.
const PORTA_METAL_TORRE := "/root/Laboratório (world2)/PortaMetalTorre"
## A fornalha do pátio (RetortaCarbonizacao): a carga dela e o carvão pronto.
const RETORTA_PATIO := "/root/Fase1_2Exterior/Patio/Retorta"
const MESA_PURIFICADOR := "/root/FaseFinal/Plataforma/MesaPurificador"

## Todos os caminhos acima, para o teste conferir se ainda existem nas cenas.
const CAMINHOS_POR_CENA := {
	WORLD1: [CIENTISTA_WORLD1, ITEM_H2, ITEM_O2, CAIXA_WORLD1],
	LAB: [PORTA_METAL_TORRE],
	FASE1: [ESPINHOS_TREINO, PORTA_METAL, PORTA_METAL_ELEVADOR],
	FASE1_2: [RETORTA_PATIO],
	FASE_FINAL: [MESA_PURIFICADOR],
}

const TEXTO_MACARICO := "Pegue o maçarico no domo de vidro"

## As trilhas, na ordem do jogo. Cada uma:
##   id, titulo (cabeçalho do HUD), cor (losango do cabeçalho),
##   cenas (onde ela é a trilha "da casa") e etapas.
## Cada etapa: {"objetivos": [...], "portao": Callable (só nas etapas sem
## objetivo)}. Cada objetivo: {"id", "texto", "feito": Callable,
## "contagem": Callable opcional que devolve Vector2i(atual, total),
## "aparece": Callable opcional (ver o topo), "pai": id do objetivo pai ou ""}.
var trilhas: Array[Dictionary] = []

## Quem responde "a Cacau já entrou nesta cena?" (o autoload Objetivos).
var _visitou: Callable


func _init(visitou: Callable) -> void:
	_visitou = visitou
	trilhas = [
		_trilha("prologo", "COMBUSTÃO DO HIDROGÊNIO", Color(1.0, 0.36, 0.38), [WORLD1], [
			# Nada aparece antes do cientista dar a missão.
			_portao(_missao_aceita),
			[
				_obj("h2", "Pegue o cilindro de H₂ no telhado do laboratório", _pegou_h2),
				_obj("o2", "Pegue o cilindro de O₂ no alto do mirante", _pegou_o2),
				# A dica chega quando ela encosta na caixa — ou quando já pegou
				# o H₂ lá em cima, ao lado dela.
				_sub("o2", _obj("caixa", "Use a caixa arrastável", _pegou_o2,
					Callable(), _dica_da_caixa)),
			],
			[_obj("computador", "Coloque os cilindros no computador", _laser_aberto)],
			[_obj("entrar_lab", "Entre no laboratório", _chegou_ao_lab)],
			# A revelação acontece logo na entrada: o próximo objetivo só
			# aparece depois que o Dr. Chico explica o painel CHONPS.
			_portao(_revelou_dr_chico),
		]),

		_trilha("carbono", "CARBONO", AmostraChonps.CORES["C"], [FASE1, CORREDOR_PATIO, FASE1_2], [
			[_obj("entrar_oficina", "Entre na Ala de Pirólise", _visitou.bind(FASE1))],
			[
				_obj("bumerangue", "Pegue o bumerangue no domo de vidro", _tem.bind("bumerangue")),
				_macarico_adiantado(),
			],
			[
				_obj("espinhos", "Desative os espinhos de laser acertando a caixa de energia que os alimenta",
					_feito.bind(ESPINHOS_TREINO)),
				_macarico_adiantado(),
			],
			[_obj("macarico", TEXTO_MACARICO, _tem.bind("macarico"))],
			[_obj("porta_metal", "Derreta a porta de metal com o maçarico", _feito.bind(PORTA_METAL))],
			[_obj("porta_elevador", "Volte ao início da oficina e derreta a porta de metal",
				_feito.bind(PORTA_METAL_ELEVADOR))],
			[_obj("patio", "Suba até a área de pirólise", _visitou.bind(FASE1_2))],
			[
				_obj("carvao", "Faça carvão a partir das madeiras", _pegou.bind("C")),
				# O primeiro passo vem escrito; o resto (pôr a lenha, apanhar a
				# porta, tampar o forno, retirar o carvão) é o "!" que aponta
				# (ver _atualizar_exclamacao em retorta.gd).
				_sub("carvao", _obj("lenha", "Acerte a árvore com o bumerangue e recolha a lenha",
					_tem_a_lenha, _contar_lenha)),
				# Só quando o carvão já está esperando no forno.
				_sub("carvao", _obj("retirar_carvao", "Retire o carvão da fornalha", _pegou.bind("C"),
					Callable(), _carvao_pronto)),
			],
			[_obj("entregar_c", "Leve o carvão ao baú do painel CHONPS, no laboratório",
				_entregou.bind("C"))],
		]),

		# A fase do nitrogênio: a rua com os três prédios (compressor, torre e
		# destilação) e o caminho do ar até o N₂ (quase puro). Quem guarda o que já
		# foi feito entre as salas é a MissaoNitrogenio (scripts/fases/
		# missao_nitrogenio.gd): as perguntas daqui só leem o estado dela.
		_trilha("nitrogenio", "NITROGÊNIO", AmostraChonps.CORES["N"], [CORREDOR_TORRE, FASE2,
				MissaoNitrogenio.CENA_COMPRESSOR, MissaoNitrogenio.CENA_DESTILACAO,
				MissaoNitrogenio.CENA_TORRE, MissaoNitrogenio.CENA_TELHADO], [
			[_obj("porta_torre", "Derreta a porta de metal da Torre de Gases", _passou_da_porta_da_torre)],
			[_obj("entrar_torre", "Chegue à rua da Torre de Gases", _visitou.bind(FASE2))],
			[_obj("mochila", "Pegue a mochila de N₂ na sala de destilação", _tem.bind("mochila"))],
			[_obj("cilindro", "Suba a torre até o telhado e pegue o cilindro de amostra", _pegou_o_cilindro)],
			[_obj("comprimir", "No compressor, encha o cilindro com ar líquido", _comprimiu)],
			[_obj("levar_amostra", "Leve a amostra à coluna de destilação antes que ela esquente",
				_amostra_chegou_a_coluna)],
			[_obj("destilar", "Separe o nitrogênio do ar na coluna de destilação", _destilou)],
			[_obj("pegar_n", "Pegue o cilindro de nitrogênio (N)", _pegou.bind("N"))],
			[_obj("entregar_n", "Leve o nitrogênio ao baú do painel CHONPS, no laboratório",
				_entregou.bind("N"))],
		]),

		# O fósforo sai da fase da nave: o simulador de voo do foguete pousado
		# (scripts/simulador/). A carga principal de lá é um H₃PO₄ gigante, e
		# o fosfato que sobra dela vira a amostra, que entra na mochila quando
		# a Cacau sai do foguete (entrada_simulador.gd).
		# A trilha não tem cena "da casa": a sala do foguete abre desde o começo,
		# e quem entra nela antes da hora continua vendo o próximo passo do jogo
		# (o carbono, o nitrogênio). Depois do nitrogênio, a vez é desta.
		_trilha("fosforo", "FÓSFORO", AmostraChonps.CORES["P"], [], [
			[_obj("simulador", "Entre no foguete e ligue o simulador de voo", _ligou_o_simulador)],
			[_obj("pegar_p", "Faça %d pontos no simulador e pegue a amostra de fósforo (P)" \
				% SimuladorEstado.PONTUACAO_ALVO, _pegou.bind("P"))],
			[_obj("entregar_p", "Leve o fósforo ao baú do painel CHONPS, no laboratório",
				_entregou.bind("P"))],
		]),

		_trilha("subsolo", "ENXOFRE", AmostraChonps.CORES["S"], [FASE3], [
			[_obj("entrar_subsolo", "Entre no subsolo pelo fosso de ventilação", _visitou.bind(FASE3))],
			[_obj("botas", "Ala leste: vulcanize as botas na masseira", _tem.bind("botas"))],
			[_obj("pegar_s", "Atravesse o corredor eletrificado e pegue a amostra de enxofre (S)",
				_pegou.bind("S"))],
			[_obj("entregar_s", "Leve o enxofre ao baú do painel CHONPS, no laboratório",
				_entregou.bind("S"))],
		]),

		# A Torre de Lançamento ficou sem entrada: a porta verde do laboratório
		# saiu em 2026-11-18. A trilha espera quieta (um portão, sem "Entre na
		# Torre de Lançamento") até a Cacau estar lá dentro — hoje, só pelo modo
		# dev. Quando a torre ganhar uma entrada de novo, volte o objetivo
		# "entrar_lancamento" no lugar do portão (e o ALVO dele no
		# GuiaDeCaminho, e o ONDE_FICA no PlantaDoMapa).
		_trilha("lancamento", "TORRE DE LANÇAMENTO", Color(0.95, 0.55, 0.65), [FASE_FINAL, FINAL_ORBITA], [
			_portao(_visitou.bind(FASE_FINAL)),
			[_obj("purificador", "Suba a torre e monte o purificador de CO₂", _feito.bind(MESA_PURIFICADOR))],
			[_obj("embarque", "Embarque na cápsula", _visitou.bind(FINAL_ORBITA))],
		]),
	]


# ─────────────────────────────────────────────
#  Montagem
# ─────────────────────────────────────────────

func _trilha(id: String, titulo: String, cor: Color, cenas: Array, etapas: Array) -> Dictionary:
	var lista: Array[Dictionary] = []
	for etapa in etapas:
		lista.append(etapa if etapa is Dictionary else {"objetivos": etapa})
	return {"id": id, "titulo": titulo, "cor": cor, "cenas": cenas, "etapas": lista}


func _portao(condicao: Callable) -> Dictionary:
	return {"objetivos": [], "portao": condicao}


func _obj(id: String, texto: String, feito: Callable, contagem: Callable = Callable(),
		aparece: Callable = Callable()) -> Dictionary:
	return {"id": id, "texto": texto, "feito": feito, "contagem": contagem,
		"aparece": aparece, "pai": ""}


## O objetivo vira subitem de "pai" (recuado, logo abaixo dele).
func _sub(pai: String, objetivo: Dictionary) -> Dictionary:
	objetivo["pai"] = pai
	return objetivo


## "Pegue o maçarico" antes da hora: a Cacau apertou E numa das portas de
## metal sem ter com o que derretê-la. A mesma linha continua quando a etapa
## do maçarico chega de verdade.
func _macarico_adiantado() -> Dictionary:
	return _obj("macarico", TEXTO_MACARICO, _tem.bind("macarico"), Callable(), _tentou_porta_de_metal)


# ─────────────────────────────────────────────
#  Perguntas — prólogo
# ─────────────────────────────────────────────

## O cientista deu a missão (o sinal "missao_aceita" da primeira conversa).
## Dizer "Não." encerra a conversa sem missão, e aí nada aparece ainda.
func _missao_aceita() -> bool:
	return EstadoMundo.ja_feito_caminho(CIENTISTA_WORLD1, "plataforma") or _laser_aberto()


func _pegou_h2() -> bool:
	return Inventario.tem_item("Cilindro_de_Hidrogenio") or EstadoMundo.ja_feito_caminho(ITEM_H2)


func _pegou_o2() -> bool:
	return Inventario.tem_item("Cilindro_Oxigenio") or EstadoMundo.ja_feito_caminho(ITEM_O2)


func _dica_da_caixa() -> bool:
	return EstadoMundo.ja_feito_caminho(CAIXA_WORLD1, Caixa.MARCA_EMPURRADA) or _pegou_h2()


func _laser_aberto() -> bool:
	return EstadoMundo.passagem_laser_aberta


func _chegou_ao_lab() -> bool:
	return _visitou.call(LAB) or EstadoMundo.revelou_dr_chico


func _revelou_dr_chico() -> bool:
	return EstadoMundo.revelou_dr_chico


# ─────────────────────────────────────────────
#  Perguntas — gerais
# ─────────────────────────────────────────────

func _tem(habilidade: String) -> bool:
	return Progresso.tem_habilidade(habilidade)


func _feito(caminho: String) -> bool:
	return EstadoMundo.ja_feito_caminho(caminho)


## A amostra já saiu da ala (na mão ou já no painel).
func _pegou(letra: String) -> bool:
	return Progresso.conquistou_celula(letra)


## A letra já acendeu no painel.
func _entregou(letra: String) -> bool:
	return Progresso.tem_celula(letra)


# ─────────────────────────────────────────────
#  Perguntas — Ala de Pirólise
# ─────────────────────────────────────────────

## A porta de metal no fim do laboratório: derretida, ou a Cacau já esteve do
## outro lado dela (um jogo salvo de antes de a porta existir, ou o modo dev) —
## senão o objetivo dela apareceria no próprio corredor, apontando para trás.
func _passou_da_porta_da_torre() -> bool:
	return EstadoMundo.ja_feito_caminho(PORTA_METAL_TORRE) or _visitou.call(CORREDOR_TORRE)


func _tentou_porta_de_metal() -> bool:
	return EstadoMundo.ja_feito_caminho(PORTA_METAL, PortaMetalMacarico.MARCA_TENTOU) \
		or EstadoMundo.ja_feito_caminho(PORTA_METAL_ELEVADOR, PortaMetalMacarico.MARCA_TENTOU) \
		or EstadoMundo.ja_feito_caminho(PORTA_METAL_TORRE, PortaMetalMacarico.MARCA_TENTOU)


## Quantas toras a fornalha do pátio leva (o madeiras_necessarias dela).
const TORAS_DA_FORNALHA := 3

## A lenha que ela já juntou: as toras na mochila mais as que já estão no
## forno. Passada a queima (o forno à espera da porta, o carvão pronto ou já
## retirado), a conta está cheia — a lenha virou carvão. Se a carga virar
## cinza, as toras voltam para a árvore e a conta cai: o subitem volta.
func _contar_lenha() -> Vector2i:
	if _lenha_ja_queimou():
		return Vector2i(TORAS_DA_FORNALHA, TORAS_DA_FORNALHA)
	var juntas := Madeira.quantidade_no_inventario() \
		+ int(EstadoMundo.ler_caminho(RETORTA_PATIO, "madeiras_no_forno", 0))
	return Vector2i(mini(juntas, TORAS_DA_FORNALHA), TORAS_DA_FORNALHA)


func _tem_a_lenha() -> bool:
	return _contar_lenha().x >= TORAS_DA_FORNALHA


func _lenha_ja_queimou() -> bool:
	return _carvao_pronto() or _pegou("C") or EstadoMundo.ja_feito_caminho(RETORTA_PATIO) \
		or bool(EstadoMundo.ler_caminho(RETORTA_PATIO, "esperando_porta", false))


## O carvão saiu do fogo e espera no forno (some quando ela o retira).
func _carvao_pronto() -> bool:
	return bool(EstadoMundo.ler_caminho(RETORTA_PATIO, "carbono_pronto", false))


# ─────────────────────────────────────────────
#  Perguntas — Torre de Gases (nitrogênio)
# ─────────────────────────────────────────────

## O cilindro saiu do telhado: na mochila, preso no compressor, cheio de
## amostra, na coluna — ou o nitrogênio até já foi colhido.
func _pegou_o_cilindro() -> bool:
	return MissaoNitrogenio.tem_cilindro_vazio() or MissaoNitrogenio.cilindro_acoplado \
		or MissaoNitrogenio.compressor_concluido()


func _comprimiu() -> bool:
	return MissaoNitrogenio.compressor_concluido()


func _amostra_chegou_a_coluna() -> bool:
	return MissaoNitrogenio.amostra_na_coluna or _destilou()


func _destilou() -> bool:
	return MissaoNitrogenio.nitrogenio_destilado or Progresso.conquistou_celula("N")


# ─────────────────────────────────────────────
#  Perguntas — o simulador (fósforo)
# ─────────────────────────────────────────────

## Ela já entrou no foguete e ligou o simulador (ou já tem o fósforo, de um
## atalho de teste ou do modo dev).
func _ligou_o_simulador() -> bool:
	return SimuladorEstado.ja_jogou or _pegou("P")
