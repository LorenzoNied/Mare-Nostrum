# janela_solta.gd — janela que não trava o jogo: faixa com o título, o
# alfinete e o X; arrasta pela faixa; o resto da tela continua clicável e
# nada escurece. Abre ao lado do painel que a chamou, na altura do botão. O conteúdo é refeito
# quando as cidades mudam ("montar" recebe a janela e enche a coluna).
# Sem alfinete, fecha junto com o painel dono e é trocada pela próxima
# janela do mesmo tipo; fixada, só fecha no X.
class_name JanelaSolta
extends CanvasLayer

const CAMADA := 20       # acima do mapa e da barra do topo
const ESPACO := 8        # distância do painel ao lado

static var _abertas: Array[JanelaSolta] = []
static var _topo := CAMADA

var chave := ""          # tipo da janela ("consumo", "ficha"...)
var dono: Node           # o painel que abriu
var fixada := false
var coluna := VBoxContainer.new()   # conteúdo, refeito a cada mudança

var _moldura := PanelContainer.new()
var _faixa := PanelContainer.new()
var _montar: Callable
var _refazer_depois := Adiado.new(refazer)


## Abre a janela ao lado do painel de "dono" (o botão ou cartão que chamou),
## na altura dele.
static func abrir(dono_: Node, chave_: String, titulo: String, largura: int, cor: Color, montar: Callable) -> JanelaSolta:
	var camada := camada_de(dono_)
	for j in _abertas.duplicate():
		if j.chave == chave_ and not j.fixada:
			j.fechar()
	var j := JanelaSolta.new()
	j.chave = chave_
	j.dono = camada
	j._montar = montar
	dono_.get_tree().current_scene.add_child(j)
	j._criar(titulo, largura, cor)
	j._ao_lado.call_deferred(painel_de(dono_, camada), dono_ as Control)
	return j


## Fecha as janelas sem alfinete de um painel (ele fechou ou trocou de cidade).
static func fechar_do_dono(camada: Node) -> void:
	for j in _abertas.duplicate():
		if j.dono == camada and not j.fixada:
			j.fechar()


## A próxima camada de cima (para trazer janela ou painel para a frente).
static func proxima_camada() -> int:
	_topo += 1
	return _topo


## A camada (CanvasLayer) do painel em que o nó está.
static func camada_de(no: Node) -> Node:
	while no and not (no is CanvasLayer):
		no = no.get_parent()
	return no


## Onde a janela está na tela (as janelas que ela abre ficam ao lado).
func retangulo() -> Rect2:
	return _moldura.get_global_rect()


func fechar() -> void:
	_abertas.erase(self)
	queue_free()


func trazer_para_frente() -> void:
	layer = proxima_camada()


func _criar(titulo: String, largura: int, cor: Color) -> void:
	_abertas.append(self)
	tree_exiting.connect(func() -> void: _abertas.erase(self))
	layer = proxima_camada()
	_moldura.theme = Estilo.tema()
	_moldura.add_theme_stylebox_override("panel", Kit.moldura_aberta())
	_moldura.custom_minimum_size.x = largura
	_moldura.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			trazer_para_frente())
	add_child(_moldura)
	var tudo := VBoxContainer.new()
	tudo.add_theme_constant_override("separation", 0)
	_moldura.add_child(tudo)
	_faixa.add_theme_stylebox_override("panel", Kit.faixa(cor))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	var nome := Estilo.titulo(titulo)
	nome.add_theme_color_override("font_color", Color("#f6e2b0"))
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(nome)
	linha.add_child(Kit.botao_alfinete(func(v: bool) -> void: fixada = v))
	linha.add_child(Kit.botao_fechar(fechar))
	_faixa.add_child(linha)
	Arrasto.ligar(_faixa, _moldura)
	tudo.add_child(_faixa)
	coluna.add_theme_constant_override("separation", 8)
	var corpo := Kit.corpo()
	corpo.add_child(coluna)
	tudo.add_child(corpo)
	Cidades.mudaram.connect(pedir_refazer)
	refazer()


## Refaz no fim do quadro (vários pedidos viram um só).
func pedir_refazer() -> void:
	_refazer_depois.pedir()


## Monta o conteúdo de novo (também quando as cidades mudam).
func refazer() -> void:
	for filho in coluna.get_children():
		coluna.remove_child(filho)
		filho.queue_free()
	_montar.call(self)
	_encolher.call_deferred()


# O tamanho volta ao do conteúdo (textos que quebram linha só se acertam
# depois de montados).
func _encolher() -> void:
	_moldura.reset_size()
	Arrasto.mover(_moldura, _moldura.position)


## O retângulo do painel em que "dono" está: o que a camada diz, ou o
## PanelContainer mais de fora acima dele (também usado pela FichaAoLado).
static func painel_de(dono_: Node, camada: Node) -> Rect2:
	if camada and camada.has_method("retangulo"):
		return camada.retangulo()
	var painel: Control = dono_ as Control
	var no := dono_
	while no and no != camada:
		if no is PanelContainer:
			painel = no
		no = no.get_parent()
	return painel.get_global_rect() if painel else Rect2()


# À esquerda do painel (à direita, se só lá couber; sem caber dos dois
# lados, no lado com mais espaço), na altura de "perto".
func _ao_lado(painel: Rect2, perto: Control) -> void:
	_moldura.reset_size()
	var x := painel.position.x - _moldura.size.x - ESPACO
	var direita := painel.end.x + ESPACO
	var tela := _moldura.get_viewport_rect().size.x
	if x < 0.0 and (direita + _moldura.size.x <= tela or tela - painel.end.x > painel.position.x):
		x = direita
	var y := perto.get_global_rect().position.y - 24.0 if perto else painel.position.y
	Arrasto.mover(_moldura, Vector2(x, y))
