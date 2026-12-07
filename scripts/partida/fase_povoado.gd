# fase_povoado.gd — o jogador escolhe onde pôr a plaquinha de um povoado novo.
# A plaquinha segue o mouse dentro do reino e fica vermelha onde está perto
# demais de outro povoado. Clique: dá o nome. Botão direito ou Esc: desiste.
class_name FasePovoado
extends Node

## Acabou (com ou sem plaquinha nova).
signal terminou

const ARRASTE_MINIMO := 8.0   # pixels de tela para contar como "arrastar"

@onready var _mapa: Mapa = %Mapa
@onready var _icones: IconesMapa = %Icones
@onready var _info: InfoCelula = %InfoCelula

var _jogador: Reino
var _previa: IconeCidade
var _celula := Vector2i(-1, -1)
var _aperto := Vector2.INF
var _dialogo := ConfirmationDialog.new()
var _nome := LineEdit.new()


func _ready() -> void:
	_dialogo.title = "Nova plaquinha"
	_dialogo.ok_button_text = "Pôr a plaquinha"
	_dialogo.cancel_button_text = "Escolher outro lugar"
	_nome.placeholder_text = "Nome do povoado"
	_dialogo.add_child(_nome)
	_dialogo.register_text_enter(_nome)
	_dialogo.confirmed.connect(_planejar)
	_dialogo.canceled.connect(func() -> void: _ligar(true))
	add_child(_dialogo)
	_ligar(false)


func iniciar(jogador: Reino) -> void:
	_jogador = jogador
	_previa = _icones.criar_icone()
	_previa.mostrar_previa(jogador.cor)
	_previa.hide()
	_info.definir_ajuda("Clique dentro do seu reino para pôr a plaquinha   ·   Botão direito ou Esc: desistir")
	_ligar(true)


func _process(_delta: float) -> void:
	var c := _mapa.celula_sob_mouse()
	if c == _celula:
		return
	_celula = c
	var motivo := Cidades.motivo_local(_jogador, c)
	_previa.visible = motivo != "fora"   # fora do reino, fica só o mouse
	_previa.position = DadosMapa.centro(c)
	_previa.invalido = motivo != ""
	_info.texto_extra = "" if motivo == "fora" else (motivo if motivo != "" else "Clique para pôr a plaquinha aqui")


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		_terminar()
		return
	var b := evento as InputEventMouseButton
	if b == null:
		return
	if b.button_index == MOUSE_BUTTON_RIGHT and b.pressed:
		_terminar()
	elif b.button_index == MOUSE_BUTTON_LEFT and b.pressed:
		_aperto = b.position
	elif b.button_index == MOUSE_BUTTON_LEFT and b.position.distance_to(_aperto) <= ARRASTE_MINIMO:
		if Cidades.motivo_local(_jogador, _celula) == "":
			_ligar(false)
			_nome.text = ""
			_dialogo.popup_centered(Vector2i(360, 0))
			_nome.grab_focus()


func _planejar() -> void:
	var nome := _nome.text.strip_edges()
	Cidades.planejar(_jogador, nome if nome != "" else "Povoado %d" % (Cidades.plaquinhas.size() + 1), _celula)
	_terminar()


func _terminar() -> void:
	_ligar(false)
	_dialogo.hide()
	_info.texto_extra = ""
	if _previa:
		_previa.queue_free()
		_previa = null
	terminou.emit()


func _ligar(ligado: bool) -> void:
	set_process(ligado)
	set_process_unhandled_input(ligado)
