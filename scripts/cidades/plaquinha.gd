# plaquinha.gd — um povoado planejado ("Fundação pendente"): o nome, o
# lugar e o estoque do que as carroças já trouxeram (vai para o povoado ao
# fundar). Nada é gasto até o jogador escolher a cidade de origem.
class_name Plaquinha
extends RefCounted

var reino: Reino
var nome := ""
var celula := Vector2i.ZERO
var estoque := Inventario.new()   # carga entregue antes de fundar
