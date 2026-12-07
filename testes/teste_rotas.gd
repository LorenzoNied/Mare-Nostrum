# teste_rotas.gd — confere o comércio por carroça: o caminho entre duas
# cidades não passa na água; a previsão e o comboio de verdade dão os mesmos
# dias; o comboio leva a carga, volta e repete as entregas pedidas; a
# passagem forma estrada, e a estrada deixa a viagem mais rápida; sem comida
# numa viagem longa, a previsão marca onde o comboio morre (e ele morre);
# a comida da ida já paga a volta (de uma plaquinha sem comida o comboio
# volta vivo); dois comboios entre as mesmas cidades ficam na mesma rota;
# o trecho até uma cidade da costa (ponto com água) leva tempo de verdade;
# encerrar dá meia-volta, a carga volta e o comboio sai da rota.
# Uso:  Godot --headless --path . -s res://testes/teste_rotas.gd
extends SceneTree

var _falhas := 0
var _rotas: Node
var _cidades: Node
var _caminhos: GDScript
var _viagem: GDScript
var _malha: GDScript


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_rotas = root.get_node("Rotas")
	_cidades = root.get_node("Cidades")
	_caminhos = load("res://scripts/rotas/caminhos.gd")
	_viagem = load("res://scripts/rotas/viagem.gd")
	_malha = load("res://scripts/rotas/malha.gd")
	var dados := root.get_node("DadosMapa")
	var territorio := root.get_node("Territorio")
	var roma: Vector2i = dados.celula_de(12.5, 41.9)
	current_scene.escolher_local("Teste", "Roma", Color.RED)
	current_scene.fundar(roma)
	root.get_node("Tempo").definir_velocidade(0)
	var jogador = current_scene.jogador
	var capital = _cidades.lista[0]
	for y in range(-14, 15):
		for x in range(0, 75):
			if territorio.motivo_bloqueio(roma + Vector2i(x, y)) == "":
				territorio.tomar(jogador, roma + Vector2i(x, y), 1)
	var lugar := roma + Vector2i(62, 0)
	while _cidades.motivo_local(jogador, lugar) != "" and lugar.x < roma.x + 74:
		lugar.x += 1
	capital.populacao = 2000.0
	capital.estoque.guardar("madeira", 400.0)
	capital.estoque.guardar("pao", 400.0)
	jogador.ouro = 5000.0
	var vila = _cidades.fundar_povoado(_cidades.planejar(jogador, "Vila", lugar), capital)
	_conferir(vila != null, "não fundou a segunda cidade")
	_testar_comboio(capital, vila)
	_testar_dois_comboios(capital, vila)
	_testar_costa(capital)
	_testar_encerrar(capital, vila)
	_testar_volta_da_plaquinha(capital)
	_testar_fome(capital)
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_comboio(capital, vila) -> void:
	var sem: Array[Vector2i] = []
	var caminho: Array[Vector2i] = _caminhos.achar(capital.celula, vila.celula, sem, sem, _rotas.estradas)
	_conferir(not caminho.is_empty(), "não achou caminho entre as cidades")
	for p in caminho:
		if _malha.custo(p) < 0.0:
			_conferir(false, "o caminho passa pela água em %s" % p)
			break
	var paradas: Dictionary = _viagem.paradas(caminho, capital.reino)
	_conferir(paradas.get(0) == capital and paradas.get(caminho.size() - 1) == vila, "as duas cidades não são paradas do caminho")
	var previsao: Dictionary = _viagem.prever_viagem(caminho, 2, capital.reino, _rotas.estradas)[0]
	print("Caminho de %d pontos (%.1f km) · previsão: %.2f dias, sobra %.2f de comida" % [caminho.size(), caminho.size() * _malha.km_do_passo(), previsao.dias, previsao.comida])
	_conferir(previsao.dias > 0.0 and previsao.morte == -1, "previsão sem dias ou com morte numa viagem curta")
	var madeira_antes: float = capital.estoque.quantidade("madeira")
	var comida_antes: float = capital.estoque.pontos_de_comida()
	var na_vila: float = vila.estoque.quantidade("madeira")
	var c = _rotas.criar(capital, vila, 2, {"madeira": 50.0}, 2, caminho)
	_conferir(capital.estoque.quantidade("madeira") == madeira_antes - 50.0, "a carga não saiu da origem")
	_conferir(capital.estoque.pontos_de_comida() < comida_antes and c.comida > 0.0, "o comboio não pegou provisões na origem")
	var dias := 0.0
	var chegou_em := -1.0
	while c.estado == 1 and dias < 60.0:   # VIAJANDO
		c.avancar(0.05, _rotas.estradas)
		dias += 0.05
		if chegou_em < 0.0 and c.voltando:
			chegou_em = dias
	print("Chegou em %.2f dias (previsto %.2f) · terminou em %.1f dias · estado %d" % [chegou_em, previsao.dias, dias, c.estado])
	_conferir(absf(chegou_em - previsao.dias) < 0.1, "a viagem de verdade não bateu com a previsão")
	_conferir(c.estado == 2 and c.feitas == 2, "o comboio não fez as 2 entregas e terminou")
	_conferir(vila.estoque.quantidade("madeira") == na_vila + 100.0, "a vila não recebeu 100 de madeira")
	var a: Vector2i = caminho[0]
	var b: Vector2i = caminho[1]
	var nivel: int = _rotas.estradas.nivel(a, b)
	print("Estrada depois de 4 passagens de 2 carroças: nível %d" % nivel)
	_conferir(nivel >= 1, "a passagem não formou estrada")
	var depois: Dictionary = _viagem.prever_viagem(caminho, 2, capital.reino, _rotas.estradas)[0]
	_conferir(depois.dias < previsao.dias, "a estrada não deixou a viagem mais rápida")


func _testar_dois_comboios(capital, vila) -> void:
	var rota = _rotas.rota_entre(capital, vila)
	var c = _rotas.criar(capital, vila, 1, {"madeira": 10.0}, 1, rota.ida)
	_conferir(_rotas.rota_entre(capital, vila) == rota and rota.comboios.size() == 2 and c.rota == rota,
		"o segundo comboio não entrou na mesma rota")
	_conferir(_rotas.rotas.filter(func(r) -> bool: return r.origem == capital and r.destino == vila).size() == 1, "criou uma rota repetida")
	var dias := 0.0
	while c.estado == 1 and dias < 60.0:
		c.avancar(0.05, _rotas.estradas)
		dias += 0.05
	_conferir(c.estado == 2 and rota.comboios[0].estado == 2, "o segundo comboio não terminou sozinho")
	_rotas.dispensar(rota.comboios[0])
	_rotas.dispensar(c)
	_conferir(_rotas.rota_entre(capital, vila) == null, "a rota sem comboios não sumiu")


# Um ponto da malha com água (cidade na costa) ao lado de um de terra.
func _testar_costa(capital) -> void:
	var p: Vector2i = _malha.ponto_de(capital.celula)
	while _malha.custo(p + Vector2i(-1, 0)) >= 0.0 and p.x > 0:
		p.x -= 1
	var t: Vector2 = _viagem.trecho(p, p + Vector2i(-1, 0), _rotas.estradas)
	print("Trecho até a costa: %.3f dias, %.4f de comida" % [t.x, t.y])
	_conferir(t.x > 0.0 and is_finite(t.x) and t.y > 0.0, "o trecho até um ponto com água não leva tempo")


func _testar_encerrar(capital, vila) -> void:
	var sem: Array[Vector2i] = []
	var caminho: Array[Vector2i] = _caminhos.achar(capital.celula, vila.celula, sem, sem, _rotas.estradas)
	capital.estoque.guardar("pedra", 50.0)   # pouco: cabe no armazém na volta
	var antes: float = capital.estoque.quantidade("pedra")
	var c = _rotas.criar(capital, vila, 1, {"pedra": 30.0}, 0, caminho)
	c.avancar(0.3, _rotas.estradas)
	var ia: Vector2 = c.posicao()
	_rotas.encerrar(c)
	_conferir(c.voltando and c.posicao().distance_to(ia) < 0.01, "encerrar não deu meia-volta do mesmo lugar")
	var dias := 0.0
	while c.estado == 1 and dias < 30.0:
		_rotas._andar(0.05 * root.get_node("Config").numero("tempo", "segundos_por_dia"))
		dias += 0.05
	_conferir(c.estado == 2 and is_equal_approx(capital.estoque.quantidade("pedra"), antes), "a carga não voltou para casa")
	_conferir(_rotas.rota_entre(capital, vila) == null, "o comboio encerrado não saiu da rota")


# Plaquinha a ~20 km, sem comida lá: a ida leva comida para voltar.
func _testar_volta_da_plaquinha(capital) -> void:
	var alvo: Vector2i = capital.celula + Vector2i(110, 0)
	while _malha.custo(_malha.ponto_de(alvo)) < 0.0:
		alvo += Vector2i(0, 4)
	var plaquinha = _cidades.planejar(capital.reino, "Perto", alvo)
	var sem: Array[Vector2i] = []
	var caminho: Array[Vector2i] = _caminhos.achar(capital.celula, alvo, sem, sem, _rotas.estradas)
	var c = _rotas.criar(capital, plaquinha, 5, {"madeira": 50.0}, 1, caminho)
	var dias := 0.0
	while c.estado == 1 and dias < 90.0:
		c.avancar(0.05, _rotas.estradas)
		dias += 0.05
	print("Ida e volta da plaquinha com 5 carroças: estado %d em %.1f dias" % [c.estado, dias])
	_conferir(c.estado == 2, "o comboio não voltou vivo da plaquinha (estado %d)" % c.estado)
	_conferir(plaquinha.estoque.quantidade("madeira") == 50.0, "a plaquinha não guardou a carga")
	_cidades.remover(plaquinha)


func _testar_fome(capital) -> void:
	var longe: Vector2i = capital.celula + Vector2i(250, 0)   # ~45 km
	while _malha.custo(_malha.ponto_de(longe)) < 0.0:
		longe += Vector2i(0, 4)
	var sem: Array[Vector2i] = []
	var caminho: Array[Vector2i] = _caminhos.achar(capital.celula, longe, sem, sem, _rotas.estradas)
	_conferir(not caminho.is_empty(), "não achou o caminho longo")
	var previsao: Dictionary = _viagem.prever(caminho, 1, 0.0, {}, _rotas.estradas, 0.0)
	print("Viagem longa sem comida: morre no ponto %d de %d" % [previsao.morte, caminho.size()])
	_conferir(previsao.morte > 0, "a previsão não marcou a morte sem comida")
	var plaquinha = _cidades.planejar(capital.reino, "Longe", longe)
	for c in _cidades.do_reino(capital.reino):   # nada de provisões em lugar nenhum
		c.estoque.tirar_comida(c.estoque.pontos_de_comida())
	var c = _rotas.criar(capital, plaquinha, 1, {"madeira": 10.0}, 1, caminho)
	var dias := 0.0
	while c.estado == 1 and dias < 60.0:
		c.avancar(0.05, _rotas.estradas)
		dias += 0.05
	_conferir(c.estado == 3, "o comboio sem comida não morreu (estado %d)" % c.estado)


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
