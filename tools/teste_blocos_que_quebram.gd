extends Node

# Teste da PASSARELA RACHADA da torre (fase 2, por dentro): os tiles lisos são
# chão, os rachados ruem um instante depois que a Cacau pisa, com ela em cima ou
# não, e não voltam. Encostar sem pisar não quebra. Tudo é de mão única.
#
#   godot --headless --fixed-fps 60 --path . res://tools/teste_blocos_que_quebram.tscn

const TORRE := "res://scenes/fases/fase2_torre_interior.tscn"
## O topo da passarela, e do centro da Cacau até a sola.
const TOPO := -2080.0
const ATE_A_SOLA := 36.0
## Da pisada até o bloco ruir.
const ATRASO := 0.45

var _falhas := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	# O teste sai de cena: as trocas de cena de verdade não o apagam.
	get_tree().current_scene = null
	await _atravessar()
	await _ficar_em_cima()
	await _encostar_sem_pisar()
	await _mao_unica()
	print("\n>>> %s <<<" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	get_tree().quit(1 if _falhas > 0 else 0)


func _atravessar() -> void:
	print("\n--- Atravessando, da esquerda para a direita ---")
	var torre := await _abrir()
	var blocos := _blocos(torre)
	_checar(blocos.size() == 4, "os rachados viraram 4 blocos (%d)" % blocos.size())
	var player := await _por_em(torre, 260.0)
	_checar(player.is_on_floor() and absf(player.global_position.y + ATE_A_SOLA - TOPO) < 2.0,
		"ela fica de pé nos lisos (pés em y = %.0f)" % (player.global_position.y + ATE_A_SOLA))
	_checar(_inteiros(torre) == 4, "   e nenhum quebra antes da hora")

	Input.action_press("ui_right")
	var caiu := false
	var debaixo_dela := false
	while player.global_position.x < 700.0 and not caiu:
		await get_tree().physics_frame
		caiu = player.global_position.y + ATE_A_SOLA > TOPO + 6.0
		for bloco in _blocos(torre):
			if bloco.estado == 2 and absf(bloco.global_position.x - player.global_position.x) < 32.0:
				debaixo_dela = true
	Input.action_release("ui_right")
	_checar(not caiu, "correndo, ela atravessa sem cair (chegou em x = %.0f)" % player.global_position.x)
	_checar(not debaixo_dela, "   nenhum bloco quebra embaixo dela")
	await _segundos(0.3)
	_checar(_inteiros(torre) == 0, "   e os quatro ruíram atrás dela")
	_checar(player.is_on_floor(), "   do outro lado ela continua no chão")
	await _segundos(6.0)
	_checar(_blocos(torre).is_empty(), "seis segundos depois não voltou nenhum")

	# O buraco é buraco mesmo.
	player.global_position = Vector2(480.0, TOPO - ATE_A_SOLA - 4.0)
	player.velocity = Vector2.ZERO
	await _segundos(0.5)
	_checar(player.global_position.y > TOPO + 32.0, "   e quem volta cai no buraco")


func _ficar_em_cima() -> void:
	print("\n--- Parada em cima ---")
	var torre := await _abrir()
	_checar(_inteiros(torre) == 4, "a fase recomeçou: os blocos estão lá de novo")
	var player := await _pousar_em(torre, 448.0)
	var levou := await _ate_ruir(torre)
	_checar(absf(levou - ATRASO) < 0.05, "parada em cima, o bloco rui com ela (%.2f s depois de pisar)" % levou)
	var ruiu := _blocos(torre).filter(func(b: Node) -> bool: return b.estado == 2)
	var som := ruiu[0].get_node("SomQuebrando") as AudioStreamPlayer2D
	_checar(som.playing and som.stream.resource_path.ends_with("PLATAFORMA QUEBRANDO.mp3"),
		"   com o som da plataforma quebrando")
	await _segundos(0.5)
	_checar(player.global_position.y > TOPO + 32.0, "   e ela cai junto (y = %.0f)" % player.global_position.y)
	_checar(_inteiros(torre) == 3, "   só o bloco pisado (sobraram %d)" % _inteiros(torre))

	print("\n--- Pulando no lugar ---")
	torre = await _abrir()
	player = await _pousar_em(torre, 448.0)
	Input.action_press("jump")
	await _segundos(0.05)
	Input.action_release("jump")
	# (o teto ali é baixo: ela sobe pouco e pousa de novo antes de o bloco ruir)
	var pulou := not player.is_on_floor()
	levou = await _ate_ruir(torre) + 0.05
	_checar(pulou and absf(levou - ATRASO) < 0.05, "pular não para a contagem (%.2f s)" % levou)


func _encostar_sem_pisar() -> void:
	print("\n--- Encostando sem pisar ---")
	var torre := await _abrir()
	var player := await _por_em(torre, 320.0)
	player.set_physics_process(false)
	for x in range(320, 660, 6):
		player.global_position = Vector2(x, TOPO - ATE_A_SOLA - 20.0)
		await get_tree().physics_frame
	await _segundos(0.4)
	_checar(_inteiros(torre) == 4, "passar pelo ar, rente por cima, não quebra")
	player.set_physics_process(true)

	# De lado e por baixo: sobe por dentro do bloco e volta sem chegar ao topo.
	player.global_position = Vector2(480.0, TOPO + 32.0 + ATE_A_SOLA + 6.0)
	player.velocity = Vector2(0.0, -300.0)
	var mais_alto := INF
	for i in 24:
		await get_tree().physics_frame
		mais_alto = minf(mais_alto, player.global_position.y - ATE_A_SOLA)
	await _segundos(0.3)
	_checar(mais_alto < TOPO + 32.0, "   (a cabeça entrou no bloco: y = %.0f)" % mais_alto)
	_checar(_inteiros(torre) == 4, "bater nele por baixo não quebra")


func _mao_unica() -> void:
	print("\n--- Mão única ---")
	# O segundo é a 8 px da emenda de dois blocos: só um deles pode contar.
	for x: float in [288.0, 488.0]:
		var qual := "liso" if x < 350.0 else "rachado"
		var torre := await _abrir()
		var player := torre.get_node("Player") as CharacterBody2D
		player.global_position = Vector2(x, TOPO + 32.0 + ATE_A_SOLA + 6.0)
		player.velocity = Vector2(0.0, -620.0)
		for i in 90:
			await get_tree().physics_frame
			if player.is_on_floor():
				break
		_checar(player.is_on_floor() and absf(player.global_position.y + ATE_A_SOLA - TOPO) < 2.0,
			"%s: vindo de baixo, ela atravessa e fica de pé em cima" % qual)
		Input.action_press("ui_down")
		await _segundos(0.05)
		Input.action_press("jump")
		await _segundos(0.1)
		Input.action_release("jump")
		Input.action_release("ui_down")
		await _segundos(0.1)
		_checar(_inteiros(torre) == 4 and player.global_position.y + ATE_A_SOLA > TOPO + 10.0,
			"   S + espaço desce por ele, ainda inteiro")
		await _segundos(0.4)
		if qual == "rachado":
			_checar(_inteiros(torre) == 3, "   e só o que ela pisou quebra (sobraram %d)" % _inteiros(torre))


# ─────────────────────────────────────────────────────────────

func _abrir() -> Node:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(TORRE)
	await get_tree().process_frame
	while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready():
		await get_tree().process_frame
	for i in 5:
		await get_tree().physics_frame
	return get_tree().current_scene


func _por_em(torre: Node, x: float) -> CharacterBody2D:
	var player := torre.get_node("Player") as CharacterBody2D
	player.global_position = Vector2(x, TOPO - ATE_A_SOLA - 4.0)
	player.velocity = Vector2.ZERO
	await _segundos(0.4)
	return player


## Solta ela logo acima e espera a primeira pisada.
func _pousar_em(torre: Node, x: float) -> CharacterBody2D:
	var player := torre.get_node("Player") as CharacterBody2D
	player.global_position = Vector2(x, TOPO - ATE_A_SOLA - 4.0)
	player.velocity = Vector2.ZERO
	for i in 60:
		await get_tree().physics_frame
		if _blocos(torre).any(func(b: Node) -> bool: return b.estado == 1):
			break
	return player


## Quanto leva até o primeiro bloco ruir (3 s é nunca).
func _ate_ruir(torre: Node) -> float:
	var levou := 0.0
	while _inteiros(torre) == 4 and levou < 3.0:
		await get_tree().physics_frame
		levou += 1.0 / 60.0
	return levou


## Só os da passarela: a torre pode ter outros blocos rachados pintados.
func _blocos(torre: Node) -> Array[Node]:
	return torre.get_children().filter(func(no: Node) -> bool:
		return no is StaticBody2D and String(no.name).begins_with("BlocosQueQuebram") \
			and absf(no.global_position.y - TOPO - 16.0) < 1.0)


func _inteiros(torre: Node) -> int:
	return _blocos(torre).filter(func(b: Node) -> bool: return b.estado != 2).size()


func _segundos(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame


func _checar(condicao: bool, descricao: String) -> void:
	print(("  ok    " if condicao else "  FALHA ") + descricao)
	if not condicao:
		_falhas += 1
