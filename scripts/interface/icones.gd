# icones.gd — as imagens dos itens e recursos (assets/icones/<id>.png,
# geradas pelo Codex). Se faltar a imagem, devolve null e quem desenha
# mostra a inicial do item.
class_name Icones

const PASTA := "res://assets/icones/%s.png"

static var _cache := {}


static func textura(id: String) -> Texture2D:
	if not _cache.has(id):
		_cache[id] = load(PASTA % id) if ResourceLoader.exists(PASTA % id) else null
	return _cache[id]


## Um ícone do tamanho dado (em pixels), com a inicial se faltar a imagem.
static func criar(id: String, lado: int) -> Control:
	var tex := textura(id)
	if tex == null:
		var l := Label.new()
		l.text = Itens.nome(id).left(1)
		l.custom_minimum_size = Vector2(lado, lado)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return l
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(lado, lado)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r
