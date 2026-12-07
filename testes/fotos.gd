# fotos.gd — tira fotos da tela em lugares fixos para conferir o visual.
# As fotos vão para tools/previas/.
# Uso:  Godot --path . -s res://testes/fotos.gd   (com "-- paineis": só a partida e os painéis;
#       com "-- regioes": só as regiões e os estados do Debug;
#       com "-- cartolina": só o mapa antigo de longe)
extends SceneTree

const PASTA := "res://tools/previas/"

var _dados: Node
var _camera: Camera2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA))
	FileAccess.open(PASTA + ".gdignore", FileAccess.WRITE)   # o Godot não importa as fotos
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_dados = root.get_node("DadosMapa")
	_camera = current_scene.get_node("%Camera")
	current_scene.get_node("%TelaInicio").hide()
	if OS.get_cmdline_user_args().has("regioes"):
		await _fotografar_regioes()
		quit()
		return
	if OS.get_cmdline_user_args().has("cartolina"):
		current_scene.escolher_local("Reino de Teste", "Roma Nova", Color("#c0392b"))
		current_scene.get_node("%FaseNascer").set_process(false)
		current_scene.fundar(_dados.celula_de(12.5, 41.9))
		await create_timer(1.0).timeout
		for k in 3:   # do mapa normal ao mapa antigo inteiro
			await _foto("5%d_cartolina" % k, 22.0, 40.0, [0.016, 0.012, 0.008][k])
		await _foto("53_cartolina_inteiro", 22.0, 40.0, 0.0)   # o zoom mais longe (a borda do mapa queimada)
		await _foto("54_cartolina_canto", -26.0, 64.0, 0.006)   # a câmera não passa da beira
		quit()
		return
	if not OS.get_cmdline_user_args().has("paineis"):
		await _fotografar_mapa()
	await _fotografar_partida()
	quit()


func _fotografar_mapa() -> void:
	await _foto("10_mapa_inteiro", 18.0, 38.0, 0.0062)
	await _foto("11_alpes", 9.5, 46.2, 0.03)
	await _foto("12_alpes_perto", 11.4, 46.95, 0.2)
	await _foto("16_danubio", 20.4, 44.8, 0.4)
	await _foto("17_rio_de_montanha", 10.97, 47.05, 0.8)
	await _foto("18_nascente_po", 7.4, 44.7, 0.15)   # nascente fina, engrossando
	await _foto("19_nascente_rodano", 8.1, 46.35, 0.15)
	for k in 5:   # o mesmo rio em vários zooms
		await _foto("13_rio_zoom_%d" % k, 12.45, 42.0, [0.012, 0.04, 0.12, 0.4, 1.6][k])


func _fotografar_regioes() -> void:
	current_scene._regioes.mostrar(true)
	await _foto("40_regioes_longe", 30.0, 42.0, 0.0035)
	await _foto("41_regioes_europa", 8.0, 46.0, 0.008)
	await _foto("42_estados_italia", 12.5, 42.0, 0.02)
	await _foto("43_estados_perto", 12.5, 41.9, 0.1)


func _fotografar_partida() -> void:
	var nascer: Node = current_scene.get_node("%FaseNascer")
	current_scene.escolher_local("Reino de Teste", "Roma Nova", Color("#c0392b"))
	nascer.set_process(false)
	var roma: Vector2i = _dados.celula_de(12.5, 41.9)
	for k in 4:   # a prévia se aproximando do rio
		nascer.mostrar_previa(roma + Vector2i(-6 * k + 12, 0))
		await _foto("14_slime_%d" % k, 12.48, 41.9, 1.2)
	current_scene.fundar(roma)
	await create_timer(1.5).timeout
	for d: Vector2i in [Vector2i(14, 0), Vector2i(0, 14), Vector2i(0, -16)]:
		current_scene.get_node("%FaseJogando").conquistar(roma + d)
	await create_timer(1.5).timeout
	await _segunda_cidade(roma)
	for k in 5:   # a mesma fronteira em vários zooms
		await _foto("15_fronteira_%d" % k, 12.62, 41.9, [2.4, 1.0, 0.35, 0.1, 0.03][k])
	await _fotografar_paineis()


# O reino ganha uma faixa de terra a leste e funda um povoado no fim dela.
func _segunda_cidade(roma: Vector2i) -> void:
	var territorio := root.get_node("Territorio")
	var cidades := root.get_node("Cidades")
	var jogador = current_scene.jogador
	for y in range(-14, 15):
		for x in range(0, 75):
			var p := roma + Vector2i(x, y)
			if territorio.motivo_bloqueio(p) == "":
				territorio.tomar(jogador, p, 1)
	var lugar := roma + Vector2i(62, 0)
	while cidades.motivo_local(jogador, lugar) != "" and lugar.x < roma.x + 74:
		lugar.x += 1
	cidades.fundar_povoado(cidades.planejar(jogador, "Vale Verde", lugar), cidades.lista[0])
	cidades.planejar(jogador, "Porto Norte", roma + Vector2i(30, -60))
	while not territorio._novas.is_empty():
		await process_frame


func _fotografar_paineis() -> void:
	var cidades := root.get_node("Cidades")
	var capital = cidades.lista[0]
	for item: String in ["tabuas", "tijolos", "telhas", "uva", "anfora", "tunica", "ceramica", "azeite", "sal", "peixe", "pao"]:
		capital.estoque.guardar(item, 40.0)
	capital.populacao = 600.0
	for id: String in ["serraria", "forno_tijolos", "adega"]:
		cidades.construir(capital, load("res://scripts/producao/catalogo.gd").tipo(id))
	for e in capital.edificios:
		e.estado = 1   # ativos
	capital.edificios[0].nivel = 2   # serraria II
	var catalogo: GDScript = load("res://scripts/producao/catalogo.gd")
	for id: String in ["templo", "poco", "mercado", "teatro", "deposito", "celeiro"]:   # cívicas e armazéns prontos
		var e = load("res://scripts/producao/edificio.gd").new()
		e.tipo = catalogo.tipo(id)
		e.estado = 1
		capital.edificios.append(e)
	root.get_node("Tempo").avancar(10.0)
	var painel: Node = current_scene.get_node("%PaineisCidade").mostrar(capital)
	for k in 3:
		painel.abrir_aba(k)
		await _foto("20_painel_%s" % ["construir", "construcoes", "armazem"][k], 12.62, 41.9, 0.6)
	var ficha: GDScript = load("res://scripts/interface/ficha_construcao.gd")
	var serraria = capital.edificios[0]
	ficha.abrir(painel, capital, serraria)   # a ficha que abre ao clicar numa construção
	await _foto("26_ficha_construcao", 12.62, 41.9, 0.6)
	ficha._confirmar_destruir(capital, serraria, painel)
	await _foto("24_painel_destruir", 12.62, 41.9, 0.6)
	for j in root.find_children("*", "JanelaFlutuante", true, false) + root.find_children("*", "JanelaSolta", true, false):
		j.free()
	painel.abrir_aba(0)
	await process_frame
	var botoes: Array = painel.find_children("*", "BotaoEdificio", true, false).filter(func(b) -> bool: return b.is_visible_in_tree())
	botoes[3].mouse_entered.emit()   # passar o mouse: a ficha abre ao lado
	await _foto("27_ficha_construir", 12.62, 41.9, 0.6)
	load("res://scripts/interface/ficha_ao_lado.gd").esconder()
	capital.populacao = capital.empregados() * 0.6   # falta gente: aparece o trabalho dividido
	var resumo: Node = painel.find_children("*", "ResumoCidade", true, false)[0]
	load("res://scripts/interface/consumo_cidade.gd").abrir(resumo, capital)
	root.get_node("Cidades").mudaram.emit()
	await _foto("25_painel_consumo", 12.62, 41.9, 0.6)
	for j in root.find_children("*", "JanelaSolta", true, false):
		j.free()
	var vila = cidades.lista[1]
	vila.estoque.guardar("pedra", 120.0)
	load("res://scripts/interface/janela_exportar.gd").abrir(painel, capital)
	var ex: Node = root.find_children("*", "JanelaExportar", true, false)[0]
	ex.fornecedor = vila
	ex.carrocas = 3
	ex.pedido = {"pedra": 100.0, "madeira": 20.0}
	ex.entregas = 5
	ex.janela.refazer()
	await _foto("28_exportar", 12.62, 41.9, 0.6)
	var rotas := root.get_node("Rotas")
	var caminho: Array[Vector2i] = ex.caminho()
	ex.janela.fechar()
	for k in 30:   # muitas passagens: a estrada fica marcada
		for i in caminho.size() - 1:
			rotas.estradas.passar(caminho[i], caminho[i + 1], 1)
	rotas.criar(vila, capital, 3, {"pedra": 60.0}, 0, caminho)
	for k in 10:
		root.get_node("Tempo").avancar(0.5)
	rotas.criar(vila, capital, 2, {"madeira": 20.0}, 3, caminho)   # segundo comboio na mesma rota
	for k in 3:
		root.get_node("Tempo").avancar(0.5)
	painel.abrir_aba(3)
	await _foto("29_painel_rotas", 12.62, 41.9, 0.6)
	var cartao: Control = painel.find_children("*", "AbaRotas", true, false)[0].find_children("*", "PanelContainer", true, false)[0]
	load("res://scripts/interface/janela_rota.gd").abrir(cartao, rotas.rotas[0])
	await _foto("31_janela_rota", 12.62, 41.9, 0.6)
	for j in root.find_children("*", "JanelaSolta", true, false):
		j.free()
	painel.fechar()
	await _foto("30_estrada_no_mapa", 12.83, 41.9, 0.5)
	await _foto("23_jazida_carrara", 10.1, 44.08, 0.4)
	if not cidades.plaquinhas.is_empty():
		current_scene.get_node("%PainelFundacao").mostrar(cidades.plaquinhas[0])
		await _foto("21_painel_fundacao", 12.62, 41.9, 0.6)
		current_scene.get_node("%PainelFundacao").hide()
	current_scene.get_node("%PainelDebug").alternar()
	await _foto("22_debug", 12.62, 41.9, 0.6)
	current_scene.get_node("%PainelDebug").alternar()
	current_scene._riqueza.mostrar("ferro")   # Debug: zonas de ferro (Elba e Alpes)
	await _foto("32_riqueza_ferro", 10.8, 44.6, 0.03)
	current_scene._riqueza.mostrar("")


func _foto(nome: String, lon: float, lat: float, zoom: float) -> void:
	_camera.definir_zoom(maxf(zoom, _camera._zoom_min()))
	_camera.position = _camera._tela_no_mapa(_dados.centro(_dados.celula_de(lon, lat)))
	for k in 40:   # dá tempo de os blocos carregarem
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(PASTA + nome + ".png"))
	print("Foto: ", nome)
