# teste_regioes.gd — confere as regiões e os estados do mapa (como no CK3):
# há ~60 regiões e ~450 estados; Roma fica no Lácio e Atenas na Hélade; o mar
# não é de ninguém; cada estado é dono do ponto onde começou a crescer; e a
# caixa do Debug monta o desenho das divisas.
# Uso:  Godot --headless --path . -s res://testes/teste_regioes.gd
extends SceneTree

var _falhas := 0
var _dados: Node


func _initialize() -> void:
	change_scene_to_file("res://cenas/partida.tscn")
	await process_frame
	await process_frame
	_dados = root.get_node("DadosMapa")
	var r := RegioesMapa.new()
	print("%d regiões, %d estados" % [r.regioes.size(), r.estados.size()])
	_conferir(r.regioes.size() >= 55 and r.estados.size() >= 400, "poucas regiões ou estados")
	_testar_lugares(r)
	_testar_sementes(r)
	_testar_desenho()
	print("FALHAS: %d" % _falhas if _falhas else "Tudo certo.")
	quit(_falhas)


func _testar_lugares(r: RegioesMapa) -> void:
	for lugar: Array in [["Roma", 12.5, 41.9, "Lácio e Campânia"], ["Atenas", 23.73, 37.98, "Hélade"],
			["Alexandria", 29.9, 31.2, "Egito"], ["Persépolis", 52.9, 29.9, "Pérsis"]]:
		var k := r.regiao_em(_dados.celula_de(lugar[1], lugar[2]))
		_conferir(k >= 0 and r.regioes[k]["nome"] == lugar[3], "%s não está em %s" % [lugar[0], lugar[3]])
	_conferir(r.estado_em(_dados.celula_de(18.0, 35.0)) == -1, "o meio do Mediterrâneo tem dono")


func _testar_sementes(r: RegioesMapa) -> void:
	for k in r.estados.size():
		var e: Dictionary = r.estados[k]
		var c := Vector2i(int(e["x"]), int(e["y"]))
		if r.estado_em(c) != k or r.regiao_em(c) != int(e["regiao"]):
			_conferir(false, "o estado %s não é dono do próprio centro" % e["nome"])


func _testar_desenho() -> void:
	var desenho: Node2D = load("res://scripts/interface/regioes_no_mapa.gd").new()
	root.add_child(desenho)
	desenho.mostrar(true)
	var sprite: Sprite2D = desenho.get_child(0)
	_conferir(desenho.visible and sprite.texture.get_size() == Vector2(RegioesMapa.new().tamanho), "a caixa do Debug não montou as divisas")
	desenho.mostrar(false)
	_conferir(not desenho.visible, "a caixa do Debug não esconde as divisas")
	desenho.free()


func _conferir(ok: bool, falha: String) -> void:
	if not ok:
		_falhas += 1
		print("FALHA: " + falha)
