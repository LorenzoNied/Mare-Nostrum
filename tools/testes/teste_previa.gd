# Teste: desenha em texto a prévia do território num lugar de costa.
# ~ = água   . = terra fora   # = entra no território
extends SceneTree

func _initialize() -> void:
	await process_frame
	var T = root.get_node("Territorio")
	var D = root.get_node("DadosMapa")
	var c: Vector2i = D.celula_de(12.33, 41.74)
	print("centro ", c, " motivo: '", T.motivo_nao_fundar(c), "'")
	var j = T.preparar_previa(c)
	var m: PackedByteArray = T.calcular_previa(j)
	for ly in j.a:
		var linha := ""
		for lx in j.l:
			var i: int = ly * j.l + lx
			var terra: bool = (j.dados[i * 4 + 2] & 1) != 0
			var rio: int = (j.dados[i * 4 + 2] >> 4) & 3 if (j.dados[i * 4 + 2] & 2) else 0
			linha += ("#" if rio == 0 else str(rio)) if m[i] > 0 else ((". " if false else ("." if rio == 0 else "abc"[rio - 1])) if terra else "~")
		print(linha)
	quit()
