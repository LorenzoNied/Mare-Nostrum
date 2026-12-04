# fotos.gd — tira fotos da tela em lugares fixos para conferir o visual.
# As fotos vão para tools/previas/.
# Uso:  Godot --path . -s res://testes/fotos.gd
extends SceneTree

const PASTA := "res://tools/previas/"

var _dados: Node
var _camera: Camera2D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA))
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_dados = root.get_node("DadosMapa")
	_camera = current_scene.get_node("%Camera")
	current_scene.get_node("%TelaInicio").hide()
	await _fotografar_mapa()
	await _fotografar_partida()
	quit()


func _fotografar_mapa() -> void:
	await _foto("10_mapa_inteiro", 18.0, 38.0, 0.0062)
	await _foto("11_alpes", 9.5, 46.2, 0.03)
	await _foto("12_alpes_perto", 11.4, 46.95, 0.2)
	await _foto("16_danubio", 20.4, 44.8, 0.4)
	await _foto("17_rio_de_montanha", 10.97, 47.05, 0.8)
	for k in 5:   # o mesmo rio em vários zooms
		await _foto("13_rio_zoom_%d" % k, 12.45, 42.0, [0.012, 0.04, 0.12, 0.4, 1.6][k])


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
	await _foto("15_partida", 12.5, 41.9, 1.0)


func _foto(nome: String, lon: float, lat: float, zoom: float) -> void:
	_camera.position = _dados.centro(_dados.celula_de(lon, lat))
	_camera.definir_zoom(zoom)
	for k in 40:   # dá tempo de os blocos carregarem
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(PASTA + nome + ".png"))
	print("Foto: ", nome)
