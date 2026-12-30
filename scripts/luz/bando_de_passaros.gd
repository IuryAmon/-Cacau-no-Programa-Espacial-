extends ParallaxLayer
## Um bando de pássaros atravessando o céu, da esquerda para a direita.
##
## A arte é a do pacote do fundo (birds1 a birds4), a mesma das nuvens e do sol.
## Cada PNG é uma formação inteira e parada. Aqui ela é recortada pássaro por
## pássaro, e só com os pixels dela o bando ganha vida:
##
##   as asas    batem algumas vezes e planam, e a batida corre do líder para o
##              fim da formação, como num bando de verdade (birds1 e birds2; nos
##              outros dois cada pássaro é um pixel só, longe demais para ter asa);
##   o V        respira: cada um folga um nada do lugar dele, o líder menos.
##
## A profundidade é a da camada: a ordem dentro do BG diz o que passa na frente,
## o `motion_scale`, o quanto ele sobe na tela quando a câmera desce, e
## [member distancia], o quanto a cor se desmancha no ar.
##
## A COR segue o horário pelo [PerfilDeLuz] que a [Atmosfera] distribui, como a
## das nuvens. Fora da tela, do lado direito, o bando se desfaz sozinho.
##
## Quem usa: a abertura da história (abertura_da_historia.gd), na descida da
## câmera.

const PASTA := "res://assets/Area Aberta/GandalfHardcore Background layers/"
## O canto de cada pássaro dentro do PNG, e o tamanho de um deles, em pixels da
## arte.
const FORMACOES := {
	"birds1.png": {"passaro": 3, "cantos": [Vector2(17, 10), Vector2(13, 7), Vector2(14, 14),
		Vector2(9, 5), Vector2(9, 13), Vector2(5, 2), Vector2(4, 17), Vector2(0, 0), Vector2(0, 9)]},
	"birds2.png": {"passaro": 3, "cantos": [Vector2(9, 8), Vector2(8, 13), Vector2(5, 4),
		Vector2(3, 17), Vector2(0, 0), Vector2(0, 21)]},
	"birds3.png": {"passaro": 1, "cantos": [Vector2(6, 3), Vector2(4, 2), Vector2(4, 4),
		Vector2(2, 1), Vector2(2, 5), Vector2(0, 0), Vector2(0, 6)]},
	"birds4.png": {"passaro": 1, "cantos": [Vector2(8, 4), Vector2(6, 3), Vector2(6, 5), Vector2(4, 2),
		Vector2(4, 6), Vector2(2, 1), Vector2(2, 7), Vector2(0, 0), Vector2(0, 8)]},
}
## A cor chapada da arte (#6c85a2).
const COR_DA_ARTE := Color(0.4235, 0.5216, 0.6353)
## Os pedaços do pássaro de 3x3 em cada quadro da batida: a asa aberta (a arte
## inteira), a asa recolhida (sem as pontas de trás) e só o corpo (a fileira do
## meio).
const QUADROS: Array[Rect2] = [Rect2(0, 0, 3, 3), Rect2(1, 0, 2, 3), Rect2(0, 1, 3, 1)]
const BATIDA: Array[int] = [0, 1, 2, 1]
const QUADROS_POR_SEGUNDO := 11.0
## Quantas batidas seguidas, e quanto tempo planando depois delas.
const BATIDAS := 4
const PLANANDO := 1.3
## De quanto em quanto a batida passa de um pássaro ao de trás, em segundos por
## pixel da arte.
const ONDA := 0.045
## Um pixel de tela de cada vez (a câmera do jogo tem zoom 1,5).
const PIXEL_DE_TELA := 2.0 / 3.0

## Qual formação do pacote (uma chave de [constant FORMACOES]).
var arte := "birds2.png"
## Escala do desenho. 2 = a mesma das nuvens e das camadas do fundo.
var escala := 2.0
## Pixels da camada por segundo: para a direita, e para baixo (negativo sobe).
var velocidade := Vector2(120, 0)
## Onde ele está quando aparece, em frações da tela: x = 0 encosta o líder na
## beirada esquerda, do lado de fora.
var entrada := Vector2(0.0, 0.5)
## Segundos até aparecer.
var espera := 0.0
## Quanto a cor desbota na do ar (0 = perto, 1 = sumindo).
var distancia := 0.0
## Quanto a silhueta escurece a cor da arte (contra o sol, tudo é sombra).
var sombra := 0.5

var _textura: Texture2D
var _cantos: Array = []
var _passaro := 3
var _tamanho := Vector2.ZERO
var _lugar := Vector2.ZERO
var _tempo := 0.0
var _voando := false


func _enter_tree() -> void:
	add_to_group(Atmosfera.GRUPO_DE_CLIENTES)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_textura = load(PASTA + arte) as Texture2D
	_cantos = FORMACOES[arte]["cantos"]
	_passaro = FORMACOES[arte]["passaro"]
	_tamanho = _textura.get_size()
	var atmosfera := Atmosfera.da_cena(self)
	if atmosfera != null:
		receber_perfil(atmosfera.perfil_atual())


func _process(delta: float) -> void:
	_tempo += delta
	if not _voando:
		if _tempo < espera:
			return
		_voando = true
		_tempo = 0.0
		var ponto := _na_camada(entrada)
		_lugar = Vector2(ponto.x - _tamanho.x * escala, ponto.y - _tamanho.y * escala * 0.5)
	else:
		_lugar += velocidade * delta
	if _lugar.x > _na_camada(Vector2.ONE).x + escala * 4.0:
		queue_free()
		return
	queue_redraw()


## Chamado pela Atmosfera: as cores do horário.
func receber_perfil(perfil: PerfilDeLuz) -> void:
	if perfil == null:
		return
	var cor := (COR_DA_ARTE * perfil.luz_do_fundo).darkened(sombra).lerp(perfil.cor_do_ar, distancia)
	# A arte já traz a cor dela: aqui vai só o que falta para chegar na nova.
	self_modulate = Color(cor.r / COR_DA_ARTE.r, cor.g / COR_DA_ARTE.g, cor.b / COR_DA_ARTE.b)


## Já saiu da espera e está no céu?
func voando() -> bool:
	return _voando


## O bando na tela, em pixels da janela do jogo.
func na_tela() -> Rect2:
	return get_global_transform_with_canvas() * Rect2(_lugar, _tamanho * escala)


## Um ponto da tela (em frações dela) nas coordenadas desta camada.
func _na_camada(fracao: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * (fracao * get_viewport_rect().size)


func _draw() -> void:
	if not _voando:
		return
	for i in _cantos.size():
		var canto: Vector2 = _cantos[i]
		var pedaco := Rect2(0, 0, _passaro, _passaro)
		if _passaro == 3:
			pedaco = QUADROS[_quadro(i)]
		var ponto := _lugar + (canto + _folga(i) + pedaco.position) * escala
		draw_texture_rect_region(_textura,
			Rect2(ponto.snapped(Vector2.ONE * PIXEL_DE_TELA), pedaco.size * escala),
			Rect2(canto + pedaco.position, pedaco.size))


## O quadro da batida do pássaro "i" agora.
func _quadro(i: int) -> int:
	var lider: Vector2 = _cantos[0]
	var atras: float = lider.x - (_cantos[i] as Vector2).x
	var batendo := BATIDAS * BATIDA.size() / QUADROS_POR_SEGUNDO
	# O resto (fmod(i * 0.37)) tira a perfeição: ninguém bate igual ao vizinho.
	var t := fposmod(_tempo - atras * ONDA - fmod(i * 0.37, 1.0) * 0.16, batendo + PLANANDO)
	if t >= batendo:
		return 0
	return BATIDA[int(t * QUADROS_POR_SEGUNDO) % BATIDA.size()]


## O quanto o pássaro "i" está fora do lugar dele na formação, em pixels da arte.
func _folga(i: int) -> Vector2:
	var solto := (0.35 if i == 0 else 1.0) * _passaro / 3.0
	return Vector2(sin(_tempo * 0.7 + i * 2.1) * 0.9, sin(_tempo * 1.1 + i * 1.3) * 0.7) * solto
