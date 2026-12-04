# DadosMapa.gd — guarda as informações de cada pixel do mapa (bioma,
# altitude, rio, lago, costa, inclinação), lidas dos arquivos do gerador.
# O mapa é gigante, então fica dividido em blocos de 1024x1024 que só
# são carregados quando alguém precisa deles.
# Fica sempre carregado (autoload): use DadosMapa.bioma(x, y) etc.
extends Node

const PASTA := "res://assets/mapa/"

# Marcas do byte B de cada pixel (iguais às do gerador).
const F_TERRA := 1
const F_RIO := 2
const F_LAGO := 4
const F_COSTA := 8
const F_MARGEM := 64

var largura := 0
var altura := 0
var bloco := 1024
var blocos_x := 0
var blocos_y := 0
var visao_reducao := 8
var visao_largura := 0
var visao_altura := 0
var km_por_celula := 1.0
## Tamanho de cada pixel do mapa no mundo do jogo (balanco.cfg [visual]).
var tamanho_pixel := 10.0
var lon_min := 0.0
var lat_max := 0.0
var _graus_lon := 0.0
var _graus_lat := 0.0

var _blocos := {}                   # número do bloco -> bytes RGBA
var visao := PackedByteArray()      # mapa inteiro reduzido (RGBA)
var _clima := PackedByteArray()
var _clima_l := 0
var _clima_a := 0
var _clima_r := 16
var _queda_temp := 0.0065
var _oro := 0.5
var _oro_max := 2.0

var _cfg: ConfigBalanco
var carregado := false


func _ready() -> void:
	carregar(Config)


## Lê o resumo do mapa, a visão geral e o clima (os blocos vêm depois).
func carregar(cfg: ConfigBalanco) -> bool:
	_cfg = cfg
	tamanho_pixel = cfg.numero("visual", "tamanho_pixel", 10.0)
	var inicio := Time.get_ticks_msec()
	var info = JSON.parse_string(FileAccess.get_file_as_string(PASTA + "mapa_info.json"))
	if info == null or not info.has("bloco"):
		push_error("Mapa não encontrado. Rode: node --max-old-space-size=8192 tools/gerar_mapa.mjs")
		return false
	largura = int(info["largura"])
	altura = int(info["altura"])
	bloco = int(info["bloco"])
	blocos_x = int(info["blocos_x"])
	blocos_y = int(info["blocos_y"])
	visao_reducao = int(info["visao_reducao"])
	visao_largura = int(info["visao_largura"])
	visao_altura = int(info["visao_altura"])
	km_por_celula = float(info["km_por_celula"])
	lon_min = float(info["lon_min"])
	lat_max = float(info["lat_max"])
	_graus_lon = (float(info["lon_max"]) - lon_min) / largura
	_graus_lat = (lat_max - float(info["lat_min"])) / altura
	var c: Dictionary = info["clima"]
	_clima_l = int(c["largura"])
	_clima_a = int(c["altura"])
	_clima_r = int(c["reducao"])
	_queda_temp = float(c["queda_temp_por_metro"])
	_oro = float(c["chuva_orografica"])
	_oro_max = float(c["chuva_orografica_max"])
	visao = _ler_gz("visao_geral.bin.gz", visao_largura * visao_altura * 4)
	_clima = _ler_gz("clima.bin.gz", _clima_l * _clima_a * 2)
	carregado = visao.size() > 0
	print("Mapa %dx%d (%d blocos) pronto em %d ms" % [largura, altura, blocos_x * blocos_y,
		Time.get_ticks_msec() - inicio])
	return carregado


func _ler_gz(arquivo: String, tamanho: int) -> PackedByteArray:
	var bruto := FileAccess.get_file_as_bytes(PASTA + arquivo)
	if bruto.is_empty():
		push_error("Arquivo do mapa faltando: " + arquivo)
		return PackedByteArray()
	return bruto.decompress(tamanho, FileAccess.COMPRESSION_GZIP)


# ---------------- Blocos -------------------------------------------------

## Largura e altura de um bloco (os da borda direita/de baixo são menores).
func tamanho_bloco(bx: int, by: int) -> Vector2i:
	return Vector2i(mini(bloco, largura - bx * bloco), mini(bloco, altura - by * bloco))


func bloco_carregado(bx: int, by: int) -> bool:
	return _blocos.has(by * blocos_x + bx)


## Bytes RGBA de um bloco (carrega do disco se ainda não estiver na memória).
func dados_bloco(bx: int, by: int) -> PackedByteArray:
	var chave := by * blocos_x + bx
	if not _blocos.has(chave):
		var t := tamanho_bloco(bx, by)
		_blocos[chave] = _ler_gz("blocos/b_%d_%d.bin.gz" % [bx, by], t.x * t.y * 4)
	return _blocos[chave]


func textura_bloco(bx: int, by: int) -> ImageTexture:
	var t := tamanho_bloco(bx, by)
	return ImageTexture.create_from_image(
		Image.create_from_data(t.x, t.y, false, Image.FORMAT_RGBA8, dados_bloco(bx, by)))


func textura_visao() -> ImageTexture:
	return ImageTexture.create_from_image(
		Image.create_from_data(visao_largura, visao_altura, false, Image.FORMAT_RGBA8, visao))


## Os 4 bytes de um pixel. Com exato=false, usa a visão geral se o bloco
## ainda não foi carregado (para o painel não travar ao passar o mouse).
func amostra(x: int, y: int, exato := true) -> PackedByteArray:
	var bx := x / bloco
	var by := y / bloco
	if exato or bloco_carregado(bx, by):
		var d := dados_bloco(bx, by)
		var w := mini(bloco, largura - bx * bloco)
		var o := ((y - by * bloco) * w + (x - bx * bloco)) * 4
		return d.slice(o, o + 4)
	var ov := ((y / visao_reducao) * visao_largura + (x / visao_reducao)) * 4
	return visao.slice(ov, ov + 4)


## Recorte retangular do mapa em bytes RGBA (fora do mapa = mar).
## Usado pelos algoritmos de território, que trabalham numa janela local.
func recorte(x0: int, y0: int, w: int, h: int) -> PackedByteArray:
	var saida := PackedByteArray()
	var vazio := PackedByteArray()
	vazio.resize(w * 4)
	vazio.fill(0)
	for y in range(y0, y0 + h):
		if y < 0 or y >= altura:
			saida.append_array(vazio)
			continue
		var linha := PackedByteArray()
		var x := x0
		while x < x0 + w:
			if x < 0 or x >= largura:
				var fim := mini(x0 + w, 0) if x < 0 else x0 + w
				var n := fim - x
				var buraco := PackedByteArray()
				buraco.resize(n * 4)
				buraco.fill(0)
				linha.append_array(buraco)
				x = fim
				continue
			var bx := x / bloco
			var by := y / bloco
			var bw := mini(bloco, largura - bx * bloco)
			var fim_bloco := mini(bx * bloco + bw, x0 + w)
			var d := dados_bloco(bx, by)
			var o := ((y - by * bloco) * bw + (x - bx * bloco)) * 4
			linha.append_array(d.slice(o, o + (fim_bloco - x) * 4))
			x = fim_bloco
		saida.append_array(linha)
	return saida


# ---------------- Consultas por pixel -----------------------------------

func dentro(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < largura and y < altura


func bioma(x: int, y: int) -> int:
	return amostra(x, y)[0]


func marcas(x: int, y: int) -> int:
	return amostra(x, y)[2]


func eh_terra(x: int, y: int) -> bool:
	return (marcas(x, y) & F_TERRA) != 0


func tem_rio(x: int, y: int) -> bool:
	return (marcas(x, y) & F_RIO) != 0


## 0 = sem rio, 1 = pequeno, 2 = médio, 3 = grande.
static func classe_rio_de(m: int) -> int:
	return (m >> 4) & 3 if (m & F_RIO) else 0


## Altitude em metros a partir dos 4 bytes; no mar, profundidade negativa.
static func altitude_de(a: PackedByteArray) -> int:
	return a[1] * 20 if (a[2] & F_TERRA) else -a[1] * 25


func altitude_m(x: int, y: int) -> int:
	return altitude_de(amostra(x, y))


## Temperatura média em °C (clima base + altitude). Quando as estações do
## ano entrarem, o modificador da estação será somado aqui.
func temperatura(x: int, y: int, alt_m := -99999) -> float:
	if alt_m == -99999:
		alt_m = altitude_m(x, y)
	var t0 := _clima[_indice_clima(x, y)] / 5.0 - 20.0
	return t0 - maxi(0, alt_m) * _queda_temp + _modificador_estacao_temp(x, y)


## Chuva anual em mm (chuva base + efeito das montanhas).
func chuva(x: int, y: int, alt_m := -99999) -> float:
	if alt_m == -99999:
		alt_m = altitude_m(x, y)
	var base := _clima[_clima_l * _clima_a + _indice_clima(x, y)] * 20.0
	return base * minf(_oro_max, 1.0 + maxf(0.0, alt_m - 300.0) / 1000.0 * _oro)


func _indice_clima(x: int, y: int) -> int:
	return roundi(float(y) / _clima_r) * _clima_l + roundi(float(x) / _clima_r)


## Posição no mundo do jogo do canto de um pixel do mapa.
func mundo(c: Vector2) -> Vector2:
	return c * tamanho_pixel


## Quantos pixels cabem em uma distância em km.
func km_para_celulas(km: float) -> float:
	return km / km_por_celula


## Área de um pixel em km².
func km2_por_pixel() -> float:
	return km_por_celula * km_por_celula


func lon_lat(x: int, y: int) -> Vector2:
	return Vector2(lon_min + (x + 0.5) * _graus_lon, lat_max - (y + 0.5) * _graus_lat)


func celula_de(lon: float, lat: float) -> Vector2i:
	return Vector2i(floori((lon - lon_min) / _graus_lon), floori((lat_max - lat) / _graus_lat))


## Descrição curta do clima usando as faixas de [clima] do balanco.cfg.
func descricao_clima(t: float, ch: float) -> String:
	var c := _cfg
	var partes: Array[String] = []
	if t <= c.numero("clima", "frio_intenso_temp_max", 5.0):
		partes.append("frio intenso")
	if ch <= c.numero("clima", "seca_forte_chuva_max", 250):
		partes.append("seca forte")
	elif ch <= c.numero("clima", "seco_chuva_max", 450):
		partes.append("seco")
	var ameno := t >= c.numero("clima", "ameno_temp_min", 12) \
		and t <= c.numero("clima", "ameno_temp_max", 20) \
		and ch >= c.numero("clima", "ameno_chuva_min", 450) \
		and ch <= c.numero("clima", "ameno_chuva_max", 1100)
	if ameno:
		partes.append("ameno")
	if partes.is_empty():
		partes.append("quente" if t > 20 else ("úmido" if ch > 1100 else "temperado"))
	return ", ".join(partes)


# Etapa futura: estações do ano. Por enquanto o clima é fixo.
func _modificador_estacao_temp(_x: int, _y: int) -> float:
	return 0.0
