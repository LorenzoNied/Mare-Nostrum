# sessao_longa.gd — um robô joga sozinho em 4x por muitos dias (conquista
# terra, constrói, evolui, funda povoados, cria e encerra rotas, deixa o
# painel da cidade aberto trocando de aba) e mede cada quadro. Falha se o
# jogo parar de responder (um quadro de mais de LIMITE_MS) depois do início.
# Uso:  Godot --headless --fixed-fps 30 --path . -s res://testes/sessao_longa.gd
#       (sem --headless mede também o desenho; DIAS=300 muda a duração)
extends SceneTree

const LIMITE_MS := 1000.0
const LENTO_MS := 120.0

var _falhas := 0
var _acao := "início"
var _rng := RandomNumberGenerator.new()
var _jogador          # Reino
var _cidades: Node
var _territorio: Node
var _rotas: Node
var _painel: Node


func _initialize() -> void:
	_rng.seed = 7
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	current_scene.get_node("%TelaInicio").hide()
	current_scene.escolher_local("Robô", "Capital", Color("#c0392b"))
	current_scene.get_node("%FaseNascer").set_process(false)
	current_scene.fundar(root.get_node("DadosMapa").celula_de(14.3, 40.9))   # Campânia
	_jogador = current_scene.jogador
	_cidades = root.get_node("Cidades")
	_territorio = root.get_node("Territorio")
	_rotas = root.get_node("Rotas")
	var tempo := root.get_node("Tempo")
	tempo.definir_velocidade(4)
	var dias := int(OS.get_environment("DIAS")) if OS.get_environment("DIAS") != "" else 150
	var ultimo_dia := -1
	var inicio := Time.get_ticks_msec()
	while tempo.dia < dias:
		var t := Time.get_ticks_usec()
		await process_frame
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		if ms > LENTO_MS:
			print("  quadro lento: %.0f ms no dia %d (%s)" % [ms, tempo.dia, _acao])
			_conferir(ms < LIMITE_MS or tempo.dia <= 1, "o jogo travou %.0f ms no dia %d (%s)" % [ms, tempo.dia, _acao])
		if tempo.dia != ultimo_dia:
			ultimo_dia = tempo.dia
			_jogar_um_dia(tempo.dia)
			if tempo.dia % 25 == 0:
				print("dia %d · %d cidades · %d comboios · %.0f s" % [tempo.dia, _cidades.do_reino(_jogador).size(), _rotas.comboios().size(), (Time.get_ticks_msec() - inicio) / 1000.0])
	_conferir(_cidades.do_reino(_jogador).size() >= 3, "o robô não conseguiu fundar povoados (o teste não exercitou o bastante)")
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _jogar_um_dia(dia: int) -> void:
	_jogador.ouro = maxf(_jogador.ouro, 200000.0)
	var minhas: Array = _cidades.do_reino(_jogador)
	for c in minhas:
		for item in ["madeira", "pedra", "tabuas", "tijolos", "telhas", "ferramentas", "pao", "batata", "trigo"]:
			c.estoque.guardar(item, 50.0)
		c.populacao = maxf(c.populacao, 400.0)
	var base = minhas[_rng.randi() % minhas.size()]
	_expandir(base)
	_construir(base)
	if dia % 12 == 5 and minhas.size() < 6:
		_fundar(base, minhas.size())
	if minhas.size() >= 2 and dia % 7 == 3:
		_criar_rota(minhas)
	if not _rotas.comboios().is_empty() and _rng.randf() < 0.1:
		_acao = "encerrar comboio"
		_rotas.encerrar(_rotas.comboios()[_rng.randi() % _rotas.comboios().size()])
	_acao = "painel"
	if _painel == null or not is_instance_valid(_painel) or _rng.randf() < 0.1:
		_painel = current_scene.get_node("%PaineisCidade").mostrar(minhas[_rng.randi() % minhas.size()])
	_painel.abrir_aba(_rng.randi() % 4)
	_acao = "rodando o dia %d" % dia


# Clica logo depois da fronteira, numa direção qualquer.
func _expandir(base) -> void:
	for tentativa in 8:
		var direcao := Vector2.from_angle(_rng.randf() * TAU)
		var alvo: Vector2i = base.celula
		for passo in 400:
			alvo = base.celula + Vector2i(direcao * passo)
			if _territorio.reino_em(alvo) != _jogador:
				break
		alvo += Vector2i(direcao * 3)
		_acao = "expandir %s" % alvo
		if _territorio.expandir(_jogador, alvo) == "":
			return


func _construir(base) -> void:
	var tipos: Array = _carregar("catalogo").edificios().filter(func(x: Dictionary) -> bool: return _carregar("obras").faltas(base, x).is_empty())
	if not tipos.is_empty():
		var tipo: Dictionary = tipos[_rng.randi() % tipos.size()]
		_acao = "construir %s em %s" % [tipo.id, base.nome]
		_cidades.construir(base, tipo)
	if not base.edificios.is_empty() and _rng.randf() < 0.4:
		var e = base.edificios[_rng.randi() % base.edificios.size()]
		_acao = "evoluir ou desligar %s" % e.tipo.id
		if _rng.randf() < 0.5:
			_cidades.evoluir(base, e)
		else:
			_cidades.alternar(base, e)


func _fundar(base, quantas: int) -> void:
	for tentativa in 20:
		var lugar: Vector2i = base.celula + Vector2i(_rng.randi_range(-120, 120), _rng.randi_range(-120, 120))
		if _territorio.reino_em(lugar) == _jogador and _cidades.motivo_local(_jogador, lugar) == "":
			_acao = "fundar povoado em %s" % lugar
			var p = _cidades.planejar(_jogador, "Vila %d" % quantas, lugar)
			if p and _cidades.faltas(base, p).is_empty():
				_cidades.fundar_povoado(p, base)
			return


func _criar_rota(minhas: Array) -> void:
	var a = minhas[_rng.randi() % minhas.size()]
	var b = minhas[_rng.randi() % minhas.size()]
	if a == b:
		return
	_acao = "rota %s -> %s" % [a.nome, b.nome]
	var nenhuma: Array[Vector2i] = []
	var caminho: Array[Vector2i] = load("res://scripts/rotas/caminhos.gd").achar(a.celula, b.celula, nenhuma, nenhuma, _rotas.estradas)
	if not caminho.is_empty():
		_rotas.criar(a, b, _rng.randi_range(1, 4), {"pedra": 20.0}, 0, caminho)


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)


# Os testes carregam as classes do jogo na hora (os nomes delas dependem
# dos autoloads, que ainda não existem quando este arquivo é lido).
func _carregar(nome: String) -> GDScript:
	return load("res://scripts/producao/%s.gd" % nome)
