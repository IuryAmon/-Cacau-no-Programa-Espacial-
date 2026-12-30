extends Node

# Teste da CORRENTE DE VAPOR (scripts/fases/corrente_vapor.gd), numa sala montada
# aqui: ela sopra para um lado e para o outro, com uma calmaria na virada; leva a
# Cacau no ar, mas não a varre parada no chão nem a enfia na parede; não mostra a
# área, só os riscos; e o som sobe e desce com o vento.
#
#   godot --headless --fixed-fps 60 --path . res://tools/teste_corrente_vapor.tscn

const PLAYER := "res://scenes/player.tscn"
const PISO := 0.0
const PAREDE := 700.0
const ATE_A_SOLA := 36.0

var _falhas := 0
var _sala: Node2D
var _vento: CorrenteVapor
var _cacau: CharacterBody2D


func _ready() -> void:
	await get_tree().process_frame
	_montar_a_sala()
	await _segundos(0.5)
	_sem_contorno()
	await _o_ciclo()
	await _no_chao()
	await _no_ar()
	await _na_parede()
	await _o_som()
	await _desligando()
	print("\n>>> %s <<<" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	get_tree().quit(1 if _falhas > 0 else 0)


func _montar_a_sala() -> void:
	_sala = Node2D.new()
	add_child(_sala)
	_bloco(Rect2(-1500, PISO, 3000, 60))
	_bloco(Rect2(PAREDE, -1000, 60, 1000))
	_vento = CorrenteVapor.criar(_sala, "Vento", Vector2(0, -300), {"tamanho": Vector2(2400, 600), "empuxo": 300.0})
	_cacau = load(PLAYER).instantiate()
	_cacau.position = Vector2(0, PISO - ATE_A_SOLA)
	_sala.add_child(_cacau)


func _bloco(area: Rect2) -> void:
	var corpo := StaticBody2D.new()
	var forma := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = area.size
	forma.shape = retangulo
	corpo.position = area.get_center()
	corpo.add_child(forma)
	_sala.add_child(corpo)


func _sem_contorno() -> void:
	print("\n--- O desenho ---")
	_checar(_vento.find_children("*", "ColorRect", true, false).is_empty() and not _vento.has_node("Faixa"),
		"a área não tem retângulo nenhum: só os riscos")
	_checar(_vento._riscos.size() > 20, "   %d riscos de vapor" % _vento._riscos.size())
	_checar(_vento._some_na_beirada(0.0, 300.0) <= 0.0 and _vento._some_na_beirada(1200.0, 2.0) < 0.05
		and _vento._some_na_beirada(1200.0, 300.0) >= 1.0, "   que somem aos poucos antes da beirada")


func _o_ciclo() -> void:
	print("\n--- O ciclo ---")
	var meio := _vento.tempo_soprando * 0.5
	_por_o_ciclo_em(meio)
	_checar(is_equal_approx(_vento.forca(), 1.0), "sopra primeiro para o lado da \"direcao\" (%.2f)" % _vento.forca())
	var risco: Dictionary = _vento._riscos[0]
	risco["x"] = 1000.0
	await _quadros(5)
	_checar(risco["x"] > 1010.0, "   e os riscos correm para lá")
	_por_o_ciclo_em(_vento.tempo_soprando + _vento.tempo_virada * 0.5)
	_checar(absf(_vento.forca()) < 0.01, "na virada ele para (%.2f)" % _vento.forca())
	_por_o_ciclo_em(_vento.tempo_soprando + _vento.tempo_virada + meio)
	_checar(is_equal_approx(_vento.forca(), -1.0), "e sopra para o outro (%.2f)" % _vento.forca())
	risco["x"] = 1000.0
	await _quadros(5)
	_checar(risco["x"] < 990.0, "   com os riscos voltando")
	_vento.alternar = false
	_checar(is_equal_approx(_vento.forca(), 1.0), "com \"alternar\" desligado, fica sempre no mesmo lado")
	_vento.alternar = true


func _no_chao() -> void:
	print("\n--- No chão ---")
	_por_o_ciclo_em(0.0)
	await _por_em(0.0)
	var x := _cacau.global_position.x
	await _segundos(_vento.tempo_soprando)
	_checar(absf(_cacau.global_position.x - x) < 1.0,
		"parada, ela espera a rajada sem sair do lugar (andou %.1f px)" % (_cacau.global_position.x - x))
	var a_favor := await _andar(0.0)
	var contra := await _andar(_vento.tempo_soprando + _vento.tempo_virada)
	_checar(a_favor > contra * 1.3 and contra > 50.0,
		"andando, ela sente uma parte (%.0f px a favor, %.0f contra)" % [a_favor, contra])


func _no_ar() -> void:
	print("\n--- No ar ---")
	var a_favor := await _pular(0.2)
	var contra := await _pular(_vento.tempo_soprando + _vento.tempo_virada + 0.2)
	_vento.ativa = false
	_vento.set_physics_process(false)
	var sem := await _pular(0.0)
	_vento.ativa = true
	_vento._folego = 1.0
	_vento.set_physics_process(true)
	_checar(a_favor > sem * 1.4, "a rajada a favor alonga o pulo (%.0f px; sem vento, %.0f)" % [a_favor, sem])
	_checar(contra < sem * 0.6 and contra > 0.0, "a contrária encurta (%.0f px)" % contra)


func _na_parede() -> void:
	print("\n--- Contra a parede ---")
	_por_o_ciclo_em(0.0)
	_cacau.global_position = Vector2(PAREDE - 40.0, PISO - 260.0)
	_cacau.velocity = Vector2.ZERO
	var mais_longe := -INF
	for i in 40:
		await get_tree().physics_frame
		mais_longe = maxf(mais_longe, _cacau.global_position.x)
	_checar(mais_longe < PAREDE and _cacau.global_position.x > PAREDE - 60.0,
		"o vento a encosta na parede, sem atravessar (x %.0f, a parede em %.0f)" % [mais_longe, PAREDE])


func _o_som() -> void:
	print("\n--- O som ---")
	var som := _vento._som
	_checar(som.playing and som.stream.resource_path.ends_with("vento_continuo.ogg") and som.stream.loop,
		"o vento toca em laço")
	await _por_em(0.0)
	_por_o_ciclo_em(1.0)
	await _quadros(3)
	var soprando := som.volume_db
	var de_onde := som.position.x
	_checar(absf(soprando - _vento.volume_db) < 0.2, "soprando, no volume do Inspector (%.1f dB)" % soprando)
	_por_o_ciclo_em(_vento.tempo_soprando + _vento.tempo_virada * 0.5)
	await _quadros(2)
	_checar(som.volume_db < soprando - 15.0, "na calmaria quase some (%.1f dB)" % som.volume_db)
	_por_o_ciclo_em(_vento.tempo_soprando + _vento.tempo_virada + 1.0)
	await _quadros(3)
	_checar(som.position.x > de_onde + 120.0, "e vem do lado de onde o vento sopra (%.0f, depois %.0f)" % [de_onde, som.position.x])


func _desligando() -> void:
	print("\n--- Desligado pelo ventilador ---")
	_vento.desligar()
	_checar(not _vento.ativa, "deixa de empurrar na hora")
	await _segundos(CorrenteVapor.TEMPO_DE_MORRER + 0.2)
	_checar(is_zero_approx(_vento.forca()) and not _vento._som.playing, "   e o vento e o som morrem aos poucos")


# ─────────────────────────────────────────────────────────────

func _por_o_ciclo_em(t: float) -> void:
	_vento._tempo = t


func _por_em(x: float) -> void:
	_cacau.global_position = Vector2(x, PISO - ATE_A_SOLA - 1.0)
	_cacau.velocity = Vector2.ZERO
	await _quadros(6)


## Quanto ela anda para a direita em meio segundo, com o ciclo em "t".
func _andar(t: float) -> float:
	await _por_em(-400.0)
	_por_o_ciclo_em(t)
	var x := _cacau.global_position.x
	Input.action_press("ui_right")
	await _segundos(0.5)
	Input.action_release("ui_right")
	return _cacau.global_position.x - x


## O comprimento de um pulo para a direita, com o ciclo em "t".
func _pular(t: float) -> float:
	await _por_em(-400.0)
	_por_o_ciclo_em(t)
	var x := _cacau.global_position.x
	Input.action_press("ui_right")
	Input.action_press("jump")
	await _quadros(4)
	Input.action_release("jump")
	for i in 120:
		await get_tree().physics_frame
		if _cacau.is_on_floor():
			break
	Input.action_release("ui_right")
	return _cacau.global_position.x - x


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _segundos(s: float) -> void:
	await _quadros(roundi(s * 60.0))


func _checar(certo: bool, texto: String) -> void:
	print("  %s %s" % ["ok   " if certo else "FALHA", texto])
	if not certo:
		_falhas += 1
