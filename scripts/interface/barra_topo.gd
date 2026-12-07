# barra_topo.gd — barra no topo da tela, com as peças do Kit: o nome do
# reino numa faixa da cor dele; ouro (com o imposto por dia), população,
# comida, território e dia (com o relógio da virada), cada um numa
# plaquinha com ícone; depois a velocidade do tempo e os botões de fundar
# povoado, debug e reiniciar.
class_name BarraTopo
extends CanvasLayer

signal reiniciar_pedido
signal fundar_povoado_pedido
## Só aparece quando o jogo roda em modo de teste.
signal debug_pedido

var reino: Reino
var _nome: Label
var _ouro: Label
var _populacao: Label
var _comida: Label
var _territorio: Label
var _dia: Label
var _faixa := PanelContainer.new()
var _velocidades: Array[Button] = []


func _ready() -> void:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.theme = Estilo.tema()
	add_child(raiz)
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", Kit.caixa("moldura_barra"))
	painel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.position.y = 8
	raiz.add_child(painel)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	painel.add_child(linha)
	_nome = Estilo.titulo("")
	_nome.add_theme_font_size_override("font_size", 18)
	_nome.add_theme_color_override("font_color", Color("#f6e2b0"))
	_nome.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_nome.add_theme_constant_override("outline_size", 4)
	_faixa.add_child(_nome)
	_faixa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_faixa)
	_ouro = _recurso(linha, "recurso_denario", "Ouro do reino (denários) e quanto entra por dia de impostos (pago na virada do dia)")
	_populacao = _recurso(linha, "recurso_populacao", "População de todas as cidades")
	_comida = _recurso(linha, "recurso_comida", "Pontos de comida em estoque (1 ponto alimenta 50 pessoas por dia)")
	_territorio = Label.new()
	_territorio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_territorio.tooltip_text = "Território do reino"
	_territorio.mouse_filter = Control.MOUSE_FILTER_STOP
	linha.add_child(_plaquinha(_territorio))
	_dia = _recurso(linha, "recurso_dia", "Dia do jogo e tempo até a virada")
	linha.add_child(VSeparator.new())
	for v in Tempo.VELOCIDADES:
		var b := Kit.vestir_botao(Estilo.botao("II" if v == 0 else "%dx" % v, Tempo.definir_velocidade.bind(v)))
		b.toggle_mode = true
		_velocidades.append(b)
		linha.add_child(b)
	linha.add_child(Kit.vestir_botao(Estilo.botao("Fundar povoado", func() -> void: fundar_povoado_pedido.emit())))
	if OS.is_debug_build():
		linha.add_child(Kit.vestir_botao(Estilo.botao("Debug", func() -> void: debug_pedido.emit())))
	linha.add_child(Kit.vestir_botao(Estilo.botao("Reiniciar", func() -> void: reiniciar_pedido.emit())))
	visible = false
	Territorio.reinos_mudaram.connect(atualizar)
	Tempo.dia_passou.connect(func(_d: int) -> void: atualizar())
	Tempo.velocidade_mudou.connect(atualizar)
	Cidades.mudaram.connect(atualizar)


func mostrar(r: Reino) -> void:
	reino = r
	visible = true
	_faixa.add_theme_stylebox_override("panel", Kit.faixa(reino.cor, "faixa_nome"))
	_nome.text = reino.nome
	atualizar()


func atualizar() -> void:
	if reino == null:
		return
	var cidades := Cidades.do_reino(reino)
	_ouro.text = "%s  +%s/dia" % [Formato.numero(reino.ouro), Formato.numero(Impostos.do_reino(cidades))]
	var gente := 0
	var comida := 0.0
	for c in cidades:
		gente += c.habitantes()
		comida += c.estoque.pontos_de_comida()
	_populacao.text = Formato.numero(gente)
	_comida.text = Formato.numero(floorf(comida))
	_territorio.text = "%s km²" % Formato.numero(reino.area_km2())
	for k in _velocidades.size():
		_velocidades[k].set_pressed_no_signal(Tempo.VELOCIDADES[k] == Tempo.velocidade)


func _process(_delta: float) -> void:
	if visible:
		_dia.text = "Dia %d · %d s" % [Tempo.dia, ceili(Tempo.falta_para_virar())]


func _recurso(linha: HBoxContainer, icone: String, dica: String) -> Label:
	var peca := Pecas.recurso(icone, dica)
	linha.add_child(_plaquinha(peca[0]))
	return peca[1]


# Põe o controle numa plaquinha escura do Kit.
func _plaquinha(dentro: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.caixa("cartao_pequeno"))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.tooltip_text = dentro.tooltip_text
	p.add_child(dentro)
	return p
