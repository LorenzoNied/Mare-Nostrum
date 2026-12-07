# ficha_edificio.gd — a ficha de um tipo de edifício, que aparece ao passar
# o mouse num ícone da aba Construir: o que produz e o que consome (cada
# receita), ou os efeitos e a manutenção, ou o espaço de armazém; o custo da
# obra (pessoas, espaço, dias); onde cabe e o que falta. As partes comuns
# também servem à ficha de uma construção pronta (FichaConstrucao).
class_name FichaEdificio

const LARGURA := 380


## Ícone do edifício: o próprio (cidade e armazéns) ou o que ele produz.
static func icone_de(t: Dictionary) -> String:
	return "edificio_" + t.id if Catalogo.eh_civico(t) else Catalogo.receitas_de(t)[0].saidas.keys()[0]


## A ficha completa do tipo, para a cidade c.
static func do_tipo(c: Cidade, t: Dictionary) -> VBoxContainer:
	var v := coluna()
	v.add_child(titulo(t.nome + ("  · única" if t.has("limite") else "")))
	v.add_child(Pecas.dica(Catalogo.categoria(t) + ("" if t.grupo == Catalogo.categoria(t) else " · " + t.grupo)))
	o_que_faz(v, t, null)
	v.add_child(Estilo.secao("Custo da obra"))
	var custo := Pecas.custo(t.custo, c.estoque)
	custo.add_child(Pecas.pessoas(int(t.empregos), c.moradores_livres() < int(t.empregos)))
	v.add_child(custo)
	v.add_child(Pecas.dica("%d espaço urbano · obra de %s dias" % [int(t.espaco), Formato.decimal(float(t.dias_obra)).trim_suffix(",0")]))
	v.add_child(texto_suave(_onde(c, t)))
	var faltas := Obras.faltas(c, t)
	if faltas.is_empty():
		var pode := Estilo.texto("Clique para construir.", LARGURA)
		pode.add_theme_color_override("font_color", Estilo.BOM)
		v.add_child(pode)
	else:
		v.add_child(Estilo.aviso("Falta: " + "; ".join(faltas) + ".", LARGURA))
	return v


## O que o edifício faz, com título: receitas (o que consome → o que
## produz), efeitos e manutenção, ou espaço de armazém. Com "e", usa o
## nível e a receita dele.
static func o_que_faz(v: VBoxContainer, t: Dictionary, e: Edificio) -> void:
	if t.has("guarda"):
		v.add_child(Estilo.secao("Guarda"))
		var nivel := e.nivel if e else 1
		v.add_child(Pecas.dica("+%s de cada item no %s (nível %s; vai até o %s)" % [Formato.numero(float(t.capacidade[nivel - 1])),
			Armazem.NOMES[t.guarda], Evolucao.romano(nivel), Evolucao.romano(Evolucao.maximo(t))]))
		return
	if Catalogo.eh_civico(t):
		v.add_child(Estilo.secao("Efeitos"))
		v.add_child(Pecas.efeitos(t, e))
		if t.has("manutencao"):
			var linha := HBoxContainer.new()
			linha.add_child(Pecas.dica("Gasta por dia:"))
			for item: String in t.manutencao:
				linha.add_child(Pecas.item(item, float(t.manutencao[item])))
			v.add_child(linha)
		return
	var receitas := Catalogo.receitas_de(t)
	v.add_child(Estilo.secao("Consome → produz" if not receitas[0].entradas.is_empty() else "Produz"))
	if e:
		v.add_child(Pecas.receita(e.receita, e))
		return
	for r: Dictionary in receitas:
		v.add_child(Pecas.receita(r))


static func coluna() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.custom_minimum_size.x = LARGURA
	return v


static func titulo(texto: String) -> Label:
	var l := Pecas.nome_de_edificio(texto)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Estilo.OURO)
	return l


static func texto_suave(texto: String) -> Label:
	var l := Estilo.texto(texto, LARGURA)
	l.add_theme_color_override("font_color", Estilo.SUAVE)
	l.add_theme_font_size_override("font_size", 15)
	return l


static func _onde(c: Cidade, t: Dictionary) -> String:
	if Catalogo.eh_oficina(t) or Catalogo.eh_civico(t):
		return "Fica na cidade (só espaço urbano)."
	var lugar := Lugares.melhor(c, t)
	if not lugar.is_empty() and t.has("jazida"):
		var v := Riqueza.vagas(c, t.jazida)
		var r: Dictionary = Catalogo.receitas_de(t)[0]
		var produto: String = r.saidas.keys()[0]
		return "Vagas de mina livres: %d. Nestas terras rende %s %s/dia (base %s)." % [v.x - v.y,
			Formato.decimal(float(r.saidas[produto]) * lugar.fator), Itens.nome(produto).to_lower(), Formato.decimal(float(r.saidas[produto]))]
	if lugar.is_empty() or not t.has("terrenos"):
		return "Cabe em: %s." % Lugares.onde_cabe(t)
	var livres: Array[String] = []
	for b in Lugares.biomas(c, t):
		var a := Lugares.areas(c, b)
		livres.append("%s %d" % [Biomas.nome(b), a.x - a.y])
	return "Áreas livres: %s.\n%s" % [", ".join(livres), Obras.previsao(c, t, lugar.bioma)]
