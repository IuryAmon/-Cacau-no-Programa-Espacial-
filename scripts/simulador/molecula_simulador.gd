extends Node2D

# --- UMA MOLÉCULA DA ROTA (o inimigo da fase da nave) ---
#
# Cada molécula é um ácido ou uma base, desenhada como o modelo de bolinhas:
# o NÚCLEO no meio (Cl, SO₄, PO₄ dos ácidos; Na, Ca, Al das bases) e, presos
# a ele, os GRUPOS que reagem:
#
#   ácido -> os H ácidos, bolinhas VERMELHAS. Cada OH⁻ que acerta leva um H:
#            H⁺ + OH⁻ -> H₂O
#   base  -> as hidroxilas OH, bolinhas AZUIS. Cada H⁺ que acerta leva um OH:
#            OH⁻ + H⁺ -> H₂O
#
# POR QUE ALGUMAS PRECISAM DE MAIS TIROS: a conta é a da química. Um ácido
# solta tantos H⁺ quantos H ácidos ele tem, e cada um precisa do seu OH⁻:
#
#   HCl      1 H    HCl -> Cl⁻                          1 tiro de OH⁻
#   H₂SO₄    2 H    H₂SO₄ -> HSO₄⁻ -> SO₄²⁻             2 tiros de OH⁻
#   H₃PO₄    3 H    H₃PO₄ -> H₂PO₄⁻ -> HPO₄²⁻ -> PO₄³⁻   3 tiros de OH⁻
#   NaOH     1 OH   NaOH -> Na⁺                          1 tiro de H⁺
#   Ca(OH)₂  2 OH   Ca(OH)₂ -> CaOH⁺ -> Ca²⁺             2 tiros de H⁺
#   Al(OH)₃  3 OH   Al(OH)₃ -> Al(OH)₂⁺ -> AlOH²⁺ -> Al³⁺  3 tiros de H⁺
#
# A cada acerto o grupo sai voando como H₂O e a fórmula nova aparece (a do
# íon que sobrou). Contar as bolinhas é contar os tiros.
#
# TIRO ERRADO NÃO REAGE: H⁺ num ácido (ou OH⁻ numa base) não tem com quem
# reagir. O tiro ricocheteia cinza e a molécula mostra, em cima dela, o íon
# que ela pede.
#
# O que sobra do H₃PO₄ é o íon FOSFATO (PO₄³⁻), que fica flutuando para a nave
# recolher: é dele que sai o fósforo do painel CHONPS.
#
# Quem move e desenha é este nó; quem cuida de tempo, colisão, pontos e
# efeitos é o simulador (simulador_lua.gd), que chama atualizar(dt).

const Arte := preload("res://scripts/simulador/arte_simulador.gd")

enum Porte { PEQUENO, MEDIO, GRANDE }
## Como a molécula atravessa a tela.
##   RETA      em linha, para a esquerda
##   SENO      serpenteando
##   MERGULHO  entra por cima (ou por baixo) e faz a curva para a esquerda
##   PARADA    entra, para um tempo cuspindo respingos e vai embora
##   PERSEGUE  vai para a esquerda puxando devagar para a altura da nave
enum Trajetoria { RETA, SENO, MERGULHO, PARADA, PERSEGUE }
## Como ela cospe respingos (ácido cospe ácido, base cospe base).
enum Arma { NENHUMA, MIRADA, LEQUE, ANEL }
## O que um tiro fez nela.
enum Resultado { NADA, ACERTO, NEUTRALIZADA, DESVIO }

const ESPECIES := {
	"HCl": {"natureza": Arte.Natureza.ACIDO, "nucleo": "Cl", "estados": ["HCl", "Cl⁻"],
		"porte": Porte.PEQUENO},
	"H2SO4": {"natureza": Arte.Natureza.ACIDO, "nucleo": "SO₄", "estados": ["H₂SO₄", "HSO₄⁻", "SO₄²⁻"],
		"porte": Porte.MEDIO},
	"H3PO4": {"natureza": Arte.Natureza.ACIDO, "nucleo": "PO₄",
		"estados": ["H₃PO₄", "H₂PO₄⁻", "HPO₄²⁻", "PO₄³⁻"], "porte": Porte.GRANDE,
		"solta_fosfato": true},
	"NaOH": {"natureza": Arte.Natureza.BASE, "nucleo": "Na", "estados": ["NaOH", "Na⁺"],
		"porte": Porte.PEQUENO},
	"CaOH2": {"natureza": Arte.Natureza.BASE, "nucleo": "Ca", "estados": ["Ca(OH)₂", "CaOH⁺", "Ca²⁺"],
		"porte": Porte.MEDIO},
	"AlOH3": {"natureza": Arte.Natureza.BASE, "nucleo": "Al",
		"estados": ["Al(OH)₃", "Al(OH)₂⁺", "Al(OH)²⁺", "Al³⁺"], "porte": Porte.GRANDE},
}

## Medidas de cada porte (px de tela).
##   raio      o núcleo
##   grupo     cada H (ou OH)
##   dist      do centro do núcleo ao centro do grupo
##   dano      quanto ela tira do casco se a nave bater nela
const PORTES := {
	Porte.PEQUENO: {"raio": 17, "grupo": 9, "dist": 27.0, "dano": 14},
	Porte.MEDIO: {"raio": 21, "grupo": 10, "dist": 33.0, "dano": 18},
	Porte.GRANDE: {"raio": 26, "grupo": 11, "dist": 39.0, "dano": 24},
}

## Margem de cima e de baixo que as moléculas respeitam (o placar mora em cima).
const TOPO := 130.0
const BASE_Y := 820.0

var especie: String = "HCl"
var natureza: int = Arte.Natureza.ACIDO
var grupos: int = 1
var grupos_iniciais: int = 1
var dano_de_contato: int = 14
var porte: int = Porte.PEQUENO

var trajetoria: int = Trajetoria.RETA
var velocidade: float = 240.0
## SENO: altura e ritmo da serpente.
var amplitude: float = 70.0
var frequencia: float = 2.0
var fase: float = 0.0
## PARADA: onde ela para e por quanto tempo.
var parada_x: float = 1180.0
var parada_tempo: float = 2.6
## MERGULHO: a altura em que ela termina a curva (ela nasce fora da tela, em
## cima ou embaixo, e desce ou sobe até aqui).
var alvo_y: float = -1.0

var arma: int = Arma.NENHUMA
var cadencia: float = 2.4
var velocidade_respingo: float = 250.0
var _espera_tiro: float = 1.0
## Nos últimos instantes antes de cuspir, um aro na cor dela fecha em volta:
## é o aviso para desviar ou trocar de canhão.
const AVISO_DE_CUSPE := 0.35

## O item que ela carrega (ver coletaveis_simulador.gd), ou "". Quem carrega
## item tem um aro branco girando em volta: neutralizou, o item cai.
var item: String = ""

## O simulador (quem recebe os respingos que ela cospe).
var mundo: Node = null

var morta: bool = false
## Saiu da tela sem ser neutralizada.
var escapou: bool = false
var entrou: bool = false
## No fim do setor, quem sobrou vai embora depressa e para de cuspir.
var com_pressa: bool = false

var _t: float = 0.0
var _vel := Vector2.ZERO
var _y_base: float = 450.0
var _giro: float = 0.0
var _vel_giro: float = 0.0
## Ângulo de cada grupo que ainda está preso (o que sai deixa o buraco).
var _angulos: Array[float] = []
var _clarao: float = 0.0
var _tremor: float = 0.0
var _pulo: float = 0.0
var _pede_ion: float = 0.0
var _etiqueta: String = ""
var _etiqueta_t: float = 0.0
var _parou_em: float = -1.0
var _medidas: Dictionary = {}
var _aro_item: float = 0.0


## Monta a molécula. Chame antes de pôr na árvore.
func configurar(nome: String, pos: Vector2, dados_extra: Dictionary = {}) -> void:
	especie = nome
	var dados: Dictionary = ESPECIES[nome]
	natureza = dados["natureza"]
	grupos_iniciais = (dados["estados"] as Array).size() - 1
	grupos = grupos_iniciais
	porte = dados["porte"]
	_medidas = PORTES[porte]
	dano_de_contato = _medidas["dano"]
	position = pos
	_y_base = pos.y

	for chave in dados_extra:
		set(chave, dados_extra[chave])

	var inicio := randf() * TAU
	for i in grupos:
		_angulos.append(inicio + TAU * float(i) / float(grupos))
	_vel_giro = randf_range(0.5, 1.3) * (1.0 if randf() < 0.5 else -1.0)
	# A primeira cusparada vem logo que ela entra inteira na tela: com os
	# canhões fortes, a molécula que esperasse a cadência inteira caía antes
	# de cuspir uma vez só.
	_espera_tiro = randf_range(0.3, 0.6)
	_vel = Vector2(-velocidade, 0.0)
	if trajetoria == Trajetoria.MERGULHO and alvo_y >= 0.0:
		_y_base = alvo_y


## Fim do setor: vai embora depressa, sem cuspir mais nada.
func apressar() -> void:
	if com_pressa:
		return
	com_pressa = true
	arma = Arma.NENHUMA
	velocidade = maxf(velocidade, 240.0) * 2.4
	_vel.x = -velocidade
	if trajetoria == Trajetoria.PARADA:
		_parou_em = -INF


func dados() -> Dictionary:
	return ESPECIES[especie]


## A fórmula de agora: H₂SO₄ com os dois H, HSO₄⁻ com um, SO₄²⁻ sem nenhum.
func formula() -> String:
	var estados: Array = dados()["estados"]
	return estados[grupos_iniciais - grupos]


func raio_nucleo() -> float:
	return float(_medidas["raio"])


## Até onde o tiro pega: os grupos contam (é neles que se mira).
func raio_de_tiro() -> float:
	if grupos > 0:
		return float(_medidas["dist"]) + float(_medidas["grupo"]) + 2.0
	return float(_medidas["raio"]) + 4.0


## Até onde a nave bate nela (um tico menor que o desenho: perto de raspar
## não dói).
func raio_de_contato() -> float:
	return float(_medidas["raio"]) + (6.0 if grupos > 0 else 0.0)


## Mostra uma etiqueta em cima dela (a primeira vez que a espécie aparece).
func mostrar_etiqueta(texto: String, duracao: float = 3.2) -> void:
	_etiqueta = texto
	_etiqueta_t = duracao


# ─────────────────────────────────────────────
#  MOVIMENTO E ARMA
# ─────────────────────────────────────────────

func atualizar(dt: float, alvo: Vector2) -> void:
	if morta:
		return
	_t += dt
	_giro += _vel_giro * dt
	_aro_item += dt * 2.2
	_clarao = maxf(0.0, _clarao - dt * 7.0)
	_tremor = maxf(0.0, _tremor - dt * 30.0)
	_pulo = maxf(0.0, _pulo - dt * 5.0)
	_pede_ion = maxf(0.0, _pede_ion - dt)
	_etiqueta_t = maxf(0.0, _etiqueta_t - dt)

	if com_pressa:
		position.x += _vel.x * dt
	else:
		_mover(dt, alvo)

	if not entrou and position.x < 1600.0 - raio_nucleo():
		entrou = true

	_atirar(dt, alvo)

	# Saiu da tela sem ser neutralizada: some.
	if position.x < -110.0 or position.y < -200.0 or position.y > 1100.0:
		escapou = true
		morta = true

	queue_redraw()


func _mover(dt: float, alvo: Vector2) -> void:
	match trajetoria:
		Trajetoria.RETA:
			position += _vel * dt
		Trajetoria.SENO:
			position.x += _vel.x * dt
			position.y = _y_base + sin(_t * frequencia + fase) * amplitude
		Trajetoria.MERGULHO:
			# A curva: entra por cima (ou por baixo) já andando para a esquerda
			# e assenta na altura do alvo, como um avião que mergulha e nivela.
			position.x += _vel.x * 0.9 * dt
			position.y = lerpf(position.y, _y_base, 1.0 - exp(-1.9 * dt))
		Trajetoria.PARADA:
			if _parou_em < 0.0:
				var falta := position.x - parada_x
				position.x -= maxf(velocidade * clampf(falta / 160.0, 0.18, 1.0), 40.0) * dt
				if falta <= 4.0:
					_parou_em = _t
			elif _t - _parou_em < parada_tempo:
				position.y = lerpf(position.y, _y_base + sin(_t * 1.8) * 26.0, 1.0 - exp(-3.0 * dt))
			else:
				_vel.x -= 420.0 * dt
				position.x += _vel.x * dt * 0.6
		Trajetoria.PERSEGUE:
			position.x += _vel.x * dt
			position.y = move_toward(position.y, clampf(alvo.y, TOPO, BASE_Y), 85.0 * dt)


## De 0 a 1 nos últimos AVISO_DE_CUSPE segundos antes de cuspir (0 quando ela
## não vai cuspir agora).
func _aviso_de_cuspe() -> float:
	if arma == Arma.NENHUMA or grupos <= 0 or com_pressa or morta or position.x > 1540.0 \
			or position.x < 160.0:
		return 0.0
	return clampf(1.0 - _espera_tiro / AVISO_DE_CUSPE, 0.0, 1.0)


func _atirar(dt: float, alvo: Vector2) -> void:
	if arma == Arma.NENHUMA or mundo == null or grupos <= 0:
		return
	# Só cospe com ela inteira na tela, e nunca colada na nave (à queima-roupa
	# não dá para desviar).
	if position.x > 1540.0 or position.x < 160.0 or position.x - alvo.x < 170.0:
		return
	# A torre cospe já chegando, não só depois de parar.
	_espera_tiro -= dt
	if _espera_tiro > 0.0:
		return
	_espera_tiro = cadencia * randf_range(0.85, 1.15)

	var mira := (alvo - position).normalized()
	match arma:
		Arma.MIRADA:
			mundo.molecula_cuspiu(self, position + mira * raio_nucleo(), mira * velocidade_respingo)
		Arma.LEQUE:
			for desvio: float in [-0.26, 0.0, 0.26]:
				var d := mira.rotated(desvio)
				mundo.molecula_cuspiu(self, position + d * raio_nucleo(), d * velocidade_respingo)
		Arma.ANEL:
			var inicio := randf() * TAU
			for i in 8:
				var d := Vector2.from_angle(inicio + TAU * i / 8.0)
				mundo.molecula_cuspiu(self, position + d * raio_nucleo(), d * velocidade_respingo * 0.8)


# ─────────────────────────────────────────────
#  O TIRO QUE CHEGA
# ─────────────────────────────────────────────

## Um tiro de natureza [param natureza_do_tiro] bateu em [param ponto] (no espaço
## do Mundo). Devolve o Resultado e, no ACERTO/NEUTRALIZADA, onde o grupo
## arrancado estava (em "grupo_pos", via o dicionário [param saida]).
func receber_tiro(natureza_do_tiro: int, ponto: Vector2, saida: Dictionary = {}) -> int:
	if morta:
		return Resultado.NADA
	if natureza_do_tiro == natureza or grupos <= 0:
		# Não reage: ácido com ácido, base com base.
		_pede_ion = 0.9
		_tremor = 2.0
		return Resultado.DESVIO

	# Sai o grupo do lado em que o tiro bateu.
	var melhor := 0
	var menor := INF
	for i in _angulos.size():
		var d := (position + _pos_do_grupo(i)).distance_squared_to(ponto)
		if d < menor:
			menor = d
			melhor = i
	saida["grupo_pos"] = position + _pos_do_grupo(melhor)
	_angulos.remove_at(melhor)
	grupos -= 1
	_clarao = 1.0
	_tremor = 5.0
	_pulo = 1.0
	# O empurrão do tiro.
	position.x += 6.0
	if grupos <= 0:
		morta = true
		return Resultado.NEUTRALIZADA
	return Resultado.ACERTO


func _pos_do_grupo(i: int) -> Vector2:
	var escala := 1.0 + _pulo * 0.12
	return Vector2.from_angle(_giro + _angulos[i]) * float(_medidas["dist"]) * escala


## As cores dos pedaços da explosão.
func cores_dos_pedacos() -> Array:
	return [Arte.COR_NUCLEO.get(dados()["nucleo"], Arte.BRANCO), Arte.cor_de(natureza), Arte.NEUTRO]


# ─────────────────────────────────────────────
#  DESENHO
# ─────────────────────────────────────────────

func _draw() -> void:
	if morta and not escapou:
		return
	var tremor := Vector2(sin(_t * 91.0), cos(_t * 77.0)) * _tremor
	var r := int(_medidas["raio"])
	var rg := int(_medidas["grupo"])
	var cor_nucleo: Color = Arte.COR_NUCLEO.get(dados()["nucleo"], Arte.BRANCO)
	var cor_grupo := Arte.cor_de(natureza)
	var branco := Color(1, 1, 1, 1)

	# Quem carrega item: um aro tracejado branco girando por fora de tudo.
	if not item.is_empty():
		var raio_aro := raio_de_tiro() + 9.0
		var tracos := 10
		for k in tracos:
			var a0 := _aro_item + TAU * k / tracos
			draw_arc(tremor.round(), raio_aro, a0, a0 + TAU / tracos * 0.55, 6,
				Color(Arte.BRANCO, 0.75 + 0.25 * sin(_t * 8.0)), 3.0)

	# Vai cuspir: o aro na cor dela fechando em volta.
	var aviso := _aviso_de_cuspe()
	if aviso > 0.0:
		var raio_aviso := lerpf(raio_de_tiro() + 20.0, float(r) + 6.0, aviso)
		draw_arc(tremor.round(), raio_aviso, 0.0, TAU, 28,
			Color(cor_grupo.lightened(0.35), 0.3 + 0.6 * aviso), 3.0)

	# As ligações por baixo de tudo.
	for i in _angulos.size():
		Arte.desenhar_ligacao(self, tremor, tremor + _pos_do_grupo(i), 6.0)

	# Os grupos. O vermelho (H) e o azul (OH) "respiram" de leve: é neles que
	# se mira.
	var respiro := 0.5 + 0.5 * sin(_t * 6.0)
	for i in _angulos.size():
		var p := tremor + _pos_do_grupo(i)
		var dir := _pos_do_grupo(i).normalized()
		draw_arc(p.round(), rg + 4.0 + respiro, 0.0, TAU, 20, Color(cor_grupo, 0.20 + 0.15 * respiro), 2.0)
		if natureza == Arte.Natureza.BASE:
			# OH: o O azul e o H claro na ponta.
			Arte.desenhar_esfera(self, p + dir * (rg + 2.0), maxi(3, int(rg * 0.5)),
				Arte.COR_H_DA_HIDROXILA, branco, 2)
			Arte.desenhar_esfera(self, p, rg, cor_grupo)
			Arte.desenhar_texto(self, p + Vector2(0, 5), "OH", 11, Arte.BRANCO)
		else:
			Arte.desenhar_esfera(self, p, rg, cor_grupo)
			Arte.desenhar_texto(self, p + Vector2(0, 5), "H", 11, Arte.BRANCO)
		if _clarao > 0.0:
			draw_circle(p.round(), rg + 2.0, Color(1, 1, 1, _clarao * 0.8))

	# O núcleo, com o símbolo.
	var escala_nucleo := 1.0 + _pulo * 0.1
	var raio_desenho := roundi(r * escala_nucleo)
	Arte.desenhar_esfera(self, tremor, raio_desenho, cor_nucleo)
	var simbolo: String = dados()["nucleo"]
	Arte.desenhar_formula(self, tremor + Vector2(0, 8), simbolo, 22, Arte.BRANCO, 1.0, 5, true)
	if _clarao > 0.0:
		draw_circle(tremor.round(), raio_desenho + 2.0, Color(1, 1, 1, _clarao * 0.85))

	# Tiro errado: em cima dela, o íon que ela pede, na cor dele.
	if _pede_ion > 0.0:
		var ion := Arte.ion_contra(natureza)
		var alfa := minf(1.0, _pede_ion * 2.5)
		Arte.desenhar_formula(self, tremor + Vector2(0, -raio_de_tiro() - 8.0), ion, 22,
			Arte.cor_de(Arte.contraria(natureza)).lightened(0.25), alfa, 6, true)
	elif _etiqueta_t > 0.0:
		var alfa := minf(1.0, _etiqueta_t * 2.0)
		Arte.desenhar_formula(self, Vector2(0, -raio_de_tiro() - 10.0), _etiqueta, 22,
			Arte.BRANCO, alfa, 6, true)
