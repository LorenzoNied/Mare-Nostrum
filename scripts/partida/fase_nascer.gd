# fase_nascer.gd — o jogador escolhe no mapa onde fundar a capital. O
# território que vai nascer ali aparece embaixo do mouse.
class_name FaseNascer
extends Node

signal local_escolhido(celula: Vector2i)

@onready var _mapa: Mapa = %Mapa
@onready var _previa: PreviaSlime = %PreviaSlime
@onready var _confirmar: ConfirmationDialog = $Confirmar

var _nome_capital := ""
var _celula := Vector2i(-1, -1)


func _ready() -> void:
	_confirmar.confirmed.connect(func() -> void: local_escolhido.emit(_celula))
	_confirmar.canceled.connect(func() -> void: _ligar(true))
	_ligar(false)


func iniciar(nome_capital: String, cor: Color) -> void:
	_nome_capital = nome_capital
	_previa.definir_cor(cor)
	_ligar(true)


func terminar() -> void:
	_ligar(false)
	_previa.hide()


## Mostra a prévia para uma célula. Onde não dá para fundar, fica só o mouse.
func mostrar_previa(c: Vector2i) -> void:
	_celula = c
	if Territorio.motivo_bloqueio(c) == "":
		_previa.perseguir(Fundacao.new(c))
	else:
		_previa.hide()


func _process(_delta: float) -> void:
	var c := _mapa.celula_sob_mouse()
	if c != _celula and DadosMapa.pronto_em_volta(c, Fundacao.alcance()):
		mostrar_previa(c)


func _unhandled_input(evento: InputEvent) -> void:
	var b := evento as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT or not b.pressed:
		return
	var c := _mapa.celula_sob_mouse()
	if Territorio.motivo_bloqueio(c) != "":
		return
	mostrar_previa(c)
	_ligar(false)
	var a := DadosMapa.amostra(c)
	_confirmar.dialog_text = "Fundar %s aqui?\n(%s, %d m de altitude)" % [
		_nome_capital, Biomas.nome(a[0]).to_lower(), DadosMapa.altitude(a)]
	_confirmar.popup_centered()


func _ligar(ligado: bool) -> void:
	set_process(ligado)
	set_process_unhandled_input(ligado)
