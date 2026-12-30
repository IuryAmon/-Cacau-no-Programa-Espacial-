extends Control

# --- O CIENTISTA NO CANTO DO PUZZLE (pedir a explicação de novo) ---
#
# O rosto do cientista, com o fone do rádio, numa ficha no canto de cima à
# direita das telas de computador da fase 1 (o domo do bumerangue e a gaiola
# do maçarico) — o espelho do "para fechar" do canto esquerdo. Clicou, ele
# explica aquele puzzle de novo, por cima da tela, com o holofote em cada
# coisa que ele cita (ver scripts/ui/explicacao_no_puzzle.gd).
#
# É só o DESENHO: quem lê o clique é o _input do puzzle (as telas pegam todo
# evento antes da interface), perguntando contem(pos). O puzzle também diz
# quando o mouse está em cima ("sobre"): a moldura acende âmbar, a ficha sobe
# um pouco e o cursor vira a mãozinha.
#
# COMO USAR: const BotaoDoCientista := preload(este arquivo); depois
# BotaoDoCientista.new() e add_child no RootControl da tela — ele mesmo se
# ancora no canto.
#
# ONDE MEXER: o recorte do rosto (ROSTO), o tamanho (LADO) e o lugar
# (MARGEM_DIREITA, MARGEM_DE_CIMA) estão logo abaixo.

const RETRATO := preload("res://assets/Cientista Assets/CientistaRadio.png")
## O rosto, recortado do retrato de 220 x 220 (em px da imagem). Vai na
## escala 1: o pixel da arte fica inteiro.
const ROSTO := Rect2(66, 14, 76, 76)
## A ficha inteira, com a moldura (px da tela).
const LADO := 84.0
## O meio da ficha fica a esta distância da borda direita: a mesma do meio do
## "para fechar" até a borda esquerda.
const MARGEM_DIREITA := 92.0
const MARGEM_DE_CIMA := 20.0
## O "?" no canto da ficha.
const LADO_DO_BALAO := 26.0
const COR_DO_BALAO := Color(1.0, 0.82, 0.25)
const FONTE := preload("res://assets/fonts/ari-w9500-display.ttf")
## Quanto a ficha sobe com o mouse em cima.
const SUBIDA := 2.0

## O mouse (ou o cursor do controle) está em cima.
var sobre: bool = false:
	set(v):
		if sobre != v:
			sobre = v
			queue_redraw()


func _init() -> void:
	name = "BotaoDoCientista"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -MARGEM_DIREITA - LADO * 0.5
	offset_right = -MARGEM_DIREITA + LADO * 0.5
	offset_top = MARGEM_DE_CIMA
	offset_bottom = MARGEM_DE_CIMA + LADO


## O ponto (coordenadas de tela, as do event.position) cai na ficha?
func contem(ponto: Vector2) -> bool:
	return is_visible_in_tree() and retangulo().has_point(ponto)


## Onde a ficha está, em coordenadas de tela (para o cursor do controle).
func retangulo() -> Rect2:
	return get_global_rect()


func _draw() -> void:
	var subida := SUBIDA if sobre else 0.0
	var ficha := Rect2(Vector2(0.0, -subida), size)
	EstiloHUD.ficha(self, ficha, 1.0, EstiloHUD.PAPEL, EstiloHUD.TINTA,
		EstiloHUD.MOLDURA, EstiloHUD.QUEDA + subida)
	var miolo := ficha.grow(-EstiloHUD.MOLDURA)
	# O rosto em escala 1, no meio do papel.
	var rosto := Rect2((miolo.get_center() - ROSTO.size * 0.5).round(), ROSTO.size)
	draw_texture_rect_region(RETRATO, rosto, ROSTO)
	if sobre:
		EstiloHUD.aro(self, ficha, COR_DO_BALAO, EstiloHUD.MOLDURA)
	# O "?" pendurado no canto de cima à direita, meio para fora da ficha.
	var balao := Rect2(Vector2(ficha.end.x - LADO_DO_BALAO * 0.6, ficha.position.y - LADO_DO_BALAO * 0.4),
		Vector2(LADO_DO_BALAO, LADO_DO_BALAO))
	EstiloHUD.bloco(self, Rect2(balao.position + Vector2(0.0, 2.0), balao.size), EstiloHUD.SOMBRA_DURA)
	EstiloHUD.bloco(self, balao, EstiloHUD.CONTORNO)
	EstiloHUD.bloco(self, balao.grow(-2.0), COR_DO_BALAO)
	var tamanho := 22
	var largura := FONTE.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	var base := balao.get_center() + Vector2(-largura * 0.5,
		(FONTE.get_ascent(tamanho) - FONTE.get_descent(tamanho)) * 0.5)
	draw_string(FONTE, base.round(), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, EstiloHUD.CONTORNO)
