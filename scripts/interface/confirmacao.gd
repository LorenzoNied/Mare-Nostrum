# confirmacao.gd — "tem certeza?": uma JanelaFlutuante com um conteúdo qualquer,
# Cancelar e o botão da ação. Usada para destruir construções.
class_name Confirmacao

const LARGURA := 380


## Abre a pergunta na frente de tudo ("no" é qualquer nó da cena). "acao"
## só roda se o jogador confirmar.
static func perguntar(no: Node, titulo: String, conteudo: Control, texto_acao: String, acao: Callable) -> void:
	var janela := JanelaFlutuante.abrir(no, titulo, LARGURA)
	janela.coluna.add_child(conteudo)
	var botoes := HBoxContainer.new()
	botoes.alignment = BoxContainer.ALIGNMENT_END
	botoes.add_child(Kit.vestir_botao(Estilo.botao("Cancelar", janela.queue_free)))
	var sim := Kit.vestir_botao(Estilo.botao(texto_acao, func() -> void:
		janela.queue_free()
		acao.call()))
	sim.add_theme_color_override("font_color", Estilo.ALERTA)
	botoes.add_child(sim)
	janela.coluna.add_child(botoes)
