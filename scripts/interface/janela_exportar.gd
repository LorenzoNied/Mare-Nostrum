# janela_exportar.gd — a janela "Exportar" (uma JanelaSolta): monta a rota
# de carroças que traz carga para uma cidade ou plaquinha. À esquerda:
# 1) de qual cidade sai, 2) quantas carroças (somam um só espaço de carga),
# 3) a carga e 4) quantas entregas. À direita (CaminhoExportar): o
# minimapa, passar por/evitar cidades, a previsão e o botão Partir.
# Se já há rota entre as duas cidades, o comboio novo entra nela (aberta
# pela janela da rota, a cidade que manda já vem escolhida e travada).
class_name JanelaExportar
extends Node

const LARGURA := 900
const PASSO_DA_CARGA := 10.0

var destino: Object          # Cidade ou Plaquinha
var reino: Reino
var fornecedor: Cidade
var carrocas := 1
var pedido := {}             # item -> quantidade
var entregas := 1
var sem_fim := false
var passar: Array[Cidade] = []
var evitar: Array[Cidade] = []
var travado := false         # a cidade que manda veio da rota e não muda
var janela: JanelaSolta

var _caminho: Array[Vector2i] = []
var _chave_do_caminho := ""


## Abre perto de "dono" (o botão que chamou), para trazer carga ao
## "destino". Com "rota", é um comboio a mais nela.
static func abrir(dono: Node, destino_: Object, rota: Rota = null) -> void:
	var ex := JanelaExportar.new()
	ex.destino = destino_
	ex.reino = destino_.reino
	var titulo := "Exportar para %s" % destino_.nome
	if rota:
		ex.fornecedor = rota.origem
		ex.passar = rota.passar.duplicate()
		ex.evitar = rota.evitar.duplicate()
		ex.travado = true
		titulo = "Novo comboio · %s" % rota.nome()
	ex.janela = JanelaSolta.abrir(dono, "exportar", titulo, LARGURA, destino_.reino.cor, ex._montar)
	ex.janela.add_child(ex)


## A rota que já liga a cidade que manda ao destino (ou null).
func rota_existente() -> Rota:
	return Rotas.rota_entre(fornecedor, destino) if fornecedor else null


func capacidade() -> float:
	return carrocas * Config.numero("rotas", "carga_por_carroca")


func carga_total() -> float:
	var total := 0.0
	for item: String in pedido:
		total += pedido[item]
	return total


## O caminho do fornecedor ao destino (refeito só quando algo muda).
func caminho() -> Array[Vector2i]:
	if fornecedor == null:
		return []
	var chave := "%s|%s|%s" % [fornecedor.nome, passar.map(func(c: Cidade) -> String: return c.nome), evitar.map(func(c: Cidade) -> String: return c.nome)]
	if chave != _chave_do_caminho:
		_chave_do_caminho = chave
		var paradas: Array[Vector2i] = []
		for c in passar:
			paradas.append(c.celula)
		var longe: Array[Vector2i] = []
		for c in evitar:
			longe.append(c.celula)
		_caminho = Caminhos.achar(fornecedor.celula, destino.celula, paradas, longe, Rotas.estradas)
	return _caminho


func partir() -> void:
	Rotas.criar(fornecedor, destino, carrocas, pedido, 0 if sem_fim else entregas, caminho(), passar, evitar)
	janela.fechar()


func _montar(j: JanelaSolta) -> void:
	var lados := HBoxContainer.new()
	lados.add_theme_constant_override("separation", 16)
	var esquerda := VBoxContainer.new()
	esquerda.add_theme_constant_override("separation", 6)
	esquerda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lados.add_child(esquerda)
	lados.add_child(VSeparator.new())
	var direita := VBoxContainer.new()
	direita.add_theme_constant_override("separation", 6)
	lados.add_child(direita)
	j.coluna.add_child(lados)
	_fornecedores(esquerda)
	_carrocas(esquerda)
	_carga(esquerda)
	_entregas(esquerda)
	CaminhoExportar.montar(self, direita)


func _fornecedores(v: VBoxContainer) -> void:
	v.add_child(Estilo.secao("1. De qual cidade sai a carga"))
	var fileira := HFlowContainer.new()
	for c: Cidade in Cidades.do_reino(reino):
		if c == destino or (travado and c != fornecedor):
			continue
		var b := _escolha(c.nome, c == fornecedor, func() -> void:
			if fornecedor != c:
				_trocar_fornecedor(c)
			janela.refazer())
		b.tooltip_text = "%s: %s habitantes · %s pontos de comida" % [c.nome, Formato.numero(c.habitantes()), Formato.numero(floorf(c.estoque.pontos_de_comida()))]
		fileira.add_child(b)
	if fileira.get_child_count() == 0:
		v.add_child(Pecas.dica("O reino não tem outra cidade para mandar carga."))
	v.add_child(fileira)


func _carrocas(v: VBoxContainer) -> void:
	v.add_child(Estilo.secao("2. Carroças (somam o espaço de carga)"))
	var linha := HBoxContainer.new()
	for n in range(1, int(Config.numero("rotas", "carrocas_max")) + 1):
		linha.add_child(_escolha(str(n), n == carrocas, func() -> void:
			carrocas = n
			_caber()
			janela.refazer()))
	var espaco := Pecas.dica("  Espaço: %s de %s" % [Formato.numero(carga_total()), Formato.numero(capacidade())])
	linha.add_child(espaco)
	v.add_child(linha)


func _carga(v: VBoxContainer) -> void:
	v.add_child(Estilo.secao("3. Carga"))
	if fornecedor == null:
		v.add_child(Pecas.dica("Escolha a cidade de onde sai a carga."))
		return
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 14)
	for item: String in fornecedor.estoque.itens():
		var tem := floorf(fornecedor.estoque.quantidade(item))
		if tem < 1.0:
			continue
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 4)
		linha.add_child(Icones.criar(item, 26))
		var q: float = pedido.get(item, 0.0)
		var texto := Label.new()
		texto.text = "%s / %s" % [Formato.numero(q), Formato.numero(tem)]
		texto.tooltip_text = Itens.nome(item)
		texto.mouse_filter = Control.MOUSE_FILTER_STOP
		texto.custom_minimum_size.x = 92
		texto.add_theme_color_override("font_color", Estilo.OURO if q > 0.0 else Estilo.SUAVE)
		linha.add_child(texto)
		linha.add_child(_mais_menos("−", func() -> void: _mudar(item, -PASSO_DA_CARGA)))
		linha.add_child(_mais_menos("+", func() -> void: _mudar(item, PASSO_DA_CARGA)))
		grade.add_child(linha)
	v.add_child(grade)


func _entregas(v: VBoxContainer) -> void:
	v.add_child(Estilo.secao("4. Entregas"))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	linha.add_child(_mais_menos("−", func() -> void: entregas = maxi(1, entregas - 1); sem_fim = false; janela.refazer()))
	var n := Label.new()
	n.text = "sem fim" if sem_fim else str(entregas)
	n.custom_minimum_size.x = 60
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	linha.add_child(n)
	linha.add_child(_mais_menos("+", func() -> void: entregas += 1; sem_fim = false; janela.refazer()))
	linha.add_child(_escolha("Sem fim", sem_fim, func() -> void: sem_fim = not sem_fim; janela.refazer()))
	v.add_child(linha)
	v.add_child(Pecas.dica("Depois de cada entrega o comboio volta junto para %s." % (fornecedor.nome if fornecedor else "a cidade de origem")))


# Põe ou tira carga, sem passar do estoque nem do espaço do comboio.
func _mudar(item: String, n: float) -> void:
	var q: float = pedido.get(item, 0.0)
	var tem := floorf(fornecedor.estoque.quantidade(item))
	q = clampf(q + n, 0.0, minf(tem, q + capacidade() - carga_total()))
	if q > 0.0:
		pedido[item] = q
	else:
		pedido.erase(item)
	janela.refazer()


# Outra cidade manda: se já há rota dela para cá, o caminho vem da rota.
func _trocar_fornecedor(c: Cidade) -> void:
	fornecedor = c
	pedido = {}
	var r := rota_existente()
	passar = r.passar.duplicate() if r else passar.filter(func(o: Cidade) -> bool: return o != c)
	evitar = r.evitar.duplicate() if r else evitar.filter(func(o: Cidade) -> bool: return o != c)


# Menos carroças: tira carga até caber.
func _caber() -> void:
	for item: String in pedido.keys():
		var sobra := carga_total() - capacidade()
		if sobra <= 0.0:
			return
		pedido[item] = maxf(0.0, pedido[item] - sobra)
		if pedido[item] <= 0.0:
			pedido.erase(item)


# Placa de bronze (destaca do fundo de pedra); a escolhida fica dourada.
func _escolha(texto: String, escolhido: bool, acao: Callable) -> Button:
	var b := Kit.vestir_botao(Estilo.botao(texto, acao))
	b.add_theme_font_override("font", Estilo.fonte_texto())
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Estilo.OURO if escolhido else Estilo.CREME)
	b.custom_minimum_size = Vector2(44, 40)
	if escolhido:
		b.add_theme_stylebox_override("normal", Kit.caixa("botao_ativo"))
	return b


func _mais_menos(texto: String, acao: Callable) -> Button:
	var b := Kit.vestir_botao(Estilo.botao(texto, acao))
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Estilo.OURO)
	b.custom_minimum_size = Vector2(44, 40)
	return b
