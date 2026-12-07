# painel_debug.gd — menu de testes ("hack"): dá ouro ao reino, recursos e
# moradores às cidades, liga o crescimento rápido e mostra coisas escondidas
# (divisas, caminho dos comboios, riqueza dos minérios, regiões e estados).
# Só existe quando o jogo roda pelo Godot (modo de teste); some no .exe final.
class_name PainelDebug
extends CanvasLayer

## Ligou ou desligou as linhas azuis (divisas e alcance das cidades).
signal divisas_mudaram(ligadas: bool)
## Ligou ou desligou o tracejado do caminho que falta a cada comboio.
signal caminhos_mudaram(ligados: bool)
## Escolheu o minério cuja riqueza aparece no mapa ("" = nenhum).
signal riqueza_mudou(minerio: String)
## Ligou ou desligou as divisas e os nomes das regiões e dos estados.
signal regioes_mudaram(ligadas: bool)

var reino: Reino

var _lista := ItemList.new()
var _so_selecionada := Estilo.alternador("Recursos só na cidade selecionada")
var _rapido := Estilo.alternador("Crescimento rápido (selecionada)")
var _cidades: Array[Cidade] = []


func _ready() -> void:
	var coluna := Estilo.painel_na_tela(self, Control.PRESET_TOP_RIGHT)
	coluna.get_parent().position.y += 60
	coluna.add_child(Estilo.titulo("Debug"))
	coluna.add_child(_linha("Ouro:", [["+1.000", _dar_ouro.bind(1000.0)], ["+10.000", _dar_ouro.bind(10000.0)]]))
	_lista.custom_minimum_size = Vector2(300, 120)
	_lista.item_selected.connect(func(_i: int) -> void: _mostrar_selecionada())
	coluna.add_child(_lista)
	coluna.add_child(_so_selecionada)
	coluna.add_child(_linha("+1.000:", [["batata", _dar.bind("batata")], ["madeira", _dar.bind("madeira")],
		["pedra", _dar.bind("pedra")]]))
	coluna.add_child(_linha("+1.000:", [["tábuas", _dar.bind("tabuas")], ["tijolos", _dar.bind("tijolos")],
		["telhas", _dar.bind("telhas")], ["ferramentas", _dar.bind("ferramentas")]]))
	coluna.add_child(_linha("Selecionada:", [["+100 moradores", _dar_moradores.bind(100.0)],
		["+1.000", _dar_moradores.bind(1000.0)]]))
	_rapido.toggled.connect(_alternar_rapido)
	coluna.add_child(_rapido)
	var divisas := Estilo.alternador("Mostrar divisas e alcance das cidades")
	divisas.button_pressed = true
	divisas.toggled.connect(func(v: bool) -> void: divisas_mudaram.emit(v))
	coluna.add_child(divisas)
	var caminhos := Estilo.alternador("Mostrar o caminho que falta aos comboios")
	caminhos.toggled.connect(func(v: bool) -> void: caminhos_mudaram.emit(v))
	coluna.add_child(caminhos)
	coluna.add_child(_escolha_de_minerio())
	var regioes := Estilo.alternador("Mostrar regiões e estados")
	regioes.toggled.connect(func(v: bool) -> void: regioes_mudaram.emit(v))
	coluna.add_child(regioes)
	coluna.add_child(Estilo.botao("Fechar", hide))
	visible = false
	Cidades.mudaram.connect(_atualizar_lista)
	Cidades.cidade_criada.connect(func(_c: Cidade) -> void: _atualizar_lista())


func alternar() -> void:
	visible = not visible
	_atualizar_lista()


# "Riqueza no mapa: [nenhum | ferro | cobre...]" (as zonas de minério).
func _escolha_de_minerio() -> HBoxContainer:
	var linha := HBoxContainer.new()
	var l := Label.new()
	l.text = "Riqueza no mapa:"
	linha.add_child(l)
	var escolha := OptionButton.new()
	escolha.focus_mode = Control.FOCUS_NONE
	escolha.add_item("nenhum")
	var nomes: Dictionary = Catalogo.geral("minerios")
	for m: String in Riqueza.minerios():
		escolha.add_item(nomes[m])
	escolha.item_selected.connect(func(i: int) -> void:
		riqueza_mudou.emit("" if i == 0 else Riqueza.minerios()[i - 1]))
	linha.add_child(escolha)
	return linha


func _linha(rotulo: String, botoes: Array) -> HBoxContainer:
	var linha := HBoxContainer.new()
	var l := Label.new()
	l.text = rotulo
	linha.add_child(l)
	for b: Array in botoes:
		linha.add_child(Estilo.botao(b[0], b[1]))
	return linha


func _atualizar_lista() -> void:
	if not visible or reino == null:
		return
	var marcada := _selecionada()
	_cidades = Cidades.do_reino(reino)
	_lista.clear()
	for c in _cidades:
		_lista.add_item("%s — %s hab. · comida %s pontos" % [c.nome, Formato.numero(c.habitantes()), Formato.numero(c.estoque.pontos_de_comida())])
		if c == marcada:
			_lista.select(_lista.item_count - 1)


func _selecionada() -> Cidade:
	var marcados := _lista.get_selected_items()
	return _cidades[marcados[0]] if not marcados.is_empty() and marcados[0] < _cidades.size() else null


func _mostrar_selecionada() -> void:
	var c := _selecionada()
	_rapido.set_pressed_no_signal(c != null and c.crescimento_rapido)


func _dar_ouro(quanto: float) -> void:
	reino.ouro += quanto
	Territorio.reinos_mudaram.emit()


func _dar(recurso: String) -> void:
	var alvo: Array[Cidade] = _cidades
	if _so_selecionada.button_pressed:
		alvo = [_selecionada()] if _selecionada() else []
	for c in alvo:
		c.estoque.guardar(recurso, 1000.0)
	Cidades.mudaram.emit()


func _dar_moradores(quantos: float) -> void:
	var c := _selecionada()
	if c:
		c.populacao += quantos
		Cidades.mudaram.emit()


func _alternar_rapido(ligado: bool) -> void:
	var c := _selecionada()
	if c:
		c.crescimento_rapido = ligado
