# nomes_reinos.gd — no mapa antigo de longe ("cartolina"), escreve o nome de
# cada reino em letras antigas e espaçadas, no meio das suas cidades, na cor
# do reino escurecida como tinta. Aparece junto com o papel (cartolina 0..1)
# e tem tamanho fixo na tela.
class_name NomesReinos
extends Node2D

var _zoom := 1.0
var _cartolina := 0.0
var _tamanho := int(Config.numero("cartolina", "nome_reino_fonte"))
var _fonte := FontVariation.new()


func _ready() -> void:
	z_index = 9
	_fonte.base_font = Estilo.fonte_titulo()
	_fonte.spacing_glyph = int(Config.numero("cartolina", "nome_reino_espaco"))
	Territorio.reinos_mudaram.connect(queue_redraw)
	Cidades.cidade_criada.connect(func(_c: Cidade) -> void: queue_redraw())


## O zoom mudou: o tamanho na tela e o quanto o mapa antigo aparece (0..1).
func ao_mudar_zoom(zoom: float, cartolina: float) -> void:
	_zoom = zoom
	_cartolina = cartolina
	queue_redraw()


func _draw() -> void:
	if _cartolina <= 0.0:
		return
	var papel := Config.cor("papel")
	papel.a = 0.8 * _cartolina
	for r in Territorio.reinos:
		var cidades := Cidades.do_reino(r)
		if cidades.is_empty():
			continue
		var meio := Vector2.ZERO
		for c in cidades:
			meio += DadosMapa.centro(c.celula)
		meio /= cidades.size()
		var tinta := r.cor.darkened(0.35)
		tinta.a = _cartolina
		var nome := r.nome.to_upper()
		var largura := _fonte.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamanho).x
		var onde := Vector2(-largura / 2.0, -_tamanho * 0.8)   # um pouco acima da capital
		draw_set_transform(meio, 0.0, Vector2.ONE / _zoom)
		draw_string_outline(_fonte, onde, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamanho, 5, papel)
		draw_string(_fonte, onde, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamanho, tinta)
	draw_set_transform(Vector2.ZERO)
