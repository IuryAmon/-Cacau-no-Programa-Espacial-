class_name BlocoQueQuebra
extends StaticBody2D

# --- BLOCO QUE QUEBRA ---
#
# Um pedaço de chão rachado. A Cacau pisa, ele range, cede um pouco, treme e se
# despedaça logo depois, COM ELA EM CIMA ou não. Não volta.
#
# Não é montado à mão: o BlocosQueQuebram transforma os tiles rachados da área
# dele em blocos destes quando a fase começa (ver blocos_que_quebram.gd).
#
# CICLO
#   INTEIRO    esperando que ela PISE: os pés no topo dele, com o peso em cima.
#              Encostar de lado, bater por baixo, atravessar subindo ou passar
#              pelo ar não contam.
#   PISADO     conta "atraso" segundos a partir da primeira pisada, tremendo
#              cada vez mais. Nada para a contagem: nem pular, nem sair e voltar.
#   QUEBRADO   passou o atraso. A colisão some (quem estiver em cima cai junto) e
#              os cacos se soltam em sequência: a partir dos pés dela ou, se ela
#              já passou, do lado de onde ela veio para o lado em que ela foi.
#
# É de mão única, como as outras plataformas: dá para subir por baixo e para
# descer com S + ESPAÇO.
#
# OS CACOS são o próprio desenho do bloco, cortado em pedaços irregulares na
# grade de pixels da arte. Ficam prontos (e escondidos) desde a montagem, para
# não custar nada no quadro da quebra. Caem com gravidade, batem no que tiver
# embaixo, quicam, deitam e somem.

signal quebrou

enum Estado { INTEIRO, PISADO, QUEBRADO }

const MASCARA_CHAO := 1
## Do centro da Cacau até a sola.
const ATE_A_SOLA := 36.0
## Quanto a sola pode estar abaixo do topo e ainda ser "em cima" (na beirada, a
## cápsula dela desce um pouco).
const FOLGA_DA_SOLA := 4.0
## Quanto o centro dela passa da borda antes de ela ter saído do bloco.
const SOBRA_DO_PE := 9.0
## Quanto cede com o peso (px).
const AFUNDAMENTO := 2.0

## Área média de um caco, em pixels de arte (o bloco tem 32 x 16).
const AREA_DO_CACO := 40.0
## Do primeiro caco que se solta ao último.
const TEMPO_RUINDO := 0.2
const GRAVIDADE := 1500.0
const QUIQUE := 0.3
const ATRITO := 0.5
## Abaixo desta velocidade o caco fica deitado onde bateu.
const PARAR_ABAIXO_DE := 70.0
## Quanto o caco fica na cena, e em quanto tempo some no fim.
const VIDA_MIN := 1.5
const VIDA_MAX := 2.4
const TEMPO_SUMIR := 0.35
## Quantas batidas no chão levantam poeira, por bloco.
const BATIDAS_COM_POEIRA := 4
## O som da quebra começa aqui no arquivo (antes disso ele é mudo).
const INICIO_DO_SOM := 0.06

var atraso := 0.45
var tremor_camera := 2.5
var som_rachando: AudioStream
var som_quebrando: AudioStream

var estado := Estado.INTEIRO

var _tamanho := Vector2.ZERO
var _t := 0.0
## Há quanto tempo ela pisou.
var _pisado_ha := 0.0
## Onde ela está no bloco (x, a partir do centro), ou por onde saiu dele.
var _pe := 0.0
var _em_cima := false
var _no_chao := false
var _colisao: CollisionShape2D
var _visual: Node2D
var _pedacos: Node2D
var _cacos: Array[Dictionary] = []
var _poeira_pisado: CPUParticles2D
var _poeira_quebra: CPUParticles2D
var _lascas: CPUParticles2D
var _som_rachando: AudioStreamPlayer2D
var _som_quebrando: AudioStreamPlayer2D
var _batidas := 0


## Constrói o bloco a partir de uma fileira de células (quem apaga as células
## da camada é quem chamou). Precisa estar na árvore.
func montar(camada: TileMapLayer, celulas: Array[Vector2i]) -> void:
	var ts := camada.tile_set
	var tile := Vector2(ts.tile_size) * camada.global_scale
	_tamanho = Vector2(tile.x * celulas.size(), tile.y)
	var primeiro := camada.to_global(camada.map_to_local(celulas[0]))
	global_position = primeiro + Vector2((_tamanho.x - tile.x) * 0.5, 0.0)
	z_index = camada.z_index

	if ts.get_physics_layers_count() > 0:
		collision_layer = ts.get_physics_layer_collision_layer(0)
		collision_mask = ts.get_physics_layer_collision_mask(0)
	var retangulo := RectangleShape2D.new()
	retangulo.size = _tamanho
	_colisao = CollisionShape2D.new()
	_colisao.name = "Colisao"
	_colisao.shape = retangulo
	_colisao.one_way_collision = true
	add_child(_colisao)

	var desenho := _copiar_desenho(camada, celulas)
	_visual = Node2D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_pedacos = Node2D.new()
	_pedacos.name = "Cacos"
	_pedacos.visible = false
	_pedacos.z_index = 1
	add_child(_pedacos)
	for no: Node2D in [_visual, _pedacos]:
		no.light_mask = camada.light_mask
		no.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		no.modulate = camada.modulate

	var inteiro := Sprite2D.new()
	inteiro.texture = ImageTexture.create_from_image(desenho)
	inteiro.scale = camada.global_scale
	inteiro.light_mask = camada.light_mask
	_visual.add_child(inteiro)
	_cortar(desenho, camada.global_scale, camada.light_mask)

	_poeira_pisado = _criar_poeira("PoeiraPisado", 10, 0.6, false)
	_poeira_quebra = _criar_poeira("PoeiraQuebra", 16, 0.95, true)
	_lascas = _criar_lascas()
	_som_rachando = _criar_som("SomRachando", som_rachando, -10.0)
	_som_quebrando = _criar_som("SomQuebrando", som_quebrando, -6.0)

	# Os passos perguntam ao corpo que chão é este (ver som_passos.gd).
	if ts.get_custom_data_layer_by_name(SomPassos.CAMADA_DO_TILESET) >= 0:
		var dados := camada.get_cell_tile_data(celulas[0])
		var superficie := str(dados.get_custom_data(SomPassos.CAMADA_DO_TILESET)) if dados else ""
		if superficie != "":
			set_meta(SomPassos.META_DO_CORPO, StringName(superficie))


func _physics_process(delta: float) -> void:
	if _visual == null:
		return
	if estado == Estado.QUEBRADO:
		_mover_os_cacos(delta)
		return

	var ela := get_tree().get_first_node_in_group("player") as CharacterBody2D
	var pisando := ela != null and _pes_no_bloco(ela)
	if pisando:
		estado = Estado.PISADO
	if estado == Estado.INTEIRO:
		return

	_em_cima = ela != null and _ainda_em_cima(ela)
	if _em_cima:
		var meio := _tamanho.x * 0.5
		_pe = clampf(ela.global_position.x - global_position.x, -meio, meio)
	_pisado_ha += delta
	_ranger(pisando, delta)
	if _pisado_ha >= atraso:
		quebrar()


# --- PISADO ---

## Os pés dela neste bloco: ela está no chão, e o chão debaixo dela é este.
func _pes_no_bloco(ela: CharacterBody2D) -> bool:
	if not ela.is_on_floor() or not _ainda_em_cima(ela):
		return false
	var chao := ela.move_and_collide(Vector2.DOWN * FOLGA_DA_SOLA, true)
	return chao != null and chao.get_collider() == self


## Na direção do bloco e acima dele, no chão ou num pulo. De pé em outra
## plataforma mais alta ela já foi embora.
func _ainda_em_cima(ela: CharacterBody2D) -> bool:
	if absf(ela.global_position.x - global_position.x) > _tamanho.x * 0.5 + SOBRA_DO_PE:
		return false
	var acima := global_position.y - _tamanho.y * 0.5 - (ela.global_position.y + ATE_A_SOLA)
	return acima > -FOLGA_DA_SOLA and (acima < FOLGA_DA_SOLA or not ela.is_on_floor())


func _ranger(pisando: bool, delta: float) -> void:
	if pisando and not _no_chao:
		_som_rachando.pitch_scale = randf_range(0.75, 0.95)
		_som_rachando.play()
		_lascas.amount = 5
		_lascas.restart()
	_no_chao = pisando
	_poeira_pisado.emitting = true
	_t += delta
	# Treme de pixel em pixel de arte. Primeiro de vez em quando, um chão que
	# range. Da metade em diante é direto: está para cair.
	var cedendo := _pisado_ha > atraso * 0.5
	var treme := 2.0 if cedendo or fposmod(_t, 0.11) < 0.035 else 0.0
	_visual.position = Vector2(
		treme * (1.0 if randf() < 0.5 else -1.0), AFUNDAMENTO if pisando or cedendo else 0.0)


# --- A QUEBRA ---

func quebrar() -> void:
	if estado == Estado.QUEBRADO:
		return
	estado = Estado.QUEBRADO
	_t = 0.0
	_colisao.set_deferred("disabled", true)
	_poeira_pisado.emitting = false
	_visual.visible = false
	_pedacos.visible = true
	_poeira_quebra.restart()
	_lascas.amount = 18
	_lascas.restart()
	_som_rachando.stop()
	_som_quebrando.pitch_scale = randf_range(0.92, 1.08)
	_som_quebrando.play(INICIO_DO_SOM)

	# Começa debaixo dos pés dela. Se ela já passou, na ponta por onde ela entrou.
	var comeco := _pe if _em_cima else -signf(_pe) * _tamanho.x * 0.5
	for caco in _cacos:
		var lugar: Vector2 = caco.pos
		# Do começo para longe dele, e de baixo para cima.
		var caminho := absf(lugar.x - comeco) / _tamanho.x
		var altura := 0.5 - lugar.y / _tamanho.y
		caco.espera = clampf(caminho * 0.75 + altura * 0.25 + randf_range(-0.12, 0.12), 0.0, 1.0) \
			* TEMPO_RUINDO
		caco.vel = Vector2(
			lugar.x / _tamanho.x * 110.0 + randf_range(-45.0, 45.0), randf_range(-120.0, 20.0))
		caco.giro = randf_range(-8.0, 8.0)
		caco.vida = randf_range(VIDA_MIN, VIDA_MAX)

	var camera := get_viewport().get_camera_2d()
	if tremor_camera > 0.0 and camera and camera.has_method("disparar_tremor") \
			and camera.shake_amount < tremor_camera:
		camera.disparar_tremor(tremor_camera)
	quebrou.emit()


func _mover_os_cacos(delta: float) -> void:
	_t += delta
	var sobrou := false
	for caco in _cacos:
		var no: Sprite2D = caco.no
		if not no.visible:
			continue
		sobrou = true
		if _t < caco.espera:
			# Ainda preso, mas já solto dos vizinhos: abre frestas entre eles.
			no.position = caco.pos + (caco.pos * 0.06).round() \
				+ Vector2(randi_range(-1, 1), randi_range(0, 1))
			continue
		if not caco.solto:
			caco.solto = true
			no.position = caco.pos
		if not caco.deitado:
			_cair(caco, delta)
		var resta: float = caco.espera + caco.vida - _t
		no.modulate.a = clampf(resta / TEMPO_SUMIR, 0.0, 1.0)
		no.visible = resta > 0.0
	if not sobrou:
		queue_free()


func _cair(caco: Dictionary, delta: float) -> void:
	var no: Sprite2D = caco.no
	caco.vel.y += GRAVIDADE * delta
	var de := no.global_position
	var passo: Vector2 = caco.vel * delta
	var folga: Vector2 = passo.normalized() * float(caco.raio)
	var consulta := PhysicsRayQueryParameters2D.create(de, de + passo + folga, MASCARA_CHAO)
	consulta.exclude = _ignorar()
	var batida := get_world_2d().direct_space_state.intersect_ray(consulta)
	if batida.is_empty():
		no.global_position = de + passo
		no.rotation += caco.giro * delta
		return

	no.global_position = batida.position - folga
	var pancada: float = caco.vel.length()
	var deslize: Vector2 = caco.vel.slide(batida.normal) * ATRITO
	caco.vel = deslize - caco.vel.project(batida.normal) * QUIQUE
	caco.giro *= -0.5
	if pancada > 220.0 and _batidas < BATIDAS_COM_POEIRA:
		_batidas += 1
		_levantar_poeira(batida.position)
	if caco.vel.length() < PARAR_ABAIXO_DE and batida.normal.y < -0.5:
		caco.deitado = true


## A personagem não é chão: caco nenhum quica nela.
func _ignorar() -> Array[RID]:
	var fora: Array[RID] = [get_rid()]
	var ela := get_tree().get_first_node_in_group("player") as CollisionObject2D
	if ela:
		fora.append(ela.get_rid())
	return fora


# --- MONTAGEM ---

## O desenho do bloco inteiro numa imagem só, em pixels de arte.
func _copiar_desenho(camada: TileMapLayer, celulas: Array[Vector2i]) -> Image:
	var tam := camada.tile_set.tile_size
	var desenho := Image.create(tam.x * celulas.size(), tam.y, false, Image.FORMAT_RGBA8)
	for i in celulas.size():
		desenho.blit_rect(
			desenho_do_tile(camada, celulas[i]), Rect2i(Vector2i.ZERO, tam), Vector2i(tam.x * i, 0))
	return desenho


## O desenho de uma célula, já espelhado como está pintado.
static func desenho_do_tile(camada: TileMapLayer, celula: Vector2i) -> Image:
	var fonte := camada.tile_set.get_source(camada.get_cell_source_id(celula)) as TileSetAtlasSource
	var folha := fonte.texture.get_image()
	if folha.is_compressed():
		folha.decompress()
	var tile := folha.get_region(fonte.get_tile_texture_region(camada.get_cell_atlas_coords(celula)))
	tile.convert(Image.FORMAT_RGBA8)
	if camada.is_cell_flipped_h(celula):
		tile.flip_x()
	if camada.is_cell_flipped_v(celula):
		tile.flip_y()
	return tile


## Corta o desenho em cacos: sorteia centros e dá cada pixel ao mais próximo. As
## bordas saem quebradas e cada pixel fica com um caco só, então juntos eles são
## o bloco exato.
func _cortar(desenho: Image, escala: Vector2, mascara_de_luz: int) -> void:
	var w := desenho.get_width()
	var h := desenho.get_height()
	var centros: Array[Vector2] = []
	var quantos := maxi(4, roundi(w * h / AREA_DO_CACO))
	for i in quantos:
		# Espalhados ao longo do bloco, mas soltos na altura.
		centros.append(Vector2((i + randf_range(0.1, 0.9)) * w / quantos, randf_range(0.0, h)))

	var pixels: Array[Array] = []
	for i in quantos:
		pixels.append([])
	for y in h:
		for x in w:
			if desenho.get_pixel(x, y).a < 0.1:
				continue
			var melhor := 0
			var menor := INF
			for i in quantos:
				var d := centros[i].distance_squared_to(Vector2(x, y)) + randf() * 5.0
				if d < menor:
					menor = d
					melhor = i
			pixels[melhor].append(Vector2i(x, y))

	for lista in pixels:
		if lista.is_empty():
			continue
		var caixa := Rect2i(lista[0], Vector2i.ONE)
		for p: Vector2i in lista:
			caixa = caixa.merge(Rect2i(p, Vector2i.ONE))
		var recorte := Image.create(caixa.size.x, caixa.size.y, false, Image.FORMAT_RGBA8)
		for p: Vector2i in lista:
			recorte.set_pixelv(p - caixa.position, desenho.get_pixelv(p))

		var no := Sprite2D.new()
		no.texture = ImageTexture.create_from_image(recorte)
		no.scale = escala
		no.light_mask = mascara_de_luz
		no.position = (Vector2(caixa.position) + Vector2(caixa.size) * 0.5 - Vector2(w, h) * 0.5) * escala
		_pedacos.add_child(no)
		_cacos.append({
			"no": no, "pos": no.position, "vel": Vector2.ZERO, "giro": 0.0,
			"raio": minf(caixa.size.x * escala.x, caixa.size.y * escala.y) * 0.4,
			"espera": 0.0, "vida": VIDA_MAX, "solto": false, "deitado": false,
		})


func _criar_poeira(nome: String, quantos: int, vida: float, de_uma_vez: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = nome
	p.emitting = false
	p.one_shot = de_uma_vez
	p.explosiveness = 0.9 if de_uma_vez else 0.0
	p.amount = quantos
	p.lifetime = vida
	p.randomness = 0.5
	p.z_index = 2
	p.position = Vector2(0.0, 0.0 if de_uma_vez else _tamanho.y * 0.5)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(_tamanho.x * 0.5 - 4.0, _tamanho.y * 0.4 if de_uma_vez else 1.0)
	p.direction = Vector2.UP if de_uma_vez else Vector2.DOWN
	p.spread = 180.0 if de_uma_vez else 14.0
	p.gravity = Vector2(0.0, -14.0 if de_uma_vez else 300.0)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 62.0 if de_uma_vez else 26.0
	p.damping_min = 30.0 if de_uma_vez else 0.0
	p.damping_max = 70.0 if de_uma_vez else 0.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 6.0 if de_uma_vez else 3.0
	p.color_ramp = _cores_da_poeira(0.45 if de_uma_vez else 0.9)
	add_child(p)
	return p


## Farelo miúdo, em pixels de arte: o que os cacos grandes não contam.
func _criar_lascas() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = "Lascas"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = 18
	p.lifetime = 0.9
	p.randomness = 0.4
	p.z_index = 1
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(_tamanho.x * 0.5 - 4.0, _tamanho.y * 0.4)
	p.direction = Vector2.UP
	p.spread = 70.0
	p.gravity = Vector2(0.0, 900.0)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 170.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	var cores := Gradient.new()
	cores.set_color(0, Color(0.42, 0.42, 0.5))
	cores.set_color(1, Color(0.2, 0.2, 0.25, 0.0))
	cores.add_point(0.75, Color(0.27, 0.27, 0.33))
	p.color_ramp = cores
	add_child(p)
	return p


func _cores_da_poeira(forca: float) -> Gradient:
	var cores := Gradient.new()
	cores.set_color(0, Color(0.62, 0.61, 0.66, forca))
	cores.set_color(1, Color(0.36, 0.36, 0.42, 0.0))
	return cores


## A baforada onde um caco bate no chão.
func _levantar_poeira(onde: Vector2) -> void:
	var p := _criar_poeira("PoeiraBatida", 7, 0.5, true)
	p.emission_rect_extents = Vector2(5.0, 1.0)
	p.scale_amount_max = 5.0
	p.global_position = onde
	p.restart()


func _criar_som(nome: String, stream: AudioStream, volume: float) -> AudioStreamPlayer2D:
	var som := AudioStreamPlayer2D.new()
	som.name = nome
	som.stream = stream
	som.volume_db = volume
	som.max_distance = 900.0
	som.attenuation = 1.2
	add_child(som)
	return som
