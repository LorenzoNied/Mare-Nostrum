# teste_territorio.gd — funda reinos em vários lugares e confere as regras.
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
	partida.reiniciar()
	await process_frame
	await process_frame
	_conferir(territorio.reinos.is_empty() and territorio.donos.em(c) == 0, "reiniciar não limpou o mapa")


# Clica na outra margem de um rio vizinho: a conquista tem de ser recusada.
func _testar_travessia(c: Vector2i, dados: Node, territorio: Node) -> void:
	for lado: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var p := c
		while territorio.donos.em(p) != 0:
			p += lado
		if not (dados.amostra(p)[2] & 2):
			continue   # a fronteira deste lado não é um rio
		var largura := 0
		while dados.amostra(p)[2] & 2:
			p += lado
			largura += 1
		p += lado * 2
		if territorio.motivo_bloqueio(p) != "":
			continue
		var recusa: String = territorio.expandir(current_scene.jogador, p)
		for k in 30:
			territorio._process(0.05)
		print("   rio de %d células segurou a expansão: %s" % [largura, recusa])
		_conferir(recusa != "" and territorio.donos.em(p) == 0, "atravessou o rio")
		return


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)


# Quantas células do reino estão ligadas à capital (sem contar diagonais).
func _tamanho_da_peca(c: Vector2i, territorio: Node) -> int:
	var visto := { c: true }
	var fila: Array[Vector2i] = [c]
	while not fila.is_empty():
		var p: Vector2i = fila.pop_back()
		for passo: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not visto.has(p + passo) and territorio.donos.em(p + passo) != 0:
				visto[p + passo] = true
				fila.append(p + passo)
	return visto.size()


func _agua_com_dono(c: Vector2i, dados: Node, territorio: Node) -> int:
	var total := 0
	for y in range(c.y - 50, c.y + 51):
		for x in range(c.x - 50, c.x + 51):
			var p := Vector2i(x, y)
			if territorio.donos.em(p) != 0:
				var marcas: int = dados.amostra(p)[2]
				if not (marcas & 1) or (marcas & 2):
					total += 1
	return total
