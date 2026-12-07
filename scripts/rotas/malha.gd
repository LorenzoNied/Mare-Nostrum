# malha.gd — a grade grossa por onde as carroças andam: cada ponto junta
# 2^nivel x 2^nivel células do mapa ([rotas] nivel_da_malha). Diz quanto
# custa atravessar cada ponto (terreno e rio) e converte para células.
# Um ponto só passa se NENHUMA das suas células for mar, lago ou rio médio
# ou grande; rio fino passa a vau (se [rotas] rio_fino_passa = 1), mais devagar.
class_name Malha

static var _custos := {}   # ponto -> custo (-1 = não passa)


## Quantas células do mapa cada ponto junta de lado.
static func passo() -> int:
	return 1 << int(Config.numero("rotas", "nivel_da_malha"))


static func tamanho() -> Vector2i:
	return DadosMapa.blocos.tamanho_nivel(int(Config.numero("rotas", "nivel_da_malha")))


## Ponto da malha onde fica a célula.
static func ponto_de(celula: Vector2i) -> Vector2i:
	return celula / passo()


## Célula do mapa no meio do ponto.
static func celula_de(ponto: Vector2i) -> Vector2i:
	return ponto * passo() + Vector2i(passo() / 2, passo() / 2)


## Km entre dois pontos vizinhos (de lado).
static func km_do_passo() -> float:
	return DadosMapa.km_por_celula * passo()


## Multiplicador do tempo para atravessar o ponto (1 = planície); -1 = não passa.
static func custo(p: Vector2i) -> float:
	if not _custos.has(p):
		_custos[p] = _calcular(p)
	return _custos[p]


## Custo para andar no ponto: as cidades da costa (origem e destino do
## caminho, mesmo num ponto com água) contam como planície.
static func custo_de_andar(p: Vector2i) -> float:
	var k := custo(p)
	return k if k > 0.0 else 1.0


## Os 4 bytes do ponto (bioma, altitude, marcas...), lidos no nível da malha.
static func amostra(p: Vector2i) -> PackedByteArray:
	var blocos := DadosMapa.blocos
	var chave := Vector3i(int(Config.numero("rotas", "nivel_da_malha")), p.x / blocos.lado, p.y / blocos.lado)
	var o := ((p.y % blocos.lado) * blocos.tamanho_bloco(chave).x + p.x % blocos.lado) * 4
	var dados := blocos.obter(chave)
	return dados.slice(o, o + 4) if o + 4 <= dados.size() else PackedByteArray([0, 0, 0, 0])


# Confere célula por célula (nível 0): qualquer água que não passa = -1.
static func _calcular(p: Vector2i) -> float:
	if not Rect2i(Vector2i.ZERO, tamanho()).has_point(p):
		return -1.0
	var blocos := DadosMapa.blocos
	var n := passo()
	var canto := p * n
	var chave := Vector3i(0, canto.x / blocos.lado, canto.y / blocos.lado)
	var dados := blocos.obter(chave)
	var largura := blocos.tamanho_bloco(chave).x
	var vau := Config.numero("rotas", "rio_fino_passa") >= 1.0
	var tem_rio := false
	var bioma := -1
	for dy in n:
		for dx in n:
			var c := canto + Vector2i(dx, dy)
			if not DadosMapa.dentro(c):
				return -1.0
			var o := ((c.y % blocos.lado) * largura + c.x % blocos.lado) * 4
			var marcas := dados[o + 2]
			if not (marcas & DadosMapa.F_TERRA) or (marcas & DadosMapa.F_LAGO) or Biomas.eh_agua(dados[o]):
				return -1.0
			if marcas & DadosMapa.F_RIO:
				if not vau or DadosMapa.classe_rio(marcas) >= 2:
					return -1.0
				tem_rio = true
			if dx == n / 2 and dy == n / 2:
				bioma = dados[o]
	var k := Config.numero("rotas", "custo_" + Biomas.CHAVE_COR[bioma])
	return k * Config.numero("rotas", "custo_rio") if tem_rio else k
