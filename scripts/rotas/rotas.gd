# rotas.gd — porta de entrada do comércio por carroça: as rotas (cada uma
# com seus comboios) de todos os reinos e as estradas que eles formam. A
# cada tique os comboios andam; a cada dia, os que esperam carga tentam sair
# de novo. Não desenha nada; avisa por sinais. Fica sempre carregado (autoload).
extends Node

## Uma rota ou um comboio mudou (saiu, chegou, esperou, terminou, morreu).
signal mudaram
## Os comboios andaram (para redesenhar o mapa).
signal andaram

var rotas: Array[Rota] = []
var estradas := Estradas.new()


func _ready() -> void:
	Tempo.tique.connect(_andar)
	Tempo.dia_passou.connect(_passar_dia)
	Cidades.cidade_criada.connect(_ao_fundar)


## A rota entre as duas, se existe.
func rota_entre(origem: Cidade, destino: Object) -> Rota:
	for r in rotas:
		if r.origem == origem and r.destino == destino:
			return r
	return null


## Põe um comboio novo na rota entre origem e destino (cria a rota se não
## existe; o caminho dado passa a valer para ela). Ele já tenta sair.
func criar(origem: Cidade, destino: Object, carrocas: int, pedido: Dictionary, entregas: int, caminho: Array[Vector2i],
		passar: Array[Cidade] = [], evitar: Array[Cidade] = []) -> Comboio:
	var r := rota_entre(origem, destino)
	if r == null:
		r = Rota.new()
		r.reino = origem.reino
		r.origem = origem
		r.destino = destino
		rotas.append(r)
	r.passar = passar.duplicate()
	r.evitar = evitar.duplicate()
	r.definir_caminho(caminho)
	var c := Comboio.new()
	c.rota = r
	c.carrocas = carrocas
	c.pedido = pedido.duplicate()
	c.entregas = entregas
	r.comboios.append(c)
	c.partir(estradas)
	mudaram.emit()
	Cidades.mudaram.emit()   # a carga e a comida saíram do estoque
	return c


## Troca as cidades de passar e evitar e refaz o caminho. False = não há caminho.
func mudar_caminho(r: Rota, passar: Array[Cidade], evitar: Array[Cidade]) -> bool:
	var antes := [r.passar, r.evitar]
	r.passar = passar.duplicate()
	r.evitar = evitar.duplicate()
	if not r.refazer_caminho(estradas):
		r.passar = antes[0]
		r.evitar = antes[1]
		return false
	mudaram.emit()
	return true


## Encerra o comboio: se está indo, dá meia-volta com a carga; ao chegar em
## casa sai da rota. Parado esperando carga, sai na hora.
func encerrar(c: Comboio) -> void:
	if c.estado == Comboio.Estado.VIAJANDO:
		c.encerrar(estradas)
		mudaram.emit()
	else:
		dispensar(c)


## Tira o comboio da rota; a rota sem comboios some.
func dispensar(c: Comboio) -> void:
	c.rota.comboios.erase(c)
	if c.rota.comboios.is_empty():
		rotas.erase(c.rota)
	mudaram.emit()


## Todos os comboios de todas as rotas.
func comboios() -> Array[Comboio]:
	var todos: Array[Comboio] = []
	for r in rotas:
		todos.append_array(r.comboios)
	return todos


## Rotas que saem da cidade ou vão para ela (ou para a plaquinha).
func da_cidade(alvo: Object) -> Array[Rota]:
	return rotas.filter(func(r: Rota) -> bool: return r.origem == alvo or r.destino == alvo)


func reiniciar() -> void:
	rotas.clear()
	estradas.limpar()


func _andar(segundos: float) -> void:
	if rotas.is_empty():
		return
	var dias := segundos / Config.numero("tempo", "segundos_por_dia")
	var mudou := false
	for c in comboios():
		if c.avancar(dias, estradas):
			mudou = true
		if c.estado in [Comboio.Estado.TERMINADO, Comboio.Estado.MORTO]:
			dispensar(c)   # terminou ou morreu: sai da rota (e a rota vazia some)
	andaram.emit()
	if mudou:
		mudaram.emit()
		Cidades.mudaram.emit()


func _passar_dia(_dia: int) -> void:
	var saiu := false
	for c in comboios():
		if c.estado == Comboio.Estado.ESPERANDO and c.partir(estradas):
			saiu = true
	if saiu:
		mudaram.emit()


# A plaquinha virou cidade: as rotas para ela passam a ir para a cidade.
func _ao_fundar(cidade: Cidade) -> void:
	for r in rotas:
		if r.destino is Plaquinha and r.destino.celula == cidade.celula:
			r.destino = cidade
