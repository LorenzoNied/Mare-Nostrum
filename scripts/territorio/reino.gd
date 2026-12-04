# reino.gd — a "ficha" de um reino: nome, capital, cor, dinheiro e tamanho.
# Hoje só existe o reino do jogador; na Etapa 7 os bots usarão a mesma ficha.
class_name Reino
extends RefCounted

var id := 0                      # número do dono no mapa (1, 2, 3...)
var nome := ""
var nome_capital := ""
var cor := Color.WHITE
var dinheiro := 0.0
var capital := Vector2i(-1, -1)  # célula da capital
var celulas := 0                 # tamanho do território


func area_km2() -> float:
	return celulas * DadosMapa.km_por_celula * DadosMapa.km_por_celula
