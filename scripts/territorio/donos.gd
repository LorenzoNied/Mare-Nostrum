# donos.gd — guarda quem é dono de cada célula (reino e cidade), em blocos, e
# prepara as imagens que o mapa usa para pintar o território em cada nível de
# zoom. Cada bloco leva uma margem copiada dos vizinhos, para a fronteira e o
# degradê saírem certos na emenda.
class_name Donos
extends RefCounted

## Um bloco ganhou imagem própria (o mapa troca a imagem vazia por ela).
signal imagem_criada(chave: Vector3i)

## Igual a MARGEM em shaders/territorio.gdshaderinc.
const MARGEM := 48

class Bloco:
	var dados := PackedByteArray()   # 2 bytes por célula: reino e cidade
	var imagem: ImageTexture
	var mudou := true

var _blocos := {}                    # Vector3i(nível, coluna, linha) -> Bloco
var _lado := DadosMapa.blocos.lado
var _linha := _lado + 2 * MARGEM     # largura de um bloco com a margem
var _vazia := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RG8))


## Somado ao reino na imagem: rio fino dentro do reino (sem dono, só desenho).
## Igual a RIO_DENTRO em shaders/territorio.gdshaderinc.
const RIO_DENTRO := 128


## Número do reino dono da célula (0 = ninguém).
func em(c: Vector2i) -> int:
	var reino := _ler(c, 0)
	return 0 if reino & RIO_DENTRO else reino


## Número da cidade, dentro do reino, a que a célula pertence (0 = nenhuma).
func cidade_em(c: Vector2i) -> int:
	return 0 if _ler(c, 0) & RIO_DENTRO else _ler(c, 1)


## Rio fino entre terras do reino está marcado na imagem?
func rio_dentro(c: Vector2i) -> bool:
	return _ler(c, 0) & RIO_DENTRO != 0


func definir(c: Vector2i, reino: int, cidade: int) -> void:
	for nivel in DadosMapa.blocos.niveis:
		_escrever(nivel, c.x >> nivel, c.y >> nivel, reino, cidade)


## Marca um rio fino no meio do reino: o mapa não desenha fronteira nas
## margens dele. Só no nível mais perto (de longe o rio fino nem aparece).
func marcar_rio(c: Vector2i, reino: int, cidade: int) -> void:
	_escrever(0, c.x, c.y, reino | RIO_DENTRO, cidade)


## Reinos donos de uma área, 1 byte por célula (0 = ninguém).
func recorte(area: Rect2i) -> PackedByteArray:
	var saida := PackedByteArray()
	saida.resize(area.size.x * area.size.y)
	if _blocos.is_empty():
		return saida
	var k := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			saida[k] = em(Vector2i(x, y))
			k += 1
	return saida


func imagem(chave: Vector3i) -> ImageTexture:
	var b: Bloco = _blocos.get(chave)
	return b.imagem if b and b.imagem else _vazia


## Atualiza as imagens dos blocos que mudaram.
func atualizar_imagens() -> void:
	for chave: Vector3i in _blocos:
		var b: Bloco = _blocos[chave]
		if not b.mudou:
			continue
		b.mudou = false
		var img := Image.create_from_data(_linha, _linha, false, Image.FORMAT_RG8, b.dados)
		if b.imagem:
			b.imagem.update(img)
		else:
			b.imagem = ImageTexture.create_from_image(img)
			imagem_criada.emit(chave)


func _ler(c: Vector2i, canal: int) -> int:
	if c.x < 0 or c.y < 0:
		return 0
	var b: Bloco = _blocos.get(Vector3i(0, c.x / _lado, c.y / _lado))
	return b.dados[_indice(c.x % _lado, c.y % _lado) + canal] if b else 0


func _indice(lx: int, ly: int) -> int:
	return 2 * ((ly + MARGEM) * _linha + lx + MARGEM)


# Escreve no bloco da célula e na margem dos vizinhos que também a enxergam.
func _escrever(nivel: int, x: int, y: int, reino: int, cidade: int) -> void:
	for by in range(maxi(0, (y - MARGEM) / _lado), (y + MARGEM) / _lado + 1):
		for bx in range(maxi(0, (x - MARGEM) / _lado), (x + MARGEM) / _lado + 1):
			var chave := Vector3i(nivel, bx, by)
			var b: Bloco = _blocos.get(chave)
			if b == null:
				b = Bloco.new()
				b.dados.resize(2 * _linha * _linha)
				_blocos[chave] = b
			var i := _indice(x - bx * _lado, y - by * _lado)
			b.dados[i] = reino
			b.dados[i + 1] = cidade
			b.mudou = true
