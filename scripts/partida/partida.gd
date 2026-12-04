# partida.gd — o "maestro": passa a partida de uma fase para a outra.
#   tela de início -> escolher onde nascer -> jogar
extends Node2D

@onready var _mapa: Mapa = %Mapa
@onready var _camera: CameraMapa = %Camera
@onready var _icones: Node2D = %Icones
@onready var _info: InfoCelula = %InfoCelula
@onready var _barra: BarraTopo = %BarraTopo
@onready var _tela_inicio: TelaInicio = %TelaInicio
@onready var _nascer: FaseNascer = %FaseNascer
@onready var _jogando: FaseJogando = %FaseJogando
@onready var _confirmar_reinicio: ConfirmationDialog = %ConfirmarReinicio

var jogador: Reino

var _nome := ""
var _capital := ""
var _cor := Color.WHITE


func _ready() -> void:
	_camera.zoom_mudou.connect(_ao_mudar_zoom)
	_ao_mudar_zoom(_camera.zoom.x)
	_tela_inicio.confirmado.connect(escolher_local)
	_nascer.local_escolhido.connect(fundar)
	_barra.reiniciar_pedido.connect(_confirmar_reinicio.popup_centered)
	_confirmar_reinicio.confirmed.connect(reiniciar)


func escolher_local(nome: String, capital: String, cor: Color) -> void:
	_nome = nome
	_capital = capital
	_cor = cor
	_camera.esquerdo_arrasta = false
	_nascer.iniciar(capital, cor)
	_info.definir_ajuda("Clique no mapa onde quer fundar %s   ·   Arrastar: botão direito   ·   Roda: zoom" % capital)


func fundar(c: Vector2i) -> void:
	_nascer.terminar()
	jogador = Territorio.criar_reino(_nome, _capital, _cor)
	Territorio.fundar(jogador, c)
	var icone := IconeCapital.new()
	_icones.add_child(icone)
	icone.configurar(jogador)
	icone.ao_mudar_zoom(_camera.zoom.x)
	_barra.mostrar(jogador)
	_camera.esquerdo_arrasta = true
	_camera.ir_para(DadosMapa.centro(c), Config.numero("camera", "zoom_ao_fundar"))
	_jogando.iniciar(jogador)
	_info.definir_ajuda("Clique em terra livre perto da fronteira: conquistar   ·   Arrastar: mover o mapa   ·   Roda: zoom")


## Apaga todos os reinos e volta para a tela de início.
func reiniciar() -> void:
	Territorio.reiniciar()
	get_tree().reload_current_scene()


func _ao_mudar_zoom(zoom: float) -> void:
	_mapa.ao_mudar_zoom(zoom)
	for icone: IconeCapital in _icones.get_children():
		icone.ao_mudar_zoom(zoom)
