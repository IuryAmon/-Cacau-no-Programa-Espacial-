extends CanvasLayer

# --- PUZZLE DO INTERRUPTOR (A CAIXINHA DE QUATRO LUZES VISTA DE PERTO) ---
#
# Cada luz tem uma fórmula ao lado, e a Cacau acende só as que respondem à
# pergunta do visor. Um clique acende ou apaga, quantas vezes ela quiser. A tela
# não diz o que está errado e não tem botão de confirmar: quando as luzes acesas
# são exatamente as certas, os fios delas ficam verdes, a caixa pulsa e, depois
# de "espera_ao_resolver", a tela fecha e sai o sinal puzzle_resolvido.
#
# Esc ou E fecham sem resolver. No controle, o cursor da tela anda de fileira em
# fileira (ver cursor_virtual.gd).
#
# COMO EDITAR NO EDITOR
#   - F6 nesta cena abre a tela sozinha, para ver a arte sem ir até a torre.
#   - A pergunta e as fórmulas são um arquivo à parte: ver
#     scripts/pergunta_do_interruptor.gd.
#   - Cada peça é um nó, com a PNG dela em assets/fase nitrogenio/interruptor/.
#     A caixa e o pulso estão aqui. A plaquinha, a luz e o fio estão em
#     scenes/ui/fileira_do_interruptor.tscn, uma vez só para as quatro fileiras.
#
# Quem abre a tela e ouve o sinal é o PainelDeLaser (painel_de_laser.gd).

## As luzes ficaram como a pergunta pede. Sai com a tela já fechada.
signal puzzle_resolvido

const LetraDePixel := preload("res://scripts/ui/letra_de_pixel.gd")
const Fileira := preload("res://scripts/ui/fileira_do_interruptor.gd")

## O pixel da arte, na tela.
const PIXEL := 3.0
## O que a última luz leva para acender (os quadros dela). O pulso vem depois.
const TEMPO_DE_ACENDER := 0.15
## Cada quadro do pulso verde.
const TEMPO_DO_PULSO := 0.12

@export var pergunta: PerguntaDoInterruptor
## Da última luz certa até a tela fechar.
@export_range(0.0, 3.0, 0.05, "suffix:s") var espera_ao_resolver: float = 0.6

## Acertou, e a tela está para fechar: teclas e cliques já não valem.
var _acertou := false
var _aberto_no_quadro := -1
var _sequencia: Tween
var _fileiras: Array[Fileira] = []

@onready var _painel: Control = $RootControl/Painel
@onready var _lugar_do_painel: Vector2 = _painel.position
@onready var _pulso: Sprite2D = $RootControl/Painel/Pulso
@onready var _titulo: RichTextLabel = $RootControl/Painel/Titulo
@onready var _som_da_luz: AudioStreamPlayer = $SomDaLuz
@onready var _som_de_sucesso: AudioStreamPlayer = $SomDeSucesso


func _ready() -> void:
	hide()
	_fileiras.assign($RootControl/Painel/Fileiras.get_children())
	LetraDePixel.escrever(_titulo, pergunta.pergunta)
	if pergunta.todas().size() != _fileiras.size():
		push_warning("%s: a pergunta tem de ter %d fórmulas, contando as certas e as erradas."
			% [pergunta.resource_path, _fileiras.size()])
	add_to_group(CursorVirtual.GRUPO)
	Controle.rotular($RootControl/Instrucoes, $RootControl/Instrucoes.text, 2.0)
	if get_tree().current_scene == self:
		abrir_puzzle.call_deferred()


# --- ABRIR E FECHAR ---

## Abre com as luzes apagadas e as fórmulas numa ordem sorteada.
func abrir_puzzle() -> void:
	_aberto_no_quadro = Engine.get_process_frames()
	show()
	Interacao.marcar_tela_aberta(self, true)
	_segurar_a_cacau(true)
	var formulas := Array(pergunta.todas())
	formulas.shuffle()
	for i in _fileiras.size():
		_fileiras[i].escrever(formulas[i] if i < formulas.size() else "")
	# A caixa sobe os últimos pixels até o lugar dela.
	var seq := _nova_sequencia()
	for falta: int in [5, 2, 1, 0]:
		seq.tween_callback(_painel.set_position.bind(_lugar_do_painel + Vector2(0.0, falta * PIXEL)))
		seq.tween_interval(0.03)


func fechar_puzzle(resolvido: bool) -> void:
	if _sequencia:
		_sequencia.kill()
	hide()
	_pulso.hide()
	for fileira in _fileiras:
		fileira.apagar()
	_acertou = false
	_apontar(-Vector2.ONE)
	Interacao.marcar_tela_aberta(self, false)
	_segurar_a_cacau(false)
	if resolvido:
		puzzle_resolvido.emit()


## Com a tela aberta a Cacau não anda e o mundo atrás para, como nos puzzles da
## fase 1: ninguém cai de uma passarela rachada enquanto pensa.
func _segurar_a_cacau(sim: bool) -> void:
	get_tree().paused = sim
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.pode_se_mover = not sim


# --- AS LUZES ---

## Troca a luz e confere. Fora de uma fileira (-1) não faz nada.
func _alternar(i: int) -> void:
	if i < 0 or _fileiras[i].formula.is_empty():
		return
	var fileira := _fileiras[i]
	if fileira.acesa:
		fileira.apagar()
	else:
		fileira.acender()
	_som_da_luz.pitch_scale = 1.2 if fileira.acesa else 0.8
	_som_da_luz.play()
	if _fileiras.all(_esta_como_deve):
		_resolver()


func _esta_como_deve(fileira: Fileira) -> bool:
	return fileira.acesa == (fileira.formula in pergunta.formulas_certas)


func _resolver() -> void:
	_acertou = true
	_som_de_sucesso.play()
	var seq := _nova_sequencia()
	seq.tween_interval(espera_ao_resolver)
	seq.parallel().tween_callback(_ligar_os_fios).set_delay(TEMPO_DE_ACENDER)
	for quadro in _pulso.hframes:
		seq.parallel().tween_callback(_pulso.set_frame.bind(quadro)) \
			.set_delay(TEMPO_DE_ACENDER + quadro * TEMPO_DO_PULSO)
	seq.parallel().tween_callback(_pulso.hide) \
		.set_delay(TEMPO_DE_ACENDER + _pulso.hframes * TEMPO_DO_PULSO)
	seq.tween_callback(fechar_puzzle.bind(true))


## A energia sai das luzes acesas, e a caixa inteira pulsa.
func _ligar_os_fios() -> void:
	for fileira in _fileiras:
		if fileira.acesa:
			fileira.ligar_o_fio()
	_pulso.show()


## Só uma animação de cada vez: a nova encerra a que estiver passando.
func _nova_sequencia() -> Tween:
	if _sequencia:
		_sequencia.kill()
	_painel.position = _lugar_do_painel
	_sequencia = create_tween()
	return _sequencia


# --- TECLAS, MOUSE E CONTROLE ---

func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	# O E que fecha a tela não pode sobrar para o interruptor que está atrás dela.
	if event.is_action_pressed(Interacao.ACAO):
		Interacao.consumir()
	if event is InputEventMouseMotion:
		_apontar(event.position)
	# O E que abriu a tela não a fecha no mesmo quadro.
	if _acertou or Engine.get_process_frames() == _aberto_no_quadro:
		return

	if event.is_action_pressed("fechar") or event.is_action_pressed(Interacao.ACAO):
		fechar_puzzle(false)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_alternar(_fileira_em(event.position))
	elif event is InputEventKey and event.pressed and event.keycode == KEY_L and OS.is_debug_build():
		# DEBUG: resolve na hora, como nos outros puzzles.
		fechar_puzzle(true)


func _fileira_em(ponto: Vector2) -> int:
	return _fileiras.find_custom(
		func(fileira: Fileira) -> bool: return fileira.get_global_rect().has_point(ponto))


func _apontar(ponto: Vector2) -> void:
	var alvo := -1 if _acertou else _fileira_em(ponto)
	for i in _fileiras.size():
		_fileiras[i].destacar(i == alvo)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if alvo >= 0 else Input.CURSOR_ARROW)


func alvos_do_cursor() -> Array[Rect2]:
	var alvos: Array[Rect2] = []
	if not _acertou:
		for fileira in _fileiras:
			alvos.append(fileira.get_global_rect())
	return alvos


func dicas_do_controle() -> Array:
	return [
		["analogico_esquerdo", "MOVER"],
		["direcional", "ESCOLHER"],
		["cruz", "ACENDER"],
		["fechar", "SAIR"],
	]
