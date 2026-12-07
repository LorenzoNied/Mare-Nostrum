# riqueza_no_mapa.gd — só no Debug: pinta no mapa a riqueza de um minério
# na parte da tela (amarelo claro = pobre, vermelho forte = rica; abaixo do
# limiar, nada). A imagem é refeita, em resolução reduzida, quando a
# câmera para num lugar novo.
class_name RiquezaNoMapa
extends Node2D

const AMOSTRAS := 220          # pontos no lado maior da área pintada
const ESPERA := 0.35           # segundos parada antes de refazer
const POBRE := Color(1.0, 0.95, 0.2, 0.55)
const RICA := Color(0.9, 0.05, 0.02, 0.9)

var _minerio := ""
var _textura: ImageTexture
var _area := Rect2()            # em coordenadas do mundo
var _vista := Transform2D()
var _parada := 0.0


func _ready() -> void:
	z_index = 7
	set_process(false)


## Mostra o minério ("" esconde).
func mostrar(minerio: String) -> void:
	_minerio = minerio
	_textura = null
	_vista = Transform2D()
	set_process(minerio != "")
	queue_redraw()


func _process(delta: float) -> void:
	var vista := get_viewport().get_canvas_transform()
	if vista != _vista:
		_vista = vista
		_parada = 0.0
		return
	_parada += delta
	if _parada >= ESPERA and _textura_velha():
		_refazer()


func _textura_velha() -> bool:
	return _textura == null or not _area.encloses(_tela_no_mundo())


func _tela_no_mundo() -> Rect2:
	return _vista.affine_inverse() * get_viewport_rect()


func _refazer() -> void:
	var mundo := _tela_no_mundo()
	mundo = mundo.grow_individual(mundo.size.x * 0.2, mundo.size.y * 0.2, mundo.size.x * 0.2, mundo.size.y * 0.2)   # folga para arrastar um pouco
	var tamanho := DadosMapa.mundo(Vector2.ONE).x
	var de := Vector2i((mundo.position / tamanho).floor()).clamp(Vector2i.ZERO, DadosMapa.tamanho - Vector2i.ONE)
	var ate := Vector2i((mundo.end / tamanho).ceil()).clamp(Vector2i.ZERO, DadosMapa.tamanho - Vector2i.ONE)
	var passo := maxi(1, ceili(float(maxi(ate.x - de.x, ate.y - de.y)) / AMOSTRAS))
	var largura := maxi(1, (ate.x - de.x) / passo)
	var altura := maxi(1, (ate.y - de.y) / passo)
	var imagem := Image.create(largura, altura, false, Image.FORMAT_RGBA8)
	var limiar := Config.numero("riqueza", "limiar")
	for y in altura:
		for x in largura:
			var c := de + Vector2i(x, y) * passo
			var v := Riqueza.valor(_minerio, c, DadosMapa.amostra(c, false))
			if v >= limiar:
				imagem.set_pixel(x, y, POBRE.lerp(RICA, (v - limiar) / (1.0 - limiar)))
	_textura = ImageTexture.create_from_image(imagem)
	_area = Rect2(DadosMapa.mundo(Vector2(de)), DadosMapa.mundo(Vector2(largura, altura) * passo))
	queue_redraw()


func _draw() -> void:
	if _textura and _minerio != "":
		draw_texture_rect(_textura, _area, false)
