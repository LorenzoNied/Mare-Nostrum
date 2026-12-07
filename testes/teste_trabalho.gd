# teste_trabalho.gd — confere a divisão dos trabalhadores: com gente para
# todos, cada edifício fica completo; faltando, o povo é dividido em
# proporção, em pessoas inteiras e sem ninguém em dois lugares; metade da
# equipe rende 25% (expoente 2) na produção e na obra.
# Uso:  Godot --headless --path . -s res://testes/teste_trabalho.gd
extends SceneTree

const OBRA := 0
const ATIVO := 1

var _falhas := 0
var _catalogo: GDScript
var _producao: GDScript
var _trabalho: GDScript


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_catalogo = load("res://scripts/producao/catalogo.gd")
	_producao = load("res://scripts/producao/producao.gd")
	_trabalho = load("res://scripts/cidades/trabalho.gd")
	var tempo := root.get_node("Tempo")
	var territorio := root.get_node("Territorio")
	var c: Vector2i = root.get_node("DadosMapa").celula_de(-3.9, 40.0)
	while territorio.motivo_bloqueio(c) != "":
		c += Vector2i(1, 0)
	current_scene.escolher_local("Teste", "Aurora", Color.RED)
	current_scene.fundar(c)
	tempo.definir_velocidade(0)
	var capital = root.get_node("Cidades").lista[0]
	capital.edificios.clear()
	capital.estoque.tirar("pedra", capital.estoque.quantidade("pedra"))
	var a = _novo(capital, "pedreira", ATIVO)
	var b = _novo(capital, "pedreira", ATIVO)
	var obra = _novo(capital, "pedreira", OBRA)
	var vagas: int = capital.empregados()   # 3 x 35 = 105
	_testar_completo(capital, vagas, [a, b, obra])
	_testar_dividido(capital, vagas, [a, b, obra])
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_completo(capital, vagas: int, eds: Array) -> void:
	capital.populacao = vagas + 10.0
	_trabalho.distribuir(capital)
	for e in eds:
		_conferir(e.trabalhadores == e.empregos() and e.ritmo() == 1.0, "com gente sobrando, a equipe não ficou completa")
	_conferir(capital.moradores_livres() == 10, "deviam sobrar 10 livres")


func _testar_dividido(capital, vagas: int, eds: Array) -> void:
	capital.populacao = floorf(vagas / 2.0)   # 52 pessoas para 105 vagas
	_trabalho.distribuir(capital)
	var soma := 0
	for e in eds:
		soma += e.trabalhadores
		_conferir(e.trabalhadores <= e.empregos() and absi(e.trabalhadores - 17) <= 1, "divisão fora da proporção: %d" % e.trabalhadores)
	print("52 pessoas em 3 pedreiras de 35: ", eds.map(func(e) -> int: return e.trabalhadores), " · ritmo %.3f" % eds[0].ritmo())
	_conferir(soma == capital.habitantes(), "contou gente duas vezes ou deixou gente de fora (%d de %d)" % [soma, capital.habitantes()])
	var parte: float = float(eds[0].trabalhadores) / eds[0].empregos()
	_conferir(absf(eds[0].ritmo() - parte * parte) < 0.0001, "o ritmo não é (parte da equipe)²")
	_conferir(capital.moradores_livres() == 0, "com falta de gente não pode haver livres")
	var dia: float = root.get_node("Config").numero("tempo", "segundos_por_dia")
	for e in eds:
		e.fator = 1.0
		e.progresso = {}
	eds[2].obra_segundos = 0.0
	_producao.trabalhar(capital, dia)
	var esperado: float = 10.0 * eds[0].ritmo()
	print("Pedra em um dia com meia equipe: %.2f (completa: 10)" % eds[0].progresso.get("pedra", 0.0))
	_conferir(absf(eds[0].progresso.get("pedra", 0.0) - esperado) < 0.01, "a produção não caiu para o ritmo da equipe")
	_conferir(absf(eds[2].obra_segundos - dia * eds[2].ritmo()) < 0.01, "a obra não ficou mais lenta sem gente")
	var saldo: Dictionary = _producao.saldo_da_cidade(capital)
	_conferir(absf(saldo.get("pedra", 0.0) - 10.0 * (eds[0].ritmo() + eds[1].ritmo())) < 0.01, "o saldo do painel não usa o ritmo de cada edifício")


func _novo(capital, id: String, estado: int):
	var e = load("res://scripts/producao/edificio.gd").new()
	e.tipo = _catalogo.tipo(id)
	e.receita = _catalogo.receitas_de(e.tipo)[0]
	e.estado = estado
	capital.edificios.append(e)
	return e


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
