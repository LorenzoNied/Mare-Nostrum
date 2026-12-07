# topo_cidade.gd — a parte de cima do painel da cidade: seis medalhões
# (felicidade, atratividade, desenvolvimento, rotas comerciais; lealdade e
# importância ainda apagadas), as barras de comida, população e armazém, a
# água (bônus de crescimento) e a grade do que a cidade produz por dia.
class_name TopoCidade
extends HBoxContainer

const COLUNAS_PRODUCAO := 6
const LARGURA_BARRAS := 300

var _felicidade := Medalhao.new("recurso_felicidade", "Felicidade", Color("#d8b46a"))
var _atratividade := Medalhao.new("recurso_atratividade", "Atratividade", Color("#c47ab8"))
var _desenvolvimento := Medalhao.new("recurso_desenvolvimento", "Desenvolvimento", Color("#6aa0c2"))
var _rotas := Medalhao.new("edificio_mercado", "Rotas comerciais", Color("#b8864a"))
var _comida := _Linha.new("recurso_comida", "Comida", Color("#9cc26a"))
var _populacao := _Linha.new("recurso_populacao", "População", Color("#d8b46a"))
var _armazem := _Linha.new("edificio_deposito", "Armazém", Color("#d9694f"))
var _agua := Pecas.recurso("recurso_agua", "")
var _producao := GridContainer.new()


# Uma barra com ícone, nome e o valor à direita.
class _Linha extends VBoxContainer:
	var barra: ProgressBar
	var valor := Label.new()

	func _init(icone: String, nome: String, cor: Color) -> void:
		add_theme_constant_override("separation", 1)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var topo := HBoxContainer.new()
		topo.add_child(Icones.criar(icone, 26))
		var rotulo := Label.new()
		rotulo.text = nome
		rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		topo.add_child(rotulo)
		topo.add_child(valor)
		add_child(topo)
		barra = Kit.barra(cor)
		add_child(barra)

	func mostrar(texto: String, parte: float, dica: String) -> void:
		valor.text = texto
		barra.value = clampf(parte, 0.0, 1.0)
		tooltip_text = dica


func _ready() -> void:
	add_theme_constant_override("separation", 22)
	var medalhoes := GridContainer.new()
	medalhoes.columns = 3
	medalhoes.add_theme_constant_override("h_separation", 6)
	medalhoes.add_theme_constant_override("v_separation", 4)
	for m in [_felicidade, _atratividade, _desenvolvimento,
			Medalhao.new("recurso_satisfacao", "Lealdade", Color.GRAY, true),
			Medalhao.new("recurso_denario", "Importância", Color.GRAY, true),
			_rotas]:
		m.custom_minimum_size.x = 96
		medalhoes.add_child(m)
	add_child(medalhoes)
	var barras := VBoxContainer.new()
	barras.custom_minimum_size.x = LARGURA_BARRAS
	barras.add_theme_constant_override("separation", 10)
	for linha in [_comida, _populacao, _armazem, _agua[0]]:
		barras.add_child(linha)
	add_child(barras)
	var direita := VBoxContainer.new()
	direita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direita.add_child(Estilo.secao("Produzindo por dia"))
	_producao.columns = COLUNAS_PRODUCAO
	_producao.add_theme_constant_override("h_separation", 4)
	_producao.add_theme_constant_override("v_separation", 4)
	direita.add_child(_producao)
	add_child(direita)


func mostrar(c: Cidade) -> void:
	_medalhoes(c)
	var dias := c.dias_de_comida()
	_comida.mostrar("%s · %s dias" % [Formato.numero(floorf(c.estoque.pontos_de_comida())), "∞" if dias == INF else Formato.decimal(dias)],
		dias / Config.numero("populacao", "dias_boa"),
		"Pontos de comida em estoque e para quantos dias dão.\nSaldo: %s pontos por dia." % Formato.decimal(c.saldo_de_comida()))
	var n := c.nivel()
	var de := Cidade.minimo_da_categoria(n)
	var ate := Cidade.minimo_da_categoria(n + 1) if n < Cidade.CATEGORIAS.size() else de
	_populacao.mostrar(Formato.numero(c.habitantes()), 1.0 if ate <= de else (c.populacao - de) / (ate - de),
		"%s. %s" % [c.categoria(), "Próxima categoria (%s) com %s habitantes." % [Cidade.CATEGORIAS[n], Formato.numero(ate)] if ate > de else "Categoria máxima."])
	var cheio := Armazem.mais_cheio(c)
	_armazem.mostrar("%s %s/%s" % [Itens.nome(cheio[0]), Formato.numero(floorf(cheio[1])), Formato.numero(cheio[2])] if cheio[0] != "" else "vazio",
		cheio[1] / cheio[2], "O item mais cheio. Detalhes na aba Armazém.")
	_agua[1].text = "Água: %s de %s pessoas · +%d%% crescimento" % [Formato.numero(Estatisticas.agua(c)), Formato.numero(c.habitantes()),
		roundi(Estatisticas.bonus_agua(c) * 100.0)]
	_agua[0].tooltip_text = "A água não se guarda: poços, fontes, cisternas e aquedutos abastecem pessoas e fazem a cidade crescer mais rápido (até +%d%% com todos abastecidos)." % roundi(Config.numero("agua", "bonus_maximo") * 100.0)
	_mostrar_producao(c)


func _medalhoes(c: Cidade) -> void:
	var fel := Estatisticas.felicidade(c)
	var partes: Array[String] = []
	for p: Array in fel.partes:
		if absf(p[1]) >= 0.5:
			partes.append("%s %s%d" % [p[0], "+" if p[1] >= 0.0 else "−", roundi(absf(p[1]))])
	_felicidade.mostrar("%d%%" % roundi(fel.total * 100.0), fel.total, "Felicidade: %s.\nCrescimento do dia × %s.\nLazer %s de %s pedidos · religião %s de %s pedidos." % [
		" · ".join(partes), Formato.decimal(Estatisticas.fator_crescimento(c)),
		Formato.decimal(Estatisticas.efeito(c, "lazer")), Formato.decimal(c.populacao / 100.0 * Config.numero("felicidade", "lazer_por_100")),
		Formato.decimal(Estatisticas.efeito(c, "religiao")), Formato.decimal(c.populacao / 100.0 * Config.numero("felicidade", "religiao_por_100"))])
	var atr := Estatisticas.atratividade(c)
	var rotas := Rotas.da_cidade(c)
	var ativos := 0
	for r in rotas:
		ativos += r.comboios.filter(func(o: Comboio) -> bool: return o.estado in [Comboio.Estado.VIAJANDO, Comboio.Estado.ESPERANDO]).size()
	_rotas.mostrar(str(rotas.size()), rotas.size() / 5.0, "%d rota(s) de carroça saem daqui ou vêm para cá, com %d comboio(s) ativo(s). Veja a aba Rotas." % [rotas.size(), ativos])
	_atratividade.mostrar(Formato.numero(atr), atr / 100.0, "Atratividade: templos, monumentos, jardins e fontes. Vai atrair gente e comércio (em breve).")
	var nivel := Estatisticas.nivel_desenvolvimento(c)
	var falta := Estatisticas.falta_para_proximo(c)
	var pontos := Estatisticas.pontos_desenvolvimento(c)
	_desenvolvimento.mostrar("%s · +%d%%" % [Evolucao.romano(nivel), roundi((Estatisticas.bonus_producao(c) - 1.0) * 100.0)],
		1.0 if falta <= 0.0 else pontos / (pontos + falta),
		"Desenvolvimento: bônus na produção de todos os edifícios.\n%s pontos%s (administração + categoria da cidade)." % [
			Formato.numero(pontos), "; faltam %s para o nível %s" % [Formato.numero(ceilf(falta)), Evolucao.romano(nivel + 1)] if falta > 0.0 else ", nível máximo"])


# Cada item que sobe por dia num nicho: ícone e "+N" em verde.
func _mostrar_producao(c: Cidade) -> void:
	for filho in _producao.get_children():
		filho.queue_free()
	var saldo := Producao.saldo_da_cidade(c)
	var itens := saldo.keys().filter(func(i: String) -> bool: return saldo[i] > 0.01)
	itens.sort_custom(func(a: String, b: String) -> bool: return saldo[a] > saldo[b])
	for item: String in itens:
		var casa := PanelContainer.new()
		casa.add_theme_stylebox_override("panel", Kit.caixa("nicho"))
		casa.tooltip_text = "%s: +%s por dia" % [Itens.nome(item), Formato.decimal(saldo[item])]
		var coluna := VBoxContainer.new()
		coluna.add_theme_constant_override("separation", -2)
		coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icone := Icones.criar(item, 34)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coluna.add_child(icone)
		var n := Label.new()
		n.text = "+" + Formato.decimal(saldo[item]).trim_suffix(",0")
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_font_size_override("font_size", 14)
		n.add_theme_color_override("font_color", Estilo.BOM)
		coluna.add_child(n)
		casa.add_child(coluna)
		casa.custom_minimum_size = Vector2(52, 0)
		_producao.add_child(casa)
	if itens.is_empty():
		_producao.add_child(Pecas.dica("Nada ainda."))
