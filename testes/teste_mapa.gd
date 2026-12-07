# teste_mapa.gd — confere o mapa do jogo: o recorte vai do Atlântico ao
# Himalaia; as regiões fora do mapa (Sibéria, Tibete, sul do Saara) são
# VAZIO, não são terra e têm blocos que nem existem no disco; a terra de
# fora (Roma, Nilo, Samarcanda) continua normal; as nuvens cobrem a
# região de fora, e não a de dentro; e o mapa antigo de papel ("cartolina")
# só aparece bem de longe; as bordas do mapa ficam embaixo das nuvens; e a
# câmera não deixa a tela sair de cima do mapa.
# Uso:  Godot --headless --path . -s res://testes/teste_mapa.gd
extends SceneTree

var _falhas := 0
var _dados: Node


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_dados = root.get_node("DadosMapa")
	_testar_recorte()
	_testar_fora_do_mapa()
	_testar_nuvens()
	_testar_cartolina()
	_testar_bordas()
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_recorte() -> void:
	var canto: Vector2 = _dados.lon_lat(Vector2i.ZERO)
	var fim: Vector2 = _dados.lon_lat(_dados.tamanho - Vector2i.ONE)
	print("Mapa: %.1f°, %.1f° até %.1f°, %.1f°" % [canto.x, canto.y, fim.x, fim.y])
	_conferir(absf(canto.x + 26.0) < 0.1 and absf(canto.y - 64.0) < 0.1, "o canto de cima não é 26° O, 64° N")
	_conferir(absf(fim.x - 86.5) < 0.1 and absf(fim.y - 19.0) < 0.1, "o canto de baixo não é 86,5° L, 19° N")


func _testar_fora_do_mapa() -> void:
	var biomas: GDScript = load("res://scripts/mundo/biomas.gd")
	for lugar: Array in [["Sibéria", 75.0, 60.0], ["Tibete", 85.0, 33.0], ["sul do Saara", 15.0, 20.5]]:
		var c: Vector2i = _dados.celula_de(lugar[1], lugar[2])
		var a: PackedByteArray = _dados.amostra(c)
		_conferir(a[0] == biomas.VAZIO and not (a[2] & _dados.F_TERRA), "%s não está fora do mapa" % lugar[0])
	for lugar: Array in [["Roma", 12.5, 41.9], ["Nilo em Assuã", 32.9, 24.1], ["Samarcanda", 66.9, 39.0]]:
		var a: PackedByteArray = _dados.amostra(_dados.celula_de(lugar[1], lugar[2]))
		_conferir(a[0] != biomas.VAZIO, "%s ficou fora do mapa" % lugar[0])
	var c: Vector2i = _dados.celula_de(75.0, 60.0)
	var chave := Vector3i(0, c.x / _dados.blocos.lado, c.y / _dados.blocos.lado)
	_conferir(_dados.blocos.vazio(chave), "o bloco da Sibéria não está marcado como vazio")
	_conferir(not FileAccess.file_exists("res://assets/mapa/blocos/n%d_%d_%d.bin.gz" % [chave.x, chave.y, chave.z]),
		"o bloco vazio da Sibéria foi gravado no disco")


func _testar_nuvens() -> void:
	var nuvens: Node = root.find_child("Mapa", true, false).get_children().filter(func(n: Node) -> bool: return n is Sprite2D and n.z_index == 1)[0]
	var imagem: Image = nuvens.texture.get_image()
	var r: float = float(_dados.nuvens["reducao"])
	var dentro: Vector2i = Vector2i(Vector2(_dados.celula_de(75.0, 60.0)) / r)
	var fora: Vector2i = Vector2i(Vector2(_dados.celula_de(12.5, 41.9)) / r)
	_conferir(imagem.get_pixelv(dentro).r > 0.99, "não há nuvem cheia na Sibéria")
	_conferir(imagem.get_pixelv(fora).r < 0.01, "há nuvem em cima de Roma")


func _testar_cartolina() -> void:
	var mapa: Node2D = root.find_child("Mapa", true, false)
	var config: Node = root.get_node("Config")
	mapa.ao_mudar_zoom(config.numero("cartolina", "comeca_zoom") * 1.5)
	_conferir(mapa.cartolina == 0.0, "o mapa antigo aparece de perto")
	mapa.ao_mudar_zoom(config.numero("cartolina", "inteira_zoom") * 0.5)
	_conferir(mapa.cartolina == 1.0, "o mapa antigo não está inteiro bem de longe")
	var nuvens: Sprite2D = mapa.get_children().filter(func(n: Node) -> bool: return n is Sprite2D and n.z_index == 1)[0]
	_conferir(nuvens.material.get_shader_parameter("cartolina") == 1.0, "as nuvens não viraram papel queimado")


func _testar_bordas() -> void:
	var biomas: GDScript = load("res://scripts/mundo/biomas.gd")
	var t: Vector2i = _dados.tamanho
	for c: Vector2i in [Vector2i(2, t.y / 2), Vector2i(t.x / 2, 2), Vector2i(t.x / 3, t.y - 3)]:
		_conferir(_dados.amostra(c)[0] == biomas.VAZIO, "a borda do mapa em %s não está fora do mapa" % c)
	var camera: Camera2D = root.find_child("Camera", true, false)
	camera.definir_zoom(0.05)
	camera._mover_para(Vector2(-1e6, -1e6))
	var meia: Vector2 = root.get_visible_rect().size / 2.0 / camera.zoom.x
	_conferir(camera.position.x >= meia.x - 0.01 and camera.position.y >= meia.y - 0.01, "a tela da câmera saiu de cima do mapa")


func _conferir(ok: bool, falha: String) -> void:
	if not ok:
		_falhas += 1
		print("FALHA: " + falha)
