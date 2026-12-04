# mapa.gd — mostra o mapa gigante na tela. O mapa existe em vários níveis de
# detalhe; aqui se escolhe o nível certo para o zoom e só os blocos que
# aparecem na tela são carregados. Quem pinta cada célula é o shader.
# Este nó é ampliado: dentro dele, 1 unidade = 1 célula.
class_name Mapa
extends Node2D

const SHADER := preload("res://shaders/mapa.gdshader")
const TEXTURAS := "res://assets/texturas/biomas.png"
const MAXIMO_REINOS := 9

var _blocos := {}                   # Vector3i(nível, coluna, linha) -> Sprite2D
var _aparencia := {}                # valores do shader iguais em todos os blocos
var _pixels_por_celula := 1.0


func _ready() -> void:
	scale = DadosMapa.mundo(Vector2.ONE)
	_montar_aparencia()
	_atualizar_cores()
	Territorio.reinos_mudaram.connect(_atualizar_cores)
	Territorio.donos.imagem_criada.connect(_trocar_imagem_dono)
	# O nível mais reduzido fica sempre por baixo, enquanto o resto carrega.
	for chave in _blocos_visiveis(DadosMapa.blocos.niveis - 1, Rect2(Vector2.ZERO, DadosMapa.tamanho)):
		_criar_bloco(chave)


func celula_sob_mouse() -> Vector2i:
	return Vector2i(get_local_mouse_position().floor())


## Ajusta o que depende do zoom da câmera.
func ao_mudar_zoom(zoom_camera: float) -> void:
	_pixels_por_celula = zoom_camera * scale.x
	_definir("borda_celulas", Config.numero("visual", "fronteira_espessura") / _pixels_por_celula)
	_definir("detalhe", clampf((_pixels_por_celula - 0.3) / 0.7, 0.0, 1.0))
	_definir("rio_visivel", Vector3(_visibilidade_rio("pequeno"), _visibilidade_rio("medio"), 1.0))


func _process(_delta: float) -> void:
	DadosMapa.blocos.recolher()
	var tela := get_global_transform_with_canvas().affine_inverse() * Rect2(Vector2.ZERO, get_viewport_rect().size)
	var querendo := _blocos_visiveis(_nivel_do_zoom(), tela)
	var completo := true
	for chave in querendo:
		if _blocos.has(chave):
			continue
		if DadosMapa.blocos.tem(chave):
			_criar_bloco(chave)
		else:
			DadosMapa.blocos.pedir(chave)
			completo = false
	_soltar_blocos(querendo, tela, completo)


# ---------------- Blocos -------------------------------------------------

# O nível em que cada ponto do mapa ocupa pelo menos 1 pixel de tela.
func _nivel_do_zoom() -> int:
	return clampi(ceili(-log(_pixels_por_celula) / log(2.0) - 0.01), 0, DadosMapa.blocos.niveis - 1)


func _blocos_visiveis(nivel: int, area: Rect2) -> Array[Vector3i]:
	var lado := float(DadosMapa.blocos.lado << nivel)
	var ultimo := DadosMapa.blocos.blocos_nivel(nivel) - Vector2i.ONE
	var de := Vector2i((area.position / lado).floor()).clamp(Vector2i.ZERO, ultimo)
	var ate := Vector2i((area.end / lado).floor()).clamp(Vector2i.ZERO, ultimo)
	var lista: Array[Vector3i] = []
	for y in range(de.y, ate.y + 1):
		for x in range(de.x, ate.x + 1):
			lista.append(Vector3i(nivel, x, y))
	return lista


# Solta o que saiu da tela. Blocos de outro nível só saem quando os novos
# já estão prontos, para o mapa não piscar.
func _soltar_blocos(querendo: Array[Vector3i], tela: Rect2, completo: bool) -> void:
	for chave: Vector3i in _blocos.keys():
		if chave in querendo or chave.x == DadosMapa.blocos.niveis - 1:
			continue
		var s: Sprite2D = _blocos[chave]
		if completo or not tela.intersects(Rect2(s.position, s.texture.get_size() * s.scale)):
			s.queue_free()
			_blocos.erase(chave)


func _criar_bloco(chave: Vector3i) -> void:
	var t := DadosMapa.blocos.tamanho_bloco(chave)
	var reducao := float(1 << chave.x)
	var s := Sprite2D.new()
	s.centered = false
	s.texture = ImageTexture.create_from_image(
		Image.create_from_data(t.x, t.y, false, Image.FORMAT_RGBA8, DadosMapa.blocos.obter(chave)))
	s.scale = Vector2(reducao, reducao)
	s.position = Vector2(chave.y, chave.z) * DadosMapa.blocos.lado * reducao
	s.z_index = -chave.x   # mais detalhe por cima
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for nome: String in _aparencia:
		m.set_shader_parameter(nome, _aparencia[nome])
	m.set_shader_parameter("t_dados", s.texture)
	m.set_shader_parameter("t_dono", Territorio.donos.imagem(chave))
	m.set_shader_parameter("origem", s.position)
	m.set_shader_parameter("escala", reducao)
	s.material = m
	add_child(s)
	_blocos[chave] = s


func _trocar_imagem_dono(chave: Vector3i) -> void:
	if _blocos.has(chave):
		_blocos[chave].material.set_shader_parameter("t_dono", Territorio.donos.imagem(chave))


# ---------------- Aparência ----------------------------------------------

func _definir(nome: String, valor: Variant) -> void:
	_aparencia[nome] = valor
	for s: Sprite2D in _blocos.values():
		s.material.set_shader_parameter(nome, valor)


func _montar_aparencia() -> void:
	var folha := Image.load_from_file(ProjectSettings.globalize_path(TEXTURAS))
	_aparencia["t_texturas"] = ImageTexture.create_from_image(folha)
	_aparencia["cores_bioma"] = _cores_medias(folha)
	for chave: String in ["mar_fundo", "mar_medio", "mar_raso", "costa_espuma", "rio", "neve"]:
		_aparencia["cor_" + chave] = Config.cor(chave)
	for chave: String in ["relevo_intensidade", "ruido_cor", "mar_raso_ate", "mar_medio_ate", "neve_altitude",
			"territorio_opacidade", "fronteira_opacidade", "forca_textura"]:
		_aparencia[chave] = Config.numero("visual", chave)


# De longe cada bioma usa uma cor só: a média da textura dele.
func _cores_medias(folha: Image) -> PackedColorArray:
	var lado := folha.get_width()
	var forca := Config.numero("visual", "forca_textura")
	var cores := PackedColorArray()
	for bioma in Biomas.QUANTIDADE:
		var quadro := folha.get_region(Rect2i(0, bioma * lado, lado, lado))
		var soma := Color(0, 0, 0)
		for y in lado:
			for x in lado:
				soma += quadro.get_pixel(x, y)
		cores.append(Config.cor(Biomas.CHAVE_COR[bioma]).lerp(soma / (lado * lado), forca))
	return cores


func _atualizar_cores() -> void:
	var cores := PackedColorArray()
	cores.resize(MAXIMO_REINOS)
	for r in Territorio.reinos:
		cores[r.id] = r.cor
	if cores != _aparencia.get("cores_reino"):
		_definir("cores_reino", cores)


# De longe, rios menos importantes vão sumindo aos poucos.
func _visibilidade_rio(tipo: String) -> float:
	var some := Config.numero("visual", "rio_%s_some" % tipo)
	var inteiro := Config.numero("visual", "rio_%s_inteiro" % tipo)
	return clampf((_pixels_por_celula - some) / (inteiro - some), 0.0, 1.0)
