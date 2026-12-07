# teste_territorio.gd — funda reinos em vários lugares e confere as regras:
# área inicial, cliques, água sem dono, rio largo como barreira e rio fino
# atravessável, crescimento "gordinho", alcance das
# cidades e as terras de uma cidade nova.
# Uso:  Godot --headless --path . -s res://testes/teste_territorio.gd
extends SceneTree

const LUGARES := { "Roma (rio Tibre)": [12.5, 41.9], "Alicante (costa)": [-0.6, 38.5], "Interior da Ibéria": [-3.9, 40.0],
	"Margem do Nilo": [31.28, 29.6], "Malta (ilha)": [14.42, 35.88] }

var _falhas := 0


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	for nome: String in LUGARES:
		await _testar_lugar(nome, root.get_node("DadosMapa"), root.get_node("Territorio"))
	print("Rio fino:")
	await _testar_rio_fino(root.get_node("DadosMapa"), root.get_node("Territorio"))
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_lugar(nome: String, dados: Node, territorio: Node) -> void:
	var c: Vector2i = dados.celula_de(LUGARES[nome][0], LUGARES[nome][1])
	while territorio.motivo_bloqueio(c) != "":
		c += Vector2i(1, 0)
	var partida := current_scene
	partida.escolher_local("Teste", "Cap", Color.RED)
	var t := Time.get_ticks_usec()
	partida.fundar(c)
	var tempo := (Time.get_ticks_usec() - t) / 1000.0
	var inicial: int = partida.jogador.celulas
	var peca := _tamanho_da_peca(c, territorio)
	var t2 := Time.get_ticks_usec()
	territorio.zonas.do_reino(partida.jogador.id)[1].esperar()
	print("   alcance da capital calculado em %.0f ms" % ((Time.get_ticks_usec() - t2) / 1000.0))
	print("%s: %d células em %.1f ms, peça única de %d" % [nome, inicial, tempo, peca])
	_conferir(peca == inicial, "a área inicial ficou em pedaços")
	_conferir(inicial >= 330, "a área inicial ficou pequena")
	for d: Vector2i in [Vector2i(13, 0), Vector2i(-13, 2), Vector2i(0, -13), Vector2i(2, 13)]:
		territorio.expandir(partida.jogador, c + d)
		for k in 30:
			territorio._process(0.05)
	print("   depois de 4 cliques: %d células" % partida.jogador.celulas)
	_conferir(_agua_com_dono(c, dados, territorio) == 0, "há água com dono")
	_testar_travessia(c, dados, territorio)
	_testar_compacto(c, territorio)
	_testar_alcance(c, territorio)
	_testar_bolsao(c, territorio)
	_testar_divisa(c, territorio)
	partida.reiniciar()
	await process_frame
	await process_frame
	_conferir(territorio.reinos.is_empty() and territorio.donos.em(c) == 0, "reiniciar não limpou o mapa")


# Clica na outra margem de um rio largo vizinho: a conquista tem de ser
# recusada (rio largo só de barco).
func _testar_travessia(c: Vector2i, dados: Node, territorio: Node) -> void:
	for lado: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var p := c
		while territorio.donos.em(p) != 0 or territorio.donos.rio_dentro(p):
			p += lado
		if not (dados.amostra(p)[2] & 2):
			continue   # a fronteira deste lado não é um rio
		var largura := 0
		while dados.amostra(p)[2] & 2:
			p += lado
			largura += 1
		p += lado * 2
		if largura < 2 or territorio.motivo_bloqueio(p) != "":
			continue
		var recusa: String = territorio.expandir(current_scene.jogador, p)
		for k in 30:
			territorio._process(0.05)
		print("   rio de %d células segurou a expansão: %s" % [largura, recusa])
		_conferir(recusa != "" and territorio.donos.em(p) == 0, "atravessou um rio largo")
		return


# Funda um reino colado num rio de 1 célula: a área inicial passa para a
# outra margem, o rio fica sem dono e marcado como "rio dentro do reino".
func _testar_rio_fino(dados: Node, territorio: Node) -> void:
	var achado := _achar_rio_fino(dados.celula_de(12.5, 41.9), 300)
	_conferir(achado.x >= 0, "nenhum rio fino achado perto de Roma")
	if achado.x < 0:
		return
	var partida := current_scene
	partida.escolher_local("Teste", "Cap", Color.RED)
	partida.fundar(achado)
	var rio := achado + Vector2i.RIGHT
	var outra := rio
	while dados.amostra(outra)[2] & 2:
		outra += Vector2i.RIGHT
	print("   rio fino em %s: outra margem do reino = %s, rio marcado = %s" % [rio, territorio.donos.em(outra) != 0, territorio.donos.rio_dentro(rio)])
	_conferir(territorio.donos.em(outra) != 0, "não atravessou o rio de 1 célula")
	_conferir(territorio.donos.em(rio) == 0, "o rio fino ganhou dono")
	_conferir(territorio.donos.rio_dentro(rio), "o rio fino no meio do reino não foi marcado")
	partida.reiniciar()
	await process_frame


# Uma célula livre com um rio fino à direita e terra livre depois dele.
func _achar_rio_fino(centro: Vector2i, raio: int) -> Vector2i:
	# Carregado aqui (e não pelo nome) porque o teste compila antes dos autoloads.
	var janela = load("res://scripts/territorio/janela.gd").new(centro, raio, false)
	for y in range(20, janela.lado - 20):
		for x in range(20, janela.lado - 20):
			var i: int = y * janela.lado + x
			if janela.habitavel(i) and janela.travessia(i, Vector2i.RIGHT) >= 0 and _terra_em_volta(janela, i, 12):
				return janela.celula(i)
	return Vector2i(-1, -1)


# Em volta de i quase tudo é terra habitável (para a área inicial caber).
func _terra_em_volta(janela, i: int, raio: int) -> bool:
	var boas := 0
	for dy in range(-raio, raio + 1):
		for dx in range(-raio, raio + 1):
			if janela.habitavel(i + dy * janela.lado + dx):
				boas += 1
	return boas > (2 * raio + 1) * (2 * raio + 1) * 0.85


# Muitos cliques seguidos na mesma direção: o reino tem de crescer gordinho,
# sem tripas. Mede a grossura da parte nova, coluna a coluna (a mais fina).
func _testar_compacto(c: Vector2i, territorio: Node) -> void:
	var reino = current_scene.jogador
	var antes: int = reino.celulas
	var inicio := c
	while territorio.donos.em(inicio) != 0:
		inicio += Vector2i.RIGHT
	var ponta := inicio
	for k in 12:
		ponta = c
		while territorio.donos.em(ponta) != 0:
			ponta += Vector2i.RIGHT
		if territorio.expandir(reino, ponta + Vector2i.RIGHT * 5) != "":
			break
		for f in 60:
			territorio._process(0.05)
	var mais_fina := 999
	var alturas: Array[int] = []
	for x in range(inicio.x, ponta.x - 3):
		var altura := 0
		for y in range(c.y - 40, c.y + 41):
			altura += 1 if territorio.donos.em(Vector2i(x, y)) != 0 else 0
		mais_fina = mini(mais_fina, altura)
		alturas.append(altura)
	print("   12 cliques seguidos: +%d células, avançou %d, larguras da base à ponta %s" % [reino.celulas - antes, ponta.x - inicio.x, alturas])
	_conferir(alturas.is_empty() or alturas[0] >= alturas[-1] + 3, "a base não alargou em leque")
	_conferir(mais_fina >= 8, "o reino cresceu em tripa")   # no Nilo o vale estreito limita


# Um anel do reino com uma brecha e terra livre dentro: clicar na brecha não
# pode fechar o anel deixando terra presa (o reino enche o miolo antes).
func _testar_bolsao(c: Vector2i, territorio: Node) -> void:
	var reino = current_scene.jogador
	var meio := c + Vector2i(0, -45)
	for y in range(-9, 10):
		for x in range(-9, 10):
			if territorio.motivo_bloqueio(meio + Vector2i(x, y)) != "":
				return   # precisa de um quadrado todo de terra livre
	for y in range(-9, 10):
		for x in range(-9, 10):
			var anel := maxi(absi(x), absi(y)) >= 6
			if anel and not (x >= 6 and y == 0):   # brecha à direita
				territorio.tomar(reino, meio + Vector2i(x, y), 1)
	reino.ouro += 100000
	territorio.expandir(reino, meio + Vector2i(7, 0))
	for f in 60:
		territorio._process(0.05)
	var presas := 0
	for y in range(-5, 6):
		for x in range(-5, 6):
			presas += 1 if territorio.donos.em(meio + Vector2i(x, y)) == 0 else 0
	var fechou: bool = territorio.donos.em(meio + Vector2i(6, 0)) != 0 and territorio.donos.em(meio + Vector2i(7, 0)) != 0
	print("   bolsão: anel fechado = %s, miolo ainda livre = %d de 121" % [fechou, presas])
	_conferir(not fechou or presas == 0, "fechou um anel com terra livre dentro")


# Longe demais de qualquer cidade, a conquista é recusada.
func _testar_alcance(c: Vector2i, territorio: Node) -> void:
	var longe := int(root.get_node("Config").numero("alcance", "limite") * 1.5)
	for d: Vector2i in [Vector2i(longe, 0), Vector2i(-longe, 0), Vector2i(0, longe), Vector2i(0, -longe)]:
		if territorio.motivo_bloqueio(c + d) == "":
			var recusa: String = territorio.expandir(current_scene.jogador, c + d)
			print("   a %d células: %s" % [longe, recusa])
			_conferir(recusa == "Longe demais de uma cidade.", "conquistou longe demais de uma cidade")
			return


# Uma segunda cidade pega só ~10 células rumo à capital e tudo do lado de
# fora, até a fronteira. A capital fica com o resto.
func _testar_divisa(c: Vector2i, territorio: Node) -> void:
	var reino = current_scene.jogador
	var nova := c + Vector2i(60, 0)
	for x in range(-5, 86):
		var p := c + Vector2i(x, 0)
		if territorio.motivo_bloqueio(p) != "" and territorio.donos.em(p) != reino.id:
			return   # a faixa de teste precisa ser toda de terra livre
		territorio.tomar(reino, p, 1)
	territorio.adicionar_cidade(reino, 2, nova)
	while not territorio._novas.is_empty():
		territorio._process(0.0)
	var de := func(dx: int) -> int: return territorio.donos.cidade_em(nova + Vector2i(dx, 0))
	var da_capital := 0
	for x in range(-5, 86):
		da_capital += 1 if territorio.donos.cidade_em(c + Vector2i(x, 0)) == 1 else 0
	print("   divisa: 5 rumo à capital = %d, 25 rumo à capital = %d, 20 para fora = %d; capital ficou com %d de 91" \
			% [de.call(-5), de.call(-25), de.call(20), da_capital])
	_conferir(de.call(-5) == 2 and de.call(20) == 2, "a cidade nova não ficou com as terras dela")
	_conferir(de.call(-25) == 1 and da_capital >= 50, "a cidade nova tomou terras demais da capital")


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)


# Quantas células do reino estão ligadas à capital (sem contar diagonais;
# rio fino no meio do reino liga as margens).
func _tamanho_da_peca(c: Vector2i, territorio: Node) -> int:
	var visto := { c: true }
	var fila: Array[Vector2i] = [c]
	while not fila.is_empty():
		var p: Vector2i = fila.pop_back()
		for passo: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not visto.has(p + passo) and (territorio.donos.em(p + passo) != 0 or territorio.donos.rio_dentro(p + passo)):
				visto[p + passo] = true
				fila.append(p + passo)
	return visto.keys().filter(func(p: Vector2i) -> bool: return territorio.donos.em(p) != 0).size()


func _agua_com_dono(c: Vector2i, dados: Node, territorio: Node) -> int:
	var total := 0
	for y in range(c.y - 50, c.y + 51):
		for x in range(c.x - 50, c.x + 51):
			var p := Vector2i(x, y)
			if territorio.donos.em(p) != 0:
				_conferir(territorio.donos.cidade_em(p) > 0, "célula do reino sem cidade")
				var marcas: int = dados.amostra(p)[2]
				if not (marcas & 1) or (marcas & 2):
					total += 1
	return total
