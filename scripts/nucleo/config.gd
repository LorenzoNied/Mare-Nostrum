# config.gd — lê o arquivo config/balanco.cfg e entrega os números ao jogo.
# Fica sempre carregado (autoload): qualquer script pode usar Config.numero(...).
# Tudo é lido e convertido uma vez só, ao abrir; depois só se consulta, sem
# escrever nada (as contas em segundo plano também leem daqui ao mesmo tempo).
class_name ConfigBalanco
extends Node

const CAMINHO := "res://config/balanco.cfg"

var _arquivo := ConfigFile.new()
var _numeros := {}   # seção -> { chave -> número }
var _cores := {}     # chave -> Color


func _init() -> void:
	var erro := _arquivo.load(CAMINHO)
	if erro != OK:
		push_error("Não consegui ler %s (erro %d)" % [CAMINHO, erro])
		return
	for secao in _arquivo.get_sections():
		var da_secao := {}
		for chave in _arquivo.get_section_keys(secao):
			var v: Variant = _arquivo.get_value(secao, chave)
			if v is int or v is float:
				da_secao[chave] = float(v)
			elif secao == "cores":
				_cores[chave] = Color.html(str(v))
		_numeros[secao] = da_secao


## Devolve um número da seção/chave. Se não existir, avisa e devolve 0.
func numero(secao: String, chave: String) -> float:
	var da_secao: Dictionary = _numeros.get(secao, {})
	if da_secao.has(chave):
		return da_secao[chave]
	push_error("balanco.cfg: falta o número %s em [%s]" % [chave, secao])
	return 0.0


## Devolve uma cor (#RRGGBB) da seção [cores].
func cor(chave: String) -> Color:
	if _cores.has(chave):
		return _cores[chave]
	push_error("balanco.cfg: falta a cor %s" % chave)
	return Color.MAGENTA


## A seção/chave existe? (para listas opcionais, como onde cada edifício cabe)
func tem(secao: String, chave: String) -> bool:
	return _arquivo.has_section_key(secao, chave)
