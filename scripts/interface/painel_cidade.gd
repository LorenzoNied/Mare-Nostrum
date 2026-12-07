# painel_cidade.gd — o painel de uma cidade, no canto de baixo à direita, com as peças
# desenhadas do Kit. Em cima, a faixa na cor do reino (selo com a categoria
# em algarismo romano, nome, alfinete e o botão de fechar) e o TopoCidade
# (medalhões, barras e produção). Embaixo, à esquerda, o ResumoCidade; à
# direita, as abas Construir, Construções, Armazém e Rotas (comboios).
# Arrasta pela faixa; ao abrir de novo, volta para o canto. Fixado, não fecha
# ao abrir outro menu (PaineisCidade abre outro painel para outra cidade).
class_name PainelCidade
extends CanvasLayer

const TAMANHO := Vector2(980, 680)
const MARGEM := 12   # distância da borda da tela

var cidade: Cidade
var fixado := false

var _raiz := Control.new()
var _painel := PanelContainer.new()
var _alfinete: BaseButton
var _faixa := PanelContainer.new()
var _selo := Label.new()   # algarismo da categoria, dentro do medalhão
var _nome := Estilo.titulo("")
var _subtitulo := Label.new()
var _topo := TopoCidade.new()
var _resumo := ResumoCidade.new()
var _construir := AbaConstruir.new()
var _construcoes := AbaConstrucoes.new()
var _armazem := AbaArmazem.new()
var _rotas := AbaRotas.new()
var _abas: Array[Button] = []
var _conteudos: Array[Control] = []
var _atualizacao := Adiado.new(_atualizar)   # um refazer por quadro, por mais sinais que cheguem


func _ready() -> void:
	_raiz.name = "Raiz"
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.theme = Estilo.tema()
	add_child(_raiz)
	_painel.add_theme_stylebox_override("panel", Kit.moldura_aberta())
	_painel.custom_minimum_size = TAMANHO
	_painel.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			trazer_para_frente())
	_raiz.add_child(_painel)
	var tudo := VBoxContainer.new()
	tudo.add_theme_constant_override("separation", 0)
	_painel.add_child(tudo)
	tudo.add_child(_montar_faixa())
	var corpo := Kit.corpo()
	tudo.add_child(corpo)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	corpo.add_child(coluna)
	coluna.add_child(_topo)
	coluna.add_child(Kit.divisoria(int(TAMANHO.x) - 40))
	var baixo := HBoxContainer.new()
	baixo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	baixo.add_theme_constant_override("separation", 14)
	baixo.add_child(_resumo)
	baixo.add_child(VSeparator.new())
	baixo.add_child(_montar_abas())
	coluna.add_child(baixo)
	visible = false
	Cidades.mudaram.connect(_atualizacao.pedir)
	Rotas.mudaram.connect(_atualizacao.pedir)


## Mostra a cidade no canto de baixo à direita, na frente dos outros.
func mostrar(c: Cidade) -> void:
	if c != cidade:
		JanelaSolta.fechar_do_dono(self)
	cidade = c
	visible = true
	_painel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, MARGEM)
	_painel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	trazer_para_frente()
	_atualizar()


## Fecha o painel e as janelas dele sem alfinete; ele deixa de estar fixado.
func fechar() -> void:
	hide()
	JanelaSolta.fechar_do_dono(self)
	_alfinete.set_pressed_no_signal(false)
	_alfinete.toggled.emit(false)


func trazer_para_frente() -> void:
	layer = JanelaSolta.proxima_camada()


## Onde o painel está na tela (as janelas soltas abrem ao lado).
func retangulo() -> Rect2:
	return _painel.get_global_rect()


func _unhandled_input(evento: InputEvent) -> void:
	if visible and not fixado and evento.is_action_pressed("ui_cancel"):
		fechar()
		get_viewport().set_input_as_handled()


func _atualizar() -> void:
	if not visible or cidade == null:
		return
	Trabalho.distribuir(cidade)
	_faixa.add_theme_stylebox_override("panel", Kit.faixa(cidade.reino.cor))
	_selo.text = Evolucao.romano(cidade.nivel())
	_selo.tooltip_text = "Categoria da cidade: %s (%d de %d)" % [cidade.categoria(), cidade.nivel(), Cidade.CATEGORIAS.size()]
	_nome.text = cidade.nome
	_subtitulo.text = cidade.titulo()
	_topo.mostrar(cidade)
	_resumo.mostrar(cidade)
	for aba in _conteudos:   # só a aba à vista; as outras se montam ao abrir
		if aba.visible:
			aba.call("mostrar", cidade)


func _montar_faixa() -> PanelContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	var medalhao := Control.new()
	medalhao.custom_minimum_size = Vector2(52, 52)
	medalhao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medalhao.draw.connect(func() -> void:
		medalhao.draw_circle(Vector2(26, 26), 23, Color("#1d1712"))
		var aro := Kit.textura("medalhao", Vector2i(52, 52))
		if aro:
			medalhao.draw_texture_rect(aro, Rect2(0, 0, 52, 52), false))
	_selo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_selo.mouse_filter = Control.MOUSE_FILTER_STOP
	_selo.add_theme_font_override("font", Estilo.fonte_titulo())
	_selo.add_theme_font_size_override("font_size", 19)
	_selo.add_theme_color_override("font_color", Estilo.OURO)
	medalhao.add_child(_selo)
	linha.add_child(medalhao)
	var nomes := VBoxContainer.new()
	nomes.add_theme_constant_override("separation", -4)
	nomes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nome.add_theme_font_size_override("font_size", 28)
	_nome.add_theme_color_override("font_color", Color("#f6e2b0"))
	_nome.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_nome.add_theme_constant_override("outline_size", 4)
	nomes.add_child(_nome)
	_subtitulo.add_theme_color_override("font_color", Color("#ecd3a8"))
	_subtitulo.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	_subtitulo.add_theme_constant_override("outline_size", 3)
	nomes.add_child(_subtitulo)
	linha.add_child(nomes)
	_alfinete = Kit.botao_alfinete(func(v: bool) -> void: fixado = v)
	linha.add_child(_alfinete)
	linha.add_child(Kit.botao_fechar(fechar))
	_faixa.add_child(linha)
	Arrasto.ligar(_faixa, _painel)
	return _faixa


func _montar_abas() -> VBoxContainer:
	var lado := VBoxContainer.new()
	lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lado.add_theme_constant_override("separation", 6)
	var fileira := HBoxContainer.new()
	fileira.add_theme_constant_override("separation", 4)
	var grupo := ButtonGroup.new()
	var conteudos: Array[Control] = [_construir, _construcoes, _armazem, _rotas]
	_conteudos = conteudos
	for k in conteudos.size():
		var b := Kit.vestir_aba(Button.new())
		b.text = ["Construir", "Construções", "Armazém", "Rotas"][k]
		b.icon = Icones.textura(["tijolos", "ferramentas", "edificio_deposito", "edificio_mercado"][k])
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 22)
		b.toggle_mode = true
		b.button_group = grupo
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = k == 0
		b.pressed.connect(func() -> void:
			for j in conteudos.size():
				conteudos[j].visible = j == k
			if cidade:
				conteudos[k].call("mostrar", cidade))
		_abas.append(b)
		fileira.add_child(b)
	lado.add_child(fileira)
	for k in conteudos.size():
		conteudos[k].size_flags_vertical = Control.SIZE_EXPAND_FILL
		conteudos[k].visible = k == 0
		lado.add_child(conteudos[k])
	return lado


## Abre a aba (0 Construir, 1 Construções, 2 Armazém, 3 Rotas) — usado nas fotos.
func abrir_aba(k: int) -> void:
	_abas[k].button_pressed = true
	_abas[k].pressed.emit()
