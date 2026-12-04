# fundacao.gd — calcula o território inicial de uma capital. Ele tem tamanho
# fixo e se espalha como um slime: ocupa as células livres mais próximas sem
# atravessar água nem terreno inabitável. Encostou num rio, escorre pros lados.
class_name Fundacao
extends RefCounted

# Passos em 16 direções, para a área ficar redonda.
const PASSOS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	Vector2i(2, 1), Vector2i(-2, 1), Vector2i(2, -1), Vector2i(-2, -1),
	Vector2i(1, 2), Vector2i(-1, 2), Vector2i(1, -2), Vector2i(-1, -2)]
## Quantas células além do limite a forma continua, para a borda sair suave.
const BORDA := 2.0

var janela: Janela
var celulas := PackedInt32Array()    # números das células do território
var limite := 0.0                    # distância da célula mais longe

var _distancia := PackedFloat64Array()
var _livre := PackedByteArray()      # 1 = dá para ocupar
var _aspero := PackedFloat32Array()  # dificuldade de cada célula: borda irregular


static func raio_inicial() -> float:
	return Config.numero("territorio", "raio_inicial_celulas") + 0.5


## Até onde a área pode se esticar a partir da capital, em células.
static func alcance() -> int:
	return ceili(raio_inicial() * Config.numero("territorio", "esticar_maximo"))


func _init(centro: Vector2i) -> void:
	var raio := raio_inicial()
	janela = Janela.new(centro, alcance())
	_espalhar(roundi(PI * raio * raio))


## Quanto cada célula está dentro da área: acima de 0,5 = dentro, 0 = longe.
## A prévia usa esta rampa para se moldar aos poucos.
func forma() -> PackedFloat32Array:
	var f := PackedFloat32Array()
	f.resize(janela.total())
	for i in f.size():
		if _distancia[i] < INF:
			f[i] = clampf(0.5 + (limite - _distancia[i]) / (2.0 * BORDA), 0.0, 0.48)
	for i in celulas:
		f[i] = clampf(0.5 + (limite - _distancia[i]) / (2.0 * BORDA), 0.52, 1.0)
	return f


func _espalhar(quantas: int) -> void:
	_distancia.resize(janela.total())
	_distancia.fill(INF)
	_marcar_livres()
	if _livre[janela.meio] == 0:
		return
	var saltos := PASSOS.map(func(p: Vector2i) -> int: return p.y * janela.lado + p.x)
	var tamanhos := PASSOS.map(func(p: Vector2i) -> float: return p.length())
	var fila := FilaPrioridade.new()
	_distancia[janela.meio] = 0.0
	fila.por(0.0, janela.meio)
	while not fila.vazia():
		var d := fila.menor_valor()
		var i := fila.tirar()
		if d > _distancia[i]:
			continue
		if celulas.size() < quantas:
			celulas.append(i)
			limite = d
		elif d > limite + BORDA:
			break
		for k in PASSOS.size():
			var n: int = i + saltos[k]
			var nova: float = d + tamanhos[k] * _aspero[n]
			if _livre[n] == 1 and nova < _distancia[n] and _caminho_livre(i, PASSOS[k]):
				_distancia[n] = nova
				fila.por(nova, n)


# A beirada da janela fica fechada, para a busca nunca sair dela.
func _marcar_livres() -> void:
	var irregular := Config.numero("territorio", "irregularidade_inicial")
	_livre.resize(janela.total())
	_aspero.resize(janela.total())
	for y in range(2, janela.lado - 2):
		for x in range(2, janela.lado - 2):
			var i := y * janela.lado + x
			_livre[i] = 1 if janela.livre(i) else 0
			_aspero[i] = 1.0 + irregular * Territorio.ruido.get_noise_2dv(janela.celula(i))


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
