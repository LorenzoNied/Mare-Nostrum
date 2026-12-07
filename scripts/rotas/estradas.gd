# estradas.gd — as marcas que as carroças deixam no terreno. Cada trecho
# (dois pontos vizinhos da malha) conta as passagens de carroça; com mais
# passagens ele sobe de nível (0 = sem estrada, até 4), e as carroças
# passam mais rápido e gastam menos comida ali ([estradas]).
class_name Estradas
extends RefCounted

const NIVEL_MAXIMO := 4

var passagens := {}         # Vector4i(trecho) -> passagens de carroça
var _nivel_do_ponto := {}   # ponto -> maior nível dos trechos que tocam nele


## Chave do trecho entre dois pontos (a mesma nos dois sentidos).
static func trecho(a: Vector2i, b: Vector2i) -> Vector4i:
	return Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)


func nivel(a: Vector2i, b: Vector2i) -> int:
	return nivel_por_passagens(passagens.get(trecho(a, b), 0))


func nivel_do_ponto(p: Vector2i) -> int:
	return _nivel_do_ponto.get(p, 0)


## Carroças passaram pelo trecho: a marca fica mais forte.
func passar(a: Vector2i, b: Vector2i, carrocas: int) -> void:
	var t := trecho(a, b)
	passagens[t] = passagens.get(t, 0) + carrocas
	var n := nivel_por_passagens(passagens[t])
	for p in [a, b]:
		_nivel_do_ponto[p] = maxi(_nivel_do_ponto.get(p, 0), n)


func limpar() -> void:
	passagens.clear()
	_nivel_do_ponto.clear()


static func nivel_por_passagens(n: int) -> int:
	var nivel := 0
	for k in range(1, NIVEL_MAXIMO + 1):
		if n >= Config.numero("estradas", "passagens_nivel_%d" % k):
			nivel = k
	return nivel


## Quanto mais rápido se anda num trecho deste nível (1 = sem estrada).
static func rapidez(n: int) -> float:
	return Config.numero("estradas", "rapidez_nivel_%d" % n)


## Parte da comida gasta num trecho deste nível (1 = sem estrada).
static func gasto(n: int) -> float:
	return Config.numero("estradas", "comida_nivel_%d" % n)
