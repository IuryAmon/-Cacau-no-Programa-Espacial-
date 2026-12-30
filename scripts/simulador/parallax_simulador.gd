extends ParallaxBackground

# Rola o cenário lunar para a esquerda o tempo todo, dando a sensação de que
# a nave está avançando.
#
# O simulador mexe no ritmo: o "salto" entre setores acelera tudo por um
# instante, a carga principal faz a rota ir mais devagar (o chefe segura a
# tela) e a câmera lenta da explosão final arrasta o cenário junto. O tremor
# de tela também passa por aqui, no "offset" desta camada (ver o simulador).

@export var velocidade_rolagem: float = -1000.0

## 1 = o ritmo normal.
var multiplicador: float = 1.0
## A câmera lenta do simulador (1 = normal, 0 = parado).
var escala_de_tempo: float = 1.0
var _alvo: float = 1.0
var _impulso: float = 0.0


## Vai aos poucos para o ritmo [param valor] (1 = normal).
func ritmo(valor: float) -> void:
	_alvo = valor


## O salto: o cenário dispara por [param duracao] segundos e volta ao ritmo.
func saltar(forca: float = 3.0, duracao: float = 1.2) -> void:
	_impulso = maxf(_impulso, duracao)
	multiplicador = maxf(multiplicador, forca)


func _process(delta: float) -> void:
	if _impulso > 0.0:
		_impulso -= delta
	else:
		multiplicador = move_toward(multiplicador, _alvo, delta * 2.5)
	scroll_offset.x += velocidade_rolagem * multiplicador * escala_de_tempo * delta
