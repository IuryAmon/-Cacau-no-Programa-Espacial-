extends Node

# --- OS SONS DA FASE DA NAVE ---
#
# Sons de fliperama, SINTETIZADOS aqui do zero (como os do morcego e os do
# compressor), só que em memória: nascem na primeira vez que a fase abre e
# ficam guardados (static) para as tentativas seguintes. Nada a importar.
#
# Duas matérias-primas, como nos outros geradores do projeto:
#   * um TOM: onda (quadrada, seno, triângulo) cuja nota escorrega no tempo;
#   * um SOPRO: ruído num filtro cuja abertura também escorrega.
# Uma explosão é um sopro que fecha com uma pancada grave por baixo; o "bloop"
# da água é um seno que sobe depressa; o tiro é uma quadrada que despenca.
#
# Muitos sons ao mesmo tempo (vinte tiros por segundo, explosões em cadeia)
# passam por uma fila de tocadores: cada som tem um intervalo mínimo entre
# duas vezes (INTERVALO) para não virar ruído, e o mais antigo cede a vez.

const TAXA := 22050
const TOCADORES := 14

## Volume de cada som (dB) no tocador.
const VOLUMES := {
	"tiro_oh": -17.0,
	"tiro_h": -18.0,
	"agua": -9.0,
	"neutraliza": -8.0,
	"neutraliza_grande": -6.0,
	"desvio": -15.0,
	"respingo_neutralizado": -16.0,
	"dano": -5.0,
	"escudo": -8.0,
	"coleta": -10.0,
	"powerup": -7.0,
	"bomba": -3.0,
	"alerta": -9.0,
	"chefe_acerto": -16.0,
	"chefe_perde_h": -4.0,
	"chefe_protona": -12.0,
	"explosao_grande": -2.0,
	"fosfato": -9.0,
	"setor": -8.0,
	"respingo": -22.0,
	"vitoria": -6.0,
}

## Intervalo mínimo (s) entre duas vezes do mesmo som.
const INTERVALO := {
	"tiro_oh": 0.055,
	"tiro_h": 0.055,
	"agua": 0.03,
	"desvio": 0.06,
	"respingo": 0.07,
	"chefe_acerto": 0.06,
	"respingo_neutralizado": 0.05,
}

static var _sons: Dictionary = {}

var _tocadores: Array[AudioStreamPlayer] = []
var _proximo: int = 0
var _ultima_vez: Dictionary = {}
var _sorteio := RandomNumberGenerator.new()


func _ready() -> void:
	_sorteio.seed = 8301
	if _sons.is_empty():
		_gerar_todos()
	for i in TOCADORES:
		var tocador := AudioStreamPlayer.new()
		tocador.name = "Tocador%d" % i
		add_child(tocador)
		_tocadores.append(tocador)


## Toca o som [param nome]. [param altura] muda a nota (1 = a original), e
## [param volume_extra] soma dB ao volume de tabela.
func tocar(nome: String, altura: float = 1.0, volume_extra: float = 0.0) -> void:
	var som: AudioStream = _sons.get(nome)
	if som == null:
		return
	var agora := Time.get_ticks_msec() / 1000.0
	var minimo: float = INTERVALO.get(nome, 0.0)
	if minimo > 0.0 and agora - float(_ultima_vez.get(nome, -10.0)) < minimo:
		return
	_ultima_vez[nome] = agora

	var tocador := _tocadores[_proximo]
	_proximo = (_proximo + 1) % _tocadores.size()
	tocador.stop()
	tocador.stream = som
	tocador.pitch_scale = clampf(altura, 0.25, 4.0)
	tocador.volume_db = float(VOLUMES.get(nome, -10.0)) + volume_extra
	tocador.play()


static func tem(nome: String) -> bool:
	return _sons.has(nome)


# ─────────────────────────────────────────────
#  OS SONS
# ─────────────────────────────────────────────

func _gerar_todos() -> void:
	# OH⁻: quadrada que despenca, um tico grave e encorpada.
	_sons["tiro_oh"] = _wav(_mix([
		_tom(0.09, [[0.0, 980.0], [1.0, 360.0]], "quadrada", 0.55, 0.002, 0.4, 0.5),
		_sopro(0.03, [[0.0, 6000.0], [1.0, 2500.0]], 0.25),
	]))
	# H⁺: um próton sozinho, fino e agudo.
	_sons["tiro_h"] = _wav(_mix([
		_tom(0.07, [[0.0, 1750.0], [1.0, 760.0]], "quadrada", 0.5, 0.002, 0.35, 0.25),
		_sopro(0.02, [[0.0, 8000.0], [1.0, 4000.0]], 0.2),
	]))
	# H⁺ + OH⁻ -> H₂O: o "bloop" de uma gota. É o som do acerto certo.
	_sons["agua"] = _wav(_mix([
		_tom(0.13, [[0.0, 330.0], [0.55, 980.0], [1.0, 1150.0]], "seno", 0.9, 0.003, 0.55),
		_tom(0.03, [[0.0, 2300.0], [1.0, 1900.0]], "seno", 0.25, 0.001, 0.4),
	]))
	# Molécula neutralizada: estouro curto com pancada grave.
	_sons["neutraliza"] = _wav(_mix([
		_sopro(0.32, [[0.0, 5200.0], [1.0, 250.0]], 0.75),
		_tom(0.22, [[0.0, 170.0], [1.0, 48.0]], "seno", 0.9, 0.002, 0.3),
		_tom(0.06, [[0.0, 1300.0], [1.0, 500.0]], "quadrada", 0.25, 0.001, 0.4, 0.5),
	]))
	_sons["neutraliza_grande"] = _wav(_mix([
		_sopro(0.62, [[0.0, 6000.0], [0.3, 1500.0], [1.0, 160.0]], 0.85),
		_tom(0.45, [[0.0, 130.0], [1.0, 36.0]], "seno", 1.0, 0.002, 0.35),
		_estalos(0.5, 22, 0.35),
	]))
	# Tiro que não reagiu: um "tim" de metal.
	_sons["desvio"] = _wav(_mix([
		_tom(0.12, [[0.0, 2650.0], [1.0, 2550.0]], "seno", 0.6, 0.001, 0.18),
		_tom(0.10, [[0.0, 3950.0], [1.0, 3850.0]], "seno", 0.35, 0.001, 0.15),
		_sopro(0.02, [[0.0, 7000.0], [1.0, 5000.0]], 0.2),
	]))
	_sons["respingo_neutralizado"] = _wav(_mix([
		_tom(0.07, [[0.0, 620.0], [1.0, 1300.0]], "seno", 0.6, 0.002, 0.45),
	]))
	# A nave levou dano.
	_sons["dano"] = _wav(_mix([
		_sopro(0.32, [[0.0, 3200.0], [1.0, 400.0]], 0.8),
		_tom(0.26, [[0.0, 230.0], [1.0, 80.0]], "quadrada", 0.55, 0.002, 0.45, 0.5),
	]))
	# O tampão segurou o golpe: "bwong".
	_sons["escudo"] = _wav(_mix([
		_tom(0.30, [[0.0, 520.0], [0.25, 300.0], [1.0, 260.0]], "triangulo", 0.8, 0.002, 0.5),
		_tom(0.22, [[0.0, 1040.0], [1.0, 600.0]], "seno", 0.25, 0.002, 0.4),
	]))
	# Item e fosfato.
	_sons["coleta"] = _wav(_arpejo([1046.5, 1318.5, 1568.0], 0.05, "quadrada", 0.42))
	_sons["powerup"] = _wav(_arpejo([523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0], 0.055,
		"quadrada", 0.42, 0.18))
	_sons["fosfato"] = _wav(_mix([
		_tom(0.22, [[0.0, 1318.5], [1.0, 1318.5]], "seno", 0.55, 0.002, 0.4),
		_atrasar(_tom(0.3, [[0.0, 1760.0], [1.0, 1760.0]], "seno", 0.5, 0.002, 0.45), 0.06),
	]))
	# Bicarbonato: o chiado da efervescência que cresce e a pancada da onda.
	_sons["bomba"] = _wav(_mix([
		_sopro(0.9, [[0.0, 300.0], [0.35, 6500.0], [1.0, 900.0]], 0.75,
			[[0.0, 0.0], [0.15, 1.0], [1.0, 0.0]]),
		_tom(0.6, [[0.0, 110.0], [1.0, 32.0]], "seno", 1.0, 0.004, 0.4),
		_estalos(0.9, 60, 0.3),
	]))
	# Sirene do chefe: duas notas alternando.
	var sirene := PackedFloat32Array()
	for i in 4:
		sirene.append_array(_tom(0.16, [[0.0, 660.0 if i % 2 == 0 else 880.0],
			[1.0, 660.0 if i % 2 == 0 else 880.0]], "quadrada", 0.45, 0.004, 0.0, 0.5))
	_sons["alerta"] = _wav(sirene)
	_sons["chefe_acerto"] = _wav(_mix([
		_tom(0.06, [[0.0, 520.0], [1.0, 300.0]], "triangulo", 0.6, 0.001, 0.4),
		_sopro(0.04, [[0.0, 4000.0], [1.0, 1500.0]], 0.3),
	]))
	_sons["chefe_perde_h"] = _wav(_mix([
		_sopro(0.75, [[0.0, 6500.0], [0.4, 1200.0], [1.0, 150.0]], 0.9),
		_tom(0.55, [[0.0, 120.0], [1.0, 30.0]], "seno", 1.0, 0.002, 0.35),
		_atrasar(_tom(0.18, [[0.0, 300.0], [0.6, 900.0], [1.0, 1000.0]], "seno", 0.6, 0.003, 0.5), 0.12),
		_estalos(0.6, 30, 0.35),
	]))
	# H⁺ no fosfato: ele aceita o próton de volta (um "tlic" subindo).
	_sons["chefe_protona"] = _wav(_mix([
		_tom(0.09, [[0.0, 700.0], [1.0, 1400.0]], "quadrada", 0.35, 0.002, 0.4, 0.3),
	]))
	_sons["explosao_grande"] = _wav(_mix([
		_sopro(1.4, [[0.0, 7000.0], [0.25, 2000.0], [1.0, 90.0]], 1.0),
		_tom(1.1, [[0.0, 95.0], [1.0, 26.0]], "seno", 1.0, 0.003, 0.3),
		_estalos(1.2, 70, 0.4),
	]))
	# Troca de setor: um "vuuum" que sobe e desce.
	_sons["setor"] = _wav(_mix([
		_sopro(0.8, [[0.0, 400.0], [0.5, 5000.0], [1.0, 700.0]], 0.6,
			[[0.0, 0.0], [0.45, 1.0], [1.0, 0.0]]),
		_tom(0.8, [[0.0, 220.0], [0.5, 440.0], [1.0, 330.0]], "triangulo", 0.3, 0.05, 0.0),
	]))
	# A molécula cuspiu um respingo.
	_sons["respingo"] = _wav(_mix([
		_tom(0.06, [[0.0, 420.0], [1.0, 260.0]], "seno", 0.6, 0.002, 0.4),
		_sopro(0.05, [[0.0, 2500.0], [1.0, 900.0]], 0.3),
	]))
	_sons["vitoria"] = _wav(_arpejo([523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.5],
		0.09, "quadrada", 0.4, 0.45))


# ─────────────────────────────────────────────
#  MATÉRIAS-PRIMAS
# ─────────────────────────────────────────────

## Onda de [param dur] s com a nota passando pelos pontos [t, hz] (t de 0 a 1).
## Envelope: sobe em [param ataque] s e cai com a curva [param queda] (0 =
## reto até o fim, 1 = cai logo).
func _tom(dur: float, notas: Array, forma: String, vol: float, ataque: float,
		queda: float, ciclo: float = 0.5) -> PackedFloat32Array:
	var n := int(dur * TAXA)
	var som := PackedFloat32Array()
	som.resize(n)
	var fase := 0.0
	for i in n:
		var t := float(i) / float(maxi(n - 1, 1))
		var hz := _curva(notas, t)
		fase = fmod(fase + hz / TAXA, 1.0)
		var s := 0.0
		match forma:
			"seno":
				s = sin(fase * TAU)
			"quadrada":
				s = 1.0 if fase < ciclo else -1.0
			"triangulo":
				s = 4.0 * absf(fase - 0.5) - 1.0
			_:
				s = fase * 2.0 - 1.0
		som[i] = s * vol * _envelope(float(i) / TAXA, dur, ataque, queda)
	return som


## Ruído branco num passa-baixa cuja abertura passa pelos pontos [t, hz].
func _sopro(dur: float, aberturas: Array, vol: float, forma_vol: Array = []) -> PackedFloat32Array:
	var n := int(dur * TAXA)
	var som := PackedFloat32Array()
	som.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / float(maxi(n - 1, 1))
		var corte := _curva(aberturas, t)
		var a := clampf(1.0 - exp(-TAU * corte / TAXA), 0.0, 1.0)
		y += a * (_sorteio.randf_range(-1.0, 1.0) - y)
		var env := _curva(forma_vol, t) if not forma_vol.is_empty() \
			else _envelope(float(i) / TAXA, dur, 0.003, 0.55)
		som[i] = y * vol * env * 1.6
	return som


## Estalinhos soltos (as bolhas da efervescência, os pedaços voando).
func _estalos(dur: float, quantos: int, vol: float) -> PackedFloat32Array:
	var n := int(dur * TAXA)
	var som := PackedFloat32Array()
	som.resize(n)
	for k in quantos:
		var inicio := _sorteio.randi_range(0, maxi(n - 200, 1))
		var largura := _sorteio.randi_range(40, 160)
		var forca := _sorteio.randf_range(0.3, 1.0) * vol * (1.0 - float(inicio) / n)
		for j in largura:
			if inicio + j >= n:
				break
			som[inicio + j] += _sorteio.randf_range(-1.0, 1.0) * forca * (1.0 - float(j) / largura)
	return som


func _arpejo(notas: Array, passo: float, forma: String, vol: float,
		cauda: float = 0.08) -> PackedFloat32Array:
	var partes: Array = []
	for i in notas.size():
		var dur := passo + (cauda if i == notas.size() - 1 else passo * 0.6)
		partes.append(_atrasar(_tom(dur, [[0.0, notas[i]], [1.0, notas[i]]], forma, vol, 0.002,
			0.5, 0.35), passo * i))
	return _mix(partes)


func _atrasar(som: PackedFloat32Array, segundos: float) -> PackedFloat32Array:
	var saida := PackedFloat32Array()
	saida.resize(int(segundos * TAXA))
	saida.append_array(som)
	return saida


func _mix(partes: Array) -> PackedFloat32Array:
	var n := 0
	for parte: PackedFloat32Array in partes:
		n = maxi(n, parte.size())
	var saida := PackedFloat32Array()
	saida.resize(n)
	for parte: PackedFloat32Array in partes:
		for i in parte.size():
			saida[i] += parte[i]
	return saida


func _envelope(t: float, dur: float, ataque: float, queda: float) -> float:
	var subida := clampf(t / maxf(ataque, 0.0001), 0.0, 1.0)
	var resto := clampf(t / maxf(dur, 0.0001), 0.0, 1.0)
	var descida := pow(1.0 - resto, queda * 5.0)
	# Os últimos milissegundos sempre zeram: nada de estalo no fim.
	var fim := clampf((dur - t) / 0.004, 0.0, 1.0)
	return subida * descida * fim


## Valor da curva [[t, v], ...] em t (interpolação reta entre os pontos).
func _curva(pontos: Array, t: float) -> float:
	if pontos.is_empty():
		return 1.0
	if t <= pontos[0][0]:
		return pontos[0][1]
	for i in range(1, pontos.size()):
		if t <= pontos[i][0]:
			var a: Array = pontos[i - 1]
			var b: Array = pontos[i]
			var u: float = (t - a[0]) / maxf(b[0] - a[0], 0.0001)
			return lerpf(a[1], b[1], u)
	return pontos[pontos.size() - 1][1]


## PCM de 16 bits, normalizado para o pico 0,8.
func _wav(som: PackedFloat32Array) -> AudioStreamWAV:
	var pico := 0.0001
	for s in som:
		pico = maxf(pico, absf(s))
	var ganho := 0.8 / pico
	var bytes := PackedByteArray()
	bytes.resize(som.size() * 2)
	for i in som.size():
		bytes.encode_s16(i * 2, int(clampf(som[i] * ganho, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = TAXA
	wav.stereo = false
	wav.data = bytes
	return wav
