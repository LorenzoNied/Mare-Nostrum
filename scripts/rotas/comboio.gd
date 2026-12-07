# comboio.gd — de 1 a 5 carroças numa Rota: saem da cidade fornecedora com
# a carga e as provisões, levam tudo ao destino (cidade ou plaquinha) e
# voltam juntas. Repetem quantas entregas foram pedidas (0 = sem fim).
# Comem pelo caminho, pegam comida nas cidades por onde passam e deixam
# marca nas estradas. Sem comida andam devagar e, depois de alguns dias,
# morrem com a carga. A cada saída pegam o caminho atual da rota.
# Encerrado, dá meia-volta na hora e leva a carga de volta para casa.
class_name Comboio
extends RefCounted

enum Estado { ESPERANDO, VIAJANDO, TERMINADO, MORTO }

var rota: Rota
var reino: Reino:
	get: return rota.reino
var origem: Cidade:
	get: return rota.origem
var destino: Object:          # Cidade ou Plaquinha
	get: return rota.destino
var carrocas := 1
var pedido := {}               # carga de cada entrega (item -> quantidade)
var entregas := 1              # 0 = repete sem fim
var feitas := 0
var ida: Array[Vector2i] = []     # o caminho desta viagem (da rota, na saída)
var volta: Array[Vector2i] = []
var estado := Estado.ESPERANDO
var encerrado := false         # o jogador mandou parar: volta e termina
var aviso := ""                # por que está esperando, onde morreu...

var a_bordo := {}              # carga que está levando
var comida := 0.0              # provisões (pontos)
var voltando := false
var indice := 0                # ponto da perna em que está
var fracao := 0.0              # quanto já andou até o próximo ponto
var sem_comida := 0.0          # dias andando com fome
var _paradas := {}             # da perna atual: índice -> Cidade


func perna() -> Array[Vector2i]:
	return volta if voltando else ida


func nome_do_destino() -> String:
	return destino.nome


func celula_do_destino() -> Vector2i:
	return destino.celula


## Posição no mapa, em pontos da malha (com a fração do trecho).
func posicao() -> Vector2:
	var p := perna()
	if indice >= p.size() - 1:
		return Vector2(p[-1])
	return Vector2(p[indice]).lerp(Vector2(p[indice + 1]), fracao)


## Tenta sair da origem: carrega o que houver do pedido e pega comida.
func partir(estradas: Estradas) -> bool:
	ida = rota.ida
	volta = rota.volta
	var total := 0.0
	for item: String in pedido:
		var q := minf(float(pedido[item]), floorf(origem.estoque.quantidade(item)))
		if q > 0.0:
			origem.estoque.tirar(item, q)
			a_bordo[item] = q
			total += q
	if total <= 0.0:
		estado = Estado.ESPERANDO
		aviso = "Esperando carga em %s." % origem.nome
		return false
	voltando = false
	_comecar_perna(estradas)
	return true


## Anda "dias" de jogo. Devolve true se algo importante aconteceu.
func avancar(dias: float, estradas: Estradas) -> bool:
	var mudou := false
	var ritmo_fome := Config.numero("rotas", "ritmo_sem_comida")
	while dias > Viagem.FOLGA and estado == Estado.VIAJANDO:
		var p := perna()
		if indice >= p.size() - 1:
			_chegar(estradas)
			mudou = true
			continue
		var t := Viagem.trecho(p[indice], p[indice + 1], estradas)
		var ritmo := 1.0 if comida > 0.0 else ritmo_fome
		var usar := minf(dias, t.x * (1.0 - fracao) / ritmo)
		if comida > 0.0 and t.y > 0.0:   # para quando a comida acaba no meio do trecho
			usar = minf(usar, comida / (t.y * carrocas / t.x))
		fracao += usar * ritmo / t.x
		if comida > 0.0:
			comida -= usar * t.y * carrocas / t.x
			if comida < Viagem.FOLGA:
				comida = 0.0
		else:
			sem_comida += usar
			if sem_comida > Config.numero("rotas", "dias_sem_comida"):
				estado = Estado.MORTO
				aviso = "O comboio ficou sem comida e morreu no caminho, com a carga."
				return true
		dias -= usar
		if fracao >= 1.0 - Viagem.FOLGA:
			estradas.passar(p[indice], p[indice + 1], carrocas)
			fracao = 0.0
			indice += 1
			_parar(estradas)
	return mudou


## Para o comboio: se está indo, dá meia-volta do ponto onde está; a carga
## volta para a origem e ele termina ao chegar.
func encerrar(estradas: Estradas) -> void:
	encerrado = true
	entregas = feitas + 1
	if estado != Estado.VIAJANDO or voltando:
		return
	var ultimo := ida.size() - 1
	var novo := ultimo - indice - (1 if fracao > 0.0 else 0)
	var resto := 1.0 - fracao if fracao > 0.0 else 0.0
	voltando = true
	_paradas = Viagem.paradas(volta, reino)
	indice = maxi(0, novo)
	fracao = resto


func _comecar_perna(estradas: Estradas) -> void:
	estado = Estado.VIAJANDO
	aviso = ""
	indice = 0
	fracao = 0.0
	_paradas = Viagem.paradas(perna(), reino)
	_parar(estradas)


# Parada numa cidade do caminho: pega a comida que falta.
func _parar(estradas: Estradas) -> void:
	if not _paradas.has(indice):
		return
	var cidade: Cidade = _paradas[indice]
	var depois := 0.0 if voltando else Viagem.comida_ate_o_fim(volta, 0, carrocas, estradas)
	var n := Viagem.pegar(perna(), indice, carrocas, comida, cidade, estradas, depois)
	if n > 0.0:
		cidade.estoque.tirar_comida(n)
		comida += n
		sem_comida = 0.0


func _chegar(estradas: Estradas) -> void:
	if not voltando:
		_entregar()
		voltando = true
		_comecar_perna(estradas)
		return
	for item: String in a_bordo:   # o que não coube volta para a origem
		Armazem.guardar(origem, item, a_bordo[item])
	a_bordo = {}
	feitas += 1
	if entregas > 0 and feitas >= entregas:
		estado = Estado.TERMINADO
		aviso = "Comboio encerrado." if encerrado else "Rota terminada: %d entrega(s)." % feitas
		return
	partir(estradas)


# Deixa a carga no destino (na cidade, até caber no armazém).
func _entregar() -> void:
	if destino is Plaquinha and not Cidades.plaquinhas.has(destino):
		return   # a plaquinha sumiu: a carga volta
	for item: String in a_bordo.keys():
		var q: float = a_bordo[item]
		if destino is Cidade:
			var cabe := minf(q, Armazem.livre(destino, item))
			Armazem.guardar(destino, item, cabe)
			q -= cabe
		else:
			destino.estoque.guardar(item, q)
			q = 0.0
		if q > Viagem.FOLGA:
			a_bordo[item] = q
		else:
			a_bordo.erase(item)
