# espalhamento.gd — espalha a partir do meio de uma janela pelo caminho mais
# fácil (Dijkstra em 16 direções, para sair redondo) e anota a distância de
# cada célula. Rio fino (1 célula) se atravessa, contando as células dele.
# Usado pelo território inicial e pelo alcance das cidades.
class_name Espalhamento
extends RefCounted

const PASSOS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	Vector2i(2, 1), Vector2i(-2, 1), Vector2i(2, -1), Vector2i(-2, -1),
	Vector2i(1, 2), Vector2i(-1, 2), Vector2i(1, -2), Vector2i(-1, -2)]

var janela: Janela
var distancia := PackedFloat64Array()   # INF = não chegou
var celulas := PackedInt32Array()       # na ordem em que foram tomadas
var limite := 0.0                       # distância da última célula tomada

var _livre := PackedByteArray()         # 1 = dá para passar
var _peso := PackedFloat32Array()       # dificuldade de cada célula


func _init(j: Janela) -> void:
	janela = j
	distancia.resize(j.total())
	distancia.fill(INF)
	_livre.resize(j.total())
	_peso.resize(j.total())


## Marca a dificuldade de cada célula: dificuldade(i) < 0 = fechada.
## A beirada da janela fica fechada, para a busca nunca sair dela.
func preparar(dificuldade: Callable) -> void:
	for y in range(2, janela.lado - 2):
		for x in range(2, janela.lado - 2):
			var i := y * janela.lado + x
			var d: float = dificuldade.call(i)
			_livre[i] = 1 if d >= 0.0 else 0
			_peso[i] = d


## Toma células até juntar "quantas" ou passar da distância "ate"; depois
## continua medindo mais "alem" de distância em volta.
func espalhar(quantas: int, ate: float, alem: float) -> void:
	if _livre[janela.meio] == 0:
		return
	var saltos := PASSOS.map(func(p: Vector2i) -> int: return p.y * janela.lado + p.x)
	var tamanhos := PASSOS.map(func(p: Vector2i) -> float: return p.length())
	var fila := FilaPrioridade.new()
	distancia[janela.meio] = 0.0
	fila.por(0.0, janela.meio)
	while not fila.vazia():
		var d := fila.menor_valor()
		var i := fila.tirar()
		if d > distancia[i]:
			continue
		if celulas.size() < quantas and d <= ate:
			celulas.append(i)
			limite = d
		elif d > limite + alem:
			break
		for k in PASSOS.size():
			var n: int = i + saltos[k]
			var nova: float = d + tamanhos[k] * _peso[n]
			if _livre[n] == 1 and nova < distancia[n] and _caminho_livre(i, PASSOS[k]):
				distancia[n] = nova
				fila.por(nova, n)
		for k in 4:   # rio fino: pula para a outra margem
			if _livre[i + saltos[k]] == 1:
				continue
			var n := janela.travessia(i, PASSOS[k])
			if n < 0 or _livre[n] == 0:
				continue
			var nova: float = d + Vector2(janela.local(n) - janela.local(i)).length() * _peso[n]
			if nova < distancia[n]:
				distancia[n] = nova
				fila.por(nova, n)


# Passos na diagonal não podem pular por cima de um rio.
func _caminho_livre(i: int, passo: Vector2i) -> bool:
	var p := passo.abs()
	if p.x + p.y == 1:
		return true
	var lado := janela.lado
	if p.x == p.y:
		return _livre[i + passo.x] + _livre[i + passo.y * lado] > 0
	var reto := signi(passo.x) if p.x > p.y else signi(passo.y) * lado
	return _livre[i + reto] + _livre[i + passo.y * lado + passo.x - reto] == 2
