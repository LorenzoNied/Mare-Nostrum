# clima.gd — temperatura e chuva de cada lugar do mapa.
class_name Clima
extends RefCounted

const ARQUIVO := "res://assets/mapa/clima.bin.gz"

var _dados: PackedByteArray
var _largura: int
var _altura: int
var _reducao: float
var _queda_temp: float
var _efeito_montanha: float
var _efeito_maximo: float


func _init(info: Dictionary) -> void:
	_largura = int(info["largura"])
	_altura = int(info["altura"])
	_reducao = float(info["reducao"])
	_queda_temp = float(info["queda_temp_por_metro"])
	_efeito_montanha = float(info["chuva_orografica"])
	_efeito_maximo = float(info["chuva_orografica_max"])
	_dados = FileAccess.get_file_as_bytes(ARQUIVO).decompress(
		_largura * _altura * 2, FileAccess.COMPRESSION_GZIP)


## Temperatura média (°C): clima da região + altitude + estação do ano.
func temperatura(c: Vector2i, altitude: int) -> float:
	return _dados[_indice(c)] / 5.0 - 20.0 - maxi(0, altitude) * _queda_temp + _modificador_estacao(c)


## Chuva anual (mm): clima da região + efeito das montanhas.
func chuva(c: Vector2i, altitude: int) -> float:
	var base := _dados[_largura * _altura + _indice(c)] * 20.0
	return base * minf(_efeito_maximo, 1.0 + maxf(0.0, altitude - 300.0) / 1000.0 * _efeito_montanha)


## Descrição curta, usando as faixas de [clima] do balanco.cfg.
static func descrever(temp: float, mm: float) -> String:
	var partes: Array[String] = []
	if temp <= _faixa("frio_intenso_temp_max"):
		partes.append("frio intenso")
	if mm <= _faixa("seca_forte_chuva_max"):
		partes.append("seca forte")
	elif mm <= _faixa("seco_chuva_max"):
		partes.append("seco")
	if temp >= _faixa("ameno_temp_min") and temp <= _faixa("ameno_temp_max") \
			and mm >= _faixa("ameno_chuva_min") and mm <= _faixa("ameno_chuva_max"):
		partes.append("ameno")
	if partes.is_empty():
		partes.append("quente" if temp > 20 else ("úmido" if mm > 1100 else "temperado"))
	return ", ".join(partes)


static func _faixa(chave: String) -> float:
	return Config.numero("clima", chave)


func _indice(c: Vector2i) -> int:
	return roundi(c.y / _reducao) * _largura + roundi(c.x / _reducao)


# Etapa futura: estações do ano. Por enquanto o clima é fixo.
func _modificador_estacao(_c: Vector2i) -> float:
	return 0.0
