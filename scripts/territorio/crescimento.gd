# crescimento.gd — um pedaço de terra sendo conquistado por um clique. Cresce
# da fronteira rumo ao ponto clicado, célula a célula, pagando cada uma.
# Rios e montanhas são barreiras (atravessar rios virá em outra etapa).
class_name Crescimento
extends RefCounted

enum Fim { CRESCENDO, COMPLETO, SEM_DINHEIRO }

var reino: Reino
var estado := Fim.CRESCENDO
var conquistadas := 0

var _janela: Janela
var _alvo: Vector2i
var _meta := int(Config.numero("expansao", "clique_celulas"))
var _puxao := Config.numero("expansao", "direcao_peso")
var _velocidade := Config.numero("expansao", "celulas_por_segundo")
var _irregular := Config.numero("territorio", "irregularidade")
var _acumulado := 0.0
var _fila := FilaPrioridade.new()
var _custo := PackedFloat64Array()
var _visto := PackedByteArray()


func _init(do_reino: Reino, alvo: Vector2i) -> void:
	reino = do_reino
	_alvo = alvo
	_janela = Janela.new(alvo, int(Config.numero("expansao", "clique_distancia")) + ceili(sqrt(_meta)) + 4)
	_custo.resize(_janela.total())
	_custo.fill(INF)
	_visto.resize(_janela.total())
	for i in _janela.total():
		if _janela.dono(i) == reino.id:
			_abrir_vizinhas(i, 0.0)


## Existe terra livre encostada na fronteira?
func pode_crescer() -> bool:
	return not _fila.vazia()


func avancar(delta: float) -> void:
	_acumulado += _velocidade * delta
	while _acumulado >= 1.0 and estado == Fim.CRESCENDO:
		if _fila.vazia() or conquistadas >= _meta:
			estado = Fim.COMPLETO
		elif _conquistar_proxima():
			_acumulado -= 1.0


# Trata a próxima célula da fila. Devolve true se ela foi conquistada.
func _conquistar_proxima() -> bool:
	var i := _fila.tirar()
	# Outro crescimento pode ter chegado antes.
	if _visto[i] != 0 or Territorio.donos.em(_janela.celula(i)) != 0:
		return false
	_visto[i] = 1
	var preco := Territorio.preco_celula(_janela.bioma(i), reino)
	if reino.dinheiro < preco:
		estado = Fim.SEM_DINHEIRO
		return false
	reino.dinheiro -= preco
	Territorio.tomar(reino, _janela.celula(i))
	conquistadas += 1
	_abrir_vizinhas(i, _custo[i])
	return true


func _abrir_vizinhas(i: int, custo: float) -> void:
	for passo in Janela.LADOS:
		var n := _janela.vizinha(i, passo)
		if n < 0 or not _janela.livre(n):
			continue
		var c := _janela.celula(n)
		var novo := custo + Territorio.custos[_janela.bioma(n)] * (1.0 + _irregular * Territorio.ruido.get_noise_2dv(c))
		if novo < _custo[n]:
			_custo[n] = novo
			_fila.por(novo + _puxao * Vector2(c).distance_to(_alvo), n)
