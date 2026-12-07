# teste_cidades.gd — confere as regras das cidades: crescimento da população,
# fome, categorias e a fundação de povoados com plaquinha.
# Uso:  Godot --headless --path . -s res://testes/teste_cidades.gd
extends SceneTree

var _falhas := 0


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	var dados := root.get_node("DadosMapa")
	var territorio := root.get_node("Territorio")
	var cidades := root.get_node("Cidades")
	var c: Vector2i = dados.celula_de(-3.9, 40.0)
	while territorio.motivo_bloqueio(c) != "":
		c += Vector2i(1, 0)
	var partida := current_scene
	partida.escolher_local("Teste", "Aurora", Color.RED)
	partida.fundar(c)
	var capital = cidades.lista[0]
	_testar_dia(capital)
	_testar_categorias(capital)
	_testar_fundacao(partida.jogador, capital, c, territorio, cidades)
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_dia(capital) -> void:
	root.get_node("Cidades")._passar_dia(0)
	var comida: float = capital.estoque.pontos_de_comida()
	print("Dia 1: %d habitantes, %d pontos de comida" % [capital.habitantes(), comida])
	# 1% de crescimento (comida para 10 dias) x o fator da felicidade (Estatisticas).
	var esperado := floori(500.0 * (1.0 + 0.01 * _fator(capital)))
	_conferir(capital.habitantes() == esperado and is_equal_approx(comida, 90.0), "o primeiro dia não deu %d habitantes e 90 pontos de comida" % esperado)
	for caso: Array in [[0.5, 0.0], [2.0, 0.002], [5.0, 0.005], [7.0, 0.01], [40.0, 0.01]]:
		_conferir(is_equal_approx(_taxa(caso[0]), caso[1]), "taxa errada para %s dias" % caso[0])
	capital.estoque.tirar_comida(INF)
	capital.populacao = 500.0
	root.get_node("Cidades")._passar_dia(0)
	print("Sem comida: %d habitantes" % capital.habitantes())
	_conferir(capital.habitantes() == 495, "sem comida a população não caiu 1%")
	capital.estoque.guardar("batata", comida)
	capital.populacao = 505.0


func _testar_categorias(capital) -> void:
	var pop: float = capital.populacao
	for caso: Array in [[1, "Vilarejo"], [149, "Vilarejo"], [150, "Vila pequena"], [499, "Vila"], [500, "Vila grande"],
			[2500, "Cidade média"], [49999, "Grande metrópole"], [50000, "Petrópolis"]]:
		capital.populacao = caso[0]
		_conferir(capital.categoria() == caso[1], "%d habitantes deveria ser %s, deu %s" % [caso[0], caso[1], capital.categoria()])
	capital.populacao = pop
	print("Capital: ", capital.titulo())
	_conferir(capital.titulo() == "Capital do reino · Vila grande", "título da capital errado")


func _testar_fundacao(reino, capital, c: Vector2i, territorio, cidades) -> void:
	_conferir(cidades.motivo_local(reino, c + Vector2i(500, 0)) == "fora", "deixou pôr plaquinha fora do reino")
	# Terras do reino longe da capital, para caber os povoados.
	var longe: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(0, 60), Vector2i(0, -60), Vector2i(60, 0), Vector2i(-60, 0)]:
		var p := c + d
		if territorio.motivo_bloqueio(p) == "":
			territorio.tomar(reino, p, 1)
			longe.append(p)
	var perto := c + Vector2i(5, 0)
	print("Perto da capital: ", cidades.motivo_local(reino, perto))
	_conferir(cidades.motivo_local(reino, perto).begins_with("Perto demais"), "deixou plaquinha colada na capital")
	if longe.size() < 2:
		print("   (sem terra para testar povoados aqui)")
		return
	var ouro: float = reino.ouro   # já tem os impostos dos dias anteriores
	var p1 = cidades.planejar(reino, "Vale Verde", longe[0])
	var p2 = cidades.planejar(reino, "Porto Norte", longe[1])
	_conferir(reino.ouro == ouro and capital.estoque.quantidade("madeira") == 300.0, "planejar já gastou recursos")
	capital.estoque.tirar("madeira", 150.0)
	var nova = cidades.fundar_povoado(p1, capital)
	_conferir(nova != null, "não fundou o primeiro povoado")
	if nova == null:
		return
	print("Fundou %s: %d hab.; %s ficou com %d hab., madeira %d, ouro %d" % [
		nova.nome, nova.habitantes(), capital.nome, capital.habitantes(), capital.estoque.quantidade("madeira"), reino.ouro])
	_conferir(nova.habitantes() == 100 and is_equal_approx(nova.estoque.pontos_de_comida(), 20.0) and nova.estoque.quantidade("madeira") == 20.0 \
		and nova.numero == 2, "povoado nasceu errado")
	_conferir(capital.habitantes() == 405 and capital.estoque.quantidade("madeira") == 50.0 and reino.ouro == ouro - 500.0, "a origem pagou errado")
	_conferir(nova.categoria() == "Vilarejo", "povoado novo deveria ser Vilarejo")
	var faltas: Array = cidades.faltas(capital)
	print("Segunda plaquinha: ", ", ".join(faltas))
	_conferir(faltas.has("faltam 50 de madeira"), "não avisou a madeira que falta")
	_conferir(cidades.fundar_povoado(p2, capital) == null, "fundou gastando o mesmo estoque duas vezes")
	p2.estoque.guardar("madeira", 50.0)   # chegou de carroça: paga a falta
	_conferir(cidades.faltas(capital, p2).filter(func(f: String) -> bool: return f.contains("madeira")).is_empty(),
		"a madeira da plaquinha não contou para fundar")


# Crescimento de 1 dia com a comida dando para "dias" dias.
func _taxa(dias: float) -> float:
	var capital = root.get_node("Cidades").lista[0]
	var guardado := [capital.populacao, capital.estoque.pontos_de_comida()]
	capital.populacao = 1000.0
	capital.estoque.tirar_comida(INF)
	capital.estoque.guardar("batata", dias * 20.0)   # 1.000 hab. comem 20 pontos por dia
	root.get_node("Cidades")._passar_dia(0)
	var crescido: float = capital.populacao
	capital.populacao = 1000.0
	var taxa: float = (crescido / 1000.0 - 1.0) / _fator(capital)   # tira o efeito da felicidade e da água
	capital.populacao = guardado[0]
	capital.estoque.tirar_comida(INF)
	capital.estoque.guardar("batata", guardado[1])
	return taxa


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)


# Multiplicador do crescimento pela felicidade e pela água.
func _fator(capital) -> float:
	return load("res://scripts/cidades/estatisticas.gd").fator_crescimento(capital)
