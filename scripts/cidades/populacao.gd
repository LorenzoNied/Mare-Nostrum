# populacao.gd — a conta de um dia na vida de uma cidade: o povo come e
# cresce conforme a comida em estoque, medida em dias de consumo. Depois
# consome os bens que a categoria pede (Necessidades). A felicidade e os
# bens necessários (Estatisticas) aceleram ou freiam o crescimento; a água
# só acelera.
# A comida é contada em pontos (1 batata = 1; 1 pão = 9; ver [alimentos]).
class_name Populacao


static func passar_dia(c: Cidade) -> void:
	if c.crescimento_rapido:   # debug: cresce depressa sem gastar comida
		c.populacao *= 1.0 + Config.numero("populacao", "taxa_rapida")
		return
	if c.estoque.pontos_de_comida() <= 0.0:   # fome: a população diminui
		Necessidades.consumir(c)
		c.populacao = maxf(1.0, c.populacao * (1.0 - Config.numero("populacao", "queda_sem_comida")))
		return
	var taxa := taxa_de_crescimento(c.dias_de_comida())
	c.estoque.tirar_comida(c.consumo_diario())
	Necessidades.consumir(c)
	c.populacao *= 1.0 + taxa * Estatisticas.fator_crescimento(c)


## Crescimento por dia conforme os dias de comida no início do dia.
static func taxa_de_crescimento(dias: float) -> float:
	if dias < Config.numero("populacao", "dias_pouca"):
		return 0.0
	if dias < Config.numero("populacao", "dias_media"):
		return Config.numero("populacao", "taxa_pouca")
	if dias < Config.numero("populacao", "dias_boa"):
		return Config.numero("populacao", "taxa_media")
	return Config.numero("populacao", "taxa_boa")
