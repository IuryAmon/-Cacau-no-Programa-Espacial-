extends Node2D

# --- OS EFEITOS DA FASE DA NAVE (explosões, faíscas, gotas de água, textos) ---
#
# Tudo o que voa e some depois de um instante mora aqui, num nó só, desenhado
# de uma vez no _draw(): centenas de pedacinhos custam o mesmo que um.
#
# Quem manda no TEMPO é o simulador (simulador_lua.gd): ele chama atualizar(dt)
# com o tempo já em câmera lenta ou congelado (a pancada de um golpe forte),
# e os efeitos param junto com o resto. Por isso nada aqui usa _process.
#
# A química também aparece aqui:
#   * cada neutralização solta uma molécula de H₂O de verdade (o O com os dois
#     H em V), que gira e some: H⁺ + OH⁻ -> H₂O;
#   * a molécula neutralizada estoura em VERDE, a cor do pH 7 no indicador;
#   * o bicarbonato faz tudo borbulhar: bolhas de CO₂ subindo.

const Arte := preload("res://scripts/simulador/arte_simulador.gd")

const MAX_PARTICULAS := 1400

enum Tipo { QUADRADO, FAISCA, FUMACA, BOLHA }


class Particula:
	var pos: Vector2
	var vel: Vector2
	var vida: float
	var vida_max: float
	var tam: float
	var cor: Color
	var arrasto: float = 2.0
	var gravidade: float = 0.0
	var tipo: int = Tipo.QUADRADO


class Anel:
	var pos: Vector2
	var raio_ini: float
	var raio_fim: float
	var largura: float
	var cor: Color
	var t: float = 0.0
	var dur: float
	var cheio: bool = false


class Texto:
	var pos: Vector2
	var texto: String
	var cor: Color
	var tam: int
	var t: float = 0.0
	var dur: float
	var sobe: float
	var pulo: float = 0.0


class Molecula:
	## 0 = água (H₂O), 1 = fosfato (PO₄³⁻, só enfeite).
	var tipo: int = 0
	var pos: Vector2
	var vel: Vector2
	var giro: float
	var vel_giro: float
	var t: float = 0.0
	var dur: float
	var escala: float = 1.0


var _particulas: Array[Particula] = []
var _aneis: Array[Anel] = []
var _textos: Array[Texto] = []
var _moleculas: Array[Molecula] = []
var _sorteio := RandomNumberGenerator.new()


func _ready() -> void:
	_sorteio.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func atualizar(dt: float) -> void:
	var i := 0
	while i < _particulas.size():
		var p := _particulas[i]
		p.vida -= dt
		if p.vida <= 0.0:
			_particulas[i] = _particulas[_particulas.size() - 1]
			_particulas.pop_back()
			continue
		p.vel *= maxf(0.0, 1.0 - p.arrasto * dt)
		p.vel.y += p.gravidade * dt
		p.pos += p.vel * dt
		i += 1

	i = 0
	while i < _aneis.size():
		_aneis[i].t += dt
		if _aneis[i].t >= _aneis[i].dur:
			_aneis.remove_at(i)
			continue
		i += 1

	i = 0
	while i < _textos.size():
		var tx := _textos[i]
		tx.t += dt
		if tx.t >= tx.dur:
			_textos.remove_at(i)
			continue
		tx.pos.y -= tx.sobe * dt * (1.0 - tx.t / tx.dur)
		i += 1

	i = 0
	while i < _moleculas.size():
		var m := _moleculas[i]
		m.t += dt
		if m.t >= m.dur:
			_moleculas.remove_at(i)
			continue
		m.vel *= maxf(0.0, 1.0 - 1.6 * dt)
		m.pos += m.vel * dt
		m.giro += m.vel_giro * dt
		i += 1

	queue_redraw()


func limpar() -> void:
	_particulas.clear()
	_aneis.clear()
	_textos.clear()
	_moleculas.clear()
	queue_redraw()


func quantidade() -> int:
	return _particulas.size() + _aneis.size() + _textos.size() + _moleculas.size()


## Quantos textos estão subindo agora.
func textos_vivos() -> int:
	return _textos.size()


# ─────────────────────────────────────────────
#  API
# ─────────────────────────────────────────────

## A explosão de uma molécula neutralizada. [param cores]: as cores dos
## pedaços (o núcleo, os grupos); [param forca] 1 pequena, 2 média, 3 grande,
## 4+ o chefe e a nave.
func explosao(pos: Vector2, cores: Array, forca: float = 1.0, cor_do_anel: Color = Arte.NEUTRO) -> void:
	var f := maxf(forca, 0.5)
	# Clarão branco no meio e o anel verde da neutralização.
	anel(pos, Arte.BRANCO, 4.0, 26.0 * f, 0.12, 0.0, true)
	anel(pos, cor_do_anel, 10.0 * f, 62.0 * f, 0.42 + 0.08 * f, 5.0 + f)
	if f >= 2.5:
		anel(pos, Arte.BRANCO, 20.0 * f, 95.0 * f, 0.55, 3.0)

	var pedacos := int(14.0 * f * f + 10.0)
	for k in pedacos:
		var ang := _sorteio.randf() * TAU
		var vel := _sorteio.randf_range(90.0, 330.0) * (0.75 + f * 0.3)
		var cor: Color = cores[_sorteio.randi() % cores.size()] if not cores.is_empty() else Arte.NEUTRO
		if _sorteio.randf() < 0.22:
			cor = Arte.BRANCO
		_particula(pos + Vector2.from_angle(ang) * _sorteio.randf_range(0.0, 8.0 * f),
			Vector2.from_angle(ang) * vel, _sorteio.randf_range(0.35, 0.8) + f * 0.08,
			roundf(_sorteio.randf_range(3.0, 6.0) + f), cor, 3.2)

	for k in int(6.0 * f + 4.0):
		var ang := _sorteio.randf() * TAU
		_particula(pos, Vector2.from_angle(ang) * _sorteio.randf_range(380.0, 620.0) * (0.8 + f * 0.15),
			_sorteio.randf_range(0.16, 0.3), 2.0, Arte.BRANCO.lerp(cor_do_anel, 0.3), 5.5, Tipo.FAISCA)

	for k in int(3.0 * f + 2.0):
		var ang := _sorteio.randf() * TAU
		_particula(pos + Vector2.from_angle(ang) * _sorteio.randf_range(0.0, 14.0 * f),
			Vector2.from_angle(ang) * _sorteio.randf_range(20.0, 70.0) + Vector2(-60.0, 0.0),
			_sorteio.randf_range(0.6, 1.1), _sorteio.randf_range(9.0, 16.0) * (0.7 + f * 0.3),
			Color(0.42, 0.40, 0.46, 0.55), 1.2, Tipo.FUMACA)


## Faíscas de impacto (o tiro bateu), saindo para o lado de [param normal].
func faiscas(pos: Vector2, normal: Vector2, cor: Color, quantas: int = 6) -> void:
	var base := normal.angle()
	for k in quantas:
		var ang := base + _sorteio.randf_range(-1.1, 1.1)
		_particula(pos, Vector2.from_angle(ang) * _sorteio.randf_range(160.0, 420.0),
			_sorteio.randf_range(0.1, 0.24), 2.0, cor.lerp(Arte.BRANCO, _sorteio.randf() * 0.5),
			6.0, Tipo.FAISCA)
	for k in int(quantas * 0.5):
		var ang := base + _sorteio.randf_range(-1.4, 1.4)
		_particula(pos, Vector2.from_angle(ang) * _sorteio.randf_range(60.0, 200.0),
			_sorteio.randf_range(0.15, 0.35), 3.0, cor, 4.0)


func anel(pos: Vector2, cor: Color, raio_ini: float, raio_fim: float, dur: float,
		largura: float = 4.0, cheio: bool = false) -> void:
	var a := Anel.new()
	a.pos = pos
	a.cor = cor
	a.raio_ini = raio_ini
	a.raio_fim = raio_fim
	a.dur = maxf(dur, 0.01)
	a.largura = largura
	a.cheio = cheio
	_aneis.append(a)


## Texto que sobe e some. Aceita fórmula ("HSO₄⁻").
func texto(pos: Vector2, txt: String, cor: Color, tam: int = 22, dur: float = 0.9,
		sobe: float = 70.0) -> void:
	var tx := Texto.new()
	tx.pos = pos
	tx.texto = txt
	tx.cor = cor
	tx.tam = tam
	tx.dur = dur
	tx.sobe = sobe
	_textos.append(tx)
	# Dois textos nascendo no mesmo lugar não se cobrem: o novo sobe um degrau.
	for outro in _textos:
		if outro != tx and outro.t < 0.25 and outro.pos.distance_to(tx.pos) < tam * 0.9:
			tx.pos.y = minf(tx.pos.y, outro.pos.y - tam * 1.05)


## Uma molécula de água (H₂O) que nasce de um encontro H⁺ + OH⁻.
func agua(pos: Vector2, vel: Vector2 = Vector2.ZERO, escala: float = 1.0) -> void:
	var m := Molecula.new()
	m.tipo = 0
	m.pos = pos
	m.vel = vel + Vector2(_sorteio.randf_range(-40.0, 40.0), _sorteio.randf_range(-90.0, -40.0))
	m.giro = _sorteio.randf() * TAU
	m.vel_giro = _sorteio.randf_range(-4.0, 4.0)
	m.dur = _sorteio.randf_range(0.8, 1.1)
	m.escala = escala
	_moleculas.append(m)


## Bolhas de CO₂ (o bicarbonato reagindo com ácido: H⁺ + HCO₃⁻ -> H₂O + CO₂).
func bolhas(pos: Vector2, quantas: int = 8, espalhar: float = 24.0) -> void:
	for k in quantas:
		_particula(pos + Vector2(_sorteio.randf_range(-espalhar, espalhar),
				_sorteio.randf_range(-espalhar, espalhar)),
			Vector2(_sorteio.randf_range(-30.0, 30.0), _sorteio.randf_range(-160.0, -60.0)),
			_sorteio.randf_range(0.5, 1.0), _sorteio.randf_range(3.0, 7.0),
			Color(0.88, 0.96, 1.0, 0.9), 0.8, Tipo.BOLHA)


## Rastro do motor e outras partículas avulsas.
func particula_avulsa(pos: Vector2, vel: Vector2, vida: float, tam: float, cor: Color,
		arrasto: float = 2.0, tipo: int = Tipo.QUADRADO) -> void:
	_particula(pos, vel, vida, tam, cor, arrasto, tipo)


func _particula(pos: Vector2, vel: Vector2, vida: float, tam: float, cor: Color,
		arrasto: float = 2.0, tipo: int = Tipo.QUADRADO) -> void:
	if _particulas.size() >= MAX_PARTICULAS:
		_particulas.remove_at(0)
	var p := Particula.new()
	p.pos = pos
	p.vel = vel
	p.vida = vida
	p.vida_max = vida
	p.tam = tam
	p.cor = cor
	p.arrasto = arrasto
	p.tipo = tipo
	_particulas.append(p)


# ─────────────────────────────────────────────
#  DESENHO
# ─────────────────────────────────────────────

func _draw() -> void:
	# Fumaça atrás de tudo.
	for p in _particulas:
		if p.tipo != Tipo.FUMACA:
			continue
		var t := 1.0 - p.vida / p.vida_max
		draw_circle(p.pos.round(), p.tam * (0.6 + t * 0.9), Color(p.cor, p.cor.a * (1.0 - t)))

	for a in _aneis:
		var t := a.t / a.dur
		var raio := lerpf(a.raio_ini, a.raio_fim, 1.0 - pow(1.0 - t, 3.0))
		var alfa := 1.0 - t * t
		if a.cheio:
			draw_circle(a.pos.round(), raio, Color(a.cor, a.cor.a * alfa))
		else:
			draw_arc(a.pos.round(), raio, 0.0, TAU, maxi(16, int(raio * 0.8)),
				Color(a.cor, a.cor.a * alfa), maxf(1.0, a.largura * (1.0 - t * 0.6)))

	for p in _particulas:
		var t := 1.0 - p.vida / p.vida_max
		match p.tipo:
			Tipo.QUADRADO:
				var lado := roundf(maxf(1.0, p.tam * (1.0 - t * 0.7)))
				draw_rect(Rect2((p.pos - Vector2(lado, lado) * 0.5).round(), Vector2(lado, lado)),
					Color(p.cor, p.cor.a * minf(1.0, (1.0 - t) * 1.6)))
			Tipo.FAISCA:
				var rabo := p.vel * 0.035
				draw_line(p.pos, p.pos - rabo, Color(p.cor, p.cor.a * (1.0 - t)), p.tam)
			Tipo.BOLHA:
				draw_arc(p.pos.round(), p.tam, 0.0, TAU, 12, Color(p.cor, p.cor.a * (1.0 - t)), 1.5)
				draw_rect(Rect2((p.pos + Vector2(-p.tam * 0.4, -p.tam * 0.45)).round(), Vector2(2, 2)),
					Color(1, 1, 1, 0.8 * (1.0 - t)))

	for m in _moleculas:
		var t := m.t / m.dur
		var alfa := 1.0 if t < 0.6 else 1.0 - (t - 0.6) / 0.4
		var escala := m.escala * (0.6 + minf(t * 4.0, 1.0) * 0.4)
		if m.tipo == 0:
			Arte.desenhar_agua(self, m.pos, escala, m.giro, alfa)
		else:
			Arte.desenhar_fosfato(self, m.pos, escala, m.giro, alfa)

	for tx in _textos:
		var t := tx.t / tx.dur
		var alfa := 1.0 if t < 0.65 else 1.0 - (t - 0.65) / 0.35
		# Nasce um pouco maior e assenta (o "pulo" do número).
		var pulo := 1.0 + maxf(0.0, 0.25 - t) * 1.4
		var tam := roundi(tx.tam * pulo)
		Arte.desenhar_texto(self, tx.pos.round(), tx.texto, tam, tx.cor, alfa)
