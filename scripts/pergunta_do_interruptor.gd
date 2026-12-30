class_name PerguntaDoInterruptor
extends Resource

# --- O QUE UM INTERRUPTOR PERGUNTA ---
#
# A pergunta do visor e as quatro fórmulas. É um arquivo .tres: a das substâncias
# simples está em
#     assets/fase nitrogenio/interruptor/substancias_simples.tres
#
# PARA FAZER OUTRA PERGUNTA: duplique esse arquivo (Ctrl+D no FileSystem), dê
# dois cliques nele, mude os textos no Inspetor e arraste para o campo
# "Pergunta" do PainelDeLaser. Editar o arquivo muda todos os interruptores que
# o usam.
#
# As fórmulas podem ser escritas com o índice de verdade (NH₃) ou não (NH3): sai
# igual na tela.

## O que o visor do alto diz: até duas linhas de umas 20 letras.
@export_multiline var pergunta: String = ""
## As que precisam ficar acesas.
@export var formulas_certas: PackedStringArray = []
## As que precisam ficar apagadas. Com as certas, têm de somar 4.
@export var formulas_erradas: PackedStringArray = []


func todas() -> PackedStringArray:
	return formulas_certas + formulas_erradas
