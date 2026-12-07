# rota.gd — uma rota de carroças entre a cidade que manda e o destino
# (cidade ou plaquinha): o caminho (com as cidades por onde passar e as que
# evitar) e os comboios que andam nela. Cada comboio é independente: tem
# suas carroças, sua carga e suas entregas. Um caminho novo vale para cada
# comboio a partir da próxima saída.
class_name Rota
extends RefCounted

var reino: Reino
var origem: Cidade
var destino: Object             # Cidade ou Plaquinha
var ida: Array[Vector2i] = []
var volta: Array[Vector2i] = []
var passar: Array[Cidade] = []
var evitar: Array[Cidade] = []
var comboios: Array[Comboio] = []


func nome() -> String:
	return "%s → %s" % [origem.nome, destino.nome]


func definir_caminho(caminho: Array[Vector2i]) -> void:
	ida = caminho
	volta = caminho.duplicate()
	volta.reverse()


## Acha o caminho de novo com as cidades de passar e evitar. False = não há.
func refazer_caminho(estradas: Estradas) -> bool:
	var caminho := Caminhos.achar(origem.celula, destino.celula, celulas(passar), celulas(evitar), estradas)
	if caminho.is_empty():
		return false
	definir_caminho(caminho)
	return true


## Km do caminho.
func km() -> float:
	return km_de(ida)


static func km_de(caminho: Array[Vector2i]) -> float:
	var total := 0.0
	for k in caminho.size() - 1:
		total += Malha.km_do_passo() * (1.41421 if caminho[k].x != caminho[k + 1].x and caminho[k].y != caminho[k + 1].y else 1.0)
	return total


static func celulas(lista: Array[Cidade]) -> Array[Vector2i]:
	var saida: Array[Vector2i] = []
	for c in lista:
		saida.append(c.celula)
	return saida
