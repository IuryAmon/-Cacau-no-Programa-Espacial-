@tool
class_name CorrenteVapor
extends Area2D

# --- CORRENTE DE VAPOR (Torre de Gases) ---
#
# Um trecho da torre onde o vento de vapor empurra a personagem, ora para um
# lado, ora para o outro, como no Blasphemous: a rajada a favor alonga o pulo, a
# contrária encurta, e o jogo é esperar a certa.
#
#   NO AR     o vento leva com toda a força ("empuxo").
#   NO CHÃO   parada, ela se segura; andando, sente só uma parte ("no_chao").
#             É o que deixa esperar a rajada sem ser varrida da plataforma.
#
# O CICLO: sopra "tempo_soprando" segundos para um lado, leva "tempo_virada"
# para virar (perde força, para um instante e cresce do outro lado) e sopra para
# o outro. O ventilador (um AlvoBumerangue) desliga a corrente.
#
# QUEM MOSTRA O VENTO são só os riscos de vapor, desenhados aqui: eles correm
# para onde o vento sopra, com a cauda para trás, e a força deles É a do
# empurrão. Na virada encurtam até virar poeira parada, e saem para o outro lado.
# Nas beiradas da área eles somem aos poucos, então ela não tem contorno.
#
# O SOM acompanha: o volume e o tom sobem e descem com a força do vento, e ele
# vem do lado de onde o vento sopra. O sounds/vento_continuo.ogg saiu do
# vento.mp3: as duas rajadas dele, niveladas e emendadas em laço, porque o
# original tem uma pausa no meio e sopraria fora de hora.
#
# COMO EDITAR NO EDITOR:
#   tamanho    -> até onde o vento sopra (no jogo a área não aparece; aqui ela é
#                 o retângulo da Colisao)
#   empuxo     -> força em px/s (a Cacau anda a 350)
#   direcao    -> para que lado ele sopra primeiro
#   alternar   -> desligado, sopra sempre para o mesmo lado
#   atraso     -> adianta o ciclo: serve para dois ventos não virarem juntos
#   volume_db, alcance_som -> o som (grupo Som)

const CENA := "res://scenes/fases/componentes/corrente_vapor.tscn"
const SOM := preload("res://sounds/vento_continuo.ogg")

## O lado de um pixel da arte (os tiles da torre estão em escala 2).
const PIXEL := 2.0
## Quanto dos riscos passa na frente da Cacau (o resto, atrás).
const NA_FRENTE := 0.22
## Quanto antes da beirada da área os riscos começam a sumir (px).
const SUMIR := Vector2(110, 46)
## Os riscos correm mais que o empurrão: é o vento, e não a Cacau.
const RAPIDEZ_DO_RISCO := 2.3
## Cada risco é feito de pedaços deste comprimento (px).
const PEDACO := 6.0
## Segundos até o vento morrer quando é desligado.
const TEMPO_DE_MORRER := 0.9
## Quanto do som sobra na calmaria da virada.
const SOM_NA_CALMARIA := 0.08
## O tom do vento quase parado (com toda a força é 1).
const TOM_NA_CALMARIA := 0.82
## Quanto o som vem de lado, do lado de onde o vento sopra (px).
const DE_LADO := 90.0

@export var tamanho: Vector2 = Vector2(400, 200):
	set(valor):
		tamanho = valor
		if is_inside_tree():
			_aplicar_tamanho()
## Força no ar, em px/s (a Cacau anda a 350).
@export var empuxo: float = 280.0
## Quanto da força ela sente andando no chão. Parada no chão ela não sai do
## lugar.
@export_range(0.0, 1.0, 0.05) var no_chao: float = 0.3
## Para que lado o vento sopra primeiro.
@export_enum("Direita:1", "Esquerda:-1") var direcao: int = 1

@export_group("Ritmo")
## Ligado, o vento troca de lado de tempos em tempos.
@export var alternar: bool = true
## Quanto tempo sopra para cada lado.
@export_range(0.5, 20.0, 0.1, "suffix:s") var tempo_soprando: float = 2.6
## Quanto leva para virar de um lado para o outro, com uma calmaria no meio.
@export_range(0.2, 6.0, 0.1, "suffix:s") var tempo_virada: float = 1.3
## Em que ponto do ciclo ele começa.
@export_range(0.0, 20.0, 0.1, "suffix:s") var atraso: float = 0.0

@export_group("Som")
@export_range(-40.0, 18.0, 0.5, "suffix:dB") var volume_db: float = 6.0
## Até que distância da área ainda se ouve o vento.
@export_range(50.0, 3000.0, 10.0, "suffix:px") var alcance_som: float = 520.0

@export_group("Desenho")
@export var cor: Color = Color(0.86, 0.92, 0.97)
## Quantos riscos a cada 100 x 100 px.
@export_range(0.2, 6.0, 0.1) var densidade: float = 2.2:
	set(valor):
		densidade = valor
		if is_inside_tree():
			_sortear()

var ativa: bool = true
var _jogador: CharacterBody2D = null
var _tempo := 0.0
## O que sobra do vento depois de desligado (1 = tudo, 0 = morreu).
var _folego := 1.0
## Um risco cada: {"x", "y" (do canto da área), "passo", "longo", "alfa",
## "fase", "onda", "grosso", "frente"}.
var _riscos: Array[Dictionary] = []
var _atras: Node2D
var _frente: Node2D
var _som: AudioStreamPlayer2D

@onready var _colisao: CollisionShape2D = $Colisao


static func criar(pai: Node, nome: String, centro: Vector2, config: Dictionary = {}) -> CorrenteVapor:
	var corrente: CorrenteVapor = load(CENA).instantiate()
	corrente.name = nome
	corrente.position = centro
	for chave in config:
		corrente.set(chave, config[chave])
	Blockout.adicionar(pai, corrente)
	return corrente


func _ready() -> void:
	# O vapor não escurece com a luz da torre: ele é o aviso.
	var sem_luz := CanvasItemMaterial.new()
	sem_luz.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_atras = _camada("Atras", 0, sem_luz)
	_atras.draw.connect(_desenhar.bind(false))
	# A Cacau anda em z_index 2 nas fases.
	_frente = _camada("Frente", 3, sem_luz)
	_frente.draw.connect(_desenhar.bind(true))
	_aplicar_tamanho()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_som = AudioStreamPlayer2D.new()
	_som.name = "Som"
	_som.stream = SOM
	_som.max_distance = alcance_som
	_som.panning_strength = 2.0
	_som.volume_linear = 0.0
	add_child(_som, false, Node.INTERNAL_MODE_BACK)
	# Cada vento começa num ponto do laço: dois juntos não soam iguais.
	_som.play(randf() * SOM.get_length())


func _camada(nome: String, z: int, material_dela: Material) -> Node2D:
	var no := Node2D.new()
	no.name = nome
	no.z_index = z
	no.material = material_dela
	add_child(no, false, Node.INTERNAL_MODE_BACK)
	return no


func _aplicar_tamanho() -> void:
	if _colisao and _colisao.shape is RectangleShape2D:
		(_colisao.shape as RectangleShape2D).size = tamanho
	_sortear()


# --- O VENTO ---

## A força agora: 1 = tudo para a direita, -1 = tudo para a esquerda, 0 =
## calmaria.
func forca() -> float:
	if not alternar:
		return direcao * _folego
	var volta := tempo_soprando + tempo_virada
	var t := _tempo + atraso
	var lado := float(direcao) if posmod(floori(t / volta), 2) == 0 else -float(direcao)
	var virando := (fposmod(t, volta) - tempo_soprando) / tempo_virada
	if virando <= 0.0:
		return lado * _folego
	# Perde força, para, cresce para o outro lado.
	return lado * (1.0 - smoothstep(0.0, 0.42, virando) - smoothstep(0.58, 1.0, virando)) * _folego


func _physics_process(delta: float) -> void:
	_tempo += delta
	if not ativa:
		_folego = move_toward(_folego, 0.0, delta / TEMPO_DE_MORRER)
		if _folego <= 0.0:
			set_physics_process(false)
			set_process(false)
			if _som:
				_som.stop()
			_atras.queue_redraw()
			_frente.queue_redraw()
	elif not Engine.is_editor_hint():
		_empurrar(delta)
	if _som:
		_soprar_o_som()


## O som segue a força do vento e fica no ponto da área mais perto de quem ouve
## (o meio da tela): lá dentro ele soa cheio, e some conforme ela se afasta.
func _soprar_o_som() -> void:
	var vento := forca()
	var rigor := absf(vento)
	_som.volume_linear = db_to_linear(volume_db) * maxf(pow(rigor, 1.4), SOM_NA_CALMARIA * _folego)
	_som.pitch_scale = lerpf(TOM_NA_CALMARIA, 1.0, rigor)
	var ouvido := get_canvas_transform().affine_inverse() * (get_viewport_rect().size * 0.5)
	var perto := to_local(ouvido).clamp(-tamanho * 0.5, tamanho * 0.5)
	_som.position = perto + Vector2(-vento * DE_LADO, 0.0)

## O empurrão vai direto na posição: o player reescreve velocity.x pelo input a
## cada quadro. Com colisão, para o vento não enfiar a Cacau na parede.
func _empurrar(delta: float) -> void:
	if not is_instance_valid(_jogador) or _jogador.animacao_controlada_externamente or ModoDev.voando:
		return
	var passo := forca() * empuxo * delta
	if _jogador.is_on_floor():
		if absf(_jogador.velocity.x) < 1.0:
			return
		passo *= no_chao
	_jogador.move_and_collide(Vector2(passo, 0.0))


## Para de vez: deixa de empurrar na hora, e os riscos morrem aos poucos.
func desligar() -> void:
	ativa = false


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_jogador = body as CharacterBody2D


func _on_body_exited(body: Node2D) -> void:
	if body == _jogador:
		_jogador = null


# --- OS RISCOS DE VAPOR ---

func _sortear() -> void:
	_riscos.clear()
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash(tamanho)
	var quantos := maxi(roundi(tamanho.x * tamanho.y / 10000.0 * densidade), 4)
	for i in quantos:
		# Poucos compridos e fortes, muitos curtos e apagados: é o que dá fundo.
		var perto := pow(sorte.randf(), 2.2)
		_riscos.append({
			"x": sorte.randf() * tamanho.x,
			# Um por fileira, com folga: o sorteio puro amontoa e deixa buracos.
			"y": (i + sorte.randf()) / quantos * tamanho.y,
			"passo": lerpf(0.65, 1.35, perto) * sorte.randf_range(0.9, 1.1),
			"longo": lerpf(26.0, 120.0, perto),
			"alfa": lerpf(0.16, 0.6, perto),
			"fase": sorte.randf() * TAU,
			"onda": sorte.randf_range(2.0, 7.0),
			"grosso": PIXEL * (2.0 if perto > 0.72 else 1.0),
			"frente": sorte.randf() < NA_FRENTE,
		})


func _process(delta: float) -> void:
	# Fora da tela não há o que mover.
	var na_tela := get_global_transform_with_canvas() * Rect2(-tamanho * 0.5, tamanho)
	if not Engine.is_editor_hint() and not get_viewport_rect().intersects(na_tela):
		return
	var andar := forca() * empuxo * RAPIDEZ_DO_RISCO * delta
	for risco in _riscos:
		risco["x"] = fposmod(risco["x"] + andar * risco["passo"], tamanho.x)
	_atras.queue_redraw()
	_frente.queue_redraw()


func _desenhar(da_frente: bool) -> void:
	if _folego <= 0.0:
		return
	var folha := _frente if da_frente else _atras
	var vento := forca()
	var rigor := absf(vento)
	var lado := signf(vento)
	for risco in _riscos:
		if risco["frente"] != da_frente:
			continue
		var pedacos := maxi(roundi(risco["longo"] * rigor / PEDACO), 1)
		# Na calmaria é poeira: um ponto apagado, boiando no lugar.
		var alfa: float = risco["alfa"] * lerpf(0.45, 1.0, rigor) * _folego
		for i in pedacos:
			var x: float = risco["x"] - lado * i * PEDACO
			var y: float = risco["y"] + sin(x * 0.021 + _tempo * 1.4 + risco["fase"]) * risco["onda"]
			var some := _some_na_beirada(x, y)
			if some <= 0.0:
				continue
			var tinta := cor
			tinta.a = alfa * some * (1.0 - float(i) / pedacos)
			var largura := PEDACO if pedacos > 1 else PIXEL
			var canto := Vector2(x, snappedf(y, PIXEL)) - tamanho * 0.5
			folha.draw_rect(Rect2(canto, Vector2(largura, risco["grosso"])), tinta)


## De 1 (no meio da área) a 0 (na beirada, ou fora dela).
func _some_na_beirada(x: float, y: float) -> float:
	var margem := SUMIR.min(tamanho * 0.3)
	return smoothstep(0.0, margem.x, minf(x, tamanho.x - x)) * smoothstep(0.0, margem.y, minf(y, tamanho.y - y))
