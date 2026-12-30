extends "res://tools/teste_de_tela.gd"

# Teste do PAINEL DE LASER da torre (fase 2, por dentro): a caixinha de luzes no
# fim da passarela rachada. Perto dela aparece a tecla E, que abre o puzzle do
# interruptor. Resolvido, passa tudo de vermelho para verde e o Laser2, e só ele,
# se apaga de vez. O puzzle em si é do teste_puzzle_interruptor.
#
#   godot --headless --fixed-fps 60 --path . res://tools/teste_painel_de_laser.tscn
#
# Sem --headless e com "-- --capturas=<pasta>" ele fotografa cada momento.

const TORRE := "res://scenes/fases/fase2_torre_interior.tscn"
const PAINEL := "PainelDoLaser2"
const LASERS := "Andares/Andar7_Topo/"
## O centro da Cacau de pé na passarela, e o meio do Laser2.
const NA_PASSARELA := -2116.0
const NO_LASER := Vector2(928.0, -2208.0)


func _ready() -> void:
	await _comecar()
	await _antes()
	await _chegando()
	await _depois_de_morrer()
	_terminar()


func _antes() -> void:
	print("\n--- Antes de chegar ---")
	var torre := await _abrir_a_torre()
	var painel := torre.get_node(PAINEL)
	_checar(painel._luzes == 4, "o painel achou as 4 luzes da caixa (%d)" % painel._luzes)
	_checar(painel._fim - 80.0 > 100.0,
		"   e o fio inteiro (%.0f px de arte)" % (painel._fim - 80.0))
	var emissor: Vector2 = painel.get_node("LuzDoEmissor").global_position
	_checar(emissor.distance_to(torre.get_node(LASERS + "Laser2").global_position) < 40.0,
		"   que acaba no emissor do Laser2 (%.0f, %.0f)" % [emissor.x, emissor.y])
	var player := torre.get_node("Player") as CharacterBody2D
	player.set_physics_process(false)
	player.global_position = NO_LASER
	await _segundos(0.2)
	_checar(player.current_health <= 0, "o Laser2 mata quem encosta")


func _chegando() -> void:
	print("\n--- Atravessando a passarela até a caixa ---")
	var torre := await _abrir_a_torre()
	var painel := torre.get_node(PAINEL)
	var laser := torre.get_node(LASERS + "Laser2") as LaserContinuo
	var player := torre.get_node("Player") as CharacterBody2D
	player.global_position = Vector2(270.0, NA_PASSARELA - 4.0)
	player.velocity = Vector2.ZERO
	await _segundos(0.3)
	Input.action_press("ui_right")
	while player.global_position.x < 560.0:
		await get_tree().physics_frame
	var tecla := painel.get_node("Sensor/IconeInteragir") as Node2D
	await _apertar(KEY_E)
	_checar(not painel._puzzle.visible and not tecla.visible, "longe da caixa não aparece tecla nenhuma, e o E não faz nada")
	while player.global_position.x < 632.0:
		await get_tree().physics_frame
	Input.action_release("ui_right")
	await _segundos(0.8)
	_checar(tecla.visible and player.is_on_floor(), "na frente da caixa aparece a tecla E")
	await _foto("t1_chegou")

	print("\n--- O puzzle ---")
	await _apertar(KEY_E, 20)
	_checar(painel._puzzle.visible and not tecla.visible, "apertando E, abre o puzzle e a tecla some")
	_checar(not player.pode_se_mover and get_tree().paused, "   a Cacau não se move")
	await _esperar(0.2)
	await _foto("t2_puzzle")
	await _apertar(KEY_ESCAPE)
	_checar(not painel._puzzle.visible and player.pode_se_mover and not get_tree().paused, "Esc fecha e devolve o movimento")
	_checar(not painel.liberado and laser.perigoso and laser.get_node("Feixe").visible, "   e o laser continua ligado")
	var de := player.global_position.x
	Input.action_press("ui_right")
	await _segundos(0.1)
	Input.action_release("ui_right")
	await _segundos(0.2)
	_checar(player.global_position.x > de + 5.0, "   ela anda de novo (%.0f px)" % (player.global_position.x - de))
	_checar(tecla.visible, "   e a tecla E volta")

	await _apertar(KEY_E)
	await _apertar(KEY_E)
	_checar(not painel._puzzle.visible and player.pode_se_mover, "E abre e E fecha")
	await _segundos(0.2)
	_checar(not painel._puzzle.visible, "   e não abre de novo sozinho")

	print("\n--- Resolvendo ---")
	await _apertar(KEY_E)
	for formula: String in ["H₂", "O₃", "N₂"]:
		var fileiras: Array = painel._puzzle._fileiras
		var i := fileiras.map(func(f: Control) -> String: return f.formula).find(formula)
		await _clicar_em(fileiras[i].get_global_rect().get_center())
	_checar(laser.perigoso and not painel.liberado, "o laser só muda quando a tela fecha")
	while painel._puzzle.visible:
		await get_tree().process_frame
	_checar(painel.liberado and player.pode_se_mover and not get_tree().paused, "a tela fecha e a Cacau volta a andar")
	_checar(not laser.perigoso, "   na mesma hora o laser já não machuca")
	var levou := 0.0
	var fotos := {0.12: "t3_luzes", 0.45: "t4_energia", 0.78: "t5_corte"}
	# O feixe pisca antes de sumir: quem diz que acabou é o sinal.
	var apagou := [false]
	laser.desligou.connect(func() -> void: apagou[0] = true)
	while not apagou[0] and levou < 5.0:
		await get_tree().physics_frame
		levou += 1.0 / 60.0
		for quando: float in fotos.keys():
			if levou >= quando:
				await _foto(fotos[quando])
				fotos.erase(quando)
	_checar(levou < 1.0 and painel._frente >= painel._fim, "   e o raio some quando o fio fica todo verde (%.2f s)" % levou)
	await _segundos(0.1)
	_checar(not laser.get_node("Feixe").visible and not laser.get_node("SomLaser").playing \
		and not laser.get_node("Hitbox").monitoring, "   sem raio, sem som e sem colisão")
	await _segundos(0.4)
	await _foto("t6_livre")
	_checar(not tecla.visible, "   e a tecla não aparece mais")
	await _apertar(KEY_E)
	_checar(not painel._puzzle.visible, "   nem o E abre mais nada")
	for outro in ["Laser", "Laser1"]:
		_checar((torre.get_node(LASERS + outro) as LaserContinuo).perigoso, "   o %s continua aceso" % outro)

	print("\n--- Atravessando o Laser2 ---")
	player.global_position = NO_LASER + Vector2(0.0, 60.0)
	player.velocity = Vector2(0.0, -700.0)
	var mais_alto := player.global_position.y
	for i in 30:
		await get_tree().physics_frame
		mais_alto = minf(mais_alto, player.global_position.y)
	_checar(mais_alto < NO_LASER.y - 40.0, "ela passa de um lado ao outro do raio (até %.0f)" % mais_alto)
	_checar(player.current_health == player.max_health, "   sem levar dano")


func _depois_de_morrer() -> void:
	print("\n--- A fase recomeça ---")
	var torre := await _abrir_a_torre()
	var painel := torre.get_node(PAINEL)
	var laser := torre.get_node(LASERS + "Laser2") as LaserContinuo
	_checar(painel.liberado and painel._frente >= painel._fim, "o painel já nasce verde")
	_checar(not laser.perigoso and not laser.get_node("Feixe").visible, "   e o Laser2 apagado")
	var player := torre.get_node("Player") as CharacterBody2D
	player.global_position = Vector2(632.0, NA_PASSARELA)
	player.velocity = Vector2.ZERO
	await _segundos(0.3)
	await _apertar(KEY_E)
	_checar(not painel.get_node("Sensor/IconeInteragir").visible and painel._puzzle == null and player.pode_se_mover,
		"   e a tecla não aparece, nem o puzzle abre")


# ─────────────────────────────────────────────────────────────

func _apertar(codigo: Key, quadros: int = 2) -> void:
	# A tecla chega no começo do quadro, como a de um teclado de verdade.
	await get_tree().process_frame
	_tecla(codigo, true)
	await _quadros(quadros)
	_tecla(codigo, false)
	await _quadros(2)


func _abrir_a_torre() -> Node:
	# Uma morte interrompida pela troca de cena deixa o congelamento dela ligado.
	Engine.time_scale = 1.0
	var torre := await _trocar_de_cena(TORRE)
	for i in 5:
		await get_tree().physics_frame
	return torre


func _segundos(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame
