# Mapa.gd — mostra o mapa gigante na tela.
# - De longe: uma "visão geral" do mapa inteiro, 4x mais leve.
# - De perto: blocos de 1024x1024 células com todos os detalhes, carregados só
#   quando aparecem na tela (e descarregados quando saem de vista).
# Quem pinta cada pixel é o shader (shaders/mapa.gdshader).
# Este nó é ampliado "tamanho_pixel" vezes (balanco.cfg): dentro dele,
# 1 unidade = 1 célula do mapa (o "quadradinho" que aparece na tela).
extends Node2D

const SHADER := preload("res://shaders/mapa.gdshader")

var _visao: Sprite2D
var _blocos := {}          # número do bloco -> Sprite2D
var _materiais: Array[ShaderMaterial] = []
var _zoom := 1.0
var _zoom_blocos := 0.4
var _carregar_por_quadro := 2
# Parâmetros que mudam durante o jogo (repassados a todos os pedaços).
var _dinamicos := {}
# Folha de texturas dos biomas (assets/texturas/biomas.png), se existir.
var _texturas: Texture2D


func _ready() -> void:
	scale = Vector2.ONE * DadosMapa.tamanho_pixel
	var arquivo := "res://assets/texturas/biomas.png"
	if FileAccess.file_exists(arquivo):
		_texturas = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(arquivo)))
	_zoom_blocos = Config.numero("visual", "zoom_blocos", 0.4)
	_carregar_por_quadro = int(Config.numero("visual", "blocos_por_quadro", 2))
	_visao = Sprite2D.new()
	_visao.centered = false
	_visao.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_visao.texture = DadosMapa.textura_visao()
	_visao.scale = Vector2.ONE * DadosMapa.visao_reducao
	_visao.material = _novo_material(_visao.texture, Territorio.textura_dono_visao, 0,
		Vector2.ZERO, DadosMapa.visao_reducao)
	add_child(_visao)
	Territorio.reinos_mudaram.connect(_atualizar_cores_reinos)
	Territorio.textura_dono_criada.connect(_ao_criar_textura_dono)
	_atualizar_cores_reinos()


func _novo_material(dados: Texture2D, dono: Texture2D, margem: int, origem: Vector2, escala: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("t_dados", dados)
	m.set_shader_parameter("t_dono", dono)
	m.set_shader_parameter("margem", margem)
	m.set_shader_parameter("origem", origem)
	m.set_shader_parameter("escala", escala)
	var cores := PackedColorArray()
	for chave in Biomas.CHAVE_COR:
		cores.append(Config.cor(chave))
	m.set_shader_parameter("cores_bioma", cores)
	for chave in ["mar_fundo", "mar_medio", "mar_raso"]:
		m.set_shader_parameter(chave, Config.cor(chave))
	m.set_shader_parameter("espuma", Config.cor("costa_espuma"))
	m.set_shader_parameter("cor_rio", Config.cor("rio"))
	m.set_shader_parameter("neve", Config.cor("neve"))
	m.set_shader_parameter("relevo", Config.numero("visual", "relevo_intensidade", 2.0))
	m.set_shader_parameter("ruido", Config.numero("visual", "ruido_cor", 0.03))
	m.set_shader_parameter("raso_ate", Config.numero("visual", "mar_raso_ate", 150))
	m.set_shader_parameter("medio_ate", Config.numero("visual", "mar_medio_ate", 1500))
	m.set_shader_parameter("neve_alt", Config.numero("visual", "neve_altitude", 2400))
	m.set_shader_parameter("territorio_opacidade", Config.numero("visual", "territorio_opacidade", 0.3))
	m.set_shader_parameter("fronteira_opacidade", Config.numero("visual", "fronteira_opacidade", 0.9))
	m.set_shader_parameter("cores_reino", _cores_reinos())
	if _texturas:
		m.set_shader_parameter("t_texturas", _texturas)
		m.set_shader_parameter("usar_texturas", Config.numero("visual", "usar_texturas", 1) > 0.5)
		m.set_shader_parameter("forca_textura", Config.numero("visual", "forca_textura", 1.0))
		m.set_shader_parameter("escala_textura", Config.numero("visual", "escala_textura", 6.0))
	for nome in _dinamicos:
		m.set_shader_parameter(nome, _dinamicos[nome])
	_materiais.append(m)
	return m


func _cores_reinos() -> PackedColorArray:
	var cores := PackedColorArray()
	cores.resize(9)
	for r in Territorio.reinos:
		if r.id < 9:
			cores[r.id] = r.cor
	return cores


func _atualizar_cores_reinos() -> void:
	_definir("cores_reino", _cores_reinos())


# Repassa um parâmetro a todos os pedaços (visão geral e blocos).
func _definir(nome: String, valor) -> void:
	_dinamicos[nome] = valor
	for m in _materiais:
		m.set_shader_parameter(nome, valor)


func _ao_criar_textura_dono(bx: int, by: int) -> void:
	var s: Sprite2D = _blocos.get(by * DadosMapa.blocos_x + bx)
	if s:
		(s.material as ShaderMaterial).set_shader_parameter("t_dono", Territorio.textura_dono_bloco(bx, by))


## Chamado pela câmera: ajusta detalhes que dependem do zoom.
## (Converte o zoom da câmera em "pixels de tela por célula".)
func ao_mudar_zoom(zoom_camera: float) -> void:
	var zoom := zoom_camera * DadosMapa.tamanho_pixel
	_zoom = zoom
	var espessura := Config.numero("visual", "fronteira_espessura", 2.0)
	_definir("borda_celulas", espessura / zoom)
	_definir("detalhe", clampf((zoom - 0.3) / 0.7, 0.0, 1.0))


## Mostra a prévia do território (máscara de células) ao escolher onde
## nascer. textura = null esconde a prévia.
func definir_previa(textura: Texture2D, origem: Vector2 = Vector2.ZERO) -> void:
	_definir("previa_ativa", textura != null)
	if textura:
		_definir("t_previa", textura)
		_definir("previa_origem", origem)


## Célula do mapa que está sob o mouse (pode estar fora do mapa).
func celula_sob_mouse() -> Vector2i:
	var p := get_local_mouse_position()
	return Vector2i(floori(p.x), floori(p.y))


# Carrega os blocos que aparecem na tela e solta os que saíram de vista.
func _process(_delta: float) -> void:
	var usar_blocos := _zoom >= _zoom_blocos
	var visiveis := {}
	if usar_blocos:
		var tela := get_viewport_rect().size
		var inv := get_viewport().get_canvas_transform().affine_inverse()
		var a: Vector2 = to_local(inv * Vector2.ZERO)
		var b: Vector2 = to_local(inv * tela)
		var B := float(DadosMapa.bloco)
		var bx0 := clampi(floori(a.x / B) - 1, 0, DadosMapa.blocos_x - 1)
		var bx1 := clampi(floori(b.x / B) + 1, 0, DadosMapa.blocos_x - 1)
		var by0 := clampi(floori(a.y / B) - 1, 0, DadosMapa.blocos_y - 1)
		var by1 := clampi(floori(b.y / B) + 1, 0, DadosMapa.blocos_y - 1)
		var centro := (a + b) / 2.0
		var faltando: Array[Vector2i] = []
		for by in range(by0, by1 + 1):
			for bx in range(bx0, bx1 + 1):
				var chave := by * DadosMapa.blocos_x + bx
				visiveis[chave] = true
				if not _blocos.has(chave):
					faltando.append(Vector2i(bx, by))
		# Os mais perto do centro da tela primeiro.
		var dist_centro := func(p: Vector2i) -> float:
			return ((Vector2(p) + Vector2(0.5, 0.5)) * B).distance_to(centro)
		faltando.sort_custom(func(p, q): return dist_centro.call(p) < dist_centro.call(q))
		for k in mini(_carregar_por_quadro, faltando.size()):
			_criar_bloco(faltando[k].x, faltando[k].y)
	for chave in _blocos.keys():
		if not visiveis.has(chave):
			var s: Sprite2D = _blocos[chave]
			_materiais.erase(s.material)
			s.queue_free()
			_blocos.erase(chave)


func _criar_bloco(bx: int, by: int) -> void:
	var s := Sprite2D.new()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture = DadosMapa.textura_bloco(bx, by)
	s.position = Vector2(bx, by) * DadosMapa.bloco
	s.material = _novo_material(s.texture, Territorio.textura_dono_bloco(bx, by), Territorio.MARGEM,
		s.position, 1.0)
	add_child(s)
	_blocos[by * DadosMapa.blocos_x + bx] = s
