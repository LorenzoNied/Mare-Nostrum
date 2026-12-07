# impostos.gd — o ouro que o povo paga ao reino na virada do dia: uma base
# por habitante, aumentada pelos bens desejados atendidos e pela
# atratividade da cidade (templos, monumentos, jardins) e cortada quando o
# povo está infeliz. Os números ficam no balanco.cfg [impostos].
class_name Impostos


## A conta do dia, para cobrar e para o painel explicar:
## { base, desejos, atratividade, felicidade (multiplicador), total }.
static func conta(c: Cidade) -> Dictionary:
	var base := c.habitantes() * Config.numero("impostos", "por_habitante")
	var desejos := c.desejos_atendidos * Config.numero("impostos", "bonus_desejos")
	var pede := c.populacao / 100.0 * Config.numero("impostos", "atratividade_por_100")
	var parte := 1.0 if pede <= 0.0 else minf(1.0, Estatisticas.atratividade(c) / pede)
	var atratividade := parte * Config.numero("impostos", "bonus_atratividade")
	var felicidade := corte_da_felicidade(float(Estatisticas.felicidade(c).total) * 100.0)
	return { "base": base, "desejos": desejos, "atratividade": atratividade, "felicidade": felicidade,
		"total": base * (1.0 + desejos + atratividade) * felicidade }


## Multiplicador do imposto pela felicidade (0 a 100): 1 até o corte, e cai
## até imposto_infeliz com felicidade 0.
static func corte_da_felicidade(felicidade: float) -> float:
	var corte := Config.numero("impostos", "felicidade_sem_corte")
	if felicidade >= corte:
		return 1.0
	return lerpf(Config.numero("impostos", "imposto_infeliz"), 1.0, felicidade / corte)


## Cobra o dia: o ouro vai para o reino e fica anotado na cidade.
static func cobrar(c: Cidade) -> void:
	c.imposto = float(conta(c).total)
	c.reino.ouro += c.imposto


## Quanto o reino recebe por dia, somando as cidades (pela última cobrança).
static func do_reino(cidades: Array[Cidade]) -> float:
	var total := 0.0
	for c in cidades:
		total += c.imposto
	return total
