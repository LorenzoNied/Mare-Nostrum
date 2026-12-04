# Config.gd — lê o arquivo config/balanco.cfg e entrega os números ao jogo.
# Fica sempre carregado (autoload): qualquer script pode usar Config.numero(...).
class_name ConfigBalanco
extends Node

const CAMINHO := "res://config/balanco.cfg"

var _arquivo := ConfigFile.new()


func _init() -> void:
	var erro := _arquivo.load(CAMINHO)
	if erro != OK:
		push_error("Não consegui ler %s (erro %d)" % [CAMINHO, erro])


## Devolve um número da seção/chave. Se não existir, usa o padrão e avisa.
func numero(secao: String, chave: String, padrao: float = 0.0) -> float:
	if not _arquivo.has_section_key(secao, chave):
		push_warning("balanco.cfg sem [%s] %s — usando %s" % [secao, chave, padrao])
		return padrao
	return float(_arquivo.get_value(secao, chave))


## Devolve uma cor (#RRGGBB) da seção [cores].
func cor(chave: String, padrao := Color.MAGENTA) -> Color:
	if not _arquivo.has_section_key("cores", chave):
		push_warning("balanco.cfg sem cor %s" % chave)
		return padrao
	return Color.html(str(_arquivo.get_value("cores", chave)))
