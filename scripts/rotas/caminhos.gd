# caminhos.gd — acha o caminho de uma carroça na malha (A*): evita a água,
# prefere terreno fácil e estradas já formadas. Dá para passar por cidades
# escolhidas (paradas, na ordem) e evitar outras.
class_name Caminhos


## Pontos da malha de "de" até "ate", passando pelas paradas na ordem e
## longe das cidades em "evitar" (células). Vazio = não há caminho.
static func achar(de: Vector2i, ate: Vector2i, paradas: Array[Vector2i], evitar: Array[Vector2i], estradas: Estradas) -> Array[Vector2i]:
	var marcos: Array[Vector2i] = [Malha.ponto_de(de)]
	for p in paradas:
		marcos.append(Malha.ponto_de(p))
	marcos.append(Malha.ponto_de(ate))
	var caminho: Array[Vector2i] = [marcos[0]]
	for k in range(1, marcos.size()):
		var parte := _trecho(marcos[k - 1], marcos[k], evitar, estradas)
		if parte.is_empty():
			return []
		caminho.append_array(parte.slice(1))
	return caminho


static func _trecho(de: Vector2i, ate: Vector2i, evitar: Array[Vector2i], estradas: Estradas) -> Array[Vector2i]:
	if de == ate:
		return [de]
	var margem := ceili(Config.numero("rotas", "margem_da_busca_km") / Malha.km_do_passo())
	var area := Rect2i(de, Vector2i.ONE).expand(ate).expand(ate + Vector2i.ONE).grow(margem).intersection(Rect2i(Vector2i.ZERO, Malha.tamanho()))
	var a := AStarGrid2D.new()
	a.region = area
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	var raio := ceili(Config.numero("rotas", "raio_da_parada_km") / Malha.km_do_passo())
	var longe: Array[Vector2i] = []
	for c in evitar:
		longe.append(Malha.ponto_de(c))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var p := Vector2i(x, y)
			var k := Malha.custo(p)
			if k < 0.0 or _perto(p, longe, raio):
				a.set_point_solid(p)
			else:
				a.set_point_weight_scale(p, k / Estradas.rapidez(estradas.nivel_do_ponto(p)))
	for p in [de, ate]:   # a cidade de origem e a de destino sempre entram
		a.set_point_solid(p, false)
	return a.get_id_path(de, ate)


static func _perto(p: Vector2i, centros: Array[Vector2i], raio: int) -> bool:
	for c in centros:
		if absi(p.x - c.x) <= raio and absi(p.y - c.y) <= raio:
			return true
	return false
