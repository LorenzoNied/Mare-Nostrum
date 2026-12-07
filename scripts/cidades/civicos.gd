# civicos.gd — a manutenção das construções da cidade (termas gastam madeira,
# templos gastam velas...). Na virada do dia cada uma tira do estoque o que
# precisa; sem isso, o efeito some (Edificio.efeito dá 0) até ela voltar.
class_name Civicos


static func manter(c: Cidade) -> void:
	for e in c.edificios:
		if not e.civico() or e.estado != Edificio.Estado.ATIVO or not e.tipo.has("manutencao"):
			continue
		e.parada = _falta(c, e)
		if e.parada == "":
			for item: String in e.tipo.manutencao:
				c.estoque.tirar(item, float(e.tipo.manutencao[item]))


# Ex.: "Templo sem velas: efeito desligado. Disponível 0 de 0,5." ("" = tem tudo)
static func _falta(c: Cidade, e: Edificio) -> String:
	for item: String in e.tipo.manutencao:
		var precisa := float(e.tipo.manutencao[item])
		if c.estoque.quantidade(item) < precisa - Producao.FOLGA:
			return "%s sem %s: efeito desligado. Disponível %s de %s por dia." % [e.nome(), Itens.nome(item).to_lower(),
				Formato.decimal(c.estoque.quantidade(item)), Formato.decimal(precisa)]
	return ""
