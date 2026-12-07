# aba_construir.gd — aba "Construir" do painel da cidade: tudo o que dá para
# construir na categoria escolhida, em ícones lado a lado (apagados quando
# falta algo). Passar o mouse mostra a ficha (FichaEdificio: o que produz,
# o que consome, o custo, onde cabe e o que falta); clicar constrói. O
# alternador esconde o que ainda não dá.
class_name AbaConstruir
extends AbaPorCategoria

var _so_possiveis := false
var _pode := {}   # id do tipo -> dá para construir agora (da última _assinatura)


func _ready() -> void:
	super._ready()
	var possiveis := Kit.vestir_botao(Estilo.alternador("Só o que dá para construir"))
	possiveis.toggled.connect(func(v: bool) -> void: _so_possiveis = v; mostrar(_cidade))
	add_child(possiveis)
	move_child(possiveis, 1)


func _assinatura(c: Cidade, categoria: Array) -> String:
	_pode.clear()
	var partes := PackedStringArray([str(_so_possiveis)])
	for t: Dictionary in Catalogo.edificios():
		if categoria[2].has(t.grupo):
			_pode[t.id] = Obras.faltas(c, t).is_empty()
			partes.append("%s%d" % [t.id, int(_pode[t.id])])
	return ",".join(partes)


func _preencher(c: Cidade, _categoria: Array) -> void:
	for t: Dictionary in Catalogo.edificios():
		if not _pode.has(t.id):
			continue
		var pode: bool = _pode[t.id]
		if _so_possiveis and not pode:
			continue
		var b := BotaoEdificio.criar(FichaEdificio.icone_de(t), FichaEdificio.do_tipo.bind(c, t), not pode)
		b.pressed.connect(func() -> void:
			if Obras.faltas(c, t).is_empty():
				Cidades.construir(c, t))
		_lista.add_child(b)


func _vazio() -> String:
	return "Nada para construir aqui agora." if _so_possiveis else "Nenhum edifício nesta categoria."
