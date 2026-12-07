# territorio.gd — porta de entrada das regras de território: reinos, donos,
# fundação da capital, expansão e as terras de cada cidade. Não desenha nada;
# avisa por sinais. Só terra firme tem dono: mar, lagos e rios nunca.
# Fica sempre carregado (autoload).
extends Node

## Um reino foi criado ou mudou de ouro/tamanho.
signal reinos_mudaram
## Um clique terminou de conquistar.
signal crescimento_terminou(cr: Crescimento)
## Terminou a conta do alcance de uma cidade do reino.
signal alcances_mudaram(reino: Reino)

var reinos: Array[Reino] = []
var crescimentos: Array[Crescimento] = []
var donos: Donos
## Até onde cada cidade alcança e de qual cidade é cada célula.
var zonas := Zonas.new()
## Quantas células de cada bioma cada cidade tem.
var terras := Terras.new()
## Dificuldade de crescer sobre cada bioma (-1 = não dá para ocupar).
var custos := PackedFloat32Array()
## Variação suave (-1 a 1) que deixa as fronteiras irregulares, com jeito natural.
var ruido := FastNoiseLite.new()

var _preco := PackedFloat32Array()    # preço de 1 célula de cada bioma
var _novas: Array[CidadeNova] = []    # cidades com alcance ainda em conta


# Uma cidade cujo alcance está sendo calculado; depois, as terras mais
# perto dela passam para ela, algumas por quadro.
class CidadeNova:
	var reino: Reino
	var numero := 0
	var alcance: Alcance
	var linha := -1            # próxima linha da área a repartir (-1 = não começou)


func _ready() -> void:
	ruido.frequency = Config.numero("territorio", "ruido_frequencia")
	donos = Donos.new()
	for chave: String in Biomas.CHAVE_TERRENO:
		custos.append(-1.0 if chave == "" else Config.numero("territorio", "custo_" + chave))
		_preco.append(0.0 if chave == "" else Config.numero("economia", "preco_" + chave))


func _process(delta: float) -> void:
	if not _novas.is_empty():
		_repartir()
	if not crescimentos.is_empty():
		for cr in crescimentos:
			cr.avancar(delta * Tempo.velocidade)
		for cr: Crescimento in crescimentos.filter(func(x: Crescimento) -> bool: return x.estado != Crescimento.Fim.CRESCENDO):
			crescimentos.erase(cr)
			crescimento_terminou.emit(cr)
		reinos_mudaram.emit()
	donos.atualizar_imagens()


func _exit_tree() -> void:
	zonas.esperar_todas()   # não fecha o jogo com conta rodando


# ---------------- Reinos -------------------------------------------------

func criar_reino(nome: String, nome_capital: String, cor: Color) -> Reino:
	var r := Reino.new()
	r.id = reinos.size() + 1
	r.nome = nome
	r.nome_capital = nome_capital
	r.cor = cor
	r.ouro = Config.numero("economia", "ouro_inicial")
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
	zonas.esperar_todas()
	zonas = Zonas.new()
	terras = Terras.new()
	_novas.clear()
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
	adicionar_cidade(reino, 1, c)
	for i in area.celulas:
		tomar(reino, area.janela.celula(i), 1)
	reinos_mudaram.emit()


## Clique em terra livre perto da fronteira. Devolve "" ou o motivo da recusa.
func expandir(reino: Reino, c: Vector2i) -> String:
	var motivo := motivo_bloqueio(c)
	if motivo != "":
		return motivo
	if not zonas.alcanca(reino.id, c):
		return "Longe demais de uma cidade."
	if not _perto_da_fronteira(reino, c):
		return "Clique mais perto da sua fronteira."
	var cr := Crescimento.new(reino, c)
	if not cr.pode_crescer():
		return "Não há terra livre para crescer aqui."
	crescimentos.append(cr)
	return ""


## O reino passa a ser dono da célula; ela fica com a cidade mais perto
## (ou com a cidade dada).
func tomar(reino: Reino, c: Vector2i, cidade := 0) -> void:
	var dela := cidade if cidade > 0 else maxi(1, zonas.cidade_de(reino.id, c))
	donos.definir(c, reino.id, dela)
	RiosFinos.marcar(donos, c, reino.id, dela)
	var a := DadosMapa.amostra(c)
	terras.somar_celula(reino.id, dela, a, Riqueza.da_celula(c, a), 1)
	reino.celulas += 1


## Uma cidade nova: calcula até onde ela alcança e, depois, passa para ela
## as terras do reino que ficam mais perto dela.
func adicionar_cidade(reino: Reino, numero: int, c: Vector2i) -> void:
	var nova := CidadeNova.new()
	nova.reino = reino
	nova.numero = numero
	nova.alcance = zonas.adicionar(reino.id, numero, c)
	_novas.append(nova)


# Avança as cidades novas, uma de cada vez e na ordem em que foram fundadas:
# espera a conta do alcance, dá o peso da cidade e reparte as terras.
func _repartir() -> void:
	var nova: CidadeNova = _novas[0]
	if not nova.alcance.pronto():
		return
	if nova.linha < 0:
		nova.linha = 0
		zonas.definir_peso(nova.reino.id, nova.numero)
		alcances_mudaram.emit(nova.reino)
	var orcamento := int(Config.numero("alcance", "celulas_por_quadro"))
	var peso := int(Config.numero("alcance", "peso_da_celula_repartida"))
	var area := nova.alcance.area()
	while nova.linha < area.size.y and orcamento > 0:
		var y := area.position.y + nova.linha
		for x in range(area.position.x, area.end.x):
			var c := Vector2i(x, y)
			if nova.alcance.distancia(c) < INF and donos.em(c) == nova.reino.id \
					and donos.cidade_em(c) != nova.numero and zonas.cidade_de(nova.reino.id, c) == nova.numero:
				var a := DadosMapa.amostra(c)
				var riqueza := Riqueza.da_celula(c, a)
				terras.somar_celula(nova.reino.id, donos.cidade_em(c), a, riqueza, -1)
				terras.somar_celula(nova.reino.id, nova.numero, a, riqueza, 1)
				donos.definir(c, nova.reino.id, nova.numero)
				orcamento -= peso
		nova.linha += 1
		orcamento -= area.size.x
	if nova.linha >= area.size.y:
		_novas.erase(nova)
		reinos_mudaram.emit()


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
				if n >= 0 and not janela.habitavel(n):
					n = janela.travessia(i, lado)   # rio de 1 célula: olha a outra margem
				if n < 0 or visto.has(n):
					continue
				if janela.dono(n) == reino.id:
					return true
				visto[n] = true
				if janela.livre(n):
					proxima.append(n)
		borda = proxima
	return false
