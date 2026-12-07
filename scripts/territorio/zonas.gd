# zonas.gd — as terras de cada cidade. O reino só cresce até onde suas cidades
# alcançam. Cada célula fica com a cidade de menor "distância + peso".
# A cidade nova ganha um peso que a deixa com só ~10 células na direção das
# cidades vizinhas; do lado de fora (rumo à fronteira) ela fica com tudo.
# A divisa vira uma curva em U em volta dela e segue vales e morros.
class_name Zonas
extends RefCounted

var _alcances := {}   # id do reino -> { número da cidade: Alcance }
var _pesos := {}      # id do reino -> { número da cidade: peso }


func adicionar(reino: int, cidade: int, c: Vector2i) -> Alcance:
	var a := Alcance.new(c, reino)
	if not _alcances.has(reino):
		_alcances[reino] = {}
		_pesos[reino] = {}
	_alcances[reino][cidade] = a
	return a


## Com o alcance pronto, a cidade passa a contar nas terras do reino. O peso
## faz a divisa ficar a "raio_cidade_nova" dela, rumo à vizinha mais forte.
func definir_peso(reino: int, cidade: int) -> void:
	var pesos: Dictionary = _pesos[reino]
	var centro: Vector2i = _alcances[reino][cidade].centro
	var menor := INF
	for n: int in pesos:
		menor = minf(menor, _alcances[reino][n].distancia(centro) + pesos[n])
	var raio := Config.numero("alcance", "raio_cidade_nova")
	pesos[cidade] = 0.0 if menor == INF else maxf(0.0, menor - 2.0 * raio)


## Os alcances das cidades de um reino: { número da cidade: Alcance }.
func do_reino(reino: int) -> Dictionary:
	return _alcances.get(reino, {})


## Alguma cidade do reino alcança esta célula?
func alcanca(reino: int, c: Vector2i) -> bool:
	return cidade_de(reino, c) > 0


## A cidade do reino com quem a célula fica (0 = nenhuma alcança). Cidade
## com alcance ainda em conta não conta, a não ser a primeira (aí espera).
func cidade_de(reino: int, c: Vector2i) -> int:
	var melhor := 0
	var menor := INF
	var alcances: Dictionary = _alcances.get(reino, {})
	var pesos: Dictionary = _pesos.get(reino, {})
	for n: int in alcances:
		if not pesos.is_empty() and not pesos.has(n):
			continue
		var d: float = alcances[n].distancia(c) + pesos.get(n, 0.0)
		if d < menor:
			menor = d
			melhor = n
	return melhor


## Espera as contas em andamento (antes de jogar tudo fora).
func esperar_todas() -> void:
	for alcances: Dictionary in _alcances.values():
		for a: Alcance in alcances.values():
			a.esperar()
