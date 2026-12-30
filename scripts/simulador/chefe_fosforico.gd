extends Node2D

# --- O CHEFE: UMA CARGA GIGANTE DE ÁCIDO FOSFÓRICO (H₃PO₄) ---
#
# O fim da rota. Uma molécula de H₃PO₄ do tamanho de um prédio: o P laranja
# no meio, quatro O em volta (um deles na ligação dupla, P=O, virado para
# trás) e os três H ácidos virados para a nave. Os três H são os pontos
# fracos, e cada um aguenta muitos OH⁻ (é uma carga inteira de ácido, não uma
# molécula só).
#
# AS FASES SÃO A QUÍMICA. O ácido fosfórico é TRIPRÓTICO: perde os três H⁺ um
# de cada vez, e cada perda é uma espécie nova, com a carga crescendo:
#
#   H₃PO₄  ->  H₂PO₄⁻  ->  HPO₄²⁻  ->  PO₄³⁻
#
# Cada H arrancado muda a fórmula em cima dele e o deixa mais bravo (mais
# respingos, mais depressa). Sem nenhum H, sobra o íon FOSFATO, PO₄³⁻: é dele
# que sai o fósforo do painel CHONPS.
#
# O CANHÃO ERRADO ATRAPALHA DE VERDADE. Depois que ele perde o primeiro H, o
# que sobra (H₂PO₄⁻, HPO₄²⁻) é a BASE CONJUGADA do ácido: aceita H⁺ de volta.
# Tiro de H⁺ no corpo dele devolve o próton e recupera um pouco do H mais
# ferido (HPO₄²⁻ + H⁺ -> H₂PO₄⁻). Enquanto ele ainda é H₃PO₄, o H⁺ só
# ricocheteia (não há onde pôr mais um próton). OH⁻ no P ou nos O também
# ricocheteia: o que reage com OH⁻ são os H.
#
# A CUSPARADA MUDA DE COR COM A ESPÉCIE (natureza_da_cusparada). Cada H que
# sai deixa o que sobra menos ácido:
#
#   H₃PO₄   ácido                         cospe ácido (vermelho)
#   H₂PO₄⁻  anfótero (doa e aceita H⁺)    um leque de cada, alternando
#   HPO₄²⁻  já é base (a solução é básica) cospe base (azul)
#
# É o que impede o jato de OH⁻ de virar escudo: o OH⁻ apaga respingo ácido,
# mas passa reto pelo azul. O azul só o H⁺ apaga, e o H⁺ que passar dele e
# pegar o corpo devolve o próton (cura). Ou desvia, ou troca de canhão com
# cuidado.
#
# Quem cuida de tempo, colisões, pontos e efeitos é o simulador: este nó move,
# cospe, desenha e responde aos tiros.

const Arte := preload("res://scripts/simulador/arte_simulador.gd")

enum Resultado { NADA, ACERTO, PERDEU_H, DERROTADO, DESVIO, PROTONADO }

const FORMULAS := ["H₃PO₄", "H₂PO₄⁻", "HPO₄²⁻", "PO₄³⁻"]
const NOME := "ÁCIDO FOSFÓRICO"

## Quantos OH⁻ cada H aguenta.
const VIDA_DO_H := 160.0
## Quanto um H⁺ no corpo devolve ao H mais ferido (da base conjugada em diante).
const CURA_POR_H := 0.5

const RAIO_P := 50
const RAIO_O := 24
const RAIO_H := 22
const DIST_O := 84.0
const DIST_H := 54.0
## Os três O com H, virados para a nave (180° é para a esquerda), e o O da
## ligação dupla, para trás.
const ANGULOS_OH := [180.0, 124.0, 236.0]
const ANGULO_O_DUPLO := 0.0

## Onde ele fica depois de entrar.
const POUSO := Vector2(1265.0, 450.0)
const ENTRADA_DE := Vector2(1880.0, 450.0)
const DURACAO_ENTRADA := 3.2

## Os ataques de cada fase (fase 0 = H₃PO₄ inteiro).
##   leque      intervalo entre os leques mirados, e quantos respingos
##   especial   intervalo do ataque especial da fase
const ATAQUES := [
	{"leque": 2.1, "n_leque": 3, "abertura": 0.24, "vel": 250.0, "especial": 6.0},
	{"leque": 1.75, "n_leque": 5, "abertura": 0.2, "vel": 265.0, "especial": 5.0},
	{"leque": 1.4, "n_leque": 5, "abertura": 0.22, "vel": 285.0, "especial": 4.2},
]

## O simulador (quem recebe os respingos).
var mundo: Node = null

## Vida de cada H (0 = arrancado).
var vida_h: Array[float] = [VIDA_DO_H, VIDA_DO_H, VIDA_DO_H]
var entrou: bool = false
var derrotado: bool = false

var _t: float = 0.0
var _t_entrada: float = 0.0
var _espera_leque: float = 2.5
var _espera_especial: float = 5.0
var _clarao_h: Array[float] = [0.0, 0.0, 0.0]
var _clarao_corpo: float = 0.0
var _protonado: float = 0.0
var _tremor: float = 0.0
var _pop_formula: float = 0.0
var _giro: float = 0.0
## A investida da última fase: 0 parado, >0 avançando/voltando.
var _investida: float = -1.0
var _espera_investida: float = 6.0
var _base_x: float = POUSO.x
var _espiral: int = 0
var _espera_espiral: float = 0.0
var _angulo_espiral: float = 0.0
## Quantos leques ele já cuspiu (o H₂PO₄⁻ alterna a cor de um para o outro).
var _leques: int = 0


func _ready() -> void:
	position = ENTRADA_DE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func fase() -> int:
	return 3 - quantos_h()


func quantos_h() -> int:
	var n := 0
	for v in vida_h:
		if v > 0.0:
			n += 1
	return n


func formula() -> String:
	return FORMULAS[clampi(fase(), 0, 3)]


## O que a espécie de agora cospe. [param k] alterna a cor no H₂PO₄⁻, que é
## anfótero (par ácido, ímpar base).
func natureza_da_cusparada(k: int = 0) -> int:
	match fase():
		0:
			return Arte.Natureza.ACIDO
		1:
			return Arte.Natureza.ACIDO if k % 2 == 0 else Arte.Natureza.BASE
		_:
			return Arte.Natureza.BASE


## Fração da vida de cada H, para o HUD.
func fracoes() -> Array[float]:
	var saida: Array[float] = []
	for v in vida_h:
		saida.append(clampf(v / VIDA_DO_H, 0.0, 1.0))
	return saida


## Fração total (os três H somados).
func fracao_total() -> float:
	var soma := 0.0
	for v in vida_h:
		soma += maxf(v, 0.0)
	return soma / (VIDA_DO_H * 3.0)


# ─────────────────────────────────────────────
#  GEOMETRIA (em coordenadas locais)
# ─────────────────────────────────────────────

func _pos_o(i: int) -> Vector2:
	return Vector2.from_angle(deg_to_rad(ANGULOS_OH[i]) + _giro) * DIST_O


func _pos_h(i: int) -> Vector2:
	var dir := Vector2.from_angle(deg_to_rad(ANGULOS_OH[i]) + _giro)
	return dir * (DIST_O + DIST_H)


func _pos_o_duplo() -> Vector2:
	return Vector2.from_angle(deg_to_rad(ANGULO_O_DUPLO) + _giro) * DIST_O


## As partes que um tiro pode pegar, no espaço do Mundo: os H primeiro.
func partes() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for i in 3:
		if vida_h[i] > 0.0:
			lista.append({"tipo": "H", "i": i, "pos": position + _pos_h(i), "raio": RAIO_H + 4.0})
	for i in 3:
		lista.append({"tipo": "O", "i": i, "pos": position + _pos_o(i), "raio": float(RAIO_O)})
	lista.append({"tipo": "O", "i": 3, "pos": position + _pos_o_duplo(), "raio": float(RAIO_O)})
	lista.append({"tipo": "P", "i": 0, "pos": position, "raio": float(RAIO_P)})
	return lista


## Corpo que machuca a nave encostando (o P e os O; os H são pequenos e
## ficam na frente: encostar neles também dói).
func raio_de_contato() -> float:
	return float(RAIO_P) + 10.0


# ─────────────────────────────────────────────
#  MOVIMENTO E ATAQUES
# ─────────────────────────────────────────────

func atualizar(dt: float, alvo: Vector2) -> void:
	_t += dt
	_tremor = maxf(0.0, _tremor - dt * 24.0)
	_clarao_corpo = maxf(0.0, _clarao_corpo - dt * 6.0)
	_protonado = maxf(0.0, _protonado - dt * 3.0)
	_pop_formula = maxf(0.0, _pop_formula - dt * 2.2)
	for i in 3:
		_clarao_h[i] = maxf(0.0, _clarao_h[i] - dt * 9.0)

	if derrotado:
		queue_redraw()
		return

	# A entrada: desliza da direita e assenta.
	if not entrou:
		_t_entrada += dt
		var p := clampf(_t_entrada / DURACAO_ENTRADA, 0.0, 1.0)
		var suave := 1.0 - pow(1.0 - p, 3.0)
		position = ENTRADA_DE.lerp(POUSO, suave)
		_giro = sin(_t * 0.7) * 0.12
		if p >= 1.0:
			entrou = true
			_t = 0.0
		queue_redraw()
		return

	var f := fase()
	_giro = sin(_t * 0.62) * (0.12 + 0.05 * f)
	var y := POUSO.y + sin(_t * (0.5 + 0.08 * f)) * (170.0 + 20.0 * f)
	var x := _base_x + sin(_t * 0.9) * 36.0

	# A investida (só no HPO₄²⁻): avança na direção da nave e volta.
	if f >= 2:
		_espera_investida -= dt
		if _investida < 0.0 and _espera_investida <= 0.0:
			_investida = 0.0
		if _investida >= 0.0:
			_investida += dt
			var ida := 0.7
			var volta := 1.3
			var k := 0.0
			if _investida < ida:
				k = sin(_investida / ida * PI * 0.5)
			elif _investida < ida + volta:
				k = cos((_investida - ida) / volta * PI * 0.5)
			else:
				_investida = -1.0
				_espera_investida = 6.5
			x -= k * 330.0
			y = lerpf(y, alvo.y, k * 0.55)
	position = Vector2(x, clampf(y, 190.0, 720.0))

	_atacar(dt, alvo, f)
	queue_redraw()


func _atacar(dt: float, alvo: Vector2, f: int) -> void:
	if mundo == null:
		return
	var ataque: Dictionary = ATAQUES[clampi(f, 0, 2)]

	# O leque mirado sai dos H que ainda estão presos. A cor é a da espécie
	# (natureza_da_cusparada): no H₂PO₄⁻, um leque de cada.
	_espera_leque -= dt
	if _espera_leque <= 0.0 and _investida < 0.0:
		_espera_leque = ataque["leque"]
		var origem := position + Vector2(-RAIO_P, 0.0)
		var vivos: Array[int] = []
		for i in 3:
			if vida_h[i] > 0.0:
				vivos.append(i)
		if not vivos.is_empty():
			origem = position + _pos_h(vivos[randi() % vivos.size()])
		var mira := (alvo - origem).normalized()
		var n: int = ataque["n_leque"]
		var natureza := natureza_da_cusparada(_leques)
		_leques += 1
		for k in n:
			var desvio := (float(k) - float(n - 1) * 0.5) * float(ataque["abertura"])
			mundo.chefe_cuspiu(origem, mira.rotated(desvio) * float(ataque["vel"]), 8.0, 0.0, natureza)

	# O especial de cada fase.
	_espera_especial -= dt
	if _espera_especial <= 0.0 and _investida < 0.0:
		_espera_especial = ataque["especial"]
		match f:
			0:
				# Cortina: uma coluna de respingos varrendo para a esquerda,
				# com uma janela para passar.
				var buraco := randi_range(1, 6)
				for k in 8:
					if k == buraco or k == buraco + 1:
						continue
					var yy := 140.0 + k * 92.0
					mundo.chefe_cuspiu(Vector2(position.x - 40.0, yy), Vector2(-230.0, 0.0), 8.0)
			1:
				_espiral = 18
				_espera_espiral = 0.0
				_angulo_espiral = randf() * TAU
			_:
				var inicio := randf() * TAU
				for k in 14:
					var d := Vector2.from_angle(inicio + TAU * k / 14.0)
					mundo.chefe_cuspiu(position + d * RAIO_P, d * 200.0, 8.0, 40.0, natureza_da_cusparada(k))

	# A espiral do H₂PO₄⁻ sai aos poucos, girando: um braço ácido e o outro
	# base (anfótero).
	if _espiral > 0:
		_espera_espiral -= dt
		if _espera_espiral <= 0.0:
			_espera_espiral = 0.07
			_espiral -= 1
			_angulo_espiral += 0.55
			for braco in 2:
				var d := Vector2.from_angle(_angulo_espiral + PI * braco)
				mundo.chefe_cuspiu(position + d * RAIO_P, d * 170.0, 7.0, 55.0, natureza_da_cusparada(braco))


# ─────────────────────────────────────────────
#  OS TIROS
# ─────────────────────────────────────────────

## Um tiro de [param natureza] bateu na [param parte] (de partes()). Devolve
## o Resultado.
func receber_tiro(natureza: int, parte: Dictionary) -> int:
	if derrotado or not entrou:
		return Resultado.DESVIO
	var tipo: String = parte["tipo"]
	if tipo == "H":
		if natureza != Arte.Natureza.BASE:
			return Resultado.DESVIO
		return _ferir_h(parte["i"], 1.0)

	# Bateu no P ou num O.
	if natureza == Arte.Natureza.ACIDO and fase() >= 1:
		# A base conjugada aceita o próton de volta.
		var pior := -1
		var menor := INF
		for i in 3:
			if vida_h[i] > 0.0 and vida_h[i] < menor:
				menor = vida_h[i]
				pior = i
		if pior >= 0 and vida_h[pior] < VIDA_DO_H:
			vida_h[pior] = minf(VIDA_DO_H, vida_h[pior] + CURA_POR_H)
			_protonado = 1.0
			return Resultado.PROTONADO
	_clarao_corpo = maxf(_clarao_corpo, 0.25)
	return Resultado.DESVIO


## O bicarbonato chegou: [param quanto] de dano em cada H que ainda está
## preso (o HCO₃⁻ também arranca próton). Devolve [i, Resultado] de cada um.
func dano_de_bomba(quanto: float) -> Array:
	var saida: Array = []
	if derrotado or not entrou:
		return saida
	for i in 3:
		if vida_h[i] > 0.0:
			saida.append([i, _ferir_h(i, quanto)])
	return saida


func _ferir_h(i: int, quanto: float) -> int:
	if vida_h[i] <= 0.0 or derrotado:
		return Resultado.NADA
	vida_h[i] -= quanto
	_clarao_h[i] = 1.0
	_tremor = maxf(_tremor, 1.5)
	if vida_h[i] > 0.0:
		return Resultado.ACERTO
	vida_h[i] = 0.0
	_tremor = 10.0
	_pop_formula = 1.0
	_clarao_corpo = 1.0
	if quantos_h() == 0:
		derrotado = true
		return Resultado.DERROTADO
	# Mais bravo: os ataques da fase nova começam logo.
	_espera_leque = 0.8
	_espera_especial = 2.0
	return Resultado.PERDEU_H


## Onde fica cada H (no espaço do Mundo, para os efeitos).
func posicao_do_h(i: int) -> Vector2:
	return position + _pos_h(i)


## Os pontos de onde saem as explosões em cadeia do fim.
func pontos_da_explosao() -> Array[Vector2]:
	var lista: Array[Vector2] = []
	for i in 3:
		lista.append(position + _pos_o(i))
	lista.append(position + _pos_o_duplo())
	lista.append(position)
	return lista


# ─────────────────────────────────────────────
#  DESENHO
# ─────────────────────────────────────────────

func _draw() -> void:
	var tremor := Vector2(sin(_t * 83.0), cos(_t * 71.0)) * _tremor
	var branco := Color(1, 1, 1, 1)
	var f := fase()

	# A névoa ácida em volta: pontinhos vermelhos girando (some quando ele
	# vira fosfato).
	if not derrotado:
		var n := 22
		for k in n:
			var ang := _t * (0.35 + 0.1 * (k % 3)) + TAU * k / n
			var raio := 150.0 + 18.0 * sin(_t * 1.3 + k)
			var p := Vector2(cos(ang), sin(ang) * 0.8) * raio
			var lado := 3.0 + float(k % 2)
			draw_rect(Rect2((tremor + p - Vector2(lado, lado) * 0.5).round(), Vector2(lado, lado)),
				Color(Arte.ACIDO, 0.18 + 0.08 * (3 - f)))

	# Ligações: P-O (simples nos três OH, dupla no O de trás) e O-H.
	Arte.desenhar_ligacao(self, tremor, tremor + _pos_o_duplo(), 10.0, 1.0, true)
	for i in 3:
		Arte.desenhar_ligacao(self, tremor, tremor + _pos_o(i), 10.0)
		if vida_h[i] > 0.0:
			Arte.desenhar_ligacao(self, tremor + _pos_o(i), tremor + _pos_h(i), 8.0)

	# Os O (o de trás primeiro).
	Arte.desenhar_esfera(self, tremor + _pos_o_duplo(), RAIO_O, Arte.COR_NUCLEO["O"])
	for i in 3:
		Arte.desenhar_esfera(self, tremor + _pos_o(i), RAIO_O, Arte.COR_NUCLEO["O"])
		# Sem o H, o O fica com a carga negativa à mostra.
		if vida_h[i] <= 0.0:
			Arte.desenhar_formula(self, tremor + _pos_o(i) + Vector2(0, 8), "O⁻", 22, Arte.BRANCO,
				1.0, 5, true)
		else:
			Arte.desenhar_formula(self, tremor + _pos_o(i) + Vector2(0, 8), "O", 22, Arte.BRANCO,
				1.0, 5, true)
	Arte.desenhar_formula(self, tremor + _pos_o_duplo() + Vector2(0, 8), "O", 22, Arte.BRANCO,
		1.0, 5, true)

	# O P no meio.
	Arte.desenhar_esfera(self, tremor, RAIO_P, Arte.FOSFATO)
	Arte.desenhar_formula(self, tremor + Vector2(0, 14), "P", 33, Arte.BRANCO, 1.0, 7, true)
	if _clarao_corpo > 0.0:
		draw_circle(tremor.round(), RAIO_P + 2.0, Color(1, 1, 1, _clarao_corpo * 0.7))
	if _protonado > 0.0:
		draw_arc(tremor.round(), RAIO_P + 8.0 + (1.0 - _protonado) * 16.0, 0.0, TAU, 48,
			Color(Arte.ACIDO, _protonado), 4.0)

	# Os H: os pontos fracos, pulsando, com o anel da vida em volta.
	for i in 3:
		if vida_h[i] <= 0.0:
			continue
		var p := tremor + _pos_h(i)
		var pulso := 0.5 + 0.5 * sin(_t * 5.0 + i * 2.1)
		draw_arc(p.round(), RAIO_H + 9.0 + pulso * 3.0, 0.0, TAU, 32, Color(Arte.ACIDO, 0.25 + 0.2 * pulso), 3.0)
		var fracao := vida_h[i] / VIDA_DO_H
		draw_arc(p.round(), RAIO_H + 6.0, -PI * 0.5, -PI * 0.5 + TAU * fracao, 40,
			Color(Arte.BRANCO, 0.85), 3.0)
		Arte.desenhar_esfera(self, p, RAIO_H, Arte.ACIDO, branco)
		Arte.desenhar_formula(self, p + Vector2(0, 8), "H", 22, Arte.BRANCO, 1.0, 5, true)
		if _clarao_h[i] > 0.0:
			draw_circle(p.round(), RAIO_H + 2.0, Color(1, 1, 1, _clarao_h[i] * 0.75))

	# A fórmula em cima dele (pula quando muda).
	var tam := 33 + roundi(_pop_formula * 14.0)
	var cor := Arte.BRANCO.lerp(Arte.ACIDO.lightened(0.3), _pop_formula)
	Arte.desenhar_formula(self, Vector2(0, -DIST_O - DIST_H - 34.0), formula(), tam, cor, 1.0, 8, true)
