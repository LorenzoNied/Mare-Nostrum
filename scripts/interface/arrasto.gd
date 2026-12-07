# arrasto.gd — arrastar uma janela pela alça (a faixa do título): segura o
# botão esquerdo e move. A janela nunca sai da tela.
class_name Arrasto


## Liga a alça ao alvo: arrastar a alça move o alvo.
static func ligar(alca: Control, alvo: Control) -> void:
	alca.mouse_filter = Control.MOUSE_FILTER_STOP
	alca.mouse_default_cursor_shape = Control.CURSOR_MOVE
	alca.gui_input.connect(func(evento: InputEvent) -> void:
		var m := evento as InputEventMouseMotion
		if m and (m.button_mask & MOUSE_BUTTON_MASK_LEFT):
			mover(alvo, alvo.position + m.relative)
			alca.accept_event())


## Põe o alvo em "para", sem deixar sair da tela.
static func mover(alvo: Control, para: Vector2) -> void:
	var tela := alvo.get_viewport_rect().size
	alvo.position = para.clamp(Vector2.ZERO, (tela - alvo.size).max(Vector2.ZERO))
