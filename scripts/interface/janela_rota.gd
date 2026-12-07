# janela_rota.gd — a janela de uma rota (uma JanelaSolta, aberta perto do
# cartão clicado na aba Rotas): o resumo (km, dias, comboios, carroças e o
# que já entregou), o minimapa com o caminho e cada comboio onde está agora
# (redesenhado quando andam), a edição do caminho (passar por / evitar),
# a lista dos comboios (quantas carroças cada um tem; encerrar) e
# "Adicionar mais carroças" (outro comboio na rota). A largura não muda: os
# textos quebram linha.
class_name JanelaRota
extends Node

const LARGURA := 640
const ALTURA_DO_MAPA := 210

var rota: Rota
var janela: JanelaSolta

var _passar: Array[Cidade] = []
var _evitar: Array[Cidade] = []
var _sem_caminho := false
var _mapa: MinimapaRota
var _estados := {}   # Comboio -> Label (texto atualizado quando andam)


static func abrir(dono: Node, r: Rota) -> void:
	var jr := JanelaRota.new()
	jr.rota = r
	jr._passar = r.passar.duplicate()
	jr._evitar = r.evitar.duplicate()
	jr.janela = JanelaSolta.abrir(dono, "rota", "Rota %s" % r.nome(), LARGURA, r.reino.cor, jr._montar)
	jr.janela.add_child(jr)
	Rotas.mudaram.connect(jr._ao_mudar)
	Rotas.andaram.connect(jr._ao_andar)


func _montar(j: JanelaSolta) -> void:
	_estados.clear()
	_mapa = null
	if not Rotas.rotas.has(rota):
		j.coluna.add_child(Pecas.dica("Esta rota não existe mais (todos os comboios foram dispensados)."))
		return
	j.coluna.add_child(_resumo())
	_mapa = MinimapaRota.new()
	_mapa.custom_minimum_size = Vector2(LARGURA - 44, ALTURA_DO_MAPA)
	_mapa.comboios = rota.comboios
	_mapa.mostrar(rota.ida, {}, rota.reino)
	j.coluna.add_child(_mapa)
	j.coluna.add_child(CaminhoExportar.editar_cidades(rota.reino, [rota.origem, rota.destino], _passar, _evitar, _mudar_caminho))
	if _sem_caminho:
		j.coluna.add_child(Estilo.aviso("Com essas escolhas não há caminho por terra; o caminho ficou como estava.", LARGURA - 60))
	j.coluna.add_child(Estilo.secao("Comboios"))
	for k in rota.comboios.size():
		j.coluna.add_child(_cartao(rota.comboios[k], k + 1))
	var novo := Kit.vestir_botao(Estilo.botao("Adicionar mais carroças", func() -> void: JanelaExportar.abrir(j.coluna, rota.destino, rota)))
	novo.tooltip_text = "Mais carroças nesta rota: saem juntas como um comboio novo, com sua carga e suas entregas."
	novo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	j.coluna.add_child(novo)


func _resumo() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var carrocas := 0
	var entregues := 0.0
	for c in rota.comboios:
		carrocas += c.carrocas
		for item: String in c.pedido:
			entregues += c.pedido[item] * c.feitas
	var viagem := Viagem.prever_viagem(rota.ida, 1, rota.reino, Rotas.estradas)
	v.add_child(_texto("%s km · ida %s dia(s), volta %s dia(s) (uma carroça)" % [
		Formato.numero(rota.km()), Formato.decimal(viagem[0].dias), Formato.decimal(viagem[1].dias)]))
	v.add_child(_texto("%d carroça(s) em %d comboio(s) · %s de carga já entregue" % [carrocas, rota.comboios.size(), Formato.numero(entregues)]))
	var caminho := []
	if not rota.passar.is_empty():
		caminho.append("passa por " + ", ".join(rota.passar.map(func(c: Cidade) -> String: return c.nome)))
	if not rota.evitar.is_empty():
		caminho.append("evita " + ", ".join(rota.evitar.map(func(c: Cidade) -> String: return c.nome)))
	if not caminho.is_empty():
		v.add_child(Pecas.dica("Caminho: " + "; ".join(caminho) + "."))
	return v


func _cartao(c: Comboio, numero: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.caixa("cartao"))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	p.add_child(linha)
	linha.add_child(_quantas(c.carrocas))
	var meio := VBoxContainer.new()
	meio.add_theme_constant_override("separation", 0)
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meio.add_child(Pecas.nome_de_edificio("Comboio %d" % numero))
	var carga := HBoxContainer.new()
	carga.add_theme_constant_override("separation", 8)
	carga.add_child(Pecas.dica("Leva:"))
	for item: String in c.pedido:
		carga.add_child(Pecas.item(item, c.pedido[item]))
	carga.add_child(Pecas.dica("· entrega %d %s" % [mini(c.feitas + 1, c.entregas) if c.entregas > 0 else c.feitas + 1,
		"(sem fim)" if c.entregas == 0 else "de %d" % c.entregas]))
	meio.add_child(carga)
	var estado := Estilo.texto("", LARGURA - 250)
	estado.add_theme_font_size_override("font_size", 14)
	_estados[c] = estado
	_pintar_estado(c, estado)
	meio.add_child(estado)
	linha.add_child(meio)
	var botao := Estilo.botao("Encerrar", Rotas.encerrar.bind(c))
	botao.tooltip_text = "O comboio dá meia-volta com a carga e sai da rota ao chegar em casa."
	botao.disabled = c.encerrado
	botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(Kit.vestir_botao(botao))
	return p


# O número de carroças do comboio, grande, num nicho.
func _quantas(n: int) -> Control:
	var caixa := PanelContainer.new()
	caixa.add_theme_stylebox_override("panel", Kit.caixa("nicho"))
	caixa.custom_minimum_size = Vector2(76, 58)
	caixa.tooltip_text = "%d carroça(s) neste comboio" % n
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var numero := Estilo.titulo(str(n))
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.add_theme_font_size_override("font_size", 24)
	v.add_child(numero)
	var nome := Pecas.dica("carroça" if n == 1 else "carroças")
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nome)
	caixa.add_child(v)
	return caixa


## Onde o comboio está e a comida a bordo (ou o aviso dele).
static func texto_do_estado(c: Comboio) -> String:
	if c.encerrado and c.estado == Comboio.Estado.VIAJANDO:
		return "Encerrado: voltando para %s com a carga · comida a bordo %s" % [c.origem.nome, Formato.decimal(c.comida)]
	if c.estado == Comboio.Estado.VIAJANDO:
		var parte := roundi(100.0 * (c.indice + c.fracao) / maxf(1.0, c.perna().size() - 1))
		return "%s: %d%% do caminho · comida a bordo %s%s" % ["Voltando" if c.voltando else "Indo", parte, Formato.decimal(c.comida),
			" · SEM COMIDA, andando devagar" if c.comida <= 0.0 else ""]
	return c.aviso


func _pintar_estado(c: Comboio, l: Label) -> void:
	l.text = texto_do_estado(c)
	var ruim := c.estado == Comboio.Estado.MORTO or (c.estado == Comboio.Estado.VIAJANDO and c.comida <= 0.0)
	l.add_theme_color_override("font_color", Estilo.ALERTA if ruim else Estilo.SUAVE)


func _mudar_caminho() -> void:
	_sem_caminho = not Rotas.mudar_caminho(rota, _passar, _evitar)
	if _sem_caminho:
		_passar = rota.passar.duplicate()
		_evitar = rota.evitar.duplicate()
	janela.refazer()


func _ao_mudar() -> void:
	if is_inside_tree():
		janela.pedir_refazer()


func _ao_andar() -> void:
	if not is_inside_tree():
		return
	if _mapa:
		_mapa.queue_redraw()
	for c: Comboio in _estados:
		_pintar_estado(c, _estados[c])


func _texto(t: String) -> Label:
	var l := Estilo.texto(t, LARGURA - 60)
	l.add_theme_font_size_override("font_size", 15)
	return l
