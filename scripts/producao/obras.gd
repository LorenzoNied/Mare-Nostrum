# obras.gd — construir, ligar e desligar edifícios de uma cidade e trocar a
# receita. Ao confirmar a obra, confere e reserva juntos o lugar (área,
# vaga de água ou de jazida), o espaço urbano, os materiais e a equipe.
# Desligar libera a equipe e mantém o espaço. Destruir libera tudo e devolve
# parte do custo.
class_name Obras


## O que falta para construir (vazio = pode). Mostra a diferença exata.
static func faltas(c: Cidade, t: Dictionary) -> Array[String]:
	var f: Array[String] = []
	if t.has("limite"):
		var iguais := c.edificios.filter(func(e: Edificio) -> bool: return e.tipo.id == t.id).size()
		if iguais >= int(t.limite):
			f.append("só pode haver %d nesta cidade" % int(t.limite) if int(t.limite) > 1 else "já existe um(a) %s nesta cidade" % t.nome)
	if Lugares.melhor(c, t).is_empty():
		f.append(Lugares.motivo(c, t))
	var espaco := int(t.espaco)
	if c.espaco_livre() < espaco:
		f.append("falta espaço urbano: precisa %d, livre %d" % [espaco, c.espaco_livre()])
	for m: String in t.custo:
		var custo := float(t.custo[m])
		if c.estoque.quantidade(m) < custo:
			f.append("faltam %s de %s" % [Formato.numero(ceilf(custo - c.estoque.quantidade(m))), Itens.nome(m).to_lower()])
	var gente := int(t.empregos)
	if c.moradores_livres() < gente:
		f.append("faltam %d pessoas livres (precisa %d, livres %d)" % [gente - c.moradores_livres(), gente, c.moradores_livres()])
	return f


## Começa a obra no melhor lugar, com a primeira receita. Null se faltar algo.
static func construir(c: Cidade, t: Dictionary) -> Edificio:
	if not faltas(c, t).is_empty():
		return null
	for m: String in t.custo:
		c.estoque.tirar(m, float(t.custo[m]))
	var lugar := Lugares.melhor(c, t)
	var e := Edificio.new()
	e.tipo = t
	e.receita = {} if Catalogo.eh_civico(t) else Catalogo.receitas_de(t)[0]
	e.bioma = lugar.bioma
	e.vaga = lugar.vaga
	e.fator = lugar.fator
	c.edificios.append(e)
	return e


## Desliga (libera a equipe) ou religa (se houver moradores livres).
static func alternar(c: Cidade, e: Edificio) -> bool:
	if e.estado == Edificio.Estado.ATIVO:
		e.estado = Edificio.Estado.DESLIGADO
		return true
	if e.estado == Edificio.Estado.DESLIGADO and c.moradores_livres() >= e.equipe_do_nivel(e.nivel + (1 if e.evoluindo else 0)):
		e.estado = Edificio.Estado.ATIVO
		return true
	return false


## O que volta ao destruir: tudo, se ainda está em obra; senão a parte
## [armazem] devolve_ao_destruir do custo da obra (arredondada para baixo).
static func devolucao(e: Edificio) -> Dictionary:
	var parte := 1.0 if e.estado == Edificio.Estado.OBRA else Config.numero("armazem", "devolve_ao_destruir")
	var volta := {}
	for m: String in e.tipo.custo:
		var n := floorf(float(e.tipo.custo[m]) * parte)
		if n > 0.0:
			volta[m] = n
	return volta


## Destrói o edifício: some da cidade (gente, espaço e lugar ficam livres;
## o lote em andamento se perde) e devolve parte do custo ao estoque.
static func destruir(c: Cidade, e: Edificio) -> void:
	var volta := devolucao(e)
	for m: String in volta:
		c.estoque.guardar(m, volta[m])
	c.edificios.erase(e)


## Pede outra receita; vale a partir do dia seguinte (o lote atual termina).
static func trocar_receita(e: Edificio, r: Dictionary) -> void:
	e.receita_amanha = {} if r.id == e.receita.id else r


## Previsão para o jogador, antes da obra. Ex.: "Planície fértil: −95%. Produção
## prevista: 0,5 pedra/dia (base 10). Primeira pedra em 2 dias (20 s) de operação."
static func previsao(c: Cidade, t: Dictionary, bioma: int) -> String:
	var r: Dictionary = Catalogo.receitas_de(t)[0]
	var produto: String = r.saidas.keys()[0]
	var base := float(r.saidas[produto])
	var f := Lugares.fator(c, t, bioma)
	var bonus := roundi((f - 1.0) * 100.0)
	var texto := "%s: %s. Produção prevista: %s %s/dia (base %s)." % [Biomas.nome(bioma),
		"base" if bonus == 0 else ("%+d%%" % bonus).replace("-", "−"), Formato.decimal(base * f),
		Itens.nome(produto).to_lower(), Formato.decimal(base)]
	if base * f < 1.0 and base * f > 0.0:
		var dias := ceili(1.0 / (base * f) - Producao.FOLGA)
		texto += " Primeira %s em %d dias (%d s) de operação." % [Itens.nome(produto).to_lower(), dias,
			dias * int(Config.numero("tempo", "segundos_por_dia"))]
	return texto
