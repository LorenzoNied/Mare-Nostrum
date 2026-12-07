# regioes_no_mapa.gd — só no Debug ("Mostrar regiões e estados"): desenha as
# divisas das regiões e dos estados (shaders/regioes.gdshader) e os nomes.
# De longe aparecem os nomes das regiões; de perto, os dos estados. As letras
# têm tamanho fixo na tela; nome que encostaria num já escrito fica de fora.
# Os dados só são lidos na primeira vez que liga.
class_name RegioesNoMapa
extends Node2D

const SHADER := preload("res://shaders/regioes.gdshader")

var _regioes: RegioesMapa
var _desenho := Sprite2D.new()
var _zoom := 1.0
var _nomes_estados_zoom := Config.numero("regioes_no_mapa", "nomes_estados_zoom")
var _fonte_regiao := int(Config.numero("regioes_no_mapa", "fonte_regiao"))
var _fonte_estado := int(Config.numero("regioes_no_mapa", "fonte_estado"))


func _ready() -> void:
	z_index = 6
	visible = false


## Liga ou desliga as divisas e os nomes.
func mostrar(ligado: bool) -> void:
	if ligado and _regioes == null:
		_montar()
	visible = ligado
	queue_redraw()


## A câmera mudou de zoom (os nomes mantêm o tamanho na tela).
func ao_mudar_zoom(zoom: float) -> void:
	_zoom = zoom
	if visible:
		queue_redraw()


func _montar() -> void:
	_regioes = RegioesMapa.new()
	_desenho.texture = ImageTexture.create_from_image(_regioes.imagem())
	_desenho.centered = false
	_desenho.scale = DadosMapa.mundo(Vector2.ONE) * _regioes.reducao
	_desenho.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("pontos", _desenho.texture)
	m.set_shader_parameter("cor_regiao", Config.cor("regiao_linha"))
	m.set_shader_parameter("cor_estado", Config.cor("estado_linha"))
	m.set_shader_parameter("linha_regiao", Config.numero("regioes_no_mapa", "linha_regiao_pixels"))
	m.set_shader_parameter("linha_estado", Config.numero("regioes_no_mapa", "linha_estado_pixels"))
	m.set_shader_parameter("fundo", Config.numero("regioes_no_mapa", "fundo_opacidade"))
	_desenho.material = m
	add_child(_desenho)


func _draw() -> void:
	if _regioes == null:
		return
	var de_estados := _zoom >= _nomes_estados_zoom
	var lista: Array = _regioes.estados if de_estados else _regioes.regioes
	var tamanho := _fonte_estado if de_estados else _fonte_regiao
	var cor := Config.cor("estado_nome" if de_estados else "regiao_nome")
	var fonte := Estilo.fonte_texto() if de_estados else Estilo.fonte_titulo()
	var contorno := Color(1, 1, 1, 0.75)
	var escritos: Array[Rect2] = []   # em pixels de tela, a partir do canto do mundo
	for item: Dictionary in lista:
		var nome: String = item["nome"]
		var largura := fonte.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
		var ponto := DadosMapa.mundo(Vector2(item["x"], item["y"]))
		var caixa := Rect2(ponto * _zoom - Vector2(largura / 2.0, tamanho * 0.6), Vector2(largura, tamanho * 1.2))
		if escritos.any(func(r: Rect2) -> bool: return r.intersects(caixa)):
			continue
		escritos.append(caixa)
		draw_set_transform(ponto, 0.0, Vector2.ONE / _zoom)
		var onde := Vector2(-largura / 2.0, tamanho * 0.35)
		draw_string_outline(fonte, onde, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, 4, contorno)
		draw_string(fonte, onde, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, cor)
	draw_set_transform(Vector2.ZERO)
