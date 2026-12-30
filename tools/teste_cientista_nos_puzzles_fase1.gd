extends Node

# Teste do rosto do cientista no canto das telas de computador da fase 1 — o
# domo do bumerangue (puzzle_carbono) e a gaiola do maçarico (puzzle_macarico)
# — que pede a explicação do puzzle de novo (scripts/ui/botao_do_cientista.gd
# e scripts/ui/explicacao_no_puzzle.gd):
#
#   * as falas existem, estão registradas no Dialogic, não chamam ele de
#     "Dr. Chico" (na fase 1 ele ainda é o Desconhecido), não perguntam nada
#     (é a pessoa que pediu), não anotam no caderno e todo sinal delas tem
#     lugar no roteiro do puzzle;
#   * abrir o puzzle NÃO começa explicação nenhuma; o rosto fica no canto de
#     cima à direita, fora da tela do computador e longe do "para fechar", e é
#     alvo do cursor do controle;
#   * o mouse em cima vira a mãozinha; o clique começa a fala certa, por cima
#     da tela (camada acima da do puzzle), com o holofote aceso, e o rosto sai
#     do canto enquanto ele fala;
#   * enquanto ele fala, as setas não mexem no puzzle;
#   * o holofote anda com os sinais da fala;
#   * no fim, o holofote apaga, o puzzle está como estava e volta a responder,
#     o rosto volta e dá para pedir de novo;
#   * fechar no meio acaba a fala e apaga o holofote;
#   * no maçarico, a fala é a da etapa da tela (a 2 depois de concluir a 1) e
#     só lembra o método (uma de cada, depois mais uma onde faltar), sem
#     explicar as setas; a contagem vem na ordem C, O, H;
#   * com o puzzle resolvido, o rosto sai.
#
#   godot --headless --path . res://tools/teste_cientista_nos_puzzles_fase1.tscn

const CARBONO := "res://scenes/puzzle_carbono.tscn"
const MACARICO := "res://scenes/puzzle_macarico.tscn"
## Cada fala e os puzzles que a usam.
const FALAS := ["cientista_bumerangue", "cientista_macarico_1", "cientista_macarico_2"]

var _falhas := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_testar_falas()
	await _testar_carbono()
	await _testar_macarico()
	print("\n>>> %s <<<" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	get_tree().quit(1 if _falhas > 0 else 0)


func _checar(condicao: bool, descricao: String) -> void:
	print(("  ok    " if condicao else "  FALHA ") + descricao)
	if not condicao:
		_falhas += 1


# ------------------------- AS FALAS -------------------------

func _testar_falas() -> void:
	print("\n--- as falas")
	var registro: Dictionary = ProjectSettings.get_setting("dialogic/directories/dtl_directory", {})
	var sinais_do_carbono: Dictionary = (load(CARBONO).instantiate().get_script() as Script) \
		.get_script_constant_map()["ROTEIRO"][0]["sinais"]
	var sinais_do_macarico: Dictionary = (load(MACARICO).instantiate().get_script() as Script) \
		.get_script_constant_map()["SINAIS_DA_EXPLICACAO"]
	var achar_sinal := RegEx.create_from_string("\\[signal arg=\"([^\"]*)\"\\]")
	for nome: String in FALAS:
		var caminho := "res://timelines/%s.dtl" % nome
		_checar(FileAccess.file_exists(caminho), "%s existe" % nome)
		_checar(registro.get(nome, "") == caminho, "%s está registrada no Dialogic" % nome)
		var texto := FileAccess.get_file_as_string(caminho)
		_checar(not texto.contains("Dr. Chico"), "%s não chama ele de Dr. Chico (na fase 1 ele é o Desconhecido)" % nome)
		_checar(texto.begins_with("join cientista (cientistaradio)"), "%s: ele fala pelo rádio, como na fase 1" % nome)
		_checar(not texto.contains("\n- ") and not texto.contains(ExplicacaoNoPuzzle.SINAL_PULAR),
			"%s não pergunta nada: foi a pessoa que pediu" % nome)
		_checar(not texto.contains("Caderno.anotar"), "%s não anota no caderno" % nome)
		var sem_parenteses := true
		for linha in texto.split("\n"):
			var fala := linha.strip_edges()
			if fala.begins_with("cientista") and fala.contains(": "):
				var dita := fala.substr(fala.find(": ") + 2)
				sem_parenteses = sem_parenteses and not (dita.contains("(") or dita.contains(")"))
		_checar(sem_parenteses, "%s: nada de parênteses no texto (o Dialogic leria como retrato)" % nome)
		var sinais: Dictionary = sinais_do_carbono if nome == "cientista_bumerangue" else sinais_do_macarico
		var sem_lugar := []
		for achado in achar_sinal.search_all(texto):
			if not sinais.has(achado.get_string(1)):
				sem_lugar.append(achado.get_string(1))
		_checar(sem_lugar.is_empty(), "%s: todo sinal tem lugar no roteiro %s" % [nome, sem_lugar])
		if nome.begins_with("cientista_macarico"):
			# Pedido do usuário: as setas ela já conhece do foguete; ele só lembra
			# o método.
			var falas := _so_as_falas(texto)
			_checar(not falas.to_lower().contains("seta"), "%s não explica as setas: isso ela já sabe do foguete" % nome)
			_checar(falas.contains("uma molécula de cada") and falas.contains("menor quantidade") \
				and falas.find("uma molécula de cada") < falas.find("menor quantidade"),
				"%s: só o método — uma de cada, depois mais uma onde o elemento estiver em menor quantidade" % nome)
			_checar(falas.contains("carbono, oxigênio e hidrogênio"), "%s cita os elementos na ordem da contagem: C, O, H" % nome)


# ------------------------- O BUMERANGUE -------------------------

func _testar_carbono() -> void:
	print("\n--- o domo do bumerangue")
	var puzzle: CanvasLayer = await _montar(CARBONO)
	puzzle.abrir_puzzle()
	await _esperar_segundos(0.5)
	_checar(Dialogic.current_timeline == null and not puzzle.explicacao.ativa(),
		"abrir a tela não começa explicação nenhuma")
	_conferir_o_canto(puzzle)
	puzzle.alterar("protons", 1)
	puzzle.alterar("protons", 1)
	var antes: Dictionary = puzzle.progresso()

	_checar(await _pedir(puzzle), "clicar no rosto começa a fala do bumerangue")
	_checar(Dialogic.current_timeline.resource_path.ends_with("cientista_bumerangue.dtl"), "   é a fala do átomo de carbono")
	_conferir_a_fala_por_cima(puzzle)
	var seta: Vector2 = puzzle.seletores["protons"].retangulo_do_botao(1).get_center()
	puzzle._input(_movimento(seta))
	puzzle._input(_clique(seta, true))
	puzzle._input(_clique(seta, false))
	await get_tree().process_frame
	_checar(puzzle.progresso() == antes, "enquanto ele fala, as setas não mexem no átomo")
	_checar(_tem_furo(puzzle, "caixa"), "o holofote começa na caixa do elemento")
	_checar(await _avancar_ate("número atômico") and _tem_enfase(puzzle, "z"), "   e vai para o Z")
	_checar(await _avancar_ate("massa atômica") and _tem_enfase(puzzle, "a"), "   para o A")
	_checar(await _avancar_ate("nêutrons.") and _tem_furo(puzzle, "neutrons") and _tem_furo(puzzle, "nucleo"),
		"   para os nêutrons e o núcleo")
	_checar(await _avancar_ate("camada K") and _tem_furo(puzzle, "camada_k") and _tem_furo(puzzle, "anel_k"),
		"   para a camada K")
	_checar(await _avancar_ate("seta de cima") and _tem_furo(puzzle, "seletores"), "   e, no fim, para as setas")
	_checar(await _passar_ate_acabar(puzzle), "a fala acaba")
	_checar(not puzzle.destaque.esta_ativo() and not puzzle.explicacao.ativa(), "o holofote apaga")
	_checar(puzzle.progresso() == antes, "o átomo está como estava")
	_checar(puzzle.botao_do_cientista.visible, "o rosto volta para o canto")
	await _clicar_seta(puzzle, puzzle.seletores["protons"].retangulo_do_botao(1).get_center())
	_checar(puzzle.quantas("protons") == 3, "e a tela volta a responder")

	_checar(await _pedir(puzzle), "dá para pedir de novo")
	puzzle.fechar_puzzle(false)
	await _esperar_segundos(0.3)
	_checar(Dialogic.current_timeline == null and not puzzle.explicacao.ativa() \
		and not puzzle.explicacao.falando and not puzzle.destaque.esta_ativo(),
		"fechar no meio acaba a fala e apaga o holofote")

	puzzle.abrir_puzzle()
	await _esperar_segundos(0.4)
	_checar(Dialogic.current_timeline == null, "reabrir não volta a explicar sozinho")
	for qual: String in puzzle.SELETORES:
		while puzzle.quantas(qual) < puzzle.SELETORES[qual]["pedido"]:
			puzzle.alterar(qual, 1)
		while puzzle.quantas(qual) > puzzle.SELETORES[qual]["pedido"]:
			puzzle.alterar(qual, -1)
	await _esperar_segundos(0.2)
	_checar(puzzle.travado and not puzzle.botao_do_cientista.visible, "com o átomo montado, o rosto sai")
	_checar(not puzzle.alvos_do_cursor().has(puzzle.botao_do_cientista.retangulo()), "   e deixa de ser alvo")
	puzzle.fechar_puzzle(false)
	await _desmontar(puzzle)


# ------------------------- O MAÇARICO -------------------------

func _testar_macarico() -> void:
	print("\n--- a gaiola do maçarico")
	var puzzle: CanvasLayer = await _montar(MACARICO)
	puzzle.abrir_puzzle()
	await _esperar_segundos(0.5)
	_checar(Dialogic.current_timeline == null, "abrir a tela não começa explicação nenhuma")
	_conferir_o_canto(puzzle)
	_checar(_ordem_da_contagem(puzzle.reagentes_valor) == ["C", "O", "H"] \
		and _ordem_da_contagem(puzzle.produtos_valor) == ["C", "O", "H"],
		"a contagem dos dois lados vem na ordem C, O, H (%s / %s)" \
		% [_ordem_da_contagem(puzzle.reagentes_valor), _ordem_da_contagem(puzzle.produtos_valor)])
	await _clicar_seta(puzzle, puzzle._termos[0].retangulo_do_botao(1).get_center())
	var antes: Array = puzzle.coeficientes.duplicate()

	_checar(await _pedir(puzzle), "clicar no rosto começa a fala")
	_checar(Dialogic.current_timeline.resource_path.ends_with("cientista_macarico_1.dtl"), "   a da etapa 1")
	_conferir_a_fala_por_cima(puzzle)
	puzzle._input(_tecla(KEY_ENTER))
	await get_tree().process_frame
	_checar(puzzle.etapa == 0 and puzzle.coeficientes == antes, "enquanto ele fala, ENTER não confirma nada")
	_checar(await _esperar(func() -> bool: return _texto_da_fala().contains("uma molécula de cada"), 4.0) and _tem_furo(puzzle, "setas_de_cima") \
		and puzzle.destaque._furos_para.size() == puzzle._termos.size(),
		"primeiro: uma molécula de cada, com o holofote só nas setas de cima")
	_checar(await _avancar_ate("carbono, oxigênio e hidrogênio") and _tem_furo(puzzle, "contagem"),
		"depois: contar os dois lados, na ordem da contagem, com o holofote nela")
	_checar(await _avancar_ate("menor quantidade") and _tem_furo(puzzle, "contagem"),
		"e adicionar onde o elemento estiver em menor quantidade, até igualar")
	_checar(await _passar_ate_acabar(puzzle), "a fala acaba")
	_checar(not puzzle.destaque.esta_ativo() and puzzle.coeficientes == antes,
		"o holofote apaga e os coeficientes estão como estavam")
	_checar(puzzle.botao_do_cientista.visible, "o rosto volta para o canto")

	# A etapa 1 resolvida (1 C₂H₂ + 1 O₂ -> 2 CO + 1 H₂): a fala passa a ser a da 2.
	for i in puzzle._termos.size():
		var alvo: int = [1, 1, 2, 1][i]
		while puzzle.coeficientes[i] != alvo:
			await _clicar_seta(puzzle, puzzle._termos[i].retangulo_do_botao(1).get_center())
	await _clicar_seta(puzzle, puzzle._retangulo_do_confirmar().get_center())
	_checar(await _esperar(func() -> bool: return puzzle.etapa == 1 and puzzle._pode_mexer(), 6.0),
		"confirmada a etapa 1, a tela passa para a 2")
	await get_tree().process_frame
	_checar(puzzle.botao_do_cientista.visible, "   com o rosto no canto")
	_checar(await _pedir(puzzle) and Dialogic.current_timeline.resource_path.ends_with("cientista_macarico_2.dtl"),
		"e agora ele explica a etapa 2")
	_checar(await _esperar(func() -> bool: return _texto_da_fala().contains("uma molécula de cada"), 4.0) and _tem_furo(puzzle, "setas_de_cima"),
		"   com o mesmo método: uma molécula de cada")
	_checar(await _avancar_ate("menor quantidade") and _tem_furo(puzzle, "contagem"),
		"   e mais uma onde faltar")
	_checar(await _passar_ate_acabar(puzzle), "   até o fim")

	puzzle._input(_tecla(KEY_L))
	await _esperar_segundos(0.2)
	puzzle.abrir_puzzle()
	puzzle.fechar_puzzle(false)
	await _desmontar(puzzle)


# ------------------------- O QUE OS DOIS TÊM -------------------------

## O rosto no canto de cima à direita: fora da tela do computador, longe do
## "para fechar", dentro da tela do jogo, alvo do controle e da mãozinha.
func _conferir_o_canto(puzzle: CanvasLayer) -> void:
	var botao = puzzle.botao_do_cientista
	var rosto: Rect2 = botao.retangulo()
	var tela: Rect2 = puzzle.get_node("RootControl/Tela").get_global_rect()
	var fechar: Rect2 = puzzle.get_node("RootControl/Instrucoes").get_global_rect()
	var jogo := get_viewport().get_visible_rect()
	_checar(botao.visible and jogo.encloses(rosto) and rosto.position.x > tela.end.x \
		and rosto.position.y < tela.position.y + 40.0,
		"o rosto do cientista fica no canto de cima à direita, fora da tela do computador %s" % rosto)
	_checar(not rosto.intersects(fechar) and rosto.position.x > jogo.size.x * 0.5,
		"   do lado oposto ao \"para fechar\"")
	_checar(puzzle.alvos_do_cursor().has(rosto), "   e é alvo do cursor do controle")
	puzzle._input(_movimento(rosto.get_center()))
	_checar(botao.sobre, "   com o mouse em cima, ele acende")
	# (Sem janela não há ponteiro para conferir.)
	if DisplayServer.get_name() != "headless":
		_checar(Input.get_current_cursor_shape() == Input.CURSOR_POINTING_HAND, "   e o cursor vira a mãozinha")
	puzzle._input(_movimento(Vector2(5, 890)))
	_checar(not botao.sobre, "   e apaga quando o mouse sai")


## A fala por cima do puzzle, com o rosto fora do canto.
func _conferir_a_fala_por_cima(puzzle: CanvasLayer) -> void:
	_checar(puzzle.explicacao.camada_da_fala() > puzzle.layer,
		"a fala vai numa camada acima da do puzzle (%d > %d)" % [puzzle.explicacao.camada_da_fala(), puzzle.layer])
	_checar(not puzzle.botao_do_cientista.visible, "o rosto sai do canto enquanto ele fala")
	_checar(puzzle.alvos_do_cursor().is_empty() or not puzzle.alvos_do_cursor().has(puzzle.botao_do_cientista.retangulo()),
		"   e deixa de ser alvo")


## Só o que ele diz, sem os comandos da timeline ([signal arg="setas_de_cima"]).
func _so_as_falas(texto: String) -> String:
	var falas := ""
	for linha in texto.split("\n"):
		if linha.begins_with("cientista") and linha.contains(": "):
			falas += linha.substr(linha.find(": ") + 2) + "\n"
	return falas


## Os elementos da contagem, na ordem em que aparecem ("C = 2   O = 2   H = 2").
func _ordem_da_contagem(rotulo: RichTextLabel) -> Array:
	var ordem := []
	for achado in RegEx.create_from_string("([A-Z][a-z]?) = ").search_all(rotulo.get_parsed_text()):
		ordem.append(achado.get_string(1))
	return ordem


## Clica no rosto, com o mouse. True quando a fala começou.
func _pedir(puzzle: CanvasLayer) -> bool:
	var centro: Vector2 = puzzle.botao_do_cientista.retangulo().get_center()
	await _clicar_seta(puzzle, centro)
	return await _esperar(func() -> bool: return Dialogic.current_timeline != null and puzzle.explicacao.falando, 3.0)


func _montar(cena: String) -> CanvasLayer:
	if Dialogic.current_timeline != null:
		Dialogic.end_timeline(true)
	var puzzle: CanvasLayer = (load(cena) as PackedScene).instantiate()
	get_tree().root.add_child(puzzle)
	for i in 3:
		await get_tree().process_frame
	return puzzle


func _desmontar(puzzle: CanvasLayer) -> void:
	if Dialogic.current_timeline != null:
		Dialogic.end_timeline(true)
	get_tree().paused = false
	puzzle.queue_free()
	for i in 3:
		await get_tree().process_frame


## O holofote tem um furo que cobre este lugar (pelo nome do roteiro)?
func _tem_furo(puzzle: CanvasLayer, nome: String) -> bool:
	var destaque: DestaqueTutorial = puzzle.destaque
	var lugares: Array[Rect2] = puzzle.retangulos_para([nome])
	if lugares.is_empty():
		return false
	var esperado: Rect2 = destaque.get_global_transform().affine_inverse() * lugares[0]
	for furo: Rect2 in destaque._furos_para:
		if furo.grow(1.0).encloses(esperado):
			return destaque.esta_ativo()
	return false


## O holofote tem a caixa de ênfase neste lugar?
func _tem_enfase(puzzle: CanvasLayer, nome: String) -> bool:
	var destaque: DestaqueTutorial = puzzle.destaque
	var esperado: Rect2 = destaque.get_global_transform().affine_inverse() * puzzle.retangulos_para([nome])[0]
	for enfase: Rect2 in destaque._enfases:
		if enfase.position.distance_to(esperado.position) < 2.0 and enfase.size.distance_to(esperado.size) < 2.0:
			return destaque.esta_ativo()
	return false


## O texto da fala na tela agora ("" sem fala).
func _texto_da_fala() -> String:
	var evento = Dialogic.current_timeline_events[Dialogic.current_event_idx] \
		if Dialogic.current_timeline != null and Dialogic.current_event_idx >= 0 \
			and Dialogic.current_event_idx < Dialogic.current_timeline_events.size() else null
	return evento.text if evento is DialogicTextEvent else ""


## Avança a fala, como quem joga, até aparecer a frase com esse trecho.
func _avancar_ate(trecho: String) -> bool:
	var toques := 0
	while not _texto_da_fala().contains(trecho) and toques < 40 and Dialogic.current_timeline != null:
		Dialogic.Inputs.handle_input()
		await _esperar_segundos(0.2)
		toques += 1
	# O sinal vem logo antes da frase: um quadro para o holofote ir para lá.
	await get_tree().process_frame
	return _texto_da_fala().contains(trecho)


## Avança até a fala acabar e o roteiro terminar.
func _passar_ate_acabar(puzzle: CanvasLayer) -> bool:
	var toques := 0
	while puzzle.explicacao.falando and toques < 60:
		if Dialogic.current_timeline != null:
			Dialogic.Inputs.handle_input()
		await _esperar_segundos(0.2)
		toques += 1
	await _esperar_segundos(0.3)
	return not puzzle.explicacao.falando and Dialogic.current_timeline == null


## Um clique de mouse de verdade (movimento, apertar e soltar) no ponto.
func _clicar_seta(puzzle: CanvasLayer, ponto: Vector2) -> void:
	puzzle._input(_movimento(ponto))
	puzzle._input(_clique(ponto, true))
	puzzle._input(_clique(ponto, false))
	await get_tree().process_frame


func _clique(pos: Vector2, pressionado: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressionado
	ev.position = pos
	return ev


func _movimento(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	return ev


func _tecla(codigo: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = codigo
	ev.pressed = true
	return ev


func _esperar(condicao: Callable, limite: float) -> bool:
	var t := 0.0
	while not condicao.call() and t < limite:
		await get_tree().process_frame
		t += get_process_delta_time()
	return condicao.call()


func _esperar_segundos(segundos: float) -> void:
	await get_tree().create_timer(segundos, true).timeout
