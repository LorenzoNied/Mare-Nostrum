# Estilo.gd — o visual dos painéis: pergaminho com moldura de madeira.
# Todos os menus usam Estilo.tema() para ficarem iguais.
class_name Estilo

const PERGAMINHO := Color("#e9d8ae")
const MADEIRA := Color("#5b3a1c")
const MADEIRA_CLARA := Color("#8a5a2b")
const TINTA := Color("#3a2410")


static func painel() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PERGAMINHO
	s.border_color = MADEIRA
	s.set_border_width_all(3)
	s.set_corner_radius_all(2)
	s.set_content_margin_all(10)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 4
	return s


static func _caixa(fundo: Color, borda: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(2)
	s.set_corner_radius_all(2)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	return s


static func tema() -> Theme:
	var t := Theme.new()
	t.set_stylebox("panel", "PanelContainer", painel())
	t.set_color("font_color", "Label", TINTA)
	t.set_font_size("font_size", "Label", 15)
	# Botões de madeira.
	t.set_stylebox("normal", "Button", _caixa(MADEIRA_CLARA, MADEIRA))
	t.set_stylebox("hover", "Button", _caixa(MADEIRA_CLARA.lightened(0.15), MADEIRA))
	t.set_stylebox("pressed", "Button", _caixa(MADEIRA, Color.BLACK))
	t.set_stylebox("disabled", "Button", _caixa(Color("#9c8b6e"), MADEIRA))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for estado in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(estado, "Button", PERGAMINHO)
	t.set_font_size("font_size", "Button", 15)
	# Campos de texto.
	t.set_stylebox("normal", "LineEdit", _caixa(Color("#f6ecd2"), MADEIRA))
	t.set_stylebox("focus", "LineEdit", _caixa(Color("#fff7e0"), MADEIRA_CLARA))
	t.set_color("font_color", "LineEdit", TINTA)
	t.set_color("caret_color", "LineEdit", TINTA)
	t.set_font_size("font_size", "LineEdit", 16)
	return t
