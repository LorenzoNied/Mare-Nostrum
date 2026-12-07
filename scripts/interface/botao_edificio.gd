# botao_edificio.gd — um edifício na grade das abas Construir e Construções:
# o ícone num nicho, com o nível num canto e um ponto de estado no outro.
# Passar o mouse mostra a ficha ao lado do painel (FichaAoLado), montada só
# na hora por "ficha".
class_name BotaoEdificio
extends Button

const LADO := 62

var _ficha: Callable   # () -> Control


## "apagado" = escurece o ícone (falta algo para construir).
static func criar(icone: String, ficha: Callable, apagado := false) -> BotaoEdificio:
	var b := BotaoEdificio.new()
	b._ficha = ficha
	Kit.vestir_nicho(b)
	b.custom_minimum_size = Vector2(LADO, LADO)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_entered.connect(func() -> void: FichaAoLado.mostrar(b, b._ficha.call()))
	b.mouse_exited.connect(FichaAoLado.esconder)
	b.tree_exiting.connect(FichaAoLado.esconder)
	var imagem := Icones.criar(icone, LADO - 14)
	imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if apagado:
		imagem.modulate = Color(0.42, 0.42, 0.42, 0.9)
	imagem.position = Vector2(7, 7)
	imagem.size = Vector2(LADO - 14, LADO - 14)
	b.add_child(imagem)
	return b


## Nível em algarismo romano num selo escuro no canto de cima.
func marcar_nivel(texto: String) -> void:
	var selo := PanelContainer.new()
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.08, 0.06, 0.04, 0.88)
	fundo.border_color = Estilo.OURO
	fundo.set_border_width_all(1)
	fundo.set_corner_radius_all(9)
	fundo.content_margin_left = 5
	fundo.content_margin_right = 5
	selo.add_theme_stylebox_override("panel", fundo)
	selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selo.position = Vector2(2, 2)
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", Estilo.fonte_titulo())
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Estilo.OURO)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selo.add_child(l)
	add_child(selo)


## Ponto colorido no canto de baixo (verde, amarelo, vermelho, cinza).
func marcar_estado(cor: Color) -> void:
	var ponto := Control.new()
	ponto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ponto.position = Vector2(LADO - 16, LADO - 16)
	ponto.size = Vector2(10, 10)
	ponto.draw.connect(func() -> void:
		ponto.draw_circle(Vector2(5, 5), 5.5, Color.BLACK)
		ponto.draw_circle(Vector2(5, 5), 4.0, cor))
	add_child(ponto)

