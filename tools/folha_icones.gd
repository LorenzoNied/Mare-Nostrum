# folha_icones.gd — junta todos os ícones de assets/icones/ numa folha só,
# sobre o fundo escuro da interface, para conferir o conjunto de uma vez.
# Uso:  Godot --headless --path . -s res://tools/folha_icones.gd
#       → tools/previas/icones_todos.png
extends SceneTree

const LADO := 112
const COLUNAS := 10


func _initialize() -> void:
	var nomes: Array[String] = []
	for arquivo in DirAccess.get_files_at("res://assets/icones/"):
		if arquivo.ends_with(".png"):
			nomes.append(arquivo.get_basename())
	nomes.sort()
	var linhas := ceili(nomes.size() / float(COLUNAS))
	var folha := Image.create(COLUNAS * LADO, linhas * LADO, false, Image.FORMAT_RGBA8)
	folha.fill(Color("#1d1a16"))
	for k in nomes.size():
		var img := Image.load_from_file("res://assets/icones/%s.png" % nomes[k])
		img.convert(Image.FORMAT_RGBA8)
		img.resize(LADO - 12, LADO - 12, Image.INTERPOLATE_LANCZOS)
		folha.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(k % COLUNAS, k / COLUNAS) * LADO + Vector2i(6, 6))
	folha.save_png("res://tools/previas/icones_todos.png")
	print("Folha com %d ícones: %s" % [nomes.size(), ", ".join(nomes)])
	quit()
