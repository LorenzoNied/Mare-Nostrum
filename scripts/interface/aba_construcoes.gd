# aba_construcoes.gd — aba "Construções" do painel da cidade: tudo o que a
# cidade tem ("Todas" ou por categoria), em ícones lado a lado, com o nível
# e um ponto de estado. Passar o mouse mostra a ficha; clicar abre a ficha
# com os botões (FichaConstrucao) ao lado do painel.
class_name AbaConstrucoes
extends AbaPorCategoria


func _categorias() -> Array:
	return [["Todas", "", []]] + Catalogo.categorias()


func _titulo_da_categoria(c: Cidade, categoria: Array) -> String:
	return "%s (%d)" % [categoria[0], _da_categoria(c, categoria).size()]


func _assinatura(c: Cidade, categoria: Array) -> String:
	var partes := PackedStringArray()
	for e: Edificio in _da_categoria(c, categoria):
		partes.append("%s%d%d%s" % [e.tipo.id, e.nivel, e.estado, FichaConstrucao.cor_do_estado(e).to_html()])
	return ",".join(partes)


func _preencher(c: Cidade, categoria: Array) -> void:
	var meus := _da_categoria(c, categoria)
	meus.sort_custom(func(a: Edificio, b: Edificio) -> bool:
		return Catalogo.edificios().find(a.tipo) < Catalogo.edificios().find(b.tipo))
	for e: Edificio in meus:
		var b := BotaoEdificio.criar(FichaEdificio.icone_de(e.tipo), FichaConstrucao.ficha.bind(c, e), e.estado == Edificio.Estado.OBRA)
		b.marcar_nivel(Evolucao.romano(e.nivel))
		b.marcar_estado(FichaConstrucao.cor_do_estado(e))
		b.pressed.connect(FichaConstrucao.abrir.bind(self, c, e))
		_lista.add_child(b)


func _vazio() -> String:
	return "Nenhuma construção aqui ainda. Veja a aba Construir."


func _da_categoria(c: Cidade, categoria: Array) -> Array:
	return c.edificios.filter(func(e: Edificio) -> bool: return categoria[0] == "Todas" or categoria[2].has(e.tipo.grupo))
