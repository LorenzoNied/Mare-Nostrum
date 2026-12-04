# territorio.gd — porta de entrada das regras de território: reinos, donos,
# fundação da capital e expansão. Não desenha nada; avisa por sinais.
# Só terra firme tem dono: mar, lagos e rios nunca.
# Fica sempre carregado (autoload).
extends Node

## Um reino foi criado ou mudou de dinheiro/tamanho.
signal reinos_mudaram
## Um clique terminou de conquistar.
signal crescimento_terminou(cr: Crescimento)

var reinos: Array[Reino] = []
var crescimentos: Array[Crescimento] = []
var donos: Donos
## Dificuldade de crescer sobre cada bioma (-1 = não dá para ocupar).
var custos := PackedFloat32Array()
## Variação suave (-1 a 1) que deixa as fronteiras irregulares, com jeito natural.
var ruido := FastNoiseLite.new()

var _preco := PackedFloat32Array()    # preço de 1 célula de cada bioma


func _ready() -> void:
	ruido.frequency = Config.numero("territorio", "ruido_frequencia")
	donos = Donos.new()
	for chave: String in Biomas.CHAVE_TERRENO:
		custos.append(-1.0 if chave == "" else Config.numero("territorio", "custo_" + chave))
		_preco.append(0.0 if chave == "" else Config.numero("economia", "preco_" + chave))


func _process(delta: float) -> void:
	if not crescimentos.is_empty():
		for cr in crescimentos:
			cr.avancar(delta)
		for cr: Crescimento in crescimentos.filter(func(x: Crescimento) -> bool: return x.estado != Crescimento.Fim.CRESCENDO):
			crescimentos.erase(cr)
			crescimento_terminou.emit(cr)
		reinos_mudaram.emit()
	donos.atualizar_imagens()


# ---------------- Reinos -------------------------------------------------

func criar_reino(nome: String, nome_capital: String, cor: Color) -> Reino:
	var r := Reino.new()
	r.id = reinos.size() + 1
	r.nome = nome
	r.nome_capital = nome_capital
	r.cor = cor
	r.dinheiro = Config.numero("economia", "dinheiro_inicial")
	reinos.append(r)
	reinos_mudaram.emit()
	return r


## O reino dono de uma célula, ou null.
func reino_em(c: Vector2i) -> Reino:
	var id := donos.em(c)
	return reinos[id - 1] if id > 0 else null


## Apaga todos os reinos e territórios (ao reiniciar a partida).
func reiniciar() -> void:
	crescimentos.clear()
	reinos.clear()
	donos = Donos.new()


# ---------------- Regras de terreno --------------------------------------

## Preço de uma célula para o reino (sobe conforme ele cresce).
func preco_celula(bioma: int, reino: Reino) -> float:
	return _preco[bioma] * (1.0 + reino.celulas * Config.numero("economia", "preco_crescimento_por_celula"))


## Por que esta célula não pode ser ocupada? ("" = pode)
func motivo_bloqueio(c: Vector2i, exato := true) -> String:
	if not DadosMapa.dentro(c):
		return "Fora do mapa"
	var a := DadosMapa.amostra(c, exato)
	if a[2] & DadosMapa.F_LAGO:
		return "Lago"
	if not (a[2] & DadosMapa.F_TERRA):
		return "Mar aberto"
	if a[2] & DadosMapa.F_RIO:
		return "Rio"
	if custos[a[0]] < 0.0:
		return "%s: inabitável" % Biomas.nome(a[0])
	var r := reino_em(c)
	return "Terra de %s" % r.nome if r else ""


# ---------------- Fundar e expandir --------------------------------------

func fundar(reino: Reino, c: Vector2i) -> void:
	var area := Fundacao.new(c)
	reino.capital = c
	for i in area.celulas:
		tomar(reino, area.janela.celula(i))
	reinos_mudaram.emit()


## Clique em terra livre perto da fronteira. Devolve "" ou o motivo da recusa.
func expandir(reino: Reino, c: Vector2i) -> String:
	var motivo := motivo_bloqueio(c)
	if motivo != "":
		return motivo
	if not _perto_da_fronteira(reino, c):
		return "Clique mais perto da sua fronteira."
	var cr := Crescimento.new(reino, c)
	if not cr.pode_crescer():
		return "Não há terra livre para crescer aqui."
	crescimentos.append(cr)
	return ""


## O reino passa a ser dono da célula.
func tomar(reino: Reino, c: Vector2i) -> void:
	donos.definir(c, reino.id)
	reino.celulas += 1


# Procura a fronteira a partir do clique, andando só por terra livre.
func _perto_da_fronteira(reino: Reino, c: Vector2i) -> bool:
	var alcance := int(Config.numero("expansao", "clique_distancia"))
	var janela := Janela.new(c, alcance)
	var visto := { janela.meio: true }
	var borda: Array[int] = [janela.meio]
	for passo in alcance:
		var proxima: Array[int] = []
		for i in borda:
			for lado in Janela.LADOS:
				var n := janela.vizinha(i, lado)
				if n < 0 or visto.has(n):
					continue
				if janela.dono(n) == reino.id:
					return true
				visto[n] = true
				if janela.livre(n):
					proxima.append(n)
		borda = proxima
	return false
