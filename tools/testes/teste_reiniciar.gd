# Teste: funda, conquista, confere que nenhuma água tem dono e reinicia.
extends SceneTree

func _initialize() -> void:
	change_scene_to_file("res://cenas/Principal.tscn")
	for k in 3:
		await process_frame
	var T = root.get_node("Territorio")
	var D = root.get_node("DadosMapa")
	var c: Vector2i = D.celula_de(12.5, 41.9)
	for rodada in 2:
		var p = current_scene
		p._ao_confirmar_inicio("Teste", "Cap", Color.RED)
		p._local = c
		p._fundar()
		for d in [Vector2i(12, 0), Vector2i(-6, 2), Vector2i(0, -12)]:
			p._clicar_no_jogo(c + d)
			for k in 60:
				T._avancar_crescimentos(0.05)
		var agua := 0
		var total := 0
		for y in range(c.y - 40, c.y + 41):
			for x in range(c.x - 40, c.x + 41):
				if T.dono(x, y) != 0:
					total += 1
					var m: int = D.amostra(x, y)[2]
					if (m & 1) == 0 or (m & 2) != 0:
						agua += 1
		print("rodada ", rodada, ": células ", total, " (reino diz ", p.jogador.pixels, "), na água ", agua, ", reinos ", T.reinos.size())
		p._reiniciar()
		for k in 5:
			await process_frame
		print("  reiniciou: estado ", current_scene.estado, ", reinos ", T.reinos.size(), ", dono da capital ", T.dono(c.x, c.y))
	quit()
