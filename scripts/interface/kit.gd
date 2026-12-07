# kit.gd — as peças desenhadas da interface (assets/interface/, geradas pelo
# Codex): moldura do painel, faixa do título, botões, abas, cartões, nichos,
# trilho das barras, divisória, medalhão e os botões de fechar e de fixar. Cada peça é
# reduzida uma vez para o tamanho de uso e esticada sem deformar as bordas
# (9-slice). Se faltar a imagem, usa uma caixa lisa no lugar.
class_name Kit

const PASTA := "res://assets/interface/%s.png"

## Peça -> [tamanho de uso, bordas que não esticam (esq, cima, dir, baixo),
## margem do conteúdo (esq, cima, dir, baixo), e o arquivo, se for outro].
const PECAS := {
	"moldura_painel": [Vector2i(256, 256), Vector4i(24, 24, 24, 24), Vector4i(22, 20, 22, 20)],
	"moldura_barra": [Vector2i(160, 160), Vector4i(15, 15, 15, 15), Vector4i(14, 9, 14, 9), "moldura_painel"],
	"faixa_nome": [Vector2i(512, 64), Vector4i(18, 8, 18, 13), Vector4i(16, 4, 16, 12), "faixa_titulo"],
	"faixa_titulo": [Vector2i(768, 96), Vector4i(28, 12, 28, 20), Vector4i(20, 10, 18, 20)],
	"botao": [Vector2i(160, 50), Vector4i(14, 14, 14, 14), Vector4i(14, 6, 14, 6)],
	"botao_ativo": [Vector2i(160, 50), Vector4i(14, 14, 14, 14), Vector4i(14, 6, 14, 6)],
	"botao_desativado": [Vector2i(160, 50), Vector4i(14, 14, 14, 14), Vector4i(14, 6, 14, 6)],
	"aba": [Vector2i(160, 45), Vector4i(16, 14, 16, 6), Vector4i(14, 6, 14, 6)],
	"aba_escolhida": [Vector2i(160, 45), Vector4i(16, 14, 16, 6), Vector4i(14, 6, 14, 6)],
	"cartao": [Vector2i(320, 60), Vector4i(12, 12, 12, 12), Vector4i(10, 6, 10, 6)],
	"cartao_pequeno": [Vector2i(200, 40), Vector4i(8, 8, 8, 8), Vector4i(8, 3, 10, 3), "cartao"],
	"nicho": [Vector2i(64, 64), Vector4i(12, 12, 12, 12), Vector4i(4, 4, 4, 4)],
	"nicho_escolhido": [Vector2i(64, 64), Vector4i(12, 12, 12, 12), Vector4i(4, 4, 4, 4)],
	"trilho_barra": [Vector2i(256, 12), Vector4i(8, 4, 8, 4), Vector4i(3, 3, 3, 3)],
}

static var _texturas := {}


## A imagem da peça no tamanho dado (null se ainda não existe).
static func textura(nome: String, tamanho: Vector2i) -> Texture2D:
	var chave := "%s@%dx%d" % [nome, tamanho.x, tamanho.y]
	if not _texturas.has(chave):
		_texturas[chave] = null
		if ResourceLoader.exists(PASTA % nome):
			var imagem: Image = load(PASTA % nome).get_image()
			imagem.resize(tamanho.x, tamanho.y, Image.INTERPOLATE_LANCZOS)
			_texturas[chave] = ImageTexture.create_from_image(imagem)
	return _texturas[chave]


## A peça pronta para usar como fundo de um controle.
static func caixa(nome: String) -> StyleBox:
	var dados: Array = PECAS[nome]
	var tex := textura(dados[3] if dados.size() > 3 else nome, dados[0])
	var s: StyleBox
	if tex:
		var t := StyleBoxTexture.new()
		t.texture = tex
		t.texture_margin_left = dados[1].x
		t.texture_margin_top = dados[1].y
		t.texture_margin_right = dados[1].z
		t.texture_margin_bottom = dados[1].w
		if nome.begins_with("faixa"):   # o pano e o meandro se repetem em vez de esticar
			t.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		s = t
	else:
		s = _lisa(nome)
	s.content_margin_left = dados[2].x
	s.content_margin_top = dados[2].y
	s.content_margin_right = dados[2].z
	s.content_margin_bottom = dados[2].w
	return s


## A moldura do painel sem margem: a faixa do título, primeira filha,
## cobre a borda de cima. O resto vai dentro de corpo().
static func moldura_aberta() -> StyleBox:
	var s := caixa("moldura_painel")
	s.set_content_margin_all(0)
	return s


## O corpo embaixo da faixa, com a margem que a moldura teria.
static func corpo() -> MarginContainer:
	var m := MarginContainer.new()
	var d: Vector4i = PECAS["moldura_painel"][2]
	m.add_theme_constant_override("margin_left", d.x)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_right", d.z)
	m.add_theme_constant_override("margin_bottom", d.w)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return m


## A faixa do título (ou a menor, "faixa_nome"), tingida com a cor do reino.
static func faixa(cor: Color, nome := "faixa_titulo") -> StyleBox:
	var s := caixa(nome)
	if s is StyleBoxTexture:
		s.modulate_color = cor.lerp(Color.WHITE, 0.15)
	else:
		s.bg_color = cor.darkened(0.25)
	return s


## Botão de placa de bronze (normal, mouse em cima/apertado, desativado).
static func vestir_botao(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", caixa("botao"))
	b.add_theme_stylebox_override("hover", caixa("botao_ativo"))
	b.add_theme_stylebox_override("pressed", caixa("botao_ativo"))
	b.add_theme_stylebox_override("hover_pressed", caixa("botao_ativo"))
	b.add_theme_stylebox_override("disabled", caixa("botao_desativado"))
	return b


## Botão de aba (a escolhida fica dourada). Precisa de toggle_mode.
static func vestir_aba(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", caixa("aba"))
	b.add_theme_stylebox_override("hover", caixa("aba_escolhida"))
	b.add_theme_stylebox_override("pressed", caixa("aba_escolhida"))
	b.add_theme_stylebox_override("hover_pressed", caixa("aba_escolhida"))
	return b


## Botão em nicho (categorias); o escolhido fica dourado. "folga" = margem
## de cada lado do conteúdo (ícone e texto).
static func vestir_nicho(b: Button, folga := 4) -> Button:
	for estado: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := caixa("nicho" if estado == "normal" else "nicho_escolhido")
		s.content_margin_left = folga
		s.content_margin_right = folga
		b.add_theme_stylebox_override(estado, s)
	return b


## Barra de progresso no trilho de bronze, com o enchimento na cor dada.
static func barra(cor: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.custom_minimum_size.y = 12
	b.add_theme_stylebox_override("background", caixa("trilho_barra"))
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = cor
	cheio.set_corner_radius_all(2)
	cheio.set_content_margin_all(0)
	cheio.expand_margin_top = -3
	cheio.expand_margin_bottom = -3
	cheio.expand_margin_left = -3
	b.add_theme_stylebox_override("fill", cheio)
	return b


## Filete de bronze com ornamento, na largura dada.
static func divisoria(largura: int) -> Control:
	var tex := textura("divisoria", Vector2i(largura, 12))
	if tex == null:
		return HSeparator.new()
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = Vector2(largura, 12)
	return r


## Medalhão redondo de bronze com um X, que chama "acao".
static func botao_fechar(acao: Callable) -> BaseButton:
	var tex := textura("botao_fechar", Vector2i(40, 40))
	if tex == null:
		return Estilo.botao("✕", acao)
	var b := TextureButton.new()
	b.texture_normal = tex
	b.modulate = Color(1, 1, 1, 0.92)
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.15, 1.1, 0.95))
	b.mouse_exited.connect(func() -> void: b.modulate = Color(1, 1, 1, 0.92))
	b.pressed.connect(acao)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Alfinete para fixar uma janela: chama "ao_mudar" com true (fixada) ou
## false. Fixado, o alfinete fica dourado (botao_alfinete_fixo). Sem as
## imagens, é um botão "Fixar".
static func botao_alfinete(ao_mudar: Callable) -> BaseButton:
	var tex := textura("botao_alfinete", Vector2i(40, 40))
	var b: BaseButton
	if tex == null:
		var texto := vestir_botao(Estilo.botao("Fixar", func() -> void: pass))
		texto.custom_minimum_size.y = 34
		b = texto
	else:
		var imagem := TextureButton.new()
		imagem.texture_normal = tex
		imagem.texture_pressed = textura("botao_alfinete_fixo", Vector2i(40, 40))
		imagem.mouse_entered.connect(func() -> void: imagem.modulate = Color(1.15, 1.1, 0.95))
		imagem.mouse_exited.connect(func() -> void: imagem.modulate = Color.WHITE)
		b = imagem
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "Fixar: a janela não fecha ao abrir outra cidade ou outro menu."
	var pintar := func(v: bool) -> void:
		if b is Button:
			b.modulate = Color(1.25, 1.1, 0.6) if v else Color(1, 1, 1, 0.92)
			b.text = "Fixada" if v else "Fixar"
	b.toggled.connect(func(v: bool) -> void:
		pintar.call(v)
		ao_mudar.call(v))
	pintar.call(false)
	return b


# Caixa lisa no lugar de uma peça que ainda não tem imagem.
static func _lisa(nome: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var dourado := nome.ends_with("_escolhido") or nome.ends_with("_escolhida") or nome.ends_with("_ativo")
	s.bg_color = Estilo.FUNDO if nome == "moldura_painel" else Estilo.FUNDO_CLARO
	s.border_color = Estilo.OURO if dourado else Estilo.BRONZE
	s.set_border_width_all(2)
	s.set_corner_radius_all(3)
	return s
