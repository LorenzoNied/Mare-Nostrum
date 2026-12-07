# consumo_cidade.gd — a janela "Estatísticas de consumo" da cidade (uma
# JanelaSolta, ao lado do painel): o trabalho (edifícios com equipe
# incompleta), a comida, os bens que o povo pede — necessários e desejados,
# cada um separado em faltando e atendidos, com quem produz cada um —, a
# manutenção das construções e o que a próxima categoria vai pedir. Abre
# pelo botão no fim do resumo.
class_name ConsumoCidade

const LARGURA := 640
const ALTURA_MAXIMA := 560
const CABECALHO := ["", "Item", "Por dia", "Estoque", "Dá para", "Ontem"]


## Abre ao lado do painel de "dono" (qualquer nó dentro dele).
static func abrir(dono: Node, c: Cidade) -> void:
	JanelaSolta.abrir(dono, "consumo", "Consumo de %s" % c.nome, LARGURA, c.reino.cor,
		func(j: JanelaSolta) -> void: _montar(j.coluna, c))


static func _montar(coluna: VBoxContainer, c: Cidade) -> void:
	var rolagem := ScrollContainer.new()
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.custom_minimum_size.y = ALTURA_MAXIMA
	var corpo := VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 8)
	corpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(corpo)
	coluna.add_child(rolagem)
	corpo.add_child(Estilo.texto(("Ontem: necessários %d%% (fazem a população crescer de ×%s a ×%s) e desejados %d%% (aumentam o imposto até +%d%% e a felicidade). " +
		"Faltar bem não mata ninguém.") % [roundi(c.satisfacao * 100.0), Formato.decimal(Config.numero("necessarios", "crescimento_sem")),
		Formato.decimal(Config.numero("necessarios", "crescimento_com")), roundi(c.desejos_atendidos * 100.0),
		roundi(Config.numero("impostos", "bonus_desejos") * 100.0)], LARGURA - 60))
	_trabalho(c, corpo)
	_comida(c, corpo)
	_bens(c, corpo, "necessários", Necessidades.pedido(c))
	_bens(c, corpo, "desejados", Necessidades.desejos(c))
	_manutencao(c, corpo)
	_proxima_categoria(c, corpo)


# Uma lista de bens ("necessários" ou "desejados"): faltando e atendidos.
static func _bens(c: Cidade, corpo: VBoxContainer, nome: String, pedido: Dictionary) -> void:
	if pedido.is_empty():
		return
	var atendidos: Array = pedido.keys().filter(func(i: String) -> bool: return _parte(c, i, pedido[i]) >= 0.99)
	var faltando: Array = pedido.keys().filter(func(i: String) -> bool: return _parte(c, i, pedido[i]) < 0.99)
	if not faltando.is_empty():
		var tabela := _tabela(corpo, "Bens %s faltando" % nome)
		for item: String in faltando:
			_linha(tabela, c, item, pedido[item], _parte(c, item, pedido[item]), "Feito em: " + _quem_faz(item))
	if not atendidos.is_empty():
		var tabela := _tabela(corpo, "Bens %s atendidos" % nome)
		for item: String in atendidos:
			_linha(tabela, c, item, pedido[item], 1.0, "")


static func _trabalho(c: Cidade, corpo: VBoxContainer) -> void:
	var vagas := c.empregados()
	if vagas == 0:
		return
	corpo.add_child(Kit.divisoria(LARGURA - 60))
	corpo.add_child(Estilo.secao("Trabalho"))
	var parte := Trabalho.parte_ocupada(c)
	var expoente := Config.numero("trabalho", "expoente")
	if parte >= 1.0:
		corpo.add_child(Estilo.texto("Todas as %s vagas têm gente; sobram %s pessoas livres." % [Formato.numero(vagas), Formato.numero(c.moradores_livres())], LARGURA - 60))
		return
	corpo.add_child(Estilo.aviso("Faltam %s trabalhadores: %s pessoas para %s vagas. O povo foi dividido entre os edifícios, e cada um rende só %d%% (equipe incompleta rende bem menos)." % [
		Formato.numero(vagas - c.habitantes()), Formato.numero(c.habitantes()), Formato.numero(vagas), roundi(pow(parte, expoente) * 100.0)], LARGURA - 60))
	var tabela := GridContainer.new()
	tabela.columns = 4
	tabela.add_theme_constant_override("h_separation", 18)
	for nome: String in ["", "Edifício", "Equipe", "Rende"]:
		tabela.add_child(_texto(nome, Estilo.SUAVE, 14))
	for e in Trabalho.incompletos(c):
		var ritmo := e.ritmo()
		for peca: Control in [Icones.criar(FichaEdificio.icone_de(e.tipo), 28), _texto("%s %s" % [e.nome(), Evolucao.romano(e.nivel)]),
				_texto("%d de %d" % [e.trabalhadores, e.empregos()], Estilo.ALERTA),
				_texto("%d%%" % roundi(ritmo * 100.0), Estilo.OURO if ritmo >= 0.5 else Estilo.ALERTA)]:
			tabela.add_child(peca)
	corpo.add_child(tabela)


static func _comida(c: Cidade, corpo: VBoxContainer) -> void:
	var tabela := _tabela(corpo, "Comida (o povo come nesta ordem)")
	var dias := c.dias_de_comida()
	var linha := [Icones.criar("recurso_comida", 28), _texto("Total em pontos"), _texto("−" + Formato.decimal(c.consumo_diario()), Estilo.ALERTA),
		_texto(Formato.numero(floorf(c.estoque.pontos_de_comida()))), _texto("∞" if dias == INF else Formato.decimal(dias) + " dias"),
		_texto("—" if c.estoque.pontos_de_comida() > 0.0 else "fome!", Estilo.ALERTA)]
	for peca: Control in linha:
		tabela.add_child(peca)
	for item: String in Itens.ordem_de_comer():
		var q := c.estoque.quantidade(item)
		if q < 1.0:
			continue
		for peca: Control in [Icones.criar(item, 28), _texto(Itens.nome(item)), _texto("%s ponto(s) cada" % Formato.decimal(Itens.pontos(item)), Estilo.SUAVE),
				_texto(Formato.numero(floorf(q))), _texto("%s pontos" % Formato.numero(floorf(q * Itens.pontos(item))), Estilo.SUAVE), _texto("")]:
			tabela.add_child(peca)


static func _manutencao(c: Cidade, corpo: VBoxContainer) -> void:
	var tabela: GridContainer = null
	for e in c.edificios:
		if not (e.civico() and e.estado == Edificio.Estado.ATIVO and e.tipo.has("manutencao")):
			continue
		if tabela == null:
			tabela = _tabela(corpo, "Manutenção das construções")
		for item: String in e.tipo.manutencao:
			_linha(tabela, c, item, float(e.tipo.manutencao[item]), 0.0 if e.parada != "" else 1.0,
				"%s: %s" % [e.nome(), "efeito desligado" if e.parada != "" else "funcionando"])


# A próxima categoria que pede algo novo (necessário ou desejado).
static func _proxima_categoria(c: Cidade, corpo: VBoxContainer) -> void:
	var niveis: Array = Catalogo.necessidades().keys() + Catalogo.desejos().keys()
	niveis = niveis.filter(func(n: int) -> bool: return n > c.nivel())
	if niveis.is_empty():
		return
	var nivel: int = niveis.min()
	corpo.add_child(Estilo.secao("Em %s, o povo também vai pedir (por 100 habitantes por dia)" % Cidade.CATEGORIAS[nivel - 1]))
	for tabela: Array in [["Necessários:", Catalogo.necessidades()], ["Desejados:", Catalogo.desejos()]]:
		var bens: Dictionary = tabela[1].get(nivel, {})
		if bens.is_empty():
			continue
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 14)
		linha.add_child(_texto(tabela[0], Estilo.SUAVE, 15))
		for item: String in bens:
			linha.add_child(Pecas.item(item, float(bens[item]), false, 28))
		corpo.add_child(linha)


# Título da seção e uma tabela de 6 colunas com o cabeçalho.
static func _tabela(corpo: VBoxContainer, titulo: String) -> GridContainer:
	corpo.add_child(Kit.divisoria(LARGURA - 60))
	corpo.add_child(Estilo.secao(titulo))
	var tabela := GridContainer.new()
	tabela.columns = CABECALHO.size()
	tabela.add_theme_constant_override("h_separation", 14)
	tabela.add_theme_constant_override("v_separation", 2)
	for nome: String in CABECALHO:
		tabela.add_child(_texto(nome, Estilo.SUAVE, 14))
	corpo.add_child(tabela)
	return tabela


static func _linha(tabela: GridContainer, c: Cidade, item: String, por_dia: float, parte: float, dica: String) -> void:
	var q := c.estoque.quantidade(item)
	var cor := Estilo.BOM if parte >= 0.99 else (Estilo.OURO if parte >= 0.5 else Estilo.ALERTA)
	var nome := VBoxContainer.new()   # nome e, embaixo, quem faz ou de qual construção é
	nome.add_theme_constant_override("separation", -4)
	nome.add_child(_texto(Itens.nome(item)))
	if dica != "":
		nome.add_child(_texto(dica, Estilo.SUAVE, 13))
	for peca: Control in [Icones.criar(item, 28), nome, _texto("−" + Formato.decimal(por_dia), Estilo.ALERTA),
			_texto(Formato.numero(floorf(q))), _texto(Formato.decimal(q / por_dia) + " dias" if por_dia > 0.0 else "—"),
			_texto("%d%%" % roundi(parte * 100.0), cor)]:
		tabela.add_child(peca)


static func _parte(c: Cidade, item: String, pedido: float) -> float:
	return c.atendidos.get(item, 1.0 if c.estoque.quantidade(item) >= pedido else 0.0)


# Os edifícios que fazem o item (ex.: "Tecelão, Alfaiate").
static func _quem_faz(item: String) -> String:
	var nomes: Array[String] = []
	for t: Dictionary in Catalogo.edificios():
		if t.has("efeitos"):
			continue
		for r in Catalogo.receitas_de(t):
			if r.saidas.has(item) and not nomes.has(t.nome):
				nomes.append(t.nome)
	return ", ".join(nomes) if not nomes.is_empty() else "ninguém ainda"


static func _texto(t: String, cor := Estilo.CREME, tamanho := 16) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", cor)
	l.add_theme_font_size_override("font_size", tamanho)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l
