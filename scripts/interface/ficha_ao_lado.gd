# ficha_ao_lado.gd — a ficha que aparece ao passar o mouse num ícone de
# edifício: logo abaixo e à direita do mouse (do outro lado, se não couber
# na tela), do tamanho exato do conteúdo. Só uma por vez; some quando o
# mouse sai do ícone.
class_name FichaAoLado
extends CanvasLayer

const DISTANCIA := Vector2(18, 18)   # do mouse até o canto da ficha

static var _atual: FichaAoLado


## Mostra "conteudo" perto do mouse, que está sobre o "botao".
static func mostrar(botao: Control, conteudo: Control) -> void:
	esconder()
	var f := FichaAoLado.new()
	f.layer = JanelaSolta.proxima_camada()
	botao.get_tree().current_scene.add_child(f)
	f._montar(botao, conteudo)
	_atual = f


static func esconder() -> void:
	if is_instance_valid(_atual):
		_atual.queue_free()
	_atual = null


func _montar(botao: Control, conteudo: Control) -> void:
	var painel := PanelContainer.new()
	painel.theme = Estilo.tema()
	painel.add_theme_stylebox_override("panel", Kit.caixa("moldura_painel"))
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.modulate.a = 0.0   # aparece só depois de medido e posto no lugar
	painel.add_child(conteudo)
	add_child(painel)
	_posicionar(painel, botao)


# Espera um quadro (os textos que quebram linha se medem) e encolhe ao conteúdo.
func _posicionar(painel: PanelContainer, botao: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(botao) or not botao.is_inside_tree():
		queue_free()
		return
	painel.reset_size()
	var mouse := painel.get_global_mouse_position()
	var tela := painel.get_viewport_rect().size
	var lugar := mouse + DISTANCIA
	if lugar.x + painel.size.x > tela.x:
		lugar.x = mouse.x - DISTANCIA.x - painel.size.x
	if lugar.y + painel.size.y > tela.y:
		lugar.y = mouse.y - DISTANCIA.y - painel.size.y
	Arrasto.mover(painel, lugar)
	painel.modulate.a = 1.0
