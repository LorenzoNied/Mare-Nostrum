# adiado.gd — junta vários pedidos de "refazer" num só, no fim do quadro.
# Num dia passam vários sinais (cidades mudaram, rotas mudaram...); sem
# isto, um painel aberto se remontava inteiro a cada um deles.
class_name Adiado
extends RefCounted

var _acao: Callable
var _pedido := false


func _init(acao: Callable) -> void:
	_acao = acao


## Pede a ação; ela roda uma vez só, no fim do quadro.
func pedir() -> void:
	if _pedido:
		return
	_pedido = true
	_rodar.call_deferred()


func _rodar() -> void:
	_pedido = false
	if _acao.is_valid():
		_acao.call()
