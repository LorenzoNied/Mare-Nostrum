# tela_inicio.gd — janela de começo de partida: nome do reino, nome da
# capital e cor. Ao confirmar, avisa o jogo para escolher o local no mapa.
class_name TelaInicio
extends CanvasLayer

signal confirmado(nome_reino: String, nome_capital: String, cor: Color)

var _nome: LineEdit
var _capital: LineEdit
var _cor_escolhida := Color.WHITE
var _botoes_cor: Array[Button] = []
var _aviso: Label


func _ready() -> void:
	layer = 10
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.45)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.theme = Estilo.tema()
	add_child(fundo)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.add_child(centro)
	var painel := PanelContainer.new()
	painel.custom_minimum_size = Vector2(440, 0)
	centro.add_child(painel)
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 10)
	painel.add_child(caixa)

	var titulo := Label.new()
	titulo.text = "Mare Nostrum"
	titulo.add_theme_font_size_override("font_size", 30)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(titulo)
	var sub := Label.new()
	sub.text = "Funde o seu reino às margens do Mediterrâneo"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(sub)

	_nome = _campo(caixa, "Nome do reino", "Reino da Aurora")
	_capital = _campo(caixa, "Nome da capital", "Aurélia")

	var rot_cor := Label.new()
	rot_cor.text = "Cor do reino"
	caixa.add_child(rot_cor)
	var linha_cores := HBoxContainer.new()
	linha_cores.add_theme_constant_override("separation", 6)
	caixa.add_child(linha_cores)
	for k in range(1, 9):
		var cor := Config.cor("reino_%d" % k)
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 34)
		b.toggle_mode = true
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = cor
		estilo.set_border_width_all(2)
		estilo.border_color = Estilo.MADEIRA
		var marcado := estilo.duplicate() as StyleBoxFlat
		marcado.set_border_width_all(5)
		marcado.border_color = Color.WHITE
		b.add_theme_stylebox_override("normal", estilo)
		b.add_theme_stylebox_override("hover", estilo)
		b.add_theme_stylebox_override("pressed", marcado)
		b.add_theme_stylebox_override("hover_pressed", marcado)
		b.pressed.connect(_escolher_cor.bind(b, cor))
		linha_cores.add_child(b)
		_botoes_cor.append(b)
	_escolher_cor(_botoes_cor[0], Config.cor("reino_1"))

	_aviso = Label.new()
	_aviso.add_theme_color_override("font_color", Color("#a3201a"))
	caixa.add_child(_aviso)
	var ok := Button.new()
	ok.text = "Escolher onde nascer  ▸"
	ok.custom_minimum_size.y = 40
	ok.pressed.connect(_confirmar)
	caixa.add_child(ok)


func _campo(caixa: VBoxContainer, rotulo: String, padrao: String) -> LineEdit:
	var r := Label.new()
	r.text = rotulo
	caixa.add_child(r)
	var e := LineEdit.new()
	e.text = padrao
	e.max_length = 30
	caixa.add_child(e)
	return e


func _escolher_cor(botao: Button, cor: Color) -> void:
	_cor_escolhida = cor
	for b in _botoes_cor:
		b.set_pressed_no_signal(b == botao)


func _confirmar() -> void:
	var nome := _nome.text.strip_edges()
	var capital := _capital.text.strip_edges()
	if nome == "" or capital == "":
		_aviso.text = "Dê um nome ao reino e à capital."
		return
	hide()
	confirmado.emit(nome, capital, _cor_escolhida)
