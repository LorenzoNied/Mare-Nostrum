# barra_topo.gd — barra no topo da tela: reino, dinheiro, tamanho do território
# e o botão de reiniciar a partida.
class_name BarraTopo
extends CanvasLayer

## O jogador apertou o botão "Reiniciar".
signal reiniciar_pedido

var reino: Reino
var _texto: Label
var _cor: ColorRect


func _ready() -> void:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.theme = Estilo.tema()
	add_child(raiz)
	var painel := PanelContainer.new()
	painel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.position.y = 8
	raiz.add_child(painel)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	painel.add_child(linha)
	_cor = ColorRect.new()
	_cor.custom_minimum_size = Vector2(22, 22)
	_cor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_cor)
	_texto = Label.new()
	_texto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_texto)
	var botao := Button.new()
	botao.text = "Reiniciar"
	botao.focus_mode = Control.FOCUS_NONE
	botao.pressed.connect(func(): reiniciar_pedido.emit())
	linha.add_child(botao)
	visible = false
	Territorio.reinos_mudaram.connect(atualizar)


func mostrar(r: Reino) -> void:
	reino = r
	visible = true
	atualizar()


func atualizar() -> void:
	if reino == null:
		return
	_cor.color = reino.cor
	_texto.text = "%s   ·   Dinheiro: %s   ·   Território: %s km²" % [
		reino.nome, Formato.numero(reino.dinheiro), Formato.numero(reino.area_km2())]
