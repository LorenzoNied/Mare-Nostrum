# CameraMapa.gd — câmera do mapa: zoom com a roda do mouse (no ponto do
# cursor) e arrastar com o mouse ou WASD/setas.
extends Camera2D

## Avisa quando o zoom muda (o mapa e os ícones ajustam os detalhes).
signal zoom_mudou(novo_zoom: float)

## Quando falso, o botão esquerdo fica livre para clicar no mapa
## (escolher local, comprar pixels); arrastar só com direito/meio.
var esquerdo_arrasta := true
## Quando verdadeiro, Shift + roda não dá zoom (muda o pincel).
var shift_roda_livre := false

var _arrastando := false
var _zoom_min := 0.2
var _zoom_max := 32.0
var _passo := 1.15
var _vel_teclado := 900.0
var _tween: Tween


func _ready() -> void:
	_zoom_min = Config.numero("camera", "zoom_min", 0.2)
	_zoom_max = Config.numero("camera", "zoom_max", 32.0)
	_passo = Config.numero("camera", "zoom_passo", 1.15)
	_vel_teclado = Config.numero("camera", "velocidade_teclado", 900.0)
	mostrar_mapa_inteiro()


func mostrar_mapa_inteiro() -> void:
	var tela := get_viewport_rect().size
	var tamanho := DadosMapa.mundo(Vector2(DadosMapa.largura, DadosMapa.altura))
	var z := minf(tela.x / tamanho.x, tela.y / tamanho.y)
	_definir_zoom(clampf(z, _zoom_min, _zoom_max))
	position = tamanho / 2.0


## Viaja suavemente até um ponto do mapa com um zoom.
func ir_para(ponto: Vector2, novo_zoom: float, segundos := 1.2) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", ponto, segundos)
	_tween.tween_method(_definir_zoom, zoom.x, clampf(novo_zoom, _zoom_min, _zoom_max), segundos)


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton:
		var b := evento as InputEventMouseButton
		var roda := b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		if roda and b.shift_pressed and shift_roda_livre:
			return
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_aplicar_zoom(zoom.x * _passo, b.position)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_aplicar_zoom(zoom.x / _passo, b.position)
		elif b.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] \
				or (b.button_index == MOUSE_BUTTON_LEFT and esquerdo_arrasta):
			_arrastando = b.pressed
	elif evento is InputEventMouseMotion and _arrastando:
		position -= (evento as InputEventMouseMotion).relative / zoom.x
		_limitar()


func _process(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("ui_left", "ui_right") + _tecla(KEY_D) - _tecla(KEY_A),
		Input.get_axis("ui_up", "ui_down") + _tecla(KEY_S) - _tecla(KEY_W))
	if dir != Vector2.ZERO and get_viewport().gui_get_focus_owner() == null:
		position += dir.limit_length(1.0) * _vel_teclado * delta / zoom.x
		_limitar()


func _tecla(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0


# Muda o zoom mantendo parado o ponto do mapa que está sob o cursor.
func _aplicar_zoom(novo: float, ponto_tela: Vector2) -> void:
	novo = clampf(novo, _zoom_min, _zoom_max)
	if is_equal_approx(novo, zoom.x):
		return
	var centro_tela := get_viewport_rect().size / 2.0
	var ponto_mundo := position + (ponto_tela - centro_tela) / zoom.x
	_definir_zoom(novo)
	position = ponto_mundo - (ponto_tela - centro_tela) / novo
	_limitar()


func _definir_zoom(z: float) -> void:
	zoom = Vector2.ONE * z
	zoom_mudou.emit(z)


# Não deixa a câmera sair de cima do mapa.
func _limitar() -> void:
	var tamanho := DadosMapa.mundo(Vector2(DadosMapa.largura, DadosMapa.altura))
	position.x = clampf(position.x, 0.0, tamanho.x)
	position.y = clampf(position.y, 0.0, tamanho.y)
