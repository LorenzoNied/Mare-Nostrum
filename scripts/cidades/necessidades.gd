# necessidades.gd — os bens que o povo de cada categoria pede além da
# comida, por 100 habitantes por dia (producao.cfg [necessidades] e
# [desejos]). Necessários (túnica, louça, vinho...) fazem a população
# crescer mais; desejados (sal, mel, joias...) não são obrigatórios, mas
# aumentam o imposto e a felicidade. Na virada do dia o povo consome o que
# houver: primeiro os necessários. A parte atendida (0 a 1) de cada lista
# fica na cidade. Faltar bem não mata ninguém.
class_name Necessidades


## Os necessários que a cidade pede hoje: { item: quantidade por dia }.
static func pedido(c: Cidade) -> Dictionary:
	return _somar(c, Catalogo.necessidades(), {})


## Os desejados que a cidade pede hoje (sem os que já são necessários).
static func desejos(c: Cidade) -> Dictionary:
	return _somar(c, Catalogo.desejos(), pedido(c))


## Tira do estoque o que houver dos dois pedidos e guarda em c.satisfacao
## (necessários) e c.desejos_atendidos (desejados) a média, item a item, da
## parte atendida; em c.atendidos fica a parte de cada item, para o painel.
static func consumir(c: Cidade) -> void:
	c.atendidos = {}
	c.satisfacao = _consumir_lista(c, pedido(c))
	c.desejos_atendidos = _consumir_lista(c, desejos(c))


static func _consumir_lista(c: Cidade, lista: Dictionary) -> float:
	if lista.is_empty():
		return 1.0
	var soma := 0.0
	for item: String in lista:
		var n := minf(c.estoque.quantidade(item), lista[item])
		c.estoque.tirar(item, n)
		c.atendidos[item] = n / lista[item]
		soma += n / lista[item]
	return soma / lista.size()


# Soma os níveis que a cidade já alcançou, sem os itens de "fora".
static func _somar(c: Cidade, tabela: Dictionary, fora: Dictionary) -> Dictionary:
	var total := {}
	for nivel: int in tabela:
		if c.nivel() < nivel:
			continue
		for item: String in tabela[nivel]:
			if not fora.has(item):
				total[item] = total.get(item, 0.0) + float(tabela[nivel][item]) * c.populacao / 100.0
	return total
