extends Control

# --- O HUD DA FASE DA NAVE ---
#
# O casco continua sendo a peça de sempre (HudNave, a HudVital no modo NAVE,
# no canto de cima à esquerda). Este nó desenha o resto, na mesma linguagem
# (EstiloHUD): texto claro com contorno escuro direto em cima do cenário e
# barras chapadas com a sombra dura embaixo.
#
#   em cima, no meio     o PLACAR: os pontos e a barra até 1000, dividida nos
#                        setores (o último trecho é a carga principal)
#   embaixo do casco     a CONCENTRAÇÃO dos canhões (0,1 M a 6 M), os
#                        BICARBONATOS (as bombas) e o TAMPÃO, se estiver ligado
#   em cima, à direita   a CADEIA: neutralizações seguidas multiplicam os pontos
#   embaixo, à esquerda  as TECLAS: cada canhão com a cor e o íon dele
#   no meio da tela      os ANÚNCIOS (setor novo, alerta do chefe, vitória)
#   embaixo, no meio     a barra do CHEFE: um trecho para cada H
#
# Ninguém empurra números para cá: o HUD lê o simulador ("sim") a cada quadro.

const Arte := preload("res://scripts/simulador/arte_simulador.gd")
const Coletaveis := preload("res://scripts/simulador/coletaveis_simulador.gd")
const Diretor := preload("res://scripts/simulador/diretor_de_ondas.gd")
const Nave := preload("res://scripts/simulador/nave_player.gd")
const FONTE := preload("res://assets/fonts/ari-w9500-display.ttf")

const PLACAR := Rect2(520, 62, 560, 24)
const COR_PONTOS := Color("92e8c0")
const COR_CADEIA := Color("ffd166")
const COR_CHEFE := Color(1.0, 0.70, 0.30)
## O que fica embaixo do casco.
const X_STATUS := 28.0
const Y_STATUS := 132.0
const DURACAO_ANUNCIO := 3.0

## O simulador (simulador_lua.gd).
var sim: Node = null

var _t: float = 0.0
var _pontos_exibidos: float = 0.0
var _pulo_pontos: float = 0.0
var _anuncio: Dictionary = {}
var _anuncio_t: float = 0.0
var _clarao_cor: Color = Color.WHITE
var _clarao: float = 0.0
var _pulo_nivel: float = 0.0
var _pulo_bombas: float = 0.0
var _pulo_cadeia: float = 0.0
var _multiplicador_antes: int = 1
var _chefe_visivel: float = 0.0
var _mensagem: String = ""
var _mensagem_t: float = 0.0
var _mensagem_cor: Color = Color.WHITE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_criar_sombra_do_topo()


## O planeta do fundo passa atrás do placar, e nas nuvens dele as letras
## pequenas (CONCENTRAÇÃO, BICARBONATO) somem. A sombra escurece o alto da
## tela, atrás de TODO o HUD (o casco também, que é outro nó): por isso ela
## é a primeira filha do HudRaiz, e não um desenho deste nó.
func _criar_sombra_do_topo() -> void:
	var raiz := get_parent()
	if raiz == null:
		return
	var sombra := Control.new()
	sombra.name = "SombraDoTopo"
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sombra.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sombra.draw.connect(func() -> void:
		var escuro := Color(0.03, 0.02, 0.05, 0.62)
		var meio := Color(escuro, 0.34)
		var nada := Color(escuro, 0.0)
		var l := 1600.0
		sombra.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(l, 0), Vector2(l, 110), Vector2(0, 110)]),
			PackedColorArray([escuro, escuro, meio, meio]))
		sombra.draw_polygon(PackedVector2Array([Vector2(0, 110), Vector2(l, 110), Vector2(l, 250), Vector2(0, 250)]),
			PackedColorArray([meio, meio, nada, nada])))
	raiz.add_child.call_deferred(sombra)
	raiz.move_child.call_deferred(sombra, 0)


func _process(delta: float) -> void:
	_t += delta
	_pulo_pontos = maxf(0.0, _pulo_pontos - delta * 4.0)
	_pulo_nivel = maxf(0.0, _pulo_nivel - delta * 2.5)
	_pulo_bombas = maxf(0.0, _pulo_bombas - delta * 2.5)
	_pulo_cadeia = maxf(0.0, _pulo_cadeia - delta * 4.0)
	_clarao = maxf(0.0, _clarao - delta * 3.2)
	_mensagem_t = maxf(0.0, _mensagem_t - delta)
	if not _anuncio.is_empty():
		_anuncio_t += delta
		if _anuncio_t >= float(_anuncio.get("duracao", DURACAO_ANUNCIO)):
			_anuncio = {}
	if sim != null:
		var alvo := float(sim.pontos)
		_pontos_exibidos = move_toward(_pontos_exibidos, alvo, maxf(60.0, absf(alvo - _pontos_exibidos) * 8.0) * delta)
		var mult: int = sim.multiplicador()
		if mult > _multiplicador_antes:
			_pulo_cadeia = 1.0
		_multiplicador_antes = mult
		var chefe_ligado: bool = sim.chefe_na_tela()
		_chefe_visivel = move_toward(_chefe_visivel, 1.0 if chefe_ligado else 0.0, delta * 2.0)
	queue_redraw()


# ─────────────────────────────────────────────
#  API (o simulador chama)
# ─────────────────────────────────────────────

## Anúncio no meio da tela. [param alerta]: o do chefe (pisca em vermelho).
func anunciar(titulo: String, nome: String, dica: String, cor: Color, alerta: bool = false,
		duracao: float = DURACAO_ANUNCIO) -> void:
	_anuncio = {"titulo": titulo, "nome": nome, "dica": dica, "cor": cor, "alerta": alerta,
		"duracao": duracao}
	_anuncio_t = 0.0


## Tela inteira piscando numa cor (bomba, dano, vitória).
func piscar(cor: Color, forca: float = 0.5) -> void:
	_clarao_cor = cor
	_clarao = maxf(_clarao, clampf(forca, 0.0, 1.0))


func pontos_subiram() -> void:
	_pulo_pontos = 1.0


func nivel_subiu() -> void:
	_pulo_nivel = 1.0


func bombas_mudaram() -> void:
	_pulo_bombas = 1.0


## Uma linha curta no meio, embaixo dos anúncios ("CHECKPOINT").
func mensagem(texto: String, cor: Color = Arte.BRANCO, duracao: float = 2.0) -> void:
	_mensagem = texto
	_mensagem_t = duracao
	_mensagem_cor = cor


func pontos_exibidos() -> int:
	return roundi(_pontos_exibidos)


# ─────────────────────────────────────────────
#  DESENHO
# ─────────────────────────────────────────────

func _draw() -> void:
	if sim == null:
		return
	_desenhar_aviso_de_casco()
	_desenhar_placar()
	_desenhar_status()
	_desenhar_cadeia()
	_desenhar_teclas()
	if _chefe_visivel > 0.0:
		_desenhar_chefe(_chefe_visivel)
	if not _anuncio.is_empty():
		_desenhar_anuncio()
	if _mensagem_t > 0.0:
		var alfa := minf(1.0, _mensagem_t * 2.0)
		Arte.desenhar_texto(self, Vector2(800, 560), _mensagem, 22, _mensagem_cor, alfa, 6)
	if _clarao > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(_clarao_cor, _clarao_cor.a * _clarao * 0.55))


## O placar: os pontos, a meta, e a barra com a rota inteira.
func _desenhar_placar() -> void:
	var pontos := pontos_exibidos()
	var meta := SimuladorEstado.PONTUACAO_ALVO

	# "PONTOS" à esquerda, o número grande à direita, a meta miúda depois dele.
	EstiloHUD.rotulo(self, FONTE, Vector2(PLACAR.position.x, 50.0), "PONTOS", 22)
	var txt_meta := " / %d" % meta
	var larg_meta := FONTE.get_string_size(txt_meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var txt := "%04d" % pontos
	var tam := 33 + roundi(_pulo_pontos * 11.0)
	var larg := FONTE.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var x_fim := PLACAR.end.x
	EstiloHUD.rotulo(self, FONTE, Vector2(x_fim - larg_meta, 50.0), txt_meta, 22,
		EstiloHUD.com_alfa(EstiloHUD.CLARO, 0.75))
	EstiloHUD.rotulo(self, FONTE, Vector2(x_fim - larg_meta - larg, 52.0), txt, tam,
		COR_PONTOS.lerp(Arte.BRANCO, _pulo_pontos * 0.7))

	# A barra.
	var barra := PLACAR
	EstiloHUD.bloco(self, Rect2(barra.position + Vector2(0, EstiloHUD.QUEDA), barra.size), EstiloHUD.SOMBRA_DURA)
	EstiloHUD.bloco(self, barra, EstiloHUD.CONTORNO)
	var miolo := barra.grow(-EstiloHUD.MOLDURA)
	draw_rect(miolo, HudVital.TRILHO)
	var fracao := clampf(float(pontos) / float(meta), 0.0, 1.0)
	var x_cheio := roundf(miolo.size.x * fracao)
	if x_cheio > 0.0:
		var cheio := Rect2(miolo.position, Vector2(x_cheio, miolo.size.y))
		draw_rect(cheio, COR_PONTOS)
		draw_rect(Rect2(cheio.position.x, cheio.end.y - 4.0, cheio.size.x, 4.0), COR_PONTOS.darkened(0.25))
	# O trecho do chefe, em laranja, por baixo do que já foi cheio.
	var x_chefe := miolo.position.x + roundf(miolo.size.x * float(Diretor.marca_do_setor(3)) / meta)
	if x_cheio < miolo.size.x:
		var inicio := maxf(x_chefe, miolo.position.x + x_cheio)
		draw_rect(Rect2(inicio, miolo.position.y, miolo.end.x - inicio, miolo.size.y),
			EstiloHUD.com_alfa(COR_CHEFE, 0.22))

	# Os riscos dos setores e o número de cada trecho, embaixo da barra.
	var setor_atual: int = sim.setor_atual()
	var inicio_trecho := miolo.position.x
	for i in Diretor.SETORES.size() + 1:
		var marca := Diretor.marca_do_setor(i)
		var x := miolo.position.x + roundf(miolo.size.x * float(marca) / meta)
		if i < Diretor.SETORES.size():
			draw_rect(Rect2(x - 1.0, miolo.position.y - 2.0, 3.0, miolo.size.y + 4.0), EstiloHUD.CONTORNO)
		var meio := (inicio_trecho + x) * 0.5
		var ativo := i == setor_atual
		var alfa := 1.0 if ativo else (0.55 if i < setor_atual else 0.4)
		if i == Diretor.SETORES.size():
			# A carga principal: a bolinha laranja do P.
			Arte.desenhar_esfera(self, Vector2(meio, barra.end.y + 16.0), 8, Arte.FOSFATO,
				Color(1, 1, 1, alfa))
			Arte.desenhar_texto(self, Vector2(meio, barra.end.y + 20.0), "P", 11, Arte.BRANCO, alfa, 3)
		else:
			Arte.desenhar_texto(self, Vector2(meio, barra.end.y + 22.0), str(i + 1), 11,
				COR_PONTOS if ativo else EstiloHUD.CLARO, alfa, 4)
		if ativo:
			var pulso := 0.5 + 0.5 * sin(_t * 5.0)
			draw_rect(Rect2(inicio_trecho + 1.0, barra.end.y + 2.0, x - inicio_trecho - 2.0, 2.0),
				EstiloHUD.com_alfa(COR_PONTOS if i < Diretor.SETORES.size() else COR_CHEFE, 0.5 + 0.5 * pulso))
		inicio_trecho = x


## Embaixo do casco: a concentração, os bicarbonatos e o tampão.
func _desenhar_status() -> void:
	var nave: Node = sim.nave()
	if nave == null:
		return
	var y := Y_STATUS
	# CONCENTRAÇÃO 1 M e os cinco tracinhos.
	var x := X_STATUS
	x += EstiloHUD.rotulo(self, FONTE, Vector2(x, y), "CONCENTRAÇÃO", 11) + 10.0
	var rotulo: String = nave.rotulo_do_nivel()
	var tam := 22 + roundi(_pulo_nivel * 11.0)
	x += EstiloHUD.rotulo(self, FONTE, Vector2(x, y + 4.0), rotulo, tam,
		Arte.BRANCO.lerp(COR_CADEIA, _pulo_nivel)) + 12.0
	var total: int = Nave.NIVEIS.size()
	for i in total:
		var r := Rect2(x + i * 14.0, y - 12.0, 10.0, 14.0)
		EstiloHUD.bloco(self, r.grow(2.0), EstiloHUD.CONTORNO)
		if i <= int(nave.nivel):
			# Metade de cada cor: as duas soluções dos canhões.
			draw_rect(Rect2(r.position, Vector2(r.size.x * 0.5, r.size.y)), Arte.ACIDO)
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5, 0), Vector2(r.size.x * 0.5, r.size.y)), Arte.BASE)
		else:
			draw_rect(r, HudVital.TRILHO)

	# Os bicarbonatos (as bombas), com a tecla.
	y += 34.0
	x = X_STATUS
	x += EstiloHUD.rotulo(self, FONTE, Vector2(x, y), "BICARBONATO", 11) + 14.0
	for i in Nave.MAX_BOMBAS:
		var centro := Vector2(x + 13.0 + i * 30.0, y - 4.0)
		var tem := i < int(nave.bombas)
		var escala := 0.82 * (1.0 + (_pulo_bombas * 0.25 if tem and i == int(nave.bombas) - 1 else 0.0))
		if tem:
			Coletaveis.desenhar_item(self, Coletaveis.BICARBONATO, centro, _t, escala)
		else:
			draw_arc(centro, 10.0, 0.0, TAU, 16, EstiloHUD.com_alfa(EstiloHUD.CLARO, 0.3), 2.0)
	x += Nave.MAX_BOMBAS * 30.0 + 8.0
	EstiloHUD.tecla_da_acao(self, FONTE, Vector2(x + 16.0, y - 4.0), BotoesControle.tecla_da_acao(&"interact"),
		&"interact", EstiloHUD.CLARO, 1.0 if int(nave.bombas) > 0 else 0.35, 15, false)

	# O tampão.
	if nave.escudo:
		y += 34.0
		var pulso := 0.5 + 0.5 * sin(_t * 4.0)
		Coletaveis.desenhar_item(self, Coletaveis.TAMPAO, Vector2(X_STATUS + 13.0, y - 4.0), _t, 0.82)
		EstiloHUD.rotulo(self, FONTE, Vector2(X_STATUS + 34.0, y), "TAMPÃO LIGADO", 11,
			Arte.NEUTRO.lerp(Arte.BRANCO, pulso * 0.4))


## A cadeia: aparece com 2 neutralizações seguidas e cresce com o
## multiplicador.
func _desenhar_cadeia() -> void:
	var cadeia: int = sim.cadeia
	if cadeia < 2:
		return
	var mult: int = sim.multiplicador()
	var restante: float = sim.fracao_da_cadeia()
	var direita := 1572.0
	var tam := 44 + roundi(_pulo_cadeia * 22.0)
	var txt := "×%d" % mult
	var cor := Arte.BRANCO if mult <= 1 else COR_CADEIA.lerp(Arte.ACIDO, float(mult - 2) * 0.4)
	var larg := FONTE.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	EstiloHUD.rotulo(self, FONTE, Vector2(direita - larg, 66.0), txt, tam, cor)
	var txt_cadeia := "CADEIA %d" % cadeia
	var larg_cadeia := FONTE.get_string_size(txt_cadeia, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	EstiloHUD.rotulo(self, FONTE, Vector2(direita - larg_cadeia, 86.0), txt_cadeia, 11)
	# O tempo que falta para a cadeia quebrar.
	var barra := Rect2(direita - 120.0, 94.0, 120.0, 8.0)
	EstiloHUD.bloco(self, barra, EstiloHUD.CONTORNO)
	var miolo := barra.grow(-2.0)
	draw_rect(miolo, HudVital.TRILHO)
	draw_rect(Rect2(miolo.position, Vector2(roundf(miolo.size.x * restante), miolo.size.y)), cor)
	# O próximo degrau do multiplicador.
	var falta: int = sim.falta_para_o_proximo_multiplicador()
	if falta > 0:
		var txt_falta := "×%d em %d" % [mult + 1, falta]
		var larg_falta := FONTE.get_string_size(txt_falta, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		EstiloHUD.rotulo(self, FONTE, Vector2(direita - larg_falta, 122.0), txt_falta, 11,
			EstiloHUD.com_alfa(EstiloHUD.CLARO, 0.6))


## As teclas dos canhões, no canto de baixo. Somem um pouco quando a nave
## passa por cima delas.
func _desenhar_teclas() -> void:
	var nave: Node = sim.nave()
	var alfa := 1.0
	if nave != null and nave.position.x < 760.0 and nave.position.y > 700.0:
		alfa = 0.25
	var y := 862.0
	# A borda esquerda da primeira tecla, alinhada com o CONCENTRAÇÃO lá de cima.
	var x := 28.0
	var agora := Time.get_ticks_msec() / 1000.0
	for canhao: Array in [[&"shoot", "OH⁻", Arte.BASE, Arte.Natureza.BASE],
			[&"shoot_special", "H⁺", Arte.ACIDO, Arte.Natureza.ACIDO]]:
		var aceso: bool = nave != null and int(nave.ultimo_disparo) == canhao[3] \
			and agora - float(nave.tempo_do_ultimo_disparo) < 0.15
		# A tecla do mapa de entrada (ESPAÇO, ENTER); de controle na mão, o
		# botão desenhado (✕, △). Ela é desenhada pelo centro e a largura muda
		# com o nome: mede antes (invisível, fora da tela) para a borda
		# esquerda ficar em x.
		var tecla := BotoesControle.tecla_da_acao(canhao[0])
		var largura := EstiloHUD.tecla_da_acao(self, FONTE, Vector2(-1000, -1000), tecla, canhao[0],
			EstiloHUD.CLARO, 0.0, 15, false)
		EstiloHUD.tecla_da_acao(self, FONTE, Vector2(x + largura * 0.5, y), tecla, canhao[0],
			EstiloHUD.CLARO, alfa, 15, false)
		var cx := x + largura + 10.0
		# A bolinha na cor do íon, e o íon escrito.
		var cor: Color = canhao[2]
		Arte.desenhar_esfera(self, Vector2(cx + 9.0, y), 8, cor, Color(1, 1, 1, alfa))
		if aceso:
			draw_arc(Vector2(cx + 9.0, y), 13.0, 0.0, TAU, 16, Color(cor.lightened(0.4), alfa), 3.0)
		var larg_ion := Arte.desenhar_formula(self, Vector2(cx + 24.0, y + 8.0), canhao[1], 22,
			cor.lightened(0.35), alfa, 6)
		x = cx + 24.0 + larg_ion + 46.0


## O anúncio no meio da tela: entra deslizando, segura e sai.
func _desenhar_anuncio() -> void:
	var dur := float(_anuncio.get("duracao", DURACAO_ANUNCIO))
	var t := _anuncio_t
	var entra := clampf(t / 0.3, 0.0, 1.0)
	var sai := clampf((dur - t) / 0.4, 0.0, 1.0)
	var alfa := minf(entra, sai)
	var desliza := (1.0 - (1.0 - pow(1.0 - entra, 3.0))) * 60.0 - (1.0 - sai) * 60.0
	var cor: Color = _anuncio["cor"]
	var alerta: bool = _anuncio["alerta"]
	var y := 330.0

	# A faixa escura atrás (como a barra dos comandos), da largura da tela.
	var faixa := Rect2(0, y - 70.0, size.x, 150.0)
	draw_rect(faixa, EstiloHUD.com_alfa(EstiloHUD.CONTORNO, 0.55 * alfa))
	draw_rect(Rect2(0, faixa.position.y, size.x, 3.0), EstiloHUD.com_alfa(cor, 0.8 * alfa))
	draw_rect(Rect2(0, faixa.end.y - 3.0, size.x, 3.0), EstiloHUD.com_alfa(cor, 0.8 * alfa))

	var titulo: String = _anuncio["titulo"]
	var cor_titulo := cor
	if alerta and fmod(_t, 0.5) < 0.25:
		cor_titulo = Arte.BRANCO
	Arte.desenhar_texto(self, Vector2(800 + desliza, y - 30.0), titulo, 22, cor_titulo, alfa, 6)
	Arte.desenhar_texto(self, Vector2(800 - desliza, y + 18.0), _anuncio["nome"], 44, Arte.BRANCO, alfa, 10)
	Arte.desenhar_texto(self, Vector2(800 + desliza * 0.5, y + 58.0), _anuncio["dica"], 22,
		cor.lerp(Arte.BRANCO, 0.45), alfa, 6)


## A barra do chefe: a fórmula de agora e um trecho para cada H.
func _desenhar_chefe(alfa: float) -> void:
	var chefe: Node = sim.chefe()
	if chefe == null:
		return
	var largura := 660.0
	var y := 832.0
	var x0 := 800.0 - largura * 0.5
	var nome := "ÁCIDO FOSFÓRICO"
	EstiloHUD.rotulo(self, FONTE, Vector2(x0, y - 12.0), nome, 22, EstiloHUD.com_alfa(EstiloHUD.CLARO, 1.0), alfa)
	var formula: String = chefe.formula()
	var larg_formula := Arte.largura_da_formula(formula, 22)
	Arte.desenhar_formula(self, Vector2(x0 + largura - larg_formula, y - 12.0), formula, 22, COR_CHEFE, alfa, 6)
	var fracoes: Array = chefe.fracoes()
	var vao := 10.0
	var trecho := (largura - vao * 2.0) / 3.0
	for i in 3:
		var r := Rect2(x0 + i * (trecho + vao), y, trecho, 22.0)
		EstiloHUD.bloco(self, Rect2(r.position + Vector2(0, EstiloHUD.QUEDA), r.size),
			EstiloHUD.com_alfa(EstiloHUD.SOMBRA_DURA, alfa))
		EstiloHUD.bloco(self, r, EstiloHUD.com_alfa(EstiloHUD.CONTORNO, alfa))
		var miolo := r.grow(-EstiloHUD.MOLDURA)
		draw_rect(miolo, EstiloHUD.com_alfa(HudVital.TRILHO, alfa))
		var f: float = fracoes[i]
		if f > 0.0:
			var cheio := Rect2(miolo.position, Vector2(roundf(miolo.size.x * f), miolo.size.y))
			draw_rect(cheio, EstiloHUD.com_alfa(Arte.ACIDO, alfa))
			draw_rect(Rect2(cheio.position.x, cheio.end.y - 3.0, cheio.size.x, 3.0),
				EstiloHUD.com_alfa(Arte.ACIDO.darkened(0.3), alfa))
		# Cada trecho é um H: a bolinha vermelha na ponta (cinza quando já saiu).
		var bolinha := Vector2(r.position.x + 2.0, r.get_center().y)
		Arte.desenhar_esfera(self, bolinha, 11, Arte.ACIDO if f > 0.0 else Arte.INERTE,
			Color(1, 1, 1, alfa))
		Arte.desenhar_texto(self, bolinha + Vector2(0, 5), "H", 11, Arte.BRANCO, alfa, 3)


## Casco baixo: as bordas da tela pulsam em vermelho.
func _desenhar_aviso_de_casco() -> void:
	var nave: Node = sim.nave()
	if nave == null or bool(nave.morta):
		return
	var fracao := float(nave.vida) / float(nave.vida_maxima)
	if fracao > 0.3:
		return
	var forca := (0.3 - fracao) / 0.3
	var pulso := 0.5 + 0.5 * sin(_t * 6.0)
	var cor := Color(HudVital.ACENTO_CRITICO, (0.12 + 0.16 * pulso) * (0.4 + forca * 0.6))
	for i in 6:
		var e := 6.0 + i * 7.0
		var c := Color(cor, cor.a * (1.0 - i / 6.0))
		draw_rect(Rect2(0, 0, size.x, e), c)
		draw_rect(Rect2(0, size.y - e, size.x, e), c)
		draw_rect(Rect2(0, 0, e, size.y), c)
		draw_rect(Rect2(size.x - e, 0, e, size.y), c)
