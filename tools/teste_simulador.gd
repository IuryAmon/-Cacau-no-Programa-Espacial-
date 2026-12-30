extends Node

# Teste da fase da nave: o simulador de voo do foguete pousado
# (scripts/simulador/ e scenes/simulador/simulador_lua.tscn).
#
#   * a química das moléculas: quantos tiros cada uma pede, a fórmula de cada
#     passo (H₂SO₄ -> HSO₄⁻ -> SO₄²⁻), e o íon errado ricocheteia;
#   * a carga principal: três H, o OH⁻ arranca, o H⁺ no corpo devolve o próton
#     (a base conjugada), o bicarbonato morde os três, e no fim sobra PO₄³⁻;
#   * os textos da fase e as falas do Dr. Chico seguem as regras dos textos do
#     jogo (sem dois-pontos, ponto e vírgula, travessão nem reticência de um
#     caractere, e nada de parênteses na fala);
#   * os pontos: cada grupo vale 3, pago na neutralização, vezes a cadeia;
#   * a nave: os respingos só pegam a cabine, o tampão segura uma pancada, o
#     encontrão espalha a molécula sem pontos, o bicarbonato limpa a tela;
#   * os itens: a concentração sobe os canos, no máximo vira outro item, com o
#     casco baixo o que cai é reparo, e o ímã traz o item até a nave;
#   * a rota: o placar abre os setores, cada setor vira checkpoint, a carga
#     principal fecha a conta em 1000 junto com a vitória, a amostra vira o P
#     na volta ao foguete, e perder o casco recomeça do checkpoint.
#
#   godot --headless --fixed-fps 60 --path . res://tools/teste_simulador.tscn
#
# Com "-- --piloto" roda só o PILOTO AUTOMÁTICO: ele joga a fase inteira do
# começo (mira na molécula da frente com o canhão certo, solta bicarbonato
# quando aperta, não desvia de nada) e imprime, por setor, quanto tempo levou,
# quantas ondas apareceram e quantos respingos foram cuspidos, passaram
# raspando a cabine e acertaram. É a régua do ritmo e da pressão da fase, não
# uma prova: uma pessoa leva mais tempo que ele. Em 2026-11-26 deu 169 s, com
# 1, 4, 15, 28 e 258 respingos cuspidos (setores 1 a 4 e a carga principal) e
# 1 acerto.
# Com "-- --humano" o piloto imita uma pessoa: demora a reagir a cada alvo
# novo, às vezes pega o canhão errado e não alinha certinho.
# Com "-- --capturas=<pasta>" (e SEM --headless, com --windowed --resolution
# 1600x900) o piloto salva fotos da fase em alguns momentos.

const CENA := "res://scenes/simulador/simulador_lua.tscn"
const Arte := preload("res://scripts/simulador/arte_simulador.gd")
const Molecula := preload("res://scripts/simulador/molecula_simulador.gd")
const Chefe := preload("res://scripts/simulador/chefe_fosforico.gd")
const Coletaveis := preload("res://scripts/simulador/coletaveis_simulador.gd")
const Diretor := preload("res://scripts/simulador/diretor_de_ondas.gd")
const Nave := preload("res://scripts/simulador/nave_player.gd")
const Sim := preload("res://scripts/simulador/simulador_lua.gd")

const TIMELINES := ["simulador_ligar", "simulador_ligar_de_novo", "simulador_derrota", "simulador_saida",
	"simulador_vitoria", "simulador_vitoria_de_novo"]
const PROIBIDOS := [":", ";", "—", "–", "…"]

var _falhas := 0
var _sim: Node2D = null
var _piloto := false
var _pasta_capturas := ""
## Piloto "humano" ("-- --humano"): demora a reagir, erra o canhão de vez em
## quando e não alinha certinho. Dá uma ideia de quanto uma pessoa leva.
var _humano := false
var _alvo_do_piloto: Object = null
var _reacao := 0.0
var _canhao_errado := 0.0
var _desvio_y := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg == "--piloto":
			_piloto = true
		elif arg == "--humano":
			_piloto = true
			_humano = true
		elif arg.begins_with("--capturas="):
			_pasta_capturas = arg.trim_prefix("--capturas=")
			_piloto = true
	await get_tree().process_frame
	# Nada de ficar preso esperando: um teste travado sai com erro.
	get_tree().create_timer(1500.0 if _piloto else 420.0, true, false, true).timeout.connect(func() -> void:
		print("\n>>> TEMPO ESGOTADO <<<")
		get_tree().quit(2))
	Dialogic.Inputs.auto_advance.enabled_forced = true
	Dialogic.Inputs.auto_advance.fixed_delay = 0.3
	Dialogic.Inputs.auto_advance.per_character_delay = 0.0

	if _piloto:
		await _testar_piloto_automatico()
	else:
		_testar_quimica()
		_testar_chefe()
		_testar_textos()
		await _testar_pontos_e_cadeia()
		await _testar_nave()
		await _testar_itens()
		await _testar_rota()
		await _testar_derrota_e_checkpoint()
	print("\n>>> %s <<<" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	get_tree().quit(1 if _falhas > 0 else 0)


func _checar(condicao: bool, descricao: String) -> void:
	print(("  ok    " if condicao else "  FALHA ") + descricao)
	if not condicao:
		_falhas += 1


# ─────────────────────────────────────────────
#  A QUÍMICA (sem cena)
# ─────────────────────────────────────────────

func _testar_quimica() -> void:
	print("\n--- A QUÍMICA DAS MOLÉCULAS ---")
	var esperado := {
		"HCl": ["HCl", "Cl⁻"],
		"NaOH": ["NaOH", "Na⁺"],
		"H2SO4": ["H₂SO₄", "HSO₄⁻", "SO₄²⁻"],
		"CaOH2": ["Ca(OH)₂", "CaOH⁺", "Ca²⁺"],
		"H3PO4": ["H₃PO₄", "H₂PO₄⁻", "HPO₄²⁻", "PO₄³⁻"],
		"AlOH3": ["Al(OH)₃", "Al(OH)₂⁺", "Al(OH)²⁺", "Al³⁺"],
	}
	for especie: String in esperado:
		var m := Molecula.new()
		m.configurar(especie, Vector2(800, 450))
		var acido := m.natureza == Arte.Natureza.ACIDO
		_checar(acido == especie.begins_with("H"), "%s é %s" % [especie, "ácido" if acido else "base"])
		var certo := Arte.contraria(m.natureza)
		var desvio := m.receber_tiro(m.natureza, m.position + Vector2(-40, 0))
		var formulas: Array = [m.formula()]
		var tiros := 0
		var ultimo: int = Molecula.Resultado.NADA
		while not m.morta and tiros < 10:
			ultimo = m.receber_tiro(certo, m.position + Vector2(-40, 0))
			formulas.append(m.formula())
			tiros += 1
		var pedidos: int = (esperado[especie] as Array).size() - 1
		_checar(desvio == Molecula.Resultado.DESVIO and m.grupos_iniciais == pedidos,
			"%s: o íon da mesma natureza ricocheteia" % especie)
		_checar(tiros == pedidos and ultimo == Molecula.Resultado.NEUTRALIZADA,
			"%s pede %d %s (pediu %d)" % [especie, pedidos, Arte.ion_contra(m.natureza), tiros])
		_checar(formulas == esperado[especie], "%s: a fórmula de cada passo %s" % [especie, formulas])
		m.free()
	_checar(Molecula.ESPECIES["H3PO4"].get("solta_fosfato", false)
		and not Molecula.ESPECIES["H2SO4"].get("solta_fosfato", false),
		"só o ácido fosfórico deixa fosfato")
	_checar(Diretor.etiqueta_de("H2SO4") == "H₂SO₄ pede 2 OH⁻" and Diretor.etiqueta_de("AlOH3") == "Al(OH)₃ pede 3 H⁺",
		"a etiqueta da primeira de cada espécie diz quantos tiros ela pede")


func _testar_chefe() -> void:
	print("\n--- A CARGA PRINCIPAL (H₃PO₄ gigante) ---")
	var c := Chefe.new()
	c.entrou = true
	var corpo := {"tipo": "P", "i": 0}
	_checar(c.formula() == "H₃PO₄" and c.quantos_h() == 3, "começa inteiro, com os três H")
	_checar(c.receber_tiro(Arte.Natureza.ACIDO, corpo) == Chefe.Resultado.DESVIO,
		"enquanto é H₃PO₄, H⁺ no corpo ricocheteia (não cabe mais próton)")
	_checar(c.receber_tiro(Arte.Natureza.ACIDO, {"tipo": "H", "i": 0}) == Chefe.Resultado.DESVIO,
		"H⁺ no H também ricocheteia")
	var acertos := 0
	var r: int = Chefe.Resultado.ACERTO
	while r == Chefe.Resultado.ACERTO and acertos < 1000:
		r = c.receber_tiro(Arte.Natureza.BASE, {"tipo": "H", "i": 0})
		acertos += 1
	_checar(r == Chefe.Resultado.PERDEU_H and acertos == int(Chefe.VIDA_DO_H) and c.formula() == "H₂PO₄⁻",
		"cada H aguenta %d OH⁻, e sem o primeiro ele vira H₂PO₄⁻ (%d tiros)" % [int(Chefe.VIDA_DO_H), acertos])
	for k in 10:
		c.receber_tiro(Arte.Natureza.BASE, {"tipo": "H", "i": 1})
	_checar(c.receber_tiro(Arte.Natureza.ACIDO, corpo) == Chefe.Resultado.PROTONADO
		and is_equal_approx(c.vida_h[1], Chefe.VIDA_DO_H - 10.0 + Chefe.CURA_POR_H),
		"já base conjugada, H⁺ no corpo devolve o próton ao H mais ferido (%.1f)" % c.vida_h[1])
	var antes: Array[float] = c.vida_h.duplicate()
	var bomba: Array = c.dano_de_bomba(14.0)
	_checar(bomba.size() == 2 and is_equal_approx(c.vida_h[1], antes[1] - 14.0)
		and is_equal_approx(c.vida_h[2], antes[2] - 14.0) and c.vida_h[0] == 0.0,
		"o bicarbonato morde os H que ainda estão presos")
	var fim: int = Chefe.Resultado.NADA
	var guarda := 0
	while not c.derrotado and guarda < 2000:
		var i := 1 if c.vida_h[1] > 0.0 else 2
		fim = c.receber_tiro(Arte.Natureza.BASE, {"tipo": "H", "i": i})
		guarda += 1
	_checar(fim == Chefe.Resultado.DERROTADO and c.formula() == "PO₄³⁻" and c.quantos_h() == 0,
		"sem os três H, sobra o fosfato PO₄³⁻")
	_checar(c.receber_tiro(Arte.Natureza.BASE, {"tipo": "H", "i": 2}) == Chefe.Resultado.DESVIO,
		"derrotado, ele não responde mais")
	c.free()

	# A cor da cusparada segue a espécie: 10 s de ataques em cada fase.
	var falso := MundoFalso.new()
	var nomes := ["H₃PO₄ cospe só ácido", "H₂PO₄⁻, anfótero, cospe ácido e base", "HPO₄²⁻ cospe só base"]
	for f in 3:
		var c2 := Chefe.new()
		c2.mundo = falso
		c2.entrou = true
		for k in 3:
			c2.vida_h[k] = 0.0 if k < f else Chefe.VIDA_DO_H
		falso.cores.clear()
		for q in 600:
			c2.atualizar(1.0 / 60.0, Vector2(330, 450))
		var acidos := falso.cores.count(Arte.Natureza.ACIDO)
		var bases := falso.cores.count(Arte.Natureza.BASE)
		var certo: bool = [acidos > 0 and bases == 0, acidos > 0 and bases > 0, acidos == 0 and bases > 0][f]
		_checar(certo, "%s (%d vermelhos, %d azuis)" % [nomes[f], acidos, bases])
		c2.free()
	falso.free()


## Faz as vezes do simulador para o chefe cuspir sem cena: só anota a cor.
class MundoFalso extends Node:
	var cores: Array[int] = []

	func chefe_cuspiu(_pos: Vector2, _vel: Vector2, _raio: float = 8.0, _acel: float = 0.0,
			natureza: int = 0) -> void:
		cores.append(natureza)


func _testar_textos() -> void:
	print("\n--- OS TEXTOS DA FASE E AS FALAS ---")
	var textos: Array[String] = []
	for s: Dictionary in Diretor.SETORES:
		textos.append_array([s["titulo"], s["nome"], s["dica"]])
	textos.append_array([Diretor.CHEFE["titulo"], Diretor.CHEFE["nome"], Diretor.CHEFE["dica"]])
	for especie: String in Molecula.ESPECIES:
		textos.append(Diretor.etiqueta_de(especie))
	for nome: String in Coletaveis.NOMES.values():
		textos.append(nome)
	# Os anúncios e textos que sobem, escritos no simulador.
	var regex := RegEx.create_from_string("\"([^\"]*)\"")
	for arquivo in ["res://scripts/simulador/simulador_lua.gd", "res://scripts/simulador/hud_simulador.gd"]:
		for linha in FileAccess.get_file_as_string(arquivo).split("\n"):
			if not (linha.contains("anunciar(") or linha.contains("mensagem(") or linha.contains("_efeitos.texto(")):
				continue
			for achado in regex.search_all(linha):
				textos.append(achado.get_string(1))
	var ruins := PackedStringArray()
	for t in textos:
		for sinal: String in PROIBIDOS:
			if t.contains(sinal):
				ruins.append(t)
	_checar(ruins.is_empty() and textos.size() > 30,
		"%d textos da tela sem dois-pontos, ponto e vírgula, travessão ou … %s" % [textos.size(), ruins])

	var registro: Dictionary = ProjectSettings.get_setting("dialogic/directories/dtl_directory", {})
	for nome: String in TIMELINES:
		var caminho := "res://timelines/%s.dtl" % nome
		_checar(FileAccess.file_exists(caminho), "%s existe" % nome)
		if nome != "simulador_vitoria_de_novo":
			_checar(registro.get(nome, "") == caminho, "%s está registrada no Dialogic" % nome)
		var ruim := PackedStringArray()
		for linha in FileAccess.get_file_as_string(caminho).split("\n"):
			if not linha.begins_with("cientista"):
				continue
			var fala := linha.substr(linha.find(": ") + 2)
			for sinal: String in PROIBIDOS + ["(", ")"]:
				if fala.contains(sinal):
					ruim.append(fala.left(40))
		_checar(ruim.is_empty(), "%s: a fala sem sinal de IA nem parênteses %s" % [nome, ruim])
	_checar(load("res://timelines/simulador_vitoria_de_novo.dtl") != null,
		"a vitória repetida abre pelo caminho (antes de o editor registrar a timeline)")
	var ligar := FileAccess.get_file_as_string("res://timelines/simulador_ligar.dtl")
	_checar(ligar.contains("1000 pontos") and ligar.contains("fosfato") and ligar.contains("canhão azul dispara OH-")
		and ligar.contains("canhão vermelho dispara H+"),
		"o briefing fala da meta, do fosfato e das cores novas dos canhões")
	_checar(FileAccess.get_file_as_string("res://timelines/simulador_vitoria.dtl").contains("Fósforo, o P do CHONPS"),
		"a vitória entrega o fósforo")


# ─────────────────────────────────────────────
#  NA CENA
# ─────────────────────────────────────────────

func _abrir() -> Node2D:
	await _fechar()
	var cena: Node2D = load(CENA).instantiate()
	get_tree().root.add_child(cena)
	get_tree().current_scene = cena
	_sim = cena
	await _ate(func() -> bool: return is_instance_valid(cena) and cena._nave.ativa, 8.0)
	return cena


func _fechar() -> void:
	if is_instance_valid(_sim):
		_sim.queue_free()
		_sim = null
		await get_tree().process_frame
		await get_tree().process_frame


## Abre a cena e para o diretor: nenhuma onda entra sozinha.
func _abrir_quieta() -> Node2D:
	SimuladorEstado.apagar_checkpoint()
	var sim := await _abrir()
	sim._diretor.parar()
	sim._nave.invulneravel = 0.0
	return sim


## Uma molécula parada em [param pos] (sem cuspir).
func _molecula(sim: Node2D, especie: String, pos: Vector2) -> Node2D:
	var m: Node2D = sim.criar_molecula(especie, pos, {"velocidade": 0.0})
	return m


## Um tiro da nave de [param de] para a direita.
func _atirar(sim: Node2D, y: float, natureza: int, x: float = 700.0) -> void:
	sim._projeteis.disparar(Vector2(x, y), Vector2.RIGHT, natureza)


func _testar_pontos_e_cadeia() -> void:
	print("\n--- OS PONTOS E A CADEIA ---")
	var sim := await _abrir_quieta()
	_checar(sim.pontos == 0 and SimuladorEstado.PONTUACAO_ALVO == 1000, "a meta é 1000 e começa do zero")
	var m := _molecula(sim, "H2SO4", Vector2(1000, 400))
	await _quadros(2)
	_atirar(sim, 400, Arte.Natureza.ACIDO)
	await _quadros(25)
	_checar(m.grupos == 2 and sim.pontos == 0, "H⁺ no ácido sulfúrico ricocheteia, sem ponto")
	_atirar(sim, 400, Arte.Natureza.BASE)
	await _quadros(25)
	_checar(m.grupos == 1 and m.formula() == "HSO₄⁻" and sim.pontos == 0,
		"o primeiro OH⁻ arranca um H (HSO₄⁻), e os pontos esperam a neutralização")
	_atirar(sim, 400, Arte.Natureza.BASE)
	await _quadros(25)
	_checar(not is_instance_valid(m) or m.morta, "o segundo OH⁻ neutraliza")
	_checar(sim.pontos == 2 * Sim.PONTOS_POR_GRUPO, "2 grupos x %d = %d pontos" % [Sim.PONTOS_POR_GRUPO, sim.pontos])

	# A cadeia: 8 neutralizações seguidas e o multiplicador vai a x2.
	sim.pontos = 0
	sim.cadeia = 0
	for k in 8:
		var y := 220.0 + k * 70.0
		_molecula(sim, "NaOH", Vector2(1000, y))
	await _quadros(2)
	for k in 8:
		_atirar(sim, 220.0 + k * 70.0, Arte.Natureza.ACIDO)
		await _quadros(6)
	await _quadros(20)
	_checar(sim.cadeia == 8 and sim.multiplicador() == 2, "8 seguidas: cadeia 8, x2 (cadeia %d)" % sim.cadeia)
	_checar(sim.pontos == 7 * Sim.PONTOS_POR_GRUPO + 2 * Sim.PONTOS_POR_GRUPO,
		"sete a %d ponto e a oitava já dobrada (%d)" % [Sim.PONTOS_POR_GRUPO, sim.pontos])
	await _segundos(Sim.JANELA_DA_CADEIA + 0.3)
	_checar(sim.cadeia == 0 and sim.multiplicador() == 1, "sem neutralizar ninguém, a cadeia quebra")


func _testar_nave() -> void:
	print("\n--- A NAVE ---")
	var sim := await _abrir_quieta()
	var nave: Node2D = sim._nave
	var cabine: Vector2 = nave.ponto_do_hitbox()
	sim._projeteis.cuspir(cabine + Vector2(0, -40) + Vector2(300, 0), Vector2(-500, 0), Arte.Natureza.ACIDO)
	await _quadros(60)
	_checar(nave.vida == Nave.VIDA_MAXIMA, "respingo passando por cima do casco, longe da cabine, não machuca")
	sim._projeteis.cuspir(cabine + Vector2(300, 0), Vector2(-500, 0), Arte.Natureza.ACIDO)
	await _quadros(60)
	_checar(nave.vida == Nave.VIDA_MAXIMA - Sim.DANO_DO_RESPINGO and nave.invulneravel > 0.0,
		"na cabine, tira %d e pisca invulnerável (casco %d)" % [Sim.DANO_DO_RESPINGO, nave.vida])
	await _segundos(Nave.INVULNERAVEL_APOS_DANO + 0.1)
	nave.ligar_escudo()
	sim._projeteis.cuspir(nave.ponto_do_hitbox() + Vector2(300, 0), Vector2(-500, 0), Arte.Natureza.BASE)
	await _quadros(60)
	_checar(nave.vida == Nave.VIDA_MAXIMA - Sim.DANO_DO_RESPINGO and not nave.escudo,
		"o tampão segura a pancada inteira e se gasta")

	# O encontrão: a molécula se espalha, sem pontos, e o casco sente.
	await _segundos(Nave.INVULNERAVEL_APOS_ESCUDO + 0.1)
	var vida_antes: int = nave.vida
	sim.pontos = 0
	var m := _molecula(sim, "NaOH", nave.position + Vector2(60, 0))
	await _quadros(3)
	_checar((not is_instance_valid(m) or m.morta) and sim.pontos == 0
		and nave.vida == vida_antes - int(Molecula.PORTES[Molecula.Porte.PEQUENO]["dano"]),
		"encostar numa molécula espalha ela sem ponto e tira %d do casco" % (vida_antes - nave.vida))

	# O bicarbonato: um grupo de cada molécula, e os respingos somem.
	await _segundos(Nave.INVULNERAVEL_APOS_DANO + 0.1)
	sim.pontos = 0
	sim.cadeia = 0
	nave.bombas = 1
	var sulfurico := _molecula(sim, "H2SO4", Vector2(1100, 300))
	var soda := _molecula(sim, "NaOH", Vector2(1100, 600))
	for k in 3:
		sim._projeteis.cuspir(Vector2(1200, 200 + k * 200), Vector2(-60, 0), Arte.Natureza.ACIDO)
	await _quadros(3)
	Input.action_press(&"interact")
	await _quadros(2)
	Input.action_release(&"interact")
	await _quadros(3)
	var respingos_vivos := 0
	for r in sim._projeteis.respingos:
		if r.vivo:
			respingos_vivos += 1
	_checar(nave.bombas == 0 and respingos_vivos == 0, "E solta o bicarbonato: os respingos somem")
	_checar(sulfurico.grupos == 1 and (not is_instance_valid(soda) or soda.morta),
		"e cada molécula perde um grupo (o NaOH, que só tinha um, fica neutralizado)")
	_checar(sim.pontos == Sim.PONTOS_POR_GRUPO + 3 * Sim.PONTOS_POR_RESPINGO,
		"%d do NaOH e %d por respingo apagado (%d)" % [Sim.PONTOS_POR_GRUPO, Sim.PONTOS_POR_RESPINGO, sim.pontos])
	_checar(nave.invulneravel > 1.0, "e a nave fica um instante protegida")


func _testar_itens() -> void:
	print("\n--- OS ITENS ---")
	var sim := await _abrir_quieta()
	var nave: Node2D = sim._nave
	var canos_antes: int = (Nave.NIVEIS[nave.nivel]["canos"] as Array).size()
	sim._pegou(Coletaveis.CONCENTRACAO, nave.position)
	_checar(nave.nivel == 1 and (Nave.NIVEIS[1]["canos"] as Array).size() > canos_antes,
		"a concentração sobe um nível e ganha cano (%s)" % nave.rotulo_do_nivel())
	nave.nivel = Nave.NIVEIS.size() - 1
	sim._soltar_item(Coletaveis.CONCENTRACAO, Vector2(1000, 450))
	_checar(sim._coletaveis.itens.back().tipo == Coletaveis.TAMPAO,
		"no máximo da concentração, o frasco que ia cair vira tampão")
	nave.ligar_escudo()
	sim._soltar_item(Coletaveis.CONCENTRACAO, Vector2(1000, 450))
	_checar(sim._coletaveis.itens.back().tipo == Coletaveis.BICARBONATO, "e com o tampão ligado, bicarbonato")
	nave.vida = 30
	sim._soltar_item(Coletaveis.BICARBONATO, Vector2(1000, 450))
	_checar(sim._coletaveis.itens.back().tipo == Coletaveis.REPARO, "com o casco baixo, o que cai é reparo")
	sim._soltar_item(Coletaveis.CONCENTRACAO, Vector2(1000, 450))
	_checar(sim._coletaveis.itens.back().tipo != Coletaveis.REPARO or nave.nivel_maximo(),
		"(a concentração continua sendo concentração, se ainda não está no máximo)")
	sim._coletaveis.limpar()

	# O ímã: o item perto vem sozinho até a nave.
	nave.vida = Nave.VIDA_MAXIMA
	nave.bombas = 1
	sim._coletaveis.soltar(Coletaveis.BICARBONATO, nave.position + Vector2(240, 0))
	await _segundos(1.5)
	_checar(nave.bombas == 2 and sim._coletaveis.itens.is_empty(), "o ímã traz o bicarbonato até a nave")

	# O ácido fosfórico neutralizado deixa o fosfato.
	var m := _molecula(sim, "H3PO4", Vector2(1100, 450))
	await _quadros(2)
	for k in 3:
		_atirar(sim, 450, Arte.Natureza.BASE, 800)
		await _quadros(14)
	await _quadros(10)
	var tem_fosfato := false
	for item in sim._coletaveis.itens:
		tem_fosfato = tem_fosfato or item.tipo == Coletaveis.FOSFATO
	_checar((not is_instance_valid(m) or m.morta) and tem_fosfato, "o H₃PO₄ neutralizado deixa fosfato para recolher")


## A rota inteira, sem jogar: o placar abre os setores, a carga principal
## entra, cai, e a amostra fecha os 1000 e vira o P na volta ao foguete.
func _testar_rota() -> void:
	print("\n--- A ROTA: SETORES, CARGA PRINCIPAL E O FÓSFORO ---")
	SimuladorEstado.apagar_checkpoint()
	SimuladorEstado.ja_completou = false
	SimuladorEstado.fosforo_pendente = false
	SimuladorEstado.cena_de_retorno = ""
	Progresso._amostras.erase("P")
	Progresso._celulas.erase("P")
	var sim := await _abrir()
	var nave: Node2D = sim._nave
	nave.invulneravel = 9999.0
	_checar(SimuladorEstado.checkpoint.get("setor", -1) == 0, "o setor 1 vira o primeiro checkpoint")
	await _segundos(Diretor.ATRASO_DO_SETOR + 2.0)
	_checar(sim._moleculas_vivas().size() > 0, "as moléculas do setor 1 entram")

	sim.pontos = Diretor.marca_do_setor(0)
	_checar(await _ate(func() -> bool: return sim.setor_atual() == 1, 15.0),
		"com %d pontos, o setor 2 começa" % Diretor.marca_do_setor(0))
	_checar(SimuladorEstado.checkpoint.get("setor", -1) == 1
		and SimuladorEstado.checkpoint.get("pontos", -1) >= Diretor.marca_do_setor(0),
		"e vira o checkpoint, com os pontos de agora")
	sim.pontos = Diretor.marca_do_setor(3)
	_checar(await _ate(func() -> bool: return sim.chefe() != null, 40.0),
		"com %d pontos, a carga principal entra" % Diretor.marca_do_setor(3))
	_checar(SimuladorEstado.checkpoint.get("setor", -1) == Diretor.SETOR_DO_CHEFE,
		"o chefe também é checkpoint")
	var falta: int = SimuladorEstado.PONTUACAO_ALVO - sim.pontos
	var soma := 0
	for p: int in sim._pontos_do_chefe:
		soma += p
	_checar(soma == falta, "os três H pagam exatamente o que falta para 1000 (%d)" % soma)
	_checar(await _ate(func() -> bool: return sim.chefe() != null and sim.chefe().entrou, 8.0),
		"a carga principal termina de entrar")

	# Moléculas soltas e respingos não dão ponto durante o chefe.
	var pontos_antes: int = sim.pontos
	sim._respingo_neutralizado(Vector2(900, 400), Vector2.ZERO)
	sim._pegou(Coletaveis.FOSFATO, Vector2(900, 400))
	_checar(sim.pontos == pontos_antes, "durante a carga principal, só ela paga pontos")

	# O bicarbonato até cair (a nave não se mexe e não leva dano).
	var bombas := 0
	while sim.chefe() != null and not sim.chefe().derrotado and bombas < 40:
		nave.bombas = 1
		sim._usar_bicarbonato()
		bombas += 1
		await _quadros(5)
	_checar(sim.chefe() == null or sim.chefe().derrotado, "a carga principal cai (%d bicarbonatos)" % bombas)
	_checar(sim.pontos == SimuladorEstado.PONTUACAO_ALVO, "e o placar fecha em 1000 junto (%d)" % sim.pontos)
	_checar(await _ate(func() -> bool: return sim._coletaveis.tem_amostra(), 6.0),
		"das explosões sobra a amostra de fosfato")
	_checar(await _ate(func() -> bool: return SimuladorEstado.ja_completou, 6.0),
		"a amostra vai sozinha até a nave e a simulação acaba")
	_checar(SimuladorEstado.fosforo_pendente and SimuladorEstado.checkpoint.is_empty(),
		"o fósforo fica esperando a volta, e o checkpoint é apagado")

	# A volta: fala do Dr. Chico, o foguete, e o P na mochila.
	_checar(await _ate(func() -> bool: return Dialogic.current_timeline != null, 12.0), "o Dr. Chico fala")
	_checar(await _ate(func() -> bool:
			return get_tree().current_scene != null \
				and get_tree().current_scene.scene_file_path == PlantaDoMapa.SIMULADOR, 40.0),
		"e a cena volta para o foguete pousado")
	_sim = null
	_checar(await _ate(func() -> bool: return Progresso.carrega_celula("P"), 8.0),
		"na volta, a amostra de fósforo entra na mochila")
	_checar(not SimuladorEstado.fosforo_pendente, "e não fica pendente")
	Progresso._amostras.erase("P")
	await _segundos(1.0)
	_fechar_ficha_de_coleta()


## Perder o casco: o Dr. Chico comenta e a cena recomeça do checkpoint.
func _testar_derrota_e_checkpoint() -> void:
	print("\n--- PERDER O CASCO E VOLTAR NO CHECKPOINT ---")
	SimuladorEstado.salvar_checkpoint(2, 400, 3, 1)
	var sim := await _abrir()
	_checar(sim.pontos == 400 and sim._nave.nivel == 3 and sim._nave.bombas == 1 and sim.setor_atual() == 2,
		"do checkpoint: setor 3, 400 pontos, a concentração e os bicarbonatos de lá")
	sim._diretor.parar()
	sim.pontos = 520
	var nave: Node2D = sim._nave
	nave.invulneravel = 0.0
	nave.vida = 5
	sim._projeteis.cuspir(nave.ponto_do_hitbox() + Vector2(200, 0), Vector2(-500, 0), Arte.Natureza.ACIDO)
	_checar(await _ate(func() -> bool: return nave.morta, 3.0), "o casco acaba")
	_checar(await _ate(func() -> bool: return Dialogic.current_timeline != null, 8.0), "o Dr. Chico comenta")
	# Pelo id: a cena antiga é apagada no meio da espera.
	var antiga := sim.get_instance_id()
	_checar(await _ate(func() -> bool:
			return get_tree().current_scene != null and get_tree().current_scene.get_instance_id() != antiga \
				and get_tree().current_scene.scene_file_path == CENA, 30.0),
		"e a simulação recomeça")
	_sim = get_tree().current_scene as Node2D
	await _ate(func() -> bool: return is_instance_valid(_sim) and _sim._nave.ativa, 8.0)
	_checar(is_instance_valid(_sim) and _sim.pontos == 400 and _sim.setor_atual() == 2,
		"do começo do setor 3, com os pontos de quando ele começou")
	await _fechar()
	SimuladorEstado.apagar_checkpoint()


# ─────────────────────────────────────────────
#  O PILOTO AUTOMÁTICO (régua do ritmo)
# ─────────────────────────────────────────────

func _testar_piloto_automatico() -> void:
	print("\n--- O PILOTO AUTOMÁTICO%s ---" % (" (HUMANO)" if _humano else ""))
	seed(20261126)
	SimuladorEstado.apagar_checkpoint()
	SimuladorEstado.ja_completou = false
	Progresso._amostras.erase("P")
	Progresso._celulas.erase("P")
	var sim := await _abrir()
	var nave: Node2D = sim._nave
	var golpes := [0]
	nave.vida_mudou.connect(func(vida: int, maxima: int) -> void:
		if vida < maxima:
			golpes[0] += 1
			nave.vida = maxima)
	var t := 0.0
	var marcas: Array[String] = []
	var setor: int = sim.setor_atual()
	var inicio_setor := 0.0
	var maior_onda := 0
	var maior_volta := 0
	var golpes_antes := 0
	# Os respingos do trecho: quantos foram cuspidos e quantos passaram a
	# menos de RAIO_DE_SUSTO px da cabine (os que uma pessoa teria de desviar).
	var cuspidos := {}
	var sustos := {}
	# As fotos (com --capturas): um momento de cada setor, e a carga principal
	# alguns segundos depois de cada H que ela perde.
	var fotos := {
		15.0: "1_setor1", 50.0: "2_setor2", 80.0: "3_setor3", 105.0: "4_setor4",
	}
	var chefe_t := -1.0
	var desde_o_h := {}
	var fotos_do_chefe := {}
	while t < 900.0 and not SimuladorEstado.ja_completou and is_instance_valid(sim):
		var dt := 1.0 / 60.0
		_pilotar(sim, dt)
		await get_tree().process_frame
		t += dt
		var cabine: Vector2 = nave.ponto_do_hitbox()
		for r in sim._projeteis.respingos:
			if r.vivo:
				cuspidos[r] = true
				if r.pos.distance_to(cabine) < RAIO_DE_SUSTO:
					sustos[r] = true
		if setor < Diretor.SETOR_DO_CHEFE and sim._diretor.setor == setor:
			maior_onda = maxi(maior_onda, sim._diretor.onda)
			maior_volta = maxi(maior_volta, sim._diretor.volta)
		if sim.setor_atual() != setor:
			var total_de_ondas: int = (Diretor.SETORES[setor]["ondas"] as Array).size()
			marcas.append("setor %d em %.0f s (%d pontos), ondas vistas %d de %d%s, %s" % [
				setor + 1, t - inicio_setor, sim.pontos, total_de_ondas if maior_volta > 0 else maior_onda + 1,
				total_de_ondas, " e mais %d volta(s)" % maior_volta if maior_volta > 0 else "",
				_resumo_dos_respingos(cuspidos.size(), sustos.size(), golpes[0] - golpes_antes)])
			setor = sim.setor_atual()
			inicio_setor = t
			maior_onda = 0
			maior_volta = 0
			golpes_antes = golpes[0]
			cuspidos.clear()
			sustos.clear()
		var ch: Node2D = sim.chefe()
		if chefe_t < 0.0 and ch != null:
			chefe_t = t
		if ch != null and ch.entrou:
			var h: int = ch.quantos_h()
			if not desde_o_h.has(h):
				desde_o_h[h] = t
			if not fotos_do_chefe.has(h) and t - desde_o_h[h] > (0.8 if h == 0 else 6.0):
				fotos_do_chefe[h] = true
				await _capturar("5_chefe_%s" % ["4_fosfato", "3_hpo4", "2_h2po4", "1_h3po4"][h])
		for momento: float in fotos.keys():
			if t >= momento and t - dt < momento:
				await _capturar(fotos[momento])
	Input.action_release(&"shoot")
	Input.action_release(&"shoot_special")
	marcas.append("carga principal em %.0f s, %s" % [t - chefe_t if chefe_t > 0.0 else -1.0,
		_resumo_dos_respingos(cuspidos.size(), sustos.size(), golpes[0] - golpes_antes)])
	for marca in marcas:
		print("  ", marca)
	print("  total %.0f s (%.1f min), %d respingos na cabine, concentração %s, pontos %d"
		% [t, t / 60.0, golpes[0], nave.rotulo_do_nivel(), sim.pontos])
	_checar(SimuladorEstado.ja_completou, "o piloto automático chega aos 1000 e vence a carga principal")
	if not _humano:
		_checar(t > 150.0, "a rota inteira passa de dois minutos e meio mesmo jogando perfeito (%.0f s)" % t)


## Distância da cabine que conta como "passou raspando" no resumo do piloto.
const RAIO_DE_SUSTO := 45.0


func _resumo_dos_respingos(cuspidos: int, sustos: int, golpes: int) -> String:
	return "%d respingos cuspidos, %d raspando a cabine, %d acertaram" % [cuspidos, sustos, golpes]


## Mira na molécula da frente com o canhão certo (ou no H mais ferido da carga
## principal) e solta bicarbonato quando a tela aperta.
func _pilotar(sim: Node2D, dt: float) -> void:
	var nave: Node2D = sim._nave
	if not nave.ativa or nave.morta:
		Input.action_release(&"shoot")
		Input.action_release(&"shoot_special")
		return
	var alvo_y := 470.0
	var natureza := -1
	var melhor := INF
	var alvo: Object = null
	var chefe: Node2D = sim.chefe()
	if chefe != null and chefe.entrou and not chefe.derrotado:
		var menor := INF
		for parte: Dictionary in chefe.partes():
			if parte["tipo"] == "H" and chefe.vida_h[parte["i"]] < menor:
				menor = chefe.vida_h[parte["i"]]
				alvo_y = (parte["pos"] as Vector2).y
				natureza = Arte.Natureza.BASE
				alvo = chefe
	else:
		for m in sim._moleculas_vivas():
			if not m.entrou:
				continue
			var dx: float = m.position.x - nave.position.x
			if dx < 160.0 or dx >= melhor:
				continue
			melhor = dx
			alvo_y = m.position.y
			natureza = Arte.contraria(m.natureza)
			alvo = m
	var velocidade: float = Nave.VELOCIDADE
	if _humano:
		# Demora a reagir a cada alvo novo, às vezes pega o canhão errado, e
		# não alinha certinho.
		if alvo != _alvo_do_piloto:
			_alvo_do_piloto = alvo
			_reacao = randf_range(0.25, 0.55)
			_desvio_y = randf_range(-28.0, 28.0)
			_canhao_errado = 0.45 if randf() < 0.2 else 0.0
		_reacao -= dt
		_canhao_errado -= dt
		velocidade *= 0.7
		alvo_y += _desvio_y
		if _reacao > 0.0:
			natureza = -1
		elif _canhao_errado > 0.0 and natureza != -1:
			natureza = Arte.contraria(natureza)
	if natureza != -1 or not _humano:
		var desejado := clampf(alvo_y - Nave.NARIZ.y, Nave.LIMITES.position.y, Nave.LIMITES.end.y)
		nave.position.y = move_toward(nave.position.y, desejado, velocidade * dt)
	if natureza == Arte.Natureza.BASE:
		Input.action_press(&"shoot")
		Input.action_release(&"shoot_special")
	elif natureza == Arte.Natureza.ACIDO:
		Input.action_press(&"shoot_special")
		Input.action_release(&"shoot")
	else:
		Input.action_release(&"shoot")
		Input.action_release(&"shoot_special")
	# Bicarbonato quando há muito respingo perto.
	var perto := 0
	for r in sim._projeteis.respingos:
		if r.vivo and r.pos.distance_to(nave.ponto_do_hitbox()) < 220.0:
			perto += 1
	if perto >= 6 and nave.bombas > 0:
		sim._usar_bicarbonato()


# ─────────────────────────────────────────────
#  AUXILIARES
# ─────────────────────────────────────────────

func _quadros(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _segundos(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ate(condicao: Callable, limite: float) -> bool:
	var t := 0.0
	while t < limite:
		if condicao.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return condicao.call()


## A ficha de coleta do P fica na tela esperando o E: fecha para não sobrar.
func _fechar_ficha_de_coleta() -> void:
	if Inventario.tela_hud_referencia != null and Inventario.tela_hud_referencia.has_method("fechar_popup"):
		Inventario.tela_hud_referencia.fechar_popup()


func _capturar(nome: String) -> void:
	if _pasta_capturas.is_empty():
		return
	await RenderingServer.frame_post_draw
	var caminho := _pasta_capturas.path_join(nome + ".png")
	get_viewport().get_texture().get_image().save_png(caminho)
	print("  foto: ", caminho)
