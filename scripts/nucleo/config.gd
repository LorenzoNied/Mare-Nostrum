# config.gd — lê o arquivo config/balanco.cfg e entrega os números ao jogo.
# Fica sempre carregado (autoload): qualquer script pode usar Config.numero(...).
class_name ConfigBalanco
extends Node

const CAMINHO := "res://config/balanco.cfg"

var _arquivo := ConfigFile.new()


func _init() -> void:
	var erro := _arquivo.load(CAMINHO)
	if erro != OK:
		push_error("Não consegui ler %s (erro %d)" % [CAMINHO, erro])


## Devolve um número da seção/chave. Se não existir, avisa e devolve 0.
func numero(secao: String, chave: String) -> float:
	if not _arquivo.has_section_key(secao, chave):
		push_error("balanco.cfg: falta %s em [%s]" % [chave, secao])
		return 0.0
	return float(_arquivo.get_value(secao, chave))


## Devolve uma cor (#RRGGBB) da seção [cores].
func cor(chave: String) -> Color:
	if not _arquivo.has_section_key("cores", chave):
		push_error("balanco.cfg: falta a cor %s" % chave)
		return Color.MAGENTA
	return Color.html(str(_arquivo.get_value("cores", chave)))
