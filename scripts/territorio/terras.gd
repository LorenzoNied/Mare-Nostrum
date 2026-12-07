# terras.gd — quantas células de cada bioma cada cidade tem nas suas terras,
# quantas ficam à beira de rio e junto ao mar e, de cada minério, quantas
# células são terra de minério e a soma da riqueza delas (Riqueza). A
# produção usa isto para saber quantas áreas (fazendas, pastos, matas),
# vagas de água e de mina cabem em cada cidade e quanto as minas rendem.
# Atualizado a cada célula tomada ou repartida.
class_name Terras
extends RefCounted

## Depois dos biomas: células à beira de rio e junto ao mar.
const MARGEM := Biomas.QUANTIDADE
const COSTA := Biomas.QUANTIDADE + 1
const TAMANHO := Biomas.QUANTIDADE + 2

var _contagem := {}   # Vector2i(reino, cidade) -> células por índice
var _minerios := {}   # Vector2i(reino, cidade) -> [células, soma] de cada minério


func somar(reino: int, cidade: int, indice: int, n: int) -> void:
	var chave := Vector2i(reino, cidade)
	if not _contagem.has(chave):
		_contagem[chave] = _vazio()
	_contagem[chave][indice] += n


## Soma uma célula (os 4 bytes de DadosMapa.amostra): o bioma, a água em
## volta e a riqueza de cada minério (Riqueza.da_celula).
func somar_celula(reino: int, cidade: int, a: PackedByteArray, riqueza: PackedFloat32Array, n: int) -> void:
	somar(reino, cidade, a[0], n)
	if a[2] & DadosMapa.F_MARGEM:
		somar(reino, cidade, MARGEM, n)
	if a[2] & DadosMapa.F_COSTA:
		somar(reino, cidade, COSTA, n)
	var limiar := Config.numero("riqueza", "limiar")
	for k in riqueza.size():
		if riqueza[k] >= limiar:
			somar_minerio(reino, cidade, k, n, riqueza[k] * n)


## Soma terra de minério (k = posição em Riqueza.minerios()).
func somar_minerio(reino: int, cidade: int, k: int, celulas: int, soma: float) -> void:
	var chave := Vector2i(reino, cidade)
	if not _minerios.has(chave):
		var v := PackedFloat32Array()
		v.resize(Riqueza.minerios().size() * 2)
		_minerios[chave] = v
	_minerios[chave][k * 2] += celulas
	_minerios[chave][k * 2 + 1] += soma


## Do minério k: x = células de terra de minério, y = soma da riqueza delas.
func minerio(reino: int, cidade: int, k: int) -> Vector2:
	var v: PackedFloat32Array = _minerios.get(Vector2i(reino, cidade), PackedFloat32Array())
	return Vector2(v[k * 2], v[k * 2 + 1]) if k >= 0 and v.size() > k * 2 else Vector2.ZERO


## Células de cada índice nas terras da cidade (biomas, MARGEM, COSTA).
func de(reino: int, cidade: int) -> PackedInt32Array:
	return _contagem.get(Vector2i(reino, cidade), _vazio())


func _vazio() -> PackedInt32Array:
	var v := PackedInt32Array()
	v.resize(TAMANHO)
	return v
