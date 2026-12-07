# partida.gd — o "maestro": passa a partida de uma fase para a outra e liga
# os painéis às regras.
#   tela de início -> escolher onde nascer -> jogar (e pôr plaquinhas)
extends Node2D

@onready var _mapa: Mapa = %Mapa
@onready var _limite: LimiteAlcance = %LimiteAlcance
@onready var _camera: CameraMapa = %Camera
@onready var _icones: IconesMapa = %Icones
@onready var _info: InfoCelula = %InfoCelula
@onready var _barra: BarraTopo = %BarraTopo
@onready var _tela_inicio: TelaInicio = %TelaInicio
@onready var _nascer: FaseNascer = %FaseNascer
@onready var _jogando: FaseJogando = %FaseJogando
@onready var _povoado: FasePovoado = %FasePovoado
@onready var _paineis: PaineisCidade = %PaineisCidade
@onready var _painel_fundacao: PainelFundacao = %PainelFundacao
@onready var _debug: PainelDebug = %PainelDebug
@onready var _confirmar_reinicio: ConfirmationDialog = %ConfirmarReinicio

const AJUDA_JOGANDO := "Clique em terra livre perto da fronteira: conquistar   ·   Arrastar: mover o mapa   ·   Roda: zoom"

var jogador: Reino

var _nome := ""
var _capital := ""
var _cor := Color.WHITE
var _rotas := RotasNoMapa.new()
var _riqueza := RiquezaNoMapa.new()
var _regioes := RegioesNoMapa.new()
var _nomes_reinos := NomesReinos.new()


func _ready() -> void:
	add_child(_rotas)
	add_child(_riqueza)
	add_child(_regioes)
	add_child(_nomes_reinos)
	_camera.zoom_mudou.connect(_ao_mudar_zoom)
	_ao_mudar_zoom(_camera.zoom.x)
	_tela_inicio.confirmado.connect(escolher_local)
	_nascer.local_escolhido.connect(fundar)
	_barra.reiniciar_pedido.connect(_confirmar_reinicio.popup_centered)
	_barra.fundar_povoado_pedido.connect(por_plaquinha)
	_barra.debug_pedido.connect(_debug.alternar)
	_confirmar_reinicio.confirmed.connect(reiniciar)
	_povoado.terminou.connect(_voltar_a_jogar)
	_icones.cidade_clicada.connect(func(c: Cidade) -> void: _painel_fundacao.hide(); _paineis.mostrar(c))
	_icones.plaquinha_clicada.connect(func(p: Plaquinha) -> void: _paineis.fechar_soltos(); _painel_fundacao.mostrar(p))
	_debug.divisas_mudaram.connect(func(v: bool) -> void: _mapa.mostrar_divisas(v); _limite.visible = v)
	_debug.riqueza_mudou.connect(_riqueza.mostrar)
	_debug.regioes_mudaram.connect(_regioes.mostrar)
	_debug.caminhos_mudaram.connect(func(v: bool) -> void: _rotas.mostrar_caminhos = v; _rotas.queue_redraw())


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
	_limite.reino = jogador
	_debug.reino = jogador
	Territorio.fundar(jogador, c)
	Tempo.reiniciar()
	Cidades.criar_capital(jogador)
	_barra.mostrar(jogador)
	_camera.esquerdo_arrasta = true
	_camera.ir_para(DadosMapa.centro(c), Config.numero("camera", "zoom_ao_fundar"))
	_jogando.iniciar(jogador)
	_info.definir_ajuda(AJUDA_JOGANDO)


## Começa a escolher o lugar de um povoado novo.
func por_plaquinha() -> void:
	_paineis.fechar_soltos()
	_jogando.ligar(false)
	_povoado.iniciar(jogador)


## Apaga todos os reinos e cidades e volta para a tela de início.
func reiniciar() -> void:
	Territorio.reiniciar()
	Cidades.reiniciar()
	Rotas.reiniciar()
	Tempo.reiniciar()
	get_tree().reload_current_scene()


func _voltar_a_jogar() -> void:
	_jogando.ligar(true)
	_info.definir_ajuda(AJUDA_JOGANDO)


func _ao_mudar_zoom(zoom: float) -> void:
	_mapa.ao_mudar_zoom(zoom)
	_icones.ao_mudar_zoom(zoom)
	_rotas.ao_mudar_zoom(zoom)
	_regioes.ao_mudar_zoom(zoom)
	_nomes_reinos.ao_mudar_zoom(zoom, _mapa.cartolina)
