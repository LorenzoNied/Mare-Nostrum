# regioes_mapa.gd — as regiões grandes (Gália, Pérsis...) e os estados do
# mapa, como no Crusader Kings 3, feitos pelo gerador (tools/gerador/regioes.mjs).
# Guarda, para cada ponto do nível 4 do mapa (16 x 16 células), o estado e a
# região, e os nomes com o lugar onde escrever cada um. Por enquanto só o
# Debug mostra (regioes_no_mapa.gd).
class_name RegioesMapa
extends RefCounted

const DADOS := "res://assets/mapa/regioes.bin.gz"
const INFO := "res://assets/mapa/regioes.json"

var reducao := 1                # células por ponto, de cada lado
var tamanho := Vector2i.ZERO    # em pontos
var pontos: PackedByteArray     # 3 bytes por ponto: estado+1 (16 bits) e região+1; 0 = mar
var regioes: Array              # [{nome, x, y}] (x, y = células onde vai o nome)
var estados: Array              # [{nome, regiao, x, y}]


func _init() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INFO))
	reducao = int(info["reducao"])
	tamanho = Vector2i(int(info["largura"]), int(info["altura"]))
	regioes = info["regioes"]
	estados = info["estados"]
	pontos = FileAccess.get_file_as_bytes(DADOS).decompress(tamanho.x * tamanho.y * 3, FileAccess.COMPRESSION_GZIP)


## Estado da célula (índice em "estados"; -1 = mar ou fora do mapa).
func estado_em(c: Vector2i) -> int:
	var i := _indice(c)
	return (pontos[i] | (pontos[i + 1] << 8)) - 1 if i >= 0 else -1


## Região da célula (índice em "regioes"; -1 = mar ou fora do mapa).
func regiao_em(c: Vector2i) -> int:
	var i := _indice(c)
	return pontos[i + 2] - 1 if i >= 0 else -1


## Os pontos numa imagem RGB (para o shader das divisas).
func imagem() -> Image:
	return Image.create_from_data(tamanho.x, tamanho.y, false, Image.FORMAT_RGB8, pontos)


func _indice(c: Vector2i) -> int:
	var p := c / reducao
	if p.x < 0 or p.y < 0 or p.x >= tamanho.x or p.y >= tamanho.y:
		return -1
	return (p.y * tamanho.x + p.x) * 3
