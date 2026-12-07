# janela_flutuante.gd — uma pergunta que trava a tela: fundo escurecido,
# faixa com o título e o botão de fechar, e o conteúdo embaixo, no meio da
# tela e na frente de tudo. Clicar fora ou apertar Esc fecha. Usada pela
# confirmação (as outras janelas são JanelaSolta, que não travam nada).
class_name JanelaFlutuante
extends CanvasLayer

var coluna := VBoxContainer.new()   # onde vai o conteúdo


## Abre a janela na frente de tudo ("no" é qualquer nó da cena).
static func abrir(no: Node, titulo: String, largura: int) -> JanelaFlutuante:
	var j := JanelaFlutuante.new()
	j.layer = JanelaSolta.proxima_camada()
	no.get_tree().current_scene.add_child(j)
	j._montar(titulo, largura)
	return j


func _montar(titulo: String, largura: int) -> void:
	var tela := Control.new()
	tela.theme = Estilo.tema()
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tela.mouse_filter = Control.MOUSE_FILTER_STOP   # nada atrás recebe clique
	add_child(tela)
	var vidro := ColorRect.new()
	vidro.color = Color(0, 0, 0, 0.6)
	vidro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vidro.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			queue_free())
	tela.add_child(vidro)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.add_child(centro)
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", Kit.moldura_aberta())
	painel.custom_minimum_size.x = largura
	centro.add_child(painel)
	var tudo := VBoxContainer.new()
	tudo.add_theme_constant_override("separation", 0)
	painel.add_child(tudo)
	coluna.add_theme_constant_override("separation", 10)
	var corpo := Kit.corpo()
	corpo.add_child(coluna)
	var faixa := PanelContainer.new()
	faixa.add_theme_stylebox_override("panel", Kit.faixa(Color("#8a2a1e")))
	var linha := HBoxContainer.new()
	var nome := Estilo.titulo(titulo)
	nome.add_theme_color_override("font_color", Color("#f6e2b0"))
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(nome)
	linha.add_child(Kit.botao_fechar(queue_free))
	faixa.add_child(linha)
	tudo.add_child(faixa)
	tudo.add_child(corpo)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
