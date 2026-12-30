extends Control

# --- UMA FILEIRA DA TELA DO INTERRUPTOR ---
#
# A plaquinha com a fórmula, a luz e o fio até a lateral da caixa. A tela
# (puzzle_interruptor.tscn) tem quatro destas e manda nelas. Aqui mora só o
# desenho: quem sabe o que é certo é ela.
#
# COMO TROCAR A ARTE: cada peça é um nó de fileira_do_interruptor.tscn, com a PNG
# dela em assets/fase nitrogenio/interruptor/. Mexeu nesta cena, mudam as quatro
# fileiras. Tudo em escala 3, o tamanho do pixel no resto do jogo.
#
# O retângulo deste nó é a área do clique: da plaquinha até a luz.

const LetraDePixel := preload("res://scripts/ui/letra_de_pixel.gd")

## A plaquinha com o ponteiro em cima.
const PLACA_EM_FOCO := Color(1.16, 1.16, 1.2)

## A fórmula da plaquinha ("" = fileira vazia, que não acende).
var formula := ""
## A luz está verde?
var acesa := false

@onready var _halo: Sprite2D = $Halo
@onready var _fio_aceso: Sprite2D = $TrilhaAcesa
@onready var _plaquinha: Sprite2D = $Plaquinha
@onready var _texto: RichTextLabel = $Formula
@onready var _luz: AnimatedSprite2D = $Luz


func _ready() -> void:
	_luz.animation_finished.connect(_ao_acabar_de_acender)
	apagar()


func escrever(nova: String) -> void:
	formula = nova
	LetraDePixel.escrever(_texto, nova)


func acender() -> void:
	acesa = true
	_halo.show()
	_luz.play(&"acendendo")


func apagar() -> void:
	acesa = false
	_halo.hide()
	_fio_aceso.hide()
	_luz.play(&"apagada")


## O fio fica verde até a lateral da caixa.
func ligar_o_fio() -> void:
	_fio_aceso.show()


func destacar(sim: bool) -> void:
	_plaquinha.self_modulate = PLACA_EM_FOCO if sim else Color.WHITE


func _ao_acabar_de_acender() -> void:
	if _luz.animation == &"acendendo":
		_luz.play(&"acesa")
