# teste_impostos.gd — confere os impostos: a base por habitante, o bônus
# dos bens desejados, o corte da felicidade baixa e o ouro entrando no
# reino na virada do dia.
# Uso:  Godot --headless --path . -s res://testes/teste_impostos.gd
extends SceneTree

var _falhas := 0


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	var impostos: GDScript = load("res://scripts/cidades/impostos.gd")
	var necessidades: GDScript = load("res://scripts/cidades/necessidades.gd")
	var config := root.get_node("Config")
	var tempo := root.get_node("Tempo")
	current_scene.get_node("%TelaInicio").hide()
	current_scene.escolher_local("Teste", "Aurora", Color.RED)
	current_scene.fundar(root.get_node("DadosMapa").celula_de(14.3, 40.9))
	tempo.definir_velocidade(0)
	var capital = root.get_node("Cidades").lista[0]
	capital.populacao = 1000.0
	capital.estoque.guardar("pao", 5000.0)
	# Sem bens desejados: só a base (com o corte da felicidade, se houver).
	necessidades.consumir(capital)
	var sem: Dictionary = impostos.conta(capital)
	var base: float = 1000.0 * config.numero("impostos", "por_habitante")
	print("Sem desejados: base %.1f, total %.1f (felicidade ×%.2f)" % [sem.base, sem.total, sem.felicidade])
	_conferir(absf(sem.base - base) < 0.01, "a base não é habitantes × por_habitante")
	_conferir(sem.desejos == 0.0, "sem bens desejados deu bônus")
	# Com todos os desejados: bônus cheio.
	for item: String in necessidades.desejos(capital):
		capital.estoque.guardar(item, 1000.0)
	necessidades.consumir(capital)
	var com: Dictionary = impostos.conta(capital)
	print("Com desejados: bônus +%d%%, total %.1f" % [roundi(com.desejos * 100.0), com.total])
	_conferir(absf(com.desejos - config.numero("impostos", "bonus_desejos")) < 0.01, "todos os desejados não deram o bônus cheio")
	_conferir(com.total > sem.total * 1.5, "os desejados quase não aumentam o imposto")
	# Felicidade baixa corta; acima do corte, não.
	var infeliz: float = impostos.corte_da_felicidade(0.0)
	var meio: float = impostos.corte_da_felicidade(config.numero("impostos", "felicidade_sem_corte") / 2.0)
	var feliz: float = impostos.corte_da_felicidade(90.0)
	print("Corte pela felicidade: 0 → ×%.2f; metade do corte → ×%.2f; 90 → ×%.2f" % [infeliz, meio, feliz])
	_conferir(absf(infeliz - config.numero("impostos", "imposto_infeliz")) < 0.01 and feliz == 1.0 and meio > infeliz and meio < 1.0,
		"a felicidade não corta o imposto como deveria")
	# Na virada do dia o ouro entra no reino.
	var reino = current_scene.jogador
	var antes: float = reino.ouro
	tempo.avancar(tempo.falta_para_virar() + 0.0001)
	print("Virada do dia: o reino recebeu %.1f de ouro (imposto da capital %.1f)" % [reino.ouro - antes, capital.imposto])
	_conferir(capital.imposto > 0.0 and absf(reino.ouro - antes - capital.imposto) < 0.01, "o imposto não entrou no ouro do reino")
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
