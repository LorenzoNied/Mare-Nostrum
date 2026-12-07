# teste_armazem.gd — confere o armazém e a destruição: a cidade guarda até a
# base de cada item; a pedreira para com o depósito cheio e volta com um
# depósito novo; o depósito evolui até o nível V; destruir devolve metade
# do custo (tudo se ainda está em obra) e libera as pessoas.
# Uso:  Godot --headless --path . -s res://testes/teste_armazem.gd
extends SceneTree

const ATIVO := 1   # Edificio.Estado.ATIVO

var _falhas := 0
var _tempo: Node
var _catalogo: GDScript
var _armazem: GDScript


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_catalogo = load("res://scripts/producao/catalogo.gd")
	_armazem = load("res://scripts/producao/armazem.gd")
	_tempo = root.get_node("Tempo")
	var territorio := root.get_node("Territorio")
	var c: Vector2i = root.get_node("DadosMapa").celula_de(-3.9, 40.0)
	while territorio.motivo_bloqueio(c) != "":
		c += Vector2i(1, 0)
	current_scene.escolher_local("Teste", "Aurora", Color.RED)
	current_scene.fundar(c)
	_tempo.definir_velocidade(0)
	_tempo.reiniciar()
	_tempo.definir_velocidade(0)
	var capital = root.get_node("Cidades").lista[0]
	capital.populacao = 1000.0
	capital.estoque.guardar("pao", 2000.0)
	_testar_capacidade(capital)
	_testar_destruir(capital)
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_capacidade(capital) -> void:
	var base: float = _armazem.capacidade(capital, "pedra")
	_conferir(base == 300.0 and _catalogo.armazem_do_item("pedra") == "deposito" and _catalogo.armazem_do_item("pao") == "celeiro",
		"base de 300 ou famílias erradas")
	capital.estoque.tirar("pedra", capital.estoque.quantidade("pedra"))
	capital.estoque.guardar("pedra", 295.0)
	var pedreira = _novo(capital, "pedreira")
	pedreira.receita = _catalogo.receitas_de(pedreira.tipo)[0]
	_dias(1)
	print("Pedreira com o depósito quase cheio: %d de %d · %s" % [capital.estoque.quantidade("pedra"), base, pedreira.parada])
	_conferir(capital.estoque.quantidade("pedra") == 300.0, "passou da capacidade")
	_conferir(pedreira.parada.contains("cheio de pedra"), "a pedreira não avisou que o depósito encheu")
	_dias(1)
	_conferir(capital.estoque.quantidade("pedra") == 300.0, "a pedreira continuou com o depósito cheio")
	var deposito = _novo(capital, "deposito")
	_conferir(_armazem.capacidade(capital, "pedra") == 500.0 and _armazem.capacidade(capital, "pao") == 300.0,
		"o depósito não somou 200 só para a pedra")
	_dias(2)
	print("Com um depósito: %d pedras · parada: \"%s\"" % [capital.estoque.quantidade("pedra"), pedreira.parada])
	_conferir(capital.estoque.quantidade("pedra") > 300.0 and pedreira.parada == "", "a pedreira não voltou com espaço novo")
	deposito.nivel = 5
	_conferir(_armazem.capacidade(capital, "pedra") == 2300.0, "o depósito V não guarda 2.000 a mais")
	_conferir(load("res://scripts/producao/evolucao.gd").maximo(deposito.tipo) == 5, "o depósito não vai até o nível V")


func _testar_destruir(capital) -> void:
	var obras: GDScript = load("res://scripts/producao/obras.gd")
	var cidades := root.get_node("Cidades")
	capital.estoque.guardar("madeira", 200.0)
	var t: Dictionary = _catalogo.tipo("serraria")
	var e = cidades.construir(capital, t)
	_conferir(e != null, "não construiu a serraria")
	var madeira: float = capital.estoque.quantidade("madeira")
	var livres: int = capital.moradores_livres()
	_conferir(obras.devolucao(e).get("madeira", 0.0) == float(t.custo.madeira), "em obra não devolve o custo todo")
	e.estado = ATIVO
	var volta: Dictionary = obras.devolucao(e)
	print("Destruir a serraria pronta devolve: ", volta)
	cidades.destruir(capital, e)
	_conferir(not capital.edificios.has(e), "a serraria não sumiu")
	_conferir(capital.estoque.quantidade("madeira") == madeira + floorf(float(t.custo.madeira) * 0.5), "não devolveu metade da madeira")
	_conferir(capital.moradores_livres() == livres + e.equipe_do_nivel(1), "as pessoas não ficaram livres")


func _dias(n: int) -> void:
	for k in n * 25:
		_tempo.avancar(0.4)


# Um edifício pronto e ativo, sem passar pela obra.
func _novo(capital, id: String):
	var e = load("res://scripts/producao/edificio.gd").new()
	e.tipo = _catalogo.tipo(id)
	e.estado = ATIVO
	capital.edificios.append(e)
	return e


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
