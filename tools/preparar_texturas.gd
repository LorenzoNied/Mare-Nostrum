# preparar_texturas.gd — pega as texturas geradas pelo Codex
# (assets/texturas/originais/*.png, grandes) e cria a "folha" que o jogo usa:
# assets/texturas/biomas.png — 64 pixels de largura, um quadrado 64x64 por
# bioma, na ordem de scripts/mundo/biomas.gd. Biomas sem textura ficam com a cor
# lisa do balanco.cfg.
# Uso:  Godot --headless --path . -s res://tools/preparar_texturas.gd
extends SceneTree

const LADO := 64
const ARQUIVOS := ["", "", "planicie", "delta", "litoral", "floresta", "colinas",
	"montanha", "deserto", "deserto_profundo", "pico", "tundra", "taiga", "estepe", "savana", "selva", ""]


func _initialize() -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://config/balanco.cfg")
	var chaves_cor := ["mar_medio", "lago", "planicie", "delta", "litoral", "floresta",
		"colinas", "montanha", "deserto", "deserto_profundo", "pico", "tundra", "taiga", "estepe", "savana", "selva", "vazio"]
	var folha := Image.create_empty(LADO, LADO * ARQUIVOS.size(), false, Image.FORMAT_RGB8)
	for b in ARQUIVOS.size():
		var quadro: Image
		var caminho := ProjectSettings.globalize_path("res://assets/texturas/originais/%s.png" % ARQUIVOS[b])
		if ARQUIVOS[b] != "" and FileAccess.file_exists(caminho):
			quadro = Image.load_from_file(caminho)
			quadro.convert(Image.FORMAT_RGB8)
			# Corta um quadrado do meio (caso a imagem não seja quadrada) e reduz.
			var m := mini(quadro.get_width(), quadro.get_height())
			quadro = quadro.get_region(Rect2i((quadro.get_width() - m) / 2, (quadro.get_height() - m) / 2, m, m))
			quadro.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
			print("  %-17s %dx%d -> %dx%d" % [ARQUIVOS[b], m, m, LADO, LADO])
		else:
			quadro = Image.create_empty(LADO, LADO, false, Image.FORMAT_RGB8)
			quadro.fill(Color.html(str(cfg.get_value("cores", chaves_cor[b], "#ff00ff"))))
		folha.blit_rect(quadro, Rect2i(0, 0, LADO, LADO), Vector2i(0, b * LADO))
	var saida := ProjectSettings.globalize_path("res://assets/texturas/biomas.png")
	folha.save_png(saida)
	# Prévia ampliada 4x para conferir.
	var grande := folha.duplicate()
	grande.resize(LADO * 4, LADO * 4 * ARQUIVOS.size(), Image.INTERPOLATE_NEAREST)
	grande.save_png(ProjectSettings.globalize_path("res://tools/previas/texturas_4x.png"))
	print("Folha salva em ", saida)
	quit()
