class_name BlocosQueQuebram
extends ReferenceRect

# --- BLOCOS QUE QUEBRAM ---
#
# Pinte os tiles RACHADOS normalmente na camada Terreno. Quando a fase começa,
# todo tile rachado DENTRO deste retângulo vira um BlocoQueQuebra (ver
# bloco_que_quebra.gd) e sai do TileMap: a Cacau PISA nele e, um instante
# depois, ele se despedaça, com ela em cima ou não. Encostar, bater por baixo ou
# passar pelo ar não quebra. Quebrou, não volta mais. Só quando a fase recomeça
# (uma morte, ou sair e entrar) é que ele está lá de novo — senão quem morresse
# do outro lado ficava sem caminho.
#
# COMO EDITAR NO EDITOR
#   - O retângulo cobre a área em que vale. Para mais blocos, é só pintar mais
#     tiles rachados lá dentro.
#   - "fonte" e "tiles" dizem QUAIS tiles quebram: o ID da fonte no TileSet e as
#     posições dentro dela. No tileset das fases, a Tiles.png é a 4, e os
#     rachados são (4, 8) e (5, 8). Os lisos da mesma passarela, (4, 7) e
#     (5, 7), são chão comum.
#   - "largura_do_bloco" é de quantos em quantos tiles ele quebra (o desenho do
#     rachado tem 2).

const _BLOCO := preload("res://scripts/fases/bloco_que_quebra.gd")

## A camada de tiles de onde saem os blocos.
@export var camada: NodePath = ^"../Terreno"
## ID da fonte do TileSet em que estão os tiles rachados.
@export var fonte: int = 4
## As posições dos tiles rachados dentro da fonte.
@export var tiles: Array[Vector2i] = [Vector2i(4, 8), Vector2i(5, 8)]
@export_range(1, 8, 1) var largura_do_bloco: int = 2

@export_group("Quebra")
## Entre ela pisar e o bloco ruir, com ela em cima ou não (ele treme enquanto
## isso). Correndo, ela leva 0.18 s para passar por um bloco de 2 tiles.
@export_range(0.0, 2.0, 0.01, "suffix:s") var atraso: float = 0.45
## Tremor da câmera quando ele se solta (0 = nenhum).
@export_range(0.0, 20.0, 0.1) var tremor_camera: float = 2.5

@export_group("Sons")
@export var som_rachando: AudioStream = preload("res://sounds/drag.mp3")
@export var som_quebrando: AudioStream = preload("res://sounds/PLATAFORMA QUEBRANDO.mp3")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Adiado: a fase termina de montar tudo antes de os tiles virarem corpos.
	_gerar.call_deferred()


func _gerar() -> void:
	var mapa := get_node_or_null(camada) as TileMapLayer
	if mapa == null:
		push_warning("%s: não achei a camada de tiles em '%s'." % [name, camada])
		return

	var area := get_global_rect()
	var rachados := {}
	for c in mapa.get_used_cells_by_id(fonte):
		if mapa.get_cell_atlas_coords(c) in tiles \
				and area.has_point(mapa.to_global(mapa.map_to_local(c))):
			rachados[c] = true

	# Cada fileira seguida é fatiada de "largura_do_bloco" em "largura_do_bloco",
	# da esquerda para a direita.
	var numero := 0
	for c: Vector2i in rachados.keys():
		if rachados.has(c + Vector2i.LEFT):
			continue
		var x := c
		while rachados.has(x):
			var fatia: Array[Vector2i] = []
			while fatia.size() < largura_do_bloco and rachados.has(x):
				fatia.append(x)
				x += Vector2i.RIGHT
			numero += 1
			_criar_bloco(mapa, fatia, numero)


func _criar_bloco(mapa: TileMapLayer, celulas: Array[Vector2i], numero: int) -> void:
	var bloco: Node2D = _BLOCO.new()
	bloco.name = "%s_%d" % [name, numero]
	bloco.atraso = atraso
	bloco.tremor_camera = tremor_camera
	bloco.som_rachando = som_rachando
	bloco.som_quebrando = som_quebrando
	get_parent().add_child(bloco)
	bloco.montar(mapa, celulas)
	for c in celulas:
		mapa.erase_cell(c)
