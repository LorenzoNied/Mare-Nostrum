# armazem.gd — quanto cabe de cada item numa cidade. Toda cidade guarda um
# pouco de cada item ([armazem] base no balanco.cfg); celeiros, depósitos e
# armazéns de mercadorias prontos somam espaço para a família de itens que
# guardam (producao.cfg). Item cheio = a produção dele para.
class_name Armazem

const NOMES := { "celeiro": "celeiro", "deposito": "depósito", "mercadorias": "armazém de mercadorias" }


## Quanto cabe do item na cidade (o mesmo para todos os itens da família).
static func capacidade(c: Cidade, item: String) -> float:
	return capacidade_do_tipo(c, Catalogo.armazem_do_item(item))


## Quanto cabe de cada item do tipo de armazém (celeiro, deposito, mercadorias).
static func capacidade_do_tipo(c: Cidade, tipo_armazem: String) -> float:
	var total := Config.numero("armazem", "base")
	for e in c.edificios:
		total += espaco_do_edificio(e, tipo_armazem)
	return total


## Quanto o edifício pronto soma ao tipo de armazém (0 se não for dele).
static func espaco_do_edificio(e: Edificio, tipo_armazem: String) -> float:
	if e.tipo.get("guarda", "") != tipo_armazem or e.estado == Edificio.Estado.OBRA:
		return 0.0
	return float(e.tipo.capacidade[e.nivel - 1])


## Quanto ainda cabe do item.
static func livre(c: Cidade, item: String) -> float:
	return maxf(0.0, capacidade(c, item) - c.estoque.quantidade(item))


static func cheio(c: Cidade, item: String) -> bool:
	return livre(c, item) < 0.5


## Guarda até onde couber; o resto se perde. Devolve quanto guardou.
static func guardar(c: Cidade, item: String, n: float) -> float:
	var cabe := minf(n, livre(c, item))
	c.estoque.guardar(item, cabe)
	return cabe


## Ex.: "Serraria parada: depósito cheio de tábuas (300 de 300)." ("" = cabe)
static func motivo_cheio(c: Cidade, e: Edificio, itens: Array) -> String:
	for item: String in itens:
		if cheio(c, item):
			return "%s parada: %s cheio de %s (%s de %s)." % [e.nome(), NOMES[Catalogo.armazem_do_item(item)],
				Itens.nome(item).to_lower(), Formato.numero(floorf(c.estoque.quantidade(item))),
				Formato.numero(capacidade(c, item))]
	return ""


## O item mais cheio, para a barra do painel: [item, quantidade, capacidade].
static func mais_cheio(c: Cidade) -> Array:
	var melhor: Array = ["", 0.0, 1.0]
	for item in c.estoque.itens():
		var cap := capacidade(c, item)
		var q := c.estoque.quantidade(item)
		if q / cap > melhor[1] / melhor[2]:
			melhor = [item, q, cap]
	return melhor
