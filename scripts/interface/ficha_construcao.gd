# ficha_construcao.gd — a ficha de um edifício da cidade (aba Construções):
# nome com nível e lugar, o que faz, a equipe (quantos trabalham e quanto
# rende), o estado (e por que parou) e o custo da próxima evolução. Ao
# passar o mouse aparece só a ficha; ao clicar, ela abre numa JanelaSolta
# com a troca de receita e os botões Evoluir, Desligar/Ligar e Destruir.
class_name FichaConstrucao


## A ficha (sem botões).
static func ficha(c: Cidade, e: Edificio) -> VBoxContainer:
	var v := FichaEdificio.coluna()
	v.add_child(FichaEdificio.titulo("%s %s" % [e.nome(), Evolucao.romano(e.nivel)]))
	v.add_child(Pecas.dica(Catalogo.categoria(e.tipo) + _lugar(e)))
	FichaEdificio.o_que_faz(v, e.tipo, e)
	if e.estado != Edificio.Estado.DESLIGADO:
		v.add_child(_equipe(e))
	var estado := Estilo.texto(_estado(e), FichaEdificio.LARGURA)
	estado.add_theme_font_size_override("font_size", 15)
	estado.add_theme_color_override("font_color", cor_do_estado(e))
	v.add_child(estado)
	_evolucao(c, e, v)
	return v


## Abre a ficha com os botões numa janela ao lado do painel de "dono".
static func abrir(dono: Node, c: Cidade, e: Edificio) -> void:
	JanelaSolta.abrir(dono, "construcao", e.nome(), FichaEdificio.LARGURA + 50, c.reino.cor, func(j: JanelaSolta) -> void:
		if not c.edificios.has(e):   # destruída
			j.fechar()
			return
		j.coluna.add_child(ficha(c, e))
		if e.tipo.receitas.size() > 1:
			j.coluna.add_child(_escolha_de_receita(e))
		j.coluna.add_child(_botoes(c, e)))


## Verde funcionando, amarelo em obra ou com equipe incompleta, vermelho
## parada, cinza desligada.
static func cor_do_estado(e: Edificio) -> Color:
	if e.estado == Edificio.Estado.DESLIGADO:
		return Estilo.SUAVE
	if e.parada != "":
		return Estilo.ALERTA
	if e.estado == Edificio.Estado.OBRA or e.trabalhadores < e.empregos():
		return Estilo.OURO
	return Estilo.BOM


# "Equipe 20 de 40 · rende 25%" (vermelho quando falta gente).
static func _equipe(e: Edificio) -> Control:
	var linha := Pecas.pessoas(e.trabalhadores, e.trabalhadores < e.empregos())
	var numero: Label = linha.get_child(1)
	if e.trabalhadores < e.empregos():
		numero.text = "Equipe %d de %d · rende %d%%" % [e.trabalhadores, e.empregos(), roundi(e.ritmo() * 100.0)]
		linha.tooltip_text = "Falta gente na cidade: o povo foi dividido entre os edifícios. Equipe incompleta rende bem menos."
	else:
		numero.text = "Equipe completa: %d pessoas" % e.empregos()
	return linha


static func _botoes(c: Cidade, e: Edificio) -> HBoxContainer:
	var botoes := HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 4)
	if e.nivel < Evolucao.maximo(e.tipo) and e.estado != Edificio.Estado.OBRA and not e.evoluindo:
		var faltas := Evolucao.faltas(c, e)
		var evoluir := Kit.vestir_botao(Estilo.botao("Evoluir → %s" % Evolucao.romano(e.nivel + 1), Cidades.evoluir.bind(c, e)))
		evoluir.disabled = not faltas.is_empty()
		evoluir.tooltip_text = "Falta: " + "; ".join(faltas) + "." if not faltas.is_empty() else "Começa a obra de evolução."
		botoes.add_child(evoluir)
	if e.estado != Edificio.Estado.OBRA:
		botoes.add_child(Kit.vestir_botao(Estilo.botao("Desligar" if e.estado == Edificio.Estado.ATIVO else "Ligar",
			Cidades.alternar.bind(c, e))))
	var destruir := Kit.vestir_botao(Estilo.botao("Destruir", _confirmar_destruir.bind(c, e, botoes)))
	destruir.add_theme_color_override("font_color", Estilo.ALERTA)
	botoes.add_child(destruir)
	return botoes


# Custo da próxima evolução (ícones) ou o andamento da obra de evolução.
static func _evolucao(c: Cidade, e: Edificio, v: VBoxContainer) -> void:
	if e.estado == Edificio.Estado.OBRA or e.nivel >= Evolucao.maximo(e.tipo):
		return
	var proximo := Evolucao.romano(e.nivel + 1)
	if e.evoluindo:
		var total := Evolucao.dias(e.tipo, e.nivel + 1) * Config.numero("tempo", "segundos_por_dia")
		v.add_child(Pecas.dica("Evoluindo para %s: %d%%" % [proximo, mini(100, roundi(100.0 * e.evolucao_segundos / total))]))
		return
	v.add_child(Estilo.secao("Evoluir para o nível %s" % proximo))
	var custo := Pecas.custo(Evolucao.custo(e.tipo, e.nivel + 1), c.estoque)
	var mais := e.equipe_do_nivel(e.nivel + 1) - e.equipe_do_nivel(e.nivel)
	custo.add_child(Pecas.pessoas(mais, c.moradores_livres() < mais, "+"))
	custo.add_child(Pecas.dica("%s dias" % Formato.decimal(Evolucao.dias(e.tipo, e.nivel + 1)).trim_suffix(",0")))
	v.add_child(custo)


static func _confirmar_destruir(c: Cidade, e: Edificio, no: Node) -> void:
	var conteudo := VBoxContainer.new()
	conteudo.add_theme_constant_override("separation", 8)
	var topo := HBoxContainer.new()
	topo.add_child(Icones.criar(FichaEdificio.icone_de(e.tipo), 44))
	topo.add_child(Pecas.nome_de_edificio("%s %s" % [e.nome(), Evolucao.romano(e.nivel)]))
	conteudo.add_child(topo)
	conteudo.add_child(Estilo.texto("As %d pessoas ficam livres e o espaço volta para a cidade." % e.empregos(), Confirmacao.LARGURA - 40))
	var volta := Obras.devolucao(e)
	var linha := HBoxContainer.new()
	linha.add_child(Pecas.dica("Volta para o estoque:" if not volta.is_empty() else "Nada volta para o estoque."))
	for m: String in volta:
		linha.add_child(Pecas.item(m, volta[m]))
	conteudo.add_child(linha)
	conteudo.add_child(Estilo.aviso("Não dá para desfazer.", Confirmacao.LARGURA - 40))
	Confirmacao.perguntar(no, "Destruir construção?", conteudo, "Destruir", Cidades.destruir.bind(c, e))


static func _lugar(e: Edificio) -> String:
	if e.bioma >= 0:
		return " · " + Biomas.nome(e.bioma)
	if e.vaga in Lugares.NOME_AGUA:
		return " · " + Lugares.NOME_AGUA[e.vaga]
	if e.tipo.has("jazida"):
		return " · terras com %s (rende ×%s)" % [Catalogo.geral("minerios")[e.tipo.jazida], Formato.decimal(e.fator)]
	return ""


static func _estado(e: Edificio) -> String:
	match e.estado:
		Edificio.Estado.OBRA:
			return "Em obra: falta %s dia(s)." % Formato.decimal(e.dias_de_obra_faltando())
		Edificio.Estado.DESLIGADO:
			return "Desligado (pessoas liberadas; o espaço continua ocupado)."
	if e.parada != "":
		return e.parada
	if e.civico():
		return "Funcionando."
	var texto := "" if e.receita_amanha.is_empty() else "Amanhã passa a fazer: %s. " % Receitas.descrever(e.receita_amanha)
	if e.continua():
		return texto + "Produzindo."
	if e.lote:
		var total := e.dias_lote() * Config.numero("tempo", "segundos_por_dia")
		return texto + "Lote em andamento: %d%%." % mini(100, roundi(100.0 * e.lote_segundos / total))
	return texto + "Começa um lote na virada do dia."


static func _escolha_de_receita(e: Edificio) -> OptionButton:
	var escolha := OptionButton.new()
	escolha.focus_mode = Control.FOCUS_NONE
	var receitas := Catalogo.receitas_de(e.tipo)
	var atual: Dictionary = e.receita if e.receita_amanha.is_empty() else e.receita_amanha
	for r in receitas:
		escolha.add_item(Receitas.descrever(r))
		var tex := Icones.textura(r.saidas.keys()[0])
		if tex:
			escolha.set_item_icon(escolha.item_count - 1, tex)
		if r.id == atual.id:
			escolha.select(escolha.item_count - 1)
	escolha.add_theme_constant_override("icon_max_width", 22)
	escolha.get_popup().add_theme_constant_override("icon_max_width", 22)
	escolha.item_selected.connect(func(i: int) -> void: Cidades.trocar_receita(e, receitas[i]))
	return escolha
