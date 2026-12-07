# aba_armazem.gd — aba "Armazém" do painel da cidade: o estoque, separado
# pelos três armazéns (celeiro, depósito, mercadorias). Cada um mostra
# quanto cabe de cada item; cada item, num nicho, mostra a quantidade
# (vermelha quando está quase cheio) e quanto sobe ou desce por dia.
class_name AbaArmazem
extends ScrollContainer

const COLUNAS := 8

var _coluna := VBoxContainer.new()


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_coluna.add_theme_constant_override("separation", 6)
	_coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_coluna)


func mostrar(c: Cidade) -> void:
	for filho in _coluna.get_children():
		filho.queue_free()
	var saldo := Producao.saldo_da_cidade(c)
	var tabela: Dictionary = Catalogo.geral("armazens")
	for tipo_armazem: String in tabela:
		var itens: Array = c.estoque.itens().filter(func(i: String) -> bool: return Catalogo.armazem_do_item(i) == tipo_armazem)
		for item: String in saldo:
			if absf(saldo[item]) > 0.01 and not itens.has(item) and Catalogo.armazem_do_item(item) == tipo_armazem:
				itens.append(item)
		var cap := Armazem.capacidade_do_tipo(c, tipo_armazem)
		var titulo := HBoxContainer.new()
		titulo.add_child(Icones.criar("edificio_" + ("armazem" if tipo_armazem == "mercadorias" else tipo_armazem), 30))
		var nome := Estilo.secao(Armazem.NOMES[tipo_armazem].capitalize())
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		titulo.add_child(nome)
		titulo.add_child(Pecas.dica("cabe %s de cada item" % Formato.numero(cap)))
		_coluna.add_child(titulo)
		var grade := GridContainer.new()
		grade.columns = COLUNAS
		grade.add_theme_constant_override("h_separation", 4)
		grade.add_theme_constant_override("v_separation", 4)
		for item: String in itens:
			grade.add_child(_casa(c, item, cap, saldo.get(item, 0.0)))
		if itens.is_empty():
			grade.add_child(Pecas.dica("Vazio."))
		_coluna.add_child(grade)
		_coluna.add_child(Kit.divisoria(500))


func _casa(c: Cidade, item: String, cap: float, muda: float) -> PanelContainer:
	var casa := PanelContainer.new()
	casa.add_theme_stylebox_override("panel", Kit.caixa("nicho"))
	casa.custom_minimum_size = Vector2(60, 0)
	var q := c.estoque.quantidade(item)
	var pontos := Itens.pontos(item)
	casa.tooltip_text = "%s: %s de %s%s" % [Itens.nome(item), Formato.numero(floorf(q)), Formato.numero(cap),
		" · %s ponto(s) de comida cada" % Formato.decimal(pontos) if pontos > 0.0 else ""]
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", -3)
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icone := Icones.criar(item, 34)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coluna.add_child(icone)
	coluna.add_child(_numero(Formato.numero(floorf(q)), Estilo.ALERTA if q >= cap * 0.9 else Estilo.CREME))
	if absf(muda) > 0.01:
		coluna.add_child(_numero(("+" if muda > 0.0 else "−") + Formato.decimal(absf(muda)), Estilo.BOM if muda > 0.0 else Estilo.ALERTA, 12))
	casa.add_child(coluna)
	return casa


func _numero(texto: String, cor: Color, tamanho := 14) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	return l
