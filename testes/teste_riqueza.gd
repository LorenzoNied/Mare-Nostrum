# teste_riqueza.gd — confere as zonas de minério: a riqueza fica entre 0 e
# 1; perto de uma jazida real (Láurio) a prata é rica; o ferro aparece mais
# nas montanhas que nas planícies e varia (zonas ricas e pobres); a terra
# que se conquista colada na montanha (o sopé) também tem ferro; uma cidade
# fundada perto do Láurio soma terra de prata, tem vaga de mina e a mina
# rende mais que o pobre.
# Uso:  Godot --headless --path . -s res://testes/teste_riqueza.gd
extends SceneTree

var _falhas := 0
var _riqueza: GDScript
var _dados: Node


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_riqueza = load("res://scripts/producao/riqueza.gd")
	_dados = root.get_node("DadosMapa")
	_testar_jazida_real()
	_testar_terrenos()
	await _testar_cidade()
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_jazida_real() -> void:
	var laurio: Dictionary = load("res://scripts/producao/catalogo.gd").jazidas().filter(func(j: Dictionary) -> bool: return j.id == "laurio_prata")[0]
	var c: Vector2i = load("res://scripts/producao/jazidas.gd").celula(laurio)
	var v: float = _riqueza.valor("prata", c, _dados.amostra(c))
	print("Prata no Láurio: %.2f" % v)
	_conferir(v >= 0.7, "a prata não é rica no Láurio")


# Uma faixa dos Alpes até a planície do Pó: ferro por terreno.
func _testar_terrenos() -> void:
	var montanha := [0, 0]   # [células, ricas]
	var planicie := [0, 0]
	var sope := [0, 0]       # terra conquistável colada na montanha
	var valores := {}
	var de: Vector2i = _dados.celula_de(7.0, 47.0)
	var ate: Vector2i = _dados.celula_de(12.0, 44.8)
	var limiar: float = root.get_node("Config").numero("riqueza", "limiar")
	for y in range(de.y, ate.y, 25):
		for x in range(de.x, ate.x, 25):
			var c := Vector2i(x, y)
			var a: PackedByteArray = _dados.amostra(c, false)
			var v: float = _riqueza.valor("ferro", c, a)
			_conferir(v >= 0.0 and v <= 1.0, "riqueza fora de 0 a 1 em %s" % c)
			valores[snappedf(v, 0.1)] = true
			var conta = montanha if a[0] == 7 else (planicie if a[0] == 2 else null)
			if conta != null:
				conta[0] += 1
				conta[1] += 1 if v >= limiar else 0
			if a[0] in [2, 4, 5, 6] and _riqueza.montanha_perto(c) >= 0.6:
				sope[0] += 1
				sope[1] += 1 if v >= limiar else 0
	var em_montanha := float(montanha[1]) / maxf(1.0, montanha[0])
	var em_planicie := float(planicie[1]) / maxf(1.0, planicie[0])
	print("Ferro: %d%% das montanhas e %d%% das planícies; %d faixas de riqueza diferentes" % [roundi(em_montanha * 100.0), roundi(em_planicie * 100.0), valores.size()])
	_conferir(em_montanha > em_planicie * 2.0 and em_montanha > 0.1, "o ferro não aparece mais nas montanhas")
	_conferir(em_montanha < 0.95, "toda montanha tem ferro (sem zonas pobres)")
	_conferir(valores.size() >= 5, "a riqueza não varia (sem zonas)")
	var no_sope := float(sope[1]) / maxf(1.0, sope[0])
	print("Ferro no sopé (terra conquistável colada na montanha): %d%% de %d células" % [roundi(no_sope * 100.0), sope[0]])
	_conferir(sope[0] > 10 and no_sope > 0.2, "o sopé das montanhas não tem ferro para minerar")


func _testar_cidade() -> void:
	var lugar: Vector2i = _dados.celula_de(24.0, 37.75)
	current_scene.escolher_local("Teste", "Atenas", Color.BLUE)
	current_scene.fundar(lugar)
	root.get_node("Tempo").definir_velocidade(0)
	var territorio := root.get_node("Territorio")
	var reino = current_scene.jogador
	for y in range(-40, 41):
		for x in range(-40, 41):
			var c := lugar + Vector2i(x, y)
			if territorio.motivo_bloqueio(c) == "":
				territorio.tomar(reino, c, 1)
	var capital = root.get_node("Cidades").lista[0]
	var vagas: Vector2i = _riqueza.vagas(capital, "prata")
	var fator: float = _riqueza.fator(capital, "prata")
	print("Cidade perto do Láurio: %d vaga(s) de mina de prata, rende ×%.2f" % [vagas.x, fator])
	_conferir(vagas.x >= 1, "a cidade perto do Láurio não tem vaga de mina de prata")
	_conferir(fator > root.get_node("Config").numero("riqueza", "rende_pobre"), "a mina perto do Láurio rende como a mais pobre")
	var mina: Dictionary = load("res://scripts/producao/catalogo.gd").tipo("mina_prata")
	_conferir(load("res://scripts/producao/lugares.gd").melhor(capital, mina).get("vaga", "") == "prata", "a mina de prata não cabe na cidade")


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
