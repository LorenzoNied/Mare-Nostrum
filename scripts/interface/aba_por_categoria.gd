# aba_por_categoria.gd — base das abas Construir e Construções: um botão
# com o ícone de cada categoria (Matéria-prima, Fazendas, ..., Armazéns; o
# nome aparece ao passar o mouse; Construções começa com "Todas", escrito),
# quebrando linha quando não cabem, e embaixo a grade de ícones
# (BotaoEdificio), com rolagem; entre os dois, o espaço urbano
# (LinhaEspaco). A grade só é refeita quando o que ela mostra mudou
# (_assinatura).
class_name AbaPorCategoria
extends VBoxContainer

const ALTURA_BOTAO := 40
const LARGURA_ICONE := 46

var _cidade: Cidade
var _escolhida := 0          # índice em _categorias()
var _botoes: Array[Button] = []
var _rolagem := ScrollContainer.new()
var _lista := HFlowContainer.new()   # a grade de ícones
var _mostrada := ""                  # assinatura do que a grade mostra agora
var _espaco := LinhaEspaco.new()


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var fileira := HFlowContainer.new()
	fileira.add_theme_constant_override("h_separation", 3)
	fileira.add_theme_constant_override("v_separation", 3)
	var grupo := ButtonGroup.new()
	var cats := _categorias()
	for k in cats.size():
		var b := Kit.vestir_nicho(Button.new(), 10)
		b.toggle_mode = true
		b.button_group = grupo
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = ALTURA_BOTAO
		b.add_theme_font_override("font", Estilo.fonte_texto())
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_constant_override("icon_max_width", 28)
		if cats[k][1] != "":
			b.icon = Icones.textura(cats[k][1])
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size.x = LARGURA_ICONE
		b.button_pressed = k == 0
		b.pressed.connect(func() -> void: _escolhida = k; mostrar(_cidade))
		_botoes.append(b)
		fileira.add_child(b)
	add_child(fileira)
	add_child(_espaco)
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("h_separation", 4)
	_lista.add_theme_constant_override("v_separation", 4)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rolagem.add_child(_lista)
	add_child(_rolagem)


func mostrar(c: Cidade) -> void:
	_cidade = c
	if c == null or not is_node_ready():
		return
	_espaco.mostrar(c)
	var cats := _categorias()
	for k in cats.size():
		var titulo := _titulo_da_categoria(c, cats[k])
		_botoes[k].tooltip_text = titulo
		_botoes[k].text = titulo if cats[k][1] == "" else ""
	var assinatura := "%d|%d|%s" % [c.get_instance_id(), _escolhida, _assinatura(c, cats[_escolhida])]
	if assinatura == _mostrada:
		return
	_mostrada = assinatura
	for filho in _lista.get_children():
		filho.queue_free()
	_preencher(c, cats[_escolhida])
	if _lista.get_child_count() == 0:
		_lista.add_child(Pecas.dica(_vazio()))


# --- Para as abas filhas -------------------------------------------------

## [[nome, ícone, grupos], ...]; ícone "" = botão com texto.
func _categorias() -> Array:
	return Catalogo.categorias()


func _titulo_da_categoria(_c: Cidade, categoria: Array) -> String:
	return categoria[0]


## Um texto que muda sempre que a grade mudaria; igual = não refaz.
func _assinatura(_c: Cidade, _categoria: Array) -> String:
	return ""


func _preencher(_c: Cidade, _categoria: Array) -> void:
	pass


func _vazio() -> String:
	return ""
