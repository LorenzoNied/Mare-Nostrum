# cidades.gd — porta de entrada das regras das cidades: a capital, os povoados
# e as plaquinhas de fundação. A cada tique os edifícios trabalham; a cada
# dia, entregam a produção, o povo come, paga os impostos e as oficinas
# começam lotes novos.
# Não desenha nada; avisa por sinais. Fica sempre carregado (autoload).
extends Node

## Nasceu uma cidade (capital ou povoado).
signal cidade_criada(cidade: Cidade)
## Uma plaquinha foi posta ou tirada do mapa.
signal plaquinhas_mudaram
## População ou estoques mudaram.
signal mudaram

var lista: Array[Cidade] = []
var plaquinhas: Array[Plaquinha] = []


func _ready() -> void:
	Tempo.dia_passou.connect(_passar_dia)
	Tempo.tique.connect(func(segundos: float) -> void:
		for c in lista:
			Producao.trabalhar(c, segundos))


## Cria a capital de um reino recém-fundado, na célula da capital.
func criar_capital(reino: Reino) -> Cidade:
	var c := _nova(reino, reino.nome_capital, reino.capital)
	c.populacao = Config.numero("cidades", "populacao_inicial")
	c.estoque.guardar("batata", Config.numero("cidades", "comida_inicial"))
	c.estoque.guardar("madeira", Config.numero("cidades", "madeira_inicial"))
	c.estoque.guardar("pedra", Config.numero("cidades", "pedra_inicial"))
	cidade_criada.emit(c)
	return c


func do_reino(reino: Reino) -> Array[Cidade]:
	return lista.filter(func(c: Cidade) -> bool: return c.reino == reino)


## A cidade de número n do reino, ou null.
func numero(reino: Reino, n: int) -> Cidade:
	for c in lista:
		if c.reino == reino and c.numero == n:
			return c
	return null


func reiniciar() -> void:
	lista.clear()
	plaquinhas.clear()


# ---------------- Povoados -----------------------------------------------

## Por que não dá para pôr uma plaquinha aqui? ("" = dá; "fora" = fora do reino)
func motivo_local(reino: Reino, c: Vector2i) -> String:
	if Territorio.reino_em(c) != reino:
		return "fora"
	var minimo := Config.numero("povoados", "distancia_minima")
	for cidade in lista:
		if Vector2(cidade.celula).distance_to(c) < minimo:
			return "Perto demais de %s" % cidade.nome
	for p in plaquinhas:
		if Vector2(p.celula).distance_to(c) < minimo:
			return "Perto demais da plaquinha de %s" % p.nome
	return ""


## Põe uma plaquinha (fundação pendente). Ainda não gasta nada.
func planejar(reino: Reino, nome: String, c: Vector2i) -> Plaquinha:
	var p := Plaquinha.new()
	p.reino = reino
	p.nome = nome
	p.celula = c
	plaquinhas.append(p)
	plaquinhas_mudaram.emit()
	return p


func remover(p: Plaquinha) -> void:
	plaquinhas.erase(p)
	plaquinhas_mudaram.emit()


## O que falta para a cidade de origem pagar a fundação (vazio = pode).
## A comida, a madeira e a pedra que as carroças já levaram para a
## plaquinha contam (e saem primeiro).
func faltas(origem: Cidade, p: Plaquinha = null) -> Array[String]:
	var la := p.estoque if p else Inventario.new()
	var f: Array[String] = []
	var moradores := Config.numero("povoados", "moradores") + 1.0   # ao menos 1 fica
	if origem.habitantes() < moradores:
		f.append(_falta(moradores - origem.habitantes(), "morador", "moradores"))
	var comida := Config.numero("povoados", "comida")
	var tem_comida := origem.estoque.pontos_de_comida() + la.pontos_de_comida()
	if tem_comida < comida:
		f.append(_falta(ceilf(comida - tem_comida), "ponto de comida", "pontos de comida"))
	for recurso: String in ["madeira", "pedra"]:
		var custo := Config.numero("povoados", recurso)
		var tem := origem.estoque.quantidade(recurso) + la.quantidade(recurso)
		if tem < custo:
			f.append(_falta(ceilf(custo - tem), "de " + recurso, "de " + recurso))
	var ouro := Config.numero("povoados", "ouro")
	if origem.reino.ouro < ouro:
		f.append(_falta(ceilf(ouro - origem.reino.ouro), "de ouro do reino", "de ouro do reino"))
	return f


## Funda o povoado da plaquinha com gente e recursos da cidade de origem.
## Confere o saldo na hora; devolve null se não der.
func fundar_povoado(p: Plaquinha, origem: Cidade) -> Cidade:
	if not faltas(origem, p).is_empty() or not plaquinhas.has(p):
		return null
	var moradores := Config.numero("povoados", "moradores")
	origem.populacao -= moradores
	var levada := _pagar_comida(p, origem, Config.numero("povoados", "comida"))
	for recurso: String in ["madeira", "pedra"]:
		var custo := Config.numero("povoados", recurso)
		var da_plaquinha := minf(custo, p.estoque.quantidade(recurso))
		p.estoque.tirar(recurso, da_plaquinha)
		origem.estoque.tirar(recurso, custo - da_plaquinha)
	origem.reino.ouro -= Config.numero("povoados", "ouro")
	plaquinhas.erase(p)
	var c := _nova(p.reino, p.nome, p.celula)
	c.populacao = moradores
	for item: String in levada:
		c.estoque.guardar(item, levada[item])
	c.estoque.guardar("madeira", Config.numero("povoados", "madeira_fica"))
	for item: String in p.estoque.itens():   # o que as carroças já trouxeram
		c.estoque.guardar(item, p.estoque.quantidade(item))
	Territorio.adicionar_cidade(p.reino, c.numero, c.celula)
	cidade_criada.emit(c)
	plaquinhas_mudaram.emit()
	mudaram.emit()
	return c


# ---------------- Edifícios -----------------------------------------------

## Começa uma obra na cidade (null = faltou algo; veja Obras.faltas).
func construir(c: Cidade, tipo: Dictionary) -> Edificio:
	var e := Obras.construir(c, tipo)
	if e:
		mudaram.emit()
	return e


## Desliga ou religa um edifício.
func alternar(c: Cidade, e: Edificio) -> void:
	if Obras.alternar(c, e):
		mudaram.emit()


## Destrói o edifício e devolve parte do custo (Obras.devolucao).
func destruir(c: Cidade, e: Edificio) -> void:
	Obras.destruir(c, e)
	mudaram.emit()


## Evolui o edifício para o próximo nível (se não faltar nada).
func evoluir(c: Cidade, e: Edificio) -> void:
	if Evolucao.evoluir(c, e):
		mudaram.emit()


## Troca a receita do edifício; vale a partir do dia seguinte.
func trocar_receita(e: Edificio, r: Dictionary) -> void:
	Obras.trocar_receita(e, r)
	mudaram.emit()


# ---------------- Interno -------------------------------------------------

func _nova(reino: Reino, nome: String, celula: Vector2i) -> Cidade:
	var c := Cidade.new()
	c.reino = reino
	c.numero = do_reino(reino).size() + 1
	c.nome = nome
	c.celula = celula
	lista.append(c)
	return c


# "falta 1 morador" / "faltam 30 de madeira".
# Tira a comida da fundação: primeiro a da plaquinha, depois a da origem.
func _pagar_comida(p: Plaquinha, origem: Cidade, pontos: float) -> Dictionary:
	var da_plaquinha := minf(pontos, p.estoque.pontos_de_comida())
	var levada := p.estoque.tirar_comida(da_plaquinha)
	var resto := origem.estoque.tirar_comida(pontos - da_plaquinha)
	for item: String in resto:
		levada[item] = levada.get(item, 0.0) + resto[item]
	return levada


func _falta(quanto: float, um: String, varios: String) -> String:
	return "falta 1 " + um if quanto == 1.0 else "faltam %s %s" % [Formato.numero(quanto), varios]


func _passar_dia(_dia: int) -> void:
	for c in lista:
		Producao.entregar(c)
		Civicos.manter(c)
		Populacao.passar_dia(c)
		Impostos.cobrar(c)
		Producao.comecar_lotes(c)
	mudaram.emit()
