extends Node2D

# --- A NAVE DO SIMULADOR ---
#
# Dois canhões, e é aí que mora a química do treinamento do Dr. Chico:
#
#   ESPAÇO (✕)  dispara OH⁻, base, AZUL     neutraliza os ácidos (os H vermelhos)
#   ENTER (△)   dispara H⁺, ácido, VERMELHO  neutraliza as bases (os OH azuis)
#
# As cores são as do indicador universal de pH (ácido vermelho, base azul,
# neutro verde). Tiro errado não reage: ácido com ácido não neutraliza nada.
# Segurar os dois botões alterna os canhões, tiro a tiro.
#
# CONCENTRAÇÃO (o upgrade dos tiros): o frasco que cai das moléculas deixa a
# solução dos canhões mais concentrada. Mais íons por disparo = mais canos:
#
#   0,1 M  um cano            2 M  quatro canos (dois retos, dois abertos)
#   0,5 M  dois canos         6 M  cinco canos, tiro mais grosso
#   1 M    três, em leque
#
# O CASCO aguenta 100. A nave é grande (o desenho é 1:1), mas o que leva o
# golpe dos respingos é só a CABINE: o pontinho que pisca no meio dela
# (HITBOX). Encostar numa molécula pega o casco inteiro (CASCO_A, CASCO_B).
#
# O TAMPÃO (escudo verde) segura uma pancada inteira, como a solução tampão
# segura o pH. Depois de cada pancada a nave pisca e fica um instante
# invulnerável.
#
# O analógico é lido como círculo (Controle.vetor_direcional): a nave vai no
# ângulo exato do polegar (ver "O ANALÓGICO NO MUNDO" em controle.gd).
#
# Quem chama atualizar(dt) é o simulador, com o tempo dele (que congela na
# pancada e fica lento na explosão do chefe).

signal vida_mudou(vida: int, vida_maxima: int)
signal morreu

const Arte := preload("res://scripts/simulador/arte_simulador.gd")

## Os níveis de concentração. Cada cano: [deslocamento a partir do NARIZ,
## ângulo em graus (negativo sobe)].
const NIVEIS := [
	{"rotulo": "0,1 M", "intervalo": 0.12, "canos": [[Vector2(0, 0), 0.0]]},
	{"rotulo": "0,5 M", "intervalo": 0.115, "canos": [[Vector2(-4, -8), 0.0], [Vector2(-4, 8), 0.0]]},
	{"rotulo": "1 M", "intervalo": 0.11, "canos": [[Vector2(0, 0), 0.0], [Vector2(-10, -6), -7.0],
		[Vector2(-10, 6), 7.0]]},
	{"rotulo": "2 M", "intervalo": 0.105, "canos": [[Vector2(-4, -8), 0.0], [Vector2(-4, 8), 0.0],
		[Vector2(-14, -10), -11.0], [Vector2(-14, 10), 11.0]]},
	{"rotulo": "6 M", "intervalo": 0.1, "forte": true, "canos": [[Vector2(0, 0), 0.0],
		[Vector2(-6, -14), 0.0], [Vector2(-6, 14), 0.0], [Vector2(-16, -12), -13.0],
		[Vector2(-16, 12), 13.0]]},
]

## Do centro do desenho até a ponta do nariz (de onde saem os tiros).
const NARIZ := Vector2(136, 2)
## A cabine: só ela leva o golpe dos respingos.
const HITBOX := Vector2(14, 0)
const RAIO_HITBOX := 8.0
## O casco, para o encontrão com as moléculas: um segmento grosso.
const CASCO_A := Vector2(-110, 3)
const CASCO_B := Vector2(118, 3)
const RAIO_CASCO := 15.0
## Onde fica o bocal do motor (a chama).
const MOTOR := Vector2(-146, 0)

const VELOCIDADE := 600.0
## Quão depressa a nave chega na velocidade (maior = mais seca).
const RESPOSTA := 16.0
## Até onde ela vai na tela (o centro do desenho).
const LIMITES := Rect2(150, 150, 1050, 690)

const VIDA_MAXIMA := 100
const INVULNERAVEL_APOS_DANO := 1.4
const INVULNERAVEL_APOS_ESCUDO := 0.9
const MAX_BOMBAS := 3

var vida: int = VIDA_MAXIMA
var vida_maxima: int = VIDA_MAXIMA
## 0 a NIVEIS.size() - 1.
var nivel: int = 0
var bombas: int = 2
var escudo: bool = false
var ativa: bool = true
var morta: bool = false
var invulneravel: float = 0.0
var velocidade := Vector2.ZERO

## Quem recebe os tiros e toca os sons (o simulador põe).
var projeteis: Node = null
var sons: Node = null
var efeitos: Node = null

var _espera_tiro: float = 0.0
var _alterna: bool = false
var _clarao_cano: float = 0.0
var _cor_cano: Color = Arte.BASE
var _t: float = 0.0
var _escudo_aparece: float = 0.0
var _escudo_quebra: float = 0.0
var _frente: Node2D
## Qual canhão disparou por último (para o HUD acender a tecla).
var ultimo_disparo: int = -1
var tempo_do_ultimo_disparo: float = -10.0
## 0 a 1: quanto respingo há perto da cabine (o simulador acende o aro dela).
var alerta_da_cabine: float = 0.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.stop()
	_sprite.animation = &"moving"
	_sprite.frame = 0
	# O que fica NA FRENTE do desenho da nave: o escudo, o clarão dos canos e a
	# cabine piscando. O _draw da própria nave sai atrás do sprite (a chama).
	_frente = Node2D.new()
	_frente.name = "Frente"
	_frente.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_frente)
	_frente.draw.connect(_desenhar_frente)
	vida_mudou.emit(vida, vida_maxima)


func atualizar(dt: float) -> void:
	_t += dt
	invulneravel = maxf(0.0, invulneravel - dt)
	_clarao_cano = maxf(0.0, _clarao_cano - dt * 14.0)
	_escudo_aparece = minf(1.0, _escudo_aparece + dt * 4.0) if escudo else 0.0
	_escudo_quebra = maxf(0.0, _escudo_quebra - dt * 2.5)
	_espera_tiro = maxf(0.0, _espera_tiro - dt)

	# Desligada, quem a move é a entrada e a saída da cena (um tween): nada de
	# manche nem de limite da tela aqui.
	if ativa and not morta:
		var direcao := Controle.vetor_direcional().normalized()
		velocidade = velocidade.lerp(direcao * VELOCIDADE, 1.0 - exp(-RESPOSTA * dt))
		position += velocidade * dt
		position = position.clamp(LIMITES.position, LIMITES.end)
	else:
		velocidade = Vector2.ZERO

	# A nave rola conforme sobe ou desce (a folha tem 7 quadros de rolagem).
	var rolagem := clampf(absf(velocidade.y) / VELOCIDADE, 0.0, 1.0)
	_sprite.frame = roundi(rolagem * 6.0)

	# Pisca enquanto está invulnerável.
	_sprite.visible = not morta and (invulneravel <= 0.0 or fmod(_t, 0.12) < 0.07)

	if not morta:
		_rastro_do_motor(dt)
		if ativa:
			_atirar()

	queue_redraw()
	_frente.queue_redraw()


func _atirar() -> void:
	var quer_oh := Input.is_action_pressed(&"shoot")
	var quer_h := Input.is_action_pressed(&"shoot_special")
	if not quer_oh and not quer_h:
		return
	if _espera_tiro > 0.0 or projeteis == null:
		return
	var natureza: int
	if quer_oh and quer_h:
		_alterna = not _alterna
		natureza = Arte.Natureza.BASE if _alterna else Arte.Natureza.ACIDO
	else:
		natureza = Arte.Natureza.BASE if quer_oh else Arte.Natureza.ACIDO

	var dados: Dictionary = NIVEIS[nivel]
	var forte: bool = dados.get("forte", false)
	for cano: Array in dados["canos"]:
		var dir := Vector2.RIGHT.rotated(deg_to_rad(cano[1]))
		projeteis.disparar(position + NARIZ + cano[0], dir, natureza, forte)
	_espera_tiro = dados["intervalo"]
	_clarao_cano = 1.0
	_cor_cano = Arte.cor_de(natureza)
	ultimo_disparo = natureza
	tempo_do_ultimo_disparo = Time.get_ticks_msec() / 1000.0
	if sons:
		sons.tocar("tiro_oh" if natureza == Arte.Natureza.BASE else "tiro_h", randf_range(0.95, 1.05))


func _rastro_do_motor(dt: float) -> void:
	if efeitos == null:
		return
	# Duas partículas por quadro de 60: o fogo do motor ficando para trás.
	if randf() < dt * 90.0:
		var cor := Color("ffd166") if randf() < 0.6 else Color("ff8a3d")
		efeitos.particula_avulsa(position + MOTOR + Vector2(-4, randf_range(-6, 6)),
			Vector2(randf_range(-420, -260), randf_range(-30, 30)), randf_range(0.12, 0.26),
			roundf(randf_range(3.0, 5.0)), cor, 3.0)


# ─────────────────────────────────────────────
#  CONSULTAS
# ─────────────────────────────────────────────

func ponto_do_hitbox() -> Vector2:
	return position + HITBOX


func casco() -> Array[Vector2]:
	return [position + CASCO_A, position + CASCO_B]


func pode_levar_dano() -> bool:
	return ativa and not morta and invulneravel <= 0.0


func rotulo_do_nivel() -> String:
	return NIVEIS[nivel]["rotulo"]


func nivel_maximo() -> bool:
	return nivel >= NIVEIS.size() - 1


# ─────────────────────────────────────────────
#  O QUE ACONTECE COM ELA
# ─────────────────────────────────────────────

## Leva [param quantidade] de dano. Devolve "escudo" (o tampão segurou),
## "dano", "morreu" ou "" (estava invulnerável).
func levar_dano(quantidade: int) -> String:
	if not pode_levar_dano():
		return ""
	if escudo:
		escudo = false
		_escudo_quebra = 1.0
		invulneravel = INVULNERAVEL_APOS_ESCUDO
		return "escudo"
	vida = clampi(vida - quantidade, 0, vida_maxima)
	vida_mudou.emit(vida, vida_maxima)
	invulneravel = INVULNERAVEL_APOS_DANO
	if vida <= 0:
		morta = true
		_sprite.visible = false
		morreu.emit()
		return "morreu"
	return "dano"


## Empurrão (a pancada no casco).
func empurrar(impulso: Vector2) -> void:
	velocidade += impulso


func curar(quantidade: int) -> void:
	vida = clampi(vida + quantidade, 0, vida_maxima)
	vida_mudou.emit(vida, vida_maxima)


## Mais concentração. Devolve false se já estava no máximo.
func subir_nivel() -> bool:
	if nivel_maximo():
		return false
	nivel += 1
	return true


func ligar_escudo() -> void:
	escudo = true
	_escudo_aparece = 0.0


## Congela a nave no fim da rodada (vitória, derrota ou saída pelo menu).
func desligar() -> void:
	ativa = false


# ─────────────────────────────────────────────
#  DESENHO
# ─────────────────────────────────────────────

## Atrás do sprite: a chama do motor, tremendo.
func _draw() -> void:
	if morta:
		return
	var f := 0.75 + 0.25 * sin(_t * 47.0) + randf_range(-0.08, 0.08)
	var esforco := 1.0 + clampf(velocidade.x / VELOCIDADE, -0.5, 1.0) * 0.45
	var comprimento := 26.0 * f * esforco
	var base := MOTOR + Vector2(2, 0)
	_chama(base, comprimento * 1.25, 11.0, Color("ff8a3d"))
	_chama(base, comprimento, 8.0, Color("ffd166"))
	_chama(base, comprimento * 0.55, 4.0, Color("fff8f0"))


func _chama(base: Vector2, comprimento: float, meia_altura: float, cor: Color) -> void:
	var pontos := PackedVector2Array([
		(base + Vector2(0, -meia_altura)).round(),
		(base + Vector2(-comprimento * 0.6, -meia_altura * 0.55)).round(),
		(base + Vector2(-comprimento, 0)).round(),
		(base + Vector2(-comprimento * 0.6, meia_altura * 0.55)).round(),
		(base + Vector2(0, meia_altura)).round(),
	])
	draw_colored_polygon(pontos, cor)


## Na frente do sprite: o clarão dos canos, o escudo e a cabine.
func _desenhar_frente() -> void:
	if morta:
		return
	if _clarao_cano > 0.0:
		var p := NARIZ + Vector2(6, 0)
		_frente.draw_circle(p, 6.0 + 10.0 * _clarao_cano, Color(_cor_cano, 0.55 * _clarao_cano))
		_frente.draw_circle(p, 3.0 + 5.0 * _clarao_cano, Color(Arte.BRANCO, 0.9 * _clarao_cano))

	if escudo or _escudo_quebra > 0.0:
		var alfa := _escudo_aparece if escudo else _escudo_quebra
		var crescer := 1.0 + (1.0 - _escudo_quebra) * 0.25 if not escudo else 1.0
		var pulso := 0.5 + 0.5 * sin(_t * 5.0)
		_elipse(Vector2(4, 2), 172.0 * crescer, 78.0 * crescer, Color(Arte.NEUTRO, (0.10 + 0.05 * pulso) * alfa),
			true)
		_elipse(Vector2(4, 2), 172.0 * crescer, 78.0 * crescer, Color(Arte.NEUTRO, (0.75 + 0.25 * pulso) * alfa),
			false, 3.0)
		_elipse(Vector2(4, 2), 164.0 * crescer, 71.0 * crescer, Color(Arte.BRANCO, 0.35 * alfa), false, 1.0)

	# A cabine: o único ponto que os respingos acertam. Aparece mais quando há
	# respingo por perto (o simulador acende "alerta_da_cabine").
	var pisca := 0.55 + 0.45 * sin(_t * 9.0)
	_frente.draw_circle(HITBOX, RAIO_HITBOX - 2.0, Color(Arte.CONTORNO, 0.9))
	_frente.draw_circle(HITBOX, RAIO_HITBOX - 4.0, Color(Arte.BRANCO, 0.75 + 0.25 * pisca))
	_frente.draw_arc(HITBOX, RAIO_HITBOX + 1.0, 0.0, TAU, 16,
		Color(Arte.NEUTRO, 0.35 + 0.4 * pisca * alerta_da_cabine), 2.0)


func _elipse(centro: Vector2, rx: float, ry: float, cor: Color, cheia: bool, largura: float = 2.0) -> void:
	var pontos := PackedVector2Array()
	var lados := 48
	for i in lados + (0 if cheia else 1):
		var a := TAU * float(i) / float(lados)
		pontos.append(centro + Vector2(cos(a) * rx, sin(a) * ry))
	if cheia:
		_frente.draw_colored_polygon(pontos, cor)
	else:
		_frente.draw_polyline(pontos, cor, largura)
