extends FaseBase

# --- O TELHADO DA TORRE DE GASES (fase 2) ---
#
# O alto da torre, ao ar livre e de noite (o mesmo céu da rua, BG copiado de
# lá, com a serra mais baixa no horizonte). Chega-se pela PortaEscada, a
# portinha da casinha da escada, que é o par da porta do último andar da torre
# (fase2_torre_interior.tscn). Aqui estão:
#
#   CilindrosDeAr    a estante de cilindros de amostra VAZIOS, em fileiras e
#                    colunas (cilindros_do_telhado.gd): o E pega o mais perto
#                    e ele vai para a mochila. Um de cada vez: com o dela já
#                    pego, o E nos outros vira uma fala.
#
# O ELEVADOR DE CARGA leva do telhado para a rua (fase2_torre.tscn). A cabine é
# PINTADA nos tiles: tudo, de qualquer camada, dentro da "Area Do Elevador"
# (Inspector do nó raiz, hoje x 1024 a 1120 e y 480 a 608). Vale o CENTRO de
# cada célula, então a grade da Frente, 3 px para a direita, entra certinha.
# No jogo, essas células saem das camadas e viram o nó ElevadorDeCarga (ver
# bloco_de_tiles.gd). A Cacau entra na cabine (em qualquer ponto da faixa,
# entre as bordas dela), aperta E, anda até o meio e a cabine afunda levando
# ela, NA FRENTE de tudo o que está pintado no poço, até as duas passarem do
# "Fundo Do Poco" (hoje abaixo da base da tela: elas saem por baixo). O lugar
# fica VAZIO — o que estiver pintado atrás aparece.
# O TUBO que sustenta a cabine (os dois pés de metal logo abaixo dela) é como
# o da rua: tudo o que estiver pintado na "Camada Do Tubo" (o Terreno) embaixo
# da cabine, na mesma largura, até o "Fundo Do Poco", vira o nó TuboDoElevador.
# Na descida ele some de cima para baixo junto com a base da cabine — ela desce
# sobre ele e o consome, como se ele recolhesse.
# O FUNDO DO POÇO (o escuro entre os pilares, que aparece quando a cabine
# desce) é pintado numa camada mais ao fundo que o Cenario: camada de tile com
# z_index abaixo do "Z Do Fundo Do Poco" (hoje -10; a "TileMapLayer" está em
# -16) NÃO entra na cabine, mesmo dentro da área — fica parada no lugar.
# A câmera fica parada; no fim a tela apaga e a rua abre com ela descendo na
# plataforma (fase2_torre.gd). Sem o cilindro, o E vira a mesma fala da
# escada. O E aparece logo acima da cabine.
#
# ANDA-SE PARA A FRENTE E PARA TRÁS (como em Final Fight): o nó FaixaDoChao (o
# retângulo azul-claro, só aparece no editor) é por onde os PÉS da Cacau
# andam — ←/→ para os lados, ↑/↓ para o fundo e para a frente (ver "ANDAR NA
# FAIXA" em player.gd). Arraste e estique ele para mudar a faixa. A Cacau é
# menor aqui (a escala do nó Player) e a câmera chega mais perto (o
# "Zoom Da Camera" dele). O pulo sobe e cai na mesma linha; as velocidades da
# faixa estão no Player ("Velocidade Na Faixa" e "Velocidade De Profundidade").
#
# A CÂMERA FICA PARADA NA VERTICAL, com a base da tela travada em y = 639 (a
# guia horizontal do editor): o LimitesDaCamera vai de y = 189 a y = 639, a
# altura exata da tela com o zoom 2 da Cacau (900 ÷ 2 = 450 px). Nem o pulo
# mexe nela. Mudou o "Zoom Da Camera" do Player, refaça o topo: 639 menos
# 900 ÷ o zoom novo.
#
# Chegar aqui marca MissaoNitrogenio.subiu_a_torre. Na primeira chegada, com o
# cilindro ainda no lugar, a Cacau comenta ("fala_ao_chegar").
#
# SEM O CILINDRO, NÃO SE DESCE: enquanto ela não pegar um, a PortaEscada
# não leva para baixo. O E na porta vira a fala "fala_sem_cilindro" ("Eu
# preciso pegar o cilindro antes!"). É o mesmo jeito da rua com a amostra
# gelada na mão (fase2_torre.gd). No modo dev a porta fica livre.
#
# COMO EDITAR NO EDITOR, de trás para a frente:
#   Cenario       a casinha de tijolo, a grade do FUNDO da laje, o poço, os
#                 enfeites (tileset da cidade), atrás de tudo;
#   Terreno       o chão da laje e o telhado da casinha (tileset das fases);
#   (a Cacau)
#   Frente        a grade da FRENTE da laje (tileset da cidade), z_index 10:
#                 desenhada na frente da Cacau, sem colisão;
#   MuroDaFrente  o muro de tijolos embaixo da grade da frente (tileset das
#                 fases, na mesma grade do Terreno), também z_index 10 e sem
#                 colisão.
# A PortaEscada fica com a origem no chão, na linha do fundo; a CilindrosDeAr, com
# y na base da fileira do fundo (ver cilindros_do_telhado.gd).
#
# O MURO NA FRENTE DELA começa em y = 564 (a base da grade da frente, a guia
# horizontal do editor): abaixo disso, NADA do sprite da Cacau é desenhado —
# andando até a beirada da faixa (os pés vão até 570), os pés passam por trás
# do muro. O valor é o "Topo Do Muro Da Frente", no Inspector do nó raiz
# (Fase2Telhado); quem esconde é o shader corte_abaixo.gdshader no sprite
# dela (esconder_abaixo_de, em player.gd).
#
# O LANÇAMENTO: na primeira vez que ela passa do "Gatilho Do Lancamento"
# (x do mundo, a caminho do elevador), o Dr. Chico sobe atrás dela, os dois
# vão até a grade do fundo e veem um foguete brasileiro subir com um satélite
# — é ali que ele conta que ela vai para a Lua. Tudo nasce na hora (nada na
# cena): ver scripts/fases/lancamento_no_telhado.gd. As regulagens e a música
# da cena ficam no grupo "Lançamento" do Inspector da raiz. Não acontece com a
# amostra gelada na mão (o relógio dela não espera).

## A Cacau, na primeira vez que sai da escada para o telhado.
@export var fala_ao_chegar: String = "cacau_torre_telhado"
## A Cacau, tentando descer pela escada com o cilindro ainda no suporte.
@export var fala_sem_cilindro: String = "cacau_pegar_cilindro_antes"
## O muro que fica na frente dela: abaixo desta altura (y do mundo, a guia de
## 564 no editor) nada do sprite da Cacau aparece. 0 desliga.
@export var topo_do_muro_da_frente: float = 564.0

@export_group("Elevador")
## Onde a cabine está pintada (retângulo do mundo, em px: x, y, largura,
## altura). Toda célula de qualquer camada de tile com o CENTRO aqui dentro é
## da cabine (menos as do fundo do poço, ver z_do_fundo_do_poco).
@export var area_do_elevador := Rect2(1024, 480, 96, 128)
## Até onde a cabine desce (y do mundo): ela e a Cacau passam na frente de
## tudo o que está no poço e só somem abaixo desta altura. Em 656 fica abaixo
## da base da tela (639): as duas saem por baixo, sem corte à vista.
@export var fundo_do_poco: float = 656.0
## Camadas de tile com z_index MENOR que este são o fundo do poço: ficam
## paradas, nada delas desce com a cabine.
@export var z_do_fundo_do_poco: int = -10
## A camada em que está pintado o TUBO que sustenta a cabine (os pés de metal
## logo abaixo dela). O que houver nela embaixo da cabine, na mesma largura, até
## o "Fundo Do Poco", é o tubo: na descida ele some por cima, conforme a cabine
## desce sobre ele, como o tubo do elevador da rua (fase2_torre.gd).
@export var camada_do_tubo: NodePath = ^"Terreno"
## Quanto tempo a cabine leva para afundar (s).
@export var duracao_da_descida: float = 1.8

@export_group("Lançamento")
## Liga a cena do foguete (acontece uma vez só; ver lancamento_no_telhado.gd).
@export var cena_do_lancamento: bool = true
## Andando para a direita, ela dispara a cena ao passar deste x (px do mundo).
@export var gatilho_do_lancamento: float = 800.0
## Onde ela para, na grade do fundo (x do mundo). O Dr. Chico fica à esquerda.
@export var beirada_do_lancamento: float = 880.0
## A beirada do fundo do telhado (y do mundo, o pé da grade do fundo): o
## foguete parte escondido logo abaixo dela e aparece por entre a grade.
@export var beirada_do_fundo: float = 508.0
## Zoom da câmera olhando o céu (menor = mais céu). Em 1,6 a lua aparece.
@export var zoom_do_ceu: float = 1.6
## A música da cena. Vazio: só os sons do lançamento (a trilha da fase pausa).
@export var musica_do_lancamento: AudioStream
@export var volume_da_musica_do_lancamento_db: float = -6.0
## Quando a música da cena entra.
@export_enum("Na chegada do Dr. Chico", "Na ignição", "Na conversa") var musica_entra: int = 1

@export_group("Antena")
## A antena com a luz vermelha piscando no teto da casinha da escada
## (scripts/fx/antena_de_aviso.gd). Desligado, ela não aparece.
@export var antena: bool = true
## O pé da antena (o meio da base), em cima do teto da casinha.
@export var pe_da_antena := Vector2(372, 289)
## Altura do mastro, em pixels do mundo (sem a haste da lâmpada).
@export_range(24, 120, 1) var altura_da_antena: int = 62
@export_range(0.4, 5.0, 0.05) var piscada_da_antena: float = 1.6

## Das bordas da cabine para dentro, quanto o meio da Cacau precisa estar para
## o E aparecer (px).
const MARGEM_DA_CABINE := 12.0
## Na descida, a cabine sobe esta quantidade de z_index: o Cenario dela (-8)
## fica acima do Terreno parado (-5), e ela passa NA FRENTE do que estiver
## pintado no poço, em vez de por trás. O Terreno dela (-1) continua atrás da
## Cacau (2).
const SUBIDA_DA_CABINE := 4
const CENA_DO_LANCAMENTO := preload("res://scripts/fases/lancamento_no_telhado.gd")
const ANTENA_DE_AVISO := preload("res://scripts/fx/antena_de_aviso.gd")

@onready var _porta_escada: Area2D = get_node_or_null("PortaEscada")

var _cabine: BlocoDeTiles = null
var _tubo: BlocoDeTiles = null
var _e_da_cabine: IndicadorEntrada = null
var _descendo: bool = false
var _lancamento: CENA_DO_LANCAMENTO = null


func _ready() -> void:
	super._ready()
	if player and player.has_method("esconder_abaixo_de") and topo_do_muro_da_frente > 0.0:
		player.esconder_abaixo_de(topo_do_muro_da_frente)
	_montar_elevador()
	_montar_a_antena()
	_atualizar_travas()
	var primeira_vez := not MissaoNitrogenio.subiu_a_torre
	MissaoNitrogenio.subiu_a_torre = true
	if primeira_vez and cilindro_no_lugar() and not fala_ao_chegar.is_empty():
		_falar_quando_livre()


func _process(_delta: float) -> void:
	_atualizar_travas()
	_vigiar_porta_da_escada()
	_vigiar_elevador()
	_vigiar_o_lancamento()


## Ela ainda não pegou o cilindro dela (nenhum na mochila nem mais adiante no
## caminho do nitrogênio; ver CilindroDoTelhado.cacau_tem_um).
func cilindro_no_lugar() -> bool:
	return not CilindroDoTelhado.cacau_tem_um(get_tree())


func _atualizar_travas() -> void:
	var sem_cilindro := cilindro_no_lugar()
	if _porta_escada and "interativa" in _porta_escada:
		_porta_escada.interativa = not sem_cilindro or ModoDev.ativo


## Porta trancada não reage ao E sozinha: a fala sai daqui. Só com a Cacau
## livre — um E apertado enquanto ela ainda sai da porta, chegando, não conta.
func _vigiar_porta_da_escada() -> void:
	if _porta_escada == null or player == null or not cilindro_no_lugar() or ModoDev.ativo:
		return
	if not player.pode_se_mover or not _porta_escada.overlaps_body(player):
		return
	# Interacao.pediu() queima o toque, então fica por último.
	if Interacao.pediu():
		DialogicBridge.falar(fala_sem_cilindro)


## A fala espera a Cacau terminar de sair pela porta (o controle volta) e
## nenhuma outra tela estar aberta.
func _falar_quando_livre() -> void:
	await get_tree().create_timer(0.6).timeout
	while is_inside_tree() and player != null \
			and (not player.pode_se_mover or Interacao.ocupada()):
		await get_tree().process_frame
	if is_inside_tree():
		DialogicBridge.falar(fala_ao_chegar)


# --- A ANTENA ---

## Nasce no jogo (nada gravado na cena): o lugar e o ritmo vêm do grupo
## "Antena" do Inspector. Fica atrás da beirada do teto (Terreno), que cobre o
## pé dela.
func _montar_a_antena() -> void:
	if not antena or get_node_or_null("AntenaDeAviso") != null:
		return
	var nova := ANTENA_DE_AVISO.new()
	nova.name = "AntenaDeAviso"
	nova.position = pe_da_antena
	nova.altura = altura_da_antena
	nova.periodo = piscada_da_antena
	nova.z_index = -6
	add_child(nova)


# --- O LANÇAMENTO ---

## A cena do foguete começa quando ela passa do gatilho, livre e no chão, sem
## nenhuma outra tela ou fala no ar.
func _vigiar_o_lancamento() -> void:
	if not pode_comecar_o_lancamento():
		return
	if player.global_position.x < gatilho_do_lancamento:
		return
	comecar_o_lancamento()


func pode_comecar_o_lancamento() -> bool:
	if not cena_do_lancamento or MissaoNitrogenio.viu_o_lancamento or is_instance_valid(_lancamento):
		return false
	if player == null or _descendo or not player.pode_se_mover or not player.is_on_floor():
		return false
	# Com a amostra gelada na mão o relógio corre: nada de parar para ver.
	if MissaoNitrogenio.carregando_amostra() or ModoDev.voando:
		return false
	return not Interacao.ocupada() and Dialogic.current_timeline == null \
		and not FadeTela.cobrindo(get_tree())


## Dispara a cena (uma vez só: ela mesma marca MissaoNitrogenio.viu_o_lancamento).
func comecar_o_lancamento() -> CENA_DO_LANCAMENTO:
	if is_instance_valid(_lancamento):
		return _lancamento
	_lancamento = CENA_DO_LANCAMENTO.new()
	_lancamento.beirada_x = beirada_do_lancamento
	_lancamento.beirada_do_fundo_y = beirada_do_fundo
	_lancamento.zoom_do_ceu = zoom_do_ceu
	_lancamento.musica = musica_do_lancamento
	_lancamento.volume_da_musica_db = volume_da_musica_do_lancamento_db
	_lancamento.musica_entra = musica_entra
	if _porta_escada:
		_lancamento.porta_x = _porta_escada.global_position.x
	add_child(_lancamento)
	_lancamento.comecar()
	return _lancamento


# --- O ELEVADOR DE CARGA ---

## Tira a cabine das camadas de tile (ver bloco_de_tiles.gd) e põe o E acima
## dela.
func _montar_elevador() -> void:
	# O tubo antes, como na rua: a cabine fica por cima dele.
	var camada_do_tubo_no := get_node_or_null(camada_do_tubo) as TileMapLayer
	if camada_do_tubo_no:
		_tubo = BlocoDeTiles.recortar(self, "TuboDoElevador", [camada_do_tubo_no], area_do_tubo())
		_tubo.cortar_acima_de(area_do_elevador.end.y)
	var camadas: Array = []
	for no in find_children("*", "TileMapLayer", true, false):
		if no.owner == self and not e_fundo_do_poco(no):
			camadas.append(no)
	_cabine = BlocoDeTiles.recortar(self, "ElevadorDeCarga", camadas, area_do_elevador)
	if _cabine.celulas() == 0:
		push_warning("Fase2Telhado: nenhum tile dentro da Area Do Elevador.")
	_cabine.cortar_abaixo_de(fundo_do_poco)
	_e_da_cabine = load(IndicadorEntrada.CENA).instantiate() as IndicadorEntrada
	_e_da_cabine.name = "EDoElevador"
	_e_da_cabine.position = Vector2(area_do_elevador.get_center().x, area_do_elevador.position.y - 40.0)
	add_child(_e_da_cabine)


## Onde está o tubo (retângulo do mundo): embaixo da cabine, na largura dela,
## até o fundo do poço.
func area_do_tubo() -> Rect2:
	return Rect2(area_do_elevador.position.x, area_do_elevador.end.y,
		area_do_elevador.size.x, maxf(fundo_do_poco - area_do_elevador.end.y, 0.0))


## A camada é do fundo do poço (z_index abaixo do z_do_fundo_do_poco, somando
## o dos pais): fica parada quando a cabine desce.
func e_fundo_do_poco(camada: TileMapLayer) -> bool:
	return BlocoDeTiles._z_no_mundo(camada) < z_do_fundo_do_poco


## A Cacau, livre e no chão, com o meio dela entre as bordas da cabine.
func esta_na_cabine() -> bool:
	if _cabine == null or player == null or _descendo:
		return false
	if not player.pode_se_mover or not player.is_on_floor():
		return false
	var meia := area_do_elevador.size.x * 0.5 - MARGEM_DA_CABINE
	return absf(player.global_position.x - area_do_elevador.get_center().x) <= meia


func _vigiar_elevador() -> void:
	if _cabine == null or _descendo:
		return
	var dentro := esta_na_cabine()
	if _e_da_cabine:
		_e_da_cabine.mostrar(dentro and not Interacao.ocupada())
	# Interacao.pediu() queima o toque, então fica por último.
	if not dentro or not Interacao.pediu():
		return
	if cilindro_no_lugar() and not ModoDev.ativo:
		DialogicBridge.falar(fala_sem_cilindro)
		return
	descer_de_elevador()


## A viagem inteira: ela anda até o meio da cabine, a cabine afunda levando ela
## (a câmera parada) e, sumidas as duas no fundo do poço, a rua abre.
func descer_de_elevador() -> void:
	if _descendo or _cabine == null or player == null:
		return
	_descendo = true
	if _e_da_cabine:
		_e_da_cabine.mostrar(false)
	var cacau := player
	cacau.velocity = Vector2.ZERO
	cacau.pode_se_mover = false
	# A física dela fica parada: nem gravidade, nem o chão da faixa puxando.
	cacau.animacao_controlada_externamente = true

	await _andar_ate_o_meio(cacau)
	if not is_inside_tree():
		return
	_tocar(cacau, &"idle")

	var camera := cacau.get_node_or_null("Camera2D") as Camera2D
	var camera_no_mundo := Vector2.ZERO
	if camera:
		camera_no_mundo = camera.global_position
		camera.position_smoothing_enabled = false
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree():
		return

	_cabine.z_index = SUBIDA_DA_CABINE
	var viagem := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	viagem.tween_method(_passo_da_descida.bind(cacau, cacau.global_position.y, camera, camera_no_mundo),
		0.0, _curso_da_descida(cacau), duracao_da_descida)
	await viagem.finished
	if not is_inside_tree():
		return

	MissaoNitrogenio.chegando_de_elevador = true
	FadeTela.trocar_cena(self, MissaoNitrogenio.CENA_RUA)


func _andar_ate_o_meio(cacau: CharacterBody2D) -> void:
	var meio := area_do_elevador.get_center().x
	var passo := meio - cacau.global_position.x
	if absf(passo) < 1.0:
		return
	var sprite := cacau.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite:
		sprite.flip_h = passo < 0.0
	_tocar(cacau, &"run")
	var rapidez: float = cacau.velocidade_na_faixa if cacau.velocidade_na_faixa > 0.0 else cacau.speed
	var andar := create_tween()
	andar.tween_property(cacau, "global_position:x", meio, absf(passo) / rapidez)
	await andar.finished


## Um quadro da descida: a cabine "d" px abaixo do lugar e ela junto. O corte
## do sprite dela desce com a cabine (ela continua atrás da beirada da frente)
## até o fundo do poço, onde a cabine também some.
func _passo_da_descida(d: float, cacau: CharacterBody2D, y_de_partida: float,
		camera: Camera2D, camera_no_mundo: Vector2) -> void:
	_cabine.deslocamento = d
	if _tubo:
		# O tubo só aparece da base da cabine para baixo: ela o consome.
		_tubo.cortar_acima_de(area_do_elevador.end.y + d)
	cacau.global_position.y = y_de_partida + d
	var muro := topo_do_muro_da_frente if topo_do_muro_da_frente > 0.0 else fundo_do_poco
	cacau.esconder_abaixo_de(minf(muro + d, fundo_do_poco))
	if is_instance_valid(camera):
		camera.global_position = camera_no_mundo


## Quanto a cabine desce: até ela passar inteira do fundo do poço — e a Cacau
## também, que no fundo da faixa passa com a cabeça acima da cabine.
func _curso_da_descida(cacau: CharacterBody2D) -> float:
	var curso := fundo_do_poco - area_do_elevador.position.y
	var sprite := cacau.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite and sprite.sprite_frames:
		var textura := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		if textura:
			var escala := sprite.global_scale.abs()
			var topo := sprite.global_position.y + sprite.offset.y * escala.y
			if sprite.centered:
				topo -= textura.get_size().y * escala.y * 0.5
			curso = maxf(curso, fundo_do_poco - topo)
	return curso + 2.0


func _tocar(cacau: CharacterBody2D, animacao: StringName) -> void:
	var sprite := cacau.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(animacao):
		sprite.play(animacao)


## A cabine (para o teste e o modo dev).
func cabine_do_elevador() -> BlocoDeTiles:
	return _cabine


## O tubo embaixo da cabine (para o teste).
func tubo_do_elevador() -> BlocoDeTiles:
	return _tubo


## A saída sem nó, para o GuiaDeCaminho (scripts/guia_de_caminho.gd): o
## elevador de carga desce à rua. A seta aponta para o alto da cabine.
func saidas_para_o_guia() -> Array[Dictionary]:
	return [{"cena": MissaoNitrogenio.CENA_RUA,
		"posicao": Vector2(area_do_elevador.get_center().x, area_do_elevador.position.y)}]
