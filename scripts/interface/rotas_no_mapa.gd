# rotas_no_mapa.gd — desenha no mapa as estradas que as carroças formam
# (TracadoEstrada: trilha, terra batida, calçada), o caminho que falta a
# cada comboio em viagem (tracejado creme; só ligado no Debug) e os
# comboios andando: a
# carroça (assets/icones/carroca.png) balançando de leve, virada para onde
# vai, com o número de carroças. Sem a imagem, um ponto na cor do reino.
# De muito longe, só as estradas de nível alto aparecem.
class_name RotasNoMapa
extends Node2D

const CARROCA := "res://assets/icones/carroca.png"
const LADO_CARROCA := 40.0   # px de tela

var mostrar_caminhos := false   # modo de desenvolvimento (PainelDebug)
var _zoom := 1.0
var _carroca: Texture2D


func _ready() -> void:
	z_index = 8
	if ResourceLoader.exists(CARROCA):
		_carroca = load(CARROCA)
	Rotas.andaram.connect(queue_redraw)
	Rotas.mudaram.connect(queue_redraw)


func ao_mudar_zoom(zoom: float) -> void:
	_zoom = zoom
	queue_redraw()


func _draw() -> void:
	var minimo := 1 if _zoom >= Config.numero("visual", "estrada_aparece") else 3
	var trechos := []
	for t: Vector4i in Rotas.estradas.passagens:
		var n := Estradas.nivel_por_passagens(Rotas.estradas.passagens[t])
		if n >= minimo:
			trechos.append([_ponto(Vector2(t.x, t.y)), _ponto(Vector2(t.z, t.w)), n])
	var celula := DadosMapa.mundo(Vector2(1, 0)).x - DadosMapa.mundo(Vector2.ZERO).x
	TracadoEstrada.estradas(self, trechos, maxf(15.0 / _zoom, celula * 1.2))
	var viajando := Rotas.comboios().filter(func(c: Comboio) -> bool: return c.estado == Comboio.Estado.VIAJANDO)
	if mostrar_caminhos:
		for c: Comboio in viajando:
			TracadoEstrada.tracejado(self, _o_que_falta(c), 1.6 / _zoom, _zoom)
	for c: Comboio in viajando:
		_comboio(c)


# Do comboio até o fim da perna em que está.
func _o_que_falta(c: Comboio) -> PackedVector2Array:
	var perna := c.perna()
	var pontos := PackedVector2Array([_ponto(c.posicao())])
	for k in range(c.indice + 1, perna.size()):
		pontos.append(_ponto(Vector2(perna[k])))
	return pontos


func _comboio(c: Comboio) -> void:
	var p := _ponto(c.posicao())
	var perna := c.perna()
	var para_esquerda := c.indice + 1 < perna.size() and perna[c.indice + 1].x < perna[c.indice].x
	var fase := Time.get_ticks_msec() / 1000.0 * 7.0 + float(c.get_instance_id() % 97)
	var lado := LADO_CARROCA / _zoom
	if _carroca:   # balança: sobe e desce e inclina um pouco
		draw_set_transform(p + Vector2(0, -lado * 0.35 + sin(fase) * 1.2 / _zoom), sin(fase * 0.5) * 0.05, Vector2(-1.0 if para_esquerda else 1.0, 1.0))
		draw_texture_rect(_carroca, Rect2(-lado / 2.0, -lado / 2.0, lado, lado), false, Color.WHITE if c.comida > 0.0 else Color(1, 0.55, 0.5))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_circle(p, 9.0 / _zoom, Color.BLACK)
		draw_circle(p, 7.0 / _zoom, c.reino.cor if c.comida > 0.0 else Estilo.ALERTA)
	var selo := p + Vector2(lado * 0.42, -lado * 0.75) if _carroca else p
	draw_circle(selo, 8.0 / _zoom, Color.BLACK)
	draw_circle(selo, 6.5 / _zoom, c.reino.cor if c.comida > 0.0 else Estilo.ALERTA)
	draw_set_transform(selo, 0.0, Vector2.ONE / _zoom)
	draw_string(Estilo.fonte_titulo(), Vector2(-4, 5), str(c.carrocas), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


# Ponto da malha (pode ter fração) -> posição no mundo.
func _ponto(p: Vector2) -> Vector2:
	return DadosMapa.mundo(p * Malha.passo() + Vector2.ONE * Malha.passo() / 2.0)
