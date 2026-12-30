extends Node2D

# --- OS PROJÉTEIS DA FASE DA NAVE ---
#
# Os tiros da nave (H⁺ e OH⁻) e os respingos que as moléculas cospem moram
# aqui, como dados (posição, velocidade, natureza), e são desenhados de uma
# vez no _draw(). São muitos — a nave na concentração máxima solta 50 por
# segundo — e um nó para cada um seria desperdício.
#
# Quem decide se um tiro acertou alguém é o simulador (simulador_lua.gd), que
# conhece as moléculas: este nó só move, desenha e esquece o que saiu da tela.
#
# TIRO: um risco comprido e rápido. O de H⁺ (um próton sozinho, o menor íon
#   que existe) é fino e um pouco mais rápido; o de OH⁻ é mais grosso.
# RESPINGO: bolinha redonda e lenta, na cor da natureza de quem cuspiu.
#   Respingo também é ácido ou base: o tiro contrário o neutraliza no ar.
# DESVIO: tiro que bateu em quem não reage com ele (ácido com ácido) ricocheteia
#   cinza e some — é assim que a pessoa vê que errou o canhão.

const Arte := preload("res://scripts/simulador/arte_simulador.gd")

const VELOCIDADE_H := 1650.0
const VELOCIDADE_OH := 1450.0
const RAIO_TIRO_H := 7.0
const RAIO_TIRO_OH := 9.0
## Até onde um tiro vai antes de ser esquecido (px além da borda da tela).
const FOLGA_FORA := 120.0
const DURACAO_DESVIO := 0.28


class Tiro:
	var pos: Vector2
	var anterior: Vector2
	var vel: Vector2
	## Natureza do íon: ÁCIDO para H⁺, BASE para OH⁻.
	var natureza: int
	var raio: float
	var vivo := true
	var desviado := false
	var t_desvio := 0.0
	var forte := false


class Respingo:
	var pos: Vector2
	var anterior: Vector2
	var vel: Vector2
	var natureza: int
	var raio: float
	var t := 0.0
	var vivo := true
	## Respingo que acelera depois de nascer (os do chefe, que saem devagar e
	## estendem a mão).
	var acel := 0.0


var tiros: Array[Tiro] = []
var respingos: Array[Respingo] = []
var _tela := Vector2(1600, 900)
var _tempo := 0.0


func _ready() -> void:
	_tela = get_viewport_rect().size


## Um tiro da nave. [param forte]: o rastro mais largo da concentração máxima.
func disparar(pos: Vector2, direcao: Vector2, natureza: int, forte: bool = false) -> Tiro:
	var t := Tiro.new()
	t.pos = pos
	t.anterior = pos
	t.natureza = natureza
	var vel := VELOCIDADE_H if natureza == Arte.Natureza.ACIDO else VELOCIDADE_OH
	t.vel = direcao.normalized() * vel
	t.raio = RAIO_TIRO_H if natureza == Arte.Natureza.ACIDO else RAIO_TIRO_OH
	t.forte = forte
	if forte:
		t.raio += 2.0
	tiros.append(t)
	return t


## Um respingo de molécula (ou do chefe).
func cuspir(pos: Vector2, vel: Vector2, natureza: int, raio: float = 7.0, acel: float = 0.0) -> Respingo:
	var r := Respingo.new()
	r.pos = pos
	r.anterior = pos
	r.vel = vel
	r.natureza = natureza
	r.raio = raio
	r.acel = acel
	respingos.append(r)
	return r


## O tiro bateu em quem não reage com ele: ricocheteia cinza para fora da
## superfície ([param normal] aponta para fora do alvo).
func desviar(t: Tiro, normal: Vector2) -> void:
	t.desviado = true
	t.t_desvio = 0.0
	var refletida := t.vel.bounce(normal) if normal != Vector2.ZERO else -t.vel
	t.vel = refletida.normalized() * t.vel.length() * 0.32


func atualizar(dt: float) -> void:
	_tempo += dt
	var limite := Rect2(-FOLGA_FORA, -FOLGA_FORA, _tela.x + FOLGA_FORA * 2.0, _tela.y + FOLGA_FORA * 2.0)

	var i := 0
	while i < tiros.size():
		var t := tiros[i]
		if t.desviado:
			t.t_desvio += dt
			if t.t_desvio >= DURACAO_DESVIO:
				t.vivo = false
		t.anterior = t.pos
		t.pos += t.vel * dt
		if not t.vivo or not limite.has_point(t.pos):
			tiros[i] = tiros[tiros.size() - 1]
			tiros.pop_back()
			continue
		i += 1

	i = 0
	while i < respingos.size():
		var r := respingos[i]
		r.t += dt
		if r.acel > 0.0:
			r.vel += r.vel.normalized() * r.acel * dt
		r.anterior = r.pos
		r.pos += r.vel * dt
		if not r.vivo or not limite.has_point(r.pos):
			respingos[i] = respingos[respingos.size() - 1]
			respingos.pop_back()
			continue
		i += 1

	queue_redraw()


## Apaga tudo (fim da rodada).
func limpar() -> void:
	tiros.clear()
	respingos.clear()
	queue_redraw()


func _draw() -> void:
	# Os tiros da nave por baixo; os respingos por cima de tudo (o que machuca
	# nunca pode ficar escondido).
	for t in tiros:
		if not t.vivo:
			continue
		var dir := t.vel.normalized()
		if t.desviado:
			var alfa := 1.0 - t.t_desvio / DURACAO_DESVIO
			Arte.desenhar_raio(self, t.pos, dir, 12.0, 2.0, Arte.INERTE, alfa)
			continue
		var cor := Arte.cor_de(t.natureza)
		if t.natureza == Arte.Natureza.ACIDO:
			Arte.desenhar_raio(self, t.pos, dir, 30.0 if t.forte else 26.0, 4.0 if t.forte else 3.0, cor)
		else:
			Arte.desenhar_raio(self, t.pos, dir, 26.0 if t.forte else 22.0, 6.0 if t.forte else 5.0, cor)

	for r in respingos:
		if not r.vivo:
			continue
		var pulso := sin(_tempo * 14.0 + r.pos.x * 0.05) * 1.0
		Arte.desenhar_respingo(self, r.pos, r.raio, Arte.cor_de(r.natureza), pulso)
