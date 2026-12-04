# donos.gd — guarda quem é dono de cada célula, em blocos, e prepara as
# imagens que o mapa usa para pintar o território em cada nível de zoom.
# Cada bloco leva uma margem de 1 célula copiada dos vizinhos, para a linha
# da fronteira sair certa na emenda.
class_name Donos
extends RefCounted

## Um bloco ganhou imagem própria (o mapa troca a imagem vazia por ela).
signal imagem_criada(chave: Vector3i)

const MARGEM := 1

class Bloco:
	var dono := PackedByteArray()
	var imagem: ImageTexture
	var mudou := true

var _blocos := {}                  # Vector3i(nível, coluna, linha) -> Bloco
var _lado := DadosMapa.blocos.lado
var _linha := _lado + 2 * MARGEM   # largura de um bloco com a margem
var _vazia := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_R8))


func em(c: Vector2i) -> int:
	var b: Bloco = _blocos.get(Vector3i(0, c.x / _lado, c.y / _lado))
	return b.dono[_indice(c.x % _lado, c.y % _lado)] if b else 0


func definir(c: Vector2i, id: int) -> void:
	for nivel in DadosMapa.blocos.niveis:
		_escrever(nivel, c.x >> nivel, c.y >> nivel, id)


## Donos de uma área, 1 byte por célula (0 = ninguém).
func recorte(area: Rect2i) -> PackedByteArray:
	var saida := PackedByteArray()
	saida.resize(area.size.x * area.size.y)
	if _blocos.is_empty():
		return saida
	var k := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			saida[k] = em(Vector2i(x, y)) if x >= 0 and y >= 0 else 0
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
		var img := Image.create_from_data(_linha, _linha, false, Image.FORMAT_R8, b.dono)
		if b.imagem:
			b.imagem.update(img)
		else:
			b.imagem = ImageTexture.create_from_image(img)
			imagem_criada.emit(chave)


func _indice(lx: int, ly: int) -> int:
	return (ly + MARGEM) * _linha + lx + MARGEM


func _escrever(nivel: int, x: int, y: int, id: int) -> void:
	var bx := x / _lado
	var by := y / _lado
	var lx := x % _lado
	var ly := y % _lado
	_gravar(Vector3i(nivel, bx, by), lx, ly, id)
	# Copia para a margem dos blocos vizinhos.
	if lx == 0:
		_gravar(Vector3i(nivel, bx - 1, by), _lado, ly, id)
	elif lx == _lado - 1:
		_gravar(Vector3i(nivel, bx + 1, by), -1, ly, id)
	if ly == 0:
		_gravar(Vector3i(nivel, bx, by - 1), lx, _lado, id)
	elif ly == _lado - 1:
		_gravar(Vector3i(nivel, bx, by + 1), lx, -1, id)


func _gravar(chave: Vector3i, lx: int, ly: int, id: int) -> void:
	var b: Bloco = _blocos.get(chave)
	if b == null:
		b = Bloco.new()
		b.dono.resize(_linha * _linha)
		_blocos[chave] = b
	b.dono[_indice(lx, ly)] = id
	b.mudou = true
