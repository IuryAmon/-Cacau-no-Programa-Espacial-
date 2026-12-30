@tool
class_name CanhaoLaser
extends Node2D

# --- CANHÃO A LASER (ACENDE E APAGA) ---
#
# A máquina de assets/Lab/Traps/electric_turret.png. No lugar do raiozinho que
# vinha desenhado, ela solta um laser contínuo que vai até a parede da frente,
# fica um tempo ligado, apaga e recomeça, para sempre. Encostar no raio aceso
# MATA (é o mesmo LaserContinuo da fase 1, com a mesma morte de corte).
#
# O CICLO
#   DESCANSO    apagada, só a luzinha da base pisca. Passagem livre.
#   CARGA       o aviso: a luz corre pelo tubo cada vez mais depressa, a máquina
#               se encolhe, puxa energia para a boca e duas linhas de mira se
#               fecham no caminho do raio. Ainda não machuca. No fim há um
#               respiro mudo, com o clarão preto do desenho, e então...
#   DISPARANDO  o raio cruza a sala num estalo, bate na parede (faíscas,
#               tremor, parede em brasa) e assenta na espessura normal. Mata.
#               Pouco antes de apagar ele engasga: é a dica de que vai abrir.
#   DESLIGANDO  a boca corta, a cauda do raio corre até a parede, brasas caem
#               pelo caminho e a máquina solta fumaça. Já não machuca.
#   QUEBRADO    um acerto do BUMERANGUE, em qualquer hora do ciclo, e acabou: o
#               raio morre no ato, a cabeça da máquina se solta e tomba com o
#               cano para baixo, as luzes apagam. Fica soltando fumaça e, de vez
#               em quando, uma faísca do cabo arrebentado. Não volta a atirar,
#               nem depois de a Cacau morrer (ver "persistir").
#
# COMO EDITAR NO EDITOR
#   - A ORIGEM do nó é o chão, no meio da máquina. Encoste no topo do piso.
#   - "virado_para_esquerda" espelha tudo, para grudar na parede da direita.
#   - "achar_parede" ligado: ao começar a fase, o raio vai até a primeira
#     parede na frente da boca. "comprimento" é o que se vê no editor (e o que
#     vale com ele desligado).
#   - O ritmo está em "tempo_descanso", "tempo_carga" e "tempo_ligado". Dois
#     canhões alternados? Mesmo ritmo e um "atraso_inicial" em um deles.
#   - Visual      a máquina. As animações usam os 25 quadros do PNG, menos os
#                 do tiro (18 e 19).
#   - Raio        o LaserContinuo. As cores estão no material do Feixe dele.
#   - Boca        a bola de energia, a energia puxada, a fumaça e a luz dali.
#   - Parede      o choque, a brasa na parede e a luz de lá. O script põe este
#                 nó na ponta do raio.
#   - AreaAlvo    onde o bumerangue acerta (uma HitboxBumerangue).
#   - Carcaca     a máquina quebrada, em duas peças: Corpo e Cabeca, que gira no
#                 encaixe do pedestal. Só aparece depois da pancada.
#   - Avaria      a fumaça, as peças, as faíscas e os sons do estrago.
#   - SomCarga e SomDisparo   sounds/canhao_laser_carga.wav e _tiro.wav, feitos
#                 dos "charging laser.mp3" e "tiro 2 laser.mp3" e cortados para
#                 1,33 s de carga e 2 s de raio. O zumbido baixinho por baixo do
#                 tiro é o Raio/SomLaser.
#                 De longe nada se ouve: a distância é "alcance_som".

signal disparou
signal apagou
## O bumerangue acertou: daqui para a frente ela é sucata.
signal quebrou

enum Estado { DESCANSO, CARGA, DISPARANDO, DESLIGANDO, QUEBRADO }

const MASCARA_PAREDE := 1
## Até onde procura a parede.
const ALCANCE := 3000.0
## Pixel de arte no mundo (a máquina está em escala 2).
const PIXEL := 2.0

## Tempo que a ponta do raio leva da boca até a parede.
const TEMPO_CRUZAR := 0.06
## Tempo que a cauda leva para sair da boca e sumir na parede.
const TEMPO_CAUDA := 0.18
## Engasgo do raio antes de apagar.
const TEMPO_ENGASGO := 0.35
const TEMPO_DESLIGAR := 0.9
## O respiro mudo entre a carga e o disparo (o clarão preto do desenho).
const TEMPO_RESPIRO := 0.07

## A pancada: o coice da cabeça para cima e onde ela para, de cano caído (na
## arte, virada para a esquerda, negativo é cano para baixo).
const COICE_DA_CABECA := deg_to_rad(16.0)
const CABECA_CAIDA := deg_to_rad(-32.0)
## Quanto duram o clarão e a luz falhando depois da pancada.
const TEMPO_PANCADA := 0.8

const COR_LUZ := Color(1.0, 0.2, 0.18)

## Espelha a máquina: o raio sai para a esquerda.
@export var virado_para_esquerda: bool = false:
	set(valor):
		virado_para_esquerda = valor
		_montar()
## Da boca até a parede. Com "achar_parede" ligado é só o que se vê no editor.
@export_range(16.0, 3000.0, 1.0, "suffix:px") var comprimento: float = 480.0:
	set(valor):
		comprimento = maxf(16.0, valor)
		_montar()
@export var achar_parede: bool = true

@export_group("Ritmo")
## Apagada, entre um ciclo e outro.
@export_range(0.0, 20.0, 0.05, "suffix:s") var tempo_descanso: float = 1.2
## O aviso antes do disparo.
@export_range(0.4, 6.0, 0.05, "suffix:s") var tempo_carga: float = 1.4
## Quanto tempo o raio fica aceso (e matando).
@export_range(0.5, 20.0, 0.05, "suffix:s") var tempo_ligado: float = 2.0
## Espera a mais antes do primeiro ciclo.
@export_range(0.0, 20.0, 0.05, "suffix:s") var atraso_inicial: float = 0.0

@export_group("Impacto")
## Do eixo do raio até a borda, em pixels de arte.
@export_range(1.0, 8.0, 0.5) var meia_espessura: float = 3.0
## Tremor da câmera no disparo, para quem está perto (0 = nenhum).
@export_range(0.0, 20.0, 0.5) var tremor_camera: float = 5.0
## A que distância do raio o tremor já não chega.
@export_range(50.0, 3000.0, 10.0, "suffix:px") var alcance_tremor: float = 520.0

@export_group("Som")
## A que distância do raio o canhão começa a ser ouvido. Passou disso, silêncio;
## dali para perto o som cresce. Na torre, 300 px é quando o raio entra na tela.
@export_range(50.0, 3000.0, 10.0, "suffix:px") var alcance_som: float = 520.0

@export_group("Bumerangue")
## Um acerto do bumerangue quebra a máquina. Desligado, ele atravessa.
@export var quebravel: bool = true
## Quebrada, continua quebrada depois de uma morte e quando a Cacau sai e volta.
@export var persistir: bool = true
## De quanto em quanto tempo a máquina quebrada solta uma faísca (sorteado).
@export var intervalo_das_chispas: Vector2 = Vector2(1.6, 4.2)

var estado := Estado.DESCANSO

var _t := 0.0
var _espera := 0.0
var _quadros := 0
var _bateu := false
var _calor := 0.0
var _visual_x := 0.0
var _volume_disparo := 0.0
## Quanto falta da carga para o som dela entrar (-1 = já tocou).
var _atraso_da_carga := -1.0
var _volume_raio := 0.0
## Quebrou com o raio aceso: a cauda dele ainda corre até a parede.
var _raio_solto := false
var _proxima_chispa := 0.0
var _carcaca_x := 0.0
## A luz comprida do raio: uma que ilumina o cenário e uma somada no ar.
var _luz: PointLight2D
var _aura: Sprite2D

@onready var _visual: AnimatedSprite2D = $Visual
@onready var _raio: LaserContinuo = $Raio
@onready var _feixe: ColorRect = $Raio/Feixe
@onready var _som_raio: AudioStreamPlayer2D = $Raio/SomLaser
@onready var _faiscas_boca: CPUParticles2D = $Raio/FaiscasInicio
@onready var _faiscas_parede: CPUParticles2D = $Raio/FaiscasFim
@onready var _boca: Node2D = $Boca
@onready var _clarao_boca: ColorRect = $Boca/Clarao
@onready var _succao: CPUParticles2D = $Boca/Succao
@onready var _fumaca: CPUParticles2D = $Boca/Fumaca
@onready var _brilho_boca: LuzPontual = $Boca/Brilho
@onready var _parede: Node2D = $Parede
@onready var _clarao_parede: ColorRect = $Parede/Clarao
@onready var _marca: ColorRect = $Parede/Calor
@onready var _estouro: CPUParticles2D = $Parede/Estouro
@onready var _brilho_parede: LuzPontual = $Parede/Brilho
@onready var _brasas: CPUParticles2D = $Brasas
@onready var _som_carga: AudioStreamPlayer2D = $SomCarga
@onready var _som_disparo: AudioStreamPlayer2D = $SomDisparo
@onready var _som_impacto: AudioStreamPlayer2D = $Parede/SomImpacto
@onready var _alvo: HitboxBumerangue = $AreaAlvo
@onready var _carcaca: Node2D = $Carcaca
@onready var _cabeca: Node2D = $Carcaca/Cabeca
@onready var _avaria: Node2D = $Avaria
@onready var _fumaca_avaria: CPUParticles2D = $Avaria/Fumaca
@onready var _pecas: CPUParticles2D = $Avaria/Pecas
@onready var _faiscas_avaria: CPUParticles2D = $Avaria/Faiscas
@onready var _chispas: CPUParticles2D = $Avaria/Chispas
@onready var _som_quebra: AudioStreamPlayer2D = $Avaria/SomQuebra
@onready var _som_curto: AudioStreamPlayer2D = $Avaria/SomCurto
@onready var _sons: Array[AudioStreamPlayer2D] = [_som_raio, _som_carga, _som_disparo, _som_impacto]


func _ready() -> void:
	_montar()
	if Engine.is_editor_hint():
		return
	_volume_disparo = _som_disparo.volume_db
	_volume_raio = _som_raio.volume_db
	for som in _sons:
		som.max_distance = alcance_som
		som.attenuation = 1.0
	_criar_luz_do_raio()
	_descansar()
	_espera += atraso_inicial

	_alvo.atingida.connect(_ao_levar_bumerangue)
	if not quebravel:
		# Fora do grupo o bumerangue nem a enxerga, e passa direto.
		_alvo.remove_from_group(&"alvo_bumerangue")
	elif persistir and EstadoMundo.ja_feito(self):
		quebrar(false)


# --- MONTAGEM ---

## Põe cada peça no lugar para o lado e o comprimento atuais.
func _montar() -> void:
	if not is_node_ready():
		return
	var lado := -1.0 if virado_para_esquerda else 1.0
	# O PNG está desenhado virado para a esquerda.
	_visual.flip_h = not virado_para_esquerda
	_visual_x = absf(_visual.position.x) * lado
	_visual.position.x = _visual_x
	_carcaca_x = _visual_x
	_carcaca.position.x = _carcaca_x
	_carcaca.scale.x = -absf(_carcaca.scale.x) * lado
	_avaria.position.x = absf(_avaria.position.x) * lado
	_boca.position.x = absf(_boca.position.x) * lado
	_raio.position = _boca.position
	_raio.rotation = PI if virado_para_esquerda else 0.0
	_raio.comprimento = comprimento
	_parede.position = _boca.position + Vector2(comprimento * lado, 0.0)
	_parede.scale.x = lado

	var meio := _boca.position + Vector2(comprimento * 0.5 * lado, 0.0)
	_brasas.position = meio
	_brasas.emission_rect_extents = Vector2(comprimento * 0.5, 4.0)
	_brasas.amount = clampi(int(comprimento / 11.0), 8, 160)


## Uma faixa de luz macia do tamanho do raio. As LuzPontual da boca e da parede
## são redondas; esta é a que clareia a sala no meio do caminho.
func _criar_luz_do_raio() -> void:
	var imagem := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var v := absf((y + 0.5) / 16.0 - 1.0)
		for x in 64:
			var ponta := minf(x + 0.5, 63.5 - x) / 64.0
			var f := smoothstep(0.0, 0.09, ponta) * pow(1.0 - v, 2.2)
			imagem.set_pixel(x, y, Color(f, f, f, f))
	var textura := ImageTexture.create_from_image(imagem)

	_luz = PointLight2D.new()
	_luz.name = "LuzDoRaio"
	_luz.texture = textura
	_luz.color = COR_LUZ
	_luz.enabled = false
	add_child(_luz)

	var no_ar := CanvasItemMaterial.new()
	no_ar.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	no_ar.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_aura = Sprite2D.new()
	_aura.name = "Aura"
	_aura.texture = textura
	_aura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_aura.material = no_ar
	_aura.z_index = 2
	_aura.visible = false
	add_child(_aura)


## Mede da boca até a primeira parede na frente. Só vale cenário parado.
func _medir_ate_a_parede() -> void:
	var de := _boca.global_position
	var rumo := Vector2.LEFT if virado_para_esquerda else Vector2.RIGHT
	var consulta := PhysicsRayQueryParameters2D.create(
		de, de + rumo.rotated(global_rotation) * ALCANCE, MASCARA_PAREDE)
	var ignorar: Array[RID] = []
	for tentativa in 16:
		consulta.exclude = ignorar
		var acerto := get_world_2d().direct_space_state.intersect_ray(consulta)
		if acerto.is_empty():
			push_warning("%s: não achei parede na frente; usando o comprimento do Inspetor." % name)
			return
		var objeto: Object = acerto.collider
		if objeto is CharacterBody2D or objeto is RigidBody2D or objeto is AnimatableBody2D:
			ignorar.append(acerto.rid)
			continue
		comprimento = roundf(de.distance_to(acerto.position))
		return


# --- O CICLO ---

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _quadros < 2:
		# As colisões dos tiles só existem depois do primeiro quadro de física.
		_quadros += 1
		if _quadros == 2 and achar_parede:
			_medir_ate_a_parede()
		return

	_levar_o_som()
	_t += delta
	match estado:
		Estado.DESCANSO:
			# Diálogo ou puzzle aberto: o próximo ciclo espera ela voltar.
			if _t >= _espera and not Interacao.ocupada():
				_carregar()
		Estado.CARGA:
			if _t >= tempo_carga:
				_disparar()
		Estado.DISPARANDO:
			if not _bateu and _t >= TEMPO_CRUZAR:
				_bater_na_parede()
			if _t >= tempo_ligado:
				_desligar()
		Estado.DESLIGANDO:
			if _t >= TEMPO_DESLIGAR:
				_descansar()

	match estado:
		Estado.DESCANSO:
			_mostrar_descanso(delta)
		Estado.CARGA:
			_mostrar_carga(delta)
		Estado.DISPARANDO:
			_mostrar_disparo(delta)
		Estado.DESLIGANDO:
			_mostrar_desligando(delta)
		Estado.QUEBRADO:
			_mostrar_quebrado(delta)


func _descansar() -> void:
	_entrar(Estado.DESCANSO)
	_espera = tempo_descanso
	_apagar_tudo()
	_visual.position.x = _visual_x
	_visual.speed_scale = 1.0
	_visual.play(&"descanso")


func _apagar_tudo() -> void:
	_raio.perigoso = false
	_feixe.visible = false
	_faiscas_boca.emitting = false
	_faiscas_parede.emitting = false
	_succao.emitting = false
	_brilho_boca.acesa = false
	_brilho_parede.acesa = false
	_som_raio.stop()
	_som_disparo.stop()
	_som_carga.stop()
	_bola(_clarao_boca, 0.0)
	_bola(_clarao_parede, 0.0)
	_iluminar(0.0)


func _carregar() -> void:
	_entrar(Estado.CARGA)
	_tocar_em(&"carga", tempo_carga)
	_feixe.visible = true
	_feixe_em(0.0, 0.0, 0.0)
	_succao.visible = true
	_succao.emitting = true
	_brilho_boca.energia = 0.0
	_brilho_boca.acesa = true
	_atraso_da_carga = _encaixar_a_carga()


func _disparar() -> void:
	_entrar(Estado.DISPARANDO)
	_bateu = false
	_visual.speed_scale = 1.0
	_visual.play(&"disparando")
	_faiscas_boca.emitting = true
	_brilho_boca.visible = true
	_brilho_boca.acesa = true
	_som_carga.stop()
	_som_raio.volume_db = _volume_raio
	_som_raio.pitch_scale = 1.0
	_som_raio.play(randf() * _som_raio.stream.get_length())
	_som_disparo.volume_db = _volume_disparo
	_som_disparo.pitch_scale = 1.0
	_som_disparo.play()
	disparou.emit()


## O raio chegou do outro lado: é aqui que ele passa a matar, no mesmo quadro
## em que se vê a batida.
func _bater_na_parede() -> void:
	_bateu = true
	_raio.perigoso = true
	_estouro.restart()
	_faiscas_parede.emitting = true
	_brilho_parede.acesa = true
	_som_impacto.pitch_scale = randf_range(0.55, 0.65)
	_som_impacto.play()
	_tremer(tremor_camera)


func _desligar() -> void:
	_entrar(Estado.DESLIGANDO)
	_bateu = false
	_raio.perigoso = false
	_tocar_em(&"desligando", TEMPO_DESLIGAR)
	_faiscas_boca.emitting = false
	_brilho_boca.acesa = false
	_brasas.restart()
	_fumaca.restart()
	apagou.emit()


func _entrar(novo: Estado) -> void:
	estado = novo
	_t = 0.0


# --- A PANCADA DO BUMERANGUE ---

func _ao_levar_bumerangue() -> void:
	if estado == Estado.QUEBRADO:
		_baque()  # já é sucata: sobra o barulho e umas faíscas
		return
	quebrar()


## Acaba com a máquina. "com_pancada" falso monta direto o estado final, calado:
## é o caminho de quem já estava quebrada quando a fase abriu.
func quebrar(com_pancada: bool = true) -> void:
	if estado == Estado.QUEBRADO:
		return
	_raio_solto = com_pancada and estado == Estado.DISPARANDO
	_entrar(Estado.QUEBRADO)
	_bateu = false
	_atraso_da_carga = -1.0
	_mirar(0.0)
	if _raio_solto:
		_raio.perigoso = false
		_faiscas_boca.emitting = false
		_brasas.restart()
	else:
		_apagar_tudo()
	_visual.visible = false
	_visual.stop()
	_carcaca.visible = true
	_fumaca_avaria.emitting = true
	_proxima_chispa = randf_range(0.9, 1.4)
	# A luz da boca vira a do cabo arrebentado.
	_brilho_boca.global_position = _chispas.global_position
	if persistir:
		EstadoMundo.marcar_feito(self)

	if com_pancada:
		_baque()
		_pecas.restart()
		_fumaca.restart()
		_som_curto.play()
		_brilho_boca.visible = true
		_brilho_boca.acesa = true
		_tremer(tremor_camera)
		var tombo := create_tween()
		tombo.tween_property(_cabeca, "rotation", COICE_DA_CABECA, 0.07) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tombo.tween_property(_cabeca, "rotation", CABECA_CAIDA, 0.6) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	else:
		_t = TEMPO_PANCADA
		_cabeca.rotation = CABECA_CAIDA
	quebrou.emit()


func _baque() -> void:
	_som_quebra.pitch_scale = randf_range(0.8, 0.92)
	_som_quebra.play()
	_faiscas_avaria.restart()


# --- O QUE SE VÊ A CADA QUADRO ---

func _mostrar_descanso(delta: float) -> void:
	_esquentar(-delta * 0.55)


func _mostrar_carga(delta: float) -> void:
	_esquentar(-delta * 0.55)
	var k := clampf(_t / tempo_carga, 0.0, 1.0)
	if _t >= tempo_carga - TEMPO_RESPIRO:
		# O respiro: tudo se cala e some por um instante antes do estalo.
		_mirar(0.0)
		_bola(_clarao_boca, 0.0)
		_succao.emitting = false
		_succao.visible = false
		_som_carga.stop()
		_brilho_boca.visible = false
		_visual.position.x = _visual_x
		return

	_mirar(smoothstep(0.15, 0.95, k))
	_bola(_clarao_boca, 5.5 * k * k * k, 0.25 + 0.5 * k)
	_brilho_boca.energia = 1.3 * k * k
	if _atraso_da_carga >= 0.0 and _t >= _atraso_da_carga:
		_atraso_da_carga = -1.0
		_som_carga.play()
	# Da metade em diante ela treme, um pixel de arte, cada vez mais vezes.
	_visual.position.x = _visual_x
	if k > 0.45 and randf() < (k - 0.45) * 1.2:
		_visual.position.x += PIXEL * (1.0 if randf() < 0.5 else -1.0)


func _mostrar_disparo(delta: float) -> void:
	var estalo := exp(-_t * 13.0)
	var meia := meia_espessura + 6.0 * estalo + 0.5 * sin(_t * 34.0)
	var nivel := 1.0 + 1.6 * estalo + randf_range(-0.08, 0.08)

	var falta := tempo_ligado - _t
	if falta < TEMPO_ENGASGO and fposmod(falta, 0.1) < 0.045:
		meia = maxf(1.0, meia * 0.45)
		nivel *= 0.5

	# Passando da parede a ponta deixa de afinar: o raio encosta de verdade.
	var cabeca := comprimento + 64.0 if _bateu else comprimento * _t / TEMPO_CRUZAR
	_feixe_em(meia, cabeca, 0.0, clampf(estalo * 1.3, 0.0, 1.0))
	_mirar(0.0)
	_bola(_clarao_boca, 5.5 + 6.0 * estalo, 0.6, estalo)
	_bola(_clarao_parede, 7.0 + 6.0 * estalo if _bateu else 0.0, 1.0, estalo)
	_iluminar(nivel, 0.0, minf(cabeca, comprimento))
	_brilho_boca.energia = 1.1 * nivel
	_brilho_parede.energia = 1.2 * nivel
	if _bateu:
		_esquentar(delta * 2.2)

	# Coice para trás, em pixels de arte inteiros, e a vibração do disparo.
	var coice := roundf(3.0 * exp(-_t * 9.0)) + (1.0 if fposmod(_t, 0.13) < 0.05 else 0.0)
	_visual.position.x = _visual_x - signf(_visual_x) * coice * PIXEL


func _mostrar_desligando(delta: float) -> void:
	_visual.position.x = _visual_x
	_bola(_clarao_boca, 4.0 * (1.0 - clampf(_t / 0.1, 0.0, 1.0)))
	_recolher_o_raio(delta)


func _mostrar_quebrado(delta: float) -> void:
	if _raio_solto:
		_recolher_o_raio(delta)
	else:
		_esquentar(-delta * 0.55)

	if _t < TEMPO_PANCADA:
		var estalo := exp(-_t * 9.0)
		_bola(_clarao_boca, 12.0 * estalo if estalo > 0.12 else 0.0, 1.0, estalo)
		# A luz falha umas vezes e morre.
		var falha := 1.0 if fposmod(_t, 0.17) < 0.07 else 0.15
		_brilho_boca.energia = 2.2 * estalo + 0.8 * falha * (1.0 - _t / TEMPO_PANCADA)
		var treme := roundf(3.0 * exp(-_t * 8.0) * cos(_t * 75.0))
		_carcaca.position.x = _carcaca_x + treme * PIXEL
		return

	_carcaca.position.x = _carcaca_x
	_proxima_chispa -= delta
	if _proxima_chispa <= 0.0:
		_proxima_chispa = randf_range(intervalo_das_chispas.x, intervalo_das_chispas.y)
		_chispas.restart()
		_brilho_boca.energia = 0.9
		_brilho_boca.acesa = true
	elif _brilho_boca.acesa:
		_brilho_boca.energia -= delta * 7.0
		_brilho_boca.acesa = _brilho_boca.energia > 0.05


## A cauda do raio corre da boca até a parede e some lá.
func _recolher_o_raio(delta: float) -> void:
	var k := clampf(_t / TEMPO_CAUDA, 0.0, 1.0)
	if k < 1.0:
		_feixe_em(lerpf(meia_espessura, 1.0, k), comprimento + 64.0, comprimento * k * k)
		_iluminar(1.0 - k * 0.6, comprimento * k * k)
	elif not _bateu:
		# A cauda chegou: um último estalinho na parede.
		_bateu = true
		_feixe.visible = false
		_iluminar(0.0)
		_faiscas_parede.emitting = false
		_brilho_parede.acesa = false
	_bola(_clarao_parede, 8.0 * (1.0 - clampf((_t - TEMPO_CAUDA) / 0.12, 0.0, 1.0)), 1.0)
	if _t > TEMPO_CAUDA:
		_esquentar(-delta * 0.55)

	# O tiro e o zumbido morrem descendo, como um motor perdendo a força.
	var s := clampf(_t / 0.5, 0.0, 1.0)
	for som: Array in [[_som_raio, _volume_raio], [_som_disparo, _volume_disparo]]:
		var tocador: AudioStreamPlayer2D = som[0]
		tocador.pitch_scale = lerpf(1.0, 0.3, s)
		tocador.volume_db = som[1] + lerpf(0.0, -34.0, s * s)
		if s >= 1.0 and tocador.playing:
			tocador.stop()


# --- PEÇAS ---

## Os sons saem do ponto do raio mais perto de quem ouve (o meio da tela), e não
## da máquina: na torre a câmera não anda para os lados, e a máquina, encostada
## na parede, estaria sempre longe. Assim "alcance_som" vale igual na sala toda.
func _levar_o_som() -> void:
	var ouvido := get_canvas_transform().affine_inverse() * (get_viewport_rect().size * 0.5)
	var perto := Geometry2D.get_closest_point_to_segment(
		ouvido, _boca.global_position, _parede.global_position)
	for som in _sons:
		som.global_position = perto


## O som da carga termina junto com a carga, no respiro antes do estalo: é a
## subida dele que avisa a hora. Com "tempo_carga" no padrão ele cabe exato; com
## outro tempo, muda um pouco de velocidade e, se não bastar, entra já no meio
## ou espera para entrar. Devolve essa espera (-1 se já está tocando).
func _encaixar_a_carga() -> float:
	var cabe := tempo_carga - TEMPO_RESPIRO
	var inteiro := _som_carga.stream.get_length()
	var passo := clampf(inteiro / cabe, 0.8, 1.25)
	_som_carga.pitch_scale = passo
	var sobra := cabe - inteiro / passo
	if sobra > 0.02:
		return sobra
	_som_carga.play(maxf(0.0, -sobra * passo))
	return -1.0


## Toca a animação inteira no tempo pedido, qualquer que seja o fps dela.
func _tocar_em(anim: StringName, segundos: float) -> void:
	var quadros := _visual.sprite_frames
	var total := 0.0
	for i in quadros.get_frame_count(anim):
		total += quadros.get_frame_duration(anim, i)
	_visual.speed_scale = total / quadros.get_animation_speed(anim) / segundos
	_visual.play(anim)


func _feixe_em(meia: float, cabeca: float, cauda: float, estouro: float = 0.0) -> void:
	var m := _feixe.material as ShaderMaterial
	m.set_shader_parameter("meia_espessura", meia)
	m.set_shader_parameter("cabeca", cabeca)
	m.set_shader_parameter("cauda", cauda)
	m.set_shader_parameter("estouro", estouro)


func _mirar(quanto: float) -> void:
	(_feixe.material as ShaderMaterial).set_shader_parameter("mira", quanto)


func _bola(clarao: ColorRect, raio: float, pontas: float = 0.5, estouro: float = 0.0) -> void:
	clarao.visible = raio > 0.3
	var m := clarao.material as ShaderMaterial
	m.set_shader_parameter("raio", raio)
	m.set_shader_parameter("pontas", pontas)
	m.set_shader_parameter("estouro", estouro)


func _esquentar(quanto: float) -> void:
	_calor = clampf(_calor + quanto, 0.0, 1.0)
	_marca.visible = _calor > 0.0
	(_marca.material as ShaderMaterial).set_shader_parameter("calor", _calor)


## A luz do raio segue o horário, como as outras: a força vem da LuzPontual da
## boca, que a Atmosfera regula (0 numa cena sem Atmosfera). "de" e "ate" são o
## pedaço aceso, contado da boca: a luz não chega antes da ponta do raio.
func _iluminar(nivel: float, de: float = 0.0, ate: float = comprimento) -> void:
	if _luz == null:
		return
	var forca := nivel * _brilho_boca.intensidade
	var tamanho := _luz.texture.get_size()
	var aceso := maxf(ate - de, 1.0)
	var lado := -1.0 if virado_para_esquerda else 1.0
	_luz.position = _boca.position + Vector2((de + aceso * 0.5) * lado, 0.0)
	_luz.scale = Vector2(aceso * 1.08 / tamanho.x, 300.0 / tamanho.y)
	_aura.position = _luz.position
	_aura.scale = Vector2(aceso * 1.04 / tamanho.x, 110.0 / tamanho.y)
	_luz.energy = 0.75 * forca
	_luz.enabled = forca > 0.01
	_aura.modulate = Color(COR_LUZ, clampf(0.32 * forca, 0.0, 0.8))
	_aura.visible = forca > 0.01


## Treme conforme a distância da personagem até o raio.
func _tremer(forca: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var camera := get_viewport().get_camera_2d()
	if forca <= 0.0 or player == null or camera == null or not camera.has_method("disparar_tremor"):
		return
	var perto := Geometry2D.get_closest_point_to_segment(
		player.global_position, _boca.global_position, _parede.global_position)
	var tremor := forca * (1.0 - player.global_position.distance_to(perto) / alcance_tremor)
	if tremor > maxf(0.3, camera.shake_amount):
		camera.disparar_tremor(tremor)
