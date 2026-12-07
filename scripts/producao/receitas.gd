# receitas.gd — textos das receitas para o jogador.
# Ex.: "3 uva + 1 barril → 1 vinho em 2 dias" / "3 uva por dia".
class_name Receitas


static func descrever(r: Dictionary) -> String:
	if r.entradas.is_empty():
		return "%s por dia" % lista(r.saidas)
	return "%s → %s em %s dia%s" % [lista(r.entradas), lista(r.saidas), Formato.decimal(float(r.dias)),
		"" if float(r.dias) == 1.0 else "s"]


## Ex.: "2 tábuas + 1 ferro".
static func lista(itens: Dictionary) -> String:
	var partes: Array[String] = []
	for item: String in itens:
		partes.append("%s %s" % [Formato.decimal(float(itens[item])), Itens.nome(item).to_lower()])
	return " + ".join(partes)
