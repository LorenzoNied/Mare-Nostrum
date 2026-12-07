# teste_expansao.gd — a expansão não pode travar o jogo: um corredor de
# terra livre de 1 célula preso dentro do reino (como a faixa entre um
# riacho e a fronteira) não pode fazer a fila do crescimento girar sem fim:
# cada quadro de crescimento fica leve e o clique termina.
# Uso:  Godot --headless --path . -s res://testes/teste_expansao.gd
extends SceneTree

const COMPRIMENTO := 30   # fechado dos dois lados (com 120 ele encosta num rio)
const QUADRO_MAXIMO_MS := 200.0

var _falhas := 0


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	var dados := root.get_node("DadosMapa")
	var territorio := root.get_node("Territorio")
	current_scene.get_node("%TelaInicio").hide()
	current_scene.escolher_local("Teste", "Cap", Color.RED)
	current_scene.get_node("%FaseNascer").set_process(false)
	var centro: Vector2i = dados.celula_de(10.5, 45.15)   # planície do Pó
	current_scene.fundar(centro)
	while not territorio._novas.is_empty():   # espera o alcance da capital
		await process_frame
	root.get_node("Tempo").definir_velocidade(1)   # o crescimento anda no ritmo 1x
	var reino = current_scene.jogador
	reino.ouro = 1e7
	var canto := centro + Vector2i(-COMPRIMENTO / 2, 12)
	for y in range(-6, 7):
		for x in range(-6, COMPRIMENTO + 6):
			var c := canto + Vector2i(x, y)
			var no_corredor := y == 0 and x >= 0 and x < COMPRIMENTO
			if not no_corredor and territorio.motivo_bloqueio(c) == "":
				territorio.tomar(reino, c, 1)
	_conferir(territorio.expandir(reino, canto + Vector2i(COMPRIMENTO / 2, 0)) == "", "não deu para expandir no corredor")
	var pior := 0.0
	for quadro in 400:
		if territorio.crescimentos.is_empty():
			break
		var t := Time.get_ticks_usec()
		territorio._process(0.25)
		pior = maxf(pior, (Time.get_ticks_usec() - t) / 1000.0)
	var tomadas := 0
	for x in COMPRIMENTO:
		tomadas += 1 if territorio.donos.em(canto + Vector2i(x, 0)) != 0 else 0
	print("Corredor de %d células: pior quadro %.0f ms; %d células do corredor tomadas" % [COMPRIMENTO, pior, tomadas])
	_conferir(pior < QUADRO_MAXIMO_MS, "um quadro de expansão levou %.0f ms (travou)" % pior)
	_conferir(territorio.crescimentos.is_empty(), "o clique não terminou de crescer")
	_conferir(tomadas > 0, "o clique no corredor não tomou nada dele")
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _conferir(certo: bool, problema: String) -> void:
	if not certo:
		_falhas += 1
		print("   FALHOU: ", problema)
