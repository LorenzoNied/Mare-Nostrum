# inventario.gd — o estoque de uma cidade: quanto há de cada item, pelo nome.
# Também sabe quantos pontos de comida há e tira comida na ordem de comer.
class_name Inventario
extends RefCounted

var _itens := {}   # item -> quantidade (guarda frações)


func quantidade(item: String) -> float:
	return _itens.get(item, 0.0)


func guardar(item: String, n: float) -> void:
	_itens[item] = quantidade(item) + n


## Tira n do item, se houver. Devolve false (sem tirar nada) se faltar.
func tirar(item: String, n: float) -> bool:
	if quantidade(item) < n - 0.0001:
		return false
	_itens[item] = maxf(0.0, quantidade(item) - n)
	return true


## Os itens que a cidade tem, em ordem alfabética do nome.
func itens() -> Array[String]:
	var lista: Array[String] = []
	for item: String in _itens:
		if _itens[item] >= 0.01:
			lista.append(item)
	lista.sort_custom(func(a: String, b: String) -> bool: return Itens.nome(a) < Itens.nome(b))
	return lista


func pontos_de_comida() -> float:
	var total := 0.0
	for item in Itens.ordem_de_comer():
		total += quantidade(item) * Itens.pontos(item)
	return total


## Tira até "pontos" de comida, na ordem de comer. Devolve o que tirou
## ({ item: quantidade }), para poder levar para outro lugar.
func tirar_comida(pontos: float) -> Dictionary:
	var tirado := {}
	for item in Itens.ordem_de_comer():
		if pontos <= 0.0:
			break
		var vale := Itens.pontos(item)
		var n := minf(quantidade(item), pontos / vale)
		if n > 0.0:
			_itens[item] = quantidade(item) - n
			tirado[item] = n
			pontos -= n * vale
	return tirado
