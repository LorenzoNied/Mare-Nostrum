# InfoPixel.gd — painel de pergaminho com as informações da célula sob o
# mouse (bioma, altitude, clima, dono, preço) e a linha de ajuda embaixo.
extends CanvasLayer

@export var mapa: NodePath = ^"../Mapa"

## Texto extra que o modo atual quer mostrar (ex.: preço do pincel).
var texto_extra := ""

var _texto: Label
var _ajuda: Label
var _ultima := Vector2i(-99999, -99999)
var _ultimo_extra := ""


func _ready() -> void:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.theme = Estilo.tema()
	add_child(raiz)
	_texto = _criar_painel(raiz)
	_texto.get_parent().position = Vector2(12, 70)
	_texto.custom_minimum_size.x = 330
	_ajuda = _criar_painel(raiz)
	var p := _ajuda.get_parent() as PanelContainer
	p.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	definir_ajuda("Roda do mouse: zoom   ·   Arrastar ou WASD/setas: mover")


## Muda a linha de ajuda do canto de baixo.
func definir_ajuda(texto: String) -> void:
	_ajuda.text = texto


func _process(_delta: float) -> void:
	var c: Vector2i = get_node(mapa).celula_sob_mouse()
	if c == _ultima and texto_extra == _ultimo_extra:
		return
	_ultima = c
	_ultimo_extra = texto_extra
	_texto.text = _descrever(c)


func _descrever(c: Vector2i) -> String:
	var d := DadosMapa
	if not d.dentro(c.x, c.y):
		return "Mare Nostrum\n(fora do mapa)"
	var ll := d.lon_lat(c.x, c.y)
	var linhas: Array[String] = []
	linhas.append("%.2f°%s  %.2f°%s" % [
		absf(ll.y), "N" if ll.y >= 0 else "S", absf(ll.x), "L" if ll.x >= 0 else "O"])
	# exato=false: se o bloco não estiver carregado, usa a visão geral (sem travar).
	var a := d.amostra(c.x, c.y, false)
	var b: int = a[0]
	var m: int = a[2]
	linhas.append("Bioma: " + Biomas.nome(b))
	var alt := DadosMapa.altitude_de(a)
	if Biomas.eh_agua(b):
		if b == Biomas.MAR:
			linhas.append("Profundidade: %d m" % -alt)
	else:
		var t := d.temperatura(c.x, c.y, alt)
		var ch := d.chuva(c.x, c.y, alt)
		linhas.append("Altitude: %d m" % alt)
		linhas.append("Clima: %.1f °C · %d mm/ano" % [t, int(ch)])
		linhas.append("         (" + d.descricao_clima(t, ch) + ")")
		var extras: Array[String] = []
		var rio := DadosMapa.classe_rio_de(m)
		if rio > 0:
			extras.append(["", "riacho", "rio médio", "rio grande"][rio])
		elif m & DadosMapa.F_MARGEM:
			extras.append("margem de rio")
		if m & DadosMapa.F_COSTA:
			extras.append("junto ao mar")
		if not extras.is_empty():
			linhas.append("Local: " + ", ".join(extras))
		var r := Territorio.reino_por_id(Territorio.dono(c.x, c.y))
		linhas.append("Dono: " + (r.nome if r else "ninguém"))
	if texto_extra != "":
		linhas.append("")
		linhas.append(texto_extra)
	return "\n".join(linhas)


# Cria um painel de pergaminho com um texto dentro; devolve o texto.
func _criar_painel(raiz: Control) -> Label:
	var painel := PanelContainer.new()
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texto := Label.new()
	painel.add_child(texto)
	raiz.add_child(painel)
	return texto
