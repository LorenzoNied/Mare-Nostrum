# fila_prioridade.gd — uma fila em que sai primeiro quem tem o menor valor
# (heap binário). Usada para o território crescer pelo caminho mais fácil.
# Os valores são de 64 bits de propósito: com 32, a comparação falha.
class_name FilaPrioridade
extends RefCounted

var _valor := PackedFloat64Array()
var _item := PackedInt32Array()


func vazia() -> bool:
	return _item.is_empty()


func menor_valor() -> float:
	return _valor[0]


func por(valor: float, item: int) -> void:
	var k := _item.size()
	_valor.append(valor)
	_item.append(item)
	while k > 0:
		var pai := (k - 1) / 2
		if _valor[pai] <= valor:
			break
		_valor[k] = _valor[pai]
		_item[k] = _item[pai]
		k = pai
	_valor[k] = valor
	_item[k] = item


func tirar() -> int:
	var topo := _item[0]
	var n := _item.size() - 1
	var valor := _valor[n]
	var item := _item[n]
	_valor.resize(n)
	_item.resize(n)
	if n == 0:
		return topo
	var k := 0
	while true:
		var e := 2 * k + 1
		if e >= n:
			break
		if e + 1 < n and _valor[e + 1] < _valor[e]:
			e += 1
		if _valor[e] >= valor:
			break
		_valor[k] = _valor[e]
		_item[k] = _item[e]
		k = e
	_valor[k] = valor
	_item[k] = item
	return topo
