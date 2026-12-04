# IconeCapital.gd — marca a capital no mapa, com o nome embaixo.
# Fica sempre do mesmo tamanho na tela, qualquer que seja o zoom.
# Usa assets/icones/capital.png quando existir (gerado pelo Codex);
# até lá, mostra um marcador provisório na cor do reino.
extends Node2D

const ARQUIVO_ICONE := "res://assets/icones/capital.png"

var reino: Reino
var _rotulo := Label.new()
var _sprite: Sprite2D
var _escala_icone := 3.0


func configurar(r: Reino) -> void:
	reino = r
	position = DadosMapa.mundo(Vector2(r.capital) + Vector2(0.5, 0.5))
	z_index = 10
	_escala_icone = Config.numero("visual", "icone_escala", 3.0)
	if ResourceLoader.exists(ARQUIVO_ICONE):
		_sprite = Sprite2D.new()
		_sprite.texture = load(ARQUIVO_ICONE)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.scale = Vector2.ONE * _escala_icone
		_sprite.modulate = Color.WHITE
		add_child(_sprite)
	_rotulo.text = r.nome_capital
	_rotulo.add_theme_color_override("font_color", Color("#fff7e0"))
	_rotulo.add_theme_color_override("font_outline_color", Color("#2a1a0a"))
	_rotulo.add_theme_constant_override("outline_size", 5)
	_rotulo.add_theme_font_size_override("font_size", 15)
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_rotulo)
	_rotulo.reset_size()
	_rotulo.position = Vector2(-_rotulo.size.x / 2.0, 16)


## A câmera chama isto quando o zoom muda.
func ao_mudar_zoom(zoom: float) -> void:
	scale = Vector2.ONE / zoom


func _draw() -> void:
	if _sprite != null or reino == null:
		return
	# Marcador provisório (não é a arte final): losango na cor do reino.
	var s := 7.0
	var pontos := PackedVector2Array([Vector2(0, -s), Vector2(s, 0), Vector2(0, s), Vector2(-s, 0)])
	draw_colored_polygon(pontos, reino.cor)
	pontos.append(pontos[0])
	draw_polyline(pontos, Color("#2a1a0a"), 2.0)
