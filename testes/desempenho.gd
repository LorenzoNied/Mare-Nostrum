# desempenho.gd — mede os quadros mais lentos ao navegar e ao escolher onde
# nascer. Uso:  Godot --path . -s res://testes/desempenho.gd
extends SceneTree


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	current_scene.get_node("%TelaInicio").hide()
	var dados := root.get_node("DadosMapa")
	var camera: Camera2D = current_scene.get_node("%Camera")
	var de: Vector2 = dados.centro(dados.celula_de(-5.0, 40.0))
	var ate: Vector2 = dados.centro(dados.celula_de(35.0, 38.0))
	for zoom: float in [0.01, 0.1, 1.0]:
		camera.definir_zoom(zoom)
		await _medir("navegando, zoom %.2f" % zoom, 400, func(t: float) -> void: camera.position = de.lerp(ate, t))
	camera.definir_zoom(1.2)
	current_scene.escolher_local("Teste", "Cap", Color.RED)
	var nascer: Node = current_scene.get_node("%FaseNascer")
	nascer.set_process(false)
	var c: Vector2i = dados.celula_de(12.5, 41.9)
	camera.position = dados.centro(c)
	await _medir("prévia slime", 300, func(t: float) -> void: nascer.mostrar_previa(c + Vector2i(int(t * 300), 0)))
	print("Memória: %d MB" % (OS.get_static_memory_usage() / 1048576))
	quit()


func _medir(nome: String, quadros: int, mover: Callable) -> void:
	var tempos: Array[float] = []
	for k in quadros:
		var t := Time.get_ticks_usec()
		mover.call(float(k) / quadros)
		await process_frame
		tempos.append((Time.get_ticks_usec() - t) / 1000.0)
	tempos.sort()
	print("%-24s médio %5.1f ms · 1%% pior %5.1f ms · pior %5.1f ms" % [
		nome, tempos[quadros / 2], tempos[int(quadros * 0.99)], tempos[-1]])
