# icones_mapa.gd — cuida dos ícones das cidades e das plaquinhas no mapa:
# cria quando nascem, tira quando somem e avisa quando são clicados.
class_name IconesMapa
extends Node2D

signal cidade_clicada(cidade: Cidade)
signal plaquinha_clicada(plaquinha: Plaquinha)

var _zoom := 1.0
var _plaquinhas := {}   # Plaquinha -> IconeCidade


func _ready() -> void:
	Cidades.cidade_criada.connect(_nova_cidade)
	Cidades.plaquinhas_mudaram.connect(_refazer_plaquinhas)


## Um ícone solto (a prévia da plaquinha), já no zoom atual.
func criar_icone() -> IconeCidade:
	var icone := IconeCidade.new()
	add_child(icone)
	icone.ao_mudar_zoom(_zoom)
	return icone


func ao_mudar_zoom(zoom: float) -> void:
	_zoom = zoom
	for icone: IconeCidade in get_children():
		icone.ao_mudar_zoom(zoom)


func _nova_cidade(c: Cidade) -> void:
	var icone := criar_icone()
	icone.mostrar_cidade(c)
	icone.ao_mudar_zoom(_zoom)
	icone.clicado.connect(func() -> void: cidade_clicada.emit(c))


func _refazer_plaquinhas() -> void:
	for p: Plaquinha in _plaquinhas.keys():
		if not Cidades.plaquinhas.has(p):
			_plaquinhas[p].queue_free()
			_plaquinhas.erase(p)
	for p in Cidades.plaquinhas:
		if not _plaquinhas.has(p):
			var icone := criar_icone()
			icone.mostrar_plaquinha(p)
			icone.clicado.connect(func() -> void: plaquinha_clicada.emit(p))
			_plaquinhas[p] = icone
