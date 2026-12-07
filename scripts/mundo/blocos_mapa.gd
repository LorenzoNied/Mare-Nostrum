# blocos_mapa.gd — lê do disco os pedaços do mapa gigante (blocos de
# 1024x1024 células) e guarda só os usados há pouco tempo.
# Cada bloco é identificado por Vector3i(nível de zoom, coluna, linha).
# Nível 0 = todas as células; cada nível seguinte tem metade do tamanho.
# Blocos inteiros fora do mapa (bioma VAZIO) não existem no disco: são
# montados na memória e nem viram imagem na tela (as nuvens cobrem).
class_name BlocosMapa
extends RefCounted

const PASTA := "res://assets/mapa/blocos/"

var lado: int
var niveis: int

var _mapa: Vector2i
var _limite: int
var _memoria := {}   # chave -> PackedByteArray (o mais antigo vem primeiro)
var _lendo := {}     # chave -> tarefa em segundo plano
var _lidos := {}     # chave -> PackedByteArray que a tarefa acabou de ler
var _trava := Mutex.new()
var _vazios := {}    # chave -> true (bloco inteiro fora do mapa)
var _bloco_vazio := {}   # tamanho -> PackedByteArray (todas as células VAZIO)


func _init(mapa: Vector2i, lado_bloco: int, total_niveis: int, limite: int, vazios: Array) -> void:
	_mapa = mapa
	lado = lado_bloco
	niveis = total_niveis
	_limite = limite
	for nome: String in vazios:
		var p := nome.split("_")
		_vazios[Vector3i(int(p[0]), int(p[1]), int(p[2]))] = true


## O bloco está todo fora do mapa?
func vazio(chave: Vector3i) -> bool:
	return _vazios.has(chave)


## Quantas células o mapa inteiro tem neste nível.
func tamanho_nivel(nivel: int) -> Vector2i:
	var r := 1 << nivel
	return Vector2i(ceili(float(_mapa.x) / r), ceili(float(_mapa.y) / r))


## Quantas colunas e linhas de blocos existem neste nível.
func blocos_nivel(nivel: int) -> Vector2i:
	return Vector2i((Vector2(tamanho_nivel(nivel)) / lado).ceil())


## Largura e altura de um bloco (os da borda do mapa são menores).
func tamanho_bloco(chave: Vector3i) -> Vector2i:
	return (tamanho_nivel(chave.x) - Vector2i(chave.y, chave.z) * lado).min(Vector2i(lado, lado))


func tem(chave: Vector3i) -> bool:
	return _memoria.has(chave) or _vazios.has(chave)


## Começa a ler um bloco em segundo plano, sem travar o jogo.
func pedir(chave: Vector3i) -> void:
	if tem(chave) or _lendo.has(chave):
		return
	_lendo[chave] = WorkerThreadPool.add_task(_ler_em_segundo_plano.bind(chave))


## Guarda na memória o que terminou de ser lido. Chame uma vez por quadro.
func recolher() -> void:
	for chave: Vector3i in _lendo.keys():
		if WorkerThreadPool.is_task_completed(_lendo[chave]):
			WorkerThreadPool.wait_for_task_completion(_lendo[chave])
			_lendo.erase(chave)
			_trava.lock()
			_guardar(chave, _lidos[chave])
			_lidos.erase(chave)
			_trava.unlock()


## Bytes de um bloco. Se não estiver na memória, lê na hora.
func obter(chave: Vector3i) -> PackedByteArray:
	if _vazios.has(chave):
		return _so_vazio(tamanho_bloco(chave))
	if not _memoria.has(chave):
		_guardar(chave, _ler(chave))
	return _memoria[chave]


func _guardar(chave: Vector3i, dados: PackedByteArray) -> void:
	_memoria[chave] = dados
	for antiga: Vector3i in _memoria.keys():
		if _memoria.size() <= _limite:
			break
		if antiga.x < niveis - 1:   # o nível mais reduzido fica sempre guardado
			_memoria.erase(antiga)


# Um bloco com todas as células fora do mapa (montado uma vez por tamanho).
func _so_vazio(t: Vector2i) -> PackedByteArray:
	if not _bloco_vazio.has(t):
		var dados := PackedByteArray([Biomas.VAZIO, 0, 0, 128])
		while dados.size() < t.x * t.y * 4:
			dados.append_array(dados.slice(0, mini(dados.size(), t.x * t.y * 4 - dados.size())))
		_bloco_vazio[t] = dados
	return _bloco_vazio[t]


func _ler_em_segundo_plano(chave: Vector3i) -> void:
	var dados := _ler(chave)
	_trava.lock()
	_lidos[chave] = dados
	_trava.unlock()


func _ler(chave: Vector3i) -> PackedByteArray:
	var t := tamanho_bloco(chave)
	var arquivo := PASTA + "n%d_%d_%d.bin.gz" % [chave.x, chave.y, chave.z]
	var bruto := FileAccess.get_file_as_bytes(arquivo)
	if bruto.is_empty():
		push_error("Falta %s. Rode: node tools/gerar_mapa.mjs" % arquivo)
		return PackedByteArray()
	return bruto.decompress(t.x * t.y * 4, FileAccess.COMPRESSION_GZIP)
