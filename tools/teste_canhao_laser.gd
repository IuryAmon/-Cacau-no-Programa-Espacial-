extends Node

# Teste do CANHÃO A LASER da torre (fase 2, por dentro): a máquina no lugar dos
# tiles, o raio de parede a parede, o ciclo que acende e apaga sem parar, e a
# hora certa de matar — só com o raio aceso, nunca no aviso nem ao apagar. E o
# bumerangue, que quebra a máquina de vez em qualquer hora do ciclo.
#
#   godot --headless --fixed-fps 60 --path . res://tools/teste_canhao_laser.tscn

const TORRE := "res://scenes/fases/fase2_torre_interior.tscn"
const CANHAO := "Andares/Andar0_Terreo/CanhaoLaser"
const CENA_CANHAO := "res://scenes/fases/componentes/canhao_laser.tscn"
## A face de dentro das duas paredes da torre.
const PAREDE_ESQUERDA := 64.0
const PAREDE_DIREITA := 1024.0

enum { DESCANSO, CARGA, DISPARANDO, DESLIGANDO, QUEBRADO }

var _falhas := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	# O teste sai de cena: as trocas de cena de verdade não o apagam.
	get_tree().current_scene = null
	await _lugar_e_ciclo()
	await _quem_passa_na_hora_certa()
	await _quem_encosta()
	await _espelhado()
	await _bumerangue_quebra()
	await _inquebravel()
	print("\n>>> %s <<<" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	get_tree().quit(1 if _falhas > 0 else 0)


func _lugar_e_ciclo() -> void:
	print("\n--- O lugar e o ciclo ---")
	var torre := await _abrir()
	var canhao := torre.get_node_or_null(CANHAO)
	_checar(canhao != null, "o canhão está na torre")
	var terreno := torre.get_node("Terreno") as TileMapLayer
	var sobrou := false
	for x in [2, 3]:
		for y in [-27, -26]:
			sobrou = sobrou or terreno.get_cell_source_id(Vector2i(x, y)) != -1
	_checar(not sobrou, "   no lugar dos tiles da arma")
	var raio := canhao.get_node("Raio") as LaserContinuo
	var fim := raio.to_global(Vector2(raio.comprimento, 0.0))
	_checar(absf(fim.x - PAREDE_DIREITA) < 1.5, "   e o raio vai até a parede da direita (x = %.0f)" % fim.x)

	# Dois ciclos inteiros, contando a ordem e o tempo de cada passo.
	await _ate(canhao, DESCANSO)
	for volta in 2:
		for passo in [[CARGA, canhao.tempo_carga], [DISPARANDO, canhao.tempo_ligado], [DESLIGANDO, 0.9], [DESCANSO, canhao.tempo_descanso]]:
			await _ate(canhao, passo[0])
			var quadros := 0
			while canhao.estado == passo[0] and quadros < 600:
				quadros += 1
				await get_tree().physics_frame
			_checar(absf(quadros / 60.0 - passo[1]) < 0.06,
				"volta %d: passo %d dura %.2f s (pedido %.2f)" % [volta + 1, passo[0], quadros / 60.0, passo[1]])


func _quem_passa_na_hora_certa() -> void:
	print("\n--- Sem o raio, a passagem é livre ---")
	var torre := await _abrir()
	var canhao := torre.get_node(CANHAO)
	var player := _segurar_player(torre)
	var raio := canhao.get_node("Raio") as Node2D
	var no_raio := Vector2(544.0, raio.global_position.y)
	var fora := no_raio + Vector2(0.0, 150.0)

	await _ate(canhao, DESCANSO)
	player.global_position = no_raio
	await _ate(canhao, CARGA)
	while canhao._t < canhao.tempo_carga - 0.05:
		await get_tree().physics_frame
	_checar(player.current_health == player.max_health, "descanso e carga não machucam")
	player.global_position = fora
	await _ate(canhao, DISPARANDO)
	# De pé logo abaixo e logo acima do raio aceso: a cápsula tem 72 de altura.
	for lado in [1.0, -1.0]:
		player.global_position = no_raio + Vector2(0.0, 46.0 * lado)
		for i in 20:
			await get_tree().physics_frame
	_checar(canhao.estado == DISPARANDO and player.current_health == player.max_health,
		"rente ao raio, por baixo e por cima, sem encostar, não mata")
	player.global_position = fora
	await _ate(canhao, DESLIGANDO)
	player.global_position = no_raio
	for i in 20:
		await get_tree().physics_frame
	_checar(player.current_health == player.max_health, "com o raio apagando já dá para passar")


func _quem_encosta() -> void:
	print("\n--- Com o raio aceso ---")
	for x in [140.0, 544.0, 1000.0]:
		var torre := await _abrir()
		var canhao := torre.get_node(CANHAO)
		var player := _segurar_player(torre)
		await _ate(canhao, DISPARANDO)
		for i in 12:
			await get_tree().physics_frame
		player.esta_invencivel_dash = true
		player.global_position = Vector2(x, canhao.get_node("Raio").global_position.y)
		for i in 6:
			await get_tree().physics_frame
		_checar(player.current_health <= 0, "encostar mata em x = %.0f, até dando dash" % x)


func _espelhado() -> void:
	print("\n--- Virado para a esquerda ---")
	var torre := await _abrir()
	_segurar_player(torre)
	var canhao: Node2D = (load(CENA_CANHAO) as PackedScene).instantiate()
	canhao.virado_para_esquerda = true
	canhao.position = Vector2(992.0, -660.0)
	torre.add_child(canhao)
	for i in 5:
		await get_tree().physics_frame
	var raio := canhao.get_node("Raio") as LaserContinuo
	var fim := raio.to_global(Vector2(raio.comprimento, 0.0))
	_checar(absf(fim.x - PAREDE_ESQUERDA) < 1.5, "o raio vai até a parede da esquerda (x = %.0f)" % fim.x)
	_checar((canhao.get_node("Parede") as Node2D).global_position.distance_to(fim) < 1.0, "   e o choque fica na ponta dele")


func _bumerangue_quebra() -> void:
	print("\n--- O bumerangue ---")
	# Em cada hora do ciclo, da altura do raio. No fim, da plataforma de baixo.
	var de_frente := Vector2(330.0, -770.0)
	for caso: Array in [
			["parada", DESCANSO, de_frente, Vector2.LEFT],
			["carregando", CARGA, de_frente, Vector2.LEFT],
			["disparando", DISPARANDO, de_frente, Vector2.LEFT],
			["de baixo, na diagonal", DESCANSO, Vector2(336.0, -612.0), Vector2(-1.0, -1.0)]]:
		var torre := await _abrir()
		var canhao := torre.get_node(CANHAO)
		var player := _segurar_player(torre)
		var disparos := [0]
		canhao.disparou.connect(func() -> void: disparos[0] += 1)
		var raio := canhao.get_node("Raio") as LaserContinuo
		player.global_position = caso[2]
		await _ate(canhao, caso[1])
		for i in 8:
			await get_tree().physics_frame
		if caso[2] == de_frente:
			# Na altura do cano, mas com o corpo fora do raio.
			player.global_position.y = raio.global_position.y + 52.0
		Bumerangue.lancar(player, null, caso[3])
		await _ate_ou(canhao, QUEBRADO, 60)
		_checar(canhao.estado == QUEBRADO, "%s: um acerto quebra a máquina" % caso[0])
		_checar(not raio.perigoso, "   e o raio deixa de matar na hora")
		var antes: int = disparos[0]
		player.global_position = Vector2(544.0, raio.global_position.y)
		for i in 330:
			await get_tree().physics_frame
		_checar(canhao.estado == QUEBRADO and disparos[0] == antes and not raio.get_node("Feixe").visible \
			and player.current_health == player.max_health, "   em cinco segundos ela não atira mais")
		_checar(not canhao.get_node("SomDisparo").playing and not canhao.get_node("SomCarga").playing \
			and not raio.get_node("SomLaser").playing, "   e fica muda")

		# A fase recomeça (uma morte): continua quebrada.
		var caminho := str(canhao.get_path())
		torre = await _abrir()
		canhao = torre.get_node(CANHAO)
		_segurar_player(torre)
		_checar(canhao.estado == QUEBRADO and canhao.get_node("Carcaca").visible, "   e continua quebrada quando a fase recomeça")
		EstadoMundo.desmarcar_caminho(caminho)


func _inquebravel() -> void:
	print("\n--- Com 'quebravel' desligado ---")
	var torre := await _abrir()
	var player := _segurar_player(torre)
	var canhao: Node2D = (load(CENA_CANHAO) as PackedScene).instantiate()
	canhao.quebravel = false
	canhao.position = Vector2(480.0, -660.0)
	torre.add_child(canhao)
	player.global_position = Vector2(660.0, -690.0)
	for i in 3:
		await get_tree().physics_frame
	Bumerangue.lancar(player, null, Vector2.LEFT)
	await _ate_ou(canhao, QUEBRADO, 60)
	_checar(canhao.estado != QUEBRADO, "o bumerangue atravessa")


# ─────────────────────────────────────────────────────────────

func _abrir() -> Node:
	# Uma morte interrompida pela troca de cena deixa o congelamento dela ligado.
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(TORRE)
	await get_tree().process_frame
	while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready():
		await get_tree().process_frame
	for i in 5:
		await get_tree().physics_frame
	return get_tree().current_scene


## Tira a Cacau da física: quem escolhe onde ela está é o teste.
func _segurar_player(torre: Node) -> CharacterBody2D:
	var player := torre.get_node("Player") as CharacterBody2D
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	player.global_position = Vector2(544.0, -700.0)
	return player


func _ate(canhao: Node, estado: int) -> void:
	await _ate_ou(canhao, estado, 900)


func _ate_ou(canhao: Node, estado: int, quadros: int) -> void:
	for i in quadros:
		if canhao.estado == estado:
			return
		await get_tree().physics_frame


func _checar(condicao: bool, descricao: String) -> void:
	print(("  ok    " if condicao else "  FALHA ") + descricao)
	if not condicao:
		_falhas += 1
