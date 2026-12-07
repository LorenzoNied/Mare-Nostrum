# painel_fundacao.gd — abre ao clicar numa plaquinha: o jogador escolhe de
# qual cidade saem a gente e os recursos do povoado novo. As cidades que
# podem pagar vêm primeiro; as outras mostram o que falta. Em cima, o que é
# preciso para fundar. "Exportar" manda carga de carroça para a plaquinha
# (fica guardada; a comida, a madeira e a pedra dela pagam a fundação primeiro).
class_name PainelFundacao
extends CanvasLayer

var _plaquinha: Plaquinha
var _origem: Cidade        # escolhida, esperando confirmar
var _coluna: VBoxContainer
var _remontagem := Adiado.new(func() -> void: if visible: _montar())


func _ready() -> void:
	_coluna = Estilo.painel_na_tela(self, Control.PRESET_CENTER_RIGHT)
	visible = false
	Cidades.mudaram.connect(_remontagem.pedir)


func mostrar(p: Plaquinha) -> void:
	_plaquinha = p
	_origem = null
	visible = true
	_montar()


func _montar() -> void:
	for filho in _coluna.get_children():
		filho.queue_free()
	_coluna.add_child(Estilo.titulo("%s · Fundação pendente" % _plaquinha.nome))
	if _origem:
		_montar_confirmacao()
	else:
		_montar_lista()


func _montar_lista() -> void:
	_requisitos()
	_chegou()
	_coluna.add_child(_texto("De qual cidade saem os moradores e os recursos?"))
	var cidades := Cidades.do_reino(_plaquinha.reino)
	cidades.sort_custom(func(a: Cidade, b: Cidade) -> bool:
		return Cidades.faltas(a, _plaquinha).is_empty() and not Cidades.faltas(b, _plaquinha).is_empty())
	for c in cidades:
		var linha := HBoxContainer.new()
		var faltas := Cidades.faltas(c, _plaquinha)
		var nome := _texto("%s (%s hab.)" % [c.nome, Formato.numero(c.habitantes())])
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(nome)
		if faltas.is_empty():
			linha.add_child(Estilo.botao("Escolher", func() -> void: _origem = c; _montar()))
		else:
			var falta := _texto("— " + ", ".join(faltas))
			falta.add_theme_color_override("font_color", Estilo.ALERTA)
			linha.add_child(falta)
		_coluna.add_child(linha)
	var exportar := Estilo.botao("Exportar: mandar carga para cá", func() -> void: pass)
	exportar.pressed.connect(func() -> void: JanelaExportar.abrir(exportar, _plaquinha))
	_coluna.add_child(exportar)
	_coluna.add_child(Estilo.botao("Tirar a plaquinha", func() -> void: Cidades.remover(_plaquinha); hide()))
	_coluna.add_child(Estilo.botao("Fechar", hide))


# O que a fundação custa: moradores (saem da cidade escolhida), comida,
# madeira e pedra (a plaquinha paga primeiro) e ouro do reino.
func _requisitos() -> void:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	linha.add_child(_texto("Para fundar:"))
	linha.add_child(Pecas.item("recurso_populacao", Config.numero("povoados", "moradores"), false, 30, "Moradores que saem da cidade escolhida (ela fica com pelo menos 1)"))
	linha.add_child(Pecas.item("recurso_comida", Config.numero("povoados", "comida"), false, 30, "Pontos de comida (vão para o povoado)"))
	for recurso: String in ["madeira", "pedra"]:
		if Config.numero("povoados", recurso) > 0.0:
			linha.add_child(Pecas.item(recurso, Config.numero("povoados", recurso), false, 30))
	linha.add_child(Pecas.item("recurso_denario", Config.numero("povoados", "ouro"), _plaquinha.reino.ouro < Config.numero("povoados", "ouro"), 30, "Ouro do reino"))
	_coluna.add_child(linha)


# O que as carroças já trouxeram (vai para o povoado ao fundar).
func _chegou() -> void:
	if _plaquinha.estoque.itens().is_empty():
		return
	var linha := HBoxContainer.new()
	linha.add_child(_texto("Já chegou:"))
	for item: String in _plaquinha.estoque.itens():
		linha.add_child(Pecas.item(item, floorf(_plaquinha.estoque.quantidade(item))))
	_coluna.add_child(linha)


func _montar_confirmacao() -> void:
	var moradores := Config.numero("povoados", "moradores")
	_coluna.add_child(_texto("Enviar %s moradores de %s para fundar %s.\n%s ficará com %s habitantes.\n\nTambém saem %s pontos de comida e %s de madeira (primeiro da plaquinha, o resto de %s),\ne %s de ouro do reino." % [
		Formato.numero(moradores), _origem.nome, _plaquinha.nome, _origem.nome,
		Formato.numero(_origem.habitantes() - moradores), Formato.numero(Config.numero("povoados", "comida")),
		Formato.numero(Config.numero("povoados", "madeira")), _origem.nome, Formato.numero(Config.numero("povoados", "ouro"))]))
	var linha := HBoxContainer.new()
	linha.add_child(Estilo.botao("Fundar", _fundar))
	linha.add_child(Estilo.botao("Voltar", func() -> void: _origem = null; _montar()))
	_coluna.add_child(linha)


func _fundar() -> void:
	if Cidades.fundar_povoado(_plaquinha, _origem):
		hide()
	else:   # o saldo mudou desde a escolha
		_origem = null
		_montar()


func _texto(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l
