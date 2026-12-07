# icone_cidade.gd — marca uma cidade (ou uma plaquinha de fundação) no mapa,
# com o nome embaixo. O nome é um botão: clicar abre o painel. Fica sempre do
# mesmo tamanho na tela; de longe, só a capital mostra o nome.
# Usa assets/icones/capital.png quando existir (gerado pelo Codex); até lá,
# mostra um marcador provisório.
class_name IconeCidade
extends Node2D

signal clicado

const ARQUIVO_ICONE := "res://assets/icones/capital.png"
const COR_INVALIDA := Color("#d93b2b")

var cidade: Cidade
var plaquinha: Plaquinha
## Prévia num lugar onde não dá para pôr a plaquinha: fica vermelha.
var invalido := false:
	set(v):
		invalido = v
		modulate = Color(1, 0.55, 0.5) if v else Color.WHITE
		queue_redraw()

var _botao := Button.new()
var _sprite: Sprite2D
var _cor := Color.WHITE
var _nome_some := Config.numero("visual", "nome_povoado_some")


func _ready() -> void:
	z_index = 10
	_botao.theme = Estilo.tema_mapa()
	_botao.focus_mode = Control.FOCUS_NONE
	_botao.pressed.connect(func() -> void: clicado.emit())
	add_child(_botao)


func mostrar_cidade(c: Cidade) -> void:
	cidade = c
	_cor = c.reino.cor
	position = DadosMapa.centro(c.celula)
	if c.eh_capital() and ResourceLoader.exists(ARQUIVO_ICONE):
		_sprite = Sprite2D.new()
		_sprite.texture = load(ARQUIVO_ICONE)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.scale = Vector2.ONE * Config.numero("visual", "icone_escala")
		add_child(_sprite)
	_escrever(c.nome)


func mostrar_plaquinha(p: Plaquinha) -> void:
	plaquinha = p
	_cor = p.reino.cor
	position = DadosMapa.centro(p.celula)
	_escrever("%s · Fundação pendente" % p.nome)


## Prévia da plaquinha que segue o mouse (o botão não recebe cliques).
func mostrar_previa(cor: Color) -> void:
	_cor = cor
	_botao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_escrever("Nova plaquinha")


func ao_mudar_zoom(zoom: float) -> void:
	scale = Vector2.ONE / zoom
	_botao.visible = cidade == null or cidade.eh_capital() or zoom >= _nome_some


func _escrever(texto: String) -> void:
	_botao.text = texto
	_botao.reset_size()
	_botao.position = Vector2(-_botao.size.x / 2.0, 12)
	queue_redraw()


func _draw() -> void:
	if _sprite != null:
		return
	var cor := COR_INVALIDA if invalido else _cor
	var contorno := Color("#2a1a0a")
	if cidade == null:
		# Plaquinha provisória: poste e placa.
		draw_line(Vector2(0, 8), Vector2(0, -4), contorno, 3.0)
		draw_rect(Rect2(-8, -12, 16, 9), cor)
		draw_rect(Rect2(-8, -12, 16, 9), contorno, false, 2.0)
		return
	# Marcador provisório (não é a arte final): losango na cor do reino.
	var s := 7.0 if cidade.eh_capital() else 5.0
	var pontos := PackedVector2Array([Vector2(0, -s), Vector2(s, 0), Vector2(0, s), Vector2(-s, 0)])
	draw_colored_polygon(pontos, cor)
	pontos.append(pontos[0])
	draw_polyline(pontos, contorno, 2.0)
