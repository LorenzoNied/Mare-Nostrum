# alcance.gd — até onde uma cidade alcança: a distância pelo terreno de cada
# célula até ela. Mar, lagos, rios largos e montanhas fecham o caminho
# (rio fino, de 1 célula, se atravessa); floresta, colinas e deserto cansam mais.
# A conta roda em segundo plano.
class_name Alcance
extends RefCounted

## A célula da cidade.
var centro: Vector2i

var _janela: Janela
var _limite := Config.numero("alcance", "limite")
var _espalhamento: Espalhamento
var _mascara: Image
var _tarefa := -1
# Cópia do que a conta usa, para ela não mexer no resto do jogo enquanto roda.
var _custos := Territorio.custos.duplicate()
# Ondas do reino (as mesmas para todas as cidades dele): as terras de cada
# cidade saem numa peça só, sem ilhas de outra cidade no meio.
var _ruido := FastNoiseLite.new()


func _init(c: Vector2i, reino: int) -> void:
	centro = c
	_ruido.seed = hash(reino)
	_ruido.frequency = Config.numero("alcance", "ruido_frequencia")
	_janela = Janela.new(c, ceili(_limite * 1.4) + 3, false)
	_tarefa = WorkerThreadPool.add_task(_calcular)


## A conta já terminou?
func pronto() -> bool:
	if _tarefa >= 0 and WorkerThreadPool.is_task_completed(_tarefa):
		esperar()
	return _tarefa < 0


## Espera a conta terminar (trava o jogo até lá; use pronto() para evitar).
func esperar() -> void:
	if _tarefa >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarefa)
		_tarefa = -1


## Distância pelo terreno até a cidade (INF = fora do alcance).
func distancia(c: Vector2i) -> float:
	esperar()
	var p := c - _janela.canto
	if p.x < 0 or p.y < 0 or p.x >= _janela.lado or p.y >= _janela.lado:
		return INF
	var d := _espalhamento.distancia[p.y * _janela.lado + p.x]
	return d if d <= _limite else INF


## Células que a conta cobriu (o alcance fica dentro delas).
func area() -> Rect2i:
	return Rect2i(_janela.canto, Vector2i(_janela.lado, _janela.lado))


## Imagem da área: opaca onde a cidade alcança, transparente fora.
func mascara() -> Image:
	esperar()
	return _mascara


func _calcular() -> void:
	var peso_terreno := Config.numero("alcance", "peso_terreno")
	var irregular := Config.numero("alcance", "irregularidade")
	_espalhamento = Espalhamento.new(_janela)
	_espalhamento.preparar(func(i: int) -> float:
		if not _janela.habitavel(i):
			return -1.0
		var terreno: float = 1.0 + (_custos[_janela.bioma(i)] - 1.0) * peso_terreno
		return terreno * (1.0 + irregular * _ruido.get_noise_2dv(_janela.celula(i))))
	_espalhamento.espalhar(_janela.total(), _limite, 0.0)
	var bytes := PackedByteArray()
	bytes.resize(_janela.total() * 4)
	for i in _espalhamento.celulas:
		bytes[i * 4 + 3] = 255
	_mascara = Image.create_from_data(_janela.lado, _janela.lado, false, Image.FORMAT_RGBA8, bytes)
