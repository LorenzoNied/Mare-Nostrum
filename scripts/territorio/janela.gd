# janela.gd — cópia de um quadrado do mapa (terreno e donos) onde os
# cálculos de território trabalham rápido. Cada célula é um número: i.
class_name Janela
extends RefCounted

## Direita, esquerda, baixo, cima.
const LADOS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

var canto: Vector2i
var lado: int
var meio: int                  # número da célula central

var _dados: PackedByteArray
var _dono: PackedByteArray
var _custo := Territorio.custos


func _init(centro: Vector2i, raio: int) -> void:
	canto = centro - Vector2i(raio, raio)
	lado = 2 * raio + 1
	meio = raio * lado + raio
	var area := Rect2i(canto, Vector2i(lado, lado))
	_dados = DadosMapa.recorte(area)
	_dono = Territorio.donos.recorte(area)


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


## Dá para ocupar? (terra firme habitável e sem dono)
func livre(i: int) -> bool:
	var marcas := _dados[i * 4 + 2]
	return _dono[i] == 0 and (marcas & (DadosMapa.F_TERRA | DadosMapa.F_RIO)) == DadosMapa.F_TERRA and _custo[_dados[i * 4]] >= 0.0
