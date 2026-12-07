# dados_mapa.gd — a "memória" do mapa: responde o que existe em cada célula
# (bioma, altitude, rio, lago, costa) e converte posições.
# Fica sempre carregado (autoload): use DadosMapa.amostra(celula) etc.
extends Node

const INFO := "res://assets/mapa/mapa_info.json"
const NUVENS := "res://assets/mapa/nuvens.bin.gz"

# Marcas de cada célula (iguais às do gerador, tools/gerador/grade.mjs).
const F_TERRA := 1
const F_RIO := 2
const F_LAGO := 4
const F_COSTA := 8
const F_MARGEM := 64

var tamanho := Vector2i.ZERO       # células do mapa: largura e altura
var km_por_celula := 1.0
var blocos: BlocosMapa
var clima: Clima
var nuvens: Dictionary             # tamanho e redução da máscara das nuvens (nuvens.gd)
var mascara_nuvens: PackedByteArray # 0..255 por ponto da máscara (255 = nuvem cheia)

## Tamanho de uma célula no mundo do jogo (balanco.cfg [visual]).
var _tamanho_celula := 10.0
var _canto := Vector2.ZERO         # longitude e latitude do canto de cima
var _graus := Vector2.ONE          # graus por célula


func _ready() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INFO))
	tamanho = Vector2i(int(info["largura"]), int(info["altura"]))
	km_por_celula = float(info["km_por_celula"])
	_tamanho_celula = Config.numero("visual", "tamanho_celula")
	_canto = Vector2(info["lon_min"], info["lat_max"])
	_graus = Vector2(info["lon_max"] - info["lon_min"], info["lat_max"] - info["lat_min"]) / Vector2(tamanho)
	blocos = BlocosMapa.new(tamanho, int(info["bloco"]), int(info["niveis"]),
		int(Config.numero("visual", "blocos_na_memoria")), info["blocos_vazios"])
	clima = Clima.new(info["clima"])
	nuvens = info["nuvens"]
	mascara_nuvens = FileAccess.get_file_as_bytes(NUVENS).decompress(
		int(nuvens["largura"]) * int(nuvens["altura"]), FileAccess.COMPRESSION_GZIP)


# ---------------- O que existe em cada célula ----------------------------

func dentro(c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, tamanho).has_point(c)


## Os 4 bytes de uma célula: bioma, altitude, marcas e inclinação.
## Com exato=false não lê do disco: usa a versão reduzida se precisar.
func amostra(c: Vector2i, exato := true) -> PackedByteArray:
	var nivel := 0
	if not exato and not blocos.tem(Vector3i(0, c.x / blocos.lado, c.y / blocos.lado)):
		nivel = blocos.niveis - 1
	var p := Vector2i(c.x >> nivel, c.y >> nivel)
	var chave := Vector3i(nivel, p.x / blocos.lado, p.y / blocos.lado)
	var o := ((p.y % blocos.lado) * blocos.tamanho_bloco(chave).x + p.x % blocos.lado) * 4
	return blocos.obter(chave).slice(o, o + 4)


## Os dados detalhados em volta de uma célula já estão na memória? Se não,
## começa a ler em segundo plano: pergunte de novo no próximo quadro.
func pronto_em_volta(c: Vector2i, raio: int) -> bool:
	var pronto := true
	var canto := Vector2i(raio, raio)
	var de := (c - canto).clamp(Vector2i.ZERO, tamanho - Vector2i.ONE) / blocos.lado
	var ate := (c + canto).clamp(Vector2i.ZERO, tamanho - Vector2i.ONE) / blocos.lado
	for y in range(de.y, ate.y + 1):
		for x in range(de.x, ate.x + 1):
			if not blocos.tem(Vector3i(0, x, y)):
				blocos.pedir(Vector3i(0, x, y))
				pronto = false
	return pronto


## Recorte retangular do mapa, 4 bytes por célula (fora do mapa = mar).
func recorte(area: Rect2i) -> PackedByteArray:
	var saida := PackedByteArray()
	var lado := blocos.lado
	for y in range(area.position.y, area.end.y):
		var x := area.position.x
		while x < area.end.x:
			if not dentro(Vector2i(x, y)):
				saida.append_array(PackedByteArray([0, 0, 0, 0]))
				x += 1
				continue
			var chave := Vector3i(0, x / lado, y / lado)
			var fim := mini((chave.y + 1) * lado, mini(area.end.x, tamanho.x))
			var o := ((y % lado) * blocos.tamanho_bloco(chave).x + x % lado) * 4
			saida.append_array(blocos.obter(chave).slice(o, o + (fim - x) * 4))
			x = fim
	return saida


## Quanto de nuvem há em cima de uma célula: 0 = nada, 1 = nuvem cheia (fora do mapa).
func nuvem(c: Vector2i) -> float:
	var r := int(nuvens["reducao"])
	var p := (c / r).clamp(Vector2i.ZERO, Vector2i(int(nuvens["largura"]), int(nuvens["altura"])) - Vector2i.ONE)
	return mascara_nuvens[p.y * int(nuvens["largura"]) + p.x] / 255.0


## 0 = sem rio, 1 = pequeno, 2 = médio, 3 = grande.
static func classe_rio(marcas: int) -> int:
	return (marcas >> 4) & 3 if (marcas & F_RIO) else 0


## Altitude em metros a partir dos 4 bytes; no mar, profundidade negativa.
static func altitude(a: PackedByteArray) -> int:
	return a[1] * 20 if (a[2] & F_TERRA) else -a[1] * 25


# ---------------- Posições -----------------------------------------------

## Posição no mundo do jogo a partir de uma posição em células.
func mundo(c: Vector2) -> Vector2:
	return c * _tamanho_celula


## Célula em que fica um ponto do mundo do jogo.
func celula_do_mundo(p: Vector2) -> Vector2i:
	return Vector2i((p / _tamanho_celula).floor())


## Ponto do mundo no centro de uma célula.
func centro(c: Vector2i) -> Vector2:
	return mundo(Vector2(c) + Vector2(0.5, 0.5))


func lon_lat(c: Vector2i) -> Vector2:
	var d := (Vector2(c) + Vector2(0.5, 0.5)) * _graus
	return Vector2(_canto.x + d.x, _canto.y - d.y)


func celula_de(lon: float, lat: float) -> Vector2i:
	return Vector2i((Vector2(lon - _canto.x, _canto.y - lat) / _graus).floor())
