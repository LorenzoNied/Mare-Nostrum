# fase_jogando.gd — controles da partida: clicar em terra livre perto da
# fronteira conquista um pedacinho ali; arrastar move o mapa (câmera).
class_name FaseJogando
extends Node

const ARRASTE_MINIMO := 8.0   # pixels de tela para contar como "arrastar"

@onready var _mapa: Mapa = %Mapa
@onready var _info: InfoCelula = %InfoCelula

var _jogador: Reino
var _aperto := Vector2.INF
var _celula := Vector2i(-1, -1)
var _aviso := ""


func _ready() -> void:
	Territorio.crescimento_terminou.connect(_ao_terminar_crescimento)
	ligar(false)


func iniciar(jogador: Reino) -> void:
	_jogador = jogador
	ligar(true)


func conquistar(c: Vector2i) -> void:
	if Territorio.reino_em(c) != _jogador:
		_aviso = Territorio.expandir(_jogador, c)
	_descrever(c)


func _process(_delta: float) -> void:
	var c := _mapa.celula_sob_mouse()
	if c != _celula:
		_descrever(c)


func _unhandled_input(evento: InputEvent) -> void:
	var b := evento as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return
	if b.pressed:
		_aperto = b.position
		return
	if b.position.distance_to(_aperto) <= ARRASTE_MINIMO:
		conquistar(_mapa.celula_sob_mouse())
	_aperto = Vector2.INF


func _ao_terminar_crescimento(cr: Crescimento) -> void:
	if cr.estado == Crescimento.Fim.SEM_OURO:
		_aviso = "Parou: ouro insuficiente!"
	elif cr.conquistadas == 0:
		_aviso = "Não há terra livre para crescer aqui."
	_descrever(_celula)


func _descrever(c: Vector2i) -> void:
	_celula = c
	var linhas: Array[String] = []
	if Territorio.motivo_bloqueio(c, false) == "":
		var n := int(Config.numero("expansao", "clique_celulas"))
		var preco := Territorio.preco_celula(DadosMapa.amostra(c, false)[0], _jogador)
		linhas.append("Clique: conquistar ~%d células (~%s)" % [n, Formato.numero(preco * n)])
	if _aviso != "":
		linhas.append(_aviso)
	_info.texto_extra = "\n".join(linhas)


## Liga ou desliga os cliques no mapa (desligado enquanto põe uma plaquinha).
func ligar(ligado: bool) -> void:
	set_process(ligado)
	set_process_unhandled_input(ligado)
