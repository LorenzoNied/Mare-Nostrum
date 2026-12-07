# estilo.gd — o visual dos painéis: pedra escura com moldura de bronze,
# títulos em Cinzel (letras romanas) e textos em EB Garamond, no jeito dos
# jogos históricos de grande estratégia. Todos os menus usam Estilo.tema().
class_name Estilo

const FUNDO := Color("#1d1a16")
const FUNDO_CLARO := Color("#2b261f")
const BRONZE := Color("#9a7536")
const OURO := Color("#d8b46a")
const CREME := Color("#eadcbc")
const SUAVE := Color("#a8997c")
const ALERTA := Color("#d9694f")
const BOM := Color("#9cc26a")

const FONTE_TITULO := "res://assets/fontes/Cinzel.ttf"
const FONTE_TEXTO := "res://assets/fontes/EBGaramond.ttf"

static var _tema: Theme
static var _titulo: Font
static var _texto: Font


## Fonte dos títulos (Cinzel em negrito).
static func fonte_titulo() -> Font:
	if _titulo == null:
		var v := FontVariation.new()
		v.base_font = load(FONTE_TITULO)
		v.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 700 }
		_titulo = v
	return _titulo


static func fonte_texto() -> Font:
	if _texto == null:
		var v := FontVariation.new()
		v.base_font = load(FONTE_TEXTO)
		v.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 500 }
		_texto = v
	return _texto


static func painel() -> StyleBoxFlat:
	var s := _caixa(Color(FUNDO, 0.97), BRONZE, 2)
	s.set_content_margin_all(12)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 8
	return s


static func _caixa(fundo: Color, borda: Color, largura := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(largura)
	s.set_corner_radius_all(3)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


## Cria um painel num canto da tela; devolve a coluna de dentro.
static func painel_na_tela(camada: CanvasLayer, canto: Control.LayoutPreset) -> VBoxContainer:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.theme = tema()
	camada.add_child(raiz)
	var painel := PanelContainer.new()
	raiz.add_child(painel)
	painel.set_anchors_and_offsets_preset(canto, Control.PRESET_MODE_MINSIZE, 12)
	painel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if painel.anchor_left == 1.0 else Control.GROW_DIRECTION_END
	painel.grow_vertical = Control.GROW_DIRECTION_BOTH if painel.anchor_top == 0.5 else Control.GROW_DIRECTION_END
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	painel.add_child(coluna)
	return coluna


## Texto de título dos painéis (dourado, em Cinzel).
static func titulo(texto: String) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", fonte_titulo())
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", OURO)
	return l


## Cabeçalho pequeno de seção (ex.: grupo do menu Construir).
static func secao(texto: String) -> Label:
	var l := titulo(texto)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", BRONZE.lightened(0.25))
	return l


## Um botão que chama "acao" ao ser apertado.
static func botao(texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(acao)
	return b


## Botão de liga/desliga (fica dourado quando ligado). Usado no lugar da
## caixa de marcar, que some no fundo escuro.
static func alternador(texto: String) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b


## Texto que quebra linha sozinho, com a largura dada.
static func texto(conteudo: String, largura: int) -> Label:
	var l := Label.new()
	l.text = conteudo
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = largura
	return l


## Texto de aviso (o que falta, o que deu errado), em vermelho claro.
static func aviso(conteudo: String, largura: int) -> Label:
	var l := texto(conteudo, largura)
	l.add_theme_color_override("font_color", ALERTA)
	return l


## Nomes no mapa: texto claro com contorno, num fundo escuro discreto.
static func tema_mapa() -> Theme:
	var t := Theme.new()
	t.default_font = fonte_texto()
	for estado in ["normal", "hover", "pressed"]:
		var s := _caixa(Color(0.08, 0.06, 0.04, 0.5 if estado == "normal" else 0.75), Color(0, 0, 0, 0), 0)
		s.set_content_margin_all(2)
		s.content_margin_left = 6
		s.content_margin_right = 6
		t.set_stylebox(estado, "Button", s)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for estado in ["font_color", "font_hover_color", "font_pressed_color"]:
		t.set_color(estado, "Button", Color("#fff7e0"))
	t.set_color("font_outline_color", "Button", Color("#1a1008"))
	t.set_constant("outline_size", "Button", 4)
	t.set_font_size("font_size", "Button", 16)
	return t


static func tema() -> Theme:
	if _tema != null:
		return _tema
	var t := Theme.new()
	t.default_font = fonte_texto()
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", painel())
	t.set_stylebox("panel", "Panel", painel())
	t.set_color("font_color", "Label", CREME)
	# Botões de bronze.
	t.set_stylebox("normal", "Button", _caixa(FUNDO_CLARO, BRONZE))
	t.set_stylebox("hover", "Button", _caixa(FUNDO_CLARO.lightened(0.08), OURO))
	t.set_stylebox("pressed", "Button", _caixa(Color("#4a3a20"), OURO))
	t.set_stylebox("disabled", "Button", _caixa(FUNDO, Color("#4d4130")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", fonte_titulo())
	t.set_font_size("font_size", "Button", 13)
	for estado in ["font_color", "font_focus_color"]:
		t.set_color(estado, "Button", CREME)
	for estado in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(estado, "Button", OURO)
	t.set_color("font_disabled_color", "Button", SUAVE.darkened(0.3))
	t.set_font("font", "OptionButton", fonte_texto())
	t.set_font_size("font_size", "OptionButton", 15)
	# Listas, menus e dicas.
	var lista := _caixa(Color("#171411"), Color("#4d4130"))
	t.set_stylebox("panel", "ItemList", lista)
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_color("font_color", "ItemList", CREME)
	t.set_color("font_selected_color", "ItemList", OURO)
	t.set_stylebox("selected", "ItemList", _caixa(Color("#3a2f1e"), BRONZE))
	t.set_stylebox("selected_focus", "ItemList", _caixa(Color("#3a2f1e"), OURO))
	t.set_stylebox("panel", "PopupMenu", painel())
	t.set_stylebox("hover", "PopupMenu", _caixa(Color("#3a2f1e"), BRONZE))
	t.set_color("font_color", "PopupMenu", CREME)
	t.set_color("font_hover_color", "PopupMenu", OURO)
	t.set_stylebox("panel", "TooltipPanel", painel())
	t.set_color("font_color", "TooltipLabel", CREME)
	t.set_font_size("font_size", "TooltipLabel", 15)
	var linha := StyleBoxLine.new()
	linha.color = Color(BRONZE, 0.45)
	linha.thickness = 1
	t.set_stylebox("separator", "HSeparator", linha)
	t.set_stylebox("scroll", "VScrollBar", _caixa(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0))
	for estado in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(estado, "VScrollBar", _caixa(BRONZE if estado == "grabber" else OURO, Color(0, 0, 0, 0), 0))
	# Campos de texto.
	t.set_stylebox("normal", "LineEdit", _caixa(Color("#171411"), BRONZE))
	t.set_stylebox("focus", "LineEdit", _caixa(Color("#171411"), OURO))
	t.set_color("font_color", "LineEdit", CREME)
	t.set_color("caret_color", "LineEdit", OURO)
	t.set_font_size("font_size", "LineEdit", 17)
	_tema = t
	return t


## Um cartão (caixa um pouco mais clara) com uma coluna dentro.
static func cartao() -> Array:
	var p := PanelContainer.new()
	var s := _caixa(Color("#25211b"), Color("#3d3426"))
	s.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", s)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 4)
	p.add_child(coluna)
	return [p, coluna]
