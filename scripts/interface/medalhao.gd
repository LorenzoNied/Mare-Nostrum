# medalhao.gd — um indicador redondo do painel da cidade: o aro de bronze
# (peça do Kit), um anel colorido que enche de 0 a 1, o ícone no meio e,
# embaixo, o valor e o nome. "Apagado" = ainda não usado no jogo (em breve).
class_name Medalhao
extends VBoxContainer

const LADO := 66

var _roda := Control.new()
var _valor := Label.new()
var _cor: Color
var _parte := 0.0
var _icone: Texture2D
var _apagado := false


func _init(icone: String, nome: String, cor: Color, apagado := false) -> void:
	_icone = Icones.textura(icone)
	_cor = cor
	_apagado = apagado
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_roda.custom_minimum_size = Vector2(LADO, LADO)
	_roda.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_roda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roda.draw.connect(_desenhar)
	add_child(_roda)
	_valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_valor.add_theme_font_override("font", Estilo.fonte_titulo())
	_valor.add_theme_font_size_override("font_size", 14)
	add_child(_valor)
	var rotulo := Label.new()
	rotulo.text = nome
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_size_override("font_size", 13)
	rotulo.add_theme_color_override("font_color", Estilo.SUAVE)
	add_child(rotulo)
	if apagado:
		modulate = Color(1, 1, 1, 0.45)
		_valor.text = "em breve"
		tooltip_text = "%s: ainda não está no jogo." % nome


## Mostra o valor (texto) e quanto o anel enche (0 a 1), com a dica.
func mostrar(texto: String, parte: float, dica: String) -> void:
	_valor.text = texto
	_parte = clampf(parte, 0.0, 1.0)
	tooltip_text = dica
	_roda.queue_redraw()


func _desenhar() -> void:
	var meio := Vector2(LADO, LADO) / 2.0
	var raio := LADO * 0.40
	_roda.draw_circle(meio, LADO * 0.46, Color("#15110d"))
	_roda.draw_arc(meio, raio, 0.0, TAU, 48, Color("#3a3126"), LADO * 0.10, true)
	if _parte > 0.0 and not _apagado:
		_roda.draw_arc(meio, raio, -PI / 2.0, -PI / 2.0 + TAU * _parte, 48, _cor, LADO * 0.10, true)
	var aro := Kit.textura("medalhao", Vector2i(LADO, LADO))
	if aro:
		_roda.draw_texture_rect(aro, Rect2(Vector2.ZERO, Vector2(LADO, LADO)), false)
	if _icone:
		var lado := LADO * 0.50
		_roda.draw_texture_rect(_icone, Rect2(meio - Vector2(lado, lado) / 2.0, Vector2(lado, lado)), false)
