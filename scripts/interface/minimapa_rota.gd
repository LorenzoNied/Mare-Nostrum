# minimapa_rota.gd — o minimapa das janelas Exportar e da rota: o terreno
# em volta do caminho (um pixel por ponto da malha, nas cores dos biomas),
# as estradas já formadas, as cidades do reino e o caminho da ida. Na
# Exportar, o caminho vem colorido pela comida a bordo (verde = a que saiu
# da origem, vermelho = acabou) e um X marca onde o comboio morreria. Na
# janela da rota, o caminho é tracejado e cada comboio aparece onde está,
# numerado (quem abre chama queue_redraw quando eles andam).
class_name MinimapaRota
extends Control

const MARGEM := 0.15        # sobra em volta do caminho
const MAXIMO_PIXELS := 260  # lado máximo da imagem do terreno
const LADO_MINIMO := 48     # pontos da malha: caminho curto não vira só blocos

static var _terrenos := {}  # área -> textura (o terreno não muda)

var comboios: Array[Comboio] = []   # para mostrar onde estão (janela da rota)
var _caminho: Array[Vector2i] = []
var _previsao := {}
var _reino: Reino
var _area := Rect2i()
var _terreno: ImageTexture


func _init() -> void:
	custom_minimum_size = Vector2(420, 290)
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## Mostra o caminho com a previsão da ida (Viagem.prever).
func mostrar(caminho: Array[Vector2i], previsao: Dictionary, reino: Reino) -> void:
	_previsao = previsao
	_reino = reino
	if caminho != _caminho or _terreno == null:
		_caminho = caminho
		_montar_terreno()
	queue_redraw()


func _montar_terreno() -> void:
	if _caminho.is_empty():
		_terreno = null
		return
	var area := Rect2i(_caminho[0], Vector2i.ONE)
	for p in _caminho:
		area = area.expand(p).expand(p + Vector2i.ONE)
	area = area.grow(maxi(maxi(4, (LADO_MINIMO - maxi(area.size.x, area.size.y)) / 2), ceili(maxf(area.size.x, area.size.y) * MARGEM)))
	var proporcao := custom_minimum_size.x / custom_minimum_size.y   # o terreno ocupa o minimapa todo
	if area.size.x < area.size.y * proporcao:
		area = area.grow_individual(ceili((area.size.y * proporcao - area.size.x) / 2.0), 0, ceili((area.size.y * proporcao - area.size.x) / 2.0), 0)
	else:
		area = area.grow_individual(0, ceili((area.size.x / proporcao - area.size.y) / 2.0), 0, ceili((area.size.x / proporcao - area.size.y) / 2.0))
	_area = area
	if _terrenos.has(area):
		_terreno = _terrenos[area]
		return
	var salto := maxi(1, ceili(float(maxi(area.size.x, area.size.y)) / MAXIMO_PIXELS))
	var imagem := Image.create(ceili(float(area.size.x) / salto), ceili(float(area.size.y) / salto), false, Image.FORMAT_RGB8)
	var mar := Config.cor("mar_medio")
	for y in imagem.get_height():
		for x in imagem.get_width():
			var p := area.position + Vector2i(x, y) * salto
			var a := Malha.amostra(p) if Rect2i(Vector2i.ZERO, Malha.tamanho()).has_point(p) else PackedByteArray([0, 0, 0, 0])
			var cor := Config.cor("vazio") if a[0] == Biomas.VAZIO else mar
			if a[2] & DadosMapa.F_TERRA and not Biomas.eh_agua(a[0]):
				cor = Config.cor(Biomas.CHAVE_COR[a[0]])
			if a[2] & (DadosMapa.F_RIO | DadosMapa.F_LAGO):
				cor = Config.cor("rio")
			imagem.set_pixel(x, y, cor.darkened(0.15))
	_terreno = ImageTexture.create_from_image(imagem)
	if _terrenos.size() > 12:
		_terrenos.clear()
	_terrenos[area] = _terreno


# Ponto da malha -> posição no minimapa.
func _tela(p: Vector2) -> Vector2:
	return (p - Vector2(_area.position) + Vector2(0.5, 0.5)) * size / Vector2(_area.size)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#15110d"))
	if _terreno == null:
		return
	draw_texture_rect(_terreno, Rect2(Vector2.ZERO, size), false)
	var trechos := []
	for t: Vector4i in Rotas.estradas.passagens:   # estradas formadas
		var n := Estradas.nivel_por_passagens(Rotas.estradas.passagens[t])
		if n > 0 and _area.has_point(Vector2i(t.x, t.y)):
			trechos.append([_tela(Vector2(t.x, t.y)), _tela(Vector2(t.z, t.w)), n])
	TracadoEstrada.estradas(self, trechos, maxf(9.0, size.x / _area.size.x * 1.2))
	if _previsao.is_empty():
		_desenhar_rota()
	else:
		_desenhar_previsao()
	_desenhar_cidades()
	var fim := _tela(Vector2(_caminho[-1]))
	draw_arc(fim, 9.0, 0.0, TAU, 24, Color.WHITE, 2.0)
	for k in comboios.size():
		_desenhar_comboio(comboios[k], k + 1)


# O caminho tracejado (janela da rota).
func _desenhar_rota() -> void:
	var pontos := PackedVector2Array()
	for p in _caminho:
		pontos.append(_tela(Vector2(p)))
	TracadoEstrada.tracejado(self, pontos, 2.0, 1.0)


# O caminho na cor da comida, os anéis de reabastecer e o X (Exportar).
func _desenhar_previsao() -> void:
	var pontos: Array = _previsao.get("pontos", [])
	var saiu: float = maxf(0.001, pontos[0].comida) if not pontos.is_empty() else 1.0
	for k in _caminho.size() - 1:   # o caminho, na cor da comida a bordo
		var comida: float = pontos[k].comida if k < pontos.size() else 0.0
		var cor := Estilo.ALERTA.lerp(Estilo.BOM, clampf(comida / saiu, 0.0, 1.0)) if k < pontos.size() else Color(0.4, 0.4, 0.4)
		draw_line(_tela(Vector2(_caminho[k])), _tela(Vector2(_caminho[k + 1])), Color.BLACK, 7.0)
		draw_line(_tela(Vector2(_caminho[k])), _tela(Vector2(_caminho[k + 1])), cor, 4.0)
	for parada: Dictionary in pontos:
		if parada.pegou > 0.0:
			draw_arc(_tela(Vector2(_caminho[parada.indice])), 10.0, 0.0, TAU, 24, Estilo.OURO, 2.0)
	var morte: int = _previsao.get("morte", -1)
	if morte >= 0:
		var x := _tela(Vector2(_caminho[mini(morte, _caminho.size() - 1)]))
		for d in [Vector2(8, 8), Vector2(8, -8)]:
			draw_line(x - d, x + d, Color.BLACK, 6.0)
			draw_line(x - d, x + d, Estilo.ALERTA, 3.5)


func _desenhar_cidades() -> void:
	var fonte := Estilo.fonte_texto()
	for c: Cidade in Cidades.do_reino(_reino):   # cidades (as paradas com anel dourado)
		var p := _tela(Vector2(c.celula) / Malha.passo())
		if not Rect2(Vector2.ZERO, size).has_point(p):
			continue
		draw_circle(p, 7.0, Color.BLACK)
		draw_circle(p, 5.0, _reino.cor)
		draw_string_outline(fonte, p + Vector2(9, 5), c.nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
		draw_string(fonte, p + Vector2(9, 5), c.nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Estilo.CREME)


# Um comboio em viagem: ponto na cor do reino (vermelho sem comida) com o
# número dele na lista da janela.
func _desenhar_comboio(c: Comboio, numero: int) -> void:
	if c.estado != Comboio.Estado.VIAJANDO:
		return
	var p := _tela(c.posicao())
	draw_circle(p, 11.0, Color.BLACK)
	draw_circle(p, 9.0, _reino.cor if c.comida > 0.0 else Estilo.ALERTA)
	draw_string(Estilo.fonte_titulo(), p + Vector2(-4, 5), str(numero), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
