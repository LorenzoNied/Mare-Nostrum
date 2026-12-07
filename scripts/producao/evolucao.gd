# evolucao.gd — evoluir um edifício para o próximo nível (até [evolucao]
# niveis no producao.cfg, ou o "niveis" do próprio tipo, como nos armazéns). Custa materiais (cada nível mais caro), dias de
# obra e mais gente; durante a obra ele continua no nível antigo.
class_name Evolucao


static func maximo(t: Dictionary) -> int:
	return int(t.get("niveis", Catalogo.evolucao("niveis")))


## Materiais para chegar ao nível "destino": fração da soma do custo da obra.
static func custo(t: Dictionary, destino: int) -> Dictionary:
	var soma := 0.0
	for m: String in t.custo:
		soma += float(t.custo[m])
	var fracoes: Dictionary = Catalogo.evolucao("custo_nivel_%d" % destino)
	var minimo := float(Catalogo.evolucao("custo_minimo"))
	var total := {}
	for m: String in fracoes:
		total[m] = maxf(minimo, ceilf(soma * float(fracoes[m])))
	return total


## Dias de obra para chegar ao nível "destino".
static func dias(t: Dictionary, destino: int) -> float:
	return float(t.dias_obra) * float(Catalogo.evolucao("dias_nivel_%d" % destino))


## O que falta para evoluir (vazio = pode).
static func faltas(c: Cidade, e: Edificio) -> Array[String]:
	var f: Array[String] = []
	if e.nivel >= maximo(e.tipo):
		f.append("já está no nível máximo")
		return f
	if e.evoluindo or e.estado == Edificio.Estado.OBRA:
		f.append("já está em obra")
		return f
	var preco := custo(e.tipo, e.nivel + 1)
	for m: String in preco:
		if c.estoque.quantidade(m) < preco[m]:
			f.append("faltam %s de %s" % [Formato.numero(ceilf(preco[m] - c.estoque.quantidade(m))), Itens.nome(m).to_lower()])
	var mais := e.equipe_do_nivel(e.nivel + 1) - e.equipe_do_nivel(e.nivel)
	if e.estado == Edificio.Estado.ATIVO and c.moradores_livres() < mais:
		f.append("faltam %d pessoas livres (precisa +%d, livres %d)" % [mais - c.moradores_livres(), mais, c.moradores_livres()])
	return f


## Paga e começa a obra de evolução. False se faltar algo.
static func evoluir(c: Cidade, e: Edificio) -> bool:
	if not faltas(c, e).is_empty():
		return false
	var preco := custo(e.tipo, e.nivel + 1)
	for m: String in preco:
		c.estoque.tirar(m, preco[m])
	e.evoluindo = true
	e.evolucao_segundos = 0.0
	return true


## Nível em algarismo romano (I, II, III...).
static func romano(n: int) -> String:
	return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][clampi(n, 1, 10) - 1]
