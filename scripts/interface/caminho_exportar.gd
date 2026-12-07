# caminho_exportar.gd — a coluna da direita da janela Exportar: o minimapa
# do caminho, as cidades para passar por (reabastecer) ou evitar, a
# previsão (dias, comida, paradas e onde morreria) e o botão Partir.
class_name CaminhoExportar

const ESTADOS := ["livre", "passar por", "evitar"]


static func montar(ex: JanelaExportar, v: VBoxContainer) -> void:
	v.add_child(Estilo.secao("5. Caminho"))
	var mapa := MinimapaRota.new()
	v.add_child(mapa)
	var caminho := ex.caminho()
	var ida := {}
	var volta := {}
	if not caminho.is_empty():
		var viagem := Viagem.prever_viagem(caminho, ex.carrocas, ex.reino, Rotas.estradas)
		ida = viagem[0]
		volta = viagem[1]
	mapa.mostrar(caminho, ida, ex.reino)
	if ex.fornecedor:
		v.add_child(editar_cidades(ex.reino, [ex.fornecedor, ex.destino], ex.passar, ex.evitar, ex.janela.refazer))
	if ex.rota_existente():
		v.add_child(Pecas.dica("Já existe a rota %s: o comboio entra nela, e o caminho escolhido vale para todos." % ex.rota_existente().nome()))
	_previsao(ex, v, caminho, ida, volta)
	var partir := Kit.vestir_botao(Estilo.botao("Partir", ex.partir))
	var falta := ""
	if ex.fornecedor == null:
		falta = "Escolha de qual cidade sai a carga."
	elif ex.pedido.is_empty():
		falta = "Escolha a carga."
	elif caminho.is_empty():
		falta = "Não há caminho por terra."
	partir.disabled = falta != ""
	partir.tooltip_text = falta if falta != "" else "O comboio sai agora com a carga e a comida da viagem."
	partir.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(partir)


## Botões de cada cidade do reino (menos as de "fora"): livre → passar por
## (reabastecer) → evitar. Muda as listas e chama "ao_mudar".
static func editar_cidades(reino: Reino, fora: Array, passar: Array[Cidade], evitar: Array[Cidade], ao_mudar: Callable) -> Control:
	var fileira := HFlowContainer.new()
	var outras := Cidades.do_reino(reino).filter(func(c: Cidade) -> bool: return not fora.has(c))
	if outras.is_empty():
		return fileira
	fileira.add_child(Pecas.dica("Editar o caminho:"))
	for c: Cidade in outras:
		var estado := 1 if passar.has(c) else (2 if evitar.has(c) else 0)
		var b := Kit.vestir_botao(Estilo.botao("%s: %s" % [c.nome, ESTADOS[estado]], func() -> void:
			passar.erase(c)
			evitar.erase(c)
			match (estado + 1) % 3:
				1: passar.append(c)
				2: evitar.append(c)
			ao_mudar.call()))
		b.tooltip_text = "Clique para trocar: livre → passar por (reabastecer) → evitar."
		b.add_theme_color_override("font_color", [Estilo.CREME, Estilo.BOM, Estilo.ALERTA][estado])
		fileira.add_child(b)
	return fileira


static func _previsao(ex: JanelaExportar, v: VBoxContainer, caminho: Array[Vector2i], ida: Dictionary, volta: Dictionary) -> void:
	if ex.fornecedor == null:
		return
	if caminho.is_empty():
		v.add_child(Estilo.aviso("Não há caminho por terra entre %s e %s." % [ex.fornecedor.nome, ex.destino.nome], 420))
		return
	var km := Rota.km_de(caminho)
	v.add_child(_texto("Ida: %s dia(s) · volta: %s dia(s) · %s km" % [Formato.decimal(ida.dias), Formato.decimal(volta.dias), Formato.numero(km)]))
	var gasto_ida := Viagem.comida_ate_o_fim(caminho, 0, ex.carrocas, Rotas.estradas)
	v.add_child(_texto("Comida: %s da ida e da volta juntas; leva %s de %s." % [Formato.decimal(gasto_ida * 2.0), Formato.decimal(ida.pontos[0].pegou), ex.fornecedor.nome]))
	var paradas: Array[String] = []
	for p: Dictionary in ida.pontos.slice(1) + volta.pontos.slice(1):
		if p.pegou > 0.0:
			paradas.append("%s (+%s)" % [p.parada.nome, Formato.decimal(p.pegou)])
	if not paradas.is_empty():
		v.add_child(_texto("Reabastece em: " + ", ".join(paradas) + "."))
	if ida.morte >= 0 or volta.morte >= 0:
		v.add_child(Estilo.aviso("Sem comida, o comboio morre no caminho%s. Passe por uma cidade com comida ou use menos carroças." % (" (X no mapa)" if ida.morte >= 0 else " da volta"), 420))
	elif ida.comida <= 0.0 or volta.comida <= 0.0:
		v.add_child(Estilo.aviso("A comida acaba antes do fim: o comboio chega, mas bem devagar.", 420))


static func _texto(t: String) -> Label:
	var l := Estilo.texto(t, 420)
	l.add_theme_font_size_override("font_size", 15)
	return l
