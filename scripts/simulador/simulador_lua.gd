extends Node2D

# --- O SIMULADOR DE VOO (a fase da nave) ---
#
# O shoot'em up que roda dentro do foguete pousado do world3. A meta é 1000
# pontos, e o caminho até ela é uma aula de NEUTRALIZAÇÃO:
#
#   * cada inimigo é um ácido ou uma base, no modelo de bolinhas: os H ácidos
#     em VERMELHO, as hidroxilas OH em AZUL (as cores do indicador universal);
#   * o canhão de OH⁻ (azul) arranca os H dos ácidos e o de H⁺ (vermelho)
#     arranca os OH das bases. Cada encontro é H⁺ + OH⁻ -> H₂O, e a gotinha
#     de água sai voando. Tiro errado ricocheteia cinza;
#   * HCl e NaOH pedem um tiro; H₂SO₄ e Ca(OH)₂, dois; H₃PO₄ e Al(OH)₃, três.
#     A cada tiro a fórmula muda (H₂SO₄ -> HSO₄⁻ -> SO₄²⁻);
#   * o H₃PO₄ neutralizado deixa o FOSFATO (PO₄³⁻), e a carga principal, um
#     H₃PO₄ gigante, deixa a AMOSTRA DE FÓSFORO: o P do painel CHONPS.
#
# A HISTÓRIA: o simulador é do Dr. Chico, e os canhões estão ligados ao reator
# de titulação embaixo da cabine. Cada tiro aqui é uma gota de verdade na
# bureta, e o fosfato que sobra da carga neutralizada fica de verdade no fundo
# do tanque. Por isso a amostra existe fora da tela (ela entra na mochila na
# volta ao world3, ver SimuladorEstado.fosforo_pendente).
#
# QUEM FAZ O QUÊ (cada peça tem o seu arquivo em scripts/simulador/):
#   diretor_de_ondas   os setores, as ondas, quem carrega item
#   molecula_simulador cada inimigo (movimento, respingos, a química dos tiros)
#   chefe_fosforico    a carga principal (o H₃PO₄ gigante)
#   nave_player        a nave, os canhões e a concentração
#   projeteis          os tiros e os respingos (dados, desenhados de uma vez)
#   coletaveis         os itens (concentração, tampão, bicarbonato, reparo,
#                      fosfato e a amostra)
#   efeitos            explosões, faíscas, gotas de água, textos que sobem
#   sons_simulador     os sons, sintetizados na hora
#   hud_simulador      o placar, a cadeia, as teclas, os anúncios
#   arte_simulador     a paleta e o desenho das peças
# Este arquivo é o JUIZ: o tempo, as colisões, os pontos e as viradas da fase.
#
# O TEMPO: tudo anda pelo dt que sai daqui, e não pelo _process de cada um. É
# assim que a PANCADA congela o jogo por um instante (o "hit-stop" de um golpe
# forte) e a explosão final fica em câmera lenta. O TREMOR de tela mexe no nó
# Mundo (posição e um tico de giro) e no offset do parallax; o HUD fica parado.
# Por isso todas as contas usam a posição LOCAL do Mundo, nunca a global.
#
# Fluxo da cena:
#   nasce escura -> clareia com a nave entrando -> setores -> carga principal
#   -> a amostra vai até a nave -> 1000 pontos -> Dr. Chico comenta -> volta
#   para o world3, no ponto exato em que ela entrou.
#   Perdeu o casco: Dr. Chico comenta e a simulação recomeça do CHECKPOINT
#   (o começo do setor). Saiu pelo menu: o checkpoint fica guardado.

const Arte := preload("res://scripts/simulador/arte_simulador.gd")
const Molecula := preload("res://scripts/simulador/molecula_simulador.gd")
const Chefe := preload("res://scripts/simulador/chefe_fosforico.gd")
const Coletaveis := preload("res://scripts/simulador/coletaveis_simulador.gd")
const Diretor := preload("res://scripts/simulador/diretor_de_ondas.gd")
const Nave := preload("res://scripts/simulador/nave_player.gd")

const TIMELINE_VITORIA := "simulador_vitoria"
## Pelo caminho, e não pelo nome: assim ela abre mesmo antes de o editor do
## Godot registrar a timeline nova no Dialogic.
const TIMELINE_VITORIA_DE_NOVO := "res://timelines/simulador_vitoria_de_novo.dtl"
const TIMELINE_DERROTA := "simulador_derrota"
const TIMELINE_SAIDA := "simulador_saida"
const CENA_PADRAO_DE_RETORNO := "res://scenes/simulador_(world_3).tscn"

# --- Pontos ---
## Cada grupo arrancado (cada H₂O formada) vale isto, pago quando a molécula
## inteira é neutralizada: HCl 1, H₂SO₄ 2, H₃PO₄ 3 (vezes o multiplicador).
## É pouco de propósito: a meta é fixa (1000), e o que decide quanto a rota
## dura é quanto cada molécula paga. Com 1 por grupo, mesmo jogando perfeito
## (o piloto automático do tools/teste_simulador) a rota leva uns 4 minutos,
## e cada setor mostra quase todas as ondas dele.
const PONTOS_POR_GRUPO := 1
const PONTOS_POR_RESPINGO := 1
const PONTOS_POR_FOSFATO := 3
## O frasco de concentração pego com os canhões já no máximo.
const PONTOS_POR_FRASCO_SOBRANDO := 5
## A cadeia quebra depois disto sem neutralizar ninguém.
const JANELA_DA_CADEIA := 2.6
## Neutralizações seguidas para cada degrau do multiplicador (×2, ×3).
const DEGRAUS_DA_CADEIA := [8, 20]
## Com mais textos que isto subindo, os de química (a fórmula nova, o íon que
## sobrou) ficam de fora: numa parede neutralizada de uma vez eles viravam
## sopa de letras. Os pontos sobem sempre.
const TEXTOS_DE_QUIMICA_ATE := 6

# --- Dano ---
const DANO_DO_RESPINGO := 12
const DANO_DO_CHEFE := 24
const DANO_DA_BOMBA_NO_CHEFE := 14.0
const CURA_DO_REPARO := 35
## Casco abaixo disto: o que ia cair vira reparo.
const CASCO_PEDE_REPARO := 0.4

const TEMPO_PARA_O_CHEFE_ENTRAR := 2.8
const CENTRO := Vector2(800, 450)

@export_group("Música")
## A TrilhaSonora toca esta música e a segura entre uma tentativa e outra
## (morrer e voltar no checkpoint não recomeça a música).
@export var musica: AudioStream
@export var volume_da_musica_db: float = -4.0
@export_group("")
@export var duracao_clarear: float = 1.2
@export var duracao_escurecer: float = 1.2

var pontos: int = 0
var cadeia: int = 0

var _t_cadeia: float = 0.0
var _encerrando: bool = false
var _jogo_rodando: bool = false
var _setor: int = 0
var _chefe: Node2D = null
var _espera_chefe: float = -1.0
var _pontos_do_chefe: Array[int] = []
var _hs_pagos: int = 0
var _ja_viu_fosfato: bool = false
var _congelado: float = 0.0
var _lento: float = 0.0
var _escala_lenta: float = 1.0
var _trauma: float = 0.0
var _ruido := FastNoiseLite.new()
var _ruido_t: float = 0.0
var _explosoes_finais: Array = []
var _fade: FadeTela

@onready var _mundo: Node2D = $Mundo
@onready var _moleculas: Node2D = $Mundo/Moleculas
@onready var _nave: Node2D = $Mundo/Nave
@onready var _projeteis: Node2D = $Mundo/Projeteis
@onready var _coletaveis: Node2D = $Mundo/Coletaveis
@onready var _efeitos: Node2D = $Mundo/Efeitos
@onready var _sons: Node = $Sons
@onready var _diretor: Node = $Diretor
@onready var _parallax: ParallaxBackground = $Fundo/ParallaxBackground
@onready var _menu: CanvasLayer = $MenuSimulador
@onready var _hud_raiz: Control = %HudRaiz
@onready var _hud_nave: HudVital = %HudNave
@onready var _hud: Control = %HudSimulador


func _ready() -> void:
	_fade = FadeTela.criar(self, true)
	_ruido.seed = 830
	_ruido.frequency = 0.9

	_nave.projeteis = _projeteis
	_nave.sons = _sons
	_nave.efeitos = _efeitos
	_nave.vida_mudou.connect(_on_vida_mudou)
	_nave.morreu.connect(_on_nave_destruida)
	_diretor.mundo = self
	_hud.sim = self
	_menu.saida_pedida.connect(_on_saida_pedida)

	# Voltando ao checkpoint (morreu, ou saiu e entrou de novo).
	var setor_inicial := 0
	var cp := SimuladorEstado.checkpoint
	if not cp.is_empty():
		setor_inicial = int(cp.get("setor", 0))
		pontos = int(cp.get("pontos", 0))
		_nave.nivel = clampi(int(cp.get("nivel", 0)), 0, Nave.NIVEIS.size() - 1)
		_nave.bombas = clampi(int(cp.get("bombas", 2)), 0, Nave.MAX_BOMBAS)
	_on_vida_mudou(_nave.vida, _nave.vida_maxima)
	_menu.atualizar_pontuacao(pontos, SimuladorEstado.PONTUACAO_ALVO)

	_hud_raiz.modulate.a = 0.0
	_ligar(setor_inicial, not cp.is_empty())


# ─────────────────────────────────────────────
#  ABERTURA
# ─────────────────────────────────────────────

func _ligar(setor_inicial: int, do_checkpoint: bool) -> void:
	# A nave entra pela esquerda enquanto a tela clareia.
	_nave.ativa = false
	_nave.invulneravel = 3.0
	var destino := Vector2(330, 470)
	_nave.position = Vector2(-220, destino.y)
	var entrada := create_tween()
	entrada.tween_property(_nave, "position", destino, 1.5).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_parallax.saltar(2.5, 1.0)
	_jogo_rodando = true

	await _fade.clarear(duracao_clarear)
	create_tween().tween_property(_hud_raiz, "modulate:a", 1.0, 0.5)
	if entrada.is_running():
		await entrada.finished
	_nave.ativa = true
	_menu.pode_pausar = true
	_diretor.comecar(setor_inicial)
	if do_checkpoint:
		_hud.mensagem("CHECKPOINT", Arte.NEUTRO, 2.4)


# ─────────────────────────────────────────────
#  O LAÇO
# ─────────────────────────────────────────────

func _process(delta: float) -> void:
	var escala := 1.0
	if _congelado > 0.0:
		_congelado -= delta
		escala = 0.0
	elif _lento > 0.0:
		_lento -= delta
		escala = _escala_lenta
	_parallax.escala_de_tempo = maxf(escala, 0.15)
	var dt := delta * escala

	if _jogo_rodando:
		_atualizar_jogo(dt)
	_atualizar_explosoes_finais(delta)
	_atualizar_tremor(delta)


func _atualizar_jogo(dt: float) -> void:
	_nave.atualizar(dt)
	if _nave.ativa and not _nave.morta and not _encerrando:
		if Input.is_action_just_pressed(&"interact") or Input.is_action_just_pressed(&"dash"):
			_usar_bicarbonato()
		_atalhos_de_teste()

	var vivas := _moleculas_vivas()
	_diretor.atualizar(dt, pontos, vivas.size())

	var alvo: Vector2 = _nave.ponto_do_hitbox()
	for m in vivas:
		m.atualizar(dt, alvo)
	if _chefe != null:
		_chefe.atualizar(dt, alvo)
	if _espera_chefe >= 0.0:
		_espera_chefe -= dt
		if _espera_chefe < 0.0:
			_soltar_chefe()

	_projeteis.atualizar(dt)
	_colisoes()
	_recolher_mortas()

	var casco: Array[Vector2] = _nave.casco()
	for pego: Array in _coletaveis.atualizar(dt, casco[0], casco[1], not _nave.morta and not _encerrando):
		_pegou(pego[0], pego[1])
	_efeitos.atualizar(dt)

	if cadeia > 0:
		_t_cadeia -= dt
		if _t_cadeia <= 0.0:
			cadeia = 0


# ─────────────────────────────────────────────
#  COLISÕES
# ─────────────────────────────────────────────

func _colisoes() -> void:
	var vivas := _moleculas_vivas()
	var partes: Array[Dictionary] = []
	if _chefe != null and _chefe.entrou and not _chefe.derrotado:
		partes = _chefe.partes()

	for t in _projeteis.tiros:
		if not t.vivo or t.desviado:
			continue
		_resolver_tiro(t, vivas, partes)

	# Os respingos na cabine (e o aviso de que tem respingo chegando).
	var hitbox: Vector2 = _nave.ponto_do_hitbox()
	var mais_perto := INF
	for r in _projeteis.respingos:
		if not r.vivo:
			continue
		var d: float = r.pos.distance_to(hitbox)
		mais_perto = minf(mais_perto, d)
		if d < r.raio + Nave.RAIO_HITBOX and _nave.pode_levar_dano():
			r.vivo = false
			_nave_atingida(DANO_DO_RESPINGO, r.pos)
	_nave.alerta_da_cabine = clampf(1.0 - (mais_perto - 30.0) / 140.0, 0.0, 1.0)

	# O encontrão com as moléculas e com o chefe.
	if not _nave.pode_levar_dano():
		return
	var casco: Array[Vector2] = _nave.casco()
	for m in vivas:
		if m.morta or not m.entrou:
			continue
		var no_casco := Geometry2D.get_closest_point_to_segment(m.position, casco[0], casco[1])
		if no_casco.distance_to(m.position) < m.raio_de_contato() + Nave.RAIO_CASCO:
			# A nave espalha a molécula (sem pontos) e leva o tranco.
			m.morta = true
			_efeitos.explosao(m.position, m.cores_dos_pedacos(), 1.2, Arte.INERTE)
			_nave_atingida(m.dano_de_contato, m.position)
			return
	for parte in partes:
		var no_casco := Geometry2D.get_closest_point_to_segment(parte["pos"], casco[0], casco[1])
		if no_casco.distance_to(parte["pos"]) < float(parte["raio"]) + Nave.RAIO_CASCO:
			_nave_atingida(DANO_DO_CHEFE, parte["pos"])
			_nave.empurrar(Vector2(-700, (_nave.position.y - _chefe.position.y) * 2.0))
			return


## O tiro bate no que estiver primeiro no caminho dele neste passo: um
## respingo da natureza contrária, uma molécula ou uma parte do chefe.
func _resolver_tiro(t, vivas: Array, partes: Array[Dictionary]) -> void:
	var melhor := INF
	var alvo_tipo := ""
	var alvo = null
	for r in _projeteis.respingos:
		if not r.vivo or r.natureza == t.natureza:
			# Respingo da mesma natureza não reage: o tiro passa por ele.
			continue
		var f := _corte(t.anterior, t.pos, r.pos, r.raio + t.raio)
		if f >= 0.0 and f < melhor:
			melhor = f
			alvo_tipo = "respingo"
			alvo = r
	for m in vivas:
		# Fora da tela ela ainda não conta: quem joga precisa vê-la antes de
		# neutralizá-la (o tiro passa reto).
		if m.morta or not m.entrou:
			continue
		var f := _corte(t.anterior, t.pos, m.position, m.raio_de_tiro() + t.raio * 0.5)
		if f >= 0.0 and f < melhor:
			melhor = f
			alvo_tipo = "molecula"
			alvo = m
	for parte in partes:
		var f := _corte(t.anterior, t.pos, parte["pos"], float(parte["raio"]) + t.raio * 0.5)
		if f >= 0.0 and f < melhor:
			melhor = f
			alvo_tipo = "chefe"
			alvo = parte
	if alvo == null:
		return
	var ponto: Vector2 = t.anterior.lerp(t.pos, melhor)
	match alvo_tipo:
		"respingo":
			t.vivo = false
			alvo.vivo = false
			_respingo_neutralizado(alvo.pos, t.vel * 0.15)
		"molecula":
			_tiro_na_molecula(t, alvo, ponto)
		"chefe":
			_tiro_no_chefe(t, alvo, ponto)


## Onde (de 0 a 1) o segmento de [param de] a [param ate] entra no círculo; 0
## se já começa dentro; -1 se não encosta.
static func _corte(de: Vector2, ate: Vector2, centro: Vector2, raio: float) -> float:
	if de.distance_squared_to(centro) <= raio * raio:
		return 0.0
	return Geometry2D.segment_intersects_circle(de, ate, centro, raio)


func _tiro_na_molecula(t, m, ponto: Vector2) -> void:
	var saida := {}
	var resultado: int = m.receber_tiro(t.natureza, ponto, saida)
	match resultado:
		Molecula.Resultado.DESVIO:
			var normal: Vector2 = (ponto - m.position).normalized()
			_projeteis.desviar(t, normal)
			_efeitos.faiscas(ponto, normal, Arte.INERTE, 4)
			_sons.tocar("desvio", randf_range(0.9, 1.1))
		Molecula.Resultado.ACERTO:
			t.vivo = false
			_grupo_arrancado(m, saida["grupo_pos"], t.vel)
			# A fórmula nova sobe da molécula: H₂SO₄ -> HSO₄⁻.
			if _efeitos.textos_vivos() < TEXTOS_DE_QUIMICA_ATE:
				_efeitos.texto(m.position + Vector2(0, -m.raio_de_tiro() - 6.0), m.formula(),
					Arte.BRANCO, 22, 0.8, 60.0)
		Molecula.Resultado.NEUTRALIZADA:
			t.vivo = false
			_grupo_arrancado(m, saida["grupo_pos"], t.vel)
			_molecula_neutralizada(m)


## Um H (ou OH) arrancado: a gotinha de água, as faíscas verdes e o "bloop".
func _grupo_arrancado(m, onde: Vector2, vel_do_tiro: Vector2) -> void:
	_efeitos.agua(onde, vel_do_tiro.normalized() * 120.0)
	_efeitos.faiscas(onde, -vel_do_tiro.normalized(), Arte.NEUTRO, 5)
	_efeitos.anel(onde, Arte.NEUTRO, 4.0, 26.0, 0.25, 3.0)
	var restam: int = m.grupos
	_sons.tocar("agua", 1.0 + (m.grupos_iniciais - restam) * 0.12)
	_t_cadeia = JANELA_DA_CADEIA
	tremer(0.04)


func _molecula_neutralizada(m, pela_bomba: bool = false) -> void:
	var porte: int = m.porte
	var forca: float = [1.0, 1.6, 2.2][porte]
	_efeitos.explosao(m.position, m.cores_dos_pedacos(), forca)
	_sons.tocar("neutraliza_grande" if porte == Molecula.Porte.GRANDE else "neutraliza",
		randf_range(0.92, 1.08))
	tremer([0.12, 0.2, 0.3][porte])
	if not pela_bomba:
		congelar([0.02, 0.035, 0.055][porte])

	cadeia += 1
	_t_cadeia = JANELA_DA_CADEIA
	var ganho: int = m.grupos_iniciais * PONTOS_POR_GRUPO * multiplicador()
	_somar(ganho)
	_efeitos.texto(m.position + Vector2(0, -12), "+%d" % ganho, _cor_dos_pontos(), 33 if porte > 0 else 22)
	# O íon que sobrou (o "sal" da reação), apagado, subindo devagar.
	if _efeitos.textos_vivos() < TEXTOS_DE_QUIMICA_ATE:
		_efeitos.texto(m.position + Vector2(0, 26), m.formula(),
			Arte.COR_NUCLEO.get(m.dados()["nucleo"], Arte.BRANCO), 22, 1.1, 30.0)

	if m.dados().get("solta_fosfato", false):
		_coletaveis.soltar(Coletaveis.FOSFATO, m.position)
		if not _ja_viu_fosfato:
			_ja_viu_fosfato = true
			_hud.mensagem("SOBROU FOSFATO PO₄³⁻. RECOLHA!", Arte.FOSFATO, 3.0)
	if not String(m.item).is_empty():
		_soltar_item(m.item, m.position + Vector2(0, -10))


func _respingo_neutralizado(onde: Vector2, vel: Vector2) -> void:
	_efeitos.agua(onde, vel, 0.75)
	_efeitos.anel(onde, Arte.NEUTRO, 3.0, 18.0, 0.2, 2.0)
	_sons.tocar("respingo_neutralizado", randf_range(0.9, 1.2))
	if _pontos_livres():
		_somar(PONTOS_POR_RESPINGO)


func _tiro_no_chefe(t, parte: Dictionary, ponto: Vector2) -> void:
	var resultado: int = _chefe.receber_tiro(t.natureza, parte)
	match resultado:
		Chefe.Resultado.ACERTO:
			t.vivo = false
			_efeitos.faiscas(ponto, -t.vel.normalized(), Arte.BASE.lerp(Arte.BRANCO, 0.4), 3)
			_sons.tocar("chefe_acerto", randf_range(0.9, 1.15))
			if randf() < 0.18:
				_efeitos.agua(ponto, -t.vel.normalized() * 90.0, 0.8)
			tremer(0.015)
		Chefe.Resultado.PERDEU_H:
			t.vivo = false
			_chefe_perdeu_h(int(parte["i"]))
		Chefe.Resultado.DERROTADO:
			t.vivo = false
			_chefe_derrotado(int(parte["i"]))
		Chefe.Resultado.PROTONADO:
			t.vivo = false
			_efeitos.texto(ponto, "+H⁺", Arte.ACIDO.lightened(0.3), 22, 0.6, 50.0)
			_sons.tocar("chefe_protona", randf_range(0.95, 1.05))
		Chefe.Resultado.DESVIO:
			var normal: Vector2 = (ponto - Vector2(parte["pos"])).normalized()
			_projeteis.desviar(t, normal)
			_efeitos.faiscas(ponto, normal, Arte.INERTE, 3)
			_sons.tocar("desvio", randf_range(0.8, 1.0))
		_:
			pass


# ─────────────────────────────────────────────
#  A NAVE
# ─────────────────────────────────────────────

func _nave_atingida(dano: int, origem: Vector2) -> void:
	if ModoDev.ativo:
		return
	var resultado: String = _nave.levar_dano(dano)
	match resultado:
		"escudo":
			_sons.tocar("escudo")
			_efeitos.anel(_nave.position + Vector2(4, 2), Arte.NEUTRO, 60.0, 190.0, 0.45, 6.0)
			_efeitos.texto(_nave.position + Vector2(0, -70), "TAMPÃO", Arte.NEUTRO, 22, 0.8)
			_hud.piscar(Arte.NEUTRO, 0.25)
			tremer(0.3)
		"dano":
			_sons.tocar("dano")
			_efeitos.faiscas(_nave.ponto_do_hitbox(), (_nave.position - origem).normalized(),
				Color("ffd166"), 12)
			_efeitos.explosao(_nave.ponto_do_hitbox(), [Color("ffd166"), Arte.BRANCO, Color("ff8a3d")], 0.8,
				HudVital.ACENTO_CRITICO)
			_nave.empurrar((_nave.position - origem).normalized() * 420.0)
			_hud.piscar(HudVital.ACENTO_CRITICO, 0.45)
			tremer(0.55)
			congelar(0.07)
			if cadeia >= 2:
				_efeitos.texto(_nave.position + Vector2(0, -70), "CADEIA QUEBROU", Arte.INERTE, 22, 0.9)
			cadeia = 0


func _on_vida_mudou(vida: int, vida_maxima: int) -> void:
	_hud_nave.definir_vida(float(vida), float(vida_maxima))


## O bicarbonato (NaHCO₃): anfótero, reage com ácido E com base. Arranca um
## grupo de cada molécula da tela, apaga os respingos e morde o chefe.
func _usar_bicarbonato() -> void:
	if _nave.bombas <= 0:
		return
	_nave.bombas -= 1
	_hud.bombas_mudaram()
	_nave.invulneravel = maxf(_nave.invulneravel, 1.6)
	var origem: Vector2 = _nave.position + Vector2(40, 0)
	_sons.tocar("bomba")
	_hud.piscar(Arte.AGUA, 0.6)
	tremer(0.75)
	congelar(0.06)
	_efeitos.anel(origem, Arte.BRANCO, 20.0, 1500.0, 0.9, 14.0)
	_efeitos.anel(origem, Arte.AGUA, 10.0, 1100.0, 1.1, 8.0)
	_efeitos.anel(origem, Arte.NEUTRO, 0.0, 700.0, 1.2, 5.0)
	for k in 26:
		_efeitos.bolhas(Vector2(randf_range(80, 1520), randf_range(170, 820)), 4, 30.0)

	for r in _projeteis.respingos:
		if r.vivo:
			r.vivo = false
			_respingo_neutralizado(r.pos, Vector2.ZERO)
	for m in _moleculas_vivas():
		if not m.entrou:
			continue
		var saida := {}
		var resultado: int = m.receber_tiro(Arte.contraria(m.natureza), m.position, saida)
		if resultado == Molecula.Resultado.ACERTO or resultado == Molecula.Resultado.NEUTRALIZADA:
			_efeitos.agua(saida["grupo_pos"], Vector2.ZERO)
			_efeitos.bolhas(saida["grupo_pos"], 6)
			_t_cadeia = JANELA_DA_CADEIA
			if resultado == Molecula.Resultado.NEUTRALIZADA:
				_molecula_neutralizada(m, true)
	if _chefe != null:
		for par: Array in _chefe.dano_de_bomba(DANO_DA_BOMBA_NO_CHEFE):
			_efeitos.bolhas(_chefe.posicao_do_h(par[0]), 10, 20.0)
			if par[1] == Chefe.Resultado.PERDEU_H:
				_chefe_perdeu_h(par[0])
			elif par[1] == Chefe.Resultado.DERROTADO:
				_chefe_derrotado(par[0])


func _soltar_item(tipo: String, onde: Vector2) -> void:
	var casco := float(_nave.vida) / float(_nave.vida_maxima)
	if tipo == Coletaveis.CONCENTRACAO and _nave.nivel_maximo():
		tipo = Coletaveis.BICARBONATO if _nave.escudo else Coletaveis.TAMPAO
	if casco < CASCO_PEDE_REPARO and tipo != Coletaveis.CONCENTRACAO:
		tipo = Coletaveis.REPARO
	_coletaveis.soltar(tipo, onde)


func _pegou(tipo: String, onde: Vector2) -> void:
	var nome: String = Coletaveis.NOMES.get(tipo, "")
	match tipo:
		Coletaveis.CONCENTRACAO:
			if _nave.subir_nivel():
				nome = "%s %s" % [nome, _nave.rotulo_do_nivel()]
				_sons.tocar("powerup")
				_hud.nivel_subiu()
				_efeitos.anel(_nave.position, Arte.BRANCO, 40.0, 220.0, 0.5, 5.0)
			else:
				if _pontos_livres():
					_somar(PONTOS_POR_FRASCO_SOBRANDO * multiplicador())
				_sons.tocar("coleta")
		Coletaveis.TAMPAO:
			_nave.ligar_escudo()
			_sons.tocar("powerup", 0.9)
		Coletaveis.BICARBONATO:
			_nave.bombas = mini(_nave.bombas + 1, Nave.MAX_BOMBAS)
			_hud.bombas_mudaram()
			_sons.tocar("coleta", 0.9)
		Coletaveis.REPARO:
			_nave.curar(CURA_DO_REPARO)
			_sons.tocar("coleta", 1.1)
		Coletaveis.FOSFATO:
			if _pontos_livres():
				var ganho := PONTOS_POR_FOSFATO * multiplicador()
				_somar(ganho)
				nome = "+%d %s" % [ganho, nome]
			_sons.tocar("fosfato", randf_range(0.95, 1.1))
		Coletaveis.AMOSTRA:
			_pegou_a_amostra()
			return
	_efeitos.texto(onde + Vector2(0, -30), nome, Coletaveis._cor_do_item(tipo).lightened(0.2), 22, 1.0)


func _on_nave_destruida() -> void:
	if _encerrando:
		return
	_encerrando = true
	_menu.pode_pausar = false
	_diretor.parar()
	var onde: Vector2 = _nave.position
	_efeitos.explosao(onde, [Color("ffd166"), Arte.BRANCO, Color("ff8a3d"), Arte.INERTE], 4.5,
		HudVital.ACENTO_CRITICO)
	for k in 3:
		_explosoes_finais.append({"t": 0.18 * (k + 1), "pos": onde + Vector2(randf_range(-110, 110),
			randf_range(-40, 40)), "forca": 2.0})
	_sons.tocar("explosao_grande")
	_hud.piscar(HudVital.ACENTO_CRITICO, 0.7)
	tremer(1.0)
	camera_lenta(0.3, 1.0)

	await get_tree().create_timer(2.0).timeout
	# A música continua baixinha: no checkpoint ela segue de onde estava.
	TrilhaSonora.tocar(musica, volume_da_musica_db - 14.0, duracao_escurecer)
	await _fade.escurecer(duracao_escurecer)
	_fade.esconder_huds(self)
	await _falar(TIMELINE_DERROTA)
	get_tree().reload_current_scene()


# ─────────────────────────────────────────────
#  O DIRETOR CHAMA
# ─────────────────────────────────────────────

func criar_molecula(especie: String, pos: Vector2, extra: Dictionary) -> Node2D:
	var m := Molecula.new()
	m.configurar(especie, pos, extra)
	m.mundo = self
	_moleculas.add_child(m)
	return m


func setor_comecou(indice: int) -> void:
	_setor = indice
	SimuladorEstado.salvar_checkpoint(indice, pontos, _nave.nivel, _nave.bombas)
	var dados := Diretor.dados_do_setor(indice)
	_hud.anunciar(dados["titulo"], dados["nome"], dados["dica"], _cor_do_setor(indice))
	_sons.tocar("setor")
	_parallax.saltar(3.2, 1.3)
	tremer(0.2)


func chefe_chegando() -> void:
	_setor = Diretor.SETOR_DO_CHEFE
	SimuladorEstado.salvar_checkpoint(_setor, pontos, _nave.nivel, _nave.bombas)
	var dados := Diretor.dados_do_setor(_setor)
	_hud.anunciar(dados["titulo"], dados["nome"], dados["dica"], Arte.ACIDO, true, 3.4)
	_sons.tocar("alerta")
	_hud.piscar(Arte.ACIDO, 0.35)
	tremer(0.35)
	_parallax.ritmo(0.35)
	_espera_chefe = TEMPO_PARA_O_CHEFE_ENTRAR


func apressar_moleculas() -> void:
	for m in _moleculas_vivas():
		m.apressar()


## Uma molécula cuspiu um respingo (ácido cospe ácido, base cospe base).
func molecula_cuspiu(m, pos: Vector2, vel: Vector2) -> void:
	_projeteis.cuspir(pos, vel, m.natureza, 7.0)
	_sons.tocar("respingo", randf_range(0.9, 1.1))


## A cor do que o chefe cospe segue a espécie dele (chefe_fosforico.gd):
## vermelho no H₃PO₄, dos dois no H₂PO₄⁻, azul no HPO₄²⁻. O vermelho o OH⁻
## apaga, o azul só o H⁺.
func chefe_cuspiu(pos: Vector2, vel: Vector2, raio: float = 8.0, acel: float = 0.0,
		natureza: int = Arte.Natureza.ACIDO) -> void:
	_projeteis.cuspir(pos, vel, natureza, raio, acel)
	_sons.tocar("respingo", randf_range(0.7, 0.85))


# ─────────────────────────────────────────────
#  A CARGA PRINCIPAL
# ─────────────────────────────────────────────

func _soltar_chefe() -> void:
	_chefe = Chefe.new()
	_chefe.mundo = self
	_moleculas.add_child(_chefe)
	# Os pontos que faltam até a meta saem da carga: um pedaço por H, e o
	# último H leva o resto. Assim os 1000 chegam junto com a vitória.
	var falta := maxi(0, SimuladorEstado.PONTUACAO_ALVO - pontos)
	var pedaco := int(falta / 3.0)
	_pontos_do_chefe = [pedaco, pedaco, falta - pedaco * 2]
	_hs_pagos = 0


## Paga o pedaço do próximo H, na ordem em que eles caem. (Contar pelos H
## que sobraram não dá: um bicarbonato pode arrancar dois ou três de uma vez.)
func _pagar_h() -> int:
	var ganho: int = _pontos_do_chefe[mini(_hs_pagos, _pontos_do_chefe.size() - 1)]
	_hs_pagos += 1
	_somar(ganho)
	return ganho


func _chefe_perdeu_h(i: int) -> void:
	var onde: Vector2 = _chefe.posicao_do_h(i)
	_efeitos.explosao(onde, [Arte.ACIDO, Arte.BRANCO, Arte.NEUTRO], 3.0)
	for k in 4:
		_efeitos.agua(onde, Vector2.from_angle(randf() * TAU) * 160.0, 1.3)
	_sons.tocar("chefe_perde_h")
	_hud.piscar(Arte.BRANCO, 0.35)
	tremer(0.8)
	congelar(0.14)
	# A onda de choque apaga os respingos da tela: um respiro.
	for r in _projeteis.respingos:
		if r.vivo:
			r.vivo = false
			_efeitos.agua(r.pos, Vector2.ZERO, 0.6)
	var ganho := _pagar_h()
	_efeitos.texto(onde + Vector2(0, -30), "+%d" % ganho, _cor_dos_pontos(), 44, 1.2)
	_efeitos.texto(_chefe.position + Vector2(0, 40), _chefe.formula(), Arte.FOSFATO.lightened(0.3), 33, 1.4, 40.0)
	# A espécie nova cospe outra cor: avisa o porquê.
	match _chefe.quantos_h():
		2:
			_hud.mensagem("H₂PO₄⁻ É ANFÓTERO E COSPE ÁCIDO E BASE", Arte.BRANCO, 3.4)
		1:
			_hud.mensagem("HPO₄²⁻ JÁ É BASE. RESPINGO AZUL SÓ O H⁺ APAGA", Arte.BASE.lightened(0.4), 3.6)
	# A recompensa de cada H: escudo e bicarbonato (ou reparo, se precisar).
	_soltar_item(Coletaveis.TAMPAO if _chefe.quantos_h() == 2 else Coletaveis.BICARBONATO, onde)


func _chefe_derrotado(i: int) -> void:
	var onde: Vector2 = _chefe.posicao_do_h(i)
	var ganho := _pagar_h()
	_efeitos.texto(onde + Vector2(0, -30), "+%d" % ganho, _cor_dos_pontos(), 44, 1.4)
	_efeitos.explosao(onde, [Arte.ACIDO, Arte.BRANCO, Arte.NEUTRO], 3.5)
	_sons.tocar("explosao_grande")
	_hud.piscar(Arte.BRANCO, 0.8)
	tremer(1.0)
	congelar(0.25)
	camera_lenta(0.3, 2.4)
	_diretor.parar()
	for r in _projeteis.respingos:
		if r.vivo:
			r.vivo = false
			_efeitos.agua(r.pos, Vector2.ZERO, 0.6)
	# As explosões em cadeia, e no fim o PO₄³⁻ que sobra vira a amostra.
	var pontos_do_corpo: Array[Vector2] = _chefe.pontos_da_explosao()
	for k in pontos_do_corpo.size():
		_explosoes_finais.append({"t": 0.25 + k * 0.28, "pos": pontos_do_corpo[k], "forca": 2.6})
	_explosoes_finais.append({"t": 0.25 + pontos_do_corpo.size() * 0.28 + 0.2, "pos": _chefe.position,
		"forca": 4.0, "amostra": true})
	_hud.anunciar("NEUTRALIZADO", "PO₄³⁻", "Sobrou o fosfato. É o fósforo do CHONPS!", Arte.FOSFATO, false, 3.2)


func _atualizar_explosoes_finais(delta: float) -> void:
	var i := 0
	while i < _explosoes_finais.size():
		var e: Dictionary = _explosoes_finais[i]
		e["t"] -= delta
		if e["t"] > 0.0:
			i += 1
			continue
		_explosoes_finais.remove_at(i)
		_efeitos.explosao(e["pos"], [Arte.FOSFATO, Arte.BRANCO, Arte.ACIDO, Arte.NEUTRO], e["forca"])
		_sons.tocar("neutraliza_grande", randf_range(0.8, 1.0))
		tremer(0.5)
		if e.get("amostra", false) and _chefe != null:
			var onde: Vector2 = _chefe.position
			_chefe.queue_free()
			_chefe = null
			_coletaveis.soltar(Coletaveis.AMOSTRA, onde)
			_sons.tocar("fosfato", 0.8)


func _pegou_a_amostra() -> void:
	_sons.tocar("vitoria")
	_hud.piscar(Arte.FOSFATO, 0.6)
	tremer(0.4)
	_efeitos.anel(_nave.position, Arte.FOSFATO, 30.0, 400.0, 0.8, 8.0)
	_efeitos.texto(_nave.position + Vector2(0, -80), "AMOSTRA DE FÓSFORO", Arte.FOSFATO, 33, 2.0, 30.0)
	pontos = maxi(pontos, SimuladorEstado.PONTUACAO_ALVO)
	_hud.pontos_subiram()
	_menu.atualizar_pontuacao(pontos, SimuladorEstado.PONTUACAO_ALVO)
	_vencer()


# ─────────────────────────────────────────────
#  OS FINAIS
# ─────────────────────────────────────────────

func _vencer() -> void:
	if _encerrando:
		return
	_encerrando = true
	_menu.pode_pausar = false
	_nave.desligar()
	_nave.invulneravel = 99.0
	var primeira_vez := not SimuladorEstado.ja_completou
	SimuladorEstado.ja_completou = true
	SimuladorEstado.apagar_checkpoint()
	SimuladorEstado.fosforo_pendente = not Progresso.conquistou_celula("P")
	_hud.anunciar("SIMULAÇÃO CONCLUÍDA", "%d PONTOS" % pontos, "Missão cumprida, piloto!", Arte.NEUTRO,
		false, 3.6)
	_parallax.ritmo(1.0)

	# A nave sai voando pela direita.
	await get_tree().create_timer(1.6).timeout
	_parallax.saltar(4.0, 2.0)
	var saida := create_tween()
	saida.tween_property(_nave, "position:x", 2000.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(1.6).timeout
	await _apagar()
	await _falar(TIMELINE_VITORIA if primeira_vez else TIMELINE_VITORIA_DE_NOVO)
	_voltar_para_o_foguete()


func _on_saida_pedida() -> void:
	if _encerrando:
		return
	_encerrando = true
	_nave.desligar()
	_diretor.parar()
	await _apagar()
	await _falar(TIMELINE_SAIDA)
	_voltar_para_o_foguete()


func _apagar() -> void:
	TrilhaSonora.parar(duracao_escurecer)
	await _fade.escurecer(duracao_escurecer)
	_jogo_rodando = false
	# Some com o HUD para o Dr. Chico falar numa tela totalmente preta.
	_fade.esconder_huds(self)


func _falar(timeline: String) -> void:
	Dialogic.VAR.set_variable("reveal_name", "Dr. Chico")
	Dialogic.start(timeline)
	await Dialogic.timeline_ended


func _voltar_para_o_foguete() -> void:
	SimuladorEstado.registrar_saida()
	# A tela já está preta desde o "_apagar()": o world3 clareia na chegada.
	FadeTela.chegada_escura = true
	var destino := SimuladorEstado.cena_de_retorno
	if destino.is_empty():
		destino = CENA_PADRAO_DE_RETORNO
	get_tree().change_scene_to_file(destino)


# ─────────────────────────────────────────────
#  TEMPO E TREMOR
# ─────────────────────────────────────────────

## Congela o jogo por [param segundos] (a pancada de um golpe forte).
func congelar(segundos: float) -> void:
	_congelado = maxf(_congelado, segundos)


## Câmera lenta: o jogo anda a [param escala] por [param segundos].
func camera_lenta(escala: float, segundos: float) -> void:
	_escala_lenta = escala
	_lento = maxf(_lento, segundos)


## Soma "trauma" ao tremor de tela (0 a 1). O tremor é o quadrado do trauma:
## os pequenos quase não se sentem, os grandes chacoalham.
func tremer(quanto: float) -> void:
	_trauma = minf(1.0, _trauma + quanto)


func _atualizar_tremor(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - delta * 1.5)
	var forca := _trauma * _trauma
	_ruido_t += delta * 40.0
	var desvio := Vector2(_ruido.get_noise_2d(_ruido_t, 0.0), _ruido.get_noise_2d(0.0, _ruido_t)) * 26.0 * forca
	var giro := _ruido.get_noise_2d(_ruido_t * 0.7, 99.0) * 0.025 * forca
	_mundo.transform = Transform2D(giro, CENTRO + desvio) * Transform2D(0.0, -CENTRO)
	_parallax.offset = desvio * 0.45


# ─────────────────────────────────────────────
#  CONSULTAS (o HUD e o diretor leem)
# ─────────────────────────────────────────────

func multiplicador() -> int:
	var m := 1
	for degrau: int in DEGRAUS_DA_CADEIA:
		if cadeia >= degrau:
			m += 1
	return m


func falta_para_o_proximo_multiplicador() -> int:
	for degrau: int in DEGRAUS_DA_CADEIA:
		if cadeia < degrau:
			return degrau - cadeia
	return 0


func fracao_da_cadeia() -> float:
	return clampf(_t_cadeia / JANELA_DA_CADEIA, 0.0, 1.0)


func setor_atual() -> int:
	return _setor


func nave() -> Node2D:
	return _nave


func chefe() -> Node2D:
	return _chefe


func chefe_na_tela() -> bool:
	return _chefe != null and not _chefe.derrotado


func _moleculas_vivas() -> Array:
	var lista: Array = []
	for filho in _moleculas.get_children():
		if filho is Molecula and not filho.morta:
			lista.append(filho)
	return lista


## Tira da árvore quem já foi neutralizado ou saiu da tela.
func _recolher_mortas() -> void:
	for filho in _moleculas.get_children():
		if filho is Molecula and filho.morta and not filho.is_queued_for_deletion():
			filho.queue_free()


## Fora da carga principal os pontos correm soltos. Nela, só o chefe paga (a
## conta dos pedaços fecha os 1000 junto com a vitória, ver _soltar_chefe).
func _pontos_livres() -> bool:
	return _setor < Diretor.SETOR_DO_CHEFE and _chefe == null and _espera_chefe < 0.0


func _somar(quanto: int) -> void:
	if quanto <= 0:
		return
	pontos += quanto
	_hud.pontos_subiram()
	_menu.atualizar_pontuacao(pontos, SimuladorEstado.PONTUACAO_ALVO)


func _cor_dos_pontos() -> Color:
	return [Color("92e8c0"), Color("ffd166"), Color("ff9f6b")][multiplicador() - 1]


func _cor_do_setor(indice: int) -> Color:
	return [Color("92e8c0"), Color("8fb8ff"), Color("ffd166"), Color("ff9f6b")][clampi(indice, 0, 3)]


## No jogo rodado pelo editor, com o modo dev ligado (F1): N leva o placar à
## marca do setor (para chegar no chefe sem jogar tudo).
func _atalhos_de_teste() -> void:
	if not OS.is_debug_build() or not ModoDev.ativo:
		return
	if Input.is_action_just_pressed(&"debug_coletar_tudo") and _chefe == null:
		pontos = maxi(pontos, Diretor.marca_do_setor(_setor))
		_menu.atualizar_pontuacao(pontos, SimuladorEstado.PONTUACAO_ALVO)
