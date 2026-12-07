# producao.gd — o relógio da produção de uma cidade. A cada tique, os
# edifícios trabalham (no ritmo da equipe que têm: Trabalho); na virada do dia entregam
# o que ficou pronto. A ordem da virada (a cidade chama nesta ordem):
#   1. entregar  — produção concluída entra no estoque; obras terminam;
#   2. o povo come, consome e cresce (Populacao);
#   3. comecar_lotes — oficinas reservam os insumos dos lotes novos.
# Assim a farinha entregue hoje abastece a próxima fornada. Só se guarda
# até a capacidade do armazém (Armazem): item cheio para a produção dele.
class_name Producao

const FOLGA := 0.0001   # contas com frações: 1,9999 conta como 2


## Os edifícios trabalham "segundos" de jogo.
static func trabalhar(c: Cidade, segundos: float) -> void:
	Trabalho.distribuir(c)
	var bonus := Estatisticas.bonus_producao(c)   # o desenvolvimento acelera tudo
	var dia := Config.numero("tempo", "segundos_por_dia")
	for e in c.edificios:
		var ritmo := e.ritmo()   # obra e evolução também andam devagar sem gente
		var equipe := ritmo * bonus
		match e.estado:
			Edificio.Estado.OBRA:
				e.obra_segundos += segundos * ritmo
			Edificio.Estado.ATIVO, Edificio.Estado.DESLIGADO:
				if e.evoluindo:
					e.evolucao_segundos += segundos * ritmo
				if e.estado == Edificio.Estado.DESLIGADO or e.civico():
					continue
				if e.continua():
					if e.parada != "":   # armazém cheio
						continue
					for item: String in e.receita.saidas:
						e.progresso[item] = e.progresso.get(item, 0.0) + e.por_dia(item) * equipe * segundos / dia
				elif e.lote:
					e.lote_segundos += segundos * equipe


## 1. Virada do dia: atualiza o rendimento das minas (riqueza das terras),
## entrega unidades inteiras (a fração fica no edifício),
## fecha lotes prontos, termina obras e evoluções e aplica as trocas de receita.
static func entregar(c: Cidade) -> void:
	var dia := Config.numero("tempo", "segundos_por_dia")
	for e in c.edificios:
		if e.tipo.has("jazida"):   # a cidade cresceu ou perdeu terra: a riqueza muda
			e.fator = Riqueza.fator(c, e.tipo.jazida)
		if e.estado == Edificio.Estado.OBRA:
			if e.obra_segundos >= float(e.tipo.dias_obra) * dia - FOLGA:
				e.estado = Edificio.Estado.ATIVO
			continue
		if e.continua():
			for item: String in e.progresso:
				var n := floorf(e.progresso[item] + FOLGA)
				if n > 0.0:
					Armazem.guardar(c, item, n)
					e.progresso[item] = maxf(0.0, e.progresso[item] - n)
		elif e.lote and e.lote_segundos >= e.dias_lote() * dia - FOLGA:
			for item: String in e.receita.saidas:
				Armazem.guardar(c, item, e.saida(item))
			e.lote = false
			e.sobra = maxf(0.0, e.lote_segundos - e.dias_lote() * dia)   # lote rápido: o tempo que passou vale para o próximo
		if e.evoluindo and e.evolucao_segundos >= Evolucao.dias(e.tipo, e.nivel + 1) * dia - FOLGA:
			e.nivel += 1
			e.evoluindo = false
		if not e.receita_amanha.is_empty() and not e.lote:
			e.receita = e.receita_amanha
			e.receita_amanha = {}
			e.progresso = {}
			e.sobra = 0.0
			e.parada = ""


## 3. Oficinas paradas começam um lote novo se houver todos os insumos
## (tirados de uma vez, já no começo) e espaço no armazém para o que fazem.
## Sem isso, anotam o motivo. A produção contínua para com o armazém cheio.
## Num nível alto o lote é mais curto que um dia: a sobra de tempo do lote
## anterior conta para o novo (e pode até fechar um lote inteiro na hora).
static func comecar_lotes(c: Cidade) -> void:
	var dia := Config.numero("tempo", "segundos_por_dia")
	for e in c.edificios:
		if e.continua():
			e.parada = Armazem.motivo_cheio(c, e, e.receita.saidas.keys())
			continue
		if e.civico() or e.estado != Edificio.Estado.ATIVO or e.lote:
			continue
		while true:
			e.parada = Armazem.motivo_cheio(c, e, e.receita.saidas.keys())
			if e.parada == "":
				e.parada = _falta_insumo(c, e)
			if e.parada != "":
				e.sobra = 0.0
				break
			for item: String in e.receita.entradas:
				c.estoque.tirar(item, e.entrada(item))
			if e.sobra < e.dias_lote() * dia - FOLGA:
				e.lote = true
				e.lote_segundos = e.sobra
				e.sobra = 0.0
				break
			e.sobra -= e.dias_lote() * dia   # deu tempo de um lote inteiro
			for item: String in e.receita.saidas:
				Armazem.guardar(c, item, e.saida(item))


## Quanto o edifício ativo rende de cada item por dia (negativo = gasta),
## com a equipe completa. Lotes contam pela média; edifício parado (falta
## de insumo, armazém cheio) não conta.
static func saldo_por_dia(e: Edificio) -> Dictionary:
	var saldo := {}
	if e.estado != Edificio.Estado.ATIVO or e.civico() or (not e.lote and e.parada != ""):
		return saldo
	if e.continua():
		for item: String in e.receita.saidas:
			saldo[item] = e.por_dia(item)
		return saldo
	var dias := e.dias_lote()
	for item: String in e.receita.saidas:
		saldo[item] = e.saida(item) / dias
	for item: String in e.receita.entradas:
		saldo[item] = saldo.get(item, 0.0) - e.entrada(item) / dias
	return saldo


## Quanto cada item da cidade sobe (+) ou desce (−) por dia com a
## produção de hoje (equipe de cada edifício e desenvolvimento) e a manutenção das
## construções da cidade. Não conta o que o povo come e consome.
static func saldo_da_cidade(c: Cidade) -> Dictionary:
	var saldo := {}
	Trabalho.distribuir(c)
	var bonus := Estatisticas.bonus_producao(c)
	for e in c.edificios:
		var deste := saldo_por_dia(e)
		for item: String in deste:
			saldo[item] = saldo.get(item, 0.0) + deste[item] * e.ritmo() * bonus
		if e.civico() and e.estado == Edificio.Estado.ATIVO and e.tipo.has("manutencao"):
			for item: String in e.tipo.manutencao:
				saldo[item] = saldo.get(item, 0.0) - float(e.tipo.manutencao[item])
	return saldo


## Pontos de comida que os edifícios ativos devem render por dia (já tirando
## o alimento que as oficinas gastam, como o trigo do moinho).
static func comida_por_dia(c: Cidade) -> float:
	var total := 0.0
	Trabalho.distribuir(c)
	for e in c.edificios:
		var saldo := saldo_por_dia(e)
		for item: String in saldo:
			total += saldo[item] * Itens.pontos(item) * e.ritmo()
	return total * Estatisticas.bonus_producao(c)


# Ex.: "Padaria aguardando farinha. Disponível 1 de 3." ("" = tem tudo)
static func _falta_insumo(c: Cidade, e: Edificio) -> String:
	for item: String in e.receita.entradas:
		var precisa := e.entrada(item)
		var tem := c.estoque.quantidade(item)
		if tem < precisa - FOLGA:
			return "%s aguardando %s. Disponível %s de %s." % [e.nome(), Itens.nome(item).to_lower(),
				Formato.numero(floorf(tem)), Formato.numero(precisa)]
	return ""
