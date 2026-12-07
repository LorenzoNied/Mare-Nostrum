# nuvens.gd — as nuvens grossas que cobrem as regiões fora do mapa (como a
# borda do mapa do Crusader Kings 3; no mapa antigo de longe, papel em
# branco com a borda queimada). A máscara vem do gerador
# (tools/gerador/nuvens.mjs, lida pelo DadosMapa): opaca dentro da região e esfumando para fora,
# por cima da terra vizinha. Fica dentro do Mapa (1 unidade = 1 célula),
# por cima dos blocos.
class_name Nuvens
extends Sprite2D

const SHADER := preload("res://shaders/nuvens.gdshader")


func _ready() -> void:
	var info := DadosMapa.nuvens
	var tamanho := Vector2i(int(info["largura"]), int(info["altura"]))
	texture = ImageTexture.create_from_image(Image.create_from_data(tamanho.x, tamanho.y, false, Image.FORMAT_L8, DadosMapa.mascara_nuvens))
	centered = false
	scale = Vector2.ONE * float(info["reducao"])
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("cor_nuvem", Config.cor("vazio"))
	material.set_shader_parameter("cor_papel_fora", Config.cor("papel_fora"))
	material.set_shader_parameter("cor_queimado", Config.cor("papel_queimado"))


## 0 = nuvens; 1 = papel queimado do mapa antigo.
func definir_cartolina(quanto: float) -> void:
	material.set_shader_parameter("cartolina", quanto)
