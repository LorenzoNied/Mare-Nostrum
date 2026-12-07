# crescimento.gd — um pedaço de terra sendo conquistado por um clique. Cresce
# da fronteira rumo ao ponto clicado, célula a célula, pagando cada uma.
# Cresce "gordinho", em leque: prefere as células mais cercadas pelo reino e
# mais perto da cidade, então a base alarga conforme o reino avança; a ponta
# só avança depois que os lados engordam. Nunca fecha um anel deixando terra
# livre presa dentro: enche antes. Montanhas e rios largos
# são barreiras; rio fino (1 célula) se atravessa. O reino só cresce até onde
# alguma cidade dele alcança.
class_name Crescimento
extends RefCounted

enum Fim { CRESCENDO, COMPLETO, SEM_OURO }

## Segurança: no máximo tantas células olhadas por quadro (não é ajuste de jogo).
const TENTATIVAS_POR_QUADRO := 4000

## As 8 células em volta, em círculo.
const ANEL: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]

var reino: Reino
var estado := Fim.CRESCENDO
var conquistadas := 0

var _janela: Janela
var _alvo: Vector2i
var _base := Vector2.ZERO               # cidade do reino mais perto do clique
var _base_peso := Config.numero("expansao", "base_peso")
var _meta := int(Config.numero("expansao", "clique_celulas"))
var _puxao := Config.numero("expansao", "direcao_peso")
var _compacto := Config.numero("expansao", "compacidade")
var _velocidade := Config.numero("expansao", "celulas_por_segundo")
var _irregular := Config.numero("territorio", "irregularidade")
var _acumulado := 0.0
var _fila := FilaPrioridade.new()
var _custo := PackedFloat64Array()
var _visto := PackedByteArray()
var _meu := PackedByteArray()      # 1 = célula do reino
var _esperando := PackedByteArray()   # 1 = ainda pouco cercada (anti-tripa)
var _presa := PackedByteArray()       # 1 = já presa num bolsão: só falta encher
var _minima := Config.numero("expansao", "gordura_minima")
var _disco: Array[Vector2i] = []      # células em volta, até gordura_raio
var _bolsao_maximo := int(Config.numero("expansao", "bolsao_maximo"))


func _init(do_reino: Reino, alvo: Vector2i) -> void:
	reino = do_reino
	_alvo = alvo
	_base = _cidade_mais_perto(alvo)
	var raio := int(Config.numero("expansao", "gordura_raio"))
	for y in range(-raio, raio + 1):
		for x in range(-raio, raio + 1):
			if Vector2i(x, y) != Vector2i.ZERO and x * x + y * y <= raio * raio:
				_disco.append(Vector2i(x, y))
	# Grande o bastante para enxergar um bolsão inteiro.
	_janela = Janela.new(alvo, int(Config.numero("expansao", "clique_distancia")) + ceili(sqrt(_bolsao_maximo)))
	_custo.resize(_janela.total())
	_custo.fill(INF)
	_visto.resize(_janela.total())
	_meu.resize(_janela.total())
	_esperando.resize(_janela.total())
	_presa.resize(_janela.total())
	for i in _janela.total():
		_meu[i] = 1 if _janela.dono(i) == reino.id else 0
	for i in _janela.total():
		if _meu[i]:
			_abrir_vizinhas(i, 0.0)


## Existe terra livre encostada na fronteira?
func pode_crescer() -> bool:
	return not _fila.vazia()


func avancar(delta: float) -> void:
	_acumulado += _velocidade * delta
	var tentativas := 0   # trava de segurança: o resto fica para o próximo quadro
	while _acumulado >= 1.0 and estado == Fim.CRESCENDO and tentativas < TENTATIVAS_POR_QUADRO:
		tentativas += 1
		if _fila.vazia() or conquistadas >= _meta:
			estado = Fim.COMPLETO
		elif _conquistar_proxima():
			_acumulado -= 1.0


# Trata a próxima célula da fila. Devolve true se ela foi conquistada.
func _conquistar_proxima() -> bool:
	var i := _fila.tirar()
	# Já tratada, ou outro crescimento chegou antes.
	if _visto[i] != 0 or Territorio.donos.em(_janela.celula(i)) != 0:
		return false
	if not _cercada(i):
		_esperando[i] = 1   # volta para a fila quando as vizinhas encherem
		return false
	if not _presa[i] and _fecha_bolsao(i):
		_esperando[i] = 1   # primeiro enche o bolsão
		return false
	_visto[i] = 1
	var preco := Territorio.preco_celula(_janela.bioma(i), reino)
	if reino.ouro < preco:
		estado = Fim.SEM_OURO
		return false
	reino.ouro -= preco
	Territorio.tomar(reino, _janela.celula(i))
	conquistadas += 1
	_meu[i] = 1
	_abrir_vizinhas(i, _custo[i])
	# As vizinhas ficaram mais cercadas: sobem na fila.
	for passo in Janela.EM_VOLTA:
		var n := _janela.vizinha(i, passo)
		if n >= 0 and _visto[n] == 0 and _custo[n] < INF:
			_fila.por(_prioridade(n), n)
	# As que esperavam aqui perto podem ter ficado cercadas o bastante.
	for passo in _disco:
		var n := _janela.vizinha(i, passo)
		if n >= 0 and _esperando[n]:
			_esperando[n] = 0
			_fila.por(_prioridade(n), n)
	return true


# Anti-tripa: só cresce numa célula se o reino já ocupa uma boa parte da
# terra em volta dela. Assim a ponta de uma linha fina não avança: primeiro
# os lados engordam.
func _cercada(i: int) -> bool:
	var terra := 0
	var minhas := 0
	for passo in _disco:
		var v := _janela.vizinha(i, passo)
		if v >= 0 and _janela.habitavel(v):
			terra += 1
			minhas += _meu[v]
	return terra == 0 or float(minhas) / terra >= _minima


# Abre as vizinhas livres (e a outra margem de um rio fino).
func _abrir_vizinhas(i: int, custo: float) -> void:
	for passo in Janela.LADOS:
		var n := _janela.vizinha(i, passo)
		if n >= 0 and _janela.livre(n):
			_abrir(n, custo, 1.0)
		else:
			n = _janela.travessia(i, passo)
			if n >= 0 and _janela.livre(n):
				_abrir(n, custo, Vector2(_janela.local(n) - _janela.local(i)).length())


func _abrir(n: int, custo: float, passos: float) -> void:
	var c := _janela.celula(n)
	if not Territorio.zonas.alcanca(reino.id, c):
		return
	var novo := custo + passos * Territorio.custos[_janela.bioma(n)] * (1.0 + _irregular * Territorio.ruido.get_noise_2dv(c))
	if novo < _custo[n]:
		_custo[n] = novo
		_fila.por(_prioridade(n), n)


# Menor = sai antes: caminho barato, perto do clique, perto da cidade (a base
# alarga em leque em vez de esticar uma tripa) e bem cercada pelo reino.
func _prioridade(n: int) -> float:
	var cercada := 0
	for passo in Janela.EM_VOLTA:
		var v := _janela.vizinha(n, passo)
		if v >= 0 and _meu[v]:
			cercada += 1
	var c := Vector2(_janela.celula(n))
	return _custo[n] + _puxao * c.distance_to(_alvo) + _base_peso * c.distance_to(_base) - _compacto * cercada


# Anti-bolsão: tomar i fecharia um anel com terra livre presa dentro? Se
# sim, essa terra passa para a frente da fila (a base engorda primeiro) e i
# espera. Só olha com cuidado quando em volta de i há 2 trechos separados
# de células que não são do reino (senão i não fecha nada). A terra que já
# ficou presa é marcada (_presa) e entra direto: num corredor estreito cada
# célula "fecharia" o resto, e sem a marca a fila girava sem fim.
func _fecha_bolsao(i: int) -> bool:
	var trechos := 0
	var antes := _do_reino(i, ANEL[ANEL.size() - 1])
	for passo in ANEL:
		var agora := _do_reino(i, passo)
		if antes and not agora:
			trechos += 1
		antes = agora
	if trechos < 2:
		return false
	var fecha := false
	for passo in Janela.LADOS:
		var n := _janela.vizinha(i, passo)
		if n >= 0 and not _meu[n]:
			var presas := _presas(n, i)
			for v in presas:
				if _custo[v] < INF and _visto[v] == 0 and not _presa[v]:
					_presa[v] = 1   # já está presa: entra sem olhar bolsão de novo
					_fila.por(_prioridade(v) - 1.0e6, v)
			fecha = fecha or not presas.is_empty()
	return fecha


# A vizinha de i em "passo" é do reino (fora da janela conta como não)?
func _do_reino(i: int, passo: Vector2i) -> bool:
	var v := _janela.vizinha(i, passo)
	return v >= 0 and _meu[v] == 1


# Espalha a partir de n sem passar por i nem pelo reino. Se não escapar
# (borda da janela ou bolsão grande demais), devolve a terra livre presa.
func _presas(n: int, i: int) -> PackedInt32Array:
	var visto := { n: true, i: true }
	var fila: Array[int] = [n]
	var livres := PackedInt32Array()
	while not fila.is_empty():
		var v: int = fila.pop_back()
		if _janela.livre(v):
			livres.append(v)
		for passo in Janela.LADOS:
			var w := _janela.vizinha(v, passo)
			if w < 0 or visto.size() > _bolsao_maximo:
				return PackedInt32Array()   # escapou: não é bolsão
			if not visto.has(w) and not _meu[w]:
				visto[w] = true
				fila.append(w)
	return livres


# A cidade do reino mais perto do clique (a "base" de onde o reino avança).
func _cidade_mais_perto(alvo: Vector2i) -> Vector2:
	var melhor := Vector2(alvo)
	var menor := INF
	for a: Alcance in Territorio.zonas.do_reino(reino.id).values():
		var d := Vector2(a.centro).distance_to(alvo)
		if d < menor:
			menor = d
			melhor = Vector2(a.centro)
	return melhor
