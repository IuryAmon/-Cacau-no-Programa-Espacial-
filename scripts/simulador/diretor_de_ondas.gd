extends Node

# --- O DIRETOR DE ONDAS (o roteiro da fase da nave) ---
#
# A fase é uma rota em SETORES, e quem leva de um setor para o outro é o
# PLACAR (a meta do simulador é 1000 pontos):
#
#   SETOR 1  monoácidos e monobases   HCl e NaOH, um tiro cada        até 120
#   SETOR 2  diácidos e dibases       H₂SO₄ e Ca(OH)₂, dois tiros     até 330
#   SETOR 3  triácidos e tribases     H₃PO₄ e Al(OH)₃, três tiros     até 580
#   SETOR 4  tudo misturado                                           até 800
#   CARGA PRINCIPAL  o H₃PO₄ gigante (chefe_fosforico.gd)             até 1000
#
# Os nomes são os da classificação da escola: um ácido é monoácido, diácido
# ou triácido pelo número de H ionizáveis, e uma base é monobase, dibase ou
# tribase pelo número de OH. É também o número de tiros que cada uma pede.
#
# Dentro de cada setor, as ONDAS vêm numa ordem pensada: a primeira apresenta
# a molécula nova sozinha e devagar, com a etiqueta ("H₂SO₄ pede 2 OH⁻"); as
# seguintes misturam e apertam. Acabou a lista e o placar ainda não chegou à
# marca, ela volta do ponto de repetição ("repete_de"), um pouco mais rápida a
# cada volta. Quem joga bem passa depressa; quem joga com calma vê o setor
# inteiro, até mais de uma vez.
#
# Chegou a marca: nenhuma onda nova começa, quem sobrou na tela vai embora
# depressa, e o setor seguinte é anunciado (e vira o checkpoint).
#
# ONDA = os grupos que entram juntos (cada um com o seu "t", o atraso), mais a
# "pausa" mínima depois do último. A onda seguinte só começa com a tela quase
# limpa (no máximo ESPERA_ATE_VIVAS moléculas) ou depois de ESPERA_MAXIMA.
#
# GRUPO = uma formação ("forma"):
#   fila      n moléculas uma atrás da outra, na mesma altura
#   parede    n moléculas ao mesmo tempo, em alturas espalhadas de y a y2
#   v         um V: a líder na frente, os pares atrás e para os lados
#   mergulho  entram por cima (de_cima) ou por baixo e nivelam na altura y
#   torre     UMA molécula que para na tela e cospe respingos
#   persegue  uma fila que puxa devagar para a altura da nave
# "especies" é uma lista: com mais de uma, a formação alterna (HCl, NaOH,
# HCl...). Alturas (y, y2) vão de 0 (em cima) a 1 (embaixo) da área de jogo.
# "item": a ÚLTIMA molécula do grupo carrega o item (o aro branco girando).

const Molecula := preload("res://scripts/simulador/molecula_simulador.gd")
const Coletaveis := preload("res://scripts/simulador/coletaveis_simulador.gd")
const Arte := preload("res://scripts/simulador/arte_simulador.gd")

const T := Molecula.Trajetoria
const A := Molecula.Arma

## Onde a área de jogo começa e acaba (em cima mora o placar).
const AREA_TOPO := 175.0
const AREA_BASE := 790.0
const X_ENTRADA := 1680.0
const X_MERGULHO := 1460.0

## A onda seguinte espera a tela ter no máximo isto de moléculas...
const ESPERA_ATE_VIVAS := 2
## ...ou este tempo, depois da pausa da onda.
const ESPERA_MAXIMA := 3.5
## Com isto de moléculas na tela, nenhuma onda nova começa.
const LIMITE_DE_VIVAS := 15
## Antes da primeira onda de um setor (o anúncio está na tela).
const ATRASO_DO_SETOR := 2.6
## O fim do setor espera a tela esvaziar no máximo isto; depois apressa quem
## sobrou.
const ESPERA_FECHAR := 2.5
## Cada volta na lista de um setor acelera as moléculas isto (até o teto).
const ACELERA_POR_VOLTA := 0.07
const ACELERA_MAXIMA := 1.3

enum Estado { PARADO, ANUNCIO, ONDAS, FECHANDO, CHEFE }

const GRUPO_PADRAO := {
	"t": 0.0, "forma": "fila", "especies": ["HCl"], "n": 1, "y": 0.5, "y2": -1.0,
	"intervalo": 0.55, "traj": T.RETA, "vel": 220.0, "amp": 70.0, "freq": 2.0,
	"arma": A.NENHUMA, "cadencia": 2.4, "vel_respingo": 240.0, "item": "",
	"etiqueta": "", "de_cima": true, "parada_x": 1180.0, "parada_tempo": 3.4,
}

const SETORES := [
	{
		"titulo": "SETOR 1", "nome": "MONOÁCIDOS E MONOBASES", "dica": "HCl e NaOH, um tiro cada",
		"ate": 120, "repete_de": 2,
		"ondas": [
			{"pausa": 1.4, "grupos": [
				{"especies": ["HCl"], "n": 5, "y": 0.45, "intervalo": 0.6, "vel": 200.0}]},
			{"pausa": 1.4, "grupos": [
				{"especies": ["NaOH"], "n": 5, "y": 0.62, "intervalo": 0.6, "vel": 200.0,
					"item": Coletaveis.CONCENTRACAO}]},
			{"pausa": 1.0, "grupos": [
				{"especies": ["HCl"], "n": 6, "y": 0.22, "traj": T.SENO, "amp": 60.0, "vel": 230.0,
					"intervalo": 0.45},
				{"t": 0.25, "especies": ["NaOH"], "n": 6, "y": 0.78, "traj": T.SENO, "amp": 60.0,
					"vel": 230.0, "intervalo": 0.45}]},
			{"pausa": 1.2, "grupos": [
				{"forma": "v", "especies": ["HCl"], "n": 5, "y": 0.5, "vel": 240.0}]},
			{"pausa": 1.0, "grupos": [
				{"forma": "mergulho", "especies": ["NaOH"], "n": 5, "y": 0.35, "intervalo": 0.4,
					"vel": 260.0},
				{"t": 1.6, "forma": "mergulho", "especies": ["HCl"], "n": 5, "y": 0.68, "de_cima": false,
					"intervalo": 0.4, "vel": 260.0, "item": Coletaveis.BICARBONATO}]},
			{"pausa": 1.0, "grupos": [
				{"especies": ["HCl", "NaOH"], "n": 8, "y": 0.5, "traj": T.SENO, "amp": 110.0,
					"freq": 1.6, "intervalo": 0.5, "vel": 230.0}]},
			{"pausa": 1.2, "grupos": [
				{"forma": "torre", "especies": ["NaOH"], "y": 0.3, "arma": A.MIRADA, "cadencia": 1.8,
					"item": Coletaveis.CONCENTRACAO},
				{"t": 0.8, "especies": ["HCl"], "n": 5, "y": 0.75, "intervalo": 0.55}]},
			{"pausa": 1.0, "grupos": [
				{"forma": "parede", "especies": ["HCl", "NaOH"], "n": 4, "y": 0.1, "y2": 0.9,
					"vel": 190.0},
				{"t": 1.8, "forma": "parede", "especies": ["NaOH", "HCl"], "n": 4, "y": 0.1, "y2": 0.9,
					"vel": 190.0}]},
		],
	},
	{
		"titulo": "SETOR 2", "nome": "DIÁCIDOS E DIBASES", "dica": "H₂SO₄ e Ca(OH)₂, dois tiros cada",
		"ate": 330, "repete_de": 2,
		"ondas": [
			{"pausa": 1.2, "grupos": [
				{"especies": ["H2SO4"], "n": 4, "y": 0.4, "intervalo": 0.95, "vel": 190.0}]},
			{"pausa": 1.2, "grupos": [
				{"especies": ["CaOH2"], "n": 4, "y": 0.65, "traj": T.SENO, "amp": 55.0,
					"intervalo": 0.95, "vel": 190.0, "item": Coletaveis.CONCENTRACAO}]},
			{"pausa": 1.0, "grupos": [
				{"especies": ["HCl"], "n": 6, "y": 0.18, "traj": T.SENO, "amp": 45.0, "vel": 300.0,
					"intervalo": 0.35},
				{"t": 0.5, "especies": ["H2SO4"], "n": 3, "y": 0.7, "vel": 180.0, "intervalo": 1.1}]},
			{"pausa": 1.6, "grupos": [
				{"forma": "torre", "especies": ["CaOH2"], "y": 0.25, "arma": A.LEQUE, "cadencia": 2.4},
				{"t": 1.2, "forma": "torre", "especies": ["H2SO4"], "y": 0.75, "arma": A.MIRADA,
					"cadencia": 1.9, "parada_x": 1300.0, "item": Coletaveis.TAMPAO}]},
			{"pausa": 1.0, "grupos": [
				{"forma": "mergulho", "especies": ["CaOH2"], "n": 4, "y": 0.4, "intervalo": 0.5,
					"vel": 240.0},
				{"t": 0.9, "forma": "mergulho", "especies": ["H2SO4"], "n": 4, "y": 0.64, "de_cima": false,
					"intervalo": 0.5, "vel": 240.0}]},
			{"pausa": 0.9, "grupos": [
				{"forma": "v", "especies": ["NaOH"], "n": 7, "y": 0.5, "vel": 270.0}]},
			{"pausa": 1.0, "grupos": [
				{"especies": ["H2SO4", "CaOH2"], "n": 6, "y": 0.5, "traj": T.SENO, "amp": 130.0,
					"freq": 1.4, "intervalo": 0.8, "vel": 200.0, "item": Coletaveis.BICARBONATO}]},
			{"pausa": 1.2, "grupos": [
				{"forma": "parede", "especies": ["HCl", "NaOH"], "n": 5, "y": 0.1, "y2": 0.9, "vel": 240.0},
				{"t": 1.0, "forma": "persegue", "especies": ["H2SO4"], "n": 3, "y": 0.5, "intervalo": 1.0,
					"vel": 180.0, "item": Coletaveis.CONCENTRACAO}]},
		],
	},
	{
		"titulo": "SETOR 3", "nome": "TRIÁCIDOS E TRIBASES", "dica": "H₃PO₄ e Al(OH)₃, três tiros cada",
		"ate": 580, "repete_de": 2,
		"ondas": [
			{"pausa": 1.2, "grupos": [
				{"especies": ["H3PO4"], "n": 3, "y": 0.45, "intervalo": 1.4, "vel": 170.0}]},
			{"pausa": 1.2, "grupos": [
				{"especies": ["AlOH3"], "n": 3, "y": 0.6, "traj": T.SENO, "amp": 50.0, "intervalo": 1.4,
					"vel": 170.0, "item": Coletaveis.CONCENTRACAO}]},
			{"pausa": 1.4, "grupos": [
				{"forma": "torre", "especies": ["H3PO4"], "y": 0.5, "arma": A.ANEL, "cadencia": 2.6,
					"parada_tempo": 4.2, "vel_respingo": 280.0},
				{"t": 0.6, "especies": ["NaOH"], "n": 6, "y": 0.1, "traj": T.SENO, "amp": 35.0,
					"vel": 260.0, "intervalo": 0.4},
				{"t": 0.6, "especies": ["HCl"], "n": 6, "y": 0.9, "traj": T.SENO, "amp": 35.0,
					"vel": 260.0, "intervalo": 0.4}]},
			{"pausa": 1.0, "grupos": [
				{"forma": "mergulho", "especies": ["AlOH3"], "n": 3, "y": 0.3, "intervalo": 0.8,
					"vel": 220.0, "arma": A.MIRADA, "cadencia": 2.4, "vel_respingo": 280.0},
				{"t": 0.4, "forma": "mergulho", "especies": ["H3PO4"], "n": 3, "y": 0.7, "de_cima": false,
					"intervalo": 0.8, "vel": 220.0, "item": Coletaveis.TAMPAO}]},
			{"pausa": 1.0, "grupos": [
				{"forma": "v", "especies": ["CaOH2"], "n": 5, "y": 0.28, "vel": 220.0,
					"arma": A.MIRADA, "cadencia": 3.2, "vel_respingo": 280.0},
				{"t": 0.6, "especies": ["H2SO4"], "n": 4, "y": 0.78, "intervalo": 0.7, "vel": 220.0}]},
			{"pausa": 1.2, "grupos": [
				{"forma": "persegue", "especies": ["AlOH3"], "n": 3, "intervalo": 1.2, "vel": 170.0,
					"arma": A.MIRADA, "cadencia": 2.6, "vel_respingo": 280.0},
				{"t": 1.2, "forma": "parede", "especies": ["HCl", "NaOH"], "n": 5, "y": 0.1, "y2": 0.9,
					"vel": 230.0, "item": Coletaveis.BICARBONATO}]},
			{"pausa": 1.6, "grupos": [
				{"forma": "torre", "especies": ["H3PO4"], "y": 0.22, "arma": A.LEQUE, "cadencia": 2.2,
					"vel_respingo": 280.0},
				{"t": 0.5, "forma": "torre", "especies": ["AlOH3"], "y": 0.78, "arma": A.LEQUE,
					"cadencia": 2.2, "parada_x": 1320.0, "vel_respingo": 280.0},
				{"t": 1.5, "especies": ["HCl", "NaOH"], "n": 6, "y": 0.5, "vel": 260.0, "intervalo": 0.5,
					"item": Coletaveis.CONCENTRACAO}]},
		],
	},
	{
		"titulo": "SETOR 4", "nome": "TUDO MISTURADO", "dica": "Leia a cor antes de atirar",
		"ate": 800, "repete_de": 0,
		"ondas": [
			{"pausa": 1.0, "grupos": [
				{"forma": "mergulho", "especies": ["HCl", "NaOH"], "n": 10, "y": 0.3, "intervalo": 0.3,
					"vel": 300.0},
				{"t": 0.15, "forma": "mergulho", "especies": ["NaOH", "HCl"], "n": 10, "y": 0.7,
					"de_cima": false, "intervalo": 0.3, "vel": 300.0}]},
			{"pausa": 1.0, "grupos": [
				{"forma": "parede", "especies": ["H2SO4", "CaOH2"], "n": 5, "y": 0.1, "y2": 0.9,
					"vel": 170.0, "arma": A.LEQUE, "cadencia": 3.4, "vel_respingo": 280.0,
					"item": Coletaveis.CONCENTRACAO},
				{"t": 1.5, "especies": ["HCl"], "n": 6, "y": 0.5, "traj": T.SENO, "amp": 200.0,
					"freq": 1.2, "vel": 300.0, "intervalo": 0.35}]},
			{"pausa": 2.0, "grupos": [
				{"forma": "torre", "especies": ["AlOH3"], "y": 0.18, "arma": A.ANEL, "cadencia": 2.4,
					"vel_respingo": 300.0},
				{"t": 0.6, "forma": "torre", "especies": ["H3PO4"], "y": 0.5, "arma": A.LEQUE,
					"cadencia": 2.0, "parada_x": 1320.0, "vel_respingo": 300.0},
				{"t": 1.2, "forma": "torre", "especies": ["CaOH2"], "y": 0.82, "arma": A.MIRADA,
					"cadencia": 1.6, "vel_respingo": 300.0, "item": Coletaveis.TAMPAO}]},
			{"pausa": 1.0, "grupos": [
				{"especies": ["HCl", "NaOH", "H2SO4", "CaOH2"], "n": 10, "y": 0.5, "traj": T.SENO,
					"amp": 150.0, "freq": 1.8, "vel": 280.0, "intervalo": 0.45,
					"arma": A.MIRADA, "cadencia": 3.0, "vel_respingo": 300.0}]},
			{"pausa": 1.2, "grupos": [
				{"forma": "persegue", "especies": ["H3PO4", "AlOH3"], "n": 4, "intervalo": 1.1,
					"vel": 190.0, "arma": A.MIRADA, "cadencia": 2.8, "vel_respingo": 300.0},
				{"t": 0.8, "forma": "v", "especies": ["HCl"], "n": 5, "y": 0.15, "vel": 280.0},
				{"t": 0.8, "forma": "v", "especies": ["NaOH"], "n": 5, "y": 0.85, "vel": 280.0,
					"item": Coletaveis.BICARBONATO}]},
			{"pausa": 1.2, "grupos": [
				{"forma": "parede", "especies": ["CaOH2", "H2SO4"], "n": 4, "y": 0.15, "y2": 0.85,
					"vel": 200.0, "arma": A.MIRADA, "cadencia": 2.8, "vel_respingo": 300.0},
				{"t": 1.5, "forma": "mergulho", "especies": ["AlOH3", "H3PO4"], "n": 4, "y": 0.5,
					"intervalo": 0.7, "vel": 230.0, "item": Coletaveis.REPARO}]},
		],
	},
]

## O setor do chefe é o seguinte ao último da lista.
const SETOR_DO_CHEFE := 4
const CHEFE := {"titulo": "ALERTA", "nome": "CARGA PRINCIPAL", "dica": "H₃PO₄ gigante, arranque os três H"}

## O simulador: quem cria as moléculas e ouve os avisos (ver o fim do
## arquivo).
var mundo: Node = null

var estado: int = Estado.PARADO
var setor: int = 0
var onda: int = 0
var volta: int = 0

var _relogio: float = 0.0
var _eventos: Array = []
var _ultimo_evento: float = 0.0
var _pausa: float = 1.0
var _espera: float = 0.0
## Espécies que já apareceram nesta tentativa (a primeira ganha a etiqueta).
var _apresentadas: Dictionary = {}


## Começa no setor [param indice] (0 = o primeiro; SETOR_DO_CHEFE = direto no
## chefe, o checkpoint dele).
func comecar(indice: int) -> void:
	setor = clampi(indice, 0, SETOR_DO_CHEFE)
	onda = 0
	volta = 0
	_eventos.clear()
	if setor >= SETOR_DO_CHEFE:
		estado = Estado.CHEFE
		if mundo:
			mundo.chefe_chegando()
		return
	estado = Estado.ANUNCIO
	_espera = ATRASO_DO_SETOR
	if mundo:
		mundo.setor_comecou(setor)


func parar() -> void:
	estado = Estado.PARADO
	_eventos.clear()


## A marca de pontos do fim do setor (a do chefe é a meta).
static func marca_do_setor(indice: int) -> int:
	if indice >= SETORES.size():
		return SimuladorEstado.PONTUACAO_ALVO
	return SETORES[indice]["ate"]


## Onde o setor começa no placar.
static func inicio_do_setor(indice: int) -> int:
	return 0 if indice <= 0 else marca_do_setor(indice - 1)


static func dados_do_setor(indice: int) -> Dictionary:
	return CHEFE if indice >= SETORES.size() else SETORES[indice]


func atualizar(dt: float, pontos: int, vivas: int) -> void:
	match estado:
		Estado.ANUNCIO:
			_espera -= dt
			if _espera <= 0.0:
				estado = Estado.ONDAS
				_comecar_onda()
		Estado.ONDAS:
			if pontos >= marca_do_setor(setor):
				estado = Estado.FECHANDO
				_eventos.clear()
				_espera = ESPERA_FECHAR
				return
			_relogio += dt
			_soltar_eventos(vivas)
			if _eventos.is_empty():
				var desde := _relogio - _ultimo_evento
				if desde >= _pausa and (vivas <= ESPERA_ATE_VIVAS or desde >= _pausa + ESPERA_MAXIMA) \
						and vivas < LIMITE_DE_VIVAS:
					_proxima_onda()
		Estado.FECHANDO:
			_espera -= dt
			if vivas > 0 and _espera <= 0.0 and mundo:
				mundo.apressar_moleculas()
			if vivas == 0:
				setor += 1
				onda = 0
				volta = 0
				if setor >= SETOR_DO_CHEFE:
					estado = Estado.CHEFE
					if mundo:
						mundo.chefe_chegando()
				else:
					estado = Estado.ANUNCIO
					_espera = ATRASO_DO_SETOR
					if mundo:
						mundo.setor_comecou(setor)


func _proxima_onda() -> void:
	var lista: Array = SETORES[setor]["ondas"]
	onda += 1
	if onda >= lista.size():
		onda = SETORES[setor]["repete_de"]
		volta += 1
	_comecar_onda()


func _comecar_onda() -> void:
	var dados: Dictionary = SETORES[setor]["ondas"][onda]
	_relogio = 0.0
	_ultimo_evento = 0.0
	_pausa = float(dados.get("pausa", 1.0))
	_eventos = eventos_da_onda(dados, minf(1.0 + volta * ACELERA_POR_VOLTA, ACELERA_MAXIMA))


func _soltar_eventos(vivas: int) -> void:
	while not _eventos.is_empty() and float(_eventos[0]["t"]) <= _relogio:
		# Tela cheia demais: a formação espera (o relógio dela para).
		if vivas >= LIMITE_DE_VIVAS:
			_relogio = float(_eventos[0]["t"])
			return
		var evento: Dictionary = _eventos.pop_front()
		_ultimo_evento = _relogio
		_criar(evento)
		vivas += 1


func _criar(evento: Dictionary) -> void:
	if mundo == null:
		return
	var especie: String = evento["especie"]
	var molecula = mundo.criar_molecula(especie, evento["pos"], evento["extra"])
	if molecula == null:
		return
	if not _apresentadas.has(especie):
		_apresentadas[especie] = true
		molecula.mostrar_etiqueta(etiqueta_de(especie), 4.0)


## "H₂SO₄ pede 2 OH⁻": a etiqueta da primeira molécula de cada espécie.
static func etiqueta_de(especie: String) -> String:
	var dados: Dictionary = Molecula.ESPECIES[especie]
	var estados: Array = dados["estados"]
	var ion := "OH⁻" if dados["natureza"] == Arte.Natureza.ACIDO else "H⁺"
	return "%s pede %d %s" % [estados[0], estados.size() - 1, ion]


# ─────────────────────────────────────────────
#  AS FORMAÇÕES
# ─────────────────────────────────────────────

## Os eventos de criação de uma onda, em ordem de tempo: {"t", "especie",
## "pos", "extra"}. [param ritmo] acelera tudo (as voltas no setor).
static func eventos_da_onda(onda_dados: Dictionary, ritmo: float = 1.0) -> Array:
	var eventos: Array = []
	for grupo_cru: Dictionary in onda_dados["grupos"]:
		var grupo := GRUPO_PADRAO.duplicate()
		grupo.merge(grupo_cru, true)
		var do_grupo := _eventos_do_grupo(grupo, ritmo)
		if not String(grupo["item"]).is_empty() and not do_grupo.is_empty():
			do_grupo[do_grupo.size() - 1]["extra"]["item"] = grupo["item"]
		eventos.append_array(do_grupo)
	eventos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["t"] < b["t"])
	return eventos


static func _eventos_do_grupo(g: Dictionary, ritmo: float) -> Array:
	var lista: Array = []
	var especies: Array = g["especies"]
	var n: int = maxi(1, int(g["n"]))
	var t0: float = float(g["t"])
	var intervalo: float = float(g["intervalo"]) / ritmo
	var y := _altura(float(g["y"]))
	var base := {
		"trajetoria": g["traj"], "velocidade": float(g["vel"]) * ritmo,
		"amplitude": g["amp"], "frequencia": g["freq"], "arma": g["arma"],
		"cadencia": float(g["cadencia"]) / sqrt(ritmo), "velocidade_respingo": g["vel_respingo"],
		"parada_x": g["parada_x"], "parada_tempo": g["parada_tempo"],
	}
	match String(g["forma"]):
		"fila":
			for i in n:
				lista.append(_evento(t0 + i * intervalo, especies[i % especies.size()],
					Vector2(X_ENTRADA, y), base))
		"persegue":
			base["trajetoria"] = T.PERSEGUE
			for i in n:
				lista.append(_evento(t0 + i * intervalo, especies[i % especies.size()],
					Vector2(X_ENTRADA, y), base))
		"parede":
			var y2 := _altura(float(g["y2"]) if float(g["y2"]) >= 0.0 else 1.0 - float(g["y"]))
			for i in n:
				var u := 0.5 if n == 1 else float(i) / float(n - 1)
				lista.append(_evento(t0, especies[i % especies.size()],
					Vector2(X_ENTRADA, lerpf(y, y2, u)), base))
		"v":
			# A líder na frente; cada par vem 80 px atrás e 62 px para cada lado.
			for i in n:
				var fileira := int((i + 1) / 2.0)
				var lado := 0.0 if i == 0 else (-1.0 if i % 2 == 1 else 1.0)
				var pos := Vector2(X_ENTRADA + fileira * 80.0, clampf(y + lado * fileira * 62.0,
					AREA_TOPO, AREA_BASE))
				lista.append(_evento(t0, especies[i % especies.size()], pos, base))
		"mergulho":
			base["trajetoria"] = T.MERGULHO
			base["alvo_y"] = y
			var nasce_y := -70.0 if bool(g["de_cima"]) else 970.0
			for i in n:
				lista.append(_evento(t0 + i * intervalo, especies[i % especies.size()],
					Vector2(X_MERGULHO, nasce_y), base))
		"torre":
			base["trajetoria"] = T.PARADA
			lista.append(_evento(t0, especies[0], Vector2(X_ENTRADA, y), base))
	return lista


static func _evento(t: float, especie: String, pos: Vector2, extra: Dictionary) -> Dictionary:
	return {"t": t, "especie": especie, "pos": pos, "extra": extra.duplicate()}


static func _altura(fracao: float) -> float:
	return lerpf(AREA_TOPO, AREA_BASE, clampf(fracao, 0.0, 1.0))


# ─────────────────────────────────────────────
#  O QUE O SIMULADOR PRECISA TER (o "mundo")
# ─────────────────────────────────────────────
#
#   criar_molecula(especie, pos, extra) -> a molécula (ou null)
#   setor_comecou(indice)     anunciar o setor e guardar o checkpoint
#   chefe_chegando()          o alerta e a entrada do chefe
#   apressar_moleculas()      quem sobrou no fim do setor vai embora
