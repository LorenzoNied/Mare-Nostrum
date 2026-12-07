# janela.gd — cópia de um quadrado do mapa (terreno e donos) onde os
# cálculos de território trabalham rápido. Cada célula é um número: i.
class_name Janela
extends RefCounted

## Direita, esquerda, baixo, cima.
const LADOS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
## As 8 células em volta (os 4 lados primeiro).
const EM_VOLTA: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

var canto: Vector2i
var lado: int
var meio: int                  # número da célula central

var _dados: PackedByteArray
var _dono: PackedByteArray
var _custo := Territorio.custos


## Sem os donos (com_donos = false), a janela fica pronta mais depressa.
func _init(centro: Vector2i, raio: int, com_donos := true) -> void:
	canto = centro - Vector2i(raio, raio)
	lado = 2 * raio + 1
	meio = raio * lado + raio
	var area := Rect2i(canto, Vector2i(lado, lado))
	_dados = DadosMapa.recorte(area)
	if com_donos:
		_dono = Territorio.donos.recorte(area)
	else:
		_dono.resize(lado * lado)


func total() -> int:
	return lado * lado


func local(i: int) -> Vector2i:
	return Vector2i(i % lado, i / lado)


func celula(i: int) -> Vector2i:
	return canto + local(i)


## Célula a "passo" de distância de i, ou -1 se sair da janela.
func vizinha(i: int, passo: Vector2i) -> int:
	var p := local(i) + passo
	return p.y * lado + p.x if p.x >= 0 and p.y >= 0 and p.x < lado and p.y < lado else -1


func bioma(i: int) -> int:
	return _dados[i * 4]


func dono(i: int) -> int:
	return _dono[i]


## Terra firme habitável (nem água, nem rio, nem montanha)?
## Rio de 1 célula se atravessa com travessia().
func habitavel(i: int) -> bool:
	return (_marcas(i) & (DadosMapa.F_TERRA | DadosMapa.F_RIO)) == DadosMapa.F_TERRA and _custo[_dados[i * 4]] >= 0.0


## Dá para ocupar? (habitável e sem dono)
func livre(i: int) -> bool:
	return _dono[i] == 0 and habitavel(i)


## Terra firme que não é rio nem lago (montanha conta).
func terra_firme(i: int) -> bool:
	return (_marcas(i) & (DadosMapa.F_TERRA | DadosMapa.F_RIO | DadosMapa.F_LAGO)) == DadosMapa.F_TERRA


## Rio fino: célula de rio que não faz parte de nenhum quadrado 2x2 só de rio.
func rio_fino(i: int) -> bool:
	var p := local(i)
	if not _rio(i) or p.x < 1 or p.y < 1 or p.x >= lado - 1 or p.y >= lado - 1:
		return false
	for dy: int in [-lado, lado]:
		for dx: int in [-1, 1]:
			if _rio(i + dx) and _rio(i + dy) and _rio(i + dx + dy):
				return false
	return true


## Atravessar um rio fino: se ao lado de i, na direção "passo", há rio fino
## (1 ou 2 células, porque na diagonal o rio fino vira uma escadinha) e
## depois dele terra habitável, devolve essa célula da outra margem; senão,
## -1. Rio mais grosso, só de barco.
func travessia(i: int, passo: Vector2i) -> int:
	for k in [1, 2]:
		var rio := vizinha(i, passo * k)
		if rio < 0 or not rio_fino(rio):
			return -1
		var outra := vizinha(i, passo * (k + 1))
		if outra >= 0 and habitavel(outra):
			return outra
	return -1


func _marcas(i: int) -> int:
	return _dados[i * 4 + 2]


func _rio(i: int) -> bool:
	return (_marcas(i) & (DadosMapa.F_TERRA | DadosMapa.F_RIO | DadosMapa.F_LAGO)) == (DadosMapa.F_TERRA | DadosMapa.F_RIO)
