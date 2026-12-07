# teste_cadeias.gd — confere o catálogo do producao.cfg (tudo o que as
# receitas usam existe), a linha do vinho (vinhedo + tanoaria + adega), onde
# os edifícios cabem (margem de rio, costa, jazida do Láurio), os bens do
# povo (todo bem pedido tem quem faça; necessários aceleram o crescimento e
# desejados contam na felicidade) e a evolução de nível (custo, obra,
# produção maior e lote mais rápido).
# Uso:  Godot --headless --path . -s res://testes/teste_cadeias.gd
extends SceneTree

const ATIVO := 1   # Edificio.Estado.ATIVO

var _falhas := 0
var _tempo: Node
var _territorio: Node
var _catalogo: GDScript
var _lugares: GDScript


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_catalogo = load("res://scripts/producao/catalogo.gd")
	_lugares = load("res://scripts/producao/lugares.gd")
	_tempo = root.get_node("Tempo")
	_territorio = root.get_node("Territorio")
	var dados := root.get_node("DadosMapa")
	var c: Vector2i = dados.celula_de(-3.9, 40.0)
	while _territorio.motivo_bloqueio(c) != "":
		c += Vector2i(1, 0)
	current_scene.escolher_local("Teste", "Aurora", Color.RED)
	current_scene.fundar(c)
	_tempo.definir_velocidade(0)
	_tempo.reiniciar()
	_tempo.definir_velocidade(0)
	var capital = root.get_node("Cidades").lista[0]
	capital.crescimento_rapido = true
	_testar_catalogo()
	_testar_vinho(capital)
	_testar_lugares(capital)
	_testar_evolucao(capital)
	_testar_satisfacao(capital)
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_catalogo() -> void:
	var grupos: Array = _catalogo.geral("grupos")
	var usados := {}
	for t: Dictionary in _catalogo.edificios():
		_conferir(not t.receitas.is_empty() or t.has("efeitos"), "%s não tem receita nem efeitos" % t.id)
		_conferir(grupos.has(t.grupo), "%s: grupo %s fora da lista" % [t.id, t.grupo])
		usados.merge(t.custo)
		if t.has("jazida"):
			_conferir(_catalogo.geral("minerios").has(t.jazida), "%s: minério sem nome" % t.id)
		for r: Dictionary in _catalogo.receitas_de(t):
			usados.merge(r.entradas)
			usados.merge(r.saidas)
			_conferir(r.entradas.is_empty() or float(r.dias) > 0.0, "receita %s sem dias" % r.id)
		usados.merge(t.get("manutencao", {}))
	var feitos := {}   # itens que alguma receita faz
	for t: Dictionary in _catalogo.edificios():
		for r: Dictionary in _catalogo.receitas_de(t):
			feitos.merge(r.saidas)
	for tabela: Dictionary in [_catalogo.necessidades(), _catalogo.desejos()]:
		for nivel: int in tabela:
			usados.merge(tabela[nivel])
			for item: String in tabela[nivel]:
				_conferir(feitos.has(item), "o povo pede %s, mas ninguém faz" % item)
	usados.merge(Dictionary(Array(_catalogo.geral("ordem_de_comer")).reduce(func(d: Dictionary, i: String) -> Dictionary: d[i] = 1; return d, {})))
	for item: String in usados:
		_conferir(not _catalogo.item(item).is_empty(), "item %s usado mas não existe" % item)
	for j: Dictionary in _catalogo.jazidas():
		_conferir(load("res://scripts/producao/jazidas.gd").produto(j.minerio) != "", "jazida %s sem mina" % j.id)
	print("Catálogo: %d itens, %d edifícios conferidos" % [_catalogo.itens().size(), _catalogo.edificios().size()])


func _testar_vinho(capital) -> void:
	capital.edificios.clear()
	capital.estoque.guardar("tabuas", 10.0)
	capital.estoque.guardar("ferro", 5.0)
	var adega = null
	for id: String in ["vinhedo", "tanoaria", "adega"]:
		var e = load("res://scripts/producao/edificio.gd").new()
		e.tipo = _catalogo.tipo(id)
		e.receita = _catalogo.receitas_de(e.tipo)[0]
		e.estado = ATIVO
		capital.edificios.append(e)
		adega = e
	var vinho: Array[int] = []
	var parada := ""
	for dia in 4:
		_passar_um_dia()
		vinho.append(int(capital.estoque.quantidade("vinho")))
		if dia == 0:
			parada = adega.parada
	print("Vinho no fim dos dias 1 a 4: %s; adega no dia 1: %s" % [vinho, parada])
	_conferir(parada.begins_with("Adega aguardando barril. Disponível 0 de 1"), "a adega parada não disse que falta barril")
	_conferir(vinho == [0, 0, 0, 1], "o primeiro vinho não saiu no dia 4")
	capital.edificios.clear()


func _testar_lugares(capital) -> void:
	var terras = _territorio.terras
	var reino: int = capital.reino.id
	var margem := Biomas.QUANTIDADE
	var costa := Biomas.QUANTIDADE + 1
	terras.somar(reino, 1, margem, -terras.de(reino, 1)[margem])
	terras.somar(reino, 1, costa, -terras.de(reino, 1)[costa])
	var barreiro: Dictionary = _catalogo.tipo("barreiro")
	print("Barreiro sem rio: ", _lugares.motivo(capital, barreiro))
	_conferir(_lugares.melhor(capital, barreiro).is_empty(), "o barreiro coube sem margem de rio")
	terras.somar(reino, 1, margem, 20)
	_conferir(_lugares.melhor(capital, barreiro).get("vaga", "") == "rio", "o barreiro não coube com margem de rio")
	_conferir(_lugares.melhor(capital, _catalogo.tipo("salina")).is_empty(), "a salina coube longe da costa")
	terras.somar(reino, 1, costa, 20)
	_conferir(_lugares.melhor(capital, _catalogo.tipo("posto_pesca")).get("vaga", "") == "costa", "a pesca não preferiu a costa")
	var mina: Dictionary = _catalogo.tipo("mina_prata")
	var k: int = load("res://scripts/producao/riqueza.gd").minerios().find("prata")
	var tem: Vector2 = terras.minerio(reino, 1, k)
	terras.somar_minerio(reino, 1, k, -int(tem.x), -tem.y)   # nada de prata nas terras
	print("Mina de prata sem prata: ", _lugares.motivo(capital, mina))
	_conferir(_lugares.melhor(capital, mina).is_empty(), "a mina de prata coube sem prata nas terras")
	var por_mina := int(root.get_node("Config").numero("riqueza", "celulas_por_mina"))
	terras.somar_minerio(reino, 1, k, por_mina, por_mina * 0.9)   # terra de prata rica
	var lugar: Dictionary = _lugares.melhor(capital, mina)
	print("Com %d células de prata rica: %s" % [por_mina, lugar])
	_conferir(lugar.get("vaga", "") == "prata" and lugar.get("fator", 0.0) > 1.5, "a mina de prata não coube ou não rendeu mais em terra rica")


func _testar_evolucao(capital) -> void:
	var evolucao: GDScript = load("res://scripts/producao/evolucao.gd")
	var e = load("res://scripts/producao/edificio.gd").new()
	e.tipo = _catalogo.tipo("serraria")
	e.receita = _catalogo.receitas_de(e.tipo)[0]
	e.estado = ATIVO
	capital.edificios.append(e)
	capital.estoque.guardar("madeira", 1000.0)
	var custo: Dictionary = evolucao.custo(e.tipo, 2)
	print("Evoluir a serraria (obra 20 madeira + 10 pedra) para II: ", custo, " · para III: ", evolucao.custo(e.tipo, 3))
	_conferir(custo == { "tabuas": 23.0, "tijolos": 23.0 }, "custo do nível II errado")
	capital.estoque.guardar("tijolos", 23.0)
	capital.estoque.guardar("tabuas", 23.0)
	_conferir(evolucao.evoluir(capital, e), "não começou a evoluir")
	_conferir(e.empregos() == 18, "a evolução não reservou mais pessoas (12 -> 18)")
	var niveis: Array[int] = []
	for dia in 3:
		_passar_um_dia()
		niveis.append(e.nivel)
	print("Nível no fim dos dias 1 a 3 (obra de 3 dias): ", niveis)
	_conferir(niveis == [1, 1, 2], "a evolução não terminou no dia 3")
	var antes: float = capital.estoque.quantidade("tabuas")
	for dia in 5:
		_passar_um_dia()
	var feitas := roundi(capital.estoque.quantidade("tabuas") - antes)
	print("Serraria II em 5 dias: %d tábuas (lote de 3 em 0,8 dia)" % feitas)
	_conferir(feitas == 18, "a serraria II não fez 18 tábuas em 5 dias")
	capital.edificios.clear()


func _testar_satisfacao(capital) -> void:
	var populacao: GDScript = load("res://scripts/cidades/populacao.gd")
	var estatisticas: GDScript = load("res://scripts/cidades/estatisticas.gd")
	capital.crescimento_rapido = false
	capital.populacao = 1000.0
	capital.estoque.guardar("pao", 10000.0)
	capital.estoque.tirar("vinho", capital.estoque.quantidade("vinho"))   # o da linha do vinho
	_crescer(capital, populacao)
	var sem_bens: float = estatisticas.felicidade(capital).total
	var fator_sem: float = estatisticas.fator_necessarios(capital)
	var necessidades: GDScript = load("res://scripts/cidades/necessidades.gd")
	var todos: Dictionary = necessidades.pedido(capital).merged(necessidades.desejos(capital))
	for item: String in todos:
		capital.estoque.guardar(item, 1000.0)
	_crescer(capital, populacao)
	var com_bens: float = estatisticas.felicidade(capital).total
	var fator_com: float = estatisticas.fator_necessarios(capital)
	print("Felicidade sem bens %.2f, com todos %.2f; crescimento pelos necessários ×%.2f → ×%.2f" % [sem_bens, com_bens, fator_sem, fator_com])
	_conferir(capital.satisfacao > 0.99 and capital.desejos_atendidos > 0.99, "os bens atendidos não chegaram a 100%")
	_conferir(absf(com_bens - sem_bens - 0.25) < 0.01, "100% dos desejados não deu +25 de felicidade")
	_conferir(fator_com > fator_sem * 2.5, "os necessários quase não mudam o crescimento")


func _crescer(capital, populacao: GDScript) -> float:
	capital.populacao = 1000.0
	populacao.passar_dia(capital)
	return capital.populacao / 1000.0 - 1.0


func _passar_um_dia() -> void:
	for k in 25:
		_tempo.avancar(0.4)


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
