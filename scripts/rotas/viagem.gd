# viagem.gd — as contas de uma viagem de carroça, usadas pelo comboio de
# verdade e pela previsão da janela Exportar (as duas dão o mesmo número):
#   trecho     — dias e comida (por carroça) entre dois pontos vizinhos;
#   paradas    — cidades do reino por onde o caminho passa;
#   pegar      — quanta comida pegar numa parada (o que falta até o fim da
#                perna e, na ida, também a volta; com folga, sem levar mais
#                que uma parte da cidade);
#   prever     — simula uma perna inteira sem mexer em nada.
class_name Viagem

const FOLGA := 0.0001


## Vector2(dias, comida por carroça) para ir de a até b (vizinhos).
static func trecho(a: Vector2i, b: Vector2i, estradas: Estradas) -> Vector2:
	var km := Malha.km_do_passo() * (1.41421 if a.x != b.x and a.y != b.y else 1.0)
	var terreno := (Malha.custo_de_andar(a) + Malha.custo_de_andar(b)) / 2.0
	var n := estradas.nivel(a, b)
	var dias := km * terreno / (Config.numero("rotas", "km_por_dia") * Estradas.rapidez(n))
	return Vector2(dias, dias * Config.numero("rotas", "comida_por_carroca") * Estradas.gasto(n))


## Cidades do reino por onde o caminho passa: índice do ponto -> Cidade.
static func paradas(caminho: Array[Vector2i], reino: Reino) -> Dictionary:
	var raio := Config.numero("rotas", "raio_da_parada_km") / Malha.km_do_passo()
	var achadas := {}
	for c: Cidade in Cidades.do_reino(reino):
		var alvo := Vector2(c.celula) / Malha.passo()
		var melhor := -1
		for k in caminho.size():
			var d := Vector2(caminho[k]).distance_to(alvo)
			if d <= raio and (melhor < 0 or d < Vector2(caminho[melhor]).distance_to(alvo)):
				melhor = k
		if melhor >= 0:
			achadas[melhor] = c
	return achadas


## Comida (pontos) que o comboio come do ponto "de" até o fim da perna.
static func comida_ate_o_fim(perna: Array[Vector2i], de: int, carrocas: int, estradas: Estradas) -> float:
	var total := 0.0
	for k in range(de, perna.size() - 1):
		total += trecho(perna[k], perna[k + 1], estradas).y
	return total * carrocas


## Quanta comida pegar na cidade, já tendo "a_bordo". "depois" = comida
## das pernas seguintes (na ida, a volta inteira).
static func pegar(perna: Array[Vector2i], indice: int, carrocas: int, a_bordo: float, cidade: Cidade, estradas: Estradas, depois: float) -> float:
	var precisa := (comida_ate_o_fim(perna, indice, carrocas, estradas) + depois) * Config.numero("rotas", "folga_de_comida")
	var cabe := Config.numero("rotas", "provisoes_por_carroca") * carrocas
	var quer := minf(cabe, precisa) - a_bordo
	if quer <= FOLGA:
		return 0.0
	return minf(quer, cidade.estoque.pontos_de_comida() * Config.numero("rotas", "parte_maxima_por_parada"))


## Previsão da viagem inteira: [ida, volta] (cada uma como em prever).
## A comida da ida já conta a volta.
static func prever_viagem(ida: Array[Vector2i], carrocas: int, reino: Reino, estradas: Estradas) -> Array[Dictionary]:
	var volta := ida.duplicate()
	volta.reverse()
	var a := prever(ida, carrocas, 0.0, paradas(ida, reino), estradas, comida_ate_o_fim(volta, 0, carrocas, estradas))
	var b := prever(volta, carrocas, a.comida, paradas(volta, reino), estradas, 0.0)
	return [a, b]


## Previsão de uma perna: dias, comida no fim, pontos [{indice, comida,
## parada (Cidade ou null), pegou}] e onde morreria (-1 = chega).
static func prever(perna: Array[Vector2i], carrocas: int, a_bordo: float, paradas_: Dictionary, estradas: Estradas, depois: float) -> Dictionary:
	var dias := 0.0
	var sem := 0.0   # dias sem comida
	var ritmo_fome := Config.numero("rotas", "ritmo_sem_comida")
	var limite := Config.numero("rotas", "dias_sem_comida")
	var pontos: Array = []
	var morte := -1
	for k in perna.size():
		var pegou := 0.0
		if paradas_.has(k):
			pegou = pegar(perna, k, carrocas, a_bordo, paradas_[k], estradas, depois)
			a_bordo += pegou
			if pegou > 0.0:
				sem = 0.0
		pontos.append({"indice": k, "comida": a_bordo, "parada": paradas_.get(k), "pegou": pegou})
		if k == perna.size() - 1:
			break
		var t := trecho(perna[k], perna[k + 1], estradas)
		var gasto := t.y * carrocas
		if a_bordo >= gasto:
			a_bordo -= gasto
			dias += t.x
			continue
		var parte := a_bordo / gasto if gasto > 0.0 else 1.0   # anda com comida, o resto com fome
		a_bordo = 0.0
		var com_fome := t.x * (1.0 - parte) / ritmo_fome
		dias += t.x * parte + com_fome
		sem += com_fome
		if sem > limite:
			morte = k + 1
			break
	return {"dias": dias, "comida": a_bordo, "pontos": pontos, "morte": morte}
