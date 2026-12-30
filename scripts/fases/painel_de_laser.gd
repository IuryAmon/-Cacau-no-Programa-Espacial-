class_name PainelDeLaser
extends ReferenceRect

# --- PAINEL DE LASER (TECLA E) ---
#
# A caixinha de parede com as quatro luzes vermelhas e o fio que sai dela.
# Quando a Cacau chega perto, a tecla E (□ no controle) aparece em cima da caixa
# e abre o puzzle: a mesma caixa vista de perto (scripts/puzzle_interruptor.gd).
# Resolvido o puzzle:
#   1. o laser para de machucar na hora;
#   2. as luzes passam de vermelho para verde, de baixo para cima;
#   3. a energia corre pelo fio, que vai ficando verde, enquanto o laser engasga;
#   4. ela chega ao emissor, o raio se corta e apaga. A passagem está livre.
# Dali em diante a caixa fica verde e a tecla não aparece mais.
#
# A caixa e o fio são os TILES pintados na camada Cenario. Quando a fase começa,
# os que estão DENTRO deste retângulo viram um desenho só, que sabe a distância
# de cada pixel até a caixa seguindo o fio: por isso a energia faz as curvas
# direito, qualquer que seja o caminho pintado.
#
# COMO EDITAR NO EDITOR
#   - Cubra com o retângulo a caixa e o fio inteiro, e mais nada de vermelho.
#   - "laser" é o LaserContinuo que ele apaga.
#   - "pergunta" é o que o puzzle pergunta. Para outro interruptor, duplique o
#     arquivo, troque os textos e arraste para cá (ver pergunta_do_interruptor.gd).
#   - "puzzle_cena" vazio faz o E liberar o laser direto, sem puzzle.
#   - Um buraco de um tile no meio do fio (o trecho atrás de um pilar) não
#     atrapalha: a energia passa por trás.
#   - "area_de_uso" é o tamanho da área em volta da caixa em que a tecla vale.
#   - Sensor/IconeInteragir é a tecla. A posição dela é a partir das luzes.
#   - Luz, LuzDoEmissor, Faiscas e os sons são nós da cena painel_de_laser.tscn.
#     O script só os põe no lugar: na caixa e na ponta do fio.

## O laser acabou de apagar.
signal liberou

const _BLOCO := preload("res://scripts/fases/bloco_que_quebra.gd")
const _COR := preload("res://shaders/fio_energia.gdshader")
const _BRILHO := preload("res://shaders/fio_energia_brilho.gdshader")

const MASCARA_PERSONAGENS := 1
## O quanto a energia "anda" entre uma luz da caixa e a próxima.
const PASSO_DA_LUZ := 20.0
const TEMPO_POR_LUZ := 0.05
const VERDE := Color(0.25, 1.0, 0.35)

## A camada em que a caixa e o fio estão pintados.
@export var camada: NodePath = ^"../Cenario"
## O LaserContinuo que ele apaga.
@export var laser: NodePath
## A tela que o E abre. Vazio, o E já libera o laser, sem puzzle.
@export var puzzle_cena: PackedScene
## O que a tela pergunta (um arquivo .tres).
@export var pergunta: PerguntaDoInterruptor
## Tamanho da área em volta da caixa em que a tecla E aparece e vale.
@export var area_de_uso: Vector2 = Vector2(56.0, 64.0)
## Velocidade da energia no fio, em pixels de arte por segundo.
@export_range(20.0, 1000.0, 10.0) var velocidade_da_energia: float = 240.0
## Tremor da câmera quando o laser apaga (0 = nenhum).
@export_range(0.0, 20.0, 0.1) var tremor_camera: float = 1.5
## Liberado, continua liberado depois de uma morte e quando ela sai e volta.
@export var persistir: bool = true

var liberado := false

## Até onde a energia chegou, e onde o fio acaba.
var _frente := -1.0
var _fim := 0.0
var _luzes := 0
## A Cacau, enquanto está em volta da caixa.
var _cacau: Node2D
## No desenho, em pixels de arte.
var _meio_das_luzes := Vector2.ZERO
var _ponta_do_fio := Vector2.ZERO
var _materiais: Array[ShaderMaterial] = []
var _laser: LaserContinuo
var _puzzle: CanvasLayer

@onready var _sensor: Area2D = $Sensor
@onready var _forma: CollisionShape2D = $Sensor/Colisao
@onready var _icone: IconeInteragir = $Sensor/IconeInteragir
@onready var _luz: LuzPontual = $Luz
@onready var _luz_do_emissor: LuzPontual = $LuzDoEmissor
@onready var _faiscas: CPUParticles2D = $Faiscas
@onready var _som_da_luz: AudioStreamPlayer2D = $SomDaLuz
@onready var _som_da_energia: AudioStreamPlayer2D = $SomDaEnergia
@onready var _som_liberado: AudioStreamPlayer2D = $SomLiberado


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icone.hide()
	# Adiado: a fase termina de montar tudo antes de os tiles virarem desenho.
	_montar.call_deferred()


func _montar() -> void:
	_laser = get_node_or_null(laser) as LaserContinuo
	var mapa := get_node_or_null(camada) as TileMapLayer
	if _laser == null or mapa == null:
		push_warning("%s: confira 'laser' e 'camada' no Inspetor." % name)
		return
	if not _desenhar_o_fio(mapa):
		push_warning("%s: não achei luzes vermelhas dentro do retângulo." % name)
		return

	var retangulo := RectangleShape2D.new()
	retangulo.size = area_de_uso
	_forma.shape = retangulo
	_sensor.collision_layer = 0
	_sensor.collision_mask = MASCARA_PERSONAGENS
	_sensor.monitorable = false

	if persistir and EstadoMundo.ja_feito(self):
		liberado = true
		_energia_em(_fim + 1000.0)
		_laser.desligar(false)
		_luz.cor = VERDE
		_luz_do_emissor.acesa = true
		return
	_energia_em(-1.0)
	if puzzle_cena:
		_puzzle = puzzle_cena.instantiate()
		if pergunta:
			_puzzle.pergunta = pergunta
		add_child(_puzzle)
		_puzzle.puzzle_resolvido.connect(liberar)
	_sensor.body_entered.connect(_ao_passar.bind(true))
	_sensor.body_exited.connect(_ao_passar.bind(false))


func _ao_passar(corpo: Node2D, entrou: bool) -> void:
	if corpo.is_in_group("player"):
		_cacau = corpo if entrou else null


func _process(_delta: float) -> void:
	# Morrendo ou tonta de um golpe, a Cacau não abre nada.
	var pode: bool = _cacau != null and _cacau.pode_se_mover and not liberado \
			and not Interacao.ocupada()
	# O pediu() por último: ele gasta o toque, e só pode gastar se vai usar.
	var usou := pode and Interacao.pediu()
	var mostrar := pode and not usou
	if mostrar != _icone.visible:
		_icone.visible = mostrar
		if mostrar:
			_icone.reiniciar()
	if usou:
		if _puzzle:
			_puzzle.abrir_puzzle()
		else:
			liberar()


# --- A SEQUÊNCIA ---

func liberar() -> void:
	if liberado:
		return
	liberado = true
	if persistir:
		EstadoMundo.marcar_feito(self)
	# O raio ainda leva um instante para sumir, e correr até ele já não mata.
	_laser.perigoso = false
	_laser.desligou.connect(_ao_apagar, CONNECT_ONE_SHOT)

	var seq := create_tween()
	for i in _luzes:
		seq.tween_callback(_acender_luz.bind(i))
		seq.tween_interval(TEMPO_POR_LUZ)
	var saida := _luzes * PASSO_DA_LUZ
	var viagem := (_fim - saida) / velocidade_da_energia
	seq.tween_callback(_som_da_energia.play)
	seq.tween_method(_energia_em, saida, _fim, viagem)
	# O laser engasga durante a viagem, para o corte cair na hora em que ela chega.
	seq.parallel().tween_callback(_laser.desligar).set_delay(
		maxf(0.0, viagem - LaserContinuo.ENGASGOS * LaserContinuo.TEMPO_DO_ENGASGO))
	seq.tween_callback(_chegou_no_emissor)
	# A cauda clara da energia ainda termina de passar.
	seq.tween_method(_energia_em, _fim, _fim + 60.0, 0.4)


func _acender_luz(i: int) -> void:
	_energia_em(i * PASSO_DA_LUZ)
	# Cada luz sobe um tom.
	_som_da_luz.pitch_scale = 0.9 * pow(2.0, i / 6.0)
	_som_da_luz.play()
	_luz.cor = Color(1.0, 0.15, 0.1).lerp(VERDE, (i + 1.0) / _luzes)
	_luz.energia += 0.05


func _chegou_no_emissor() -> void:
	_faiscas.restart()
	_luz_do_emissor.acesa = true


func _ao_apagar() -> void:
	_som_liberado.play()
	var camera := get_viewport().get_camera_2d()
	if tremor_camera > 0.0 and camera and camera.has_method("disparar_tremor") \
			and camera.shake_amount < tremor_camera:
		camera.disparar_tremor(tremor_camera)
	liberou.emit()


func _energia_em(ate: float) -> void:
	_frente = ate
	for material_do_fio in _materiais:
		material_do_fio.set_shader_parameter("frente", ate)


# --- O DESENHO ---

## Junta os tiles do retângulo numa imagem, mede o fio e troca os tiles por ela.
func _desenhar_o_fio(mapa: TileMapLayer) -> bool:
	var area := get_global_rect()
	var celulas: Array[Vector2i] = []
	for c in mapa.get_used_cells():
		if area.has_point(mapa.to_global(mapa.map_to_local(c))):
			celulas.append(c)
	if celulas.is_empty():
		return false

	var tam := mapa.tile_set.tile_size
	var caixa := Rect2i(celulas[0], Vector2i.ONE)
	for c in celulas:
		caixa = caixa.merge(Rect2i(c, Vector2i.ONE))
	var desenho := Image.create(caixa.size.x * tam.x, caixa.size.y * tam.y, false, Image.FORMAT_RGBA8)
	for c in celulas:
		desenho.blit_rect(
			_BLOCO.desenho_do_tile(mapa, c), Rect2i(Vector2i.ZERO, tam), (c - caixa.position) * tam)

	var limiares := _medir(desenho, _passagens(desenho, celulas, caixa, tam))
	if limiares == null:
		return false

	var canto := mapa.to_global(Vector2(caixa.position * tam))
	var textura := ImageTexture.create_from_image(desenho)
	var textura_dos_limiares := ImageTexture.create_from_image(limiares)
	for shader: Shader in [_COR, _BRILHO]:
		var pintura := ShaderMaterial.new()
		pintura.shader = shader
		pintura.set_shader_parameter("limiares", textura_dos_limiares)
		_materiais.append(pintura)
		var no := Sprite2D.new()
		no.name = "Fio" if shader == _COR else "Brilho"
		no.texture = textura
		no.centered = false
		no.material = pintura
		no.light_mask = mapa.light_mask
		no.modulate = mapa.modulate
		no.z_index = mapa.z_index
		add_child(no)
		no.global_position = canto
		no.scale = mapa.global_scale
	for c in celulas:
		mapa.erase_cell(c)

	var no_mundo := func(p: Vector2) -> Vector2: return canto + p * mapa.global_scale
	for no: Node2D in [_sensor, _luz, _som_da_luz, _som_da_energia]:
		no.global_position = no_mundo.call(_meio_das_luzes)
	for no: Node2D in [_luz_do_emissor, _faiscas, _som_liberado]:
		no.global_position = no_mundo.call(_ponta_do_fio)
	return true


## Por onde a energia pode passar: o que está pintado e, num buraco de um tile
## entre dois pedaços da mesma fileira, a continuação do pedaço da esquerda.
func _passagens(desenho: Image, celulas: Array[Vector2i], caixa: Rect2i, tam: Vector2i) -> Dictionary:
	var livres := {}
	for y in desenho.get_height():
		for x in desenho.get_width():
			if desenho.get_pixel(x, y).a > 0.1:
				livres[Vector2i(x, y)] = true
	for c in celulas:
		var vazio := c + Vector2i.RIGHT
		if vazio in celulas or not (vazio + Vector2i.RIGHT) in celulas:
			continue
		var canto := (vazio - caixa.position) * tam
		for y in tam.y:
			if livres.has(canto + Vector2i(-1, y)):
				for x in tam.x:
					livres[canto + Vector2i(x, y)] = true
	return livres


## A distância de cada pixel vermelho até a caixa, andando por dentro do fio. As
## luzes da caixa vêm antes, uma por degrau. Nulo se não há luz nenhuma.
func _medir(desenho: Image, livres: Dictionary) -> Image:
	var limiares := Image.create(desenho.get_width(), desenho.get_height(), false, Image.FORMAT_RF)
	limiares.fill(Color(-1.0, 0.0, 0.0))
	var fio := {}
	var das_luzes: Array[Vector2i] = []
	for p: Vector2i in livres:
		var cor := desenho.get_pixelv(p)
		if cor.a < 0.1 or cor.r < 0.15 or cor.r < cor.g * 1.5:
			continue
		if cor.r > 0.6:
			das_luzes.append(p)
		else:
			fio[p] = true
	if das_luzes.is_empty():
		return null

	# As luzes: fileiras seguidas são a mesma luz. A de baixo acende primeiro.
	das_luzes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y)
	var limites := Rect2i(das_luzes[0], Vector2i.ONE)
	var linha := das_luzes[0].y
	_luzes = 1
	for p in das_luzes:
		if linha - p.y > 1:
			_luzes += 1
		linha = p.y
		limites = limites.merge(Rect2i(p, Vector2i.ONE))
		limiares.set_pixelv(p, Color((_luzes - 1) * PASSO_DA_LUZ, 0.0, 0.0))
	_meio_das_luzes = Vector2(limites.position) + Vector2(limites.size) * 0.5
	_ponta_do_fio = _meio_das_luzes
	_fim = _luzes * PASSO_DA_LUZ
	if fio.is_empty():
		return limiares

	# O fio: sai dos pixels encostados na caixa e se espalha de vizinho em vizinho.
	var ate_a_caixa := func(p: Vector2i) -> int:
		return maxi(
			maxi(limites.position.x - p.x, p.x - limites.end.x + 1),
			maxi(limites.position.y - p.y, p.y - limites.end.y + 1))
	var perto := 1 << 30
	for p: Vector2i in fio:
		perto = mini(perto, ate_a_caixa.call(p))
	var distancia := {}
	var fila: Array[Vector2i] = []
	for p: Vector2i in fio:
		if ate_a_caixa.call(p) == perto:
			distancia[p] = 0
			fila.append(p)
	var i := 0
	while i < fila.size():
		var p := fila[i]
		i += 1
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var v := p + Vector2i(dx, dy)
				# De volta para dentro da caixa a energia não vai.
				if livres.has(v) and not distancia.has(v) and ate_a_caixa.call(v) >= perto:
					distancia[v] = distancia[p] + 1
					fila.append(v)

	var saida := _luzes * PASSO_DA_LUZ
	for p: Vector2i in fio:
		if distancia.has(p):
			limiares.set_pixelv(p, Color(saida + distancia[p], 0.0, 0.0))
			_fim = maxf(_fim, saida + distancia[p])
	var soma := Vector2.ZERO
	var quantos := 0
	for p: Vector2i in fio:
		if distancia.has(p) and saida + distancia[p] > _fim - 4.0:
			soma += Vector2(p)
			quantos += 1
	_ponta_do_fio = soma / quantos
	return limiares
