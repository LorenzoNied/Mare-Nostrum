# limite_alcance.gd — linha azul tracejada mostrando até onde as cidades do
# jogador alcançam (o reino não cresce além dela). Por enquanto, para testes.
class_name LimiteAlcance
extends Sprite2D

const SHADER := preload("res://shaders/limite.gdshader")

var reino: Reino


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("cor_linha", Config.cor("divisa"))
	Territorio.alcances_mudaram.connect(_refazer)


# Junta os alcances prontos das cidades do reino numa imagem só.
func _refazer(r: Reino) -> void:
	if r != reino:
		return
	var alcances: Array = Territorio.zonas.do_reino(r.id).values().filter(func(a: Alcance) -> bool: return a.pronto())
	if alcances.is_empty():
		return
	var area: Rect2i = alcances[0].area()
	for a: Alcance in alcances:
		area = area.merge(a.area())
	var img := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGBA8)
	for a: Alcance in alcances:
		var m := a.mascara()
		img.blit_rect_mask(m, m, Rect2i(Vector2i.ZERO, m.get_size()), a.area().position - area.position)
	texture = ImageTexture.create_from_image(img)
	material.set_shader_parameter("t_mascara", texture)
	position = DadosMapa.mundo(area.position)
	scale = DadosMapa.mundo(Vector2.ONE)
