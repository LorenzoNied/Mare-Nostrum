# teste_cidade_viva.gd — confere as estatísticas da cidade: o teatro sobe a
# felicidade e o crescimento; a água (que não se guarda) acelera o
# crescimento até +50% com todos abastecidos; o desenvolvimento III dá +10% na pedreira; o templo sem
# velas perde o efeito; só pode haver um circo; templo nível II = +50%.
# Uso:  Godot --headless --path . -s res://testes/teste_cidade_viva.gd
extends SceneTree

const ATIVO := 1   # Edificio.Estado.ATIVO

var _falhas := 0
var _tempo: Node
var _catalogo: GDScript
var _estat: GDScript


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_catalogo = load("res://scripts/producao/catalogo.gd")
	_estat = load("res://scripts/cidades/estatisticas.gd")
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
	capital.estoque.guardar("pao", 10000.0)
	_testar_agua(capital)
	_testar_felicidade(capital)
	_testar_manutencao(capital)
	_testar_desenvolvimento(capital, territorio)
	_testar_limite(capital)
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_agua(capital) -> void:
	var antes: float = _estat.fator_crescimento(capital)
	_conferir(_estat.bonus_agua(capital) == 0.0, "sem poço já havia bônus de água")
	_novo(capital, "poco")
	print("1.000 habitantes, poço para %d: bônus de água +%d%%" % [_estat.agua(capital), roundi(_estat.bonus_agua(capital) * 100.0)])
	_conferir(is_equal_approx(_estat.bonus_agua(capital), 0.15), "um poço (300 de 1.000) não deu +15%")
	_novo(capital, "cisterna")
	var depois: float = _estat.fator_crescimento(capital)
	print("Com poço e cisterna: água para %d · crescimento × %.2f -> × %.2f" % [_estat.agua(capital), antes, depois])
	_conferir(is_equal_approx(depois, antes * 1.5), "todos abastecidos não deram +50% no crescimento")


func _testar_felicidade(capital) -> void:
	var antes: float = _estat.felicidade(capital).total
	var fator_antes: float = _estat.fator_crescimento(capital)
	_novo(capital, "teatro")   # 15 de lazer; 1.000 hab. pedem 20 -> 75% de 30 pontos
	var depois: float = _estat.felicidade(capital).total
	print("Felicidade %.3f -> %.3f com o teatro" % [antes, depois])
	_conferir(absf(depois - antes - 0.225) < 0.001, "o teatro não deu +22,5 de felicidade")
	_conferir(_estat.fator_crescimento(capital) > fator_antes, "o teatro não acelerou o crescimento")


func _testar_manutencao(capital) -> void:
	var civicos: GDScript = load("res://scripts/cidades/civicos.gd")
	var templo = _novo(capital, "templo")
	capital.estoque.tirar("velas", capital.estoque.quantidade("velas"))
	civicos.manter(capital)
	print("Templo sem velas: ", templo.parada)
	_conferir(templo.parada.begins_with("Templo sem velas") and _estat.efeito(capital, "religiao") == 0.0, "o templo sem velas não perdeu o efeito")
	capital.estoque.guardar("velas", 10.0)
	civicos.manter(capital)
	_conferir(templo.parada == "" and _estat.efeito(capital, "religiao") == 12.0, "o templo com velas não voltou a dar 12 de religião")
	_conferir(is_equal_approx(capital.estoque.quantidade("velas"), 9.5), "o templo não gastou 0,5 vela")
	templo.nivel = 2
	_conferir(_estat.efeito(capital, "religiao") == 18.0, "o templo II não deu +50% (18)")


func _testar_desenvolvimento(capital, territorio) -> void:
	print("Desenvolvimento com 1.000 hab. e nada construído: %d pontos, nível %d" % [_estat.pontos_desenvolvimento(capital), _estat.nivel_desenvolvimento(capital)])
	_novo(capital, "forum")
	_novo(capital, "mercado")
	print("Com fórum e mercado: %d pontos, nível %d, produção x %.2f" % [_estat.pontos_desenvolvimento(capital), _estat.nivel_desenvolvimento(capital), _estat.bonus_producao(capital)])
	_conferir(_estat.nivel_desenvolvimento(capital) == 3 and is_equal_approx(_estat.bonus_producao(capital), 1.1), "fórum + mercado não deram o nível III (+10%)")
	var pedreira = _novo(capital, "pedreira")
	pedreira.receita = _catalogo.receitas_de(pedreira.tipo)[0]
	var antes: float = capital.estoque.quantidade("pedra")
	for k in 25:
		_tempo.avancar(0.4)
	var feitas: float = capital.estoque.quantidade("pedra") - antes
	print("Pedreira (10/dia) no desenvolvimento III: %d pedras em 1 dia" % feitas)
	_conferir(feitas == 11.0, "a pedreira não fez 11 pedras (+10%)")


func _testar_limite(capital) -> void:
	_novo(capital, "circo")
	var faltas: Array = load("res://scripts/producao/obras.gd").faltas(capital, _catalogo.tipo("circo"))
	print("Segundo circo: ", "; ".join(faltas))
	_conferir(faltas.has("já existe um(a) Circo de bigas nesta cidade"), "deixou um segundo circo")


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
