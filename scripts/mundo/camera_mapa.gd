# camera_mapa.gd — câmera do mapa: zoom com a roda do mouse (no ponto do
# cursor) e arrastar com o mouse ou WASD/setas. A tela nunca sai de cima do
# mapa (o zoom mais distante enche a tela com o mapa); o centro da câmera não
# entra nas nuvens de fora do mapa (escorrega pela borda delas).
class_name CameraMapa
extends Camera2D

## Avisa quando o zoom muda (o mapa e os ícones ajustam os detalhes).
signal zoom_mudou(novo_zoom: float)

## Quando falso, o botão esquerdo fica livre para clicar no mapa
## (escolher onde nascer); arrastar só com direito/meio.
var esquerdo_arrasta := true

var _arrastando := false
var _zoom_max := Config.numero("camera", "zoom_max")
var _passo := Config.numero("camera", "zoom_passo")
var _vel_teclado := Config.numero("camera", "velocidade_teclado")
var _nuvem_bloqueia := Config.numero("camera", "nuvem_bloqueia")
var _tween: Tween


func _ready() -> void:
	mostrar_mapa_inteiro()


func mostrar_mapa_inteiro() -> void:
	var tamanho := DadosMapa.mundo(DadosMapa.tamanho)
	definir_zoom(_zoom_min())
	position = tamanho / 2.0


## Viaja suavemente até um ponto do mapa com um zoom.
func ir_para(ponto: Vector2, novo_zoom: float, segundos := 1.2) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", ponto, segundos)
	_tween.tween_method(definir_zoom, zoom.x, clampf(novo_zoom, _zoom_min(), _zoom_max), segundos)


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton:
		var b := evento as InputEventMouseButton
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_aplicar_zoom(zoom.x * _passo, b.position)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_aplicar_zoom(zoom.x / _passo, b.position)
		elif b.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] \
				or (b.button_index == MOUSE_BUTTON_LEFT and esquerdo_arrasta):
			_arrastando = b.pressed
	elif evento is InputEventMouseMotion and _arrastando:
		_mover_para(position - (evento as InputEventMouseMotion).relative / zoom.x)


func _process(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("ui_left", "ui_right") + _tecla(KEY_D) - _tecla(KEY_A),
		Input.get_axis("ui_up", "ui_down") + _tecla(KEY_S) - _tecla(KEY_W))
	if dir != Vector2.ZERO and get_viewport().gui_get_focus_owner() == null:
		_mover_para(position + dir.limit_length(1.0) * _vel_teclado * delta / zoom.x)


func _tecla(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0


# Muda o zoom mantendo parado o ponto do mapa que está sob o cursor.
func _aplicar_zoom(novo: float, ponto_tela: Vector2) -> void:
	novo = clampf(novo, _zoom_min(), _zoom_max)
	if is_equal_approx(novo, zoom.x):
		return
	var centro_tela := get_viewport_rect().size / 2.0
	var ponto_mundo := position + (ponto_tela - centro_tela) / zoom.x
	definir_zoom(novo)
	_mover_para(ponto_mundo - (ponto_tela - centro_tela) / novo)


## Muda o zoom sem animação.
func definir_zoom(z: float) -> void:
	zoom = Vector2.ONE * z
	zoom_mudou.emit(z)


# O zoom mais distante: o mapa enche a tela (nada de fora dele aparece).
func _zoom_min() -> float:
	var tela := get_viewport_rect().size
	var tamanho := DadosMapa.mundo(DadosMapa.tamanho)
	return maxf(tela.x / tamanho.x, tela.y / tamanho.y)


# Vai até o ponto sem a tela sair de cima do mapa e sem o centro entrar nas
# nuvens: se o passo inteiro não dá, tenta só na horizontal ou só na vertical.
func _mover_para(destino: Vector2) -> void:
	for tentativa: Vector2 in [destino, Vector2(destino.x, position.y), Vector2(position.x, destino.y)]:
		tentativa = _tela_no_mapa(tentativa)
		if DadosMapa.nuvem(DadosMapa.celula_do_mundo(tentativa)) < _nuvem_bloqueia:
			position = tentativa
			return
	position = _tela_no_mapa(position)   # depois de afastar o zoom, a tela pode ter passado da beira


# O centro mais perto de "p" em que a tela inteira fica em cima do mapa.
func _tela_no_mapa(p: Vector2) -> Vector2:
	var tamanho := DadosMapa.mundo(DadosMapa.tamanho)
	var meia := get_viewport_rect().size / 2.0 / zoom.x
	return Vector2(clampf(p.x, meia.x, maxf(meia.x, tamanho.x - meia.x)), clampf(p.y, meia.y, maxf(meia.y, tamanho.y - meia.y)))
