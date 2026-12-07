# aba_rotas.gd — aba "Rotas" do painel da cidade: o botão Exportar (trazer
# carga de outra cidade do reino) e as rotas que saem daqui ou vêm para cá,
# uma por cartão: de onde para onde, quantos comboios e carroças e como
# estão. Clicar no cartão abre a janela da rota (JanelaRota) ao lado.
class_name AbaRotas
extends VBoxContainer

var _cidade: Cidade
var _lista := VBoxContainer.new()


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var exportar := Kit.vestir_botao(Estilo.botao("Exportar: trazer carga para cá", func() -> void: JanelaExportar.abrir(self, _cidade)))
	exportar.tooltip_text = "Escolha a cidade que manda, as carroças, a carga e o caminho."
	exportar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(exportar)
	var rolagem := ScrollContainer.new()
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 5)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(_lista)
	add_child(rolagem)


func mostrar(c: Cidade) -> void:
	_cidade = c
	if c == null or not is_node_ready():
		return
	for filho in _lista.get_children():
		filho.queue_free()
	for r in Rotas.da_cidade(c):
		_lista.add_child(_cartao(r))
	if _lista.get_child_count() == 0:
		_lista.add_child(Pecas.dica("Nenhuma rota de carroça passa por %s." % c.nome))


func _cartao(r: Rota) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.caixa("cartao"))
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.tooltip_text = "Clique para ver a rota no mapa, os comboios e editar."
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			JanelaRota.abrir(p, r))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(linha)
	linha.add_child(Icones.criar("edificio_mercado", 40))
	var meio := VBoxContainer.new()
	meio.add_theme_constant_override("separation", 0)
	meio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var carrocas := 0
	for c in r.comboios:
		carrocas += c.carrocas
	meio.add_child(Pecas.nome_de_edificio("%s · %s km" % [r.nome(), Formato.numero(r.km())]))
	meio.add_child(Pecas.dica("%d carroça(s) em %d comboio(s) · %s" % [carrocas, r.comboios.size(), _situacao(r)]))
	linha.add_child(meio)
	for filho in meio.get_children() + linha.get_children():
		if filho is Control:
			filho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# "2 viajando, 1 esperando, 1 morto".
func _situacao(r: Rota) -> String:
	var nomes := ["esperando", "viajando", "terminado", "morto"]
	var conta := [0, 0, 0, 0]
	for c in r.comboios:
		conta[c.estado] += 1
	var partes: Array[String] = []
	for k in 4:
		if conta[k] > 0:
			partes.append("%d %s" % [conta[k], nomes[k]])
	return ", ".join(partes)
