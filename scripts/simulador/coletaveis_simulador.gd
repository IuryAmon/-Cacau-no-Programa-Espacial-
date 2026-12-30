extends Node2D

# --- OS ITENS QUE CAEM NA FASE DA NAVE ---
#
# Moléculas neutralizadas às vezes deixam um item para trás. Cada um tem a sua
# desculpa química:
#
#   CONCENTRAÇÃO  frasco com as duas soluções (a vermelha do H⁺ e a azul do
#                 OH⁻). Mais concentrada a solução, mais íons por disparo: a
#                 nave ganha mais um canhão (de 0,1 M até 6 M, ver nave_player)
#   TAMPÃO        solução tampão segura o pH: um escudo verde que aguenta uma
#                 pancada inteira
#   BICARBONATO   o comprimido efervescente (NaHCO₃). O bicarbonato é
#                 ANFÓTERO, reage com ácido E com base, por isso é a bomba:
#                 arranca um grupo de cada molécula da tela e apaga os
#                 respingos
#   REPARO        conserto do casco (sem química: é a oficina do simulador)
#   FOSFATO       o PO₄³⁻ que sobra do H₃PO₄ neutralizado. Vale pontos, e é
#                 o que o reator junta no fundo do tanque
#
# Os itens andam com o cenário (para a esquerda), balançam, piscam antes de
# sair da tela e são PUXADOS pela nave quando ela chega perto: ninguém precisa
# acertar um item no pixel. Como os tiros, moram aqui como dados e são
# desenhados de uma vez no _draw().

const Arte := preload("res://scripts/simulador/arte_simulador.gd")

const CONCENTRACAO := "concentracao"
const TAMPAO := "tampao"
const BICARBONATO := "bicarbonato"
const REPARO := "reparo"
const FOSFATO := "fosfato"
## O fosfato que sobra da carga principal: a amostra do fósforo. Fica parado
## brilhando um instante e depois vai sozinho até a nave.
const AMOSTRA := "amostra"
const ESPERA_DA_AMOSTRA := 1.4

## Quanto anda para a esquerda (px/s).
const DERIVA := 85.0
## A nave puxa o item a esta distância (do meio dela)...
const RAIO_IMA := 260.0
## ...e o pega a esta do casco.
const RAIO_PEGA := 40.0
const VELOCIDADE_IMA := 900.0
## O nome que sobe quando a nave pega o item.
const NOMES := {
	CONCENTRACAO: "CONCENTRAÇÃO",
	TAMPAO: "TAMPÃO",
	BICARBONATO: "BICARBONATO",
	REPARO: "REPARO",
	FOSFATO: "PO₄³⁻",
	AMOSTRA: "AMOSTRA DE FÓSFORO",
}


class Item:
	var tipo: String
	var pos: Vector2
	var vel: Vector2
	var t: float = 0.0
	var puxado: bool = false
	var fase: float = 0.0


var itens: Array[Item] = []
var _tempo: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Solta um item em [param pos]. Ele sai com um pulinho para cima.
func soltar(tipo: String, pos: Vector2) -> void:
	var item := Item.new()
	item.tipo = tipo
	item.pos = pos
	item.vel = Vector2(randf_range(-30.0, 60.0), randf_range(-150.0, -90.0))
	if tipo == AMOSTRA:
		item.vel = Vector2.ZERO
	item.fase = randf() * TAU
	itens.append(item)


func tem_amostra() -> bool:
	for item in itens:
		if item.tipo == AMOSTRA:
			return true
	return false


## Move os itens e devolve os tipos que a nave pegou neste passo (com a
## posição de cada um, em pares [tipo, pos]). A nave é o casco dela (o
## segmento de [param casco_a] a [param casco_b]): o ímã puxa para o meio dele,
## e encostar em qualquer ponto do casco pega o item.
func atualizar(dt: float, casco_a: Vector2, casco_b: Vector2, nave_viva: bool) -> Array:
	var nave := (casco_a + casco_b) * 0.5
	_tempo += dt
	var pegos: Array = []
	var i := 0
	while i < itens.size():
		var item := itens[i]
		item.t += dt
		var ate_a_nave := nave - item.pos
		var dist := ate_a_nave.length()
		if item.tipo == AMOSTRA:
			# A amostra fica parada brilhando e depois vai sozinha até a nave.
			if item.t < ESPERA_DA_AMOSTRA:
				item.vel = Vector2.ZERO
				i += 1
				continue
			item.puxado = true
		if nave_viva and (item.puxado or dist < RAIO_IMA):
			item.puxado = true
			var rapidez := VELOCIDADE_IMA * clampf(1.4 - dist / RAIO_IMA, 0.45, 1.4)
			item.vel = item.vel.lerp(ate_a_nave.normalized() * rapidez, 1.0 - exp(-9.0 * dt))
		else:
			# O pulinho amortece e o item segue com o cenário, balançando.
			item.vel = item.vel.lerp(Vector2(-DERIVA, 0.0), 1.0 - exp(-2.2 * dt))
		item.pos += item.vel * dt
		if not item.puxado:
			item.pos.y = clampf(item.pos.y, 140.0, 820.0)

		var no_casco := Geometry2D.get_closest_point_to_segment(item.pos, casco_a, casco_b)
		if nave_viva and item.pos.distance_to(no_casco) < RAIO_PEGA:
			pegos.append([item.tipo, item.pos])
			itens[i] = itens[itens.size() - 1]
			itens.pop_back()
			continue
		if item.pos.x < -60.0:
			itens[i] = itens[itens.size() - 1]
			itens.pop_back()
			continue
		i += 1
	queue_redraw()
	return pegos


func limpar() -> void:
	itens.clear()
	queue_redraw()


func _draw() -> void:
	for item in itens:
		var balanco := Vector2(0.0, sin(_tempo * 3.2 + item.fase) * 4.0)
		var p := (item.pos + balanco).round()
		# Pisca quando está saindo pela esquerda.
		if item.pos.x < 120.0 and fmod(_tempo, 0.2) < 0.1:
			continue
		desenhar_item(self, item.tipo, p, _tempo + item.fase)


## O desenho de cada item (a nave e o HUD usam os mesmos).
static func desenhar_item(ci: CanvasItem, tipo: String, p: Vector2, tempo: float,
		escala: float = 1.0, alfa: float = 1.0) -> void:
	# O aro que pulsa em volta: é o que diz "isto é para pegar".
	var pulso := 0.5 + 0.5 * sin(tempo * 6.0)
	var cor_aro := _cor_do_item(tipo)
	if escala >= 1.0:
		ci.draw_arc(p, (24.0 + pulso * 4.0) * escala, 0.0, TAU, 28,
			Color(cor_aro, (0.35 + 0.3 * pulso) * alfa), 2.0)
	match tipo:
		AMOSTRA:
			# O PO₄³⁻ grande, com o brilho laranja do P do painel.
			var brilho := 0.5 + 0.5 * sin(tempo * 4.0)
			for k in 4:
				ci.draw_circle(p, (70.0 - k * 12.0 + brilho * 6.0) * escala,
					Color(Arte.FOSFATO, (0.06 + 0.04 * k) * alfa))
			ci.draw_arc(p, (60.0 + brilho * 8.0) * escala, 0.0, TAU, 40,
				Color(Arte.FOSFATO, (0.5 + 0.4 * brilho) * alfa), 3.0)
			Arte.desenhar_fosfato(ci, p, 2.6 * escala, tempo * 0.8, alfa)
		CONCENTRACAO:
			_frasco(ci, p, escala, alfa)
		TAMPAO:
			_tampao(ci, p, escala, alfa, tempo)
		BICARBONATO:
			_comprimido(ci, p, escala, alfa, tempo)
		REPARO:
			_reparo(ci, p, escala, alfa)
		FOSFATO:
			Arte.desenhar_fosfato(ci, p, 1.05 * escala, tempo * 1.5, alfa)


static func _cor_do_item(tipo: String) -> Color:
	match tipo:
		CONCENTRACAO:
			return Arte.BRANCO
		TAMPAO:
			return Arte.NEUTRO
		AMOSTRA:
			return Arte.FOSFATO
		BICARBONATO:
			return Arte.AGUA
		REPARO:
			return Color("ffd166")
		FOSFATO:
			return Arte.FOSFATO
	return Arte.BRANCO


## O frasco de concentração: um erlenmeyer com as duas soluções, a vermelha
## (H⁺) e a azul (OH⁻), e o "+" de mais concentrado.
static func _frasco(ci: CanvasItem, p: Vector2, e: float, alfa: float) -> void:
	var contorno := Color(Arte.CONTORNO, alfa)
	var corpo := PackedVector2Array([
		p + Vector2(-5, -16) * e, p + Vector2(5, -16) * e, p + Vector2(5, -6) * e,
		p + Vector2(15, 13) * e, p + Vector2(-15, 13) * e, p + Vector2(-5, -6) * e])
	var fora := PackedVector2Array()
	for v in corpo:
		fora.append(p + (v - p) * 1.0 + (v - p).normalized() * 2.5 * e)
	ci.draw_colored_polygon(fora, contorno)
	ci.draw_colored_polygon(corpo, Color(0.85, 0.92, 1.0, 0.55 * alfa))
	# O líquido: metade de cada cor.
	var esquerda := PackedVector2Array([p + Vector2(-9, 2) * e, p + Vector2(0, 2) * e,
		p + Vector2(0, 13) * e, p + Vector2(-15, 13) * e])
	var direita := PackedVector2Array([p + Vector2(0, 2) * e, p + Vector2(9, 2) * e,
		p + Vector2(15, 13) * e, p + Vector2(0, 13) * e])
	ci.draw_colored_polygon(esquerda, Color(Arte.ACIDO, alfa))
	ci.draw_colored_polygon(direita, Color(Arte.BASE, alfa))
	ci.draw_rect(Rect2(p + Vector2(-8, 2) * e, Vector2(16, 2) * e), Color(1, 1, 1, 0.5 * alfa))
	# A boca do frasco.
	ci.draw_rect(Rect2(p + Vector2(-7, -19) * e, Vector2(14, 4) * e), contorno)
	ci.draw_rect(Rect2(p + Vector2(-5, -18) * e, Vector2(10, 2) * e), Color(0.85, 0.85, 0.9, alfa))
	# O "+".
	var mais := p + Vector2(0, -4) * e
	ci.draw_rect(Rect2(mais + Vector2(-5, -1.5) * e, Vector2(10, 3) * e), contorno)
	ci.draw_rect(Rect2(mais + Vector2(-1.5, -5) * e, Vector2(3, 10) * e), contorno)
	ci.draw_rect(Rect2(mais + Vector2(-4, -0.5) * e, Vector2(8, 1) * e), Color(Arte.BRANCO, alfa))
	ci.draw_rect(Rect2(mais + Vector2(-0.5, -4) * e, Vector2(1, 8) * e), Color(Arte.BRANCO, alfa))


## O tampão: uma bolha verde (pH 7) com o "pH" dentro.
static func _tampao(ci: CanvasItem, p: Vector2, e: float, alfa: float, tempo: float) -> void:
	Arte.desenhar_esfera(ci, p, roundi(15 * e), Arte.NEUTRO, Color(1, 1, 1, alfa))
	ci.draw_arc(p, 9.0 * e, -2.4 + tempo, -1.2 + tempo, 8, Color(1, 1, 1, 0.7 * alfa), 2.0)
	if e >= 0.8:
		Arte.desenhar_texto(ci, p + Vector2(0, 5) * e, "pH", roundi(11 * e), Arte.BRANCO, alfa, 4)


## O bicarbonato: o comprimido efervescente, branco, com o risco do meio e as
## bolhinhas subindo.
static func _comprimido(ci: CanvasItem, p: Vector2, e: float, alfa: float, tempo: float) -> void:
	Arte.desenhar_esfera(ci, p, roundi(14 * e), Color("e9f1f7"), Color(1, 1, 1, alfa))
	ci.draw_line(p + Vector2(-9, 1) * e, p + Vector2(9, 1) * e, Color(Color("9fb4c7"), alfa), 2.0)
	for k in 3:
		var subida := fmod(tempo * 0.9 + k * 0.33, 1.0)
		var b := p + Vector2((k - 1) * 9.0, -14.0 - subida * 16.0) * e
		ci.draw_arc(b, (2.0 + k * 0.6) * e, 0.0, TAU, 10, Color(Arte.AGUA, (1.0 - subida) * alfa), 1.5)


## O reparo: a chave de boca amarela (cor de ferramenta).
static func _reparo(ci: CanvasItem, p: Vector2, e: float, alfa: float) -> void:
	var cor := Color(Color("ffd166"), alfa)
	var contorno := Color(Arte.CONTORNO, alfa)
	var a := p + Vector2(-10, 10) * e
	var b := p + Vector2(8, -8) * e
	ci.draw_line(a, b, contorno, 9.0 * e)
	ci.draw_line(a, b, cor, 5.0 * e)
	ci.draw_circle(b, 8.0 * e, contorno)
	ci.draw_circle(b, 5.5 * e, cor)
	ci.draw_circle(b + Vector2(2.5, -2.5) * e, 3.5 * e, contorno)
	ci.draw_circle(a, 5.0 * e, contorno)
	ci.draw_circle(a, 2.5 * e, cor)
