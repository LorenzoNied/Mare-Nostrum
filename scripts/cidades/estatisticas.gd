# estatisticas.gd — as estatísticas de uma cidade, calculadas na hora a
# partir das construções cívicas, dos bens e da comida:
#   felicidade (0 a 1)  — acelera ou freia o crescimento (e corta o imposto);
#   bens necessários    — acelera o crescimento;
#   água (pessoas)      — não se guarda: só acelera o crescimento;
#   desenvolvimento     — níveis I a V, bônus na produção de tudo;
#   atratividade        — aumenta o imposto (Impostos).
# Os números das contas ficam no balanco.cfg ([felicidade], [necessarios],
# [agua], [desenvolvimento]); os efeitos de cada construção, no producao.cfg.
class_name Estatisticas


## Soma de um efeito (água, lazer, religião, atratividade, desenvolvimento) das
## construções ativas e mantidas da cidade, no ritmo da equipe de cada uma.
static func efeito(c: Cidade, chave: String) -> float:
	var total := 0.0
	Trabalho.distribuir(c)   # o efeito depende da equipe de cada construção
	for e in c.edificios:
		total += e.efeito(chave)
	return total


## Pessoas abastecidas pelos poços, fontes, cisternas e aquedutos.
static func agua(c: Cidade) -> float:
	return efeito(c, "agua")


## Bônus de crescimento da água (0 a [agua] bonus_maximo): proporcional à
## parte da população abastecida.
static func bonus_agua(c: Cidade) -> float:
	var parte := 1.0 if c.populacao <= 0.0 else minf(1.0, agua(c) / c.populacao)
	return Config.numero("agua", "bonus_maximo") * parte


static func atratividade(c: Cidade) -> float:
	return efeito(c, "atratividade")


## Pontos de desenvolvimento: construções + a categoria da cidade.
static func pontos_desenvolvimento(c: Cidade) -> float:
	return efeito(c, "desenvolvimento") + c.nivel() * Config.numero("desenvolvimento", "pontos_por_nivel_da_cidade")


## Nível de desenvolvimento (1 a [desenvolvimento] niveis).
static func nivel_desenvolvimento(c: Cidade) -> int:
	var pontos := pontos_desenvolvimento(c)
	var n := 1
	for k in range(2, int(Config.numero("desenvolvimento", "niveis")) + 1):
		if pontos >= Config.numero("desenvolvimento", "nivel_%d" % k):
			n = k
	return n


## Pontos que faltam para o próximo nível (0 = já no máximo).
static func falta_para_proximo(c: Cidade) -> float:
	var n := nivel_desenvolvimento(c)
	if n >= int(Config.numero("desenvolvimento", "niveis")):
		return 0.0
	return Config.numero("desenvolvimento", "nivel_%d" % (n + 1)) - pontos_desenvolvimento(c)


## Multiplicador da produção de todos os edifícios (1 no nível I).
static func bonus_producao(c: Cidade) -> float:
	return 1.0 + Config.numero("desenvolvimento", "bonus_por_nivel") * (nivel_desenvolvimento(c) - 1)


## Felicidade de 0 a 1, com as partes da conta para o painel explicar:
## { "total": 0.64, "partes": [["Base", 30.0], ["Bens", 15.0], ...] } (em pontos de 0 a 100).
static func felicidade(c: Cidade) -> Dictionary:
	var partes: Array = [["Base", Config.numero("felicidade", "base")],
		["Bens desejados", c.desejos_atendidos * Config.numero("felicidade", "peso_desejos")],
		["Lazer", _cobertura(c, "lazer") * Config.numero("felicidade", "peso_lazer")],
		["Religião", _cobertura(c, "religiao") * Config.numero("felicidade", "peso_religiao")]]
	if c.estoque.pontos_de_comida() <= 0.0:
		partes.append(["Fome", -Config.numero("felicidade", "fome")])
	var total := 0.0
	for p: Array in partes:
		total += p[1]
	return { "total": clampf(total / 100.0, 0.0, 1.0), "partes": partes }


## Quanto o crescimento do dia é multiplicado pela felicidade, pelos bens
## necessários e pela água.
static func fator_crescimento(c: Cidade) -> float:
	var minimo := Config.numero("felicidade", "crescimento_minimo")
	var f := minimo + (Config.numero("felicidade", "crescimento_maximo") - minimo) * float(felicidade(c).total)
	return f * fator_necessarios(c) * (1.0 + bonus_agua(c))


## Multiplicador do crescimento pelos bens necessários atendidos ontem.
static func fator_necessarios(c: Cidade) -> float:
	return lerpf(Config.numero("necessarios", "crescimento_sem"), Config.numero("necessarios", "crescimento_com"), c.satisfacao)


## Parte (0 a 1) do lazer ou da religião que a população pede que está atendida.
static func _cobertura(c: Cidade, chave: String) -> float:
	var pede := c.populacao / 100.0 * Config.numero("felicidade", chave + "_por_100")
	return 1.0 if pede <= 0.0 else minf(1.0, efeito(c, chave) / pede)
