extends "res://tools/teste_de_tela.gd"

# Teste do PUZZLE DO INTERRUPTOR (a caixinha de quatro luzes vista de perto),
# sozinho, sem a torre, com o teclado, o mouse e o controle de verdade. A caixa
# na parede, o fio e o laser são do teste_painel_de_laser.
#
#   godot --headless --fixed-fps 60 --path . res://tools/teste_puzzle_interruptor.tscn
#
# Sem --headless e com "-- --capturas=<pasta>" ele fotografa cada momento.

const CENA := preload("res://scenes/puzzle_interruptor.tscn")
const LetraDePixel := preload("res://scripts/ui/letra_de_pixel.gd")
const SIMPLES := ["O₃", "N₂", "H₂"]
const COMPOSTA := "NH₃"

## O que o puzzle precisa saber da Cacau.
class Boneca extends Node2D:
	var pode_se_mover := true

var _puzzle: CanvasLayer
var _cacau := Boneca.new()
var _resolvidos := 0
var _relogio := 0.0


func _ready() -> void:
	await _comecar()
	_cacau.add_to_group("player")
	add_child(_cacau)
	_puzzle = CENA.instantiate()
	add_child(_puzzle)
	_puzzle.puzzle_resolvido.connect(func() -> void: _resolvidos += 1)
	await _ao_abrir()
	await _em_qualquer_ordem()
	await _a_errada()
	await _fechar_no_meio()
	await _mouse_e_controle()
	_terminar()


func _process(delta: float) -> void:
	_relogio += delta


func _ao_abrir() -> void:
	print("\n--- Abrindo ---")
	_checar(not _puzzle.visible and _cacau.pode_se_mover, "começa fechado")
	# O E que abre: a tecla já desceu, e chega de novo no mesmo quadro.
	_tecla(KEY_E, true)
	_puzzle.abrir_puzzle()
	_tecla(KEY_E, true)
	_checar(_puzzle.visible, "o E que abre não fecha no mesmo quadro")
	for i in 30:
		var repetida := InputEventKey.new()
		repetida.keycode = KEY_E
		repetida.physical_keycode = KEY_E
		repetida.pressed = true
		repetida.echo = true
		_mandar(repetida)
		await get_tree().process_frame
	_tecla(KEY_E, false)
	_checar(_puzzle.visible, "   nem segurado")
	_checar(not _cacau.pode_se_mover and get_tree().paused and Interacao.ocupada(), "a Cacau não anda e o mundo espera")
	_checar(_acesas().is_empty(), "as quatro luzes começam vermelhas")
	await _foto("1_aberto")
	for tecla: Key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_KP_1]:
		await _teclar(tecla)
	_checar(_acesas().is_empty(), "   e as teclas 1 a 4 não fazem nada")

	var letras := []
	for texto: String in [_puzzle.pergunta.pergunta] + _formulas():
		for pedaco: Array in LetraDePixel.pedacos(texto):
			letras.append(pedaco[0])
	_checar(_letras_que_faltam(letras) == "", "a fonte tem todas as letras")
	var titulo: RichTextLabel = _puzzle._titulo
	_checar(titulo.get_parsed_text() == "Acenda apenas as\nsubstâncias simples", "o visor diz a pergunta")
	_checar(titulo.get_content_width() <= titulo.size.x and titulo.get_content_height() <= titulo.size.y,
		"   e ela cabe nele (%d x %d em %d x %d)" % [
			titulo.get_content_width(), titulo.get_content_height(), titulo.size.x, titulo.size.y])
	_puzzle.fechar_puzzle(false)

	var ordens := {}
	var completas := true
	var todas := SIMPLES + [COMPOSTA]
	todas.sort()
	for i in 40:
		_puzzle.abrir_puzzle()
		ordens[",".join(_formulas())] = true
		var juntas := _formulas()
		juntas.sort()
		completas = completas and juntas == todas
		_puzzle.fechar_puzzle(false)
	_checar(completas and ordens.size() > 5, "cada vez que abre, as quatro fórmulas numa ordem (%d em 40)" % ordens.size())


func _em_qualquer_ordem() -> void:
	print("\n--- As três simples, em qualquer ordem ---")
	for ordem: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		await _abrir_o_puzzle()
		_resolvidos = 0
		await _clicar_na(SIMPLES[ordem[0]])
		await _clicar_na(SIMPLES[ordem[1]])
		var antes: bool = _puzzle._acertou
		if ordem == [0, 1, 2]:
			await _esperar(0.3)
			await _foto("2_duas_acesas")
		var inicio := _relogio
		await _clicar_na(SIMPLES[ordem[2]])
		var na_hora: bool = _puzzle._acertou and _puzzle._som_de_sucesso.playing and _acesas().size() == 3
		# Já não aceita mais nada: nem apagar, nem sair.
		await _clicar_na(SIMPLES[0])
		await _teclar(KEY_ESCAPE)
		var firme: bool = _puzzle.visible and _acesas().size() == 3
		if ordem == [0, 1, 2]:
			await _esperar(0.25)
			await _foto("4_resolvido")
		while _puzzle.visible and _relogio - inicio < 3.0:
			await get_tree().process_frame
		_checar(not antes and na_hora and firme and _resolvidos == 1 and _cacau.pode_se_mover and not get_tree().paused,
			"%s, %s e %s resolvem sem confirmar, e a tela fecha em %.2f s" % [
				SIMPLES[ordem[0]], SIMPLES[ordem[1]], SIMPLES[ordem[2]], _relogio - inicio])


func _a_errada() -> void:
	print("\n--- Acender o NH₃ ---")
	await _abrir_o_puzzle()
	_resolvidos = 0
	await _clicar_na("H₂")
	var ordem := _formulas()
	await _clicar_na(COMPOSTA)
	await _esperar(1.0)
	_checar(_acesas().size() == 2 and COMPOSTA in _acesas() and "H₂" in _acesas(),
		"a luz dele acende como as outras, e as que já estavam acesas ficam")
	_checar(_formulas() == ordem, "   as fórmulas não saem do lugar")
	_checar(_puzzle.visible and not _puzzle._acertou, "   e nada mais acontece")
	await _clicar_na("O₃")
	await _clicar_na("N₂")
	await _esperar(1.0)
	await _foto("3_quatro_acesas")
	_checar(_acesas().size() == 4 and _resolvidos == 0 and _puzzle.visible, "com as quatro acesas não resolve")
	await _clicar_na("H₂")
	await _clicar_na(COMPOSTA)
	await _esperar(1.0)
	_checar(_acesas().size() == 2 and _resolvidos == 0, "com só duas certas também não")
	await _clicar_na("H₂")
	await _esperar(1.0)
	_checar(_resolvidos == 1 and not _puzzle.visible, "acertando as três, resolve")
	await _abrir_o_puzzle()
	_resolvidos = 0
	for formula: String in ["O₃", COMPOSTA, "N₂", "H₂"]:
		await _clicar_na(formula)
	var antes: bool = _puzzle._acertou
	await _clicar_na(COMPOSTA)
	await _esperar(1.0)
	_checar(not antes and _resolvidos == 1, "   e apagar o NH₃ por último também resolve")


func _fechar_no_meio() -> void:
	print("\n--- Fechar no meio ---")
	_resolvidos = 0
	for tecla: Key in [KEY_ESCAPE, KEY_E]:
		await _abrir_o_puzzle()
		await _clicar_na("O₃")
		await _clicar_na("N₂")
		_tecla(tecla, true)
		_checar(not _puzzle.visible and _cacau.pode_se_mover and not get_tree().paused and not Interacao.ocupada(),
			"%s fecha e devolve o movimento" % OS.get_keycode_string(tecla))
		_checar(_acesas().is_empty(), "   e zera as luzes")
		if tecla == KEY_E:
			_checar(Interacao.toque_foi_usado() and not Interacao.pediu(), "   e o toque não sobra para o cenário")
		_tecla(tecla, false)
		await _quadros(2)
	await _abrir_o_puzzle()
	_checar(_acesas().is_empty(), "abrindo de novo, começa do zero")
	_checar(_resolvidos == 0, "   e nada disso resolveu")
	_puzzle.fechar_puzzle(false)


func _mouse_e_controle() -> void:
	print("\n--- Mouse e controle ---")
	await _abrir_o_puzzle()
	_resolvidos = 0
	_mover_o_mouse(Vector2(300, 450))
	_checar(_cursor_e(Input.CURSOR_ARROW), "fora das fileiras o cursor é a seta")
	await _clicar_em(Vector2(300, 450))
	_checar(_acesas().is_empty(), "   e clicar fora não faz nada")
	var fileira: Rect2 = _puzzle._fileiras[_onde("O₃")].get_global_rect()
	_mover_o_mouse(fileira.get_center())
	_checar(_cursor_e(Input.CURSOR_POINTING_HAND), "em cima da fileira ele vira a mão")
	_checar(_puzzle._fileiras.map(func(f: Control) -> bool: return f._plaquinha.self_modulate != Color.WHITE).count(true) == 1,
		"   e a plaquinha dela clareia")
	await _clicar_em(fileira.position + Vector2(60, 45))
	_checar(_acesas() == ["O₃"], "clicar na plaquinha acende")
	await _clicar_em(fileira.end - Vector2(45, 45))
	_checar(_acesas().is_empty(), "   e clicar na luz apaga")
	_puzzle.fechar_puzzle(false)
	await _quadros(2)
	_checar(_cursor_e(Input.CURSOR_ARROW), "fechou, e o cursor volta a ser a seta")

	await _abrir_o_puzzle()
	_eixo_do_controle(JOY_AXIS_LEFT_X, 1.0)
	_eixo_do_controle(JOY_AXIS_LEFT_X, 0.0)
	await _quadros(3)
	_checar(Controle.em_uso and _puzzle.alvos_do_cursor().size() == 4, "no controle, as quatro fileiras são alvos")
	for formula: String in SIMPLES:
		await _levar_o_cursor(_puzzle._fileiras[_onde(formula)].get_global_rect().get_center())
		await _tocar_no_controle(JOY_BUTTON_A)
		if formula == "O₃":
			await _foto("5_controle")
	await _esperar(1.0)
	_checar(_resolvidos == 1, "   e o ✕ acende as três e resolve")
	for botao: JoyButton in [JOY_BUTTON_Y, JOY_BUTTON_X]:
		await _abrir_o_puzzle()
		await _tocar_no_controle(botao)
		_checar(not _puzzle.visible and _cacau.pode_se_mover, "   o %s fecha" % ("△" if botao == JOY_BUTTON_Y else "□"))
	await _voltar_ao_teclado()


# ─────────────────────────────────────────────────────────────

func _abrir_o_puzzle() -> void:
	_puzzle.abrir_puzzle()
	await _esperar(0.2)


func _clicar_na(formula: String) -> void:
	await _clicar_em(_puzzle._fileiras[_onde(formula)].get_global_rect().get_center())


## Sem janela não há cursor para conferir.
func _cursor_e(forma: Input.CursorShape) -> bool:
	return DisplayServer.get_name() == "headless" or Input.get_current_cursor_shape() == forma


func _formulas() -> Array:
	return _puzzle._fileiras.map(func(f: Control) -> String: return f.formula)


func _acesas() -> Array:
	return _puzzle._fileiras.filter(func(f: Control) -> bool: return f.acesa) \
		.map(func(f: Control) -> String: return f.formula)


func _onde(formula: String) -> int:
	return _formulas().find(formula)
