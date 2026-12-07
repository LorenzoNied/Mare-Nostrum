# jazidas.gd — as jazidas reais de minério, mármore e gemas (lista no
# producao.cfg), marcadas no mapa na terra habitável mais perto da posição
# real. Elas são o centro mais rico do minério (Riqueza); as minas cabem
# em qualquer terra da cidade que tenha o minério.
class_name Jazidas

static var _celulas := {}   # id -> célula no mapa (-1, -1 = não achou terra)


## A célula da jazida: a terra habitável mais perto da posição real.
static func celula(j: Dictionary) -> Vector2i:
	if not _celulas.has(j.id):
		_celulas[j.id] = _achar_terra(DadosMapa.celula_de(float(j.lon), float(j.lat)))
	return _celulas[j.id]


# Procura em quadrados cada vez maiores a primeira célula que dá para ocupar.
static func _achar_terra(alvo: Vector2i) -> Vector2i:
	var raio := int(Config.numero("jazidas", "busca_raio"))
	for r in raio + 1:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var p := alvo + Vector2i(x, y)
				if DadosMapa.dentro(p) and _ocupavel(DadosMapa.amostra(p)):
					return p
	return Vector2i(-1, -1)


static func _ocupavel(a: PackedByteArray) -> bool:
	return (a[2] & DadosMapa.F_TERRA) and not (a[2] & (DadosMapa.F_RIO | DadosMapa.F_LAGO)) \
		and Territorio.custos[a[0]] >= 0.0


## O item que sai das minas deste minério (ex.: "prata" -> "minerio_prata").
static func produto(minerio: String) -> String:
	for t: Dictionary in Catalogo.edificios():
		if t.get("jazida", "") == minerio:
			return Catalogo.receitas_de(t)[0].saidas.keys()[0]
	return ""
