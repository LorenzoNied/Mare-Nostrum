# info_celula.gd — painel de pergaminho com as informações da célula sob o
# mouse (bioma, altitude, clima, dono) e a linha de ajuda embaixo.
class_name InfoCelula
extends CanvasLayer

## Texto extra que a fase atual quer mostrar.
var texto_extra := ""

@onready var _mapa: Mapa = %Mapa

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
	var painel: PanelContainer = _ajuda.get_parent()
	painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	painel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	definir_ajuda("Roda do mouse: zoom   ·   Arrastar ou WASD/setas: mover")


## Muda a linha de ajuda do canto de baixo.
func definir_ajuda(texto: String) -> void:
	_ajuda.text = texto


func _process(_delta: float) -> void:
	var c := _mapa.celula_sob_mouse()
	if c == _ultima and texto_extra == _ultimo_extra:
		return
	_ultima = c
	_ultimo_extra = texto_extra
	_texto.text = _descrever(c)


func _descrever(c: Vector2i) -> String:
	if not DadosMapa.dentro(c):
		return "Mare Nostrum\n(fora do mapa)"
	var ll := DadosMapa.lon_lat(c)
	var a := DadosMapa.amostra(c, false)
	if a[0] == Biomas.VAZIO:
		return "Mare Nostrum
(fora do mapa)"
	var altitude := DadosMapa.altitude(a)
	var linhas: Array[String] = ["%.2f°%s  %.2f°%s" % [
		absf(ll.y), "N" if ll.y >= 0 else "S", absf(ll.x), "L" if ll.x >= 0 else "O"]]
	linhas.append("Bioma: " + Biomas.nome(a[0]))
	if a[0] == Biomas.MAR:
		linhas.append("Profundidade: %d m" % -altitude)
	elif not Biomas.eh_agua(a[0]):
		linhas.append_array(_descrever_terra(c, a, altitude))
	if texto_extra != "":
		linhas.append("\n" + texto_extra)
	return "\n".join(linhas)


func _descrever_terra(c: Vector2i, a: PackedByteArray, altitude: int) -> Array[String]:
	var temp := DadosMapa.clima.temperatura(c, altitude)
	var chuva := DadosMapa.clima.chuva(c, altitude)
	var linhas: Array[String] = [
		"Altitude: %d m" % altitude,
		"Clima: %.1f °C · %d mm/ano" % [temp, int(chuva)],
		"         (%s)" % Clima.descrever(temp, chuva)]
	var local: Array[String] = []
	var rio := DadosMapa.classe_rio(a[2])
	if rio > 0:
		local.append(["", "rio pequeno", "rio médio", "rio grande"][rio])
	elif a[2] & DadosMapa.F_MARGEM:
		local.append("margem de rio")
	if a[2] & DadosMapa.F_COSTA:
		local.append("junto ao mar")
	if not local.is_empty():
		linhas.append("Local: " + ", ".join(local))
	var reino := Territorio.reino_em(c)
	linhas.append("Dono: " + (reino.nome if reino else "ninguém"))
	var cidade: Cidade = Cidades.numero(reino, Territorio.donos.cidade_em(c)) if reino else null
	if cidade:
		linhas.append("Terras de: " + cidade.nome)
	return linhas


# Cria um painel de pergaminho com um texto dentro; devolve o texto.
func _criar_painel(raiz: Control) -> Label:
	var painel := PanelContainer.new()
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texto := Label.new()
	painel.add_child(texto)
	raiz.add_child(painel)
	return texto
