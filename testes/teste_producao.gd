# teste_producao.gd — confere a produção das cidades: a cadeia do pão (3
# fazendas, 3 moinhos e 1 padaria), a pedreira na planície e na colina, o
# aviso de oficina parada e a obra bloqueada por falta de moradores.
# Uso:  Godot --headless --path . -s res://testes/teste_producao.gd
extends SceneTree

const ATIVO := 1         # Edificio.Estado.ATIVO
const PLANICIE := 2      # Biomas.PLANICIE

var _falhas := 0
var _tempo: Node
var _cidades: Node
# Carregados aqui (e não pelo nome) porque o teste compila antes dos autoloads.
var _catalogo: GDScript
var _obras: GDScript


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_catalogo = load("res://scripts/producao/catalogo.gd")
	_obras = load("res://scripts/producao/obras.gd")
	_tempo = root.get_node("Tempo")
	_cidades = root.get_node("Cidades")
	var dados := root.get_node("DadosMapa")
	var territorio := root.get_node("Territorio")
	var c: Vector2i = dados.celula_de(-3.9, 40.0)
	while territorio.motivo_bloqueio(c) != "":
		c += Vector2i(1, 0)
	current_scene.escolher_local("Teste", "Aurora", Color.RED)
	current_scene.fundar(c)
	_tempo.definir_velocidade(0)   # só o teste anda o relógio
	_tempo.reiniciar()
	_tempo.definir_velocidade(0)
	var capital = _cidades.lista[0]
	territorio.terras.somar(capital.reino.id, 1, PLANICIE, 2000)   # áreas de sobra para o teste
	capital.estoque.guardar("madeira", 1000.0)
	capital.estoque.guardar("pedra", 1000.0)
	capital.crescimento_rapido = true   # ninguém come o pão do teste
	_testar_pao(capital)
	_testar_pedreira(capital)
	_testar_moradores(capital)
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_pao(capital) -> void:
	for id: String in ["fazenda_trigo", "fazenda_trigo", "fazenda_trigo", "moinho", "moinho", "moinho", "padaria"]:
		var e = _cidades.construir(capital, _catalogo.tipo(id))
		_conferir(e != null, "não construiu %s" % id)
		if e:
			e.estado = ATIVO   # pula a obra
			e.fator = 1.0      # sem bônus: 2 trigo por dia
	var padaria = capital.edificios[6]
	var paes: Array[int] = []
	for dia in 4:
		_passar_um_dia()
		paes.append(int(capital.estoque.quantidade("pao")))
	print("Pães no fim dos dias 1 a 4: %s; padaria: %s" % [paes, padaria.parada])
	_conferir(paes == [0, 0, 1, 2], "o primeiro pão não saiu no dia 3, nem 1 por dia depois")
	for e in capital.edificios.slice(0, 3):
		e.estado = 2   # desliga as fazendas: o moinho fica sem trigo
	_passar_um_dia()
	_passar_um_dia()
	var moinho = capital.edificios[3]
	print("Moinho sem trigo: ", moinho.parada)
	_conferir(moinho.parada.begins_with("Moinho aguardando trigo. Disponível 0 de 2"), "o moinho parado não explicou o motivo")


func _testar_pedreira(capital) -> void:
	var previsao: String = _obras.previsao(capital, _catalogo.tipo("pedreira"), PLANICIE)
	print("Previsão: ", previsao)
	_conferir(previsao.contains("−95%. Produção prevista: 0,5 pedra/dia") and previsao.contains("2 dias (20 s)"), "previsão da pedreira na planície errada")
	var e = _cidades.construir(capital, _catalogo.tipo("pedreira"))
	e.estado = ATIVO
	e.fator = 0.05
	capital.estoque.tirar("pedra", capital.estoque.quantidade("pedra"))   # cabe no depósito ([armazem] base)
	var antes: float = capital.estoque.quantidade("pedra")
	var por_dia: Array[int] = []
	for dia in 2:
		_passar_um_dia()
		por_dia.append(int(capital.estoque.quantidade("pedra") - antes))
	print("Pedreira na planície: pedra acumulada nos dias 1 e 2 = %s" % [por_dia])
	_conferir(por_dia == [0, 1], "a pedreira na planície não deu 1 pedra no 2º dia")
	e.fator = 1.25
	e.progresso = {}
	var entregas: Array[int] = []
	for dia in 4:
		antes = capital.estoque.quantidade("pedra")
		_passar_um_dia()
		entregas.append(int(capital.estoque.quantidade("pedra") - antes))
	print("Pedreira na colina: entregas = %s" % [entregas])
	_conferir(entregas == [12, 13, 12, 13], "a pedreira na colina não alternou 12 e 13")
	_cidades.alternar(capital, e)   # desliga para não somar mais pedra


func _testar_moradores(capital) -> void:
	var pop: float = capital.populacao
	capital.populacao = capital.empregados() + 10.0
	var faltas: Array = _obras.faltas(capital, _catalogo.tipo("fazenda_gado"))
	print("Fazenda de gado com 10 livres: ", "; ".join(faltas))
	_conferir(faltas.has("faltam 30 pessoas livres (precisa 40, livres 10)"), "não mostrou quantos moradores faltam")
	_conferir(_cidades.construir(capital, _catalogo.tipo("fazenda_gado")) == null, "construiu sem moradores")
	capital.populacao = pop


# Um dia inteiro em pedaços, como os quadros do jogo.
func _passar_um_dia() -> void:
	for k in 25:
		_tempo.avancar(0.4)


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
